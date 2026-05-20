# Experiments

## Структура

```
experiments/
├── runner.py              # Общий runner (asyncio + wsk CLI)
├── 01_baseline/           # Контроль
├── 02_pool_size/          # 0 / 1 / 3 / 5 prewarm
├── 03_eviction/           # LRU / LCS / LPF
├── 04_queue/              # wait 0 / 1 / 3 / 5 s
├── 05_scaling/            # vertical vs horizontal
├── 06_affinity/           # standard LB vs affinity
└── 07_cross_node/         # local cold vs remote warm
```

Каждая папка содержит `run.sh` и `config.patch` (patch к OpenWhisk
`application.conf` или подмена scheduler/pool).

## Метрики

`runner.py` пишет CSV со столбцами:

| Поле               | Описание                                               |
|--------------------|--------------------------------------------------------|
| request_id         | порядковый                                              |
| action             | имя action                                              |
| start_ts           | unix ts запуска                                         |
| client_latency_ms  | end-to-end на клиенте                                   |
| activation_id      | OpenWhisk activation ID                                 |
| is_cold            | bool: было ли cold start (есть `initTime` annotation)   |
| init_time_ms       | время init контейнера (cold only)                       |
| wait_time_ms       | время в очереди до начала обработки                     |
| duration_ms        | exec time функции (server-side)                         |
| status_code        | 0 = success                                             |
| error              | сообщение если invocation упал                          |

Из этих полей выводятся целевые метрики:

- **cold start rate** = `count(is_cold) / count(*)`
- **mean / p95 / p99 latency** = по `client_latency_ms`
- **container reuse rate** = `count(!is_cold) / count(*)`
- **queue impact** = по `wait_time_ms`

## Анализ

Notebook `analysis.ipynb` (создаётся по мере накопления данных) делает:

- Box plots latency по эксперименту
- Mann-Whitney U test между конфигурациями
- CDF cold/warm latency
- Сводные таблицы для курсовой
