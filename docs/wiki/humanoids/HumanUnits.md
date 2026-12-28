# Гуманоиды: юниты и фракции

[← Гуманоиды](Humanoids.md) · [Постройки](HumanBuildings.md) · [Как живёт мир](../dev/World-Interactions.md)

## Жители деревень

| Юнит | Роль | Ассет | Промпт |
|---|---|---|---|
| Крестьянин (`farmer`) | мирный житель, работает в поле; может поднимать тревогу | [villager_farmer_sheet.png](../../../assets/sprites/humans/villager_farmer/villager_farmer_sheet.png) · [preview](../../../assets/sprites/humans/villager_farmer/villager_farmer_preview.png) | [docs/prompts/humans/peasants/farmer.md](../../prompts/humans/peasants/farmer.md) |
| Женщина (`woman`) | мирный житель | [villager_woman_sheet.png](../../../assets/sprites/humans/villager_woman/villager_woman_sheet.png) · [preview](../../../assets/sprites/humans/villager_woman/villager_woman_preview.png) | [docs/prompts/humans/peasants/woman.md](../../prompts/humans/peasants/woman.md) |
| Старейшина (`elder`) | мирный житель, хранитель деревни | [villager_elder_sheet.png](../../../assets/sprites/humans/villager_elder/villager_elder_sheet.png) · [preview](../../../assets/sprites/humans/villager_elder/villager_elder_preview.png) | [docs/prompts/humans/peasants/elder.md](../../prompts/humans/peasants/elder.md) |
| Ополчение (`militia`) | житель, поднятый по тревоге; усиливается подготовкой в кампании | см. [промпт](../../prompts/humans/peasants/militia.md) | [docs/prompts/humans/peasants/militia.md](../../prompts/humans/peasants/militia.md) |

Жители описаны в `scripts/villager.gd` (спрайты-листы 128 px кадр), деревня — в `scripts/village.gd`.

## Королевская стража

| Юнит | Роль | Ассет | Промпт |
|---|---|---|---|
| Мечник | линейный боец стражи | [royal_guard_swordsman_sheet.png](../../../assets/sprites/humans/royal_guard_swordsman/royal_guard_swordsman_sheet.png) | [docs/prompts/humans/royal_guard/swordsman.md](../../prompts/humans/royal_guard/swordsman.md) |
| Капитан | командир отряда | [royal_guard_captain_sheet.png](../../../assets/sprites/humans/royal_guard_captain/royal_guard_captain_sheet.png) | [docs/prompts/humans/royal_guard/captain.md](../../prompts/humans/royal_guard/captain.md) |
| Арбалетчик | дальний бой | [royal_guard_crossbowman_sheet.png](../../../assets/sprites/humans/royal_guard_crossbowman/royal_guard_crossbowman_sheet.png) | [docs/prompts/humans/royal_guard/crossbowman.md](../../prompts/humans/royal_guard/crossbowman.md) |
| Знаменосец | поддержка/знамя | [royal_guard_standard_bearer_sheet.png](../../../assets/sprites/humans/royal_guard_standard_bearer/royal_guard_standard_bearer_sheet.png) | [docs/prompts/humans/royal_guard/standard_bearer.md](../../prompts/humans/royal_guard/standard_bearer.md) |

Код: `scripts/human_soldier.gd`, `scripts/human_squad.gd` (живой мир кампании).

## Каратели

| Юнит/объект | Роль | Ассет | Промпт |
|---|---|---|---|
| Карательный отряд | punitive-волна, идёт к деревне/гоблинам при высоком гневе | спрайты не выделены (используются люди/логика `main.gd`) | — |
| Метка карательного отряда | пульсирующий маркер приближения на карте | **ассета нет** — [страница](punitive_marker.md) | [HumanoidPrompts.md#human_punitive_marker](HumanoidPrompts.md#human_punitive_marker) |
