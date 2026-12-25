# Телеметрия и дашборд

Цель телеметрии — понять **почему** ИИ и мир ведут себя так или иначе, и быстро найти причину регресса после правок. Пишутся не только итоги, но и контекст выбора, альтернативы и события мира.

## Что логируется

### `[GK]` — текстовый лог (`scripts/main.gd: _log`)

Короткие человекочитаемые строки о важных событиях: спавн, награды, улучшения, давление мира, победа/поражение.

### `decision_log` (до 2000 записей)

Каждая смена действия гоблина/врага:

- `t`, `team`, `unit_id`, `unit_type`, `unit_name`, `state`
- `action`, `reason`, `score`, `prev_action`
- `target`, `dist_target`, `danger`, `hp`, `hp_max`, `motivation`
- `extra`: `pos_x`, `pos_y`, параметры атаки (`ratio`, `required`, `allies`, `enemy_power`) и др.
- `all_candidates` (топ-8 альтернатив с оценками) — позволяет строить «почему не X»

### `world_event_log` (до 1000 записей)

`sim_start`, `set_target/clear_target`, размещение/отмена/усиление/получение наград, `explore_placed/claimed`, `reward_boosted`, `carry_attach/detach/progress`, `king_arrived/unreachable/path_fail`, улучшения, победа/поражение, волны давления (`pressure_up`, `pressure_wave_spawned`), события логов (`lair_created`, `lair_populated`, `lair_sally`, `lair_alarm`, `lair_defender_spawn`, `lair_retreat_start`, `enemy_retreat_to_lair`, `lair_retreat`, `lair_destroyed`, `lair_treasure_change`, `lair_reinforcement_up`, `lair_social`, `bounty_placed_lair`, `bounty_claimed_lair`, `enemy_level_up`, `enemy_level_up_passive`, `*_cap_blocked`), мирная жизнь монстров (`enemy_life_state`, `enemy_investigate`, `enemy_migration`, `enemy_stuck`), `goblin_unstuck`, `drum_call`, `pack_raid_target`, `king_under_pressure`, `enemy_cascade_retreat`, события стоянки (`camp_formed`, `camp_broken`, `camp_pile_level`, `camp_tent_heal`, `camp_rat_spawned`, `camp_vermin_killed`) и мяса (`meat_drop`, `meat_eaten`, `meat_spoiled`). Поле `t` — игровое время в секундах.

Связанные счётчики мяса и еды: `meat_dropped`, `meat_eaten`, `meat_spoiled`, `meat_fed_total` (сумма фактически полученной мотивации от мяса), `meat_by_source_<source>`, `food_eaten`, `food_fed_total`. В `config.world.meat` пишутся режим `M1+A`, таблица шансов/питательности/порций, коэффициент аппетита на уровень, время порчи и множитель для привязанных к логову монстров.

### `[SIM_JSON]` (`tests/sim_stats.gd`)

Полный снимок прогона: конфигурация (`config`: сборка, сид, сценарий, цены/перезарядки/лимиты стимулов, параметры ИИ, купленные улучшения), счётчики (`counters`), распределение состояний, снимки гоблинов, `decisions`, `osc_metrics`, `world_events`.

Метаданные воспроизводимости в `config`: `git_sha` (из `GOBLIN_GIT_SHA`, `.git_revision` или `.git/HEAD`; `unknown`, если недоступно), `godot_version`, `telemetry_schema` (сейчас 2), `seed`, `scenario`, `sim_hz`, `fixed_fps`, `policy_tree`, `seconds_requested`, `seconds_active`, `ended_reason` (`time_limit` / `won` / `lost`), а также `decisions_total`, `decisions_exported`, `decisions_truncated`, `world_events_total`, `world_events_exported`, `world_events_truncated`. Для ручных живых прогонов те же метаданные пишутся в `config` файла `live_runs/*.json` (плюс `session_id`, `started_at`, `saved_at`, `is_final`).

`osc_metrics` (policy tree, антиосцилляционный слой): `goblin_decisions`, `choice_decisions` (без событийных записей), `action_switches`, `aba_10s` (паттерны A→B→A в окне 10 с), `osc_index = 100 × aba_10s / choice_decisions`, `close_gap` (разрыв с alt1 < 0.1), `policy_decisions`, `policy_mismatch`, `carry_escort_switches`. Дополнительно в `[SIM]` печатается строка `[SIM] osc: {...}`.

### Живые (ручные) прогоны

При обычном (не headless) запуске `scripts/main.gd` сам записывает игровую сессию в `tools/sim_dashboard/data/live_runs/`:
- чекпоинты каждые 15 с — в `_partial_<session>.json` (дашборд их игнорирует);
- финальный файл `<session>.json` — при победе, поражении, рестарте по `R` или выходе из игры;
- метки: `scenario="live_play"`, `source="live_gameplay"`, `tags=["live","manual","gameplay"]`, `is_live=true`, `session_id`, `final_reason` (`win`/`loss`/`restart`/`window_close`/`exit`); формат совместим с `[SIM_JSON]` (счётчики, решения, события, таймлайн, `osc_metrics`).
Headless-симуляции и blind-прогоны выставляют `run_source="sim"` и файлы не создают. `server.py` при старте и при запросах `/api/runs` / `/api/summary` автоматически подхватывает новые файлы из `live_runs/` (один раз на `session_id` через таблицу `live_sessions`) и пишет в `runs.source`. В дашборде есть фильтр «Источник» (`source=sim` / `source=live_gameplay`), а живые прогоны подписаны «Живой прогон (ручная игра)» и считаются отдельной карточкой «Живых прогонов». В `runs` также хранятся `session_id` и `tags`.

## Веб-дашборд

Реализован на Python stdlib + SQLite + vanilla JS (`tools/sim_dashboard/`), без внешних зависимостей.

Запуск:
```bash
cd tools/sim_dashboard
python3 server.py          # Windows: run_dashboard.bat
```
Открыть `http://127.0.0.1:8787`. База: `tools/sim_dashboard/data/stats.db` (не коммитится).

Загрузка прогона:
```bash
"<godot4>" --headless --fixed-fps 60 --path . -s res://tests/sim_stats.gd -- --sim-seconds=30 --sim-seed=555 --sim-scenario=mixed --fixed-fps=60 \
  | grep '^\[SIM_JSON\]' | sed 's/^\[SIM_JSON\] //' \
  | curl -s -X POST -H 'Content-Type: application/json' --data-binary @- http://127.0.0.1:8787/api/runs
```

## Возможности дашборда

- Выбор забега, фильтр по длительности прогона (run-duration filter)
- Фильтры решений по юниту, действию и причине
- Таблица действий/причин с русскими подписями (технический код в скобках)
- Агрегация «Почему не X» (по отклонённым кандидатам)
- Лента событий мира и снимок конфигурации
- Сравнение прогонов и таймлайн

## Как тюнить по данным

1. Запустить симуляцию с фиксированным сидом и сценарием до/после правки (`mixed`, `lair`, `camp`, `long_run`, `escort`, `idle`, `combat`; для `lair`, `camp` и `long_run` рекомендуется 120–220 с).
2. Загрузить оба прогона в дашборд и сравнить счётчики (`carry_attached`, `attack_started`, `flee_started`, `no_attack`, `goblin_died`).
3. В «Почему не X» посмотреть, какое действие часто проигрывало и с каким отрывом; по фильтру юнита/причины найти конкретный момент.
4. Менять константы в `goblin.gd` / `main.gd` и фиксировать изменения в `config` прогона.

## Ограничения интерпретации

- **Один прогон — не стратегия.** Симуляции детерминированы при фиксированном шаге и сиде, но разные сиды дают разные карты; выводы о балансе делаются по сериям и парам «до/после» на одних сидах (см. `Experiments.md`).
- **`seconds` — активное время.** После `WON`/`LOST` сбор прекращается; `seconds_active`/`seconds` меньше `seconds_requested`, а `ended_reason` показывает причину остановки. Сравнивать длительность нужно по `seconds_active`.
- **Журналы обрезаются.** `decision_log` ограничен 2000 записями (обрезка пачкой), `world_event_log` — 1000. `decisions_total`/`world_events_total` считают все записи, `*_exported` — попавшие в файл, `*_truncated=true` предупреждает о потере хвоста. Для полной картины используйте `osc_metrics`, счётчики и временной ряд, а не только сырой лог.
- **`osc_metrics` считаются по экспортированному `decision_log` и включают только choice-решения** (без событийных записей); при сильной обрезке журнала метрика может быть смещена к концу прогона.
- **`policy_tree` влияет на поведение.** Сравнивать прогоны нужно с одинаковым флагом `--policy-tree`; по умолчанию в игре он выключен, а сценарии с `--policy-tree=1` проверяют гибрид.
- **Живые прогоны (`source=live_gameplay`) не детерминированы.** Они показывают реальный опыт игрока (паузы, ручные решения, разную скорость реакции), не сравнимы напрямую с симуляциями и хранятся отдельной карточкой; для анализа поведения используйте фильтр источника.
- **Blind-прогоны** идут через отдельный протокол с паузой между командами; задержка агента не влияет на мир, но сам агент видит только `obs.json`.
- **Метаданные ревизии.** Если `git_sha=unknown`, прогон нельзя уверенно привязать к коммиту — проверьте `.git_revision`, `GOBLIN_GIT_SHA` или запуск из репозитория с `.git`.
- **Дашборд — инструмент наблюдения, а не сервер продакшена.** SQLite и статика локальны; `stats.db`, `live_runs` и кэши не коммитятся.
