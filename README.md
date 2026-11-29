# НРТТК — проектирование штабелёра (MATLAB R2025b)

Репозиторий: https://github.com/neukuhren/nrttk

Универсальный каркас для расчёта параметров нового ричтрака по прецедентной базе и JSON-профилю типа ТС.

## Запуск GUI (основной сценарий)

Перейдите в **корень репозитория** (папка с `run_smoke_test.m`, `profiles`, `tests`, `+nrtkk`). В Command Window **один раз за сессию**:

```matlab
cd('C:\path\to\nrttk')   % корень репо
addpath(genpath(pwd))
create_NRTKK_GUI
```

Альтернатива: **Home → Set Path → Add with Subfolders** — укажите тот же корень (с подпапками). Подробный сценарий шагов 1–8 — в [`docs/user-workflow.md`](docs/user-workflow.md).

## Структура проекта

| Папка / файл | Назначение |
|--------------|------------|
| `profiles/stacker.json` | Эталонный профиль штабелёра |
| `data/stacker_database.csv` | БД прецедентов (≥ 50 строк для режима НН) |
| `+nrtkk/` | Пакет ядра (расчёт, НН, графики, 3D, модернизация) |
| `create_NRTKK_GUI.m` | Главное окно приложения |
| `templates/` | Исходники пользователя для последующей адаптации |
| `docs/` | Документация (workflow, КОМПАС, этапы) |
| `run_smoke_test.m` | Дымовой тест без GUI (этапы 0–5) |

## Требования

- **MATLAB R2025b** (рекомендуется **Windows** — для GUI, 3D, `stlwrite` и КОМПАС).
- Statistics and Machine Learning Toolbox — для этапов с НН.

> В среде Cloud Agent (Linux) MATLAB/Octave могут отсутствовать. Там используется статическая проверка:  
> `python3 tools/run_smoke_test_static.py` (логика совпадает с `run_smoke_test.m`).

## Быстрый старт (проверка)

1. Скопируйте папку `nrttk-matlab` на локальный ПК.
2. В MATLAB (из корня репо, после `addpath(genpath(pwd))` — см. выше):

   ```matlab
   cd('C:\path\to\nrttk')
   addpath(genpath(pwd))
   run_smoke_test
   ```

3. Код выхода — **0**, в консоли сообщения `[OK]`.

Альтернатива из терминала Windows:

```bat
matlab -batch "cd('C:\path\to\nrttk-matlab'); run_smoke_test"
```

## Функциональность (этапы 0–5)

- Загрузка **CSV + JSON-профиль**, ранжирование, экстраполяция (линейная &lt; 50 строк, **MLP** ≥ 50).
- **3D** и **STL** (мм) для КОМПАС — см. [`docs/kompas-import.md`](docs/kompas-import.md).
- Три типа **графиков** (кандидаты, новое vs аналог, диагностика НН) и окно **модернизации**.
- Опциональная коррекция по **CSV датчиков**.

## База данных

Файл `data/stacker_database.csv` — 95 строк (v2). Цели диссертации: **1800 кг, 8 ч, 2 млн руб., 58 с**. Пересборка:

```bash
python3 tools/generate_stacker_database.py
```

## План и приёмка

См. `/cursor/stores/self/docs/nrttk-implementation-plan.md`, `docs/stage0-acceptance.md`, тест `tests/test_stage5_acceptance.m` (подмножество 10 строк + полная БД).