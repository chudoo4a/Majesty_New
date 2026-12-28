# Теневой лучник — `enemy_shadow_archer`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Тёмный лес](Bestiary-dark_forest.md) · [Ростер](MonsterRoster.md)

**Tier 4** · роль: **ranged_damage** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `SHADOW_ARCHER` (индекс 13, existing)

📄 **JSON монстра:** [enemy_shadow_archer.json](../../../data/bestiary/json/enemy_shadow_archer.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_shadow_archer/enemy_shadow_archer_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_shadow_archer/enemy_shadow_archer_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_shadow_archer/enemy_shadow_archer_preview.png" width="380" alt="Теневой лучник — превью">

- [Превью](../../../assets/sprites/enemies/enemy_shadow_archer/enemy_shadow_archer_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_shadow_archer/enemy_shadow_archer_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_shadow_archer/enemy_shadow_archer_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_shadow_archer/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `336×139 px`

## Описание

Теневой стрелок тёмного леса: бьёт с 150 px, пробивает броню и меняет позицию.

**Заметки дизайна:** T4 «ARCHER+»: 25 HP/8 dmg/pen 1, но раньше P16 не появляется, чтобы не усилить ранние волны леса.

Теги: `new`, `undead`, `ranged`, `damage`, `dark_forest`

## Особенности

- Дальний бой: дальность атаки 150 px, кайт `backoff` (мин. дистанция 0 px).
- Бронепробитие: 1 (игнорирует часть брони цели).
- Умный ИИ: реагирует на шум, следы и потерю цели.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; волны (ranged).

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 20 + Сила 5 | **25** |
| Урон | 6 + floor(Сила/2) | **8** |
| Скорость | 41 + Ловкость 3 | **44.0** |
| Задержка атаки | 1.56 − 0.02×Ловкость | **1.50 с** |
| Дальность атаки | 150 | — |
| Радиус агра/дома/поводка | 240 / 110 / 300 | — |
| Броня / бронепробитие | 0 / 1 | — |
| Опыт за убийство | 18 | 18 |
| Бонус к золоту | +4 | — |
| Пассивный опыт | каждые 45 с | 45 с |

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
| 1 | 25 | 8 | 5.3 | 44.0 | 1.50 | 18 | 45 |
| 2 | 28 | 9 | 6.0 | 44.0 | 1.50 | 23 | 58 |
| 3 | 32 | 11 | 7.3 | 44.0 | 1.50 | 28 | 72 |
| 4 | 36 | 12 | 8.0 | 44.0 | 1.50 | 33 | 86 |
| 5 | 40 | 13 | 8.7 | 44.0 | 1.50 | 38 | 99 |
| 6 | 44 | 15 | 10.0 | 44.0 | 1.50 | 43 | 112 |
| 7 | 48 | 17 | 11.3 | 44.0 | 1.50 | 48 | 126 |
| 8 | 53 | 18 | 12.0 | 44.0 | 1.50 | 53 | 140 |
| 9 | 57 | 20 | 13.3 | 44.0 | 1.50 | 58 | 153 |
| 10 | 62 | 22 | 14.7 | 44.0 | 1.50 | 63 | 166 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | да / нет / нет |
| Кайт | `backoff` |
| Замедление ударом | нет |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `default` (порог 0.30) |
| В волне охотится на короля | да |

Умный скрытный лучник: range 150, кайт H1; обязательно учитывать в общем ranged cap 3 (H7).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | dark_forest |
| Давление | 16…32 |
| Слоты волн | ranged |
| Логова | нет |
| Роли охраны | нет |
| Обитатель биома / босс | да / нет |

Пулы волн тёмного леса P16–32 (ranged-слот, общий cap 3); биом-население 1–2; позже охрана ключей.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#dark_forest_t4_3)
Заголовок: 3. Теневой лучник — T4, Тёмный лес

> Роль: дальний дамагер · Боевая модель: стреляет из темноты, меняет позицию

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Теневой лучник. Appearance: эльфоподобный скелет/теневой лучник в плаще. Biome flavor: Тёмный лес (tier 4/10). Role/behavior cue: дальний дамагер; стреляет из темноты, меняет позицию. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#dark_forest_t4_3](MonsterRosterPrompts.md#dark_forest_t4_3)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_shadow_archer.json)
