# Костяной дракончик болот — `enemy_bone_dragonkin`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Топь](Bestiary-bog.md) · [Ростер](MonsterRoster.md)

**Tier 8** · роль: **элитный босс** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `BONE_DRAGONKIN` (индекс 20, existing)

📄 **JSON монстра:** [enemy_bone_dragonkin.json](../../../data/bestiary/json/enemy_bone_dragonkin.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_bone_dragonkin/enemy_bone_dragonkin_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_bone_dragonkin/enemy_bone_dragonkin_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_bone_dragonkin/enemy_bone_dragonkin_preview.png" width="380" alt="Костяной дракончик болот — превью">

- [Превью](../../../assets/sprites/enemies/enemy_bone_dragonkin/enemy_bone_dragonkin_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_bone_dragonkin/enemy_bone_dragonkin_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_bone_dragonkin/enemy_bone_dragonkin_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_bone_dragonkin/)

Сетка: `4×8` · клетка в игре: **96×96 px** · нативный размер кадра: `227×176 px`

## Описание

Костяной дракончик болот: летающая элита-мини-босс с ядовитым дыханием (pen 3) и кайтом вокруг POI.

**Заметки дизайна:** T8 уникальный босс: 320 HP/32 dmg (поднят повторно); не в волнах/логовах.

Теги: `new`, `undead`, `boss`, `elite`, `ranged`, `flying`, `bog`

## Особенности

- Дальний бой: дальность атаки 150 px, кайт `backoff` (мин. дистанция 0 px).
- Бронепробитие: 5 (игнорирует часть брони цели).
- Умный ИИ: реагирует на шум, следы и потерю цели.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Босс: уникальный POI, не появляется в обычных волнах и логовах.
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 1680 + Сила 20 | **1700** |
| Урон | 60 + floor(Сила/2) | **70** |
| Скорость | 64 + Ловкость 6 | **70.0** |
| Задержка атаки | 1.52 − 0.02×Ловкость | **1.40 с** |
| Дальность атаки | 150 | — |
| Радиус агра/дома/поводка | 320 / 150 / 420 | — |
| Броня / бронепробитие | 10 / 5 | — |
| Опыт за убийство | 58 | 58 |
| Бонус к золоту | +10 | — |
| Пассивный опыт | каждые 80 с | 80 с |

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
| 1 | 1700 | 70 | 50.0 | 70.0 | 1.40 | 58 | 80 |
| 2 | 1787 | 73 | 52.1 | 70.0 | 1.40 | 63 | 104 |
| 3 | 1874 | 76 | 54.3 | 70.0 | 1.40 | 68 | 128 |
| 4 | 1962 | 80 | 57.1 | 70.0 | 1.40 | 73 | 152 |
| 5 | 2050 | 83 | 59.3 | 70.0 | 1.40 | 78 | 176 |
| 6 | 2138 | 86 | 61.4 | 70.0 | 1.40 | 83 | 200 |
| 7 | 2226 | 90 | 64.3 | 70.0 | 1.40 | 88 | 224 |
| 8 | 2314 | 93 | 66.4 | 70.0 | 1.40 | 93 | 248 |
| 9 | 2402 | 97 | 69.3 | 70.0 | 1.40 | 98 | 272 |
| 10 | 2491 | 100 | 71.4 | 70.0 | 1.40 | 103 | 296 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | да / нет / нет |
| Кайт | `backoff` |
| Замедление ударом | нет |
| Рывок / реген | ×1.00 / 0.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Элита-босс: range 150, кайт H1, pen 3 (яд), не отступает; никогда не в волнах; цель — гоблины/король только в своём POI (guard).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | bog |
| Давление | 52…∞ |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | boss_poi |
| Обитатель биома / босс | нет / да |

Только топь: уникальный POI-босс «болотное кладбище» (role=guard, boss_poi), не в волнах/стартовой экспедиции.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#bog_t8_2)
Заголовок: 2. Костяной дракончик болот — T8, Топь

> Роль: летающий яд · Боевая модель: ядовитое облако, пикирование

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Костяной дракончик болот. Appearance: костлявый дракончик с болотной слизью. Biome flavor: Топь (tier 8/10). Role/behavior cue: летающий яд; ядовитое облако, пикирование. Large boss-tier silhouette, menacing but stylized, bulky, battle-scarred, extra readable. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 96x96 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#bog_t8_2](MonsterRosterPrompts.md#bog_t8_2)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_bone_dragonkin.json)
