# Ростер монстров (план дизайна)

> Интерактивная навигация по ассетам и параметрам новых монстров: [Бестиарий монстров](Bestiary.md) (выбор биома → список по тиру → карточка с описанием, параметрами, ассетом и промптом). JSON-данные и схема — в [`data/bestiary/`](../../../data/bestiary/README.md).

Рабочий дизайн-документ для будущего производства монстров. Основан на принятом фрейме: 6 биомов × 10 градиентов опасности × 3 монстра = 180 существ. Текущих 6 врагов не дублируем (RAT, ARCHER, BRUTE, WILD_BOAR, FOREST_SPIDER, ROAD_RAIDER) — они уже являются якорями/особыми случаями.

## Формат промпта (зафиксировано)
- Язык промптов: **EN**.
- Генерация: **сразу sprite sheet** (без отдельного STEP1-концепта).
- Сетка/ряды (канон проекта): 4 columns (`down, left, right, up`) × 8 rows (`idle, move, run, attack, shot, sniff, flee, rest`), 32 клетки.
- Фон: ровный тёплый серый `#b5b5ae` (без прозрачности/шахматки), вырезка фона — постобработкой.
- Размер клетки (финальный in-game): tier 1–7 = `64x64 px`, tier 8–10 (boss/elite) = `96x96 px` (крупнее для читаемости).
- В промпте запрещать: несколько персонажей в клетке, смену одежды/цветов/оружия между кадрами, фон/сцену, текст/водяные знаки, 3D/photorealism/pixel art.
- Колонка `Размещение` — дизайн-привязка для игры, в промпт генерации не вставляется.

## Визуальные размеры монстров относительно гоблина

Гоблин (все классы): кадр 64 px × `GOBLIN_SPRITE_SCALE 0.55` = **35.2 px** = 1.0. Для врагов `_sprite_scale` в `scripts/enemy.gd` задаёт размер по формуле `scale = (35.2 × ratio) / frame_px`; кадр 64 px (T1–T7), 80 px (`BRUTE`), 96 px (T8–T10). `_shadow_radius` подобран пропорционально. Визуальный размер не меняет хитбоксы/дальности атак.

| ID | T | Роль | Кадр, px | Ratio к гоблину | `_sprite_scale` | Размер, px | Тень | Комментарий |
|---|---|---:|---:|---:|---:|---:|---:|---|
| `FIELD_HARRIER` | 1 | filler | 64 | 0.75 | 0.41 | 26.2 | 5 | мелкий, быстрый |
| `MUSHROOM_SPROUT` | 1 | ranged | 64 | 0.70 | 0.38 | 24.6 | 5 | маленький гриб |
| `RAT` | 2 | filler | 64 | 0.80 | 0.44 | 28.2 | 5 | мелкий рой |
| `WANDERING_SCARECROW` | 2 | neutral | 64 | 0.95 | 0.52 | 33.4 | 6 | как гоблин |
| `FOREST_SPIDER` | 3 | assassin | 64 | 1.10 | 0.60 | 38.7 | 7 | чуть крупнее гоблина |
| `BONE_SLIME` | 3 | tank | 64 | 0.90 | 0.49 | 31.7 | 6 | компактный танк |
| `DROWNED_ONE` | 3 | tank | 64 | 1.15 | 0.63 | 40.5 | 7 | крупный танк |
| `ARCHER` | 4 | ranged | 64 | 1.00 | 0.55 | 35.2 | 6 | как гоблин |
| `WILD_BOAR` | 4 | neutral | 64 | 1.35 | 0.74 | 47.5 | 8 | крупный, массивный |
| `STRAW_GOLEM` | 4 | tank | 64 | 1.50 | 0.82 | 52.8 | 9 | большой голем |
| `SICKLE_BANDIT` | 4 | assassin | 64 | 1.05 | 0.58 | 37.0 | 6 | чуть крупнее гоблина |
| `SHADOW_ARCHER` | 4 | ranged | 64 | 1.00 | 0.55 | 35.2 | 6 | как гоблин |
| `ROAD_RAIDER` | 5 | ranged | 64 | 1.10 | 0.60 | 38.7 | 7 | крупнее обычного |
| `MUD_ELEMENTAL` | 5 | tank | 64 | 1.60 | 0.88 | 56.3 | 9 | очень крупный |
| `OGRE_FLAME` | 5 | brute | 64 | 1.45 | 0.80 | 51.0 | 8 | большой огр |
| `ROT_SAPLING` | 6 | tank | 64 | 1.55 | 0.85 | 54.6 | 9 | крупное дерево |
| `MOSS_TROLL` | 6 | tank | 64 | 1.70 | 0.94 | 59.8 | 10 | очень крупный тролль |
| `BRUTE` | 7 | brute | 80 | 1.80 | 0.79 | 63.4 | 11 | массивный громила |
| `FALLEN_DRUID` | 7 | boss | 64 | 1.90 | 1.05 | 66.9 | 11 | крупный босс |
| `FALLEN_KNIGHT` | 7 | boss | 64 | 2.00 | 1.10 | 70.4 | 12 | крупный босс |
| `BONE_DRAGONKIN` | 8 | boss | 96 | 2.50 | 0.92 | 88.0 | 14 | огромный дракон |
| `GOLIATH_SNAIL` | 8 | boss | 96 | 2.40 | 0.90 | 86.4 | 14 | массивная улитка |
| `CROWNED_SPIDER` | 9 | boss | 96 | 2.80 | 1.03 | 98.6 | 15 | гигантский паук |
| `BOG_KRAKEN` | 10 | boss | 96 | 3.20 | 1.17 | 112.6 | 16 | самый крупный |

## Ассеты из GK_Arts_Reserv (нарезаны, в резерве)

Источник: `C:\GK_Arts_Reserv` → `art/generated/incoming_gk_arts_reserv/` (см. `README.md`, `manifest.json`, `sliced_manifest.json`).
Статусы: `принят` — стиль/сетка приемлемы; `доработать` — есть замечания художника (фон/сцены/сетка/пропорции); `дубль` — отклонён. Нарезка: `tools/art/slice_gk_arts_reserv.py` — адаптивное определение ячеек по фактическим спрайтам, нативное разрешение 1:1 (без уменьшения кадров и апскейла превью), мат из `raw/`; листы приведены к канону 4×8 (лишние колонки отброшены, недостающие ряды прозрачны). Полные тексты промптов вынесены в отдельный файл [MonsterRosterPrompts.md](MonsterRosterPrompts.md); в таблицах — кликабельные ссылки «Промпт».

### Совпадения с бестиарием

| id | Монстр (биом · tier) | Исходник (UUID) | Статус | Путь | Картинка | Промпт |
|---|---|---|---|---|---|---|
| `enemy_bone_slime` | Тёмный лес · T3 · Лесной вор-слизь | `209b2d91-1f43-410a-a94b-a88a4bde2754` | принят | [enemy_bone_slime/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_slime) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_slime/enemy_bone_slime_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_slime/enemy_bone_slime_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t3_3) |
| `enemy_straw_golem` | Луга · T4 · Соломенный голем | `4106ad82-35cc-40b3-8984-af6c762fb8bc` | принят | [enemy_straw_golem/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_straw_golem) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_straw_golem/enemy_straw_golem_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_straw_golem/enemy_straw_golem_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t4_2) |
| `enemy_wandering_scarecrow` | Луга · T2 · Пугало-блуждун | `4713badd-ef3c-4043-991d-26ee7409f6d0` | доработать | [enemy_wandering_scarecrow/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wandering_scarecrow) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wandering_scarecrow/enemy_wandering_scarecrow_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wandering_scarecrow/enemy_wandering_scarecrow_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t2_3) |
| `enemy_sickle_bandit` | Луга · T4 · Косарь-разбойничек | `5130f8b7-dae8-4b2e-acd1-106f34f992d0` | принят | [enemy_sickle_bandit/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit/enemy_sickle_bandit_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit/enemy_sickle_bandit_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t4_3) |
| `enemy_mushroom_sprout` | Тёмный лес · T1 · Грибной шмыг | `5772b4f5-d71e-4de4-9f74-3e5d7b33651c` | принят | [enemy_mushroom_sprout/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mushroom_sprout) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mushroom_sprout/enemy_mushroom_sprout_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mushroom_sprout/enemy_mushroom_sprout_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t1_1) |
| `enemy_shadow_archer` | Тёмный лес · T4 · Теневой лучник | `6589ff74-2fc5-4e16-9310-8514f63e7f8e` | принят | [enemy_shadow_archer/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_shadow_archer) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_shadow_archer/enemy_shadow_archer_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_shadow_archer/enemy_shadow_archer_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t4_3) |
| `enemy_fallen_druid` | Тёмный лес · T7 · Друид-отступник | `84548e9f-5f13-4732-843f-b9cb1b2ee132` | доработать | [enemy_fallen_druid/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_druid) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_druid/enemy_fallen_druid_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_druid/enemy_fallen_druid_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t7_3) |
| `enemy_mud_elemental` | Топь · T5 · Илистый элементаль | `900a2041-f4d7-499b-b8dc-7bdbe5d8c19f` | доработать | [enemy_mud_elemental/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mud_elemental) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mud_elemental/enemy_mud_elemental_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mud_elemental/enemy_mud_elemental_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t5_2) |
| `enemy_bog_kraken` | Топь · T10 · Кракен топей | `31b11af3-c684-4c14-a8c6-5ce2e3e2d564` | доработать | [enemy_bog_kraken/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bog_kraken) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bog_kraken/enemy_bog_kraken_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bog_kraken/enemy_bog_kraken_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t10_2) |
| `enemy_drowned_one` | Топь · T3 · Утопленник-бродяга | `6ac83572-3226-41ad-b544-ece6534a7aee` | доработать | [enemy_drowned_one/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_drowned_one) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_drowned_one/enemy_drowned_one_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_drowned_one/enemy_drowned_one_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t3_1) |
| `enemy_bone_dragonkin` | Топь · T8 · Костяной дракончик болот | `cdea7916-60b1-46aa-89da-d4ce5bd09c10` | доработать | [enemy_bone_dragonkin/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_dragonkin) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_dragonkin/enemy_bone_dragonkin_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_dragonkin/enemy_bone_dragonkin_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t8_2) |
| `enemy_crowned_spider` | Тёмный лес · T9 · Король пауков (или Топь · T3 Грязекраб — уточнить) | `e0b8f44a-a09b-4c81-a6af-a7aaecffa804` | доработать | [enemy_crowned_spider/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_crowned_spider) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_crowned_spider/enemy_crowned_spider_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_crowned_spider/enemy_crowned_spider_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t9_2) |
| `enemy_rot_sapling` | Тёмный лес · T6 · Гнилой энтинг | `e0c05346-0d8c-4496-b3c3-cbaebc5339c7` | принят | [enemy_rot_sapling/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_rot_sapling) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_rot_sapling/enemy_rot_sapling_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_rot_sapling/enemy_rot_sapling_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t6_2) |
| `enemy_moss_troll` | Луга · T6 · Заросший тролль | `9b3195ea-b72e-4376-acc0-be0b6127ef2a` | принят | [enemy_moss_troll/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_moss_troll) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_moss_troll/enemy_moss_troll_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_moss_troll/enemy_moss_troll_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t6_3) |
| `enemy_fallen_knight` | Луга · T7 · Падший рыцарь-труп | `97ffdd13-6901-4848-8397-9c52f8e32e10` | принят | [enemy_fallen_knight/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_knight) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_knight/enemy_fallen_knight_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_knight/enemy_fallen_knight_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t7_3) |
| `enemy_goliath_snail` | Луга · T8 · Голиаф-улитка | `988b277e-60d3-4a32-861f-531caa8aacea` | доработать | [enemy_goliath_snail/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_goliath_snail) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_goliath_snail/enemy_goliath_snail_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_goliath_snail/enemy_goliath_snail_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t8_1) |
| `enemy_field_harrier` | Луга · T1 · Полевой сарычок | `7659b59d-2081-43f3-9127-484b5fa1551a` | принят | [enemy_field_harrier/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier/enemy_field_harrier_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier/enemy_field_harrier_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t1_1) |
| `enemy_ogre_flame` | Каменистый кряж · T5 · Огр-камнелом (уточнить) | `2f8acbab-ce81-4b85-911d-eb4e38e0d412` | доработать | [enemy_ogre_flame/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_ogre_flame) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_ogre_flame/enemy_ogre_flame_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_ogre_flame/enemy_ogre_flame_preview.png) | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t5_1) |
| `enemy_sickle_bandit_alt` | Луга · T4 · Косарь-разбойничек (дубль) | `b1a54d73-7c31-447b-bca9-312db31fd080` | дубль | [enemy_sickle_bandit_alt/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit_alt) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit_alt/enemy_sickle_bandit_alt_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit_alt/enemy_sickle_bandit_alt_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t4_3) |
| `enemy_field_harrier_alt` | Луга · T1 · Полевой сарычок (дубль) | `98b67e33-4062-4429-8896-f8e3b80b039d` | дубль | [enemy_field_harrier_alt/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier_alt) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier_alt/enemy_field_harrier_alt_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier_alt/enemy_field_harrier_alt_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t1_1) |
| `enemy_wild_boar_dup` | Луга · T4 · дубль WILD_BOAR (якорь) | `8e9e1be7-8256-4553-88de-3978274e2d7a` | дубль | [enemy_wild_boar_dup/](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wild_boar_dup) | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wild_boar_dup/enemy_wild_boar_dup_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wild_boar_dup/enemy_wild_boar_dup_preview.png) | [Промпт](MonsterRosterPrompts.md#anchor_wild_boar) |
### Прочие ассеты (не из ростера монстров, в резерве)

- Люди/крестьяне (4×4, стилевой эталон): [`villager_woman_sheet`](../../../art/generated/incoming_gk_arts_reserv/sliced/villager_woman_sheet/villager_woman_sheet_sheet.png), [`villager_farmer_sheet`](../../../art/generated/incoming_gk_arts_reserv/sliced/villager_farmer_sheet/villager_farmer_sheet_sheet.png), [`villager_elder_sheet`](../../../art/generated/incoming_gk_arts_reserv/sliced/villager_elder_sheet/villager_elder_sheet_sheet.png), [`royal_guard_banner_sheet`](../../../art/generated/incoming_gk_arts_reserv/sliced/royal_guard_banner_sheet/royal_guard_banner_sheet_sheet.png), [`royal_guard_swordsman_sheet`](../../../art/generated/incoming_gk_arts_reserv/sliced/royal_guard_swordsman_sheet/royal_guard_swordsman_sheet_sheet.png), [`royal_guard_crossbowman_sheet`](../../../art/generated/incoming_gk_arts_reserv/sliced/royal_guard_crossbowman_sheet/royal_guard_crossbowman_sheet_sheet.png), [`royal_guard_shield_sheet`](../../../art/generated/incoming_gk_arts_reserv/sliced/royal_guard_shield_sheet/royal_guard_shield_sheet_sheet.png) → `.../sliced/<id>/`.
- Иконки/предметы: [`icon_coin_stack`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_coin_stack/icon_coin_stack.png), [`icon_drum`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_drum/icon_drum.png), [`icon_meat`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_meat/icon_meat.png), [`icon_star_seal`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_star_seal/icon_star_seal.png), [`icon_coin_bag_red`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_coin_bag_red/icon_coin_bag_red.png), [`icon_herbs`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_herbs/icon_herbs.png), [`icon_stones`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_stones/icon_stones.png), [`icon_coin_crown`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_coin_crown/icon_coin_crown.png), [`icon_mushrooms`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_mushrooms/icon_mushrooms.png), [`icon_flag_blue`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_flag_blue/icon_flag_blue.png), [`icon_star_badge`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_star_badge/icon_star_badge.png), [`icon_food_bag`](../../../art/generated/incoming_gk_arts_reserv/sliced/icon_food_bag/icon_food_bag.png) → `.../sliced/<id>/<id>.png`.
- Сцены (фермы/руины, дубли): [scene_farm_a](../../../art/generated/incoming_gk_arts_reserv/sliced/scene_farm_a/scene_farm_a.png) · [scene_farm_b](../../../art/generated/incoming_gk_arts_reserv/sliced/scene_farm_b/scene_farm_b.png) · [scene_farm_c](../../../art/generated/incoming_gk_arts_reserv/sliced/scene_farm_c/scene_farm_c.png) · [scene_ruins_a](../../../art/generated/incoming_gk_arts_reserv/sliced/scene_ruins_a/scene_ruins_a.png) · [scene_ruins_b](../../../art/generated/incoming_gk_arts_reserv/sliced/scene_ruins_b/scene_ruins_b.png) · [scene_ruins_c](../../../art/generated/incoming_gk_arts_reserv/sliced/scene_ruins_c/scene_ruins_c.png).

> Примечание: исходные листы имели нерегулярные сетки (4×6/6×6/6×7/6×8/8×8) и фон-шахматку; повторная нарезка выполнена адаптивно в нативном разрешении (см. `tools/art/slice_gk_arts_reserv.py` и `README.md` в папке ассетов). Кадры: `cell_r{r}_c{c}.png`, лист: `<id>_sheet.png`, превью: `<id>_preview.png`.

## Якоря опасности (существующие)

| Враг | Tier | Роль |
|---|---:|---|
| RAT | 2 | слабый рой/филлер |
| FOREST_SPIDER | 3 | быстрый яд/засада |
| WILD_BOAR | 4 | нейтральный таран (провоцируемый) |
| ARCHER | 4 | дальний контроль |
| ROAD_RAIDER | 5 | мобильный дальний рейдер |
| BRUTE | 7 | тяжёлый ближний танк |

## Шкала прогрессии (целевой геймплей)

| Tier | Окно | Назначение |
|---:|---|---|
| 1-3 | 0-10 мин | первые угрозы, обучение, редкий риск смерти |
| 4-5 | 10-25 мин | обычные патрули/логова, нужна группа/роль |
| 6-7 | 25-45 мин | опасные логова, подготовка, потери вероятны |
| 8 | 45+ мин | элиты/мини-боссы, требуется сильный отряд |
| 9-10 | поздний прогон / давление 8+ | боссы/апексы/якорные угрозы |

## Целевые статы по tier (ориентир для баланса)

| Tier | HP | DMG | SPD | Armor | XP | Gold drop (ориент.) |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 10 | 2 | 60 | 0 | 6 | 1 |
| 2 | 14 | 3 | 58 | 0 | 8 | 2 |
| 3 | 20 | 4 | 58 | 0 | 12 | 3 |
| 4 | 28 | 6 | 56 | 1 | 16 | 5 |
| 5 | 38 | 8 | 54 | 1 | 22 | 7 |
| 6 | 52 | 11 | 52 | 2 | 30 | 10 |
| 7 | 72 | 14 | 50 | 2 | 42 | 14 |
| 8 | 95 | 18 | 48 | 3 | 58 | 20 |
| 9 | 130 | 24 | 46 | 4 | 80 | 30 |
| 10 | 180 | 32 | 46 | 5 | 120 | 45 |

Примечание: финальные числа подбирать плейтестами после P0/P1 AI-фиксов; дальние/ядовитые/призывательные юниты могут иметь ниже HP/DPS, но сильнее по контролю.

## Биом: Луга (`meadow`)

Характер: открытые поля, фермы, мягкие холмы, дневной свет.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Полевой сарычок | налётчик/разведчик | пикирует на одиночку, быстро отступает | маленькая хищная птица с колючим хохолком, бурые перья, жёлтые глаза | гнёзда у кромки поля | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier/enemy_field_harrier_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_field_harrier/enemy_field_harrier_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t1_1) |
| 2 | Травяной шипень | засадный мелкий хищник | выпрыгивает из травы, короткий укус, прячется обратно | ящероподобный зверёк цвета сухой травы, шипы на спине | заросли/одиночный | — | [Промпт](MonsterRosterPrompts.md#meadow_t1_2) |
| 3 | Луговой слизень | медленный дебаффер | оставляет слизь, замедляет, слабый урон | большой слизень с янтарной слизью и травой на панцире | влажные низины | — | [Промпт](MonsterRosterPrompts.md#meadow_t1_3) |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Кролень-бешенец | стаейный вредитель | быстро окружает, кусает роем, паникует при потере стаи | кролик с кривыми зубами, всклоченная шерсть, красные глаза | кроличьи норы | — | [Промпт](MonsterRosterPrompts.md#meadow_t2_1) |
| 2 | Овод-кровосос | воздушный раздражитель | жужжит, отвлекает, наносит мелкий урон и мешает сбору | крупный комар/овод с прозрачными крыльями и хоботком | рои у воды | — | [Промпт](MonsterRosterPrompts.md#meadow_t2_2) |
| 3 | Пугало-блуждун | обманная угроза | стоит неподвижно, пугает рывком, слаб в бою | ожившее пугало из мешковины и соломы, перекошенная тыквенная голова | поля/одиночный | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wandering_scarecrow/enemy_wandering_scarecrow_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_wandering_scarecrow/enemy_wandering_scarecrow_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t2_3) |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Полевой кабанчик | таран/юнит давления | короткий разгон, опрокидывает, отступает к стаду | молодой кабан с грязной щетиной и маленькими клыками | стадо у кустов | — | [Промпт](MonsterRosterPrompts.md#meadow_t3_1) |
| 2 | Сторожевой пёс-одичалый | охранник троп | лает (приманивает), кусает, держится возле фермы/тропы | тощий одичалый пёс в рваном ошейнике, грязная шерсть | фермы/обочины | — | [Промпт](MonsterRosterPrompts.md#meadow_t3_2) |
| 3 | Пчелиный рой | зональный урон | облако урона, преследует недолго, уязвим к огню/дыму | рой пчёл вокруг дупла-улья, золотистые искры | дикие ульи | — | [Промпт](MonsterRosterPrompts.md#meadow_t3_3) |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Луговая гарпия-падальщица | воздушный похититель | хватает мелкую добычу/мешает, атаки сверху | птица с женским лицом и грязными перьями, костяные украшения | гнёзда на деревьях | — | [Промпт](MonsterRosterPrompts.md#meadow_t4_1) |
| 2 | Соломенный голем | медленный танк | много HP, слабый но вязкий урон, боится огня | грубый голем из соломы и верёвок, светящиеся угли внутри | поля/фермы | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_straw_golem/enemy_straw_golem_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_straw_golem/enemy_straw_golem_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t4_2) |
| 3 | Косарь-разбойничек | пеший застрельщик | держит дистанцию серпом/косой, режет при сближении | худой бандит в соломенной шляпе с кривой косой | засады на тропах | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit/enemy_sickle_bandit_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_sickle_bandit/enemy_sickle_bandit_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t4_3) |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Громовой жук-бык | бронелобый боец | лобовой таран, высокий бронепанцирь спереди | крупный жук с рогом, металлический блеск хитина | сухие холмы | — | [Промпт](MonsterRosterPrompts.md#meadow_t5_1) |
| 2 | Луговой оборотень-щен | берсерк-новичок | рывками нападает, при низком HP становится агрессивнее | полуволк-получеловек в лохмотьях, рыжая шерсть | логово в норе | — | [Промпт](MonsterRosterPrompts.md#meadow_t5_2) |
| 3 | Ветряная ведьма | контроль/дебафф | сбивает порывом ветра, ослабляет точность | худая ведьма в тряпье с посохом из сухостоя | старая мельница | — | [Промпт](MonsterRosterPrompts.md#meadow_t5_3) |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Полевой циклоп-пастух | мини-босс/брут | тяжёлый удар дубиной, топает и оглушает | одноглазый великан-пастух в шкурах, дубина | каменный загон | — | [Промпт](MonsterRosterPrompts.md#meadow_t6_1) |
| 2 | Саранчовый жрец | призыватель роя | вызывает саранчу, держится позади | фигуристый культист в плаще из крыльев, посох | культовая яма | — | [Промпт](MonsterRosterPrompts.md#meadow_t6_2) |
| 3 | Заросший тролль | регенерирующий танк | медленный, бьёт тяжело, медленно восстанавливается вне огня | моховой тролль с корнями вместо волос | овраг | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_moss_troll/enemy_moss_troll_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_moss_troll/enemy_moss_troll_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t6_3) |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Боевой вепрь-вожак | элитный таран | мощный разгон, ломает строй, зовёт мелких кабанов | огромный кабан со шрамами и сломанным клыком | кабанье лежбище | — | [Промпт](MonsterRosterPrompts.md#meadow_t7_1) |
| 2 | Луговой химера-змей | ядовитый дуэлянт | укус с ядом, быстрые выпады, держит дистанцию | змея с петушиной гривой и шипастым хвостом | тёплые норы | — | [Промпт](MonsterRosterPrompts.md#meadow_t7_2) |
| 3 | Падший рыцарь-труп | тяжёлый пехотинец | щит+меч, высокий армор, медленный разворот | заржавевший рыцарь-нежить в поле, травы в щелях брони | старое поле боя | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_knight/enemy_fallen_knight_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_knight/enemy_fallen_knight_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t7_3) |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Голиаф-улитка | осадный танк | очень много HP, кислотная дорожка, давит | гигантская улитка с каменным панцирем и кислотой | ракушечная впадина | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_goliath_snail/enemy_goliath_snail_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_goliath_snail/enemy_goliath_snail_preview.png) | [Промпт](MonsterRosterPrompts.md#meadow_t8_1) |
| 2 | Когтевик-матка | элитный летающий хищник | пикирует, рвёт когтями, призывает сарычков | большая хищная птица с костяным гребнем | скальное гнездо у луга | — | [Промпт](MonsterRosterPrompts.md#meadow_t8_2) |
| 3 | Громовая кобылица | скакун-дуэлянт | быстрые удары копытами, круговой рывок | полупризрачная лошадь с грозовыми искрами в гриве | громовой холм | — | [Промпт](MonsterRosterPrompts.md#meadow_t8_3) |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Старый энт-пастырь | босс-контроллер | корни из земли, призыв шипней, медленный но опасный | огромный древень с лицом, мох, гнёзда на ветвях | древо-сердце | — | [Промпт](MonsterRosterPrompts.md#meadow_t9_1) |
| 2 | Луговой великан-жнец | босс-дамагер | широкие атаки косой, сносит группу | великан в рваной накидке с огромной косой | жнивьё/руины амбара | — | [Промпт](MonsterRosterPrompts.md#meadow_t9_2) |
| 3 | Королева роев | босс-призыватель | постоянно спавнит роевых, уязвима в паузы | получеловек-пчела с короной из янтаря | гигантский улей | — | [Промпт](MonsterRosterPrompts.md#meadow_t9_3) |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Златорогий титан-бык | апекс-бродяга | сокрушительные рывки, тяжёлый топот, ярость на низком HP | гигантский бык с золотыми рогами и рунами | священная роща (редкий) | — | [Промпт](MonsterRosterPrompts.md#meadow_t10_1) |
| 2 | Буря над жнивьём | апекс-элементаль | вихрь, метает обломки, меняет позицию | живой торнадо с соломой и молниями внутри | открытое поле (ивент) | — | [Промпт](MonsterRosterPrompts.md#meadow_t10_2) |
| 3 | Древний курганный страж | апекс-нежить | призывает павших, тяжёлые удары, аура страха | каменный богатырь-нежить с зелёным огнём в глазах | курган (якорь) | — | [Промпт](MonsterRosterPrompts.md#meadow_t10_3) |

## Биом: Тёмный лес (`dark_forest`)

Характер: гнилая хвоя, корни, грибы, туман, сумрак.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Грибной шмыг | мелкий ядозник | плюётся спорами, убегает | маленький грибной гуманоид с пятнистой шляпкой | грибницы | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mushroom_sprout/enemy_mushroom_sprout_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mushroom_sprout/enemy_mushroom_sprout_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t1_1) |
| 2 | Корнеплут | засадник | цепляет корнем из земли, слабый урон | оживший корень с одним глазом | корни деревьев | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t1_2) |
| 3 | Ночной мотылёк | раздражитель | ослепляющая пыльца, низкий урон | большой мотылёк с узорами-черепами | светящиеся поляны | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t1_3) |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Волчонок-тенелап | стаейный преследователь | быстрые укусы, окружает | тёмный волчонок с длинными тенями от лап | волчье логово | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t2_1) |
| 2 | Лесной паучок-норник | засадник/замедление | короткая паутина, укус | малый паук мшистого цвета | норы у корней | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t2_2) |
| 3 | Шёпотная тень | психический вредитель | снижает мораль рядом, почти не дерётся | полупрозрачная тень с белыми глазами | старые пни | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t2_3) |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Гоблин-отступник | пеший стрелок | стреляет из лука, убегает при сближении | грязный гоблин-дезертир с рваным луком | стоянка отступников | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t3_1) |
| 2 | Гнилостный грибень | ядовитая мина | взрывается спорами при смерти/сближении | пузатый гриб с трещинами и газом | грибные поля | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t3_2) |
| 3 | Лесной вор-слизень | клейкий контроль | замедляет слизью, ворует темп боя | чёрно-зелёный слизень с костями внутри | сырые ложбины | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_slime/enemy_bone_slime_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_slime/enemy_bone_slime_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t3_3) |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Паук-ткач | контроллер | ставит паутину, ловит одиночек | паук с узорчатым брюшком и длинными лапами | паутинные деревья | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t4_1) |
| 2 | Бешеный барсук | агрессивный танк-мини | вгрызается, высокий урон для тира, стойкий | растрёпанный барсук с пеной у пасти | барсучьи норы | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t4_2) |
| 3 | Теневой лучник | дальний дамагер | стреляет из темноты, меняет позицию | эльфоподобный скелет/теневой лучник в плаще | засады | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_shadow_archer/enemy_shadow_archer_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_shadow_archer/enemy_shadow_archer_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t4_3) |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Лесной волколак | охотник | рывок из невидимости/кустов, кровотечение | волк-перевертыш с рваными бинтами | логово волколака | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t5_1) |
| 2 | Мшистый троллик | живучий боец | бьёт дубиной, реген вне огня слабая | малый тролль, покрытый мхом и грибами | овраг | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t5_2) |
| 3 | Ведьмин фамильяр-кот | маг-огонь/страх | огненная царапина, пугающий шип | чёрный кот с рогами и угольными глазами | ведьмина хижина | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t5_3) |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Древесный паук-охотник | элитный засада | прыжок сверху, яд, паутина | большой паук с корой на панцире | кроны | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t6_1) |
| 2 | Гнилой энтинг | контроллер зоны | корни, замедление, призыв грибков | малое дерево-нежить с грибами | гнилая роща | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_rot_sapling/enemy_rot_sapling_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_rot_sapling/enemy_rot_sapling_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t6_2) |
| 3 | Теневой медведь | тяжёлый брутал | оглушающий удар лапой, рычит | медведь с чёрным дымом из шерсти | берлога | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t6_3) |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Паучья матрона | мини-босс | призыв паучков, сильная паутина, яд | огромная паучиха с яйцевым мешком | паучье гнездо | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t7_1) |
| 2 | Лесной вурдалак | быстрый убийца | скачки, разрывает, боится огня | длиннорукий упырь с зелёной кожей | кладбище в лесу | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t7_2) |
| 3 | Друид-отступник | маг/призыватель | шипы лоз, лечит зверей | человек в коре и оленьем черепе | каменный круг | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_druid/enemy_fallen_druid_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_fallen_druid/enemy_fallen_druid_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t7_3) |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Старый волчий альфа | лидер стаи | бафает волков, вызывает вой, опасный в стае | огромный седой волк со шрамами и рунами | альфа-логово | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t8_1) |
| 2 | Тёмный энт | босс-танк | корни, сокрушение, высокая живучесть | чёрное дерево с красной смолой | древняя чаща | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t8_2) |
| 3 | Болотная ламия (лесная) | контроль/яд | парализующий взгляд, хвост-хлыст | женщина-змея в мху и лишайниках | заросший пруд | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t8_3) |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Леший-страж | босс-локальный | меняет тропы (ловушки), призывает зверей | огромный леший из корней и черепов | сердце леса | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t9_1) |
| 2 | Король пауков | босс-засадник | массовая паутина, прыжки, яд | гигантский паук с короной хитина | паучья бездна | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_crowned_spider/enemy_crowned_spider_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_crowned_spider/enemy_crowned_spider_preview.png) | [Промпт](MonsterRosterPrompts.md#dark_forest_t9_2) |
| 3 | Ночной охотник-безликий | босс-ассасин | невидимость, казнь ослабленных | тёмный силуэт в плаще, светящиеся глаза | руины в лесу | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t9_3) |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Древний лесной дракончик | апекс | ядовитое дыхание, полёт, паника | небольшой дракон цвета гнили и мха | ущелье в чаще (редкий) | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t10_1) |
| 2 | Чёрный олень-дух | апекс-дух | проклятие, призыв теней, быстрые рывки | огромный олень с чёрными рогами и туманом | священная поляна | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t10_2) |
| 3 | Матерь грибницы | апекс-колония | споры, порождения, контролирует зону | гигантская грибная матка с щупальцами мицелия | грибное сердце | — | [Промпт](MonsterRosterPrompts.md#dark_forest_t10_3) |

## Биом: Топь (`bog`)

Характер: болото, торф, тина, камыши, ядовитые испарения.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Пиявка-туманница | высасывание | цепляется и сосёт HP | толстая пиявка с бледной кожей | топкие лужи | — | [Промпт](MonsterRosterPrompts.md#bog_t1_1) |
| 2 | Торфяная жаба | прыгун | прыжок и липкий язык | бородавчатая жаба цвета торфа | кочки | — | [Промпт](MonsterRosterPrompts.md#bog_t1_2) |
| 3 | Комар-болотник | роевой раздражитель | мелкий урон, отвлекает | длинноногий комар с мутными крыльями | стоячая вода | — | [Промпт](MonsterRosterPrompts.md#bog_t1_3) |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Грязевой скользун | засадник | вытягивает из грязи, замедляет | скользкая амфибия с плавниками | грязевые ямы | — | [Промпт](MonsterRosterPrompts.md#bog_t2_1) |
| 2 | Болотный пёс | охотник стаей | гонит по топи, кусает | мокрый одичалый пёс в тине | тропы по кочкам | — | [Промпт](MonsterRosterPrompts.md#bog_t2_2) |
| 3 | Споровой куст | стационарная ловушка | облако спор при приближении | куст с пузырями спор | заросли | — | [Промпт](MonsterRosterPrompts.md#bog_t2_3) |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Утопленник-бродяга | нежить-медляк | хватает и тянет, медленный | раздувшийся утопленник в водорослях | берега топей | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_drowned_one/enemy_drowned_one_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_drowned_one/enemy_drowned_one_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t3_1) |
| 2 | Болотная змея | ядовитый дуэлянт | быстрый укус, яд | тёмная змея с жёлтыми полосами | камыши | — | [Промпт](MonsterRosterPrompts.md#bog_t3_2) |
| 3 | Грязекраб | броня/засада | щёлкает клешнями, прячется в грязи | краб покрытый илом | илистые отмели | — | [Промпт](MonsterRosterPrompts.md#bog_t3_3) |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Жабоглот | контроль | проглатывает/оглушает рывком языка | огромная жаба с мешком-горлом | топь | — | [Промпт](MonsterRosterPrompts.md#bog_t4_1) |
| 2 | Торфяной голем | танк | медленный, вязкий, разваливается на части | глиняно-торфяной голем | торфяники | — | [Промпт](MonsterRosterPrompts.md#bog_t4_2) |
| 3 | Ведьма кочек | маг яда | лужи кислоты, проклятие | ведьма с фонарём из черепа | хижина на сваях | — | [Промпт](MonsterRosterPrompts.md#bog_t4_3) |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Болотный тролль | реген танк | тяжёлые удары, реген в воде/топи | тролль с водорослями и рыбьими костями | троллья яма | — | [Промпт](MonsterRosterPrompts.md#bog_t5_1) |
| 2 | Илистый элементаль | контроль местности | создаёт топкие зоны, бьёт волной грязи | живой ком грязи и камыша | глубокая топь | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mud_elemental/enemy_mud_elemental_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_mud_elemental/enemy_mud_elemental_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t5_2) |
| 3 | Ночной цапле-бестия | прыгун-убийца | быстрый клюв, кровотечение | гигантская цапля с чёрными перьями | гнездо в камышах | — | [Промпт](MonsterRosterPrompts.md#bog_t5_3) |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Топляной рыцарь | тяжёлая нежить | меч и якорь, тащит вниз | утонувший рыцарь в ржавчине | затонувшая баржа | — | [Промпт](MonsterRosterPrompts.md#bog_t6_1) |
| 2 | Змеелюд-охотник | метатель/яд | копья с ядом, быстрый | ящеролюд с болотными узорами | деревня змеелюдов | — | [Промпт](MonsterRosterPrompts.md#bog_t6_2) |
| 3 | Гниющий древень | зональный контроль | корни из воды, споры | полузатонувшее дерево-нежить | мертвый лес | — | [Промпт](MonsterRosterPrompts.md#bog_t6_3) |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Гидра-малютка | мини-босс | несколько атак, отрастает реакция (усиление) | двухголовая болотная гидра | гнездо гидры | — | [Промпт](MonsterRosterPrompts.md#bog_t7_1) |
| 2 | Чёрный шаман болот | призыватель | призывает утопленников, проклятья | шаман в маске из рыбьих костей | тотем | — | [Промпт](MonsterRosterPrompts.md#bog_t7_2) |
| 3 | Топезавр | брют/рывок | выпрыгивает из воды, ломает строй | крокодилоподобный ящер с шипами | глубокий омут | — | [Промпт](MonsterRosterPrompts.md#bog_t7_3) |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Болотная вдова | элитный паук/яд | паутина + сильный яд | огромный чёрный паук с болотным мхом | паутина в камышах | — | [Промпт](MonsterRosterPrompts.md#bog_t8_1) |
| 2 | Костяной дракончик болот | летающий яд | ядовитое облако, пикирование | костлявый дракончик с болотной слизью | костяная груда | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_dragonkin/enemy_bone_dragonkin_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bone_dragonkin/enemy_bone_dragonkin_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t8_2) |
| 3 | Утопший великан | босс-танк | волны, захват, огромный HP | гигантский утопленник с цепями | затонувший храм | — | [Промпт](MonsterRosterPrompts.md#bog_t8_3) |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Хозяйка топи | босс-маг | туман, иллюзии, призыв тварей | призрачная женщина из тумана и воды | сердце топи | — | [Промпт](MonsterRosterPrompts.md#bog_t9_1) |
| 2 | Трёхглавый жабоглав | босс-берсерк | три типа атак (язык/прыжок/токсин) | огромная жаба с тремя головами | царская кочка | — | [Промпт](MonsterRosterPrompts.md#bog_t9_2) |
| 3 | Чумной колосс | босс-яд | аура болезни, выбросы гнили | огромный голем из гниющих туш и торфа | гнилой остров | — | [Промпт](MonsterRosterPrompts.md#bog_t9_3) |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Древний болотный дракон | апекс | кислотное дыхание, полёт, паника | огромный дракон с водорослями и рогами | затопленное логово | — | [Промпт](MonsterRosterPrompts.md#bog_t10_1) |
| 2 | Кракен топей | апекс-засада | щупальца из воды, утягивает | щупальцевое чудовище из чёрной воды | бездна | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bog_kraken/enemy_bog_kraken_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_bog_kraken/enemy_bog_kraken_preview.png) | [Промпт](MonsterRosterPrompts.md#bog_t10_2) |
| 3 | Лич-болотник | апекс-некромант | поднимает утопленников, проклятья | скелет-мага в иле с зелёным филактерием | погребённая часовня | — | [Промпт](MonsterRosterPrompts.md#bog_t10_3) |

## Биом: Каменистый кряж (`rocky_ridge`)

Характер: скалы, осыпи, ветер, сухие кусты, руины.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Камнепадный краб | броня | щипает, прячется в панцирь | малый краб с каменным панцирем | щели | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t1_1) |
| 2 | Горный козлёнок-рогач | таран | разбег и бодок | козлик с большими рогами | тропы | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t1_2) |
| 3 | Пыльный скорпион | яд | укус+жало, засада | бледный скорпион под цвет камня | под камнями | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t1_3) |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Скальный ястреб | воздух | пикирование, кража внимания | ястреб с каменным оперением | карнизы | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t2_1) |
| 2 | Осадный гоблин-метатель | дальний | кидает камни | гоблин с пращой и мешком камней | засада | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t2_2) |
| 3 | Пещерная крыса-камнеед | стаейная | кусает, грызёт | крыса с каменными зубами | норы | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t2_3) |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Гарпия кряжа | воздушный контроль | сбивает с позиции, когти | гарпия с серыми крыльями | гнездо | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t3_1) |
| 2 | Каменный голем-малый | танк | медленный, крепкий | малый голем из валунов | осыпь | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t3_2) |
| 3 | Бандит-арбалетчик | дальний | болты, отступление | бандит в плаще цвета скал | укрытие | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t3_3) |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Рогатый ящер | охотник | рывок, укус | ящер с костяными рогами | тёплые камни | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t4_1) |
| 2 | Орк-разведчик | пехота | рубящий удар, клич | худой орк с топором | стоянка | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t4_2) |
| 3 | Эхо-летучка | роевая | оглушающий писк, мелкий урон | летучие мыши серого цвета | пещера | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t4_3) |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Огр-камнелом | брют | удар дубиной, сбивает | огр с каменной дубиной | пещера огра | [sheet](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_ogre_flame/enemy_ogre_flame_sheet.png) · [preview](../../../art/generated/incoming_gk_arts_reserv/sliced/enemy_ogre_flame/enemy_ogre_flame_preview.png) | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t5_1) |
| 2 | Горная химера-лайт | смешанный урон | прыжок и ядовитый хвост | маленькая химера с козлиной головой | гнездо | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t5_2) |
| 3 | Рунный скорпион | элитный яд | сильный яд, броня | скорпион с рунами на панцире | руины | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t5_3) |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Василиск-щенок | окаменяющий взгляд (дебафф) | замедляет/«каменеет» кратко | ящер с каменным гребнем | расщелина | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t6_1) |
| 2 | Каменный тролль | танк/реген | тяжёлые удары, слабая реген | тролль с каменной кожей | трещина | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t6_2) |
| 3 | Орочий берсерк | урон | двойной удар, ярость | орк без брони с двумя топорами | лагерь | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t6_3) |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Гарпия-матриарх | мини-босс воздух | призыв гарпий, пикирование | крупная гарпия с костяной короной | высокое гнездо | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t7_1) |
| 2 | Скальный циклоп | брют | камнемёт, топот | циклоп с поясом из валунов | плато | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t7_2) |
| 3 | Голем-страж руин | танк | щитовая стена, удар | рунический голем | руины | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t7_3) |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Мантикора | охотник-элита | шипы хвостом, прыжок | лев с крыльями и скорпионьим хвостом | утёс | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t8_1) |
| 2 | Орочий шаман | маг/баф | молния, баф орков | орк-шаман с тотемом | лагерь | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t8_2) |
| 3 | Каменный червь | засада | выпрыгивает из земли, проглатывает | огромный червь с каменными сегментами | тоннель | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t8_3) |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Эттин (двухголовый) | босс-брют | две атаки, широкие удары | двухголовый великан в лохмотьях | пещера | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t9_1) |
| 2 | Древний василиск | босс-контроль | окаменение, хвост | большой василиск с сияющими глазами | зал статуй | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t9_2) |
| 3 | Повелитель гарпий | босс-воздух | буря, призыв, пикирования | крылатый humanoid с копьём | пик | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t9_3) |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Горный дракон | апекс | огонь/камни, полёт | дракон цвета базальта | вулканическая пещера | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t10_1) |
| 2 | Каменный титан | апекс-танк | землетрясение, валуны | огромный человек из скал | разлом | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t10_2) |
| 3 | Громовой грифон-король | апекс-скорость | молниеносные атаки, рывки | гигантский грифон с грозовой гривой | вершина | — | [Промпт](MonsterRosterPrompts.md#rocky_ridge_t10_3) |

## Биом: Старая дорога (`old_road`)

Характер: разбитый тракт, обочины, остатки повозок, засады.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Дорожная крыса | мелкий вредитель | кусает, ворует мелочь | грязная крыса с лоскутом | обочина | — | [Промпт](MonsterRosterPrompts.md#old_road_t1_1) |
| 2 | Бродячая собака | охранник | лай, укус | тощая собака | станция | — | [Промпт](MonsterRosterPrompts.md#old_road_t1_2) |
| 3 | Карманник-бегун | человек-моб | бросает камень, убегает | мелкий вор в капюшоне | засада | — | [Промпт](MonsterRosterPrompts.md#old_road_t1_3) |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Разбойник-пращник | дальний | камни из пращи | бандит с пращой | кусты у дороги | — | [Промпт](MonsterRosterPrompts.md#old_road_t2_1) |
| 2 | Одичалый мул | нейтрал/опасный | лягается, паникует | грязный мул с поклажей | бродячий | — | [Промпт](MonsterRosterPrompts.md#old_road_t2_2) |
| 3 | Дорожный паук | засада | укус, паутина слабая | паук под камнями | обочина | — | [Промпт](MonsterRosterPrompts.md#old_road_t2_3) |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Разбойник-лучник | дальний | стреляет, держит дистанцию | лучник в кожаном жилете | лагерь | — | [Промпт](MonsterRosterPrompts.md#old_road_t3_1) |
| 2 | Браконьер с капканами | контроль | ставит капкан, нож | охотник с капканами | засада | — | [Промпт](MonsterRosterPrompts.md#old_road_t3_2) |
| 3 | Гончая следопыта | быстрый преследователь | догоняет, кусает | тренированная гончая | отряд | — | [Промпт](MonsterRosterPrompts.md#old_road_t3_3) |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Наёмник-мечник | пехота | щит/меч, дисциплина | наёмник с потрёпанным щитом | патруль | — | [Промпт](MonsterRosterPrompts.md#old_road_t4_1) |
| 2 | Повозочный голем | танк-объект | таранит, медленный | ожившая сломанная повозка | заброшенная повозка | — | [Промпт](MonsterRosterPrompts.md#old_road_t4_2) |
| 3 | Ворон-падальщик | воздух | клюёт ослабленных | большой ворон | столбы | — | [Промпт](MonsterRosterPrompts.md#old_road_t4_3) |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Капитан разбойников | лидер | бафает бандитов, свист | бандит с перьями и саблей | лагерь | — | [Промпт](MonsterRosterPrompts.md#old_road_t5_1) |
| 2 | Рыцарь-дезертир | тяжёлый боец | броня, тяжёлый удар | рыцарь в грязном плаще | сторожка | — | [Промпт](MonsterRosterPrompts.md#old_road_t5_2) |
| 3 | Бешеный пёс войны | элитная собака | рывок, кровотечение | мастиф в шипастом ошейнике | конура | — | [Промпт](MonsterRosterPrompts.md#old_road_t5_3) |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Арбалетчик наёмников | дальний элитный | пробивает броню | арбалетчик в кольчуге | засада | — | [Промпт](MonsterRosterPrompts.md#old_road_t6_1) |
| 2 | Дорожный тролль | танк | берёт плату/бьёт дубиной | толстый тролль под мостом | мост | — | [Промпт](MonsterRosterPrompts.md#old_road_t6_2) |
| 3 | Призрачный путник | нежить | морозящий удар, страх | призрак путешественника | перекрёсток | — | [Промпт](MonsterRosterPrompts.md#old_road_t6_3) |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Чёрный рыцарь-разбойник | мини-босс | тяжёлые комбо, контратака | рыцарь в чёрной броне | блокпост | — | [Промпт](MonsterRosterPrompts.md#old_road_t7_1) |
| 2 | Шаман дороги | маг | дым, огонь, тотем | шаман с дорожными амулетами | повозка-штаб | — | [Промпт](MonsterRosterPrompts.md#old_road_t7_2) |
| 3 | Боевой кабан наёмников | таран | разгон, используется как оружие | кабан в упряжи с шипами | загон | — | [Промпт](MonsterRosterPrompts.md#old_road_t7_3) |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Капитан стражи-некромант | призыватель | поднимает павших стражников | офицер-нежить с посохом | форт | — | [Промпт](MonsterRosterPrompts.md#old_road_t8_1) |
| 2 | Катапультный голем | дальний танк | метает камни | грубый голем с коромыслом | осадная точка | — | [Промпт](MonsterRosterPrompts.md#old_road_t8_2) |
| 3 | Охотник за головами | ассасин | метки, высокий урон по цели | охотник в маске с арбалетом | лагерь | — | [Промпт](MonsterRosterPrompts.md#old_road_t8_3) |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Герцог-разбойник | босс-лидер | созывает волну, дуэль | богато одетый главарь на коне/пеший | укреплённый лагерь | — | [Промпт](MonsterRosterPrompts.md#old_road_t9_1) |
| 2 | Призрачная карета | босс-объект | давит, призывает призраков | чёрная карета с призрачными лошадьми | ночная дорога | — | [Промпт](MonsterRosterPrompts.md#old_road_t9_2) |
| 3 | Дорожный великан | босс-брют | кидает камни/повозки | великан в цепях | завал | — | [Промпт](MonsterRosterPrompts.md#old_road_t9_3) |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Король дороги (апекс) | апекс-лидер | армия, тактика, бафы | легендарный разбойный король в трофейной броне | крепость на тракте | — | [Промпт](MonsterRosterPrompts.md#old_road_t10_1) |
| 2 | Железный дракон повозок | апекс-конструкт | огонь, таран, броня | дракон из железа и повозок | мастерская | — | [Промпт](MonsterRosterPrompts.md#old_road_t10_2) |
| 3 | Чёрный всадник | апекс-охотник | неотвратимая погоня, страх | всадник без головы/в чёрных доспехах | перекрёсток ночью | — | [Промпт](MonsterRosterPrompts.md#old_road_t10_3) |

## Биом: Скалистый обрыв (`rock_cliff`)

Характер: вертикали, пещеры, гнёзда, обваленные уступы.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Скальный сверчок | мелкий | прыжок, звук | каменистый сверчок | щели | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t1_1) |
| 2 | Каменная ящерица | засада | укус, быстрый рывок | серая ящерица | тёплые камни | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t1_2) |
| 3 | Птенец-клекотун | воздух | пикирует слабо | птенец с острым клювом | гнездо | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t1_3) |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Горный козёл | таран | сбивает с уступа | козёл с большими рогами | тропа | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t2_1) |
| 2 | Скальная змея | яд | укус, прячется | змея цвета сланца | расщелины | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t2_2) |
| 3 | Ворон-скалолаз | воздух | клюёт, отвлекает | чёрный ворон с белым пятном | карниз | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t2_3) |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Летучая мышь-кровосос | роевая | высасывает, мешает | красноглазая летучая мышь | пещера | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t3_1) |
| 2 | Оползневый краб | танк-мини | броня, клешни | краб с валуном на спине | осыпь | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t3_2) |
| 3 | Гоблин-верхолаз | засада | кидает камни сверху | гоблин с крюком | уступ | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t3_3) |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Гарпия-скальница | воздух | когти, сброс | гарпия с пыльными крыльями | гнездо | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t4_1) |
| 2 | Пещерный паук | яд/засада | прыжок из трещины | бледный паук | пещера | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t4_2) |
| 3 | Камнеёж | броня | катается, таран | ёж с каменными иглами | осыпь | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t4_3) |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Скаловый орёл | воздух-элита | пикирование, захват | огромный орёл | гнездо | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t5_1) |
| 2 | Огр-скалогром | брют | швыряет камни | огр с каменной кирасой | пещера | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t5_2) |
| 3 | Базальтовый элементаль-малый | танк | удар, броня | малый элементаль из базальта | жила | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t5_3) |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Мантикор-отросток | охотник | шипы, прыжок | малый мантикор | гнездо | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t6_1) |
| 2 | Тролль-пещерник | реген | давит в узком проходе | бледный пещерный тролль | пещера | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t6_2) |
| 3 | Грифон-молодой | скорость | рывок, когти | молодой грифон | насест | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t6_3) |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Каменный гигант-страж | мини-босс | валуны, блокирует проход | гигант из плитняка | перевал | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t7_1) |
| 2 | Виверна-скальница | яд/воздух | ядовитый укол, полёт | виверна с каменной чешуёй | пик | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t7_2) |
| 3 | Шаман ветра | маг | сдувает, молнии | горный шаман с перьями | алтарь | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t7_3) |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Королевский грифон | элита воздух | комбо когти/клюв | большой грифон с бронзовым оперением | гнездо | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t8_1) |
| 2 | Обсидиановый червь | засада/броня | прорыв сквозь камень | червь с обсидиановыми пластинами | тоннель | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t8_2) |
| 3 | Гарпия-буревестница | контроль | ветер, сброс с уступа | гарпия с синими перьями | карниз | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t8_3) |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Старый циклоп-камнетёс | босс | метает глыбы, топот | циклоп-ремесленник с молотом | мастерская в скале | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t9_1) |
| 2 | Скальная виверна-матриарх | босс воздух | яд, пикирование, зов | огромная виверна | вершина | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t9_2) |
| 3 | Элементаль обвала | босс-местность | обрушивает уступы, волна камней | живой оползень с ядром | обвал | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t9_3) |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Ассеты (git) | Промпт |
|---:|---|---|---|---|---|---|---|
| 1 | Древний скальный дракон | апекс | огненно-каменное дыхание, террор | дракон вросший в скалу | вулканический пик | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t10_1) |
| 2 | Титан вершины | апекс | землетрясение, молнии | огромный титан с рогами из скал | вершина мира | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t10_2) |
| 3 | Феникс пепельного утёса | апекс-редкий | огонь, возрождение/ярость (ивент) | огненная птица с лавовыми перьями | кратер (редкий) | — | [Промпт](MonsterRosterPrompts.md#rock_cliff_t10_3) |
