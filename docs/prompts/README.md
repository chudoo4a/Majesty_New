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
- [Главное меню](ui/main_menu.md) — 16:9, логотип «КОРОЛЬ ГОБЛИНОВ», русские пункты меню.
- [Игровой HUD](ui/game_hud.md) — HUD в процессе игры, 4 компоновки.

### Гоблины (племя игрока)
| Юнит | Файл | Игровой id / роль |
|---|---|---|
| Король на носилках | [goblins/king.md](goblins/king.md) | `king`, 4×4, 4 направления × idle/move/hurt/rest |
| Пеон | [goblins/peon.md](goblins/peon.md) | `goblin_peon` / `goblin_peon_ai`, стартовый отряд |
| Носильщик | [goblins/carrier.md](goblins/carrier.md) | `goblin_carrier` / `CARRIER` (визуально пеон) |
| Собиратель | [goblins/gatherer.md](goblins/gatherer.md) | `goblin_gatherer` / `GATHERER` |
| Воин | [goblins/warrior.md](goblins/warrior.md) | `goblin_warrior` / `WARRIOR` |
| Лучник | [goblins/archer.md](goblins/archer.md) | `goblin_archer` / `ARCHER` |
| Барабанщик | [goblins/drummer.md](goblins/drummer.md) | `goblin_drummer` / `DRUMMER` |

### Враги и монстры
| Тип | Файл | Игровой id / роль |
|---|---|---|
| Гигантская крыса | [enemies/rat.md](enemies/rat.md) | `enemy_rat` / `RAT` |
| Разбойник-лучник | [enemies/archer.md](enemies/archer.md) | `enemy_archer` / `ARCHER` |
| Громила | [enemies/brute.md](enemies/brute.md) | `enemy_brute` / `BRUTE` (клетка 80×80) |
| Дикий кабан | [enemies/wild_boar.md](enemies/wild_boar.md) | `enemy_wild_boar` / `WILD_BOAR` |
| Лесной паук | [enemies/forest_spider.md](enemies/forest_spider.md) | `enemy_forest_spider` / `FOREST_SPIDER` |
| Дорожный разбойник | [enemies/road_raider.md](enemies/road_raider.md) | `enemy_road_raider` / `ROAD_RAIDER` |

### Люди: деревня, крестьяне и королевская стража
| Тип | Файл | Игровая привязка |
|---|---|---|
| Деревня (луг/старая дорога, богатая, лесная заимка, разграбленная) | [humans/village.md](humans/village.md) | `village.gd`, 4 деревни на карте |
| Крестьянин-пахарь | [humans/peasants/farmer.md](humans/peasants/farmer.md) | `villager.gd`, `ROLE_PEASANT` |
| Крестьянка | [humans/peasants/woman.md](humans/peasants/woman.md) | визуальный вариант `ROLE_PEASANT` |
| Староста | [humans/peasants/elder.md](humans/peasants/elder.md) | `villager.gd`, `ROLE_ELDER` |
| Ополченец | [humans/peasants/militia.md](humans/peasants/militia.md) | `ROLE_PEASANT` в `MUSTER`/`FIGHT` |
| Королевская стража (общее) | [humans/royal_guard/README.md](humans/royal_guard/README.md) | `human_squad.gd`, `human_soldier.gd` |
| Мечник стражи | [humans/royal_guard/swordsman.md](humans/royal_guard/swordsman.md) | роль `spearman` (визуально мечник) |
| Капитан стражи | [humans/royal_guard/captain.md](humans/royal_guard/captain.md) | `captain` |
| Арбалетчик стражи | [humans/royal_guard/crossbowman.md](humans/royal_guard/crossbowman.md) | `crossbowman` |
| Знаменосец стражи | [humans/royal_guard/standard_bearer.md](humans/royal_guard/standard_bearer.md) | `standard` |

> Примечание: в коде линейный боец королевской стражи исторически называется `spearman` («Копейщик карателей»), но по решению заказчика визуально это мечник, который приходит мстить гоблинам. Промпты используют образ мечника; переименование роли в коде — отдельная задача.

### Мир и окружение
| Объект | Файл | Игровая привязка |
|---|---|---|
| Биомы (12 бесшовных текстур) | [world/biomes.md](world/biomes.md) | `map_generator.gd`, `assets/textures/biomes/` |
| Логова (4 объекта) | [world/lairs.md](world/lairs.md) | `lair.gd`, `assets/textures/lairs/` |
| Стоянка (палатка, мусор) | [world/camp.md](world/camp.md) | `camp.gd`, `assets/textures/props/` |

## Изображения в проекте

У каждого промпта есть раздел «Изображения в проекте» со ссылками и встроенными превью. Что уже есть:

- **UI:** 4 концепта меню и 4 концепта игрового HUD — `art/concepts/ui_menu/menu_variant_a..d.png`, `ingame_variant_a..d.png` (добавлены в git).
- **Гоблины:** готовые спрайты/превью в `assets/sprites/` и `assets/sprites/goblin_*_ai/`.
- **Враги:** готовые листы 4×8 и превью в `assets/sprites/enemies/`.
- **Мир:** 12 текстур биомов (`assets/textures/biomes/`), 4 логова (`assets/textures/lairs/`), 2 объекта стоянки (`assets/textures/props/`).
- **Люди (деревня, крестьяне, королевская стража):** изображений в проекте пока нет; промпты ждут генерации.

## Правила хранения

- В git попадают только тексты промптов (`docs/prompts/`); сырые сгенерированные изображения и концепты (untracked `art/`) не коммитятся.
- Один юнит/тип = один файл; новые юниты добавляй отдельным файлом и строкой в этой таблице.
- Формат листов и пути приёмки — `assets/sprites/README.md` и `docs/prompts/style.md`.
