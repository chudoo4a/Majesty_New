# Строения и объекты гоблинов

[← Раздел «Гоблины»](../Goblins.md) · [Предметы](../items/Items.md) · [Стоянка/лавка/кузня](../../dev/Decisions.md)

Строения и объекты мира, связанные с гоблинами. Часть уже имеет спрайты (`assets/textures/props/camp_tent.png`, `camp_pile.png`), часть рисуется процедурно и ждёт ассетов.

| Объект | Тип | Статус ассета | Страница |
|---|---|---|---|
| Палатка стоянки | Постройка | есть: `assets/textures/props/camp_tent.png` | — |
| Куча мусора стоянки | Постройка | есть: `assets/textures/props/camp_pile.png` | — |
| Клетка с пленными гоблинами | POI-объект экспедиции | готов | [cage.md](cage.md) |
| Сторожевая вышка с гоблином (Страж короны) | Юнит-страж / постройка-вышка | готов | [watchtower.md](watchtower.md) |
| Лавка на стоянке (телега торговца) | Постройка стоянки | готов | [camp_shop.md](camp_shop.md) |
| Кузня на стоянке (наковальня) | Постройка стоянки | готов | [camp_forge.md](camp_forge.md) |
| Портал (закрыт / открыт) | POI-цель экспедиции | готов | [portal.md](portal.md) |
| Круг обряда | POI-цель экспедиции (режим ritual) | готов | [ritual_circle.md](ritual_circle.md) |

## Ассеты

Ассеты готовы и лежат в `assets/sprites/buildings/<id>/<id>.png` (PNG с прозрачностью, 512×512; у портала два файла: `portal_closed.png`, `portal_open.png`). Промпты сохранены в [AssetPrompts.md](../AssetPrompts.md).
