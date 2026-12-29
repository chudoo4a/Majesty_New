# Ассеты биомных объектов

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
- Файлы (9, сгенерированы `tools/art/generate_biome_objects.py`):
  - `forest_thicket.png`, `forest_windfall.png`
  - `meadow_tall_grass.png`, `meadow_haystack.png`
  - `bog_reeds.png`, `bog_mire.png`
  - `rocky_boulder.png`, `rocky_scree.png`
  - `old_road_roadside_thicket.png`

Отсутствие файла не ошибка: `texture_for_def()` вернёт `null`, а будущая визуализация
должна рисовать процедурный fallback. После добавления PNG в `assets/sprites/biome_objects/`
запустить `python3 tools/bestiary/validate_bestiary.py` не требуется; проверка каталога —
`tests/run_tests.gd` (блок `biome_objects`) и `python3 scripts/...` не предусмотрены.
