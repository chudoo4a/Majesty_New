# Кракен топей — `enemy_bog_kraken`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Топь](Bestiary-bog.md) · [Ростер](MonsterRoster.md)

**Tier 10** · роль: **апекс-босс** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `BOG_KRAKEN` (индекс 23, existing)

📄 **JSON монстра:** [enemy_bog_kraken.json](../../../data/bestiary/json/enemy_bog_kraken.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_bog_kraken/enemy_bog_kraken_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_bog_kraken/enemy_bog_kraken_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_bog_kraken/enemy_bog_kraken_preview.png" width="380" alt="Кракен топей — превью">

- [Превью](../../../assets/sprites/enemies/enemy_bog_kraken/enemy_bog_kraken_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_bog_kraken/enemy_bog_kraken_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_bog_kraken/enemy_bog_kraken_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_bog_kraken/)

Сетка: `4×8` · клетка в игре: **96×96 px** · нативный размер кадра: `250×144 px`

## Описание

Кракен топей: апекс-босс болот, затаившийся в воде; хватает щупальцами, замедляет и наносит огромный урон.

**Заметки дизайна:** T10 апекс-босс (сердце топей): HP 5200, урон 105, броня 10, хватка-замедление 0.60×/2.0с, реген 0.8%/с у поста, не отступает; не в волнах/логовах.

Теги: `new`, `boss`, `apex`, `bog`, `apex_predator`

## Особенности

- Замедляет цель ударом: скорость ×0.60 на 2.0 с.
- Регенерация: 0.8%/с (условия — в заметках ниже).
- Бронепробитие: 6 (игнорирует часть брони цели).
- Умный ИИ: реагирует на шум, следы и потерю цели.
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Босс: уникальный POI, не появляется в обычных волнах и логовах.
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 5170 + Сила 30 | **5200** |
| Урон | 90 + floor(Сила/2) | **105** |
| Скорость | 50 + Ловкость 1 | **51.0** |
| Задержка атаки | 1.26 − 0.02×Ловкость | **1.24 с** |
| Дальность атаки | 34 | — |
| Радиус агра/дома/поводка | 420 / 80 / 500 | — |
| Броня / бронепробитие | 10 / 6 | — |
| Опыт за убийство | 120 | 120 |
| Бонус к золоту | +21 | — |
| Пассивный опыт | каждые 120 с | 120 с |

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
| 1 | 5200 | 105 | 84.7 | 51.0 | 1.24 | 120 | 120 |
| 2 | 5462 | 109 | 87.9 | 51.0 | 1.24 | 125 | 156 |
| 3 | 5724 | 113 | 91.1 | 51.0 | 1.24 | 130 | 192 |
| 4 | 5987 | 118 | 95.2 | 51.0 | 1.24 | 135 | 228 |
| 5 | 6250 | 122 | 98.4 | 51.0 | 1.24 | 140 | 264 |
| 6 | 6513 | 126 | 101.6 | 51.0 | 1.24 | 145 | 300 |
| 7 | 6776 | 131 | 105.6 | 51.0 | 1.24 | 150 | 336 |
| 8 | 7039 | 136 | 109.7 | 51.0 | 1.24 | 155 | 372 |
| 9 | 7302 | 140 | 112.9 | 51.0 | 1.24 | 160 | 408 |
| 10 | 7566 | 145 | 116.9 | 51.0 | 1.24 | 165 | 444 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | да / нет / нет |
| Кайт | `none` |
| Замедление ударом | ×0.60 на 2.0 с |
| Рывок / реген | ×1.00 / 0.8%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Апекс-босс: хватка замедляет 0.60×/2.0с (H2), не отступает, реген 0.8%/с у поста вне боя; цель — гоблины, чтобы отряд мог танковать.

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | bog |
| Давление | 64…∞ |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | boss_poi |
| Обитатель биома / босс | нет / да |

Только топь: уникальный апекс-POI «сердце топей» (role=guard, boss_poi), P64+; никогда в волны.

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#bog_t10_2)
Заголовок: 2. Кракен топей — T10, Топь

> Роль: апекс-засада · Боевая модель: щупальца из воды, утягивает

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Кракен топей. Appearance: щупальцевое чудовище из чёрной воды. Biome flavor: Топь (tier 10/10). Role/behavior cue: апекс-засада; щупальца из воды, утягивает. Large boss-tier silhouette, menacing but stylized, bulky, battle-scarred, extra readable. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 96x96 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#bog_t10_2](MonsterRosterPrompts.md#bog_t10_2)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_bog_kraken.json)
