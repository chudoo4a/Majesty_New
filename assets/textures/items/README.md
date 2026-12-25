# Текстуры предметов и маркеров (`assets/textures/items/`)

Готовые RGBA-спрайты 128×128 из артов `art/concepts/Картиночки/` (скрипт `tools/art/extract_kartinochki_art.py`). Используются в `scripts/stimulus.gd` (`_art_tex`, `_draw_art`).

| Файл | Игровой объект |
|---|---|
| `gold_pile.png` | Горка золота с мешком — клады, дроп, казна (`GOLD`, не приманка) |
| `gold_coin.png` | Монета с короной — приманка `G` (`is_lure`) |
| `drum.png` | Барабан (`DRUM`, `B`) |
| `meat.png` | Мясо с убитых (`FOOD`, `food_kind="meat"`) |
| `ration.png` | Походный паёк (`FOOD`, `food_kind="ration"`, `H`) |
| `wild_herb.png` | Болотные травы (`food_kind="wild"`, `source_type="herb"`) |
| `wild_mushroom.png` | Лесные грибы (`food_kind="wild"`, `source_type="mushroom"`) |
| `stone.png` | Камни (`STONE`) |
| `bounty.png` | Награда-звезда с печатью (`BOUNTY` на врага) |
| `bounty_lair.png` | Награда-звезда в кольце (`BOUNTY` на логово) |
| `explore_flag.png` | Синий флаг разведки (`EXPLORE`, `E`) |
| `village_raid.png` | Красный мешок — метка грабежа (`VILLAGE_RAID`) |

`preview.png` — общий контактный лист. Соответствие исходников — `docs/wiki/KartinochkiArtMapping.md` и `assets/kartinochki_manifest.json`.
