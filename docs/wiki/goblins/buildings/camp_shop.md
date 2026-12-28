# Лавка на стоянке (телега торговца) — `camp_shop`

[← Строения](Buildings.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** готов (в игре) · [Промпт](../AssetPrompts.md#goblin_shop)

## Ассет

<img src="../../../../assets/sprites/buildings/camp_shop/camp_shop.png" width="220" alt="Лавка на стоянке (телега торговца) — ассет">

- Файл: `assets/sprites/buildings/camp_shop/camp_shop.png`
- Статус: **готов и используется в игре** (PNG с прозрачностью; фон `#b5b5ae` удалён).

## Описание

Открывается через 10 с после формирования стоянки (с `trade_charter` — сразу). Здесь гоблины покупают зелья за личное золото; до 2–3 слотов зелий, стаки до 10. Используется спрайт `SHOP_TEX` (68×68 px; fallback — процедурная телега).

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Постройка стоянки |
| Статус | Используется в игре (процедурная отрисовка) |
| Размер в мире | ~36–48 px |
| События | `camp_shop_opened`, `shop_purchase`, `potion_bought` |

Точка взаимодействия у якоря стоянки (−70, +30), радиус 70 px; должна читаться как торговая лавка с зельями.

## Промпт

[AssetPrompts.md#goblin_shop](../AssetPrompts.md#goblin_shop)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game building sprite, top-down 3/4 view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with warm lantern glows, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a small goblin traveling merchant stall, wooden cart with two mismatched wheels, patched red-and-green canvas awning stretched on poles, a counter covered with little bottles and potion flasks (red, blue, gray, amber), a hanging brass lantern, bundles of herbs and mushrooms, a blank wooden sign board without letters. No characters, no vendor. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped stall, no multiple stalls.
```

</details>


---
[← Строения](Buildings.md) · [Гоблины](../Goblins.md)
