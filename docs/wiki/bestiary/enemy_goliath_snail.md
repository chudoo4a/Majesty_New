# Голиаф-улитка — `enemy_goliath_snail`

[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · Биомы: [Луга](Bestiary-meadow.md) · [Ростер](MonsterRoster.md)

**Tier 8** · роль: **осадный босс** · статус: **готов (не внедрён)** · ассет: **доработать** · в игре: **да**

`enemy_type`: `GOLIATH_SNAIL` (индекс 21, existing)

📄 **JSON монстра:** [enemy_goliath_snail.json](../../../data/bestiary/json/enemy_goliath_snail.json) · 🖼 [Превью](../../../assets/sprites/enemies/enemy_goliath_snail/enemy_goliath_snail_preview.png) · 🧩 [Лист 4×8](../../../assets/sprites/enemies/enemy_goliath_snail/enemy_goliath_snail_sheet.png)

## Ассет монстра

<img src="../../../assets/sprites/enemies/enemy_goliath_snail/enemy_goliath_snail_preview.png" width="380" alt="Голиаф-улитка — превью">

- [Превью](../../../assets/sprites/enemies/enemy_goliath_snail/enemy_goliath_snail_preview.png) · [Лист 4×8 (sheet)](../../../assets/sprites/enemies/enemy_goliath_snail/enemy_goliath_snail_sheet.png) · [meta.json](../../../assets/sprites/enemies/enemy_goliath_snail/enemy_goliath_snail_sheet.json) · [Папка ассета](../../../assets/sprites/enemies/enemy_goliath_snail/)

Сетка: `4×8` · клетка в игре: **96×96 px** · нативный размер кадра: `270×153 px`

## Описание

Голиаф-улитка лугов: осадный босс-стена с огромным запасом HP, слизью-замедлением и медленным давлением.

**Заметки дизайна:** T8 осадный босс-стена (ракушечная впадина): HP 4800, урон 93, броня 13, слизь-замедление 0.70×/2.0с, реген 1.0%/с у поста, не отступает; не в волнах/логовах.

Теги: `new`, `construct`, `boss`, `tank`, `meadow`

## Особенности

- Замедляет цель ударом: скорость ×0.70 на 2.0 с.
- Регенерация: 1.0%/с (условия — в заметках ниже).
- Бронепробитие: 4 (игнорирует часть брони цели).
- Охотится на короля: приоритетная цель — носилки короля (в волнах — охотник).
- Босс: уникальный POI, не появляется в обычных волнах и логовах.
- Отступление: режим `never`, порог HP 0.00.

## Параметры

| Параметр | Базовое (JSON) | На 1 уровне |
|---|---:|---:|
| HP | 4775 + Сила 25 | **4800** |
| Урон | 81 + floor(Сила/2) | **93** |
| Скорость | 46 + Ловкость 1 | **47.0** |
| Задержка атаки | 1.30 − 0.02×Ловкость | **1.28 с** |
| Дальность атаки | 30 | — |
| Радиус агра/дома/поводка | 420 / 90 / 460 | — |
| Броня / бронепробитие | 13 / 4 | — |
| Опыт за убийство | 60 | 60 |
| Бонус к золоту | +10 | — |
| Пассивный опыт | каждые 90 с | 90 с |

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
| 1 | 4800 | 93 | 72.7 | 47.0 | 1.28 | 60 | 90 |
| 2 | 5042 | 97 | 75.8 | 47.0 | 1.28 | 65 | 117 |
| 3 | 5284 | 101 | 78.9 | 47.0 | 1.28 | 70 | 144 |
| 4 | 5527 | 105 | 82.0 | 47.0 | 1.28 | 75 | 171 |
| 5 | 5770 | 109 | 85.2 | 47.0 | 1.28 | 80 | 198 |
| 6 | 6013 | 113 | 88.3 | 47.0 | 1.28 | 85 | 225 |
| 7 | 6256 | 117 | 91.4 | 47.0 | 1.28 | 90 | 252 |
| 8 | 6499 | 121 | 94.5 | 47.0 | 1.28 | 95 | 279 |
| 9 | 6742 | 125 | 97.7 | 47.0 | 1.28 | 100 | 306 |
| 10 | 6986 | 130 | 101.6 | 47.0 | 1.28 | 105 | 333 |

> Значения для уровней 1–10; на практике уровень ограничен капом давления/логова/стражи. Особые механики (замедление, реген, рывок, кайт) от уровня не зависят.

### Поведение и ИИ

| Свойство | Значение |
|---|---|
| Умный / нейтральный / предпочитает короля | нет / нет / нет |
| Кайт | `none` |
| Замедление ударом | ×0.70 на 2.0 с |
| Рывок / реген | ×1.00 / 1.0%/с |
| Отступление | `never` (порог 0.00) |
| В волне охотится на короля | да |

Осадный танк: слизь замедляет 0.70×/2.0с (H2), не отступает; у поста-стража регенерирует 1.0%/с вне боя; можно обойти (аггро/лиж 420/460).

### Спавн

| Свойство | Значение |
|---|---|
| Биомы | meadow |
| Давление | 52…∞ |
| Слоты волн | нет |
| Логова | нет |
| Роли охраны | boss_poi |
| Обитатель биома / босс | нет / да |

Только луга: уникальный POI-босс «ракушечная впадина» (role=guard, boss_poi), не в волны; можно обойти (аггро 180, лиж 200).

## Промпт монстра

Источник: [docs/wiki/bestiary/MonsterRosterPrompts.md](MonsterRosterPrompts.md#meadow_t8_1)
Заголовок: 1. Голиаф-улитка — T8, Луга

> Роль: осадный танк · Боевая модель: очень много HP, кислотная дорожка, давит

<details>
<summary>Показать текст промпта</summary>

```text
2D fantasy strategy game enemy sprite sheet, cute chibi cartoon style, hand-drawn digital painting. Clean thick dark-brown outlines (#2f2a1c), soft cel shading, smooth gradients, subtle painterly texture, muted earthy palette with one saturated accent color on key features, chunky readable silhouette, polished illustration, readable at small size. Flat neutral warm-gray background (#b5b5ae), no scenery, no environment, no ground shadow. Monster: Голиаф-улитка. Appearance: гигантская улитка с каменным панцирем и кислотой. Biome flavor: Луга (tier 8/10). Role/behavior cue: осадный танк; очень много HP, кислотная дорожка, давит. Large boss-tier silhouette, menacing but stylized, bulky, battle-scarred, extra readable. Full body, centered, exactly ONE character in each cell, feet on the same ground line. Sprite sheet: 4 columns (down, left, right, up) x 8 rows (idle, move, run, attack, shot, sniff, flee, rest), 32 cells, equal cell size, thin dark-gray grid lines, margins around the sheet, same camera angle and same scale in every cell, the SAME character in every cell, only the pose changes, weapon/colors/proportions never change. Generate at 1024x2048 or larger; final in-game cell 96x96 px. No pixel art, no 3D render, no photorealism, no blur, no complex background, no scenery, no scene shadow, no text, no labels, no watermark, no logo, no extra limbs, no cropped character, no different characters in different cells, no changing clothes or colors, no missing or morphing weapon, no neon or oversaturated colors, no several characters in one cell, no uneven grid, no transparent or checkerboard background.
```

</details>

См. также: [MonsterRosterPrompts.md#meadow_t8_1](MonsterRosterPrompts.md#meadow_t8_1)

---
[← Выбор биома](Bestiary.md) · [Все монстры](Bestiary-all.md) · [Ростер](MonsterRoster.md) · [JSON монстра](../../../data/bestiary/json/enemy_goliath_snail.json)
