# Арты из `C:\Goblin-king\art\concepts\Картиночки` — соответствие игровым объектам

25 PNG 1024×1024 (RGB, серый фон) скопированы в `art/concepts/Картиночки/` (сырьё, в git не коммитится). Ниже — к какому игровому объекту относится каждый файл.

## Внедрение в проект

Арты разрезаны скриптом `tools/art/extract_kartinochki_art.py` и внедрены в игру; исходники лежат в `art/concepts/Картиночки/` (в git), манифест соответствий — `assets/kartinochki_manifest.json`.

- **Персонажи (7 листов 4×4, клетка 128×128, 512×512 RGBA):** `assets/sprites/humans/<id>/<id>_sheet.png` + `_sheet.json` + `_preview.png`, общий превью — `assets/sprites/humans/preview.png`. Записи добавлены в `assets/sprites/manifest.json` (категория `humans`), `SpriteStorage.category_for()` понимает `royal_guard_*` и `villager_*`.
  - `royal_guard_swordsman`, `royal_guard_captain`, `royal_guard_crossbowman`, `royal_guard_standard_bearer` → `scripts/human_soldier.gd` (`ART_SHEETS`, анимации idle/move/attack или shoot, разворот по `_facing`; fallback — старая процедурная отрисовка).
  - `villager_farmer`, `villager_woman`, `villager_elder` → `scripts/villager.gd` (фермер/крестьянка чередуются по `_index`, староста — `_art_key="elder"`; анимации ходьбы/работы/боя/бегства, fallback — процедурная отрисовка).
- **Деревни (6 текстур 384×384 RGBA):** `assets/textures/villages/village_simple.png`, `village_rich.png`, `village_forest.png`, `village_simple_destroyed.png`, `village_rich_destroyed.png`, `village_forest_destroyed.png`, превью — `assets/textures/villages/preview.png`. `scripts/village.gd` выбирает текстуру по `is_rich`/`village_type` и состоянию `LOOTED`/`RECOVERING` (разрушенная), рисует её вместо процедурных домиков и оставляет сверху маркер тревоги и подпись «РАЗГРАБЛЕНО / ВОССТАНОВЛЕНИЕ»; процедурная отрисовка осталась fallback.
- **Предметы и маркеры (12 текстур 128×128 RGBA):** `assets/textures/items/` — `gold_pile.png`, `gold_coin.png`, `drum.png`, `meat.png`, `ration.png`, `wild_herb.png`, `wild_mushroom.png`, `stone.png`, `bounty.png`, `bounty_lair.png`, `explore_flag.png`, `village_raid.png`, превью — `assets/textures/items/preview.png`. `scripts/stimulus.gd` (`_art_tex()`, `_draw_art()`) использует их для `GOLD` (монета-приманка `is_lure` vs горка), `FOOD` (`meat` / `ration` / `wild`: грибы vs травы), `DRUM`, `STONE`, `BOUNTY` (звезда на врага vs кольцо на логово), `EXPLORE`, `VILLAGE_RAID`; `WHIP` и `FLAG` остаются процедурными. Для диких источников `main.gd` выставляет `source_type="mushroom"/"herb"`.

## Сводка

| Группа | Файлов | Что это |
|---|---:|---|
| Королевская стража (`HumanSquad` / `HumanSoldier`) | 4 | капитан, мечник (`spearman`), арбалетчик, знаменосец |
| Жители деревни (`Village` / `Villager`) | 3 | крестьянка, крестьянин-пахарь, староста |
| Деревни (`Village`) | 6 | 3 целых (простая, богатая, лесная заимка) + 3 разрушенных |
| Предметы, стимулы и маркеры (`Stimulus`) | 12 | еда/мясо/травы/грибы, золото, барабан, камни, награда, разведка, грабёж |

## Королевская стража — `scripts/human_squad.gd`, `scripts/human_soldier.gd`

| # | Файл | Игровой объект | Привязка в коде | Промпт |
|---:|---|---|---|---|
| 21 | `cde4ca0a-9cf7-4043-b685-8ca9d38eb66d.png` | **Мечник королевской стражи** (линейный боец, синий круглый щит с короной, меч) | `HumanSoldier.Role.SPEARMAN`, `role_key="spearman"` | `docs/prompts/humans/royal_guard/swordsman.md` |
| 11 | `78fa448c-f0c7-45ce-bfe4-9b2602cecaa2.png` | **Капитан карателей** (алый плюмаж, синий плащ с золотой каймой, меч) | `HumanSoldier.Role.CAPTAIN`, `role_key="captain"` | `docs/prompts/humans/royal_guard/captain.md` |
| 16 | `a348fb71-2b1d-4709-919a-0692e126c886.png` | **Арбалетчик карателей** | `HumanSoldier.Role.CROSSBOWMAN`, `role_key="crossbowman"` | `docs/prompts/humans/royal_guard/crossbowman.md` |
| 2 | `1860876e-3c0f-4fac-a51a-b06d755db79c.png` | **Знаменосец карателей** (синее знамя с короной) | `HumanSoldier.Role.STANDARD`, `role_key="standard"`; аура +1 брони | `docs/prompts/humans/royal_guard/standard_bearer.md` |

## Жители деревни — `scripts/village.gd`, `scripts/villager.gd`

| # | Файл | Игровой объект | Привязка в коде | Промпт |
|---:|---|---|---|---|
| 4 | `38e321fb-ae60-4249-bb2d-3f7273a59b18.png` | **Крестьянин-пахарь** (шляпа, вилы) | `Villager.ROLE_PEASANT` (`role="peasant"`) | `docs/prompts/humans/peasants/farmer.md` |
| 0 | `0b09975d-2f55-4032-ad7a-0ac8cb379488.png` | **Крестьянка** (платок/пучок, передник, корзина) — визуальный вариант крестьянина | `Villager.ROLE_PEASANT` (вариант внешности) | `docs/prompts/humans/peasants/woman.md` |
| 23 | `ea5707fb-c31e-4aab-bc44-426af53cc7c3.png` | **Староста** (седой, с посохом) | `Villager.ROLE_ELDER` (`role="elder"`) | `docs/prompts/humans/peasants/elder.md` |

> Отдельного листа «ополченец» среди 25 артов нет; в бою ополчение собирается из `ROLE_PEASANT`, поэтому визуально это крестьянин/крестьянка (при необходимости можно использовать позы борьбы/бегства из их листов).

## Деревни — `scripts/village.gd`, `scripts/main.gd` (`_spawn_villages`)

| # | Файл | Игровой объект | Привязка в коде / биом | Промпт |
|---:|---|---|---|---|
| 7 | `4572bf10-d7a0-4b1f-b5f6-e4fd2af1b5af.png` | **Простая деревня, целая** (луг / старая дорога: 4 дома, амбар, грядка, колодец, куры, стог) | `village_type="meadow"`, `is_rich=false`; 4 дома/3 грядки | `village.md` — «деревня (луг / старая дорога)» |
| 22 | `d72628f0-b250-419e-8266-42d821697a47.png` | **Богатая придорожная деревня, целая** (черепичный амбар с флюгером, товары, цветник) | `village_type="old_road"`, `is_rich=true`; 6 домов/4 грядки, ×1.5 добычи и злости | `village.md` — «богатая придорожная деревня» |
| 24 | `f8f3a498-6c82-4cb0-bf08-9d7a077b216f.png` | **Лесная заимка, целая** (тёмная зелень, мох, грибы, приглушённые тона) | `village_type="dark_forest"`, `is_rich=false`; 2 дома/2 грядки | `village.md` — «лесная заимка» |
| 20 | `ca8bcef0-567a-4e54-a57a-fd3710d99804.png` | **Разрушенная лесная заимка** (обгоревшие крыши, дым, мох и грибы) | `VillageState.LOOTED` / `RECOVERING`, `village_type="dark_forest"` | `village.md` — «разрушенная лесная заимка» |
| 13 | `88762011-2a05-46be-bb7b-71960327b4b8.png` | **Разрушенная богатая деревня** (черепица, флюгер, сгоревшая повозка/товары, дым) — *см. примечание* | `LOOTED`/`RECOVERING`, `is_rich=true` | `village.md` — «разрушенная богатая придорожная деревня» |
| 17 | `b0648e73-a103-4d79-8e6d-e47f294d23db.png` | **Разрушенная простая деревня** (обгоревшие дома, сорванные крыши, дым) — *см. примечание* | `LOOTED`/`RECOVERING`, обычная | `village.md` — «разрушенная простая деревня» |

**Примечание по #13 и #17:** изображения почти одинаковы (оба — тёмное пепелище с черепичным амбаром и флюгером). По порядку генерации и формулировке задачи (#13 раньше, #17 позже) принято: **#13 — разрушенная богатая, #17 — разрушенная простая**. Если задумывалось наоборот (или #17 — альтернативный вариант богатой) — скажи, поправлю маппинг.

## Предметы, стимулы и маркеры — `scripts/stimulus.gd`, `scripts/meat_drops.gd`, `scripts/main.gd`

| # | Файл | Игровой объект | Привязка в коде | Промпт |
|---:|---|---|---|---|
| 19 | `c035d1f4-c5fd-4924-b157-84303f5654c0.png` | **Походный паёк / рацион** (хлеб, колбаса, сыр, лук в тряпице) | `StimulusType.FOOD`, `food_kind="ration"`, стимул `H` | `docs/prompts/items/food.md` — рацион |
| 5 | `3cbc40bf-321d-4ad7-99cd-a25fe24c556a.png` | **Мясо с косточкой** (крупная/средняя порция) | `StimulusType.FOOD`, `food_kind="meat"`, `portion="medium"/"large"` (M1) | `docs/prompts/items/meat.md` |
| 14 | `8f03dab4-995b-4ad7-8258-f58f4800386b.png` | **Лесные грибы** | `StimulusType.FOOD`, `food_kind="wild"`, биом `dark_forest` | `docs/prompts/items/food.md` — грибы |
| 9 | `66b0db4b-3e31-4289-b8d3-cbd7e683d2be.png` | **Болотные травы** (пучок с цветками) | `StimulusType.FOOD`, `food_kind="wild"`, биом `bog` | `docs/prompts/items/food.md` — травы |
| 12 | `7a1c1f2a-9428-4dce-abb1-98cb981fbb2a.png` | **Золотая монета с короной** — приманка `G` / иконка казны | `StimulusType.GOLD` (`is_lure=true`, `amount=0`), `G`; UI `action_gold_lure` | `docs/prompts/items/gold.md` — монета-приманка |
| 1 | `1252599c-b64f-434a-8340-1111524af0fe.png` | **Горка золота с мешком** — клад/дроп/казна | `StimulusType.GOLD` (клады/дроп), `_spawn_gold_stash`, `_spawn_gold_drop` | `docs/prompts/items/gold.md` — горка золота |
| 3 | `1cf74188-d66e-453e-ba8b-d5ab73ab158b.png` | **Гоблинский боевой барабан** (с палочками и дугами звука) | `StimulusType.DRUM`, стимул `B`, радиус 260 | `docs/prompts/items/drum.md` |
| 10 | `760df994-d99f-44a5-98bf-b918b5f82ff4.png` | **Камни** | `StimulusType.STONE`; личный ресурс пеонов (старт 4, до 5), метание | `docs/prompts/items/stone.md` |
| 6 | `440bb87a-d415-42ef-8a8b-b94bfbf76f75.png` | **Награда-звезда с алой печатью** — маркер награды за врага | `StimulusType.BOUNTY`, `T` по врагу; UI `action_bounty` | `docs/prompts/items/bounty_marker.md` — основная звезда |
| 18 | `bef66fa9-5cc3-4125-8704-aa84cb640292.png` | **Награда-звезда в кольце** — маркер награды за логово | `StimulusType.BOUNTY`, `T` по логову (`target_lair`) | `docs/prompts/items/bounty_marker.md` — вариант для логова |
| 15 | `9858d55a-8fb3-4789-9984-ace57df66c88.png` | **Синий флаг разведки** (эмблема-глаз/компас) | `StimulusType.EXPLORE`, стимул `E` | `docs/prompts/items/explore_flag.md` |
| 8 | `5d836ee3-ff19-469a-a6ec-b9f75aca0265.png` | **Красный мешок добычи** — метка «разграбить деревню» | `StimulusType.VILLAGE_RAID`, `T` по деревне | `docs/prompts/items/village_raid_marker.md` |

## Замечания по нарезке (на будущее)

- Листы персонажей (`#0, #2, #4, #11, #16, #21, #23`) — 4×4 (16 кадров) на сером фоне, с тонкой сеткой; подходят под формат AI-листов 4×4, как в `docs/prompts/royal_guard/*` и `peasants/*`.
- Деревни (`#7, #13, #17, #20, #22, #24`) и предметы (`#1, #3, #5, #6, #8–#10, #12, #14, #15, #18, #19`) — одиночные объекты 1024×1024 на ровном сером фоне; для интеграции нужно вырезать фон и уменьшить до игровых размеров (деревни — под 256–512 px, предметы — 64×64, маркеры — 64×64).
- У предметов с бликами/искрами (`#1, #6, #12, #18`) фон и свечение стоит вырезать аккуратно, чтобы на карте не было серых ореолов.
