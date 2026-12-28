# Круг обряда — `ritual_circle`

[← Строения](Buildings.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** готов (в игре) · [Промпт](../AssetPrompts.md#goblin_ritual)

## Ассет

<img src="../../../../assets/sprites/buildings/ritual_circle/ritual_circle.png" width="220" alt="Круг обряда — ассет">

- Файл: `assets/sprites/buildings/ritual_circle/ritual_circle.png`
- Статус: **готов и используется в игре** (PNG с прозрачностью; фон `#b5b5ae` удалён).

## Описание

Алтарь/круг обряда в режиме `ritual`: после открытия портала и спасения нужного числа пленников отряд проводит обряд (удержание в радиусе). Используется спрайт `RITUAL_TEX` (208×208 px) + дуга прогресса обряда; fallback — только дуга.

## Параметры

| Свойство | Значение |
|---|---|
| Тип | POI-цель экспедиции (режим ritual) |
| Статус | Используется в игре (процедурная отрисовка) |
| Размер в мире | ~180–220 px |
| События | `ritual_started`, `ritual_hold`, `ritual_interrupted`, `ritual_completed` |

Полупрозрачный/наземный объект: круг на земле не должен перекрывать гоблинов; можно 512×512 с прозрачностью после вырезки.

## Промпт

[AssetPrompts.md#goblin_ritual](../AssetPrompts.md#goblin_ritual)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game ground object sprite, top-down view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with cyan-teal rune glow, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a goblin ritual circle on packed earth, a ring of flat mossy stones with carved spiral runes (no letters), a small central stone brazier with a calm cyan flame, four short wooden totem poles with bone charms and red cloth ribbons at cardinal points, scattered mushrooms and chalk-like dust inside the circle. Top-down circular composition, no characters. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped ritual circle, no multiple circles.
```

</details>


---
[← Строения](Buildings.md) · [Гоблины](../Goblins.md)
