# Илистый элементаль — `enemy_mud_elemental`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Топь](Bestiary-bog.md) · [Ростер](MonsterRoster.md)

**Tier 5** · роль: **контроллер-танк** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `MUD_ELEMENTAL` (индекс 14, existing)

📄 **JSON монстра:** [enemy_mud_elemental.json](../../../data/bestiary/json/enemy_mud_elemental.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_mud_elemental/enemy_mud_elemental_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_mud_elemental/enemy_mud_elemental_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_mud_elemental/enemy_mud_elemental_preview.png" width="380" alt="Илистый элементаль — превью">

- [Превью](../../../assets/sprites/enemies/enemy_mud_elemental/enemy_mud_elemental_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_mud_elemental/enemy_mud_elemental_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_mud_elemental/enemy_mud_elemental_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_mud_elemental/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `178×159 px`

## Описание

Илистый элементаль топи: тяжёлый контроллер, замедляющий удары и не отступающий.

**Заметки дизайна:** T5 контроллер-танк: 52 HP/броня 2/8 dmg — верх допустимого для T5; держать вне обычных волн до отдельного прогона. Ассет доработать.

Теги: `new`, `elemental`, `controller`, `slow`, `bog`

## Особенности

- Замедляет цель ударом: скорость ×0.70 на 1.5 с.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: логова (bog_hollow); стражи (poi).
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 45 + Сила 7 | **52** |
| Урон | 5 + floor(Сила/2) | **8** |
| Скорость | 38 + Ловкость 2 | **40.0** |
| Задержка атаки | 1.44 − 0.02×Ловкость | **1.40 с** |
| Дальность атаки | 22 | — |
| Радиус агра/дома/поводка | 170 / 100 / 260 | — |
| Броня / бронепробитие | 2 / 0 | — |
| Опыт за убийство | 22 | 22 |
| Бонус к золоту | +3 | — |
| Пассивный опыт | каждые 60 с | 60 с |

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
| 1 | 52 | 8 | 5.7 | 40.0 | 1.40 | 22 | 60 |
| 2 | 57 | 9 | 6.4 | 40.0 | 1.40 | 27 | 78 |
| 3 | 62 | 11 | 7.9 | 40.0 | 1.40 | 32 | 96 |
| 4 | 67 | 12 | 8.6 | 40.0 | 1.40 | 37 | 114 |
| 5 | 72 | 13 | 9.3 | 40.0 | 1.40 | 42 | 132 |
| 6 | 78 | 15 | 10.7 | 40.0 | 1.40 | 47 | 150 |
| 7 | 83 | 17 | 12.1 | 40.0 | 1.40 | 52 | 168 |
| 8 | 89 | 18 | 12.9 | 40.0 | 1.40 | 57 | 186 |
| 9 | 95 | 20 | 14.3 | 40.0 | 1.40 | 62 | 204 |
| 10 | 102 | 22 | 15.7 | 40.0 | 1.40 | 67 | 222 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / нет |
| Кайт | `none` |
| Замедление ударом | ×0.70 на 1.5 с |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Элементаль: удар замедляет 0.70×/1.5с (H2), не отступает; «топкие зоны» — новая подсистема, в v1 пропущены.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | bog |
| Давление | 20…∞ |
| Слоты волн | нет |
| Логова | bog_hollow |
| Роли охраны | poi |
| Обитатель биома / босс | нет / нет |

v1 — только логово/охрана POI (resident/defender/guard), не в волны; после прогонов можно добавить контроллер-слот P20+.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#bog_t5_2)
Заголовок: 2. Илистый элементаль — T5, Топь

> Роль: контроль местности · Боевая модель: создаёт топкие зоны, бьёт волной грязи

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Илистый элементаль. Appearance: живой ком грязи и камыша. Biome flavor: Топь (tier 5/10). Role/behavior cue: контроль местности; создаёт топкие зоны, бьёт волной грязи. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#bog_t5_2](MonsterRosterPrompts.md#bog_t5_2)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_mud_elemental.json)
