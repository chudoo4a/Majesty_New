# Падший рыцарь-труп — `enemy_fallen_knight`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Луга](Bestiary-meadow.md) · [Ростер](MonsterRoster.md)

**Tier 7** · роль: **элитный босс** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `FALLEN_KNIGHT` (индекс 19, existing)

📄 **JSON монстра:** [enemy_fallen_knight.json](../../../data/bestiary/json/enemy_fallen_knight.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_fallen_knight/enemy_fallen_knight_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_fallen_knight/enemy_fallen_knight_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_fallen_knight/enemy_fallen_knight_preview.png" width="380" alt="Падший рыцарь-труп — превью">

- [Превью](../../../assets/sprites/enemies/enemy_fallen_knight/enemy_fallen_knight_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_fallen_knight/enemy_fallen_knight_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_fallen_knight/enemy_fallen_knight_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_fallen_knight/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `159×144 px`

## Описание

Падший рыцарь-труп — уникальный босс старого поля боя: тяжёлый пехотинец со щитом, высокой бронёй и медленным разворотом; не отступает.

**Заметки дизайна:** T7 уникальный босс: 200 HP/25 dmg (поднят повторно); не в волнах/логовах.

Теги: `new`, `undead`, `tank`, `boss`, `heavy`, `meadow`

## Особенности

- Бронепробитие: 4 (игнорирует часть брони цели).
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Босс: уникальный POI, не появляется в обычных волнах и логовах.
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 1180 + Сила 20 | **1200** |
| Урон | 45 + floor(Сила/2) | **55** |
| Скорость | 50 + Ловкость 2 | **52.0** |
| Задержка атаки | 1.14 − 0.02×Ловкость | **1.10 с** |
| Дальность атаки | 22 | — |
| Радиус агра/дома/поводка | 240 / 110 / 280 | — |
| Броня / бронепробитие | 9 / 4 | — |
| Опыт за убийство | 40 | 40 |
| Бонус к золоту | +4 | — |
| Пассивный опыт | каждые 65 с | 65 с |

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
| 1 | 1200 | 55 | 50.0 | 52.0 | 1.10 | 40 | 65 |
| 2 | 1262 | 58 | 52.7 | 52.0 | 1.10 | 45 | 84 |
| 3 | 1324 | 60 | 54.5 | 52.0 | 1.10 | 50 | 104 |
| 4 | 1387 | 63 | 57.3 | 52.0 | 1.10 | 55 | 124 |
| 5 | 1450 | 66 | 60.0 | 52.0 | 1.10 | 60 | 143 |
| 6 | 1513 | 69 | 62.7 | 52.0 | 1.10 | 65 | 162 |
| 7 | 1576 | 72 | 65.5 | 52.0 | 1.10 | 70 | 182 |
| 8 | 1639 | 75 | 68.2 | 52.0 | 1.10 | 75 | 202 |
| 9 | 1702 | 78 | 70.9 | 52.0 | 1.10 | 80 | 221 |
| 10 | 1766 | 81 | 73.6 | 52.0 | 1.10 | 85 | 240 |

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

Нежить: не отступает (H4); не smart, короля не предпочитает; броня 3 — предел, иначе отряд ур.1–2 почти не пробивает.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | meadow |
| Давление | 40…52 |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | boss_poi |
| Обитатель биома / босс | нет / да |

Только луга: уникальный POI-босс «старое поле боя» (role=guard, boss_poi), не в волнах и не в логовах.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#meadow_t7_3)
Заголовок: 3. Падший рыцарь-труп — T7, Луга

> Роль: тяжёлый пехотинец · Боевая модель: щит+меч, высокий армор, медленный разворот

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Падший рыцарь-труп. Appearance: заржавевший рыцарь-нежить в поле, травы в щелях брони. Biome flavor: Луга (tier 7/10). Role/behavior cue: тяжёлый пехотинец; щит+меч, высокий армор, медленный разворот. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#meadow_t7_3](MonsterRosterPrompts.md#meadow_t7_3)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_fallen_knight.json)
