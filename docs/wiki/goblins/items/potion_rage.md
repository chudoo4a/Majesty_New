# Зелье «Ярость» — `potion_rage`

[← Предметы](Items.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** ожидает генерации · [Промпт](../AssetPrompts.md#goblin_potion_rage)

## Ассет

<img src="../../../../assets/sprites/items/potion_rage/potion_rage.png" width="200" alt="Зелье «Ярость» — ассет (ожидает генерации)">

- Ожидаемый файл: `assets/sprites/items/potion_rage/potion_rage.png` (одиночный спрайт/иконка, фон `#b5b5ae` под вырезку)
- Статус: **ассет ещё не создан**, ссылка ведёт на будущий файл после генерации по промпту.

## Описание

Временное зелье из лавки (тиры I–III). Гоблин пьёт сам в бою, когда есть цель атаки и HP выше 40%. Усиливает исходящий урон. Стак до 10 штук в одном слоте зелий; теряется при смерти.

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Зелье (расходник) |
| Эффект T1/T2/T3 | +20% / +28% / +35% урона |
| Длительность | 12 / 15 / 18 с |
| Личный КД | 45 с; общий КД зелий 8 с |
| Цена T1/T2/T3 | 18 / 23 / 28g (личные) |

Автотриггер: в бою при HP > 40%. Тиры II/III требуют `apothecary_patent` / `royal_warrant`.

## Промпт

[AssetPrompts.md#goblin_potion_rage](../AssetPrompts.md#goblin_potion_rage)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game item icon, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with vivid red-orange accent, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a round glass potion flask filled with glowing red-orange liquid, swirling inner flame shapes, a cork stopper with a red wax seal, thick glass highlights, tiny angry tooth-like bubble silhouette inside (no face), a short leather cord around the neck. 3/4 top-down view, no character, no hand. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no background scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped object, no multiple bottles.
```

</details>

---
[← Предметы](Items.md) · [Гоблины](../Goblins.md)
