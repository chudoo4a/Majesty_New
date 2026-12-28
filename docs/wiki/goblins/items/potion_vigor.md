# Зелье «Бодрость» — `potion_vigor`

[← Предметы](Items.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** ожидает генерации · [Промпт](../AssetPrompts.md#goblin_potion_vigor)

## Ассет

<img src="../../../../assets/sprites/items/potion_vigor/potion_vigor.png" width="200" alt="Зелье «Бодрость» — ассет (ожидает генерации)">

- Ожидаемый файл: `assets/sprites/items/potion_vigor/potion_vigor.png` (одиночный спрайт/иконка, фон `#b5b5ae` под вырезку)
- Статус: **ассет ещё не создан**, ссылка ведёт на будущий файл после генерации по промпту.

## Описание

Временное зелье из лавки. Носильщик пьёт сам при низкой мотивации (< 25). Мгновенно восстанавливает мотивацию. Стак до 10 в слоте; теряется при смерти.

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Зелье (расходник) |
| Эффект T1/T2/T3 | +30 / +45 / +60 мотивации сразу |
| Длительность | мгновенно |
| Личный КД | 60 с; общий КД зелий 8 с |
| Цена T1/T2/T3 | 12 / 15 / 18g (личные) |

Автотриггер: носильщик с мотивацией ниже 25.

## Промпт

[AssetPrompts.md#goblin_potion_vigor](../AssetPrompts.md#goblin_potion_vigor)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game item icon, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with warm amber-yellow accent, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a round-bellied amber glass bottle with bubbling golden-yellow liquid, a fresh green leaf and a small red berry sprig tucked under the cork string, warm inner glow, small embossed heart-like gourd shape on the glass (no letters), leather strap loop. 3/4 top-down view, no character, no hand. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no background scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped object, no multiple bottles.
```

</details>

---
[← Предметы](Items.md) · [Гоблины](../Goblins.md)
