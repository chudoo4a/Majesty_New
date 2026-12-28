# Пугало-блуждун — `enemy_wandering_scarecrow`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Луга](Bestiary-meadow.md) · [Ростер](MonsterRoster.md)

**Tier 2** · роль: **засадник** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `WANDERING_SCARECROW` (индекс 8, existing)

📄 **JSON монстра:** [enemy_wandering_scarecrow.json](../../../data/bestiary/json/enemy_wandering_scarecrow.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_wandering_scarecrow/enemy_wandering_scarecrow_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_wandering_scarecrow/enemy_wandering_scarecrow_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_wandering_scarecrow/enemy_wandering_scarecrow_preview.png" width="380" alt="Пугало-блуждун — превью">

- [Превью](../../../assets/sprites/enemies/enemy_wandering_scarecrow/enemy_wandering_scarecrow_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_wandering_scarecrow/enemy_wandering_scarecrow_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_wandering_scarecrow/enemy_wandering_scarecrow_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_wandering_scarecrow/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `333×144 px`

## Описание

Ожившее пугало: неподвижно стоит в траве, пока его не тронут, затем бросается с коротким рывком; слаб в бою.

**Заметки дизайна:** T2 хитрая мина: игрок сам решает, тревожить ли её; урон 3, 18 HP — не ломает ранний баланс. Ассет доработать.

Теги: `new`, `neutral`, `ambush`, `meadow`, `trap`

## Особенности

- Рывок: ×1.40 скорости.
- Нейтральный: не атакует первым, пока его не спровоцируют или не подойдут вплотную.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома.
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 15 + Сила 3 | **18** |
| Урон | 2 + floor(Сила/2) | **3** |
| Скорость | 52 + Ловкость 2 | **54.0** |
| Задержка атаки | 1.24 − 0.02×Ловкость | **1.20 с** |
| Дальность атаки | 18 | — |
| Радиус агра/дома/поводка | 110 / 60 / 150 | — |
| Броня / бронепробитие | 0 / 0 | — |
| Опыт за убийство | 8 | 8 |
| Бонус к золоту | +1 | — |
| Пассивный опыт | каждые 40 с | 40 с |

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
| 1 | 18 | 3 | 2.5 | 54.0 | 1.20 | 8 | 40 |
| 2 | 21 | 4 | 3.3 | 54.0 | 1.20 | 13 | 52 |
| 3 | 24 | 5 | 4.2 | 54.0 | 1.20 | 18 | 64 |
| 4 | 28 | 7 | 5.8 | 54.0 | 1.20 | 23 | 76 |
| 5 | 31 | 8 | 6.7 | 54.0 | 1.20 | 28 | 88 |
| 6 | 35 | 9 | 7.5 | 54.0 | 1.20 | 33 | 100 |
| 7 | 39 | 11 | 9.2 | 54.0 | 1.20 | 38 | 112 |
| 8 | 43 | 12 | 10.0 | 54.0 | 1.20 | 43 | 124 |
| 9 | 48 | 14 | 11.7 | 54.0 | 1.20 | 48 | 136 |
| 10 | 52 | 15 | 12.5 | 54.0 | 1.20 | 53 | 148 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / да / нет |
| Кайт | `none` |
| Замедление ударом | нет |
| Рывок / реген | ×1.40 / 0.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Нейтрал-обманка: стоит до провокации (аггро 110), после удара — короткий рывок ×1.4; не отступает. Страх как подсистема в v1 не вводится.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | meadow |
| Давление | 0…∞ |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | нет |
| Обитатель биома / босс | да / нет |

Не в волнах (нейтрал); биом-население 1–2 у полей; позже страж POI/логово-пугало.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#meadow_t2_3)
Заголовок: 3. Пугало-блуждун — T2, Луга

> Роль: обманная угроза · Боевая модель: стоит неподвижно, пугает рывком, слаб в бою

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Пугало-блуждун. Appearance: ожившее пугало из мешковины и соломы, перекошенная тыквенная голова. Biome flavor: Луга (tier 2/10). Role/behavior cue: обманная угроза; стоит неподвижно, пугает рывком, слаб в бою. Small simple shapes, low-threat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#meadow_t2_3](MonsterRosterPrompts.md#meadow_t2_3)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_wandering_scarecrow.json)
