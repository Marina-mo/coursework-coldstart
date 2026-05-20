# memory-heavy

64 MB аллокация и touch всех страниц при инициализации.

- Cold start: ~300-500 ms
- Exec time: ~5 ms
- Memory: 128 MB (limit), ~80 MB resident
- Image: openwhisk/python3action

Создаёт memory pressure в pool. Используется в:
- **Эксп. 3** (eviction) — заставляет pool вытеснять контейнеры
- **Эксп. 2** (pool size) — упирается в memory лимит invoker раньше чем в count лимит
