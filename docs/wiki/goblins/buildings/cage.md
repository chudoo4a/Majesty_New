# Клетка с пленными гоблинами — `cage`

[← Строения](Buildings.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** готов (в игре) · [Промпт](../AssetPrompts.md#goblin_cage)

## Ассет

<img src="../../../../assets/sprites/buildings/cage/cage.png" width="220" alt="Клетка с пленными гоблинами — ассет">

- Файл: `assets/sprites/buildings/cage/cage.png`
- Статус: **готов и используется в игре** (PNG с прозрачностью; фон `#b5b5ae` удалён).

## Описание

Клетки экспедиции: внутри держат пленных гоблинов, которых отряд спасает (канал 5 с при 0 врагов в 150 px). Используется спрайт `CAGE_TEX` (72×72 px в мире; fallback — процедурный квадрат).

## Параметры

| Свойство | Значение |
|---|---|
| Тип | POI-объект экспедиции |
| Статус | Используется в игре (процедурная отрисовка) |
| Размер в мире | ~40–56 px |
| События | `goblin_rescued`, `cage_channel` |

На карте до 3 клеток; после спасения клетка исчезает (желательно второе состояние — пустая/открытая клетка, но в первую очередь нужна закрытая с пленниками).

## Промпт

[AssetPrompts.md#goblin_cage](../AssetPrompts.md#goblin_cage)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game world object sprite, top-down 3/4 view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a rough wooden prisoner cage on a small log sled base, thick iron bars, big rusted padlock, straw bedding inside, two sad chibi goblins sitting behind the bars (small olive-green goblins #8fbe4a with big ears and yellow eyes, one peon in beige vest, one gatherer with patched sack), a torn red cloth rag on one corner. Top-down 3/4 view, object only, transparent-free grey background. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped cage, no multiple cages.
```

</details>


---
[← Строения](Buildings.md) · [Гоблины](../Goblins.md)
