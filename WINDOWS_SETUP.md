# Запуск проекта на Windows

Основной сценарий для этого репозитория:

- **Windows 10/11**
- **WSL2 + Ubuntu**
- **Docker Desktop с включенной WSL Integration**
- **без Colima**
- **без macOS-специфичных шагов**
- **без Apple Silicon / M-series допущений**

Внутри WSL это обычный Linux x86_64, поэтому bash-скрипты из `scripts/` и
`experiments/runner.py` запускаются без адаптации.

## 0. Предусловия

1. **Установить WSL2 + Ubuntu**

   В PowerShell от администратора:

   ```powershell
   wsl --install -d Ubuntu
   ```

2. **Установить Docker Desktop**

   Важно:

   - включить backend **WSL2**
   - открыть `Settings -> Resources -> WSL Integration`
   - включить интеграцию для вашего дистрибутива `Ubuntu`

3. **Проверить Docker внутри WSL**

   В Ubuntu:

   ```bash
   docker info
   sudo ls -l /var/run/docker.sock
   ```

   Для этого проекта **не нужен** ручной `ln -s` на сокет Colima.
   Если `/var/run/docker.sock` отсутствует, проблема почти всегда в том, что:

   - Docker Desktop не запущен
   - не включена WSL integration для нужного дистрибутива

4. **Установить пакеты в Ubuntu**

   ```bash
   sudo apt update
   sudo apt install -y openjdk-21-jdk python3 python3-pip zip unzip curl tar
   java -version
   ```

   Ожидаемая версия Java: **21**.

5. **Установить OpenWhisk CLI (`wsk`)**

   ```bash
   mkdir -p ~/bin
   curl -L https://github.com/apache/openwhisk-cli/releases/download/1.2.0/OpenWhisk_CLI-1.2.0-linux-amd64.tgz \
     | tar -xz -C ~/bin wsk
   chmod +x ~/bin/wsk
   echo 'export PATH="$HOME/bin:$PATH"' >> ~/.bashrc
   source ~/.bashrc
   wsk property get --cliversion
   ```

## 1. Перенести проект в файловую систему WSL

Держать репозиторий лучше в Linux FS, а не в `/mnt/c/...`:

```bash
git clone <repo-url> ~/coursework-coldstart
cd ~/coursework-coldstart
```

## 2. Настроить `wsk` на standalone

```bash
wsk property set \
  --apihost http://localhost:3233 \
  --auth 23bc46b1-71f6-4ed5-8c54-816aa4f8c502:123zO3xZCLrMN6v2BKK1dXYFpXlPkccOFqm12CdAsMgRU4VrNZ9lyGVCGuMDGIwP
```

Проверка:

```bash
wsk property get
```

## 3. Собрать артефакты

```bash
./scripts/package_functions.sh
```

Скрипт:

- собирает `build/*.zip`
- собирает Docker-образы `coldstart/heavy-init:latest` и `coldstart/mixed:latest`

## 4. Поднять локальный registry и запушить custom images

```bash
./scripts/push_images.sh
```

После этого для деплоя используется префикс `localhost:5000/coldstart`.

## 5. Запустить OpenWhisk standalone

```bash
./scripts/start_openwhisk.sh
```

Для WSL + Docker Desktop скрипт сам передаёт standalone JVM-опции, которые
принудительно задают:

- внешний адрес API: `localhost`
- bind host: `127.0.0.1`
- внутренний адрес для контейнеров: `host.docker.internal`

Это нужно, потому что дефолтное поведение standalone на Linux пытается
вычислить bridge-host через Docker и часто получает `172.17.0.1`, что в WSL
может приводить к ошибке `Cannot assign requested address`.

Если есть проблемы, проверьте:

```bash
docker info
sudo ls -l /var/run/docker.sock
tail -50 /tmp/openwhisk-standalone.log
```

## 6. Задеплоить функции

```bash
IMG_PREFIX=localhost:5000/coldstart ./scripts/deploy_functions.sh
```

Важно: standalone в этом проекте использует минимум **128 MB** памяти на action,
поэтому все функции деплоятся с `--memory 128`.

Проверка:

```bash
wsk -i action list
```

## 7. Smoke test и baseline

```bash
./scripts/invoke_test.sh
```

Пример запуска раннера:

```bash
WSK_BIN=$HOME/bin/wsk python3 experiments/runner.py \
  --action light --requests 100 --concurrency 5 \
  --output results/baseline_light.csv
```

## Краткая шпаргалка

```bash
cd ~/coursework-coldstart
./scripts/package_functions.sh
./scripts/push_images.sh
./scripts/start_openwhisk.sh
IMG_PREFIX=localhost:5000/coldstart ./scripts/deploy_functions.sh
./scripts/invoke_test.sh
```

## Остановка

```bash
./scripts/stop_openwhisk.sh
docker rm -f coldstart-registry
```

## Что больше не актуально для этой ветки

Ниже перечислено то, что **не относится** к целевому окружению этого проекта:

- `colima start`
- `~/.colima/default/docker.sock`
- ручной `sudo ln -sf $HOME/.colima/default/docker.sock /var/run/docker.sock`
- `--arch aarch64`
- `--vm-type vz`
- `virtiofs`
- инструкции под macOS / Apple Silicon
