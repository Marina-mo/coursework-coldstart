# mixed

Реалистичный workload: numpy init + matmul на запрос.

- Cold start: ~1-2 s
- Exec time: ~50-200 ms
- Memory: 256 MB

Используется во всех экспериментах для проверки общей картины. Отличие от `heavy-init` — заметная exec latency, что меняет соотношение cold/warm стоимостей.
