# Архитектура

## Стек

- **Godot 4.x**, GDScript, 2D, рендерер `gl_compatibility`
- `FastNoiseLite` / клеточные автоматы для карты и биомов
- `AStarGrid2D` для навигации
- Utility AI для гоблинов, конечные автоматы для врагов
- Локальный дашборд: Python stdlib `http.server`, SQLite, vanilla JS

## Файлы

| Файл | Ответственность |
|---|---|
| `project.godot` | Настройки проекта, ввод (`set_target`, WASD) |
| `scenes/Main.tscn` | Точка входа |
| `scripts/main.gd` | Главный цикл: камера, HUD, инспектор, ввод, спавн, награды, улучшения, давление мира, логи и телеметрия |
| `scripts/map_generator.gd` | Генерация проходимости и биомов, отрисовка тайлов и маркеров СТАРТ/ФИНИШ, запросы биомов и множителей, поиск путей |
| `scripts/king_stretcher.gd` | Король: цель, путь, 4 слота носильщиков, движение, причины блокировки, события прибытия/недостижимости |
| `scripts/goblin.gd` | Характеристики, RPG-прогрессия, Utility AI, личность, мотивация, бой/бегство/лечение, статусы, логи решений |
| `scripts/enemy.gd` | Типы врагов, FSM (HOME_IDLE/WANDER_HOME/SLEEP/PATROL/GUARD/ALERT/CHASE/RETURN_HOME/ROAM/RETREAT), привязка к логову, опыт и множители, способности биомных обитателей |
| `scripts/lair.gd` | Логова: HP, единый пул привязанных, вылазки, тревога, разрушение и клад |
| `scripts/camp.gd` | Стоянка: палатки лечения (30–55% HP), кучи мусора, крысы лагеря (анти-AFK) |
| `scripts/stimulus.gd` | Стимулы (еда/золото/камни/барабан/кнут) и маркеры наград, захват и срок жизни |
| `scripts/poi_marker.gd` | Вспомогательные маркеры интереса |
| `tests/run_tests.gd` | Автотесты |
| `tests/sim_stats.gd` | Headless-симуляция, `[SIM_JSON]` |
| `tools/sim_dashboard/` | Сервер, SQLite-схема, static/index.html, app.js, style.css |
| `scripts/sprite_storage.gd` | Единая схема путей спрайтов: `goblins/`, `enemies/`, `king/` + `manifest.json` |
| `assets/sprites/` | Готовые листы персонажей и превью (`<category>/<id>/...`), см. README внутри |

## Поток данных

```
Input (ПКМ/клавиши) -> main.gd -> стимулы/награды/цель -> goblin.gd (Utility AI)
                                       |                      |
                                       v                      v
                              king_stretcher.gd <---- носильщики
                                       ^
                              map_generator.gd (биомы, пути)
                                       ^
                              enemy.gd (угрозы, статусы)

goblin.gd / enemy.gd / main.gd -> decision_log, world_event_log -> sim_stats.gd [SIM_JSON]
                                                                        |
                                                                        v
                                                        POST /api/runs -> SQLite -> дашборд
```

## Стабильные идентификаторы

Внутренние коды (`action`, `reason`, `biome`, `enemy_type`, `stimulus_type`) намеренно остаются на латинице — на них опираются тесты, лог-фильтры и дашборд. Русские названия подставляются только в UI и в отображении дашборда.
