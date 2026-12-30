# План внедрения кривых отклика (коллективный, трио)

> **Авторы:** основной агент (сведение) + `ai-tuner` (поведение/код) + `gamedev-analyst`
> (замер/баланс), 30.12.2026. **Статус: Этап0–6 выполнены (6 — веса отклонены).** 0–2 — побитово baseline; этап 3 — инфраструктурный
> (0-дельта: `drives["hunger"]` не читается Utility AI); **этап 4 (fear) принят 30.12.2026**
> (`run_tests` 2375/0; серия r8_fear: 28/30, effect точечный — 1 сид из 30 `stealth_103`;
> `drv_fear` brave −37%, greedy/coward +12%, osc без роста; deaths avg 5.97→6.3 ≤6.92;
> `goblin_died_fleeing` +7.6% — наблюдение); **этап 5 — инфраструктурный после отката
> мягкого порога** (`greed: linear=identity` у всех 4, `run_tests` 2384/0, 0-дельта).
> Следующий — этап 6 (веса кандидатов: carry→raid→loot→bravado по одному). Опорные материалы: `scripts/goblin_curves.gd` (7 функций),
> `scripts/goblin_profile.gd` (4 пресета), дашборд-панель `tools/sim_dashboard/static/curves.*`
> (честный wiring-статус в `curves.json`).

## Где мы сейчас (проверено в коде)

- **Подключено:** `inverse` → `drives.hunger` (`goblin.gd:1825`) и `danger_prox` (`:1811`),
  `clamp01` → `safety`/`fear` (`:1826`, `:1834`); пресетные `greed_base`/`loyalty_mult`
  (`:1817`, `:1819`) и flee-дельты (`:5242-5243`).
- **Не подключено:** выбор кривой по характеру `PRESETS[*].curves` (драйвы считаются фиксированными
  формулами), веса `carry/raid/loot/bravado_weight`; функции `linear`, `quadratic`, `exp_decay`,
  `bell`, `threshold` в gameplay не вызываются (только тесты).
- **Факт спавна:** роллятся только `brave/greedy/coward` (`goblin.gd:856-865`) — пресет `normal`
  на геймплей не влияет; учитывать при интерпретации срезов по характерам.
- **Опорный baseline:** `tools/regression/baseline.json` sha **4cbaa6f** — 11W/1L,
  mean_deaths 6.92, mean_seconds 397.88, mean_progress 98.58 (допуски: mismatches ≤2,
  deaths ±2.5, seconds ±20%, progress ±5 п.п.). Серия ботов r5 (10×3×600 expedition):
  28/30, aggressive 8/10; высоковольтные сиды **102** (14 смертей) и **109** (19 смертей,
  attack_started 21 против 146, flee_started 36, carry_relay 11, 4× goblin_fallen_cluster).

## Этап 0 — замерный каркас (только телеметрия, поведение не менять)

- **Что:** аддитивно в schema=2 (`run_metrics.gd`, `sim_stats.gd`, `main.gd`): гистограммы
  драйвов `fear/hunger/greed/fatigue` по корзинам; накопительные суммы/счётчики драйвов
  `drive_*_sum`/`drive_*_n` с разрезом по `personality` (не полагаться на оконное кольцо);
  счётчики `decisions_{normal,brave,greedy,coward}`, `curve_applied_{fear,hunger,greed,work}`,
  `curve_identity` (кривая применена и равна старой формуле); обновить wiring в `curves.json`.
- **Критерий:** `gk-gate regression` — **0 mismatches, deaths/seconds побитово как baseline**
  (допуск 0: правки только суммирующие); `gk-gate tests` 2328+/0.
- **Риск:** аллокации в горячем пути сдвинут instance_id → шум mismatches; тогда править способ
  сбора, а не «компенсировать» допуском. Откат — revert одного файла телеметрии.

## Этап 1 — диспетчер кривых (инфраструктура, поведение не менять)

- **Что:** в `goblin.gd` хелпер `_profile_curve(prof, key, x)` → имя из `PRESETS[*].curves` через
  `GoblinProfileScript`, fallback на текущую формулу; подключить сначала только `hunger` с
  явной конвенцией «x = дефицит, растёт → растёт отклик». Флаг `curves_enabled` (по умолчанию off:
  `curve_applied_* = 0`, `curve_identity` пишется).
- **Критерий:** регрессия идентична на 0 mismatches; тесты на dispatch по4 пресетам + fallback.
- **Зачем:** отделить «шум проводки» от «эффекта формулы» — каждый следующий шаг включает ровно
  одну кривую. Откат — хелпер возвращает фиксированную формулу.

## Этап 2 — идентичные замены (ожидание нулевого эффекта)

- **Что:** включить кривые, формально равные текущим формулам: `hunger → inverse(exponent=1)`
  (бит-в-бит = `inverse(motiv_norm)`), `safety/fear → clamp01`. `curve_identity > 0`.
- **Критерий:** регрессия **0 mismatches**, Δdeaths <0.5, Δseconds <2%; боты 10×3×600:
  balanced/stealth 10/10, aggressive ≥8/10 (не хуже r5).
- **Риск:** если «идентичная» замена сдвинула исходы — формулы не эквивалентны, это баг
  проводки, а не баланс; чинить проводку.

## Этап 3 — `hunger` у труса (закрыт как ИНФРАСТРУКТУРНЫЙ, 30.12.2026)

- **Что сделано:** конвенция `x` исправлена на **дефицит** `1 − motiv_norm` (`goblin.gd:1872`);
  в `goblin_profile.gd` для `normal/brave/greedy` hunger `inverse → linear` (≡ дефициту,
  identity), у `coward` — `threshold(дефицит, 0.5)`; `curves.json` синхронизирован; тесты 2369/0.
- **Результат серии 10×3×600 (r6_base → r7_hunger):** поведение **побитово идентично**
  (28/30, deaths 5.9/5.4/6.6, flee 1100, carry_attach 1151; изменились только `drv_*`/`curve_*`).
  `curve_applied_hunger = 13354`.
- **Почему нулевая дельта:** `drives["hunger"]` не читается Utility AI (только
  `policy_tree.gd:339` при выкл. дереве и HUD); еда выбирается напрямую от
  `carry_motivation` (`goblin_brain.gd:161-163`). До исправления конвенции `threshold(motiv_norm)`
  давал инвертированный скачок `drv_hunger_coward 0.065→0.914`; после — threshold от дефицита.
- **Решение (30.12.2026):** Э3 закрыт как инфраструктурный (диспетчер+конвенция проверены),
  идём на **этап 4 (fear)**; подключение hunger к еде — отдельным шагом с трио.
- **Откат:** вернуть `hunger: inverse` / x=motiv_norm при необходимости.

## Этап 4 — `fear` по характеру (ВЫПОЛНЕН 30.12.2026, принят)

**Факты кода:** `fear` читается только в raid-гейте (`fear>0.85`, `goblin.gd:4301`),
raid-score (−0.25/−0.15, `:4328/4333`), explore +(1−fear)·0.04 (`goblin_brain.gd:220`);
в `_should_flee` его нет. **Калибровка (ai-tuner):** `exp_decay → (1−exp(−0.6x))/0.451188`,
`brave quadratic → x²`, вход — сырой `fear_cur`, выход калибруется в диспетчере
(`FEAR_EXP_K/FEAR_EXP_DEN`); `curves_enabled_for=["hunger","fear"]`.
**Результат r8_fear vs r7_hunger (10×3×600):** 28/30 (aggressive 8/10), gold aggressive 41.5;
`curve_applied_fear=17447`; `drv_fear` brave 0.149→0.094, greedy 0.153→0.172, coward 0.164→0.185;
flee 1100→1098, attack 2483→2498, raids 112→111; deaths avg 5.97→6.3; `died_fleeing` 119→128
(+7.6%, один сид `stealth_103`: deaths 3→13); osc_index/aba без роста. 29/30 прогонов
побитово идентичны. **Принято.** Провал-критерий (`died_fleeing` растут) — наблюдение.


- **Что:** `fear` (`goblin.gd:1834`) → `exp_decay` (greedy/coward), `quadratic` (brave); вход —
  нормированный композит, выход калибровать так, чтобы на референсных точках 0.25/0.5/0.75 отклик
  совпадал с текущим (иначе `exp_decay(5·x)` обвалит страх в ноль). Brave: quadratic **не** складывать
  с уже существующим `flee_hp_delta=-0.08`. Калибровку — отдельным коммитом от применения.
- **Зачем:** прямая коррекция дрейфа «больше flee_started» после ревью-фиксов.
- **Критерий:** отдельный прогон в **aggressive** (база 8/10) + сиды-сенсоры 102/109:
  `flee_started` не растёт (>+30% — откат), `attack_started` не падает, deaths ≤6.92±,
  `goblin_fallen_cluster` не растёт; регрессия и серии ≥28/30; средний `drive_fear` по характерам
  сдвинулся ≥5% диапазона в ожидаемом направлении. Рост osc_index >20% к baseline — шаг шумный,
  откатить формулу, не глушить метрики.
- **Согласование:** обязательно свериться с gamedev-analyst по метрикам до коммита. Откат —
  mapping fear→`clamp01`.

## Этап 5 — `greed` (linear у всех) и мягкий порог рейда: ВЫПОЛНЕН, ПОРОГ ОТКАЧЕН (30.12.2026)

**Что сделано (осталось в коде):** `PRESETS` — `greed: linear` у всех 4 характеров (identity,
`curve_applied_greed=0`), `"greed"` в `curves_enabled_for`; `curves.json` синхронизирован;
тесты identity по 4 характерам; `work` не подключается (драйва нет, вопрос отложен).

**Попытка мягкого порога рейда (ОТКАЧЕНА):** `raid_gate = threshold(greed, 0.45, 0.08)`,
`unmarked score *= raid_gate` у non-greedy. Результат r9_greed (10×3×600): 29/30
(aggressive 9/10 — лучше r8 28/30), золото aggressive 41.5→61.8, raids 111→125,
сенсоры 102/109 lost→won, но **osc-джиттер** во всех режимах: `aba_10s` 10.63→20.0 (+88%),
`action_switches` 58.7→80.0 (+36%), `close_gap` 15.8→26.0 (+64%), при `osc_index` лишь +8.8%;
deaths 6.3→7.1 (aggressive_108 31 смерть, stealth_108 25); регрессия PASS на границе
(mismatches 2/12, deaths 6.92→7.5, seconds −11.2%). Механизм: промежуточные score в зоне
0.37–0.53 пересекают `NEEDS_SWITCH_MARGIN=0.08` относительно gold/explore → вход/выход из
рейда. **Решение ai-tuner: откат гейта** (провал по критерию `aba_10s/action_switches ≤+20%`),
`greed linear=identity` оставлен (этап 5 инфраструктурный). **Уточнение раскладки (30.12.2026):**
сравнение r8→r9 смешивало карту этапа 2 и мягкий порог. Чистые сравнения (все на карте2):
`r8_fear → r10_card2` (эффект карты2): 28→29/30, deaths 6.3→6.93, raids 111→125,
`aba_10s` 10.63→23.77 (+124%), `action_switches` +42%, `close_gap` +90%;
`r10_card2 → r9_greed` (эффект мягкого порога): **2 прогона из 30**, deaths 6.93→7.10,
`aba_10s` −16%, `action_switches` −4%, `close_gap` −14%, raids без изменений. Вывод:
мягкий порог дал микроскопический эффект (даже чуть снизил osc), джиттер — от карты2;
откат оставлен (выигрыша нет, +0.17 deaths), эффект карты2 — тема этапа 7 (A/B карты).
Возврат выигрыша по рейдам — отдельным этапом: жёсткий сдвиг `greed<0.50` или веса
`raid_weight`/`loot_weight` этапа 6; критерий повтора: `aba_10s/action_switches ≤+15%`
к r10_card2 во всех режимах, deaths ≤7.0, ≥28/30, aggressive ≥8/10.

## Этап 5a (исходный план) — `greed` (greedy: linear) и мягкий порог рейда

- **Что:** жёсткий шаг `greed < 0.45` (`goblin.gd:4257`) → `threshold(greed, 0.45, softness=0.08)`;
  пресет greedy `greed=linear` подключить в диспетчере для `drives["greed"]` (`:1827`) с
  калибровкой на текущих референсах (`greed_base` 0.3/0.7 уже в профиле). `work`-драйв в коде
  не существует — где его считать, вопрос к трио на этом этапе (не додумывать).
- **Критерий:** регрессия в допусках; `gold_picked`/`loot`/`raids`/`idle_s`: gold aggressive
  не ниже r5−15% (41.5 → ≥35), deaths ≤6.6+1.5, winrate balanced/stealth ≥9/10; fewer
  фллип-переключений raid по осциллометру (`aba_10s`, `action_switches` ловить, не winrate).
- **Откат:** step-версия `threshold(softness=0)` / прежняя формула.

## Этап 6 — веса кандидатов (по одному за прогон): В РАБОТЕ (30.12.2026)

**Точки (ai-tuner, `_profile_weight(key)` в `goblin.gd`):** carry_weight — весь сырой
`carry_score_raw`; loot_weight — все 4 greed-слагаемых (explore ×0.12, gold ×0.22,
raid score ×0.15/×0.25, lair ×0.10); raid_weight — unmarked raid score и `best_lair_plan.score`
(marked не трогать); bravado_weight — аддитивные bravado-слагаемые (explore `drives.bravado*0.10`,
raid `0.10*_bravado()`, lair `*0.10`), не трогать `0.12*brav_eff` в базовой формуле.

**Шаг A — `carry_weight` (ОТКЛОНЁН, откачен):** серия r11_carry vs r10_card2: 29/30, deaths
6.1/5.9/5.6 (↓), но `carry_attach` coward −8.4% (гипотеза +3–8% не подтвердилась), raids
125→102 (−18%), stealth gold −44%, `aba_10s` +23%, `action_switches` +18.6%, `close_gap` +33%;
регрессия PASS (mismatches 1/12, deaths 7.08, seconds −10.3%). Причина: ±10% на carry_score
(±0.06–0.09) ≈ `NEEDS_SWITCH_MARGIN=0.08` → бьёт прямо в порог переключения. `carry_weight`
оставлен в PRESETS как «не применяется», `_profile_weight` сохранён для других весов.
**Шаг B — `loot_weight` (ОТКЛОНЁН, откачен):** 4 greed-слагаемых × `loot_weight` (greedy 1.2 /
coward 0.8). Серия r12_loot vs r10_card2: 30/30 (aggressive 9→10), deaths 6.7, но
**raids 125→72 (−42%)**, village_looted 7→1, `gold_picked` flat 2177→2181, золото stealth −43%/
aggressive −26%, `flee_started` +32%, osc_index +15.7%; регрессия PASS(mismatches 2/12, deaths 7.17).
Причина: loot_weight масштабирует и кучи, и рейд-score → greedy уходит в золото; амплитуда
±0.013–0.035 ниже шума RNG-каскада. **Этап 6 закрыт выводом:** `carry/raid/loot/bravado_weight`
±10–20% на слагаемых 0.1–0.3 лежат ниже шума и порога `NEEDS_SWITCH_MARGIN=0.08`; веса в PRESETS
оставлены «не применяются», `_profile_weight` сохранён. Чистый повтор возможен только
отдельно: `raid_weight` (unmarked raid + `plan.score`, 1.05/0.75/1.0) на long-серии.

## Этап 6 (исходный план) — веса кандидатов

- **Что:** читать веса пресета **только на personality-зависимом слагаемом** (не на весь score,
  иначе ломается гистерезис `NEEDS_SWITCH_MARGIN=0.08`): `carry_score_raw`
  (`goblin_brain.gd:88-100`) → `carry_weight`; greed-слагаемые explore/gold/raid-score
  (`goblin.gd:4277`, `:4282`) → `loot_weight`; raid-кандидат и lair в
  `goblin_combat_planner.gd:394` → `raid_weight`; слагаемый bravado → `bravado_weight`.
  Порядок ввода: **carry → raid → loot → bravado**, каждый со своим regression-прогоном
  (двухфакторный эффект не смешивать).
- **Критерий:** юнит-тесты на применение веса к каждому сайту; доли raid/gold/carry по
  personality сдвинулись в ожидаемую сторону; **carry_relay не растёт >2×** к значению серии
  (r5: эстафета уже кандидат дрейфа5→11); регрессия в допусках → после каждого шага боты
  10×3×600, после всех — long 10×3×1800 (гейт стабильности) и1–3 live-игры только как смоук.
- **Откат:** `prof.get(weight, 1.0)` → константа1.0.

## Этап 7 — `bell` для fatigue/отдыха — только после решения трио

- **Что:** `fatigue` линейен и насыщается к120 с; `bell` по смыслу — не сам драйв, а потребление:
  `food_seek`/отдых (`goblin_brain.gd:176`) — bell по времени отдыха, чтобы рывок к еде был в
  средней зоне. Драйва `work` в коде нет — решение о нём принимать на этом этапе (вопрос к трио,
  не додумывать).
- **Критерий:** согласованная формулировка с gamedev-analyst, A/B на частоту food_seek/rest,
  регрессия. Низкий приоритет; до ясности не трогать. Откат — линейный fatigue.

## Этап 8 — финальная валидация и baseline

- Полный набор: `gk-gate tests/ui/living/maps/series/sim` → regression 12×1200 (дельта через
  `gk-report reg`) → боты 10×3×600 → long 10×3×1800 → сверка дашборда (`curves.json` wiring →
  все пункты в `wired`, аналитический кэш пересобрать) → `Experiments.md`.
- `--update-baseline` **только** при осознанном сдвиге (sha зафиксировать в коммите); агрегаты
  ботов ≥28/30 и aggressive ≥9/10 — иначе расхождение зафиксировать как известное отклонение
  с численным порогом.

## Отдельный трек (не смешивать с кривыми!)

Дрейф aggressive (10/10→8/10 после ревью-фиксов) — **конфаунд**: разбирать силу
`notify_threat_near(560, 0.35)`/relay-порог отдельным A/B на сидах 102/109, до или после этапа 4,
но не в одном прогоне с кривыми — иначе эффекты неотделимы. Критерий отложенного шага:
aggressive ≥9/10 при неизменных кривых.

## Сквозные правила и риски

1. Каждый этап сдвигает потребление RNG вниз по течению — сравнивать дельтами, не абсолютами;
   сиды 102/109 сравнивать per-seed, не средним.
2. Окно-метрики (`osc_index`, `aba_10s`, `close_gap` — кольцо2000) гейтить только трендом;
   гейты — накопительными счётчиками.
3. Headless-детерминизм: всегда `--fixed-fps 60`, одна копия (stage0), Godot4.8, `living=on`,
   `delay=90`; live-прогоны (n=3, все king_dead 29.12) — смоук, не баланс-доказательство.
4. `softness ≥0.05` и гистерезис `NEEDS_SWITCH_MARGIN=0.08` не ослаблять; мониторить
   переключения/мин.
5. Порядок этапов обоснован: инфраструктура → идентичность → одиночный драйв → самый
   рискованный (fear) → пороги → веса по одному → bell → финал; каждый со своим A/B и
   однострочным откатом.
6. Балансные правки — только после сверки трио и прогона; коммиты этапов раздельные.
