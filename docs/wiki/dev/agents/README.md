# ТЗ субагентов по ролям

Каждая роль читает свой короткий файл первым действием. Основной агент передаёт субагенту только задачу и ссылки/пути, **не пересказывая** правила роли — это экономит токены.

| Роль | ТЗ | Модель |
|---|---|---|
| `ассистент` | `assistant.md` | бесплатная (`opencode/deepseek-v4.1-flash-free`) |
| `explore` | `explore.md` | бесплатная |
| `docs-ru` | `docs-ru.md` | бесплатная |
| `reviewer` | `reviewer.md` | бесплатная |
| `ai-tuner` | `ai-tuner.md` | платный пул / MiMo в окне |
| `gamedev-analyst` | `gamedev-analyst.md` | `qwen3.7-plus` / MiMo в окне |
| `world-designer` | `world-designer.md` | `glm-5.3-flash` |
| `qa-tester` | `qa-tester.md` | `claude-haiku-5-5` |
| `general` | `general.md` | `deepseek-v4.1-flash` |
| `sprite-artist` | `sprite-artist.md` | `mimo-v2.6-flash` (арт) |

## Общие правила экономии

- Сначала `rg -n`/`grep -n`, затем точечный `read`/`sed`; не читать файлы целиком и не открывать `art/**`, PNG/zip/дампы без нужды.
- Гейты — `gk-gate tests|ui|living|maps|series|sim|regression|all`; логи остаются в `/tmp/opencode/`, в контекст — только итоговые строки.
- Сводки — `gk-report reg [old]`, `gk-report sim <log>`, `gk-report gate <logs>`; синк Windows-копий — `gk-sync prod|dev|stage0|all`.
- Долгие прогоны — в фоне с логом; не поллить, заниматься независимой работой; прогресс каждые 5%.
- Отчёт субагента: **сначала вывод**, затем `файл:строка`, проверки/числа, риски. Лимит 20–30 строк; без полных логов и `[SIM_JSON]`. Если неясно — задать 1–2 конкретных вопроса, не додумывать.
- Инварианты и запреты — в `AGENTS.md` (enum-контракты, `telemetry_schema=2` только аддитивно, 9 пеонов/20 гоблинов, ранняя игра, боссы T7+ вне волн/логов, без `class_name` в новых модулях).
