# Архитектура

## Стек

- **Godot 4.x**, GDScript, 2D, рендерер `gl_compatibility`
- `FastNoiseLite` / клеточные автоматы для карты и биомов
- `AStarGrid2D` для навигации
- Utility AI + policy tree для гоблинов, конечные автоматы для врагов/карателей
- Локальный дашборд: Python stdlib `http.server`, SQLite, vanilla JS

## Текущие файлы

| Файл | Ответственность |
|---|---|
| `project.godot` | Настройки проекта, ввод (`set_target`, WASD) |
| `scenes/Game.tscn` и `scripts/game.gd` | Точка входа, меню и смена сцен. Каждая попытка запускает новый экземпляр Main |
| `scripts/journey.gd`, `scripts/atlas_map.gd` | Состояние похода, генерация графа, сохранение (формат 3 с живым миром, чтение форматов 1–2), отрисовка атласа, ПКМ-осмотр областей, метки опасности и обозов |
| `scripts/living_world.gd` | Хозяйственный ход семи областей раз в 30 с: прибытия обозов, развитие логов, налёты, урожай, отправления, стройки |
| `scripts/world/world_state.gd` | Состояние мира в памяти: области, деревни (зерно, семьи, стройки, ополчение, восстановление), логова (клад, подготовка), обозы, новости, номер хода и остаток времени |
| `scripts/world/world_generator.gd`, `scripts/world/village_layout.gd` | Генерация рельефа и расстановка деревень/логов вне дерева сцен (та же расстановка для атласа и вылазки); планировка деревни без изменения AStar |
| `scripts/world/world_save.gd` | Проверка снимка живого мира перед загрузкой (формат 3, совместимость со старыми сохранениями) |
| `scripts/world/balance.gd`, `data/balance/world_balance.tres` | Ресурс с вероятностями и ценами хозяйства: налёты, перехват, охота, укрепление, стройки, учения, бонусы ополчения |
| `scripts/systems/economy.gd`, `trade.gd`, `conflicts.gd` | Правила хозяйства: урожай/стройки/учения; обозы/переселенцы/перехват; охота и укрепление логов, налёты и защита деревень |
| `scripts/tactical/region_loader.gd`, `enemy_spawner.gd`, `raid_controller.gd` | Загрузка поселений и логов из плана в сцену; общий спавн врагов; физический налёт разбойника на активной карте |
| `scripts/campaign_definition.gd`, `data/campaigns/*.tres` | Завязка, события, варианты финала и последовательность четырёх целей для каждого сюжета |
| `scripts/map_profile.gd` | Биом и условия маршрута вылазки. В одиночном режиме профиль отсутствует |
| `scripts/mission_result.gd` | Main фиксирует набеги, победу, казну и лидеров. Game передаёт результат победы в Journey один раз. Снимок мира попытки (`living`) не меняет состояние похода до победы |
| `scripts/mission.gd` | Цели текущей карты, дозор, провизия и тревога; копия живого мира на попытку, тик хозяйства на активной карте и контроллер налётов |
| `scenes/Main.tscn` | Одиночная карта либо вылазка с Mission. Симуляторы запускают её напрямую |
| `scripts/main.gd` | Сборка мира, ввод, HUD, инспектор, спавн и размещение поселений через модули `world/` и `tactical/`, награды/стимулы, улучшения, давление мира, деревни/злость, каратели, кампания/лазарет, телеметрия и живые прогоны |
| `scripts/map_generator.gd` | Генерация проходимости и биомов, тайлы/альфа-смешивание, запросы биомов и множителей, поиск путей |
| `scripts/king_stretcher.gd` | Король: цель, путь, 4 слота носильщиков, движение, причины блокировки, события прибытия/недостижимости |
| `scripts/goblin.gd` | Характеристики, RPG-прогрессия, Utility AI, мотивация, бой/бегство/лечение, статусы, грабёж, анимация, логи решений |
| `scripts/policy_tree.gd` | Дерево допустимых действий и контекст для гибрида с Utility AI |
| `scripts/run_metrics.gd` | Общие метрики осцилляций (`osc_metrics`), версия телеметрии, `git_sha` |
| `scripts/enemy.gd` | Типы врагов, FSM (HOME_IDLE/WANDER_HOME/SLEEP/PATROL/GUARD/ALERT/CHASE/RETURN_HOME/ROAM/RETREAT), привязка к логову, опыт и множители |
| `scripts/lair.gd` | Логова: HP, единый пул привязанных, вылазки, тревога, разрушение и клад; в кампании — подготовка из клада (10% HP, +1 уровень охраны, до 3 ступеней) через `campaign`/`apply_training` |
| `scripts/camp.gd` | Стоянка: палатки лечения, кучи мусора, крысы лагеря (анти-AFK) |
| `scripts/village.gd` | Враждебная деревня: планировка без AStar, амбар/грядки, грабёж, восстановление, тревога; в кампании — зеркало `settlement` (зерно, стройки, ополчение) и разбойничьи налёты |
| `scripts/villager.gd` | Крестьянин/староста: работа, прогон гоблинов, ополчение, бой |
| `scripts/human_squad.gd` | Карательный отряд: поиск целей, движение по пути, бой, стоянка, отступление, заморозка после конца партии |
| `scripts/human_soldier.gd` | Боец отряда: капитан, копейщик, арбалетчик, знаменосец |
| `scripts/punitive_marker.gd` | Маркер подхода карателей у края карты |
| `scripts/stimulus.gd` | Стимулы (еда/золото/камни/барабан/флаг сбора) и маркеры наград: `paid_gold`, `is_lure`, захват и срок жизни |
| `scripts/poi_marker.gd` | Вспомогательные маркеры интереса |
| `scripts/game_hud.gd` | HUD в стиле `ingame_variant_b` («Военный планшет»): топ-бар, отряд/цели/поход/карта, инспектор, события, панель действий; модальные панели лазарета/улучшений |
| `scripts/hud_panels.gd` | Сворачивание шести боковых панелей, режим обзора, границы для камеры и проверка кликов. Game хранит раскладку между сценами текущего сеанса |
| `scripts/hud_bar.gd` | Полоса прогресса HUD: рамка, градиентная заливка, подпись; preload-only |
| `scripts/hud_route.gd` | Линия похода «Старт — точки — Финиш» с маркером короля; preload-only |
| `scripts/hud_minimap.gd` | Живая мини-карта: биомы, маршрут, логова, деревни, король и гоблины; preload-only |
| `scripts/sprite_storage.gd` | Единая схема путей спрайтов и `manifest.json` |
| `tests/run_tests.gd` | Автотесты механик и регрессий |
| `tests/living_world.gd` | Живой мир кампании: снимки и миграция сохранений, откат при повторе, обозы и переселенцы, налёты, дозор, подготовка логов и ополчения |
| `tests/living_series.gd` | Серия из 20 кампаний по 120 хозяйственных ходов и проход всех развилок |
| `tests/campaign_player.gd` | Прохождение кампании ботом в реальных сценах и сравнение режимов хозяйства `on`/`off`/`frozen` (`./tools/godot player`) |
| `tools/godot` | Единая POSIX-обёртка запуска (`play/version/check/test/journey/maps/ui/living/series/sim/player`); на Windows Godot запускается напрямую |
| `data/bestiary/`, `tools/bestiary/` | Бестиарий: JSON-карточки монстров (`monsters/<id>.json`), схема, пулы/логова/охрана, валидатор и генератор вики (`Bestiary.md`, страницы биомов и карточки); `export_enemy_catalog.py` генерирует `scripts/enemy_catalog.gd` (24 типа) |
| `scripts/enemy_catalog.gd` | Автогенерируемый каталог статов и AI-профилей всех 24 типов врагов (источник — `data/bestiary`); используется `enemy.gd`, `main.gd` |
| `tools/art/resize_bestiary_sheets.py` | Готовит игровые листы 4×8 для 18 новых монстров (64/96 px), `assets/sprites/enemies/<id>/` и записи manifest |
| `tests/sim_stats.gd` | Headless-симуляция, `[SIM_JSON]` |
| `tests/blind_playthrough.gd` | Интерактивный слепой прогон через `obs.json`/`cmd.json` (пауза сцены между командами) |
| `tests/blind_batch.gd` | Серия слепых прогонов по сидам |
| `tools/sim_dashboard/` | Сервер, SQLite-схема, `static/` |
| `assets/sprites/`, `assets/textures/`, `assets/ui/` | Спрайты персонажей/короля/людей, тайлы мира, текстуры деревень/предметов, UI-скин и иконки |

## Поток данных

```
Input (ПКМ/клавиши) -> main.gd -> стимулы/награды/цель/улучшения
                                   |
                                   v
                         goblin.gd (PolicyTree + Utility AI)
                          |        |             |
                          v        v             v
              king_stretcher  enemy/lair   village/human_squad
                          \        |             /
                           v       v            v
                 map_generator (биомы, пути) + main.gd (казна, мир, события)

goblin.gd / enemy.gd / main.gd / система -> decision_log, world_event_log
         -> sim_stats.gd [SIM_JSON] или live_runs/*.json -> дашборд (SQLite)
```

### Живой мир кампании

```
Journey.living (world_state.gd)  -- save/restore (формат 3, world_save.valid)
        |
        v
living_world.advance() каждые 30 с активной кампании
   economy.gd (урожай, стройки, учения)
   conflicts.gd (охота/укрепление логов, налёты)
   trade.gd (обозы, переселенцы, перехват)
        |
        v
Mission (активная карта): копия мира на попытку -> capture поселений ->
Living.advance -> apply_harvest/apply_training; raid_order -> raid_controller.gd
(разбойник физически идёт к деревне, затем тот же Conflicts.resolve)
```

При победе `Mission.result.living` закрепляется в `Journey`, при поражении/повторе откатывается к состоянию начала вылазки. Фоновые области считаются без загрузки боевых сцен по тем же правилам; активная карта получает ту же расстановку из `world_generator.gd`, что и атлас.

## Границы ответственности: текущее и целевое

Ревью `b889ef9` отметило, что `main.gd` и `goblin.gd` содержат около 59% кода. Переход на ECS/другой движок не обоснован; разделение вводится постепенно, с сохранением сцен, сигналов и формата телеметрии.

```mermaid
flowchart TD
    Main["Main — сборка сцены"] --> Economy["GameEconomy"]
    Main --> Campaign["Campaign"]
    Main --> Telemetry["TelemetryLog"]
    Main --> Nav["Navigation"]
    Main --> Director["WorldDirector (позже)"]
    Main --> HUD["HUD / Input (позже)"]
    Goblin["Goblin"] --> Nav
    Goblin --> Brain["GoblinBrain (позже)"]
    Squad["HumanSquad"] --> Nav
    Squad --> Telemetry
    Campaign --> Telemetry
    Economy --> Telemetry
```

| Компонент | Что выделяется | Статус |
|---|---|---|
| `GameEconomy` (`scripts/game_economy.gd`) | Казна, `spend`/`earn`/`refund`, запрет отрицательного баланса; `main.gold` — свойство-делегат | Внедрено (шаг 1) |
| `TelemetryLog` (`scripts/telemetry_log.gd`) | Журналы решений/событий, лимиты, обрезка, счётчики экспорта; `decision_log`/`world_event_log` — свойства-делегаты | Внедрено (шаг 2) |
| `Campaign` (`scripts/campaign.gd`) | Цена оживления, снимки/подсчёт лидеров, правило лимита | Внедрено (шаг 3) |
| `Navigation` (`scripts/navigation.gd`) | Шаг по пути, стартовый индекс, прибытие; используется гоблинами, врагами, королём и карателями | Внедрено (шаг 4) |
| `GameHud` (`scripts/game_hud.gd`) | HUD в стиле `ingame_variant_b` (топ-бар, отряд/цели/поход/карта, инспектор, события, панель действий), панели улучшений/лазарета, инспектор, русские подписи; `main` сохраняет свойства-делегаты | Внедрено (шаг 5; скин B — отдельный шаг) |
| `HudBar` / `HudRoute` / `HudMinimap` (`scripts/hud_bar.gd`, `hud_route.gd`, `hud_minimap.gd`) | Полосы, линия похода и мини-карта для HUD B; preload-only | Внедрено вместе со скином B |
| `GameInput` (`scripts/game_input.gd`) | `_unhandled_input`, камера, колесо зума, полноэкранный режим; `main.camera` — свойство-делегат | Внедрено (шаг 6) |
| `GoblinBrain` (`scripts/goblin_brain.gd`) | Гистерезис выбора, commit-окно needs-действий, policy-бонус; оценка кандидатов потребностей/ресурсов (`evaluate_needs`) и социальных действий (`evaluate_social`); свойства `_current_choice`/`_needs_commit_*` совместимы | Внедрено (шаг 7, расширено на шаге 10) |
| `GoblinProgression` (`scripts/goblin_progression.gd`) | Чистые расчёты склонностей, потенциалов классов, кандидата становления, ветки специализации и ауры барабанщика; `goblin.gd` сохраняет методы-обёртки | Внедрено (шаг 8) |
| `GoblinCombatPlanner` (`scripts/goblin_combat_planner.gd`) | Оценка силы, пороги атаки, бонусы наград, выбор цели атаки и штурма логова; `goblin.gd` сохраняет статические и экземплярные обёртки | Внедрено (шаг 9) |
| `Inventory` (`scripts/inventory.gd`) | Слоты предметов (правая/левая рука, броня), двуручный лук, бонусы без двойного счёта, стаки зелий, атомарные покупка/продажа/использование, валидация и миграция снимков; HUD, гоблин и `Journey` используют один модуль | Внедрено (этап 3 ревью) |
| `WorldIndex` (`scripts/world_index.gd`) | Кэш живых срезов гоблинов/врагов/логов/деревень для `main.get_*`; пересборка по инвалидации/изменению состава вместо per-frame `filter` | Внедрено (этап 7A) |
| `Navigation.step_along_path_into` | Шаг по пути без аллокации словаря (`_nav_step` на агента); старый API — обёртка | Внедрено (этап 7A) |
| `DecisionContext` (`scripts/decision_context.gd`) | Кэш одного решения гоблина: враждебные цели, списки мира, стимулы по `kind`, планы атаки/логова; `goblin._decide()` — обёртка `begin()/end()` вокруг `_decide_impl()` | Внедрено (этап 7B) |
| `GoblinCombatPlanner.*` с `ctx` | Необязательный контекст в `best_attack_plan`/`best_lair_attack_plan`/`has_lair_bounty`/`bounty_bonus_for_target`; без `ctx` — прежнее прямое обращение к миру | Внедрено (этап 7B) |
| `map_generator` LRU-кэш путей | `get_path_world` по паре клеток, `PATH_CACHE_MAX=512`, сброс в `_build_astar()`; счётчики `path_cache_hits/misses` | Внедрено (этап 7B) |
| LOD-полосы гоблина | `goblin._update_lod`/`_redraw_allowed` (4 полосы по расстоянию до короля, шаг перерисовки `[1,2,4,12]`, пересчёт 0.5 с) — только слой отрисовки, числа/ИИ не тронуты; LOD3 у врага отклонён по A/B (см. Decisions 7C) | Внедрено (этап 7C) |
| `LiveRunWriter` (`scripts/live_run_writer.gd`) | gzip (`StreamPeerGZIP`) + атомарная запись `.json.gz` (`.tmp` → rename), `write_async` (Thread) для чекпоинтов, `write_sync`/`wait_idle` для финализации; `main` — `LIVE_RUN_SUFFIX=".json.gz"` и кэш метаданных на сессию | Внедрено (этап 7C) |
| Пул float-текстов `main` | Кольцевой буфер из 96 `Label` (`FLOAT_TEXT_MAX`), `_tick_float_texts(delta)` в `_process`; без `Label.new()`/`Tween` на каждый удар | Внедрено (этап 7C) |
| `GoblinCombatPlanner.evaluate_attack_candidate` / `evaluate_lair_candidate` | Скоринг кандидатов «атака»/«штурм логова» из `_decide_impl` (формулы, `attack_*_rejected`, NO_ATTACK-диагностика); общее состояние — словарь `state` по ссылке, `plan`/`best_lair_plan` возвращаются наружу | Внедрено (шаг 10) |
| `GoblinActions` (`scripts/goblin_actions.gd`) | Исполнение выбранного действия: прежний `match best_action` из `_decide_impl`, `execute(g, ctx)` без `class_name` и preload гоблина (enum через `g.State.*`) | Внедрено (шаг 11) |
| Карта 320×240 (этап 8) | Дефолты `main`/`map_generator`; ветки генерации `area>30000` (16 регионов, логова 16–18); деревни 7 с `lat×(sc/2.5)`; боссы-POI в `world_generator.bosses` → спавн `main._spawn_sites` (роль `guard`); хуки плотности `sc≥4` (ресурсы/камни/roam/стоянка/экспедиция); `chunk_cache_limit` 256; `WorldSave.valid` ослаблен обратно-совместимо | Внедрено (этап 8) |
| `GoblinWorldApi` (`scripts/goblin_world_api.gd`) | Фасад goblin→world: контракт из 30 методов и 9 свойств мира + адаптация `world_has_method`/`has_prop`; `goblin.gd` не обращается к `world.*` напрямую (178 строк мигрированы) | Внедрено (этап 9) |

Правило для каждого шага: сначала тест на ошибочный сценарий/инвариант, затем перенос кода, затем сверка `tests/run_tests.gd` (751+), `mixed` 60 с, `village_raid` 120 с и `punitive_expedition` 300 с на фиксированных сидах.

## Стабильные идентификаторы

Внутренние коды (`action`, `reason`, `biome`, `enemy_type`, `stimulus_type`, `source`, `scenario`) намеренно остаются на латинице — на них опираются тесты, лог-фильтры и дашборд. Русские названия подставляются только в UI и отображении дашборда.
