# Ключ портала (осколок) — `portal_key`

[← Предметы](Items.md) · [Гоблины](../Goblins.md) · [Промпты ассетов](../AssetPrompts.md)

**Ассет:** ожидает генерации · [Промпт](../AssetPrompts.md#goblin_portal_key)

## Ассет

<img src="../../../../assets/sprites/items/portal_key/portal_key.png" width="200" alt="Ключ портала (осколок) — ассет (ожидает генерации)">

- Ожидаемый файл: `assets/sprites/items/portal_key/portal_key.png` (одиночный спрайт/иконка, фон `#b5b5ae` под вырезку)
- Статус: **ассет ещё не создан**, ссылка ведёт на будущий файл после генерации по промпту.

## Описание

Кусок ключа экспедиции: 3 осколка открывают портал (затем ритуал в режиме `ritual`). Сейчас в `expedition.gd` рисуется упрощённо кругом и подписью «Ключ». Осколки стерегут монстры; сбор — канал 3 с при отсутствии живых стражей в 140 px.

## Параметры

| Свойство | Значение |
|---|---|
| Тип | Сюжетный предмет (экспедиция) |
| Количество | 3 на карту (в ритуале — 3–4) |
| Спавн | `t = 0.24 / 0.50 / 0.78` маршрута, отступ 300–360 px |
| Сбор | Канал 3.0 с при 0 живых стражей в 140 px |
| Сейчас в игре | Временная отрисовка `_draw` (золотой круг + подпись) |

Нужен видимый предмет в мире (≈28–36 px) с лёгким свечением, чтобы игрок различал осколок среди травы и камней.

## Промпт

[AssetPrompts.md#goblin_portal_key](../AssetPrompts.md#goblin_portal_key)

<details>
<summary>Показать текст промпта (EN)</summary>

```text
2D fantasy strategy game world item sprite, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with glowing teal-gold accent, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Single object centered: a broken ornate bronze portal key shard, half of a key shape with jagged broken edge, an inset glowing cyan crystal core, small engraved spiral runes (no letters), a frayed leather cord loop, soft golden sparkles around the crystal. 3/4 top-down view, no character, no hand, no portal. No text, no labels, no letters or numbers, no watermark, no logo, no frame, no background scenery, no photo, no 3D render, no pixel art, no blur, no neon oversaturation, no cropped object, no multiple keys.
```

</details>

---
[← Предметы](Items.md) · [Гоблины](../Goblins.md)
