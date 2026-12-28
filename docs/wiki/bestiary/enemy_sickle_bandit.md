# Косарь-разбойничек — `enemy_sickle_bandit`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Луга](Bestiary-meadow.md) · [Ростер](MonsterRoster.md)

**Tier 4** · роль: **застрельщик** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `SICKLE_BANDIT` (индекс 12, existing)

📄 **JSON монстра:** [enemy_sickle_bandit.json](../../../data/bestiary/json/enemy_sickle_bandit.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_sickle_bandit/enemy_sickle_bandit_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_sickle_bandit/enemy_sickle_bandit_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_sickle_bandit/enemy_sickle_bandit_preview.png" width="380" alt="Косарь-разбойничек — превью">

- [Превью](../../../assets/sprites/enemies/enemy_sickle_bandit/enemy_sickle_bandit_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_sickle_bandit/enemy_sickle_bandit_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_sickle_bandit/enemy_sickle_bandit_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_sickle_bandit/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `199×145 px`

## Описание

Пеший застрельщик с косой: умный дуэлянт, держит дистанцию 34 px и отходит при сближении.

**Заметки дизайна:** T4 пеший дуэлянт: 26 HP/7 dmg/броня 1/pen 1; ближе, чем ROAD_RAIDER (range 170), но заметно больнее в упор.

Теги: `new`, `humanoid`, `skirmisher`, `melee`, `meadow`

## Особенности

- Бронепробитие: 1 (игнорирует часть брони цели).
- Умный ИИ: реагирует на шум, следы и потерю цели.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; волны (melee).

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 22 + Сила 4 | **26** |
| Урон | 5 + floor(Сила/2) | **7** |
| Скорость | 57 + Ловкость 5 | **62.0** |
| Задержка атаки | 1.15 − 0.02×Ловкость | **1.05 с** |
| Дальность атаки | 34 | — |
| Радиус агра/дома/поводка | 220 / 130 / 300 | — |
| Броня / бронепробитие | 1 / 1 | — |
| Опыт за убийство | 16 | 16 |
| Бонус к золоту | +3 | — |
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
| 1 | 26 | 7 | 6.7 | 62.0 | 1.05 | 16 | 45 |
| 2 | 29 | 8 | 7.6 | 62.0 | 1.05 | 21 | 58 |
| 3 | 33 | 10 | 9.5 | 62.0 | 1.05 | 26 | 72 |
| 4 | 37 | 11 | 10.5 | 62.0 | 1.05 | 31 | 86 |
| 5 | 41 | 12 | 11.4 | 62.0 | 1.05 | 36 | 99 |
| 6 | 45 | 14 | 13.3 | 62.0 | 1.05 | 41 | 112 |
| 7 | 49 | 15 | 14.3 | 62.0 | 1.05 | 46 | 126 |
| 8 | 54 | 17 | 16.2 | 62.0 | 1.05 | 51 | 140 |
| 9 | 59 | 19 | 18.1 | 62.0 | 1.05 | 56 | 153 |
| 10 | 64 | 20 | 19.0 | 62.0 | 1.05 | 61 | 166 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | да / нет / нет |
| Кайт | `backoff` (мин. дистанция 22) |
| Замедление ударом | нет |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `default` (порог 0.30) |
| В волне охотится на короля | да |

Умный дуэлянт: range 34, короткий кайт-отход (H1), cd 1.05 — не снижать.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | meadow, old_road |
| Давление | 16…28 |
| Слоты волн | melee |
| Логова | нет |
| Роли охраны | нет |
| Обитатель биома / босс | да / нет |

Пулы волн лугов/старой дороги P16–28; биом-население 2–3; позже охрана ключей/клеток.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#meadow_t4_3)
Заголовок: 3. Косарь-разбойничек — T4, Луга

> Роль: пеший застрельщик · Боевая модель: держит дистанцию серпом/косой, режет при сближении

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Косарь-разбойничек. Appearance: худой бандит в соломенной шляпе с кривой косой. Biome flavor: Луга (tier 4/10). Role/behavior cue: пеший застрельщик; держит дистанцию серпом/косой, режет при сближении. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#meadow_t4_3](MonsterRosterPrompts.md#meadow_t4_3)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_sickle_bandit.json)
