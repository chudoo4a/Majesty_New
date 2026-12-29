# Друид-отступник — `enemy_fallen_druid`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Тёмный лес](Bestiary-dark_forest.md) · [Ростер](MonsterRoster.md)

**Tier 7** · роль: **элитный босс** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `FALLEN_DRUID` (индекс 18, existing)

📄 **JSON монстра:** [enemy_fallen_druid.json](../../../data/bestiary/json/enemy_fallen_druid.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_fallen_druid/enemy_fallen_druid_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_fallen_druid/enemy_fallen_druid_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_fallen_druid/enemy_fallen_druid_preview.png" width="380" alt="Друид-отступник — превью">

- [Превью](../../../assets/sprites/enemies/enemy_fallen_druid/enemy_fallen_druid_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_fallen_druid/enemy_fallen_druid_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_fallen_druid/enemy_fallen_druid_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_fallen_druid/)

Сетка: `4×8` · клетка в игре: **64×64 px** · нативный размер кадра: `310×156 px`

## Описание

Друид-отступник — уникальный босс каменного круга: дальний кастер с пробитием брони; в v2 задуман как хилер/призыватель зверей.

**Заметки дизайна:** T7 уникальный босс-кастер (каменный круг): HP 4500, урон 95 (пробитие брони), броня 10, кайт backoff, реген 0.8%/с вне боя у поста, не отступает; не в волнах/логовах.

Теги: `new`, `caster`, `ranged`, `magic`, `boss`, `dark_forest`

## Особенности

- Дальний бой: дальность атаки 150 px, кайт `backoff` (мин. дистанция 0 px).
- Регенерация: 0.8%/с (условия — в заметках ниже).
- Бронепробитие: 4 (игнорирует часть брони цели).
- Умный ИИ: реагирует на шум, следы и потерю цели.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Босс: уникальный POI, не появляется в обычных волнах и логовах.
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 4486 + Сила 14 | **4500** |
| Урон | 88 + floor(Сила/2) | **95** |
| Скорость | 58 + Ловкость 4 | **62.0** |
| Задержка атаки | 1.45 − 0.02×Ловкость | **1.37 с** |
| Дальность атаки | 150 | — |
| Радиус агра/дома/поводка | 420 / 120 / 460 | — |
| Броня / бронепробитие | 10 / 4 | — |
| Опыт за убийство | 42 | 42 |
| Бонус к золоту | +6 | — |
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
| 1 | 4500 | 95 | 69.3 | 62.0 | 1.37 | 42 | 55 |
| 2 | 4727 | 99 | 72.3 | 62.0 | 1.37 | 47 | 72 |
| 3 | 4954 | 103 | 75.2 | 62.0 | 1.37 | 52 | 88 |
| 4 | 5182 | 107 | 78.1 | 62.0 | 1.37 | 57 | 104 |
| 5 | 5410 | 111 | 81.0 | 62.0 | 1.37 | 62 | 121 |
| 6 | 5638 | 115 | 83.9 | 62.0 | 1.37 | 67 | 138 |
| 7 | 5866 | 119 | 86.9 | 62.0 | 1.37 | 72 | 154 |
| 8 | 6094 | 123 | 89.8 | 62.0 | 1.37 | 77 | 170 |
| 9 | 6322 | 128 | 93.4 | 62.0 | 1.37 | 82 | 187 |
| 10 | 6551 | 132 | 96.4 | 62.0 | 1.37 | 87 | 203 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | да / нет / нет |
| Кайт | `backoff` |
| Замедление ударом | нет |
| Рывок / реген | ×1.00 / 0.8%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Умный дальний кастер: range 150, кайт H1; у поста-стража регенерирует 0.8%/с вне боя (4 с после урона), не отступает; цель — гоблины/король только в своём POI (guard).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | dark_forest |
| Давление | 40…∞ |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | boss_poi |
| Обитатель биома / босс | нет / да |

Только тёмный лес: уникальный POI-босс «каменный круг» (role=guard, boss_poi), не в волнах и не в логовах.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#dark_forest_t7_3)
Заголовок: 3. Друид-отступник — T7, Тёмный лес

> Роль: маг/призыватель · Боевая модель: шипы лоз, лечит зверей

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Друид-отступник. Appearance: человек в коре и оленьем черепе. Biome flavor: Тёмный лес (tier 7/10). Role/behavior cue: маг/призыватель; шипы лоз, лечит зверей. Mid-threat, clear combat silhouette. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 64x64 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#dark_forest_t7_3](MonsterRosterPrompts.md#dark_forest_t7_3)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_fallen_druid.json)
