# Промпты ассетов и интерфейса «Короля Гоблинов»

Все промпты разбиты по юнитам, типам и объектам, чтобы не держать один большой файл. Канонический стиль и негатив — в [style.md](style.md). Исходные исторические подборки остаются в `art/concepts/` и `art/generated/PROMPTS.md` (untracked сырьё), а рабочие промпты для генерации — здесь.

## Как пользоваться

1. Открой [style.md](style.md), возьми мастер-блок стиля, палитру и негатив.
2. Выбери файл нужного юнита/типа/объекта ниже.
3. Собери промпт: `[МАСТЕР-БЛОК] + [ПРОМПТ ИЗ ФАЙЛА] + [НЕГАТИВ]`. В файлах персонажей блок уже встроен — можно копировать целиком.
4. Сначала сгенерируй 3–4 концепта, выбери лучший, потом делай спрайт-лист 4×4 (AI-анимации) или 4×8 (базовые листы).
5. Сырьё складывай в `art/generated/<id>/`, готовые файлы — в `assets/` по путям из `assets/sprites/README.md`.

## Оглавление

### Интерфейс
- [Стартовая страница / Главное меню](ui/main_menu.md) — **актуальный промпт v2**: фон 16:9 в чиби-стиле игры, король на носилках с четырьмя носильщиками, левая треть свободна под панель «Выбор похода», без текста и UI; внедрённый фон — `assets/ui/backgrounds/menu_start_art.png`. **Архив v1:** [menu_variant_a](../../art/concepts/ui_menu/menu_variant_a.png) · [b](../../art/concepts/ui_menu/menu_variant_b.png) · [c](../../art/concepts/ui_menu/menu_variant_c.png) · [d](../../art/concepts/ui_menu/menu_variant_d.png)
- [Игровой HUD](ui/game_hud.md) — HUD в процессе игры, 4 компоновки. **Ассеты:** [ingame_variant_a](../../art/concepts/ui_menu/ingame_variant_a.png) · [b](../../art/concepts/ui_menu/ingame_variant_b.png) · [c](../../art/concepts/ui_menu/ingame_variant_c.png) · [d](../../art/concepts/ui_menu/ingame_variant_d.png)
- [Иконки HUD и спрайты из концептов](ui/icons.md) — что вырезано из концептов, промпты новых иконок и таблица UI-анимаций. **Ассеты:** [preview](../../assets/ui/preview.png) · [ui_manifest.json](../../assets/ui/ui_manifest.json)

### Гоблины (племя игрока)
| Юнит | Файл | Игровой id / роль | Ассеты в git |
|---|---|---|---|
| Король на носилках | [goblins/king.md](goblins/king.md) | `king`, 4×4, 4 направления × idle/move/hurt/rest | [превью](../../assets/sprites/king/king/king_preview.png) · [лист](../../assets/sprites/king/king/king_sheet.png) |
| Пеон | [goblins/peon.md](goblins/peon.md) | `goblin_peon` / `goblin_peon_ai`, стартовый отряд | [лист 4×8](../../assets/sprites/goblins/goblin_peon/goblin_peon_preview.png) · [AI](../../assets/sprites/goblin_peon_ai/preview/contact.png) |
| Носильщик | [goblins/carrier.md](goblins/carrier.md) | `goblin_carrier` / `CARRIER` (визуально пеон) | [лист](../../assets/sprites/goblins/goblin_carrier/goblin_carrier_preview.png) · [кадры пеона](../../assets/sprites/goblin_peon_ai/preview/contact.png) |
| Собиратель | [goblins/gatherer.md](goblins/gatherer.md) | `goblin_gatherer` / `GATHERER` | [лист](../../assets/sprites/goblins/goblin_gatherer/goblin_gatherer_preview.png) · [AI](../../assets/sprites/goblin_gatherer_ai/preview/contact.png) |
| Воин | [goblins/warrior.md](goblins/warrior.md) | `goblin_warrior` / `WARRIOR` | [лист](../../assets/sprites/goblins/goblin_warrior/goblin_warrior_preview.png) · [AI](../../assets/sprites/goblin_warrior_ai/preview/contact.png) |
| Лучник | [goblins/archer.md](goblins/archer.md) | `goblin_archer` / `ARCHER` | [лист](../../assets/sprites/goblins/goblin_archer/goblin_archer_preview.png) · [AI](../../assets/sprites/goblin_archer_ai/preview/contact.png) |
| Барабанщик | [goblins/drummer.md](goblins/drummer.md) | `goblin_drummer` / `DRUMMER` | [лист](../../assets/sprites/goblins/goblin_drummer/goblin_drummer_preview.png) · [AI](../../assets/sprites/goblin_drummer_ai/preview/contact.png) |

### Враги и монстры

> Всего в игре **24 врага**: спрайт-листы и превью есть для всех (`assets/sprites/enemies/`), описания и промпты — в вики: [MonsterRosterPrompts.md](../wiki/bestiary/MonsterRosterPrompts.md) (EN-промпты по биомам) и страницы `wiki/bestiary/enemy_<id>.md`. По общей схеме `docs/prompts/enemies/` готовы 6 якорных (таблица ниже), остальные 18 при необходимости будут оформлены отдельными файлами.

| Тип | Файл | Игровой id / роль | Ассеты в git |
|---|---|---|---|
| Гигантская крыса | [enemies/rat.md](enemies/rat.md) | `enemy_rat` / `RAT` | [превью](../../assets/sprites/enemies/enemy_rat/enemy_rat_preview.png) · [лист](../../assets/sprites/enemies/enemy_rat/enemy_rat_sheet.png) |
| Разбойник-лучник | [enemies/archer.md](enemies/archer.md) | `enemy_archer` / `ARCHER` | [превью](../../assets/sprites/enemies/enemy_archer/enemy_archer_preview.png) · [лист](../../assets/sprites/enemies/enemy_archer/enemy_archer_sheet.png) |
| Громила | [enemies/brute.md](enemies/brute.md) | `enemy_brute` / `BRUTE` (клетка 80×80) | [превью](../../assets/sprites/enemies/enemy_brute/enemy_brute_preview.png) · [лист](../../assets/sprites/enemies/enemy_brute/enemy_brute_sheet.png) |
| Дикий кабан | [enemies/wild_boar.md](enemies/wild_boar.md) | `enemy_wild_boar` / `WILD_BOAR` | [превью](../../assets/sprites/enemies/enemy_wild_boar/enemy_wild_boar_preview.png) · [лист](../../assets/sprites/enemies/enemy_wild_boar/enemy_wild_boar_sheet.png) |
| Лесной паук | [enemies/forest_spider.md](enemies/forest_spider.md) | `enemy_forest_spider` / `FOREST_SPIDER` | [превью](../../assets/sprites/enemies/enemy_forest_spider/enemy_forest_spider_preview.png) · [лист](../../assets/sprites/enemies/enemy_forest_spider/enemy_forest_spider_sheet.png) |
| Дорожный разбойник | [enemies/road_raider.md](enemies/road_raider.md) | `enemy_road_raider` / `ROAD_RAIDER` | [превью](../../assets/sprites/enemies/enemy_road_raider/enemy_road_raider_preview.png) · [лист](../../assets/sprites/enemies/enemy_road_raider/enemy_road_raider_sheet.png) |

### Люди: деревня, крестьяне и королевская стража
| Тип | Файл | Игровая привязка | Ассеты в git |
|---|---|---|---|
| Деревня: обычная, богатая, лесная заимка + разрушенные состояния | [humans/village.md](humans/village.md) | `village.gd`, 4 деревни на карте; состояния `LOOTED`/`RECOVERING` | [обычная](../../assets/textures/villages/village_simple.png) · [богатая](../../assets/textures/villages/village_rich.png) · [лесная](../../assets/textures/villages/village_forest.png) · [лист](../../assets/textures/villages/preview.png) |
| Крестьянин-пахарь | [humans/peasants/farmer.md](humans/peasants/farmer.md) | `villager.gd`, `ROLE_PEASANT` | [превью](../../assets/sprites/humans/villager_farmer/villager_farmer_preview.png) · [лист](../../assets/sprites/humans/villager_farmer/villager_farmer_sheet.png) |
| Крестьянка | [humans/peasants/woman.md](humans/peasants/woman.md) | визуальный вариант `ROLE_PEASANT` | [превью](../../assets/sprites/humans/villager_woman/villager_woman_preview.png) · [лист](../../assets/sprites/humans/villager_woman/villager_woman_sheet.png) |
| Староста | [humans/peasants/elder.md](humans/peasants/elder.md) | `villager.gd`, `ROLE_ELDER` | [превью](../../assets/sprites/humans/villager_elder/villager_elder_preview.png) · [лист](../../assets/sprites/humans/villager_elder/villager_elder_sheet.png) |
| Ополченец | [humans/peasants/militia.md](humans/peasants/militia.md) | `ROLE_PEASANT` в `MUSTER`/`FIGHT` | [все люди](../../assets/sprites/humans/preview.png) (листы `farmer`/`woman`/`elder`) |
| Королевская стража (общее) | [humans/royal_guard/README.md](humans/royal_guard/README.md) | `human_squad.gd`, `human_soldier.gd` | [лист](../../assets/sprites/humans/preview.png) |
| Мечник стражи | [humans/royal_guard/swordsman.md](humans/royal_guard/swordsman.md) | роль `spearman` (визуально мечник) | [превью](../../assets/sprites/humans/royal_guard_swordsman/royal_guard_swordsman_preview.png) · [лист](../../assets/sprites/humans/royal_guard_swordsman/royal_guard_swordsman_sheet.png) |
| Капитан стражи | [humans/royal_guard/captain.md](humans/royal_guard/captain.md) | `captain` | [превью](../../assets/sprites/humans/royal_guard_captain/royal_guard_captain_preview.png) · [лист](../../assets/sprites/humans/royal_guard_captain/royal_guard_captain_sheet.png) |
| Арбалетчик стражи | [humans/royal_guard/crossbowman.md](humans/royal_guard/crossbowman.md) | `crossbowman` | [превью](../../assets/sprites/humans/royal_guard_crossbowman/royal_guard_crossbowman_preview.png) · [лист](../../assets/sprites/humans/royal_guard_crossbowman/royal_guard_crossbowman_sheet.png) |
| Знаменосец стражи | [humans/royal_guard/standard_bearer.md](humans/royal_guard/standard_bearer.md) | `standard` | [превью](../../assets/sprites/humans/royal_guard_standard_bearer/royal_guard_standard_bearer_preview.png) · [лист](../../assets/sprites/humans/royal_guard_standard_bearer/royal_guard_standard_bearer_sheet.png) |

> Примечание: в коде линейный боец королевской стражи исторически называется `spearman` («Копейщик карателей»), но по решению заказчика визуально это мечник, который приходит мстить гоблинам. Промпты используют образ мечника; переименование роли в коде — отдельная задача.

### Мир и окружение
| Объект | Файл | Игровая привязка | Ассеты в git |
|---|---|---|---|
| Биомы (12 бесшовных текстур) | [world/biomes.md](world/biomes.md) | `map_generator.gd`, `assets/textures/biomes/` | [текстуры](../../assets/textures/biomes/meadow_v1.png) (все 12 в `assets/textures/biomes/`) |
| Вода: река + мелководье (2 бесшовных тайла) | [world/water.md](world/water.md) | `map_generator.gd`, `assets/textures/biomes/water_v1.png` и `water_shallow_v1.png` | [река](../../assets/textures/biomes/water_v1.png) · [мелководье](../../assets/textures/biomes/water_shallow_v1.png) (опц. `water_v2.png` не загружен) |
| Логова (4 объекта) | [world/lairs.md](world/lairs.md) | `lair.gd`, `assets/textures/lairs/` | [крысы](../../assets/textures/lairs/lair_rat_nest.png) · [лагерь](../../assets/textures/lairs/lair_bandit_camp.png) · [громилы](../../assets/textures/lairs/lair_brute_den.png) · [разрушенное](../../assets/textures/lairs/lair_destroyed.png) |
| Стоянка (палатка, мусор) | [world/camp.md](world/camp.md) | `camp.gd`, `assets/textures/props/` | [палатка](../../assets/textures/props/camp_tent.png) · [куча](../../assets/textures/props/camp_pile.png) |
| Декор-хуторы (3 спрайта 96×96) | [world/hutors.md](world/hutors.md) | `map_generator.gd` (`HUTOR_PATHS`, `_overlay_hutors`), 16–24 на карте | [a](../../assets/textures/villages/hutor_a.png) · [b](../../assets/textures/villages/hutor_b.png) · [c](../../assets/textures/villages/hutor_c.png) |
| Постройки мира: портал (закрыт/открыт), клетка, круг обряда, башня, лавка, кузница | [world/buildings.md](world/buildings.md) | `expedition.gd`, `watchtower.gd`, `camp.gd` | [портал](../../assets/sprites/buildings/portal/portal_closed.png) · [клетка](../../assets/sprites/buildings/cage/cage.png) · [круг](../../assets/sprites/buildings/ritual_circle/ritual_circle.png) · [башня](../../assets/sprites/buildings/watchtower/watchtower.png) · [лавка](../../assets/sprites/buildings/camp_shop/camp_shop.png) · [кузница](../../assets/sprites/buildings/camp_forge/camp_forge.png) |
| Караван с золотом | [world/caravan.md](world/caravan.md) | `world/caravan.gd`, `main.gd` (`_try_spawn_caravan`) | [караван.png](../../assets/textures/props/caravan.png) |
| Мост через реку,3 части | [world/bridge.md](world/bridge.md) | `map_generator.gd` (`_compute_river_crossings`), `world/river_crossings.gd`, `main.gd` | [начало](../../assets/textures/props/bridge_start.png) · [полотно](../../assets/textures/props/bridge_deck.png) · [спуск](../../assets/textures/props/bridge_end.png) |
| Брод через реку | [world/ford.md](world/ford.md) | `map_generator.gd` (`_compute_extra_fords`), `world/river_crossings.gd` | [ford.png](../../assets/textures/props/ford.png) |
| Мини-POI: схрон, святилище, путевой камень | [world/mini_poi.md](world/mini_poi.md) | `world/mini_poi.gd` | [сундук](../../assets/textures/props/mini_cache.png) · [камень](../../assets/textures/props/mini_waystone.png) · святилище — ожидает ассета |
| Биомные объекты (75 спрайтов 64×64) | [world/biome_objects_v2.md](world/biome_objects_v2.md) (актуальные промпты) · [world/biome_objects.md](world/biome_objects.md) (процедурные заглушки v1) | `scripts/biome_objects.gd`, `map_generator.gd`, `assets/sprites/biome_objects/` | [ель](../../assets/sprites/biome_objects/forest_spruce_a.png) · [рогоз](../../assets/sprites/biome_objects/bog_cattails_b.png) · [плита](../../assets/sprites/biome_objects/road_stone_slab.png) · [стог](../../assets/sprites/biome_objects/meadow_haystack.png) (все 75 в `assets/sprites/biome_objects/`) |

### Предметы, стимулы и маркеры
| Объект | Файл | Игровая привязка | Ассеты в git |
|---|---|---|---|
| Мясо с убитых (порции small/medium/large) | [items/meat.md](items/meat.md) | `FOOD` + `food_kind="meat"` (M1), `meat_drops.gd` | [meat.png](../../assets/textures/items/meat.png) |
| Рацион `H`, лесные грибы, болотные травы | [items/food.md](items/food.md) | `FOOD` + `food_kind="ration"` / `"wild"` | [рацион](../../assets/textures/items/ration.png) · [грибы](../../assets/textures/items/wild_mushroom.png) · [травы](../../assets/textures/items/wild_herb.png) |
| Барабан | [items/drum.md](items/drum.md) | `StimulusType.DRUM` (`B`); не путать с барабанщиком | [drum.png](../../assets/textures/items/drum.png) |
| Кнут | [items/whip.md](items/whip.md) | `StimulusType.WHIP` (`V`) | [иконка](../../assets/ui/icons/action_whip.png) · [флаг сбора](../../assets/ui/icons/action_collect_flag.png) |
| Золото: монета-приманка и горка | [items/gold.md](items/gold.md) | `StimulusType.GOLD` (`G`), клады, дроп | [монета](../../assets/textures/items/gold_coin.png) · [горка](../../assets/textures/items/gold_pile.png) |
| Камни | [items/stone.md](items/stone.md) | `StimulusType.STONE`, метательный ресурс | [stone.png](../../assets/textures/items/stone.png) |
| Награда за врага/логово | [items/bounty_marker.md](items/bounty_marker.md) | `StimulusType.BOUNTY` (`T`) | [враг](../../assets/textures/items/bounty.png) · [логово](../../assets/textures/items/bounty_lair.png) |
| Флаг разведки | [items/explore_flag.md](items/explore_flag.md) | `StimulusType.EXPLORE` (`E`) | [explore_flag.png](../../assets/textures/items/explore_flag.png) |
| Метка грабежа деревни | [items/village_raid_marker.md](items/village_raid_marker.md) | `StimulusType.VILLAGE_RAID` (`T` по деревне) | [village_raid.png](../../assets/textures/items/village_raid.png) |
| Ключ портала (3 куска в походе) | [items/portal_key.md](items/portal_key.md) | `expedition.gd` (`KEY_TEX`, 38×38 px) | [portal_key.png](../../assets/sprites/items/portal_key/portal_key.png) |
| Экипировка гоблина (8 иконок) | [items/gear.md](items/gear.md) | `game_hud.gd` (`_loadout_item_icon`), `goblin.gd` (`gear_slots`) | [меч](../../assets/sprites/items/weapon_sword/weapon_sword.png) · [щит](../../assets/sprites/items/weapon_shield/weapon_shield.png) · [лук](../../assets/sprites/items/weapon_bow/weapon_bow.png) · [праща](../../assets/sprites/items/weapon_sling/weapon_sling.png) · [ярмо](../../assets/sprites/items/weapon_yoke/weapon_yoke.png) · [кирка](../../assets/sprites/items/weapon_pick/weapon_pick.png) · [барабан](../../assets/sprites/items/weapon_drum/weapon_drum.png) · [броня](../../assets/sprites/items/armor/armor.png) |
| Зелья гоблина (4 иконки) | [items/potions.md](items/potions.md) | `game_hud.gd` (`_loadout_potion_icon`), `goblin.gd` (`potion_slots`) | [ярость](../../assets/sprites/items/potion_rage/potion_rage.png) · [камень](../../assets/sprites/items/potion_stoneskin/potion_stoneskin.png) · [скорость](../../assets/sprites/items/potion_swift/potion_swift.png) · [бодрость](../../assets/sprites/items/potion_vigor/potion_vigor.png) |

## Изображения в проекте

У каждого промпта под промптом есть раздел «Изображения в проекте» со ссылками и встроенными превью, а в шапке файла — строка «Ассеты в git». Что уже готово:

- **UI:** 4 концепта меню и 4 концепта HUD — `art/concepts/ui_menu/`; вырезанные спрайты, иконки и анимации — `assets/ui/` (см. [wiki/UIAssets.md](../wiki/dev/UIAssets.md) и `assets/ui/README.md`).
- **Гоблины:** базовые листы 4×8 (`assets/sprites/goblins/`), AI-листы (`assets/sprites/goblin_*_ai/`), король (`assets/sprites/king/king/`).
- **Враги:** готовые листы 4×8 и превью (`assets/sprites/enemies/`).
- **Люди:** крестьяне (`assets/sprites/humans/villager_*`), королевская стража (`assets/sprites/humans/royal_guard_*`), деревни (`assets/textures/villages/`). Отдельного листа `militia` пока нет — ополчение использует листы `farmer`/`woman`/`elder`.
- **Мир:** 12 текстур биомов + 2 текстуры воды (`assets/textures/biomes/`), 4 логова (`assets/textures/lairs/`), 2 объекта стоянки (`assets/textures/props/`), 75 биомных объектов (`assets/sprites/biome_objects/`), 3 декор-хутора (`assets/textures/villages/hutor_*`), 6 построек (`assets/sprites/buildings/`). Текстуры воды (река, мелководье) — [world/water.md](world/water.md), загружены и подключены. Караван, схрон и путевой камень — спрайты в `assets/textures/props/`; святилище мини-POI пока рисуется кодом ([world/mini_poi.md](world/mini_poi.md)).
- **Предметы и маркеры:** мировые спрайты в `assets/textures/items/` (золото, мясо, рацион, грибы/травы, камень, барабан, награда, флаг разведки, метка грабежа), HUD-иконки экипировки/зельев и ключ портала в `assets/sprites/items/`, UI-иконки/анимации в `assets/ui/`. Мирового спрайта `WHIP` (кнут/флаг сбора) пока нет — промпт в [items/whip.md](items/whip.md).

## Правила хранения

- В git попадают тексты промптов (`docs/prompts/`), принятые игровые ассеты (`assets/ui/` и другие `assets/`) и согласованные концепты UI в `art/concepts/ui_menu/` (добавлены по запросу). Сырые сгенерированные изображения и промежуточные концепты в `art/generated/` и `art/concepts/*` (кроме `ui_menu`) не коммитятся.
- Один юнит/тип/объект = один файл или раздел; новые объекты добавляй отдельным файлом и строкой в таблицах выше.
- Формат листов и пути приёмки — `assets/sprites/README.md`, `assets/ui/README.md` и `docs/prompts/style.md`.
