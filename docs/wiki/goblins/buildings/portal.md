# Портал (закрыт / открыт) — `portal`

[← Строения](Buildings.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** ожидает генерации · [Промпт](../AssetPrompts.md#goblin_portal_closed)

## Ассет

<img src="../../../../assets/sprites/buildings/portal/portal_closed.png" width="220" alt="Портал закрыт (ожидает генерации)"> <img src="../../../../assets/sprites/buildings/portal/portal_open.png" width="220" alt="Портал открыт (ожидает генерации)">

- Ожидаемые файлы: `assets/sprites/buildings/portal/portal_closed.png` и `assets/sprites/buildings/portal/portal_open.png` (одинаковый размер/кадр).
- Статус: **ассеты ещё не созданы**.

## Описание

Цель экспедиции: собрать 3 осколка ключа и открыть портал (в режиме `ritual` — затем провести обряд). Сейчас в `expedition.gd` рисуется дугами (серо-голубая закрытая / ярко-бирюзовая открытая) и подписью «Портал».

## Параметры

| Свойство | Значение |
|---|---|
| Тип | POI-цель экспедиции |
| Состояния | Закрыт → Открыт (после сбора ключей) |
| Размер в мире | ~90–120 px (радиус 42 в текущей отрисовке) |
| События | `portal_activated`, `ritual_started/completed/interrupted` |

Нужны два состояния одним размером: `portal_closed.png` и `portal_open.png` (в `assets/sprites/buildings/portal/`).

## Промпт

[AssetPrompts.md#goblin_portal_closed](../AssetPrompts.md#goblin_portal_closed) · [AssetPrompts.md#goblin_portal_open](../AssetPrompts.md#goblin_portal_open)

<details>
<summary>Закрыт — текст промпта (EN)</summary>

```text
2D fantasy strategy game portal object sprite, closed state, top-down 3/4 view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: an ancient circular stone portal arch built from weathered mossy slabs with carved spiral runes (no letters), three empty key sockets around the rim, cold gray stone interior with faint dim cyan cracks that are not lit, cracked base stones, a few vines. No characters. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped portal, no multiple portals.
```

</details>

<details>
<summary>Открыт — текст промпта (EN)</summary>

```text
2D fantasy strategy game portal object sprite, open/active state, top-down 3/4 view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with bright cyan-teal glow accent, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: the same ancient circular stone portal arch, now fully awakened, three glowing golden-cyan key sockets filled, bright swirling turquoise vortex filling the ring with soft spiral energy, luminous runes along the rim, light rays and floating sparkles. No characters. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped portal, no multiple portals.
```

</details>


---
[← Строения](Buildings.md) · [Гоблины](../Goblins.md)
