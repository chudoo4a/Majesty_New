# Хранилище спрайтов (`assets/sprites/`)

Здесь лежат только **готовые игровые ассеты**, которые загружает Godot.
Исходники, референсы и промежуточные генерации — в `art/` (см. `art/README.md`).

## Структура

```
assets/sprites/
├── manifest.json                 # реестр всех персонажей и путей
├── README.md
├── goblins/                      # 6 типов гоблинов (id: goblin_*)
│   └── <id>/
│       ├── <id>_sheet.png        # RGBA спрайт-лист (4 направления × N действий)
│       ├── <id>_sheet.json       # сетка, ряды, pivot, порядок клеток
│       └── <id>_preview.png      # подписанное превью 2x для просмотра
├── enemies/                      # 6 типов врагов (id: enemy_*)
│   └── <id>/...
├── king/                         # король на носилках (id: king)
│   └── king/...
└── humans/                       # люди: royal_guard_* и villager_* (4×4, клетка 128×128)
    ├── preview.png               # общий превью 7 листов
    ├── royal_guard_swordsman/
    ├── royal_guard_captain/
    ├── royal_guard_crossbowman/
    ├── royal_guard_standard_bearer/
    ├── villager_farmer/
    ├── villager_woman/
    └── villager_elder/
```

Правила:
- `id` — только `snake_case`, латиница, без пробелов; префикс задаёт категорию:
  `goblin_*` → `goblins/`, `enemy_*` → `enemies/`, `king` → `king/`, `royal_guard_*` и `villager_*` → `humans/`.
- Имя файла всегда начинается с `id`: `<id>_sheet.png`, `<id>_sheet.json`, `<id>_preview.png`.
- Один персонаж = одна папка. Новые версии/варианты не кладём рядом с рабочим листом:
  сырьё и эксперименты идут в `art/generated/<id>/`, а в `assets/sprites/` попадает
  только принятый вариант.
- Пути в коде не хардкодятся: используйте `scripts/sprite_storage.gd`
  (`SpriteStorage.sheet_path(id)`, `meta_path(id)`, `preview_path(id)`).

## manifest.json

Реестр генерируется автоматически (`tools/art/generate_all_sprites.py`) и содержит:
- `schema` — версия схемы;
- `root` — `res://assets/sprites`;
- `layout` — шаблоны относительных путей;
- `characters.<id>`:
  - `category`, `dir`
  - `sheet`, `meta`, `preview` — пути относительно `assets/sprites/`
  - `grid` — `[колонки, ряды]`, `cell` — `[ширина, высота]` клетки
  - `columns`, `rows` — направления и действия по порядку
  - `source` — `procedural` или `ai` (для будущих AI-листов)

## Сетка и соглашения

- Колонки (слева направо): `down`, `left`, `right`, `up`.
- Гоблины (`goblins/*`): 4×8, клетка 64×64, ряды
  `idle, walk, carry, melee, throw, gather, flee, rest`.
- Враги (`enemies/*`): 4×8, клетка 64×64 (у `enemy_brute` — 80×80), ряды
  `idle, move, run, attack, shot, sniff, flee, rest`.
- Король (`king/king`): 4×4, клетка 64×64, ряды `idle, move, hurt, rest`.
- Люди (`humans/*`): 4×4, клетка 128×128, 512×512 RGBA; столбцы — 4 кадра действия, ряды — `idle, move, action (attack/shoot/work/staff), hurt/death`; источник — `ai_kartinochki` (арты из `art/concepts/Картиночки`).
- Pivot — bottom-center, фон прозрачный (RGBA).

## Как добавить/обновить персонажа

1. Подготовить лист по правилам выше (вручную, скриптом или из `art/generated/<id>/`).
2. Положить три файла в `assets/sprites/<category>/<id>/`.
3. Если персонаж новый — добавить маппинг типа в `goblin.gd` / `enemy.gd` /
   `king_stretcher.gd` и запись в `manifest.json` (или перегенерировать манифест).
4. Запустить импорт Godot (`--headless --editor --path . --quit`) и тесты
   `tests/run_tests.gd` — тест `_test_sprite_storage_layout` проверит
   наличие файлов, категорий и соответствие манифеста.
