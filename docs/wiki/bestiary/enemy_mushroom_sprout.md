# Грибной шмыг — `enemy_mushroom_sprout`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Тёмный лес](Bestiary-dark_forest.md) · [Ростер](MonsterRoster.md)

**Tier 1** · роль: **дальний контроллер** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `MUSHROOM_SPROUT` (индекс 7, existing)

📄 **JSON монстра:** [enemy_mushroom_sprout.json](../../../data/bestiary/json/enemy_mushroom_sprout.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_mushroom_sprout/enemy_mushroom_sprout_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_mushroom_sprout/enemy_mushroom_sprout_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_mushroom_sprout/enemy_mushroom_sprout_preview.png" width="380" alt="Грибной шмыг — превью">

- [Превью](../../../assets/sprites/enemies/enemy_mushroom_sprout/enemy_mushroom_sprout_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_mushroom_sprout/enemy_mushroom_sprout_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_mushroom_sprout/enemy_mushroom_sprout_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_mushroom_sprout/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `167×135 px`

## Описание

Грибной дальник тёмного леса: плюётся спорами с 110 px, замедляет, кайтит и убегает.

**Заметки дизайна:** T1 ranged-засадник: слабый урон, но раздражает и учит снимать стрелков; строго в общем ranged cap.

Теги: `new`, `beast`, `ranged`, `venom`, `slow`, `early_game`, `dark_forest`

## Особенности

- Дальний бой: дальность атаки 110 px, кайт `backoff` (мин. дистанция 55 px).
- Замедляет цель ударом: скорость ×0.80 на 0.8 с.
- Умный ИИ: реагирует на шум, следы и потерю цели.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; волны (ranged).
- Отступление: режим `ratio`, порог HP 0.40.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 8 + Сила 1 | **9** |
| Урон | 2 + floor(Сила/2) | **2** |
| Скорость | 52 + Ловкость 4 | **56.0** |
| Задержка атаки | 1.88 − 0.02×Ловкость | **1.80 с** |
| Дальность атаки | 110 | — |
| Радиус агра/дома/поводка | 170 / 70 / 180 | — |
| Броня / бронепробитие | 0 / 0 | — |
| Опыт за убийство | 6 | 6 |
| Бонус к золоту | +0 | — |
| Пассивный опыт | каждые 30 с | 30 с |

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
| 1 | 9 | 2 | 1.1 | 56.0 | 1.80 | 6 | 30 |
| 2 | 12 | 3 | 1.7 | 56.0 | 1.80 | 11 | 39 |
| 3 | 14 | 4 | 2.2 | 56.0 | 1.80 | 16 | 48 |
| 4 | 17 | 5 | 2.8 | 56.0 | 1.80 | 21 | 57 |
| 5 | 20 | 7 | 3.9 | 56.0 | 1.80 | 26 | 66 |
| 6 | 24 | 8 | 4.4 | 56.0 | 1.80 | 31 | 75 |
| 7 | 27 | 9 | 5.0 | 56.0 | 1.80 | 36 | 84 |
| 8 | 31 | 11 | 6.1 | 56.0 | 1.80 | 41 | 93 |
| 9 | 35 | 12 | 6.7 | 56.0 | 1.80 | 46 | 102 |
| 10 | 39 | 14 | 7.8 | 56.0 | 1.80 | 51 | 111 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | да / нет / нет |
| Кайт | `backoff` (мин. дистанция 55) |
| Замедление ударом | ×0.80 на 0.8 с |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `ratio` (порог 0.40) |
| В волне охотится на короля | да |

Дальний споромёт: кайтит при d<55 (хук H1), при HP<40% отступает (H4); учитывается в общем ranged cap 3 (H7).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | dark_forest |
| Давление | 0…10 |
| Слоты волн | ranged |
| Логова | нет |
| Роли охраны | нет |
| Обитатель биома / босс | да / нет |

Пулы волн тёмного леса P0–10 (ranged-слот, общий cap 3); биом-население 2–3.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#dark_forest_t1_1)
Заголовок: 1. Грибной шмыг — T1, Тёмный лес

> Роль: мелкий ядозник · Боевая модель: плюётся спорами, убегает

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Грибной шмыг. Appearance: маленький грибной гуманоид с пятнистой шляпкой. Biome flavor: Тёмный лес (tier 1/10). Role/behavior cue: мелкий ядозник; плюётся спорами, убегает. Small simple shapes, low-threat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#dark_forest_t1_1](MonsterRosterPrompts.md#dark_forest_t1_1)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_mushroom_sprout.json)
