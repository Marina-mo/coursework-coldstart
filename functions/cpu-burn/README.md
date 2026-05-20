# cpu-burn

Быстрый cold start, долгое исполнение. SHA-256 в цикле.

- Cold start: ~150 ms
- Exec time: ~500-2000 ms (зависит от `iterations`)
- Memory: 64 MB
- Image: openwhisk/python3action

Контраст с `heavy-init`. Показывает что high latency != cold start. Полезна:
- **Эксп. 1** (baseline) — отделить compute latency от cold start
- **Эксп. 5** (V vs H scaling) — vertical scaling даёт прирост, horizontal — нет
