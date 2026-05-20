# Cold Start Research — Coursework Setup

Окружение для экспериментов по оптимизации cold start в serverless-функциях
на базе **Apache OpenWhisk standalone** (single-JAR deployment).

## Архитектура

```
┌──────────────────────────────────────────────────────────┐
│ macOS host                                                │
│                                                            │
│  java -jar openwhisk-standalone.jar  ← Controller         │
│       │            (порт 3233)                             │
│       │                                                    │
│       │ Docker API                                         │
│       ▼                                                    │
│  /var/run/docker.sock → Colima VM → containerd            │
│                                       │                    │
│                                       ▼                    │
│                              Function containers          │
│                              (python3.11, nodejs20 etc.) │
└──────────────────────────────────────────────────────────┘
```

OpenWhisk standalone заменяет полный distributed stack (Kafka + Zookeeper +
CouchDB + Controller + Invoker) одним JVM-процессом. Контейнерный pool,
prewarm, eviction — та же логика, тот же код. Для измерения cold start —
функционально равноценно.

## Требования

- macOS / Linux (Apple Silicon ok — стек запускается нативно)
- Colima 0.6+ (или Docker Desktop)
- OpenJDK 11+ (host JVM, native arm64 ok)
- `wsk` CLI
- Python 3.10+ для analysis scripts

## Структура

```
coursework-coldstart/
├── functions/              # Функции для экспериментов
│   ├── light/              # Baseline: быстрый cold + быстрый exec
│   ├── heavy-init/         # Медленный cold start (numpy/pandas/sklearn)
│   ├── cpu-burn/           # Быстрый cold, медленный exec (SHA256)
│   ├── memory-heavy/       # 64MB allocation на init
│   └── mixed/              # Реалистичный workload
├── standalone/             # openwhisk-standalone.jar
├── configs/                # Конфиги для каждого эксперимента
├── experiments/            # Запускалки экспериментов
├── results/                # CSV метрики и логи
├── scripts/                # start/stop/package/deploy
└── build/                  # Артефакты (zip, docker images)
```

## Quick start

```bash
# 1. Запустить Colima (один раз)
colima start --cpu 4 --memory 8 --disk 40 \
    --arch aarch64 --vm-type vz \
    --cpu-type host --mount-type virtiofs

# 2. Symlink docker.sock (один раз, нужен sudo)
sudo ln -sf $HOME/.colima/default/docker.sock /var/run/docker.sock

# 3. Запустить OpenWhisk standalone
./scripts/start_openwhisk.sh

# 4. Настроить wsk CLI (один раз)
~/bin/wsk property set \
    --apihost http://localhost:3233 \
    --auth "23bc46b1-71f6-4ed5-8c54-816aa4f8c502:123zO3xZCLrMN6v2BKK1dXYFpXlPkccOFqm12CdAsMgRU4VrNZ9lyGVCGuMDGIwP"

# 5. Собрать функции и Docker образы для heavy-init / mixed
./scripts/package_functions.sh

# 6. Задеплоить функции
./scripts/deploy_functions.sh

# 7. Smoke-тест
./scripts/invoke_test.sh
```

## Функции

| Функция        | Cold start | Exec   | Назначение                              |
|----------------|------------|--------|------------------------------------------|
| `light`        | ~150 ms    | ~1 ms  | Baseline                                 |
| `heavy-init`   | ~2-5 s     | ~10 ms | Цена cold start ярко видна               |
| `cpu-burn`     | ~150 ms    | ~1 s   | Exec >> cold start, контраст              |
| `memory-heavy` | ~400 ms    | ~5 ms  | Memory pressure для eviction              |
| `mixed`        | ~1-2 s     | ~100 ms| Реалистичный workload                     |

## Эксперименты

1. **Baseline** — без оптимизаций, замер cold start rate / latency / p95
2. **Pool size** — 0 / 1 / 3 / 5 prewarmed
3. **Eviction** — LRU / LCS / LPF
4. **Queue** — wait 0 / 1 / 3 / 5 s перед cold start
5. **V vs H scaling** — больше CPU vs новый контейнер
6. **Affinity** — round-robin vs sticky-by-function
7. **Cross-node** — local cold vs remote warm

Каждый эксперимент в `experiments/<N>_*/`.

## Обнаружение cold vs warm

OpenWhisk возвращает в activation record поле `annotations.initTime` (ms)
только при cold start:

```python
cold = "initTime" in {a["key"] for a in activation["annotations"]}
```

В `activation list` есть колонка `Kind`: `cold` или `warm`. Удобно для глаза.

Функции с heavy init дополнительно возвращают `init_duration_s` в payload —
позволяет верифицировать без обращения к activation API.

## Управление

```bash
# Логи OpenWhisk
tail -f /tmp/openwhisk-standalone.log

# Стоп
./scripts/stop_openwhisk.sh

# Перезапуск
./scripts/stop_openwhisk.sh && ./scripts/start_openwhisk.sh

# Полная очистка контейнеров функций
docker ps -aq --filter "name=wsk0_" | xargs -r docker rm -f
```

## Очистка окружения

```bash
./scripts/stop_openwhisk.sh
colima stop
```

## Известные ограничения standalone

- Один Invoker → эксп. 6 (affinity) и 7 (cross-node) симулируются
  через scheduling logic внутри pool, а не реальное multi-node разделение
- Метаданные хранятся в памяти (нет CouchDB) — при рестарте actions нужно
  передеплоить
- `--user-events` отключен по умолчанию (нет Kafka)
