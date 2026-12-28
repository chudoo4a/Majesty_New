# Кузня на стоянке (наковальня) — `camp_forge`

[← Строения](Buildings.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** готов (в игре) · [Промпт](../AssetPrompts.md#goblin_forge)

## Ассет

<img src="../../../../assets/sprites/buildings/camp_forge/camp_forge.png" width="220" alt="Кузня на стоянке (наковальня) — ассет">

- Файл: `assets/sprites/buildings/camp_forge/camp_forge.png`
- Статус: **готов и используется в игре** (PNG с прозрачностью; фон `#b5b5ae` удалён).

## Описание

Открывается через 25 с после формирования стоянки (с `trade_charter` — сразу). Гоблины покупают/апгрейдят оружие (правая/обе руки) и броню (тело) за личное золото, старая вещь идёт в зачёт или продаётся за 50%. Используется спрайт `FORGE_TEX` (60×60 px; fallback — процедурная наковальня).

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Постройка стоянки |
| Статус | Используется в игре (процедурная отрисовка) |
| Размер в мире | ~36–48 px |
| События | `camp_forge_opened`, `gear_equipped`, `gear_bought/gear_upgraded` |

Точка взаимодействия у якоря стоянки (+70, −30), радиус 70 px.

## Промпт

[AssetPrompts.md#goblin_forge](../AssetPrompts.md#goblin_forge)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game building sprite, top-down 3/4 view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with orange fire glow, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a small field forge, heavy iron anvil on a tree stump, squat stone furnace with glowing orange coals, leather bellows, a hammer resting on the anvil, a bucket of water, a simple weapon rack with a short sword and a round shield silhouette, a few sparks. No characters, no smith. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped forge, no multiple forges.
```

</details>


---
[← Строения](Buildings.md) · [Гоблины](../Goblins.md)
