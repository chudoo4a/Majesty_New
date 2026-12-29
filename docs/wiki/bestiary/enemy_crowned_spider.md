# Король пауков — `enemy_crowned_spider`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Тёмный лес](Bestiary-dark_forest.md) · [Ростер](MonsterRoster.md)

**Tier 9** · роль: **босс** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `CROWNED_SPIDER` (индекс 22, existing)

📄 **JSON монстра:** [enemy_crowned_spider.json](../../../data/bestiary/json/enemy_crowned_spider.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_crowned_spider/enemy_crowned_spider_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_crowned_spider/enemy_crowned_spider_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_crowned_spider/enemy_crowned_spider_preview.png" width="380" alt="Король пауков — превью">

- [Превью](../../../assets/sprites/enemies/enemy_crowned_spider/enemy_crowned_spider_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_crowned_spider/enemy_crowned_spider_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_crowned_spider/enemy_crowned_spider_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_crowned_spider/)

Сетка: `4×8` · клетка в игре: **96×96 px** · нативный размер кадра: `309×150 px`

## Описание

Король пауков: босс-засадник тёмного леса с паутиной-замедлением, высокой броней и скоростью; призыв паучат в v2.

**Заметки дизайна:** T9 уникальный босс: 420 HP/42 dmg (поднят повторно); не в волнах/логовах.

Теги: `new`, `boss`, `apex`, `dark_forest`, `venom`, `slow`, `needs_decision`

## Особенности

- Замедляет цель ударом: скорость ×0.65 на 2.0 с.
- Бронепробитие: 6 (игнорирует часть брони цели).
- Умный ИИ: реагирует на шум, следы и потерю цели.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Босс: уникальный POI, не появляется в обычных волнах и логовах.
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 2280 + Сила 20 | **2300** |
| Урон | 85 + floor(Сила/2) | **95** |
| Скорость | 68 + Ловкость 10 | **78.0** |
| Задержка атаки | 1.20 − 0.02×Ловкость | **1.00 с** |
| Дальность атаки | 18 | — |
| Радиус агра/дома/поводка | 300 / 120 / 340 | — |
| Броня / бронепробитие | 12 / 6 | — |
| Опыт за убийство | 80 | 80 |
| Бонус к золоту | +13 | — |
| Пассивный опыт | каждые 75 с | 75 с |

> Формулы соответствуют `scripts/enemy.gd::_apply_type_stats` / `_recalc_stats`. Значения 1 уровня — расчётные, без давления мира.

## Как уровень влияет на параметры

При повышении уровня (опыт за убийства/награды, пассивный опыт, менторство/спарринг; предел — `wave_level_cap(P)` для волн до 12, `lair.level_cap` + укрепление для логова, до 9 у стражей):

- **HP** = `round((base_hp + Сила + 2×(ур−1)) × (1 + 0.05×(ур−1)))`
- **Урон** = `round((base_dmg + floor(Сила/2) + (ур−1)) × (1 + 0.03×(ур−1)))`
- **Опыт за убийство** = `exp_reward + 5×(ур−1)`
- **Скорость** (`base_speed + Ловкость`), **задержка атаки** (`max(0.3, base_cd − 0.02×Ловкость)`), **броня/бронепробитие**, дальности и радиусы — **от уровня не меняются**.
- **Пассивный опыт**: интервал `max(6, base_interval × (1 + 0.30×(ур−1)))`; в логове ×0.75, у лидера логова ×0.5, от давления ×`max(0.5, 1 − 0.015×P)`.
- **Давление мира (P)** дополнительно умножает HP и урон (отдельные множители для волн/логов; в таблице ниже не учтены).

| Уровень | HP | Урон | DPS | Скорость | Кд, с | Опыт | Пасс. опыт, с |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 2300 | 95 | 95.0 | 78.0 | 1.00 | 80 | 75 |
| 2 | 2417 | 99 | 99.0 | 78.0 | 1.00 | 85 | 98 |
| 3 | 2534 | 103 | 103.0 | 78.0 | 1.00 | 90 | 120 |
| 4 | 2652 | 107 | 107.0 | 78.0 | 1.00 | 95 | 142 |
| 5 | 2770 | 111 | 111.0 | 78.0 | 1.00 | 100 | 165 |
| 6 | 2888 | 115 | 115.0 | 78.0 | 1.00 | 105 | 188 |
| 7 | 3006 | 119 | 119.0 | 78.0 | 1.00 | 110 | 210 |
| 8 | 3124 | 123 | 123.0 | 78.0 | 1.00 | 115 | 232 |
| 9 | 3242 | 128 | 128.0 | 78.0 | 1.00 | 120 | 255 |
| 10 | 3361 | 132 | 132.0 | 78.0 | 1.00 | 125 | 278 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | да / нет / нет |
| Кайт | `none` |
| Замедление ударом | ×0.65 на 2.0 с |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Босс-засадник: паутина замедляет 0.65×/2.0с (H2), не отступает, призыв паучат — v2; цель — гоблины (король только если рядом никого).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | dark_forest |
| Давление | 64…∞ |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | boss_poi |
| Обитатель биома / босс | нет / да |

Только тёмный лес: уникальный POI-босс «паучья бездна» (role=guard, boss_poi), P64+; никогда в волны.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#dark_forest_t9_2)
Заголовок: 2. Король пауков — T9, Тёмный лес

> Роль: босс-засадник · Боевая модель: массовая паутина, прыжки, яд

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Король пауков. Appearance: гигантский паук с короной хитина. Biome flavor: Тёмный лес (tier 9/10). Role/behavior cue: босс-засадник; массовая паутина, прыжки, яд. Large boss-tier silhouette, menacing but stylized, bulky, battle-scarred, extra readable. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 96x96 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#dark_forest_t9_2](MonsterRosterPrompts.md#dark_forest_t9_2)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_crowned_spider.json)
