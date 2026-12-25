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
| `scripts/journey.gd`, `scripts/atlas_map.gd` | Состояние похода, генерация графа, сохранение и отрисовка атласа |
| `scripts/campaign_definition.gd`, `data/campaigns/*.tres` | Завязка, события, варианты финала и последовательность четырёх целей для каждого сюжета |
| `scripts/map_profile.gd` | Биом и условия маршрута вылазки. В одиночном режиме профиль отсутствует |
| `scripts/mission_result.gd` | Main фиксирует набеги, победу, казну и лидеров. Game передаёт результат победы в Journey один раз. Счётчики телеметрии на сюжет не влияют |
| `scripts/mission.gd` | Цели текущей карты, дозор, провизия и тревога |
| `scenes/Main.tscn` | Одиночная карта либо вылазка с Mission. Симуляторы запускают её напрямую |
| `scripts/main.gd` | Сборка мира, ввод, HUD, инспектор, спавн, награды/стимулы, улучшения, давление мира, деревни/злость, каратели, кампания/лазарет, телеметрия и живые прогоны |
| `scripts/map_generator.gd` | Генерация проходимости и биомов, тайлы/альфа-смешивание, запросы биомов и множителей, поиск путей |
| `scripts/king_stretcher.gd` | Король: цель, путь, 4 слота носильщиков, движение, причины блокировки, события прибытия/недостижимости |
| `scripts/goblin.gd` | Характеристики, RPG-прогрессия, Utility AI, мотивация, бой/бегство/лечение, статусы, грабёж, анимация, логи решений |
| `scripts/policy_tree.gd` | Дерево допустимых действий и контекст для гибрида с Utility AI |
| `scripts/run_metrics.gd` | Общие метрики осцилляций (`osc_metrics`), версия телеметрии, `git_sha` |
| `scripts/enemy.gd` | Типы врагов, FSM (HOME_IDLE/WANDER_HOME/SLEEP/PATROL/GUARD/ALERT/CHASE/RETURN_HOME/ROAM/RETREAT), привязка к логову, опыт и множители |
| `scripts/lair.gd` | Логова: HP, единый пул привязанных, вылазки, тревога, разрушение и клад |
| `scripts/camp.gd` | Стоянка: палатки лечения, кучи мусора, крысы лагеря (анти-AFK) |
| `scripts/village.gd` | Враждебная деревня: планировка без AStar, амбар/грядки, грабёж, восстановление, тревога |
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

Правило для каждого шага: сначала тест на ошибочный сценарий/инвариант, затем перенос кода, затем сверка `tests/run_tests.gd` (751+), `mixed` 60 с, `village_raid` 120 с и `punitive_expedition` 300 с на фиксированных сидах.

## Стабильные идентификаторы

Внутренние коды (`action`, `reason`, `biome`, `enemy_type`, `stimulus_type`, `source`, `scenario`) намеренно остаются на латинице — на них опираются тесты, лог-фильтры и дашборд. Русские названия подставляются только в UI и отображении дашборда.
