# Бестиарий (данные монстров)

> **Страницы бестиария (с ассетом, описанием, параметрами, особенностями и ростом по уровням):** [docs/wiki/Bestiary.md](../../docs/wiki/bestiary/Bestiary.md) — выбор биома → список по тирам → карточка монстра.

Этот каталог — машинночитаемый источник информации о монстрах для вики, валидации и будущей интеграции в игру. JSON-карточки вынесены в отдельную папку `json/<id>.json` (на каждую ведёт кликабельная ссылка со страницы монстра).

## Что где лежит

| Файл | Назначение |
|---|---|
| `schema.json` | JSON Schema карточки монстра |
| `biomes.json` | Список биомов для навигации вики (порядок и русские названия) |
| `json/<id>.json` | JSON-карточка монстра: описание, параметры, ИИ, спавн, ссылки на ассет и промпт (страницы — в `docs/wiki/bestiary/`) |
| `pools.json` | Активные tier-gated пулы волн по биомам (`status: active`; читаются `scripts/wave_pools.gd`) |
| `lairs.json` | Активные типы логов (3 базовых + 5 новых этапа C, `status: active`) |
| `guard_packs.json` | Составы стражей экспедиции по биомам (`by_biome`, этап C, `scripts/expedition.gd`) |

Всего карточек: **24** — 6 существующих якорей (`status: "anchor"`, `in_game: true`) и 18 новых монстров из `GK_Arts_Reserv` (`status: "ready"`, `in_game: false`, `enum_status: "planned_append_only"`).

## Как читать карточку

- `stats` — ровно входные поля `_apply_type_stats()` в `scripts/enemy.gd`: `base_hp`, `strength`, `agility`, `armor`, `armor_pen`, `base_dmg`, `base_speed`, `base_cooldown`, `attack_range`, `aggro_range`, `home_radius`, `leash_radius`, `exp_reward`, `gold_bonus`, `passive_xp_interval`. Статы 1 уровня не хранятся в JSON, а считаются генератором/валидатором по формулам кода:
  - `HP = base_hp + strength`
  - `DMG = base_dmg + floor(strength / 2)`
  - `SPD = base_speed + agility`
  - `CD = base_cooldown − 0.02 × agility`
- `ai` — профиль поведения (кайт, замедление, отступление/неотступление, предпочтение короля, реген, рывок). Хуки H1 (кайт), H4 (отступление/never/stray), H6 (реген) и H7 (ranged-кап) реализованы в этапах B1/B2; остальные — по `docs/wiki/MonsterRoster.md`.
- `spawn` — tier-gating и роли: `wave_slots`, `pressure_min/max`, `lair_types`, `guard_roles`, `biome_inhabitant`, `boss`. Валидатор запрещает T8+, нейтралов и призывателей в волнах.
- `assets` — пути к листу/превью/мете относительно корня репозитория. У всех 24 монстров игровые ассеты в `assets/sprites/enemies/<id>/` (отслеживаются git); исходники новых — в `art/generated/incoming_gk_arts_reserv/sliced/<id>/`.
- `prompt` — `file` + `anchor`: у новых монстров якорь в `docs/wiki/MonsterRosterPrompts.md`, у якорей — отдельный файл `docs/prompts/enemies/<id>.md`.
- `enum_status`: `existing` — тип уже есть в `Enemy.EnemyType`; `planned_append_only` — тип планируется дописать в конец enum (индексы 6–23, старые 0–5 не менять).

## Валидация и вики

```sh
python3 tools/bestiary/validate_bestiary.py
python3 tools/bestiary/generate_wiki.py
```

`validate_bestiary.py` проверяет JSON ↔ enum ↔ ассеты ↔ промпты ↔ статы ↔ пулы/логова; `generate_wiki.py` пересобирает `docs/wiki/Bestiary.md`, страницы биомов и карточки в `docs/wiki/bestiary/`.

## Как добавить монстра

1. Положите ассет в `art/generated/incoming_gk_arts_reserv/sliced/enemy_<id>/` (лист 4×8, превью, `meta.json`) или в `assets/sprites/enemies/enemy_<id>/` для якоря.
2. Добавьте запись в `docs/wiki/MonsterRosterPrompts.md` (если это новый промпт) и ссылку в `MonsterRoster.md`.
3. Создайте `data/bestiary/json/enemy_<id>.json` по `schema.json`.
4. Запустите валидатор и генератор вики; проверьте, что `tools/bestiary/validate_bestiary.py` завершается с `OK`.
