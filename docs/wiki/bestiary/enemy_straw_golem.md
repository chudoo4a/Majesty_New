# Соломенный голем — `enemy_straw_golem`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Луга](Bestiary-meadow.md) · [Ростер](MonsterRoster.md)

**Tier 4** · роль: **танк** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `STRAW_GOLEM` (индекс 11, existing)

📄 **JSON монстра:** [enemy_straw_golem.json](../../../data/bestiary/json/enemy_straw_golem.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_straw_golem/enemy_straw_golem_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_straw_golem/enemy_straw_golem_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_straw_golem/enemy_straw_golem_preview.png" width="380" alt="Соломенный голем — превью">

- [Превью](../../../assets/sprites/enemies/enemy_straw_golem/enemy_straw_golem_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_straw_golem/enemy_straw_golem_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_straw_golem/enemy_straw_golem_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_straw_golem/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `162×144 px`

## Описание

Соломенный голем лугов: неповоротливая танковая стена с запасом HP и слабым, но вязким ударом.

**Заметки дизайна:** T4 танк-стена: 44 HP/броня 2/7 dmg, очень медленный; «боится огня» без огненной подсистемы не реализуется.

Теги: `new`, `construct`, `tank`, `guard`, `meadow`

## Особенности

- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; стражи (key, cell, poi).
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 37 + Сила 7 | **44** |
| Урон | 4 + floor(Сила/2) | **7** |
| Скорость | 29 + Ловкость 1 | **30.0** |
| Задержка атаки | 1.52 − 0.02×Ловкость | **1.50 с** |
| Дальность атаки | 20 | — |
| Радиус агра/дома/поводка | 160 / 90 / 220 | — |
| Броня / бронепробитие | 2 / 0 | — |
| Опыт за убийство | 17 | 17 |
| Бонус к золоту | +2 | — |
| Пассивный опыт | каждые 70 с | 70 с |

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
| 1 | 44 | 7 | 4.7 | 30.0 | 1.50 | 17 | 70 |
| 2 | 48 | 8 | 5.3 | 30.0 | 1.50 | 22 | 91 |
| 3 | 53 | 10 | 6.7 | 30.0 | 1.50 | 27 | 112 |
| 4 | 57 | 11 | 7.3 | 30.0 | 1.50 | 32 | 133 |
| 5 | 62 | 12 | 8.0 | 30.0 | 1.50 | 37 | 154 |
| 6 | 68 | 14 | 9.3 | 30.0 | 1.50 | 42 | 175 |
| 7 | 73 | 15 | 10.0 | 30.0 | 1.50 | 47 | 196 |
| 8 | 78 | 17 | 11.3 | 30.0 | 1.50 | 52 | 217 |
| 9 | 84 | 19 | 12.7 | 30.0 | 1.50 | 57 | 238 |
| 10 | 90 | 20 | 13.3 | 30.0 | 1.50 | 62 | 259 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / нет |
| Кайт | `none` |
| Замедление ударом | нет |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Конструкт: не отступает (H4), не спит; броня 2 — не поднимать выше, иначе низкоуровневый отряд не пробьёт.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | meadow |
| Давление | 0…∞ |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | key, cell, poi |
| Обитатель биома / босс | да / нет |

Не в волны (не догонит); биом-население 1; охрана ключей/клеток/POI (guard); логово соломенной фермы — позже.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#meadow_t4_2)
Заголовок: 2. Соломенный голем — T4, Луга

> Роль: медленный танк · Боевая модель: много HP, слабый но вязкий урон, боится огня

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Соломенный голем. Appearance: грубый голем из соломы и верёвок, светящиеся угли внутри. Biome flavor: Луга (tier 4/10). Role/behavior cue: медленный танк; много HP, слабый но вязкий урон, боится огня. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#meadow_t4_2](MonsterRosterPrompts.md#meadow_t4_2)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_straw_golem.json)
