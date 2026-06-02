# Запуск проекта на Windows

Рекомендуемый путь — **WSL2 + Ubuntu**. Внутри WSL это обычный Linux x86_64,
поэтому существующие bash-скрипты (`scripts/*.sh`) и `experiments/runner.py`
работают без изменений, а главное — **нет эмуляции архитектуры**: на Windows
машина нативно x86_64, поэтому runtime-контейнеры OpenWhisk
(`openwhisk/action-python-v3.11`, образы blackbox) стартуют быстро.

> На Mac (Apple Silicon) эти же образы amd64 запускались под эмуляцией и
> инициализация даже тривиальной функции не укладывалась в таймаут 60 с
> (`The action exceeded its time limits of 60000 milliseconds during
> initialization`). На нативном x86_64 этой проблемы нет.

---

## 0. Предусловия (один раз)

1. **WSL2 + Ubuntu**
   В PowerShell от администратора:
   ```powershell
   wsl --install -d Ubuntu
   ```
   Перезагрузиться, завести пользователя Ubuntu.

2. **Docker Desktop for Windows**
   - Установить с включённым backend **WSL2**.
   - Settings → Resources → **WSL Integration** → включить для дистрибутива
     `Ubuntu`.
   - Проверка внутри Ubuntu:
     ```bash
     docker info        # демон доступен
     ls -l /var/run/docker.sock   # сокет проброшен Docker Desktop — symlink НЕ нужен
     ```
     На Windows ручной `ln -s ... /var/run/docker.sock` (как на Mac с Colima)
     **не требуется** — интеграция WSL даёт сокет сама.

3. **Пакеты внутри Ubuntu**
   ```bash
   sudo apt update
   sudo apt install -y openjdk-21-jdk python3 python3-pip zip unzip curl
   java -version      # должно быть 21
   ```

4. **OpenWhisk CLI (`wsk`)** — linux amd64 build:
   ```bash
   mkdir -p ~/bin
   curl -L https://github.com/apache/openwhisk-cli/releases/download/1.2.0/OpenWhisk_CLI-1.2.0-linux-amd64.tgz \
     | tar -xz -C ~/bin wsk
   chmod +x ~/bin/wsk
   echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
   wsk property get --cliversion
   ```

---

## 1. Скопировать проект в WSL

Держать проект в файловой системе **Linux** (`~`), а не в `/mnt/c/...` —
иначе ввод-вывод Docker/JVM будет медленным.

```bash
git clone <repo-url> ~/coursework-coldstart    # либо скопировать каталог
cd ~/coursework-coldstart
```

`standalone/openwhisk-standalone.jar` (157 МБ, Java-байткод) переносится как
есть — он платформо-независим. Пересобирать не нужно.

---

## 2. Настроить wsk на standalone

```bash
wsk property set \
  --apihost http://localhost:3233 \
  --auth 23bc46b1-71f6-4ed5-8c54-816aa4f8c502:123zO3xZCLrMN6v2BKK1dXYFpXlPkccOFqm12CdAsMgRU4VrNZ9lyGVCGuMDGIwP
```

(Дальше скрипты всё равно вызывают `wsk -i`, флаг `-i` отключает проверку
самоподписанного сертификата.)

---

## 3. Собрать артефакты (zip + образы)

```bash
./scripts/package_functions.sh
```

Делает:
- `build/*.zip` для `light`, `cpu-burn`, `memory-heavy`, `heavy-init`, `mixed`;
- `docker build` образов `coldstart/heavy-init:latest` и `coldstart/mixed:latest`
  (на Windows/x86_64 они собираются нативно amd64, без эмуляции).

---

## 4. Локальный реестр для blackbox-образов

OpenWhisk standalone для blackbox-действий **всегда делает `docker pull`**,
поэтому одних локальных образов из `docker images` ему мало — иначе
`Failed to pull container image 'coldstart/heavy-init:latest'`.

```bash
./scripts/push_images.sh
```

Поднимает реестр `registry:2` на `localhost:5000` и публикует туда оба образа.
Деплой (шаг 6) затем выполняется с префиксом `localhost:5000/coldstart`.

---

## 5. Запустить OpenWhisk standalone

```bash
./scripts/start_openwhisk.sh
```

Ждёт готовности контроллера на порту 3233 (лог по умолчанию
`/tmp/openwhisk-standalone.log`, путь переопределяется через `OW_LOG`/`OW_PID_FILE`).

---

## 6. Задеплоить функции

```bash
IMG_PREFIX=localhost:5000/coldstart ./scripts/deploy_functions.sh
```

Важно: в standalone минимальная память действия — **128 МБ**, поэтому все
функции задеплоены с `--memory 128` (исходные 64 МБ отклонялись с ошибкой
`memory size 64 MB below allowed threshold of 128 MB`).

Проверка:
```bash
wsk -i action list
```

---

## 7. Прогрев и baseline-эксперимент

Дымовой прогон (cold/warm по каждой функции):
```bash
./scripts/invoke_test.sh
```

Baseline через раннер (метрики в CSV):
```bash
WSK_BIN=$HOME/bin/wsk python3 experiments/runner.py \
  --action light --requests 100 --concurrency 5 \
  --output results/baseline_light.csv
```

`runner.py` использует только стандартную библиотеку Python (pip-зависимостей
нет) и берёт путь к CLI из `WSK_BIN`.

---

## Краткая шпаргалка (после установки предусловий)

```bash
cd ~/coursework-coldstart
./scripts/package_functions.sh                                   # 1. собрать zip + образы
./scripts/push_images.sh                                         # 2. реестр + push
./scripts/start_openwhisk.sh                                     # 3. поднять OpenWhisk
IMG_PREFIX=localhost:5000/coldstart ./scripts/deploy_functions.sh # 4. деплой
./scripts/invoke_test.sh                                         # 5. прогрев
WSK_BIN=$HOME/bin/wsk python3 experiments/runner.py ...          # 6. эксперимент
```

## Остановка

```bash
./scripts/stop_openwhisk.sh
docker rm -f coldstart-registry    # при необходимости убрать реестр
```

---

## Отличия от Mac-окружения

| Аспект | Mac (Apple Silicon) | Windows (x86_64) |
|---|---|---|
| Движок Docker | Colima (`--arch aarch64`) | Docker Desktop + WSL2 |
| `/var/run/docker.sock` | ручной `sudo ln -s` | даёт интеграция WSL |
| Архитектура runtime | amd64 под эмуляцией → init-таймауты | нативный amd64, быстро |
| Минимум памяти действия | 128 МБ | 128 МБ (так же) |
| blackbox-образы | нужен локальный реестр | нужен локальный реестр (так же) |
