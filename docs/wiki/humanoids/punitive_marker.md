# Метка карательного отряда — `punitive_marker`

[← Гуманоиды](Humanoids.md) · [Юниты](HumanUnits.md) · [Промпты](HumanoidPrompts.md#human_punitive_marker)

**Ассет:** ожидает генерации · [Промпт](HumanoidPrompts.md#human_punitive_marker)

## Ассет

<img src="../../../assets/sprites/humanoids/punitive_marker/punitive_marker.png" width="200" alt="Метка карательного отряда (ожидает генерации)">

- Ожидаемый файл: `assets/sprites/humanoids/punitive_marker/punitive_marker.png`
- Статус: **ассет ещё не создан**.

## Описание

При высоком гневе людей (`human_anger`) к деревне/гоблинам выходит карательный отряд; его приближение показывает пульсирующая красно-золотая метка (кольца + стрелка на карте). Сейчас в `scripts/punitive_marker.gd` всё рисуется `_draw()` дугами и треугольником.

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Мировой маркер / предупреждение |
| Радиус в мире | ~52 px (кольца 18/34/52) |
| Цвет | красный пульс + золотая стрелка |
| Владелец | `scripts/punitive_marker.gd` |

## Промпт

[HumanoidPrompts.md#human_punitive_marker](HumanoidPrompts.md#human_punitive_marker)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game world marker sprite, top-down view, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with vivid red and gold accent, chunky readable silhouette, polished illustration, readable at small size (32-64 px). Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a warning raid marker, concentric pulsing red-orange rings with a bold golden arrow pointing inward-down, a small flame-like notch at the center, subtle dust sparkles, symmetrical and readable as an overlay on a map. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped marker, no multiple markers.
```

</details>

---

[← Гуманоиды](Humanoids.md)
