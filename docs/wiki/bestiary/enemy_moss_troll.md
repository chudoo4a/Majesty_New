# Заросший тролль — `enemy_moss_troll`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Луга](Bestiary-meadow.md) · [Ростер](MonsterRoster.md)

**Tier 6** · роль: **регенерирующий танк** · статус: **готов (не внедрён)** · ассет: **принят** · в игре: **да**

`enemy_type`: `MOSS_TROLL` (индекс 17, existing)

📄 **JSON монстра:** [enemy_moss_troll.json](../../../data/bestiary/json/enemy_moss_troll.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_moss_troll/enemy_moss_troll_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_moss_troll/enemy_moss_troll_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_moss_troll/enemy_moss_troll_preview.png" width="380" alt="Заросший тролль — превью">

- [Превью](../../../assets/sprites/enemies/enemy_moss_troll/enemy_moss_troll_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_moss_troll/enemy_moss_troll_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_moss_troll/enemy_moss_troll_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_moss_troll/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `159×144 px`

## Описание

Заросший тролль лугов: медленный регенерирующий танк с тяжёлым ударом и пробитием брони.

**Заметки дизайна:** T6 реген-танк: 68 HP/12 dmg/броня 2/pen 2; реген только вне боя, иначе волна с троллём на P36 становится непробиваемой.

Теги: `new`, `brute`, `tank`, `regen`, `heavy`, `meadow`

## Особенности

- Регенерация: 1.0%/с (условия — в заметках ниже).
- Бронепробитие: 2 (игнорирует часть брони цели).
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; волны (heavy); логова (troll_ravine).
- Отступление: режим `ratio`, порог HP 0.25.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 59 + Сила 9 | **68** |
| Урон | 8 + floor(Сила/2) | **12** |
| Скорость | 37 + Ловкость 1 | **38.0** |
| Задержка атаки | 1.42 − 0.02×Ловкость | **1.40 с** |
| Дальность атаки | 22 | — |
| Радиус агра/дома/поводка | 240 / 110 / 280 | — |
| Броня / бронепробитие | 2 / 2 | — |
| Опыт за убийство | 30 | 30 |
| Бонус к золоту | +4 | — |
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
| 1 | 68 | 12 | 8.6 | 38.0 | 1.40 | 30 | 70 |
| 2 | 74 | 13 | 9.3 | 38.0 | 1.40 | 35 | 91 |
| 3 | 79 | 15 | 10.7 | 38.0 | 1.40 | 40 | 112 |
| 4 | 85 | 16 | 11.4 | 38.0 | 1.40 | 45 | 133 |
| 5 | 91 | 18 | 12.9 | 38.0 | 1.40 | 50 | 154 |
| 6 | 98 | 20 | 14.3 | 38.0 | 1.40 | 55 | 175 |
| 7 | 104 | 21 | 15.0 | 38.0 | 1.40 | 60 | 196 |
| 8 | 111 | 23 | 16.4 | 38.0 | 1.40 | 65 | 217 |
| 9 | 118 | 25 | 17.9 | 38.0 | 1.40 | 70 | 238 |
| 10 | 125 | 27 | 19.3 | 38.0 | 1.40 | 75 | 259 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / да |
| Кайт | `none` |
| Замедление ударом | нет |
| Рывок / реген | ×1.00 / 1.0%/с |
| Отступление | `ratio` (порог 0.25) |
| В волне охотится на короля | да |

Брут-регент: prefers_king (H3), реген 1%/с только вне боя (H6, суммарно с логовом ≤2.5%/с), отступление при 25%.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | meadow |
| Давление | 36…52 |
| Слоты волн | heavy |
| Логова | troll_ravine |
| Роли охраны | нет |
| Обитатель биома / босс | да / нет |

Очень поздний тяжёлый слот волн лугов P36–52 (≤1, hunts_king=false); позже логово troll_ravine.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#meadow_t6_3)
Заголовок: 3. Заросший тролль — T6, Луга

> Роль: регенерирующий танк · Боевая модель: медленный, бьёт тяжело, медленно восстанавливается вне огня

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Заросший тролль. Appearance: моховой тролль с корнями вместо волос. Biome flavor: Луга (tier 6/10). Role/behavior cue: регенерирующий танк; медленный, бьёт тяжело, медленно восстанавливается вне огня. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#meadow_t6_3](MonsterRosterPrompts.md#meadow_t6_3)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_moss_troll.json)
