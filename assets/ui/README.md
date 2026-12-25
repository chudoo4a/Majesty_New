# UI-ассеты (`assets/ui/`)

Готовые игровые UI-спрайты, вырезанные из концептов `art/concepts/ui_menu/` скриптом `tools/art/extract_ui_concepts.py`.

```
assets/ui/
├── README.md
├── ui_manifest.json          # соответствие концептов, иконок, анимаций и фонов
├── preview.png               # контактный лист всех спрайтов и петель
├── icons/                    # 8 статичных RGBA-иконок (64×64, корона 96×96, костёр 128×128)
├── anim/                     # 8 полос анимаций: 8 кадров в ряд
└── backgrounds/              # 2 фоновые пластины меню без текста
```

## Правила

- Иконки действий (`action_food`, `action_drum`, `action_whip`, `action_gold_lure`, `action_bounty`, `action_explore`) — из `ingame_variant_b.png`; корона и фоновая пластина — из `menu_variant_a.png`; костёр и фоновая пластина — из `menu_variant_b.png`.
- Все иконки и кадры анимаций — RGBA с прозрачным фоном, без текста и рамок. Рамку/подложку рисует интерфейс.
- Полосы анимаций читаются слева направо: кадр `i` находится в `Rect2(i * cell_w, 0, cell_w, cell_h)`; число кадров, размер ячейки, fps и цикл — в `ui_manifest.json` (`animations.<name>`).
- `backgrounds/*.png` — RGB-пластины без UI-панелей и текста, их можно ставить фоном меню, а панель и логотип рисовать поверх.
- Сырьё и концепты остаются в `art/concepts/ui_menu/` (untracked); сюда попадают только принятые обработанные ассеты.

## Обновление

```bash
python3 tools/art/extract_ui_concepts.py   # из корня репозитория
```

Скрипт пересобирает `icons/`, `anim/`, `backgrounds/`, `ui_manifest.json` и `preview.png`. После изменений — импорт Godot (`--headless --import`) и тесты (`tests/run_tests.gd`).

Полное описание и соответствие 8 концептов игровым элементам — `docs/wiki/UIAssets.md`.
