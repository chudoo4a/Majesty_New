# Инструкции проекта «Король Гоблинов»

## Уточнения

- **Если что-то требует уточнения — спроси пользователя.** Не додумывай молча и не принимай необратимых решений при неясных требованиях.
- Спрашивай конкретно: что именно неясно, какие есть варианты и какие последствия у каждого.
- Правило распространяется на **основного агента и всех субагентов** (включая `explore`, `general`, `gamedev-analyst`, `ai-tuner`, `world-designer`, `qa-tester`, `docs-ru`, `reviewer`, `sprite-artist` и любых вложенных субагентов).

## Ассистент и бесплатные модели

- Для лёгкой рутины запускать субагента **`ассистент`** (он же assistant) на бесплатном слое OpenCode: `opencode/deepseek-v4.1-flash-free`.  
  Туда отправлять: ревью кода, генерацию и правку документации/текстов, вопросы «как это работает», поиск по коду и другие простые задачи.  
  Бесплатные модели не расходуют платные allowances (`gist.github.com`); взаимозаменяемые бесплатные варианты из `opencode models`: `opencode/big-pickle`, `opencode/deepseek-v4.1-flash-free`, `opencode/hy4-flash-free`, `opencode/iceman-free`, `opencode/mimo-v2.6-flash-free`, `opencode/flint-v1.1-free`, `opencode/muse-ember-1.1-free`, `opencode/nemotron-3.5-lightning-free`, `opencode/nemotron-3.5-super-vl-free` (GLM-5.3-Flash Free — если доступна в текущем списке моделей).
- **Платный пул `opencode-go/*` беречь для задач, где нужна сила:** сложная архитектура, баланс/ИИ (только втроём по правилу ниже), трудные баги, длинные итерации кода и всё, что требует глубокого контекста. Вся лёгкая рутина — на бесплатных агентах.
- Субагенты `explore`, `docs-ru` и `reviewer` также переведены на бесплатный слой; при недоступности модели можно переключить их на другой бесплатный вариант из списка выше.
- **Окно MiMo (только будни):** в рабочие дни с 08:50 до 13:00 МСК вместо DeepSeek V4.1 Flash используем MiMo V2.6 Flash — бесплатный слой → `opencode/mimo-v2.6-flash-free`, платный → `opencode-go/mimo-v2.6-flash`; при запуске субагента в окне модель передаётся явно. **По выходным (суббота, воскресенье) ограничений на DeepSeek V4.1 Flash нет** — окно не действует. День и время: `TZ=Europe/Moscow date '+%A %H:%M'`. Полный текст: `~/.config/opencode/GLOBAL_RULES.md`.

## Долгие прогоны и прогресс

- Во время длительных прогонов (бот-серии, симуляции, пакетная генерация) сообщать пользователю прогресс **каждые 5%**: сколько выполнено, процент, сколько осталось. Правило действует для основного агента и субагентов.

## Экономия токенов и оптимизация работы агентов

- **ТЗ субагентов по ролям:** `docs/wiki/dev/agents/<role>.md`; субагент читает своё ТЗ первым действием, основной агент передаёт только задачу и ссылки (без пересказа правил). Короткие команды: `gk-gate ...`, `gk-report ...`, `gk-sync ...` (исходники — `tools/gate|report|sync`).
- **Не перечитывать файлы целиком.** Сначала `grep -n`/`rg -n` по символу/строке, затем `read` с `offset/limit` или `sed -n 'a,bp'`; независимые чтения/поиски объединять в один shell-вызов.
- **Субагентам — короткое ТЗ и формат ответа.** Указывать конкретные файлы/строки, вопрос и лимит отчёта (например, ≤30 строк); просить выводы со ссылками `файл:строка`, без пересказа кода и без полных логов.
- **Большие логи — в файл, в контекст только выжимку.** Долгие тесты/регрессии/серии писать в `/tmp/opencode/<этап>_*.log`, в ответе — только итог: exit-коды, счётчики, метрики, путь к логу. Полные `[SIM_JSON]`/дампы не вставлять в чат.
- **Не дублировать справочники.** Список команд, путей, инвариантов и экранов держать в `AGENTS.md`/`docs/wiki/dev/*`; в промптах субагентам ссылаться на них, а не копировать.
- **Повторное использование отчётов.** Если трио (`ai-tuner`/`gamedev-analyst`/`world-designer`) уже дало анализ по задаче и предпосылки не менялись — переиспользовать выводы, не запускать заново.
- **Минимум лишних проверок.** Не перезапускать неизменившиеся тесты и не поллить фоновые процессы: запустить с логом и таймаутом, заниматься независимой работой до уведомления. После правки — только затронутые гейты, полный набор перед коммитом этапа.
- **Дисциплина коммита.** Стейджить явные пути (`git add <files>`, не `git add -A`); перед коммитом `git status --short`; не коммитить артефакты/локальные конфиги; одно осмысленное сообщение на шаг.
- **Единый источник статуса.** Актуальные числа тестов/этап/статус обновлять одной правкой в `AGENTS.md` в конце этапа; субагентам не пересказывать историю — они читают файл.
- **Не тратить контекст на арт/бинарники.** Не открывать `art/**`, `assets/**` PNG/zip/сгенерированные файлы и дампы без прямой необходимости; для проверки наличия — `ls`/`test -f`.
- **Окно MiMo — одна проверка на запуск.** Время/день смотреть `TZ=Europe/Moscow date '+%A %H:%M'` перед запуском субагента, а не на каждом сообщении.
- **Формат отчёта основного агента пользователю:** итог/статус, что изменено (файлы), чем проверено (гейты/числа), риски/открытые вопросы — без пошаговых логов.

## Баланс, механики и ИИ — только втроём (мир — вчетвером)

- Любые правки **баланса, игровых механик и ИИ юнитов, живущих в игре** (гоблины, враги, волны давления, логова, экспедиция, награды, экономика, поведение мира) сначала обсуждаются и проектируются **втроём**: основной агент + `ai-tuner` (ИИ/поведение) + `gamedev-analyst` (баланс/телеметрия). Только после сверки их выводов вносим изменения и проверяем симуляциями.
- Перед началом такой работы поднимать обоих субагентов, передавать им актуальные цифры прогонов и конфиг, а в отчёте пользователю явно указывать, что вариант согласован с обоими.
- **Если изменения требуют серьёзной переработки самого мира** (карта/биомы, размещение и плотность логов/деревень/POI, давление мира, живой мир, масштабирование, навигационные/региональные структуры) — к обсуждению обязательно подключается ещё и **`world-designer` (архитектор мира)**; решение согласуется вчетвером (основной агент + `ai-tuner` + `gamedev-analyst` + `world-designer`).
- Не коммитить балансные/механические правки без прогона симуляции и сверки с обоими специалистами (если пользователь явно не попросил иначе).

## Описание проекта и рабочая карта

### Что это за проект

- **«Король Гоблинов» / Goblin King** — 2D-стратегия с косвенным управлением на **Godot 4 (GDScript, рендерер `gl_compatibility`)**, проверенная версия — **Godot 4.8**.
- Игрок не управляет гоблинами напрямую: ставит цели, стимулы и награды, а гоблины через Utility AI / policy tree сами выбирают действия и несут короля на носилках через процедурную карту.
- Кампания — 4 связанные вылазки по атласу из 7 областей с живым миром (экономика, урожай, обозы, налёты, укрепление логов и ополчение); также есть одиночная карта.
- Тексты для игрока — **на русском**. Внутренние коды действий/причин/биомов/типов и JSON-ключи телеметрии — **латиницей** (контракт телеметрии и дашборда).

### Рабочие копии и пути

| Назначение | Путь |
|---|---|
| Основной Linux-репозиторий (WSL) | `/home/grodon/goblin-king` |
| Windows-прод | `C:\Goblin-king` (`/mnt/c/Goblin-king`) |
| Windows-dev | `C:\Goblin-king-dev` (`/mnt/c/Goblin-king-dev`) |
| Рабочая тестовая копия | `C:\Goblin-king-testD` или `C:\Goblin-king-stage0` |
| Godot (Windows console) | `C:\Godot\Godot_v4.8-stable_win64_console.exe` (`/mnt/c/Godot/Godot_v4.8-stable_win64_console.exe`) |
| Временные логи/сводки/прогоны | `/tmp/opencode/` |

- После правок синхронизировать **конкретные каталоги/файлы**, а не `rsync scripts/ tests/ dest/` (иначе появятся дубликаты `.gd` в корне и сломаются `class_name`/тесты):
  `rsync -a scripts/ /mnt/c/Goblin-king-testD/scripts/` и `rsync -a tests/ /mnt/c/Goblin-king-testD/tests/`.
- В `C:\Goblin-king` и `C:\Goblin-king-dev` синхронизировать `scripts/`, `tests/`, `tools/` (кроме тяжёлых временных данных), `docs/wiki/` и `AGENTS.md`; после новых PNG/ресурсов в Windows-копии запускать Godot с `--import`.
- **Не коммитить:** `.opencode/opencode.jsonc` (локальная конфигурация агентов), `OPENCODE_WINDOWS_COMMANDS.txt`, арт-исходники/сгенерированные артефакты (`art/concepts/*`, `art/generated*`, `assets/sprites/goblin_peon/`, `tools/art/generate_goblin_v2.py`), сырые прогоны и `stats.db`/кэши дашборда. Коммитить только осмысленные изменения кода/тестов/документации/вики/ассетов, если пользователь не попросил иное.

### Структура проекта

```
scenes/                 Game.tscn (меню/атлас/кампания), Main.tscn (тактическая карта)
scripts/
  main.gd               точка входа боя: мир, мирные жители/враги/логова/стоянка,
                        экономика/давление/награды/найм/окна/команды, телеметрия
  goblin.gd             гоблины: статы, Utility AI (_decide), классы, таланты,
                        снаряжение/зелья, переноска, бой, побег, лечение, сбор
  goblin_brain.gd       выбор намерения: гистерезис, commit-окно, policy-бонус,
                        оценка потребностей/социума
  goblin_progression.gd чистые расчёты склонностей/потенциалов/становления/ауры
  goblin_combat_planner.gd оценка силы, пороги атаки, выбор цели/логова
  goblin_actions.gd     исполнение выбранного действия (прежний match best_action)
  goblin_world_api.gd   фасад goblin→world: контракт обращений к миру (этап 9)
  main_live_run.gd      вынесено из main: запись/финализация live-прогонов
  main_punitive.gd      вынесено из main: карательный отряд короля людей
  main_lairs.gd         вынесено из main: POI/логова/вылазки/стоянка/тревога
  enemy.gd              монстры: статы, LOD, состояния, логова/вылазки, жизнь
  enemy_catalog.gd      автоген из data/bestiary (24 типа врагов)
  biome_objects.gd      каталог/загрузчик ассетов биомных объектов (объекты в картах, визуал этап 1)
  tactical/enemy_spawner.gd  спавн врагов логова/волн с уровнем и капом
  lair.gd               логова: HP, охрана, вылазки, укрепление/социальная жизнь
  village.gd, villager.gd  враждебные деревни, ополчение, жители, грабёж
  camp.gd, camp_shop.gd стоянка, лавка/кузня, зелья/снаряжение/патенты
  watchtower.gd         Страж короны (бывшая башня)
  king_stretcher.gd     король/носилки, движение, прикрепление носильщиков
  expedition.gd         цели PORTAL/RITUAL: ключи, клетки, портал, обряд, стражи
  stimulus.gd           стимулы/награды/метки (enum StimulusType)
  human_squad.gd, human_soldier.gd, punitive_marker.gd  карательный отряд
  inventory.gd          слоты предметов, бонусы, покупки/продажа, стаки зелий
  world_index.gd        кэш живых срезов гоблинов/врагов/логов/деревень
  decision_context.gd   кэш одного решения (цели/списки/стимулы/планы атаки)
  navigation.gd         шаг по пути (в т.ч. _into без аллокации), старт-индекс
  game.gd, game_input.gd, game_hud.gd, hud_*.gd, ui_style.gd  меню, ввод, HUD
  game_economy.gd, telemetry_log.gd, campaign.gd, campaign_definition.gd
  journey.gd            состояние похода/атласа, сохранение, валидация лидеров
  living_world.gd       хозяйственный ход кампании (урожай, стройки, обозы...)
  world/                world_state.gd, world_save.gd, world_generator.gd,
                        village_layout.gd, balance.gd
  systems/              economy.gd, conflicts.gd (живой мир кампании)
  policy_tree.gd        экспериментальное дерево решений (по умолчанию выкл.)
  run_metrics.gd        schema=2, data_only, osc-метрики, git sha
  map_generator.gd      процедурная карта, AStarGrid2D, биомы, чанки/текстуры
tests/
  run_tests.gd          основной набор (сейчас 2368 проверки); _test_all_scripts_load
  living_world.gd, living_series.gd, campaign_maps.gd, journey.gd
  ui.gd                 интерфейс/ввод/раскладка/окна/Esc/команды
  campaign_player.gd, bot_autoplay.gd  бот кампании и сценарии
  sim_stats.gd          headless-сбор SIM_JSON
  initial_world_cache.gd кэш стартового мира для бота
  campaign_release.gd/.tscn  точка входа release-шаблона
tools/
  godot, godot.ps1      единая обёртка запуска (play/player/test/... + release)
  check, check.ps1      импорт + ключевые тесты + короткая вылазка
  bot/run_bot_suite.py  серии ботов (P15/long) с --summary-out
  sim_dashboard/        локальный дашборд (server.py, static/, data/)
  bestiary/             generate_wiki.py, validate_bestiary.py, export_enemy_catalog.py
  art/                  арт-инструменты
data/
  balance/              world_balance.tres и пр.
  bestiary/             json/<id>.json, pools.json, lairs.json, guard_packs.json, schema.json
  biome_objects/        objects.json — каталог биомных объектов (визуал в картах)
  campaigns/            bell.tres, feast.tres (определения кампаний)
docs/wiki/              вики (goblins/, humanoids/, bestiary/, dev/), dev/Decisions.md,
                        Experiments.md, Architecture.md, Testing.md, Telemetry-and-Dashboard.md
assets/sprites/         спрайты (goblins/, enemies/, humans/, items/, buildings/, king/)
assets/ui/              скин HUD/иконки
```

### Ключевые команды

```bash
# Проверка после правок (рекомендуется как минимальный гейт)
cd /home/grodon/goblin-king
./tools/check                     # или GODOT_BIN=... ./tools/check
# Отдельные наборы на Windows-копии (WSL):
EXE=/mnt/c/Godot/Godot_v4.8-stable_win64_console.exe
"$EXE" --headless --path 'C:\Goblin-king-stage0' -s tests/run_tests.gd
"$EXE" --headless --path 'C:\Goblin-king-stage0' -s tests/ui.gd
"$EXE" --headless --path 'C:\Goblin-king-stage0' -s tests/living_world.gd
"$EXE" --headless --path 'C:\Goblin-king-stage0' -s tests/campaign_maps.gd
"$EXE" --headless --path 'C:\Goblin-king-stage0' -s tests/living_series.gd

# Headless-симуляция (обязательно --fixed-fps 60 и пользовательский --fixed-fps=60 после --)
"$EXE" --headless --fixed-fps 60 --path 'C:\Goblin-king-stage0' -s tests/sim_stats.gd -- \
  --fixed-fps=60 --sim-seconds=60 --sim-seed=555 --sim-scenario=mixed
# Короткая вылазка кампании (data-only по умолчанию)
"$EXE" --headless --fixed-fps 60 --path 'C:\Goblin-king-stage0' -s tests/campaign_player.gd -- \
  --mode=balanced --seed=101 --living=on --sim-seconds=60 --delay=0 --no-visuals --refresh-world
# Явный opt-in с HUD/сценой в headless: --visuals=1

# Серии ботов (P15 / long)
python3 tools/bot/run_bot_suite.py --seeds 101-160 --modes balanced,stealth,aggressive \
  --sim-seconds 600 --objective expedition --policy-tree 0 --workers 8 --no-upload \
  --out-dir /tmp/opencode/p15 --summary-out /tmp/opencode/p15_summary.json
python3 tools/bot/run_bot_suite.py --seeds 101-110 --modes balanced,stealth,aggressive \
  --sim-seconds 1800 --objective long --policy-tree 0 --workers 8 --no-upload \
  --out-dir /tmp/opencode/long --summary-out /tmp/opencode/long_summary.json

# Быстрая CI-регрессия (12 сидов 101-112 × 1200 с против baseline-снимка в репо)
python3 tools/regression/run_regression.py
python3 tools/regression/run_regression.py --update-baseline   # только при намеренных изменениях

# Короткие алиасы (полные логи -> /tmp/opencode, в выводе одна строка)
gk-gate tests|ui|living|maps|series|sim|all|regression|regression-update
gk-report reg [old_baseline.json] | sim <log> | gate <logs...>
gk-sync prod|dev|stage0|all

# Бестиарий
python3 tools/bestiary/validate_bestiary.py
python3 tools/bestiary/generate_wiki.py
```

- Ожидаемые результаты: `tests/run_tests.gd` — `[TEST] Done. passed=... failed=0` (сейчас 2368/0); `tests/ui.gd` — `[UI] failures=0`; `living_world.gd` — `[LIVING] failures=0`; `campaign_maps.gd` — `[MAPS] failures=0`. В `tests/journey.gd` есть 4 известных предсуществующих провала (`wrong revive`, `stale revive binding` ×2) — не путать с новыми регрессиями.
- В WSL Windows-Godot запускается напрямую; путь к проекту передаётся как Windows-путь (`C:\...`), а не `/mnt/c/...`.
- После изменения `project.godot`/ассетов нужен `--import` (или `tools/check`).

### Инварианты и правила данных

- Симуляция и headless-режимы: `configure_simulation()` в headless по умолчанию включает `headless_data_only` (NullHud, без спрайтов/анимаций/текстур/float-текстов/логов); явный opt-in с HUD — `--visuals=1`. Data-only не должен влиять на RNG и правила; для сравнений обязателен `--fixed-fps 60`, а время отчёта `sim_stats` берётся из `main._world_time` (`elapsed_source=world_clock`).
- `telemetry_schema = 2`: новые поля только **аддитивно**; старые коды действий/причин/типов не переименовывать.
- Enum-контракты: `StimulusType.WHIP == 3`, `Goal.PORTAL == 4`, `Goal.RITUAL == 5`; `EnemyType` индексы 0–5 не менять (новые только в конец 6–23); боссы T7+ — уникальные POI, не в пулах волн/логов; T8+/нейтралы/призыватели в волны не допускаются.
- Инварианты отряда/мира: 9 стартовых пеонов, максимум 20 гоблинов (с учётом очереди оживления), 2 лидера, Z-воскрешение, AStar-связность пути, глобальный кап врагов 200.
- Зелья теряются при смерти, снаряжение сохраняется в снимке/возрождении/кампании; слоты предметов `right/left/armor`, слоты зелий (2 слота +1 с `trade_charter`, один вид на слот, стак до 10). Снимок лидеров валидируется в `Journey._valid_leader` через `Inventory.valid_slots`.
- Ранняя игра (уровни ≤5, P<6) не должна ломаться; ранние слоты/патенты гейтятся по давлению P. Без таймеров/лимитов прохождения; партии минимум 30 минут (цель 1–2 часа).
- Карта **320×240** (этап 8, ×4 площади к прежним 160×120; 16 регионов, 8 деревень, 22 логова, 2–3 босса-POI T7+), кап врагов 200; 192×144 и монолит 640×480 отклонены (640×480 — только секторами/стримингом). Тестовые фикстуры используют малые размеры (14×12, 112×84 и т.п.) и не зависят от игрового дефолта.
- Новые модули не используют `class_name` — только `preload`, чтобы не ломать кэш глобальных классов; публичные поля/методы `main`/`goblin` сохранять совместимыми.
- Избегать per-frame аллокаций (`filter`, новые массивы/словари) в горячих путях: использовать `WorldIndex`, индексы стимулов/сетку врагов, `Navigation.step_along_path_into` с переиспользуемым `_nav_step`; `queue_redraw`/`_log` — только под data-only guard-ами (`_request_redraw`, `_logs_enabled`).
- Телеметрия/логи: журналы решений/событий ограничены (`decision_log` 2000, `world_event_log` 1000), но накопительные агрегаты (набеги, счётчики) не должны зависеть от обрезки; live-run пишется атомарно `.tmp` → rename.
- Бестиарий: карточки `data/bestiary/json/<id>.json` — источник правды для вики/каталога/валидации; промпты монстров/ассетов на английском, листы 4×8 (tier 1–7 — 64×64, tier 8–10 — 96×96), промпты в `MonsterRosterPrompts.md`, ссылки «Промпт» в таблицах. Вики-разделы: «Гоблины» / «Гуманоиды» / «Бестиарий» (+ dev), страницы предметов/строений с ассетами и промптами, кликабельные ссылки на JSON.
- **Оформление новых ассетов и промптов:** каждый новый ассет оформлять в git по образцу `docs/prompts/items/*.md`: отдельный файл в `docs/prompts/<категория>/` с шапкой `> **Ассеты в git:**` (ссылки на файлы в `assets/...`), блоками «Код / Геймплей / Формат / Заметки», для каждого объекта — краткое описание (биом/роль/параметры), ссылка на ассет, полный промпт (мастер-блок стиля + описание + негатив) и раздел «Изображения в проекте» со ссылками и превью; готовый файл — в `assets/...`, ссылка — в `docs/prompts/README.md`.
- Дашборд: хранить только итоговую информацию; сырые прогоны — не более 5 последних в `/tmp/opencode/last_runs/`; старые тяжёлые таблицы не раздувать, `stats.db` и `live_runs` не коммитить. Запущенный `server.py` подхватывает новые live-файлы и `GOBLIN_LIVE_RUNS_DIR` при перезапуске.
- Баланс/механики/ИИ — только втроём (основной агент + `ai-tuner` + `gamedev-analyst`), без коммита без прогона; цены/скорость давления/частоту симуляции/силу врагов не менять заодно с багфиксами. После исправлений багов (особенно `eec7294`: лук и расход мотивации) старые winrate-серии не сравнивать напрямую с новыми без учёта изменений правил.
- Для долгих серий писать прогресс каждые 5% (и по просьбе пользователя — статус каждую минуту); для сравнений сохранять `--summary-out` и сырые логи, фиксировать SHA/сид/параметры.

### Полезные документы

- `docs/wiki/dev/Decisions.md` — принятые решения, экономика, слоты, этапы 1–7C и шаги 10–11.
- `docs/wiki/dev/Experiments.md` — результаты A/B, P13–P15, этапов 0–7C и шагов 10–11, gate 7A (P15/long), известные отклонения.
- `docs/wiki/dev/Architecture.md` — модули и точки расширения.
- `docs/wiki/dev/CurvesRollout.md` — коллективный план внедрения кривых отклика (трио).
- `docs/wiki/dev/Testing.md` — наборы тестов и команды; `CampaignPlayer.md` — аргументы бота кампании; `Telemetry-and-Dashboard.md` — формат SIM_JSON/live, дашборд.
- `docs/wiki/dev/Roadmap.md` — долгосрочный план; `docs/wiki/bestiary/Bestiary.md` — бестиарий.
- `docs/wiki/dev/agents/README.md` — ТЗ субагентов по ролям и краткие команды.
- `docs/wiki/dev/BiomeObjects.md` — план биомных объектов (укрытия/шум/ассеты, в мир пока не включены).
