# Этап 0 — критерии приёмки

- [x] Каталоги: `profiles/`, `data/`, `+nrtkk/`, `docs/`, `templates/`
- [x] `profiles/stacker.json` — целевые поля, ранжирование, `nnMinRows: 50`, геометрия, сравнение, модернизация
- [x] `data/stacker_database.csv` — ≥ 50 строк, обязательные столбцы профиля, геометрия
- [x] `README.md` — запуск в R2025b
- [x] `run_smoke_test.m` — загрузка профиля и CSV, валидация столбцов

Проверка:

| Среда | Команда |
|-------|---------|
| MATLAB R2025b | `run_smoke_test` |
| Linux / без MATLAB | `python3 tools/run_smoke_test_static.py` |