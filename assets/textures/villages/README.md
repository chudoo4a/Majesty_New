# Текстуры деревень (`assets/textures/villages/`)

Готовые RGBA-текстуры 384×384 из артов `art/concepts/Картиночки/` (скрипт `tools/art/extract_kartinochki_art.py`). Используются в `scripts/village.gd` (`_village_art_tex`, `_draw`).

| Файл | Состояние | Тип деревни |
|---|---|---|
| `village_simple.png` | целая | простая (`meadow` / `old_road`, `is_rich=false`) |
| `village_rich.png` | целая | богатая придорожная (`old_road`, `is_rich=true`) |
| `village_forest.png` | целая | лесная заимка (`dark_forest`) |
| `village_simple_destroyed.png` | разграбленная/восстанавливающаяся | простая |
| `village_rich_destroyed.png` | разграбленная/восстанавливающаяся | богатая |
| `village_forest_destroyed.png` | разграбленная/восстанавливающаяся | лесная заимка |

`preview.png` — общий контактный лист. При `VillageState.LOOTED`/`RECOVERING` рисуется destroyed-вариант; поверх остаются маркер тревоги/подпись состояния. Соответствие исходников — `docs/wiki/KartinochkiArtMapping.md`.

## Декор-хуторы (этап 4б MapgenSpecReview, схема C)

`hutor_a.png`, `hutor_b.png`, `hutor_c.png` — 96×96 RGBA, процедурные (генератор
`tools/art/generate_hutors.py`, Seedream недоступна): изба+сарай, две избы+колодец, руины.
Не деревни: без жителей/механик, 16–24 шт. на 320×240 (meadow/dark_forest, вне резервов),
запекаются в чанк-текстуры `map_generator._overlay_hutors`, служат якорями-ответвлениями
дорожной сети (`build_weighted_roads(..., hutors)`). Заменяются рисованными ассетами при появлении.
