# Огр-камнелом — `enemy_ogre_flame`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Каменистый кряж](Bestiary-rocky_ridge.md) · [Ростер](MonsterRoster.md)

**Tier 5** · роль: **брут** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `OGRE_FLAME` (индекс 15, existing)

📄 **JSON монстра:** [enemy_ogre_flame.json](../../../data/bestiary/json/enemy_ogre_flame.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_ogre_flame/enemy_ogre_flame_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_ogre_flame/enemy_ogre_flame_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_ogre_flame/enemy_ogre_flame_preview.png" width="380" alt="Огр-камнелом — превью">

- [Превью](../../../assets/sprites/enemies/enemy_ogre_flame/enemy_ogre_flame_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_ogre_flame/enemy_ogre_flame_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_ogre_flame/enemy_ogre_flame_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_ogre_flame/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `168×145 px`

## Описание

Огр-камнелом каменистого кряжа: тяжёлый брут с ударом дубиной, идёт к королю, но в охране держит позицию.

**Заметки дизайна:** T5 мини-брут: 40 HP/10 dmg/броня 2/pen 1; сильнее ROAD_RAIDER в ближнем бою, но позже BRUTE и без охоты за королём в волне. Ассет доработать.

Теги: `new`, `brute`, `heavy`, `rocky_ridge`

## Особенности

- Бронепробитие: 1 (игнорирует часть брони цели).
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Где встречается: обитатель биома; волны (heavy); логова (ogre_cave); стражи (poi).

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 34 + Сила 6 | **40** |
| Урон | 7 + floor(Сила/2) | **10** |
| Скорость | 38 + Ловкость 2 | **40.0** |
| Задержка атаки | 1.29 − 0.02×Ловкость | **1.25 с** |
| Дальность атаки | 22 | — |
| Радиус агра/дома/поводка | 220 / 110 / 280 | — |
| Броня / бронепробитие | 2 / 1 | — |
| Опыт за убийство | 22 | 22 |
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
| 1 | 40 | 10 | 8.0 | 40.0 | 1.25 | 22 | 65 |
| 2 | 44 | 11 | 8.8 | 40.0 | 1.25 | 27 | 84 |
| 3 | 48 | 13 | 10.4 | 40.0 | 1.25 | 32 | 104 |
| 4 | 53 | 14 | 11.2 | 40.0 | 1.25 | 37 | 124 |
| 5 | 58 | 16 | 12.8 | 40.0 | 1.25 | 42 | 143 |
| 6 | 63 | 17 | 13.6 | 40.0 | 1.25 | 47 | 162 |
| 7 | 68 | 19 | 15.2 | 40.0 | 1.25 | 52 | 182 |
| 8 | 73 | 21 | 16.8 | 40.0 | 1.25 | 57 | 202 |
| 9 | 78 | 22 | 17.6 | 40.0 | 1.25 | 62 | 221 |
| 10 | 84 | 24 | 19.2 | 40.0 | 1.25 | 67 | 240 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / да |
| Кайт | `none` |
| Замедление ударом | нет |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `default` (порог 0.30) |
| В волне охотится на короля | да |

Брут: prefers_king (H3), как BRUTE, но в role=guard за королём не охотится; «сбивает с ног» = pen 1 + урон, без оглушения.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | rocky_ridge |
| Давление | 20…32 |
| Слоты волн | heavy |
| Логова | ogre_cave |
| Роли охраны | poi |
| Обитатель биома / босс | да / нет |

Волны кряжа P20–32 только тяжёлым слотом (≤1 на волну, hunts_king=false); логово ogre_cave позже.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#rocky_ridge_t5_1)
Заголовок: 1. Огр-камнелом — T5, Каменистый кряж

> Роль: брют · Боевая модель: удар дубиной, сбивает

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Огр-камнелом. Appearance: огр с каменной дубиной. Biome flavor: Каменистый кряж (tier 5/10). Role/behavior cue: брют; удар дубиной, сбивает. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#rocky_ridge_t5_1](MonsterRosterPrompts.md#rocky_ridge_t5_1)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_ogre_flame.json)
