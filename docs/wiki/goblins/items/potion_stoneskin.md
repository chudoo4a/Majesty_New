# Зелье «Каменная кожа» — `potion_stoneskin`

[← Предметы](Items.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** ожидает генерации · [Промпт](../AssetPrompts.md#goblin_potion_stoneskin)

## Ассет

<img src="../../../../assets/sprites/items/potion_stoneskin/potion_stoneskin.png" width="200" alt="Зелье «Каменная кожа» — ассет (ожидает генерации)">

- Ожидаемый файл: `assets/sprites/items/potion_stoneskin/potion_stoneskin.png` (одиночный спрайт/иконка, фон `#b5b5ae` под вырезку)
- Статус: **ассет ещё не создан**, ссылка ведёт на будущий файл после генерации по промпту.

## Описание

Временное зелье из лавки. Гоблин пьёт сам при HP < 50% и близком враге/атаке. Снижает входящий урон. Стак до 10 в слоте; теряется при смерти.

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Зелье (расходник) |
| Эффект T1/T2/T3 | −20% / −27% / −34% входящего урона |
| Длительность | 10 / 12 / 15 с |
| Личный КД | 40 с; общий КД зелий 8 с |
| Цена T1/T2/T3 | 16 / 20 / 24g (личные) |

Автотриггер: HP < 50% и враг в радиусе 180 px или бой.

## Промпт

[AssetPrompts.md#goblin_potion_stoneskin](../AssetPrompts.md#goblin_potion_stoneskin)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game item icon, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with slate-gray and ochre accent, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a squat square-shouldered clay bottle filled with opaque gray-brown potion, the bottle surface carved to look like cracked stone slabs with tiny moss specks, a stone plug stopper, a small dangling obsidian shard charm on a cord. 3/4 top-down view, no character, no hand. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no background scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped object, no multiple bottles.
```

</details>

---
[← Предметы](Items.md) · [Гоблины](../Goblins.md)
