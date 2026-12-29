# Ассеты биомных объектов (подготовка отдельного этапа)

Пока в игре не используются. Каталог и пути — в `data/biome_objects/objects.json`;
загрузчик — `scripts/biome_objects.gd` (`load_catalog`, `texture_for_def`, `texture_for_id`,
`missing_assets`). Генерация и интеграция в мир — отдельный этап (`docs/wiki/dev/BiomeObjects.md`).

## Требования к файлам

- Формат: PNG с альфа-каналом, top-down 2D в стиле биомных тайлов, без текста.
- Базовый размер: **64×64 px**, якорь **bottom-center** (низ объекта у нижнего края кадра).
- Имя файла: `<id>.png`, где `id` — идентификатор из `objects.json`.
- Ожидаемые файлы (9):
  - `forest_thicket.png`, `forest_windfall.png`
  - `meadow_tall_grass.png`, `meadow_haystack.png`
  - `bog_reeds.png`, `bog_mire.png`
  - `rocky_boulder.png`, `rocky_scree.png`
  - `old_road_roadside_thicket.png`

Отсутствие файла не ошибка: `texture_for_def()` вернёт `null`, а будущая визуализация
должна рисовать процедурный fallback. После добавления PNG в `assets/sprites/biome_objects/`
запустить `python3 tools/bestiary/validate_bestiary.py` не требуется; проверка каталога —
`tests/run_tests.gd` (блок `biome_objects`) и `python3 scripts/...` не предусмотрены.
