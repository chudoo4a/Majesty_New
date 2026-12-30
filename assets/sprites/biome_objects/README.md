# Ассеты биомных объектов

**30.12.2026:** в папке **75 PNG 64×64 RGBA** — 66 новых художественных спрайтов + 8 замен
процедурных заглушек рисованным артом тех же id (+ `meadow_haystack` остался процедурным).
Источник — 6 карточек-листов 1024×1024, нарезка и сборка: `connected components` + заливка дырок,
склейка фрагментов ≤8 px, вписывание в 60×60 с якорем bottom-center. Каталог (75 записей) —
`data/biome_objects/objects.json`; промпты и сопоставление карточек с биомами —
`docs/prompts/world/biome_objects_v2.md`; промпты исходных процедурных заглушек —
`docs/prompts/world/biome_objects.md`.

Файлы добавлены (9/9 PNG, 64×64 RGBA); каталог и пути — в `data/biome_objects/objects.json`,
загрузчик — `scripts/biome_objects.gd` (`load_catalog`, `texture_for_def`, `texture_for_id`,
`missing_assets`), генератор — `tools/art/generate_biome_objects.py`, канонические промпты
для перерисовки — `docs/prompts/world/biome_objects.md`. Текущие PNG — процедурные
заглушки (AI-генерация `opencode/seedream-5.5` была недоступна из-за пустого баланса
OpenCode API). Объекты расставляются в картах (`map_generator.place_biome_objects()`) и
запекаются в чанк-текстуры; игровые множители пока не подключены
(`docs/wiki/dev/BiomeObjects.md`).

## Требования к файлам

- Формат: PNG с альфа-каналом, top-down 2D в стиле биомных тайлов, без текста.
- Базовый размер: **64×64 px**, якорь **bottom-center** (низ объекта у нижнего края кадра).
- Имя файла: `<id>.png`, где `id` — идентификатор из `objects.json`.
- Файлы: 75 PNG — по одному на каждый id из `data/biome_objects/objects.json`
  (66 новых `road_*`/`rocky_*`/`bog_*`/`forest_*`/`meadow_*` + 8 прежних id с заменённым
  рисованным артом + `meadow_haystack.png` — процедурная заглушка).

Отсутствие файла не ошибка: `texture_for_def()` вернёт `null`, а будущая визуализация
должна рисовать процедурный fallback. После добавления PNG в `assets/sprites/biome_objects/`
запустить `python3 tools/bestiary/validate_bestiary.py` не требуется; проверка каталога —
`tests/run_tests.gd` (блок `biome_objects`) и `python3 scripts/...` не предусмотрены.
