# Лесной вор-слизень — `enemy_bone_slime`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Тёмный лес](Bestiary-dark_forest.md) · [Ростер](MonsterRoster.md)

**Tier 3** · роль: **контроллер** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `BONE_SLIME` (индекс 9, existing)

📄 **JSON монстра:** [enemy_bone_slime.json](../../../data/bestiary/json/enemy_bone_slime.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_bone_slime/enemy_bone_slime_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_bone_slime/enemy_bone_slime_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_bone_slime/enemy_bone_slime_preview.png" width="380" alt="Лесной вор-слизень — превью">

- [Превью](../../../assets/sprites/enemies/enemy_bone_slime/enemy_bone_slime_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_bone_slime/enemy_bone_slime_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_bone_slime/enemy_bone_slime_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_bone_slime/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `338×138 px`

## Описание

Клейкий лесной слизень: медленный контроллер, чей удар замедляет гоблинов и ворует темп боя.

**Заметки дизайна:** T3 контроль темпа: 24 HP/броня 1/мало урона, но 2–3 слизня дают постоянное замедление — не больше одного контроллера на волну.

Теги: `new`, `controller`, `slow`, `ooze`, `dark_forest`

## Особенности

- Замедляет цель ударом: скорость ×0.70 на 2.0 с.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; волны (controller); логова (rot_hollow).

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 20 + Сила 4 | **24** |
| Урон | 2 + floor(Сила/2) | **4** |
| Скорость | 44 + Ловкость 2 | **46.0** |
| Задержка атаки | 1.14 − 0.02×Ловкость | **1.10 с** |
| Дальность атаки | 16 | — |
| Радиус агра/дома/поводка | 140 / 90 / 220 | — |
| Броня / бронепробитие | 1 / 0 | — |
| Опыт за убийство | 12 | 12 |
| Бонус к золоту | +2 | — |
| Пассивный опыт | каждые 35 с | 35 с |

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
| 1 | 24 | 4 | 3.6 | 46.0 | 1.10 | 12 | 35 |
| 2 | 27 | 5 | 4.5 | 46.0 | 1.10 | 17 | 46 |
| 3 | 31 | 6 | 5.5 | 46.0 | 1.10 | 22 | 56 |
| 4 | 35 | 8 | 7.3 | 46.0 | 1.10 | 27 | 66 |
| 5 | 38 | 9 | 8.2 | 46.0 | 1.10 | 32 | 77 |
| 6 | 43 | 10 | 9.1 | 46.0 | 1.10 | 37 | 88 |
| 7 | 47 | 12 | 10.9 | 46.0 | 1.10 | 42 | 98 |
| 8 | 51 | 13 | 11.8 | 46.0 | 1.10 | 47 | 108 |
| 9 | 56 | 15 | 13.6 | 46.0 | 1.10 | 52 | 119 |
| 10 | 61 | 17 | 15.5 | 46.0 | 1.10 | 57 | 130 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / нет |
| Кайт | `none` |
| Замедление ударом | ×0.70 на 2.0 с |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `default` (порог 0.30) |
| В волне охотится на короля | да |

Удар замедляет 0.70×/2.0с (хук H2); медленный, вязкий; в кампании отступает на 30%.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | dark_forest |
| Давление | 8…16 |
| Слоты волн | controller |
| Логова | rot_hollow |
| Роли охраны | нет |
| Обитатель биома / босс | да / нет |

Пулы волн тёмного леса P8–16 (контроллер-слот ≤1 на волну); логово rot_hollow (resident).

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#dark_forest_t3_3)
Заголовок: 3. Лесной вор-слизень — T3, Тёмный лес

> Роль: клейкий контроль · Боевая модель: замедляет слизью, ворует темп боя

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Лесной вор-слизень. Appearance: чёрно-зелёный слизень с костями внутри. Biome flavor: Тёмный лес (tier 3/10). Role/behavior cue: клейкий контроль; замедляет слизью, ворует темп боя. Small simple shapes, low-threat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#dark_forest_t3_3](MonsterRosterPrompts.md#dark_forest_t3_3)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_bone_slime.json)
