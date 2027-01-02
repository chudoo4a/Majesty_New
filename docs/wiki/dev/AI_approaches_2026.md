# Обзор современных подходов к ИИ в играх (2015–2026)

> Задача: непрямое управление персонажами и автономность поведения/принятия решений.
> Источник: фоновый анализ `gamedev-analyst` (02.01.2027) + веб-источники.
> Назначение: материал для решений по Горизонт 3+ (поднять документы и решить, что делать дальше).

## 1. Карта подходов (краткая)

| Подход | Суть | Когда применять |
|---|---|---|
| **Utility AI** | Каждое действие оценивается числом 0–1 по набору considerations; побеждает максимум. Лучший ответ на «why did it do that» — логируй топ-N скоров. | NPCs с широким набором состояний (Sims, Frostpunk, наш `goblin_brain`). |
| **Behavior Trees** | Иерархия try/fallback/sequence. Предсказуемо, легко дебажить по структуре. | Когда структура поведения жёсткая: босс-фазы, патруль-атака-бегство. |
| **GOAP** (FEAR) | Агент строит план из preconditions→effects к цели. Может «перепланировать» на лету. | Тактические шутеры, когда порядок действий важен. У нас — избыточно для 20 юнитов. |
| **HTN** (Shopkeeper, Total War) | Задачи декомпозируются рекурсивно до примитивов. Стратегический слой RTS. | Когда есть иерархия «стратегия → тактика» (армия → отряд → солдат). |
| **Influence Maps** | Скалярное поле на карте (угроза/контроль/ресурс); агенты читают градиент. | Патрулирование, выбор пути, кемпинг. Дёшево и массово. |
| **AI Director** (L4D) | Мета-ИИ читает телеметрию команды и подкручивает спавн/паузу/интенсивность. | Pacing long-сессий — ровно наша проблема long-выживания. |
| **Эмерджентный** (RimWorld/DF) | Need-states + черты + социальные связи; из простого рождается история. | Симуляции с личностями — наши гоблины с personality=greedy/brave уже идут этим путём. |

## 2. Непрямое управление: что работает в реальных играх

1. **Majesty: bounty-квесты + жадность героев.** Герои сами решают, идти ли на квест, оценивая награду vs. риск. Ключевой приём — **персонализация**: репутация, предпочтения классов, отказ от «глупых» квестов. Игрок управляет *экономикой мотивации*, а не юнитами.
2. **Pikmin 4: ограниченная автономия + «thought chips».** Пикмины автономны в мелочах, игрок задаёт направление; whistle — быстрый сбор всех. Для нас: аналог «флага сбора» с усиленным pull-сигналом.
3. **Cult of the Lamb: верность + харизма.** Последователи привязываются через веру; низкая веря = саботаж. Аналог: personality-модификаторы (brave/greedy/coward) уже частично решают.
4. **Evil Genius 2 / Frostpunk: рабочие слоты + нужды.** Назначение в здания = долгосрочное обязательство, агент сам идёт есть/спать. В Frostpunk — автоматон как «тупой, но надёжный».
5. **RimWorld: need-states + social + mood.** Голод + настроение + отношения + черты = эмерджентность; «mental break» при перегрузке. Аналог: гоблин при низком HP без лидера паникует (flee-каскад).
6. **Mount & Blade: follow/hold/charge** — грубые тактические приказы, внутри отряды дерутся сами. Игрок — *командир*, не микро-менеджер.

## 3. Автономность: как юниты «не тупеют»

- **Need-states / drives** (Sims 4, RimWorld, DF): голод/усталость/социальное/здоровье.
- **Тактический vs стратегический слой**: стратегия меняется редко, тактика — каждый тик; разрыв слоёв = источник «тупняка». Решение: **двухуровневый Utility** (macro-goal → micro-decisions).
- **Influence Maps для массовых решений**: не каждый гоблин думает «куда идти», а читает карту угроз/наград.
- **Мета-цели / Director**: L4D Director читает intensity и подкручивает спавн. У нас: **King-Director** при низком HP короля + высоком давлении — усиливать кемп-бонусы / снижать агрессию / «бонус верности».
- **Personality-модуляция utility**: greedy +0.12 к стимулу, coward — penalty на атаку (`goblin_combat_planner.gd:73-74`), можно расширить до архетипов.
- **Commit + hysteresis** (наш `goblin_brain.gd`): `NEEDS_COMMIT_TIME=2.5` и `margin_kept` предотвращают осцилляции — классическую проблему utility.

## 4. Прикладной список для нашего проекта (по эффекту и цене)

| # | Идея | Эффект на long | Цена (GDScript) | Модуль | Метрика schema=2 |
|---|---|---|---|---|---|
| 1 | **King-Director (AI Pacing)**: при `king_hp < 40%` + `pressure > 6` — +30% к flee-utility, −attack_lair, стимул «retreat_to_camp». | 🟢 Высокий: спасает короля — главная причина long-проигрышей. | Средняя | `goblin_brain.gd` (policy-бонус) + новый `director.gd` | `choice_reason_king_safety`, `king_hp_min` в SIM_JSON |
| 2 | **Party cohesion bonus**: если гоблин > 80px от ближайшего союзника — penalty к `attack`, bonus к `seek_ally`/`carry`. | 🟢 Высокий: армия не умирает поодиночке в волнах. | Низкая | `goblin_combat_planner.gd` | `flee_reason_isolated`, новый `cohesion_avg` |
| 3 | **Wave awareness**: если >3 врагов в 120px и party_size < 4 — авто-flee без голосования. | 🟢 Высокий: предотвращает «героическую» гибель малых групп. | Низкая | `goblin_combat_planner.calc_attack_ratio` | `flee_reason_outnumbered` (частично есть) |
| 4 | **Bounty decay / urgency**: награда без takers > 30 сек теряет 20% — гоблины не «заиспают» на далёком квесте. | 🟡 Средний: ускоряет ротацию, но риск — игрок не успевает. | Низкая | `stimulus.gd` + `main.gd` | `world_events.bounty_expired` |
| 5 | **Coward threshold per personality**: coward — flee при `attack_ratio < 1.3` (не 1.0), brave — порог 0.7. | 🟡 Средний: делает personalities ощутимыми. | Низкая | `goblin_combat_planner.calc_required_attack_ratio` | `choice_reason_personality_flee` |
| 6 | **Decision log top-3 scores**: в телеметрию — топ-3 действия с их scores. | 🟡 Средний (диагностика): видим, ПОЧЕМУ гоблин не ушёл. | Низкая | `run_metrics.gd`, `telemetry_log.gd` | Новое поле `decision_scores: [{action, score}]` |
| 7 | **Influence map (threat + bounty)**: сетка 320×240/8, гоблин читает градиент вместо перебора врагов. | 🟡 Средний: массовая навигация «умнее». | Средняя | Новый `influence_map.gd`, `goblin_brain.gd` | `choice_reason_influence` |
| 8 | **Mental break / morale**: при `party_kills_last_60s > 3` и `party_hp_avg < 40%` — шанс «rout» (все бегут). | 🟡 Средний: реализм, но риск фрустрации. | Средняя | Новый модуль + `goblin_brain.gd` | `world_events.rout_triggered` |
| 9 | **Бот-гейт «king safety»**: бот в long при `king_hp < 50%` ставит camp-флаг и ждёт, не идёт на lair. | 🟢 Высокий для бота: улучшает long-winrate без правок ИИ гоблинов. | Низкая | `bot_autoplay.gd` (`_long_phase`) | `king_death_context` |
| 10 | **Explainability HUD**: в dev-сборке при клике на гоблина — топ-3 действий и их scores. | 🟢 Высокий для дебага: «why did it do that» за секунду. | Средняя | `hud_goblin_inspector.gd` | — |

**Рекомендуемый порядок внедрения:** 1 → 9 → 2 → 3 → 6 → 5 → 10 → остальные.
Пункты 1+9 дают максимальный эффект на long-проигрыши и не ломают инварианты.

## 5. Риски и антипаттерны (что НЕ стоит делать)

- ❌ **GOAP для 20 гоблинов**: оверкилл. Planning cost > value. Utility + hysteresis (уже есть) достаточно.
- ❌ **Полный RL / обучение нейросетей**: непрослеживаемо, ломает `telemetry_schema=2`, не нужно для 20 юнитов.
- ❌ **Мультипликативный scoring многих [0,1] осей**: документированный антипаттерн — сложное действие несправедливо штрафуется. Использовать **взвешенную сумму** с клиппингом, как уже в `goblin_brain.gd`.
- ❌ **Слишком частый re-decide без commit**: без `NEEDS_COMMIT_TIME=2.5` гоблин осциллирует. Уже решено — не трогать.
- ❌ **Прямое управление как Pikmin «thought chips»**: ломает ДНК «непрямое управление Majesty». Не наш путь.
- ❌ **AI Director, который «жульничет»** (спавнит врагов из воздуха): игрок почувствует фальшь. Director должен модулировать *существующие* системы (давление, utility-бонусы), а не подменять их.
- ❌ **Per-frame аллокации для Influence Map**: при 20 гоблинах и 320×240 — критично. Обновлять раз в 0.5–1.0 сек.

## 6. Источники

1. Utility AI — Dave Mark / "Behavioral Mathematics for Game AI": https://www.gdcvault.com/play/1022025/Behavioral-Mathematics-for-Game
2. Utility AI scoring with curves (nomicon.app): https://nomicon.app/ai/utility-scoring
3. Narrative Goldmine — Utility AI notes (антипаттерн мультипликативного scoring): https://narrativegoldmine.com/notes/pages/Utility-AI
4. SUSS — Steve's UtilityAI Subsystem for UE5: https://github.com/sinbad/SUSS
5. Majesty retrospective (Rock Paper Shotgun): https://www.rockpapershotgun.com/majesty-retrospective
6. Majesty Game Design Perspective (Pixelated Playgrounds): https://www.pixelatedplaygrounds.com/sidequests/game-design-perspective-majesty
7. Pikmin 4 — Ask the Developer, Vol. 10 (Nintendo): https://nintendo.com/en-ca/whatsnew/ask-the-developer-vol-10-pikmin-4-part-1
8. Left 4 Dead AI Systems (Mike Booth, Valve PDF): https://steamcdn-a.akamaihd.net/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf
9. AI Pacing Director + Influence Maps in UE5 (gamecrew.ai): https://gamecrew.ai/techniques/unreal/pacing-director-influence-maps
10. Frostpunk — Content Fueled Gameplay Programming (GDC): https://youtube.com/watch?v=9rOtJCUDjtQ
11. Comparative Analysis of L4D AI Director vs modern DDA (ResearchGate 2025): https://www.researchgate.net/publication/417235852
12. Fuzzy Utility AI for Handling Uncertainty (ResearchGate 2024): https://www.researchgate.net/publication/382688975
13. Personality-driven NPC archetypes (Milo Riano): https://miloriano.com/ai-use-case-npc-behavior-using-reinforcement-learning-2
14. Vixen engine — Behaviour Trees vs Utility: https://vixenengine.org/docs/guide/ai/behaviour-trees
15. GOAP primer (nomicon.app): https://nomicon.app/ai/goap
16. RimWorld / DF emergent AI analysis (Grasp.study): https://grasp.study/courses/7eea1c97-4c5b-45a5-b42f-eaab0b1d994d/modules/562ce323-27f7-44cf-af81-df6c841378ec
17. Hyperdot game-ai skill (логирование LastScores per decision): https://agentlefs.com/context/nick-vas/hyperdot/.agents/skills/game-ai/SKILL.md

## 7. Итог для проекта

Наш текущий стек (Utility + hysteresis + commit + personality) — современная и правильная база.
Главные проблемы long-проигрышей решаются не переписыванием ИИ, а:
1. **King-Director pacing**,
2. **party cohesion**,
3. **улучшением бот-гейтов**.

Из нового в телеметрии — **top-3 decision scores** (пункт 6) — даст прямой ответ на «почему гоблин сделал глупость».
