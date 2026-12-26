# UI-ассеты (`assets/ui/`)

Готовые игровые UI-спрайты, вырезанные из концептов `art/concepts/ui_menu/` скриптом `tools/art/extract_ui_concepts.py`.

```
assets/ui/
├── README.md
├── ui_manifest.json          # соответствие концептов, иконок, анимаций и фонов
├── preview.png               # контактный лист всех спрайтов и петель
├── icons/                    # 10 статичных RGBA-иконок: 8 действий (включая флаг сбора и грабёж), корона 96×96, костёр 128×128
├── anim/                     # 10 полос анимаций: 8 действий + корона/костёр, 8 кадров в ряд
└── backgrounds/              # 2 фоновые пластины меню без текста
```

## Правила

- Оформление «Малахитовая корона» находится в `royal/`. Панели и кнопки используют девятисегментные рамки, накладки из SVG пропускают клики.
- В игровом HUD нижняя панель действий использует `royal/actions.svg`: семь квадратных ячеек идут в порядке действий из `GameHud._action_defs()` (еда, барабан, флаг сбора, золото, награда, разведка, разорить деревню). При наведении иконка увеличивается.
- Исходные PNG-иконки и 8-кадровые полосы (`assets/ui/icons/action_*.png`, `assets/ui/anim/action_*_idle_strip.png`, включая `action_collect_flag` и `action_village_raid`) остаются в манифесте как запасные/для превью; `action_whip` — fallback. Корона и фоновая пластина — из `menu_variant_a.png`; костёр и фоновая пластина — из `menu_variant_b.png`.
- Все иконки и кадры анимаций — RGBA с прозрачным фоном, без текста и рамок. Рамку/подложку рисует интерфейс.
- Полосы анимаций читаются слева направо: кадр `i` находится в `Rect2(i * cell_w, 0, cell_w, cell_h)`; число кадров, размер ячейки, fps и цикл — в `ui_manifest.json` (`animations.<name>`).
- `backgrounds/*.png` — RGB-пластины без UI-панелей и текста, их можно ставить фоном меню, а панель и логотип рисовать поверх.
- Сырьё и концепты остаются в `art/concepts/ui_menu/` (untracked); сюда попадают только принятые обработанные ассеты.

## Скин HUD B (`skin/`) — внедрён в игру

`assets/ui/skin/` — элементы, вырезанные из `ingame_variant_b.png` («Военный планшет»), скрипт `tools/art/extract_hud_b_skin.py`:

- `panel.png` (9-slice, margin 28) — панели; `button*.png` (4 состояния, 9-slice, margin 24) — кнопки;
- `bar_bg.png`, `bar_green.png`, `bar_gold.png`, `bar_anger.png` — полосы; `parchment.png` — лента событий;
- `res_*.png` — иконки ресурсов; `portrait_king.png`, `portrait_peon.png` — портреты из концепта; `units/unit_*.png` — портреты 6 классов;
- `skin_manifest.json` — манифест скина; `preview.png` — контактный лист; `live_preview.png` — скриншот живого HUD B в игре.

Сейчас `scripts/game_hud.gd` строит HUD именно по компоновке B: верхняя панель, левая колонка «Отряд/Цели/Поход/Карта», правая «Инспектор/События», нижние кнопки действий с анимированными иконками. Модули `hud_bar.gd`, `hud_route.gd`, `hud_minimap.gd` — preload-only. Подробности — `docs/wiki/UIAssets.md`.

## Обновление

```bash
python3 tools/art/extract_ui_concepts.py   # из корня репозитория
python3 tools/art/extract_hud_b_skin.py    # скин HUD B
```

Скрипты пересобирают `icons/`, `anim/`, `backgrounds/`, `skin/`, `ui_manifest.json`, `skin/skin_manifest.json` и `preview.png`. После изменений — импорт Godot (`--headless --import`) и тесты (`tests/run_tests.gd`).

Полное описание и соответствие 8 концептов игровым элементам — `docs/wiki/UIAssets.md`.
