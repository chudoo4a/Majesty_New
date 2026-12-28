# Гуманоиды: постройки и поселения

[← Гуманоиды](Humanoids.md) · [Юниты](HumanUnits.md)

## Деревни

Деревня — ключевой объект живого мира: её можно ограбить (золото, части на починку), разозлённые жители поднимают ополчение и шлют карателей, а в кампании деревни торгуют, чинятся и участвуют в хозяйстве области (см. [Атлас похода](../dev/CampaignAtlas.md)).

| Тип | Обычная | Разграбленная | Код/промпт |
|---|---|---|---|
| Луговой/придорожный/топяной хутор (простая) | [village_simple.png](../../../assets/textures/villages/village_simple.png) | [village_simple_destroyed.png](../../../assets/textures/villages/village_simple_destroyed.png) | [village.md](../../prompts/humans/village.md) |
| Богатая деревня | [village_rich.png](../../../assets/textures/villages/village_rich.png) | [village_rich_destroyed.png](../../../assets/textures/villages/village_rich_destroyed.png) | [village.md](../../prompts/humans/village.md) |
| Лесная заимка | [village_forest.png](../../../assets/textures/villages/village_forest.png) | [village_forest_destroyed.png](../../../assets/textures/villages/village_forest_destroyed.png) | [village.md](../../prompts/humans/village.md) |

Превью всех типов: [assets/textures/villages/preview.png](../../../assets/textures/villages/preview.png). Код: `scripts/village.gd`, `scripts/world/village_layout.gd`.

## Компоненты деревни

Внутри деревни на текстуре отрисованы (и при необходимости подсвечиваются оверлеем в `village.gd`): 4–6 домов, амбар, колодец, заборы, грядки. Отдельные ассеты для них не выделены: при необходимости детализации их можно рисовать как часть новых текстур деревень (промпт `docs/prompts/humans/village.md`).

## Прочие объекты людей

| Объект | Статус | Примечание |
|---|---|---|
| Сигнальный костёр / дозор области | нет отдельного ассета | В кампании — метки на атласе (UI) |
| Метка карательного отряда | **ассета нет** | [страница объекта](punitive_marker.md) |
