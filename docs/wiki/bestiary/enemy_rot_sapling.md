# Гнилой энтинг — `enemy_rot_sapling`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Тёмный лес](Bestiary-dark_forest.md) · [Ростер](MonsterRoster.md)

**Tier 6** · роль: **контроллер** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `ROT_SAPLING` (индекс 16, existing)

📄 **JSON монстра:** [enemy_rot_sapling.json](../../../data/bestiary/json/enemy_rot_sapling.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_rot_sapling/enemy_rot_sapling_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_rot_sapling/enemy_rot_sapling_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_rot_sapling/enemy_rot_sapling_preview.png" width="380" alt="Гнилой энтинг — превью">

- [Превью](../../../assets/sprites/enemies/enemy_rot_sapling/enemy_rot_sapling_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_rot_sapling/enemy_rot_sapling_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_rot_sapling/enemy_rot_sapling_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_rot_sapling/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `309×152 px`

## Описание

Гнилое дерево-энт тёмного леса: пускает корни, замедляет и не отступает; призыв грибков запланирован на v2.

**Заметки дизайна:** T6 контроллер-танк: 54 HP/11 dmg/броня 2; в v1 без призыва — просто вязкий замедлитель.

Теги: `new`, `plant`, `controller`, `slow`, `dark_forest`, `summoner_planned`

## Особенности

- Замедляет цель ударом: скорость ×0.65 на 1.5 с.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: логова (rot_grove).
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 45 + Сила 9 | **54** |
| Урон | 7 + floor(Сила/2) | **11** |
| Скорость | 35 + Ловкость 1 | **36.0** |
| Задержка атаки | 1.42 − 0.02×Ловкость | **1.40 с** |
| Дальность атаки | 26 | — |
| Радиус агра/дома/поводка | 180 / 120 / 260 | — |
| Броня / бронепробитие | 2 / 0 | — |
| Опыт за убийство | 30 | 30 |
| Бонус к золоту | +3 | — |
| Пассивный опыт | каждые 55 с | 55 с |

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
| 1 | 54 | 11 | 7.9 | 36.0 | 1.40 | 30 | 55 |
| 2 | 59 | 12 | 8.6 | 36.0 | 1.40 | 35 | 72 |
| 3 | 64 | 14 | 10.0 | 36.0 | 1.40 | 40 | 88 |
| 4 | 69 | 15 | 10.7 | 36.0 | 1.40 | 45 | 104 |
| 5 | 74 | 17 | 12.1 | 36.0 | 1.40 | 50 | 121 |
| 6 | 80 | 18 | 12.9 | 36.0 | 1.40 | 55 | 138 |
| 7 | 86 | 20 | 14.3 | 36.0 | 1.40 | 60 | 154 |
| 8 | 92 | 22 | 15.7 | 36.0 | 1.40 | 65 | 170 |
| 9 | 98 | 24 | 17.1 | 36.0 | 1.40 | 70 | 187 |
| 10 | 104 | 25 | 17.9 | 36.0 | 1.40 | 75 | 203 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / нет |
| Кайт | `none` |
| Замедление ударом | ×0.65 на 1.5 с |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Удар-корни замедляет 0.65×/1.5с (H2), не отступает; призыв грибков — v2 (H8, кап ≤2 шмыга, без золота).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | dark_forest |
| Давление | 33…∞ |
| Слоты волн | нет |
| Логова | rot_grove |
| Роли охраны | нет |
| Обитатель биома / босс | нет / нет |

v1 — логово rot_grove (resident/defender), не в волны; призыватель в волны не допускается.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#dark_forest_t6_2)
Заголовок: 2. Гнилой энтинг — T6, Тёмный лес

> Роль: контроллер зоны · Боевая модель: корни, замедление, призыв грибков

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Гнилой энтинг. Appearance: малое дерево-нежить с грибами. Biome flavor: Тёмный лес (tier 6/10). Role/behavior cue: контроллер зоны; корни, замедление, призыв грибков. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#dark_forest_t6_2](MonsterRosterPrompts.md#dark_forest_t6_2)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_rot_sapling.json)
