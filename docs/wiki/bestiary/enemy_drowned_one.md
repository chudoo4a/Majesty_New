# Утопленник-бродяга — `enemy_drowned_one`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Топь](Bestiary-bog.md) · [Ростер](MonsterRoster.md)

**Tier 3** · роль: **хвататель** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `DROWNED_ONE` (индекс 10, existing)

📄 **JSON монстра:** [enemy_drowned_one.json](../../../data/bestiary/json/enemy_drowned_one.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_drowned_one/enemy_drowned_one_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_drowned_one/enemy_drowned_one_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_drowned_one/enemy_drowned_one_preview.png" width="380" alt="Утопленник-бродяга — превью">

- [Превью](../../../assets/sprites/enemies/enemy_drowned_one/enemy_drowned_one_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_drowned_one/enemy_drowned_one_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_drowned_one/enemy_drowned_one_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_drowned_one/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `170×177 px`

## Описание

Медленный утопленник топи: хватает и замедляет цель, не отступает и держит линию.

**Заметки дизайна:** T3 болотный танк-лайт: 26 HP/4 dmg, медленный, держит и замедляет; не догоняет короля в волне — лучше в логове/охране. Ассет доработать.

Теги: `new`, `undead`, `controller`, `slow`, `bog`

## Особенности

- Замедляет цель ударом: скорость ×0.75 на 1.5 с.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; волны (controller); логова (bog_hollow).
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 21 + Сила 5 | **26** |
| Урон | 2 + floor(Сила/2) | **4** |
| Скорость | 37 + Ловкость 1 | **38.0** |
| Задержка атаки | 1.32 − 0.02×Ловкость | **1.30 с** |
| Дальность атаки | 18 | — |
| Радиус агра/дома/поводка | 150 / 90 / 230 | — |
| Броня / бронепробитие | 1 / 0 | — |
| Опыт за убийство | 13 | 13 |
| Бонус к золоту | +2 | — |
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
| 1 | 26 | 4 | 3.1 | 38.0 | 1.30 | 13 | 45 |
| 2 | 29 | 5 | 3.8 | 38.0 | 1.30 | 18 | 58 |
| 3 | 33 | 6 | 4.6 | 38.0 | 1.30 | 23 | 72 |
| 4 | 37 | 8 | 6.2 | 38.0 | 1.30 | 28 | 86 |
| 5 | 41 | 9 | 6.9 | 38.0 | 1.30 | 33 | 99 |
| 6 | 45 | 10 | 7.7 | 38.0 | 1.30 | 38 | 112 |
| 7 | 49 | 12 | 9.2 | 38.0 | 1.30 | 43 | 126 |
| 8 | 54 | 13 | 10.0 | 38.0 | 1.30 | 48 | 140 |
| 9 | 59 | 15 | 11.5 | 38.0 | 1.30 | 53 | 153 |
| 10 | 64 | 17 | 13.1 | 38.0 | 1.30 | 58 | 166 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / нет |
| Кайт | `none` |
| Замедление ударом | ×0.75 на 1.5 с |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Очень медленный граббер: удар замедляет 0.75×/1.5с (H2); нежить — не отступает (H4).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | bog |
| Давление | 10…20 |
| Слоты волн | controller |
| Логова | bog_hollow |
| Роли охраны | нет |
| Обитатель биома / босс | да / нет |

Пулы волн топи P10–20 (контроллер ≤1); логово bog_hollow (resident/defender).

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#bog_t3_1)
Заголовок: 1. Утопленник-бродяга — T3, Топь

> Роль: нежить-медляк · Боевая модель: хватает и тянет, медленный

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Утопленник-бродяга. Appearance: раздувшийся утопленник в водорослях. Biome flavor: Топь (tier 3/10). Role/behavior cue: нежить-медляк; хватает и тянет, медленный. Small simple shapes, low-threat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#bog_t3_1](MonsterRosterPrompts.md#bog_t3_1)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_drowned_one.json)
