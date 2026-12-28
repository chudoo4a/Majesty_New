# Сторожевая вышка с гоблином (Страж короны) — `watchtower`

[← Строения](Buildings.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** готов (в игре) · [Промпт](../AssetPrompts.md#goblin_watchtower)

## Ассет

<img src="../../../../assets/sprites/buildings/watchtower/watchtower.png" width="220" alt="Сторожевая вышка с гоблином (Страж короны) — ассет">

- Файл: `assets/sprites/buildings/watchtower/watchtower.png`
- Статус: **готов и используется в игре** (PNG с прозрачностью; фон `#b5b5ae` удалён).

## Описание

«Страж короны» — всегда следует за королём после улучшения `watchtower`, стреляет из лука (80 HP, 5 урона, 220 px, кд 1.1 с; возрождение 22 с; усиливается `guardian_plate`/`guardian_arrows`). Используется спрайт `WATCHTOWER_TEX` (54×54 px; fallback — процедурный гоблин).

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Юнит-страж / постройка-вышка |
| Статус | Используется в игре (процедурная отрисовка) |
| Размер в мире | ~40–60 px |
| Владелец | `scripts/watchtower.gd`, `main.gd` (`guardian`) |

Нужен цельный спрайт с гоблином-стражем; по возможности 2 состояния (жив / разрушена) и ракурс вправо/влево через flip.

## Промпт

[AssetPrompts.md#goblin_watchtower](../AssetPrompts.md#goblin_watchtower)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game character-building sprite, top-down 3/4 view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a small wooden goblin watchtower platform on crossed log legs with a rope ladder, a proud chibi goblin archer standing on top (#8fbe4a olive-green skin, big pointed ears, yellow eyes, small brass crown, green hood, brown leather vest), holding a short bow with an arrow nocked, a quiver on his back and a small green banner on the railing. Full object visible, same scale, no ground. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped tower, no multiple towers.
```

</details>


---
[← Строения](Buildings.md) · [Гоблины](../Goblins.md)
