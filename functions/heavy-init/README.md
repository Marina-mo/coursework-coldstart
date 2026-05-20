# heavy-init

Долгий cold start. Импорт numpy/pandas/sklearn + обучение LinearRegression на 1000 точках при инициализации модуля.

- Cold start: ~2-5 s (imports + model fit)
- Exec time: ~5-20 ms
- Memory: 256 MB
- Image: custom build на основе openwhisk/python3action

Ключевая функция для экспериментов:
- **Эксп. 2** (pool size) — выгода prewarm здесь максимальная
- **Эксп. 3** (eviction) — реальная цена ошибки policy
- **Эксп. 4** (queue wait) — есть смысл ждать warm

`init_duration_s` возвращается в ответе — позволяет отличить cold от warm на стороне клиента.
