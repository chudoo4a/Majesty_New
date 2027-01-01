extends Node2D
## Main prototype scene.
## Controls:
## - RMB: set stretcher destination (flag marker)
## - G: place GOLD lure (no treasury/XP)
## - H: place FOOD (motivates carriers to carry)
## - B: place DRUM (motivates carriers to carry / rally)
## - V: place collection flag (StimulusType.WHIP id=3, безопасный сбор свободных гоблинов)
## - 1/2/3: spawn Carrier/Warrior/Gatherer near king
## - WASD: camera, Wheel: zoom, R: regenerate, Space: debug, C/X: debug carrier

const MapGenerator = preload("res://scripts/map_generator.gd")
const KingStretcher = preload("res://scripts/king_stretcher.gd")
const Goblin = preload("res://scripts/goblin.gd")
const Stimulus = preload("res://scripts/stimulus.gd")
const Enemy = preload("res://scripts/enemy.gd")
const PoiMarker = preload("res://scripts/poi_marker.gd")
const HumanSquadScript = preload("res://scripts/human_squad.gd")
const PunitiveMarkerScript = preload("res://scripts/punitive_marker.gd")
const RunMetrics = preload("res://scripts/run_metrics.gd")
const GameEconomyScript = preload("res://scripts/game_economy.gd")
const TelemetryLogScript = preload("res://scripts/telemetry_log.gd")
const CampaignScript = preload("res://scripts/campaign.gd")
const GameHudScript = preload("res://scripts/game_hud.gd")
const NullHudScript = preload("res://scripts/null_hud.gd")
const GameInputScript = preload("res://scripts/game_input.gd")
const MeatDropsScript = preload("res://scripts/meat_drops.gd")
const WorldIndexScript = preload("res://scripts/world_index.gd")
const LiveRunWriterScript = preload("res://scripts/live_run_writer.gd")
const MainLiveRunScript = preload("res://scripts/main_live_run.gd")
const MainPunitiveScript = preload("res://scripts/main_punitive.gd")
const MainLairsScript = preload("res://scripts/main_lairs.gd")
const CampShopScript = preload("res://scripts/camp_shop.gd")
const Mission = preload("res://scripts/mission.gd")
const Result = preload("res://scripts/mission_result.gd")
const Expedition = preload("res://scripts/expedition.gd")
const Generator = preload("res://scripts/world/world_generator.gd")
const EnemySpawner = preload("res://scripts/tactical/enemy_spawner.gd")
const RegionLoader = preload("res://scripts/tactical/region_loader.gd")
const TalentTreesScript = preload("res://scripts/talent_trees.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")
const WavePools = preload("res://scripts/wave_pools.gd")
const CaravanScript = preload("res://scripts/world/caravan.gd")
const MiniPoiScript = preload("res://scripts/world/mini_poi.gd")
const MissionGoal = preload("res://scripts/campaign_definition.gd").Goal
var mission: Mission
var expedition = null
var paused: bool = false
var objective_mode: String = "expedition" # standalone: "expedition" | "portal" | "ritual" | "legacy"
var last_win_reason: String = ""
var last_lose_reason: String = ""
var _king_defense_incident_cd: float = 0.0
signal mission_finished(result: Result)

@export var map_width: int = 320
@export var map_height: int = 240
@export var tile_size: int = 32
@export var start_seed: int = 0 # 0 = случайный сид; ненулевой — детерминированная карта (для слепых прогонов)

var map: MapGenerator
var king: KingStretcher
var camera: Camera2D:
	get: return input_controller.camera if input_controller != null else null
var input_controller = null
var hud = null
var info_label: Label:
	get: return hud.info_label if hud != null else null
var debug_draw: bool = false
var policy_tree_enabled: bool = false # гибрид policy tree + Utility AI (см. scripts/policy_tree.gd)

var goblins: Array = []
var stimuli: Array = []
var _world_index = WorldIndexScript.new()
func _invalidate_world_index() -> void:
	_world_index.invalidate()
var _stimuli_by_type: Dictionary = {}
var _indexed_stimuli := 0
var enemies: Array = []
var lairs: Array = []
var villages: Array = []
var human_anger: int = 0
var _village_accum: float = 0.0
var _human_anger_decay_acc: float = 0.0
const HUMAN_ANGER_MAX: int = 100
const HUMAN_ANGER_DECAY_INTERVAL: float = 60.0
const VILLAGE_RAID_MARKER_COST: int = 4
# P1: карательный отряд короля людей.
const PUNITIVE_ANGER_THRESHOLD: int = 100
const PUNITIVE_WARNING_TIME: float = 40.0
const PUNITIVE_COOLDOWN: float = 240.0
const PUNITIVE_REWARD_GOLD: int = 100
const PUNITIVE_XP_REWARD: int = 40
# р14 (живой мир): промежуточные охотники за головами (злость60..99, только с P>=6).
const HUNTER_ANGER_THRESHOLD: int = 60
const HUNTER_MIN_PRESSURE: int = 6
const HUNTER_COOLDOWN: float = 180.0
var _hunter_squad: Node = null
var _hunter_cooldown: float = 0.0
var _punitive_squad: Node = null
var _punitive_warning_timer: float = 0.0
var _punitive_cooldown: float = 0.0
var _punitive_wave: int = 0
var _punitive_entry_pos: Vector2 = Vector2.ZERO
var _punitive_entry_edge: String = ""
var _punitive_marker: Node2D = null
var _last_looted_village_pos: Vector2 = Vector2.ZERO
var _lair_id_seq: int = 1
var camp: Camp = null
var _camp_id_seq: int = 1
# Стоимость найма гоблинов клавишами 1-4 (золото из казны)
var goblin_spawn_costs: Dictionary = {
	Goblin.GoblinType.PEON: 6,
	Goblin.GoblinType.CARRIER: 8,
	Goblin.GoblinType.WARRIOR: 12,
	Goblin.GoblinType.GATHERER: 7,
	Goblin.GoblinType.ARCHER: 14,
	Goblin.GoblinType.DRUMMER: 10,
}
var _camp_anchor_pos: Vector2 = Vector2.ZERO
var _camp_distance_ref: float = 0.0
const BASE_GLOBAL_AUTO_ENEMY_CAP: int = 48
const ENEMY_THINK_BUDGET_PER_FRAME: int = 8
# P1: резерв глобального капа под волны давления (не-pressure спавны его не занимают).
const PRESSURE_RESERVE_SLOTS: int = 28
# Дистанция спавна волн давления от короля (увеличена: прежние 240–420 давали королю 0.5–2.5с
# до burst-смерти; 300–520 — умеренный шаг +25%, проверен регрессией 12×1200; 480–720 на seed102
# приводит к сходу трёх ранних волн в одну точку и вайпу, поэтому пока выбран этот диапазон).
const PRESSURE_SPAWN_DIST_MIN: float = 300.0
const PRESSURE_SPAWN_DIST_MAX: float = 520.0
const PRESSURE_SPAWN_DIST_FALLBACK: float = 400.0
const PRESSURE_SPAWN_MIN_KING_DIST: float = 280.0
const PRESSURE_SPAWN_NOTIFY_RADIUS: float = 800.0
# P0: флаг разведки — минимальная дистанция от короля и срок жизни.
const EXPLORE_MIN_KING_DIST: float = 240.0
const EXPLORE_FLAG_LIFETIME: float = 45.0
var _world_time: float = 0.0
var _noises: Array = []
var _enemy_think_budget: int = ENEMY_THINK_BUDGET_PER_FRAME
var _enemy_grid_cache: Dictionary = {}
var _enemy_cache_timer: float = 0.0
# Кэш враждебных целей для гоблинов: общий список (монстры + люди-комбатанты),
# пересобирается не чаще 10 раз в секунду и по событиям спавна/смерти/смены состояния.
const HOSTILE_CACHE_INTERVAL: float = 0.1
var _hostile_cache: Array = []
var _hostile_cache_timer: float = 0.0
var _hostile_cache_dirty: bool = true
# P2: автоматизация реакций мира
var _pack_raid_timer: float = 0.0
var _pack_raid_cooldown: float = 0.0
var _king_pressure_cd: float = 0.0
var _recent_enemy_deaths: Array = []
var _cascade_cd: float = 0.0
# B2: кэш tier-gated пулов волн (scripts/wave_pools.gd) и правила слотов.
var _wave_pools_checked: bool = false
var _wave_pools_ok: bool = false
var _wave_pools_data: Dictionary = {}
var _wave_pools_rules: Dictionary = {}
const LAIR_RESPAWN_DELAY: float = 240.0
var _lair_respawns: Array = []
# Мирные активности мира: караваны, бродячие стаи, налёты логов, мини-POI.
var caravans: Array = []
var mini_pois: Array = []
var _river_crossings_node = null
var _world_activity_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _caravan_timer: float = 60.0
var _pack_timer: float = 75.0
var _lair_raid_timer: float = 150.0
var _lair_scout_timer: float = 90.0
var _home_sample_timer: float = 0.0
const START_GOLD: int = 30
const KING_BASE_HP: int = 100
# П2: стартовый отряд — только 9 пеонов; профессии они осваивают сами через склонности и становление.
const INITIAL_PARTY_TYPES: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0]
const MAX_GOBLINS: int = 20
const MAX_LEADERS: int = CampaignScript.MAX_LEADERS
const REVIVE_BASE_COST: int = 8
const REVIVE_LEVEL_COST: int = 12
const REVIVE_LEVEL_QUAD_COST: int = 2
const REVIVE_TALENT_COST: int = 9
const REVIVE_DELAY_BASE: float = 4.0
const REVIVE_DELAY_PER_LEVEL: float = 2.0
const REVIVE_DELAY_PER_TALENT: float = 0.25
const REVIVE_INFLATION_FREE: int = 3
const REVIVE_INFLATION_STEP: float = 1.25
const REVIVE_INFLATION_MAX: float = 4.0
const REVIVE_INFLATION_MIN_P: int = 6
var fallen_goblins: Array[Dictionary] = []
# Очередь оживления (FIFO): один слот, поочерёдно; золото списывается при постановке.
var revive_queue: Array[Dictionary] = []
var campaign_leaders: Array[Dictionary] = []
var revive_panel: PanelContainer:
	get: return hud.revive_panel if hud != null else null
var revive_list: VBoxContainer:
	get: return hud.revive_list if hud != null else null
var revive_open: bool = false
var trade_open: bool = false
# Архитектурный модуль экономики: main.gold — совместимое свойство-делегат.
var economy = GameEconomyScript.new(START_GOLD)
var gold: int:
	get:
		return economy.gold
	set(value):
		economy.reset(value)
var _stim_id_seq: int = 1
var _meat_rng := RandomNumberGenerator.new()
var _visual_rng := RandomNumberGenerator.new()
var _meat_rng_seeded: bool = false
# World pressure (gradual difficulty, no hard timer)
var world_pressure_level: int = 0
var _pressure_timer: float = 0.0
var _pressure_interval: float = 50.0 # H1 (31.12.2026, ревью баланса):20→50 — партии ≥30 мин вместо2–10 мин loss
var _raider_far_time: Dictionary = {}
var _raider_cleanup_accum: float = 0.0
var _recent_goblin_falls: Array = []
var _goblin_fall_cluster_cd: float = 0.0
var _distance_progress: float = 0.0
var _last_king_pos: Vector2 = Vector2.ZERO
var _ui_refresh_timer: float = 0.0
var _cleanup_timer: float = 0.0
var _lair_tick_accum: float = 0.0
var _village_tick_accum: float = 0.0
var selected_goblin: Node = null
var goblin_info_label: Label:
	get: return hud.goblin_info_label if hud != null else null
var poi_spawn_mode: String = "" # "rat_nest", "brute_den", "bandit_camp" or ""
var armed_action_type: int = -1 # выбранное в панели действие (ждёт клика по карте)
var lair_mode_label: Label:
	get: return hud.lair_mode_label if hud != null else null

# --- Game flow / P0 ---
enum GamePhase { PLAYING, WON, LOST }
var phase: GamePhase = GamePhase.PLAYING
var status_label: Label:
	get: return hud.status_label if hud != null else null

# Stimulus costs/cooldowns/limits
var stim_costs := {
	Stimulus.StimulusType.FOOD: 4,
	Stimulus.StimulusType.DRUM: 6,
	Stimulus.StimulusType.WHIP: 3, # «Флаг сбора»: тактическая точка без стата/награды, дешевле еды и барабана
	Stimulus.StimulusType.BOUNTY: 8,
	Stimulus.StimulusType.GOLD: 0,
	Stimulus.StimulusType.FLAG: 0,
	Stimulus.StimulusType.EXPLORE: 5,
	Stimulus.StimulusType.VILLAGE_RAID: VILLAGE_RAID_MARKER_COST,
}
var stim_cooldowns := {
	Stimulus.StimulusType.FOOD: 2.0,
	Stimulus.StimulusType.DRUM: 4.0,
	Stimulus.StimulusType.WHIP: 5.0, # кулдаун от дёргания точки сбора
	Stimulus.StimulusType.BOUNTY: 2.0,
	Stimulus.StimulusType.GOLD: 1.0,
	Stimulus.StimulusType.FLAG: 0.0,
	Stimulus.StimulusType.EXPLORE: 2.0,
	Stimulus.StimulusType.VILLAGE_RAID: 2.0,
}
var stim_cd_left := {}
var stim_max_active := {
	Stimulus.StimulusType.FOOD: 3,
	Stimulus.StimulusType.DRUM: 2,
	Stimulus.StimulusType.WHIP: 1, # один активный флаг сбора (повторная установка переносит его)
	Stimulus.StimulusType.BOUNTY: 4,
	Stimulus.StimulusType.GOLD: 8,
	Stimulus.StimulusType.EXPLORE: 4,
	Stimulus.StimulusType.VILLAGE_RAID: 2,
}
var hud_note: String = ""
var hud_note_timer: float = 0.0
const STONE_RESPAWN_INTERVAL: float = 40.0
const STONE_STACK_AMOUNT: int = 2
var _stone_respawn_timer: float = STONE_RESPAWN_INTERVAL
var _stone_target_nodes: int = 60

var goblin_name_pool: Array[String] = [
	"Кусака","Ломозуб","Кривух","Грызло","Хрипун","Шмыг","Тупорыл","Костолом",
	"Вонючка","Гнилозуб","Царапыч","Бугай","Клепыш","Рвань","Жмур","Скрипун",
	"Пыхтун","Дробила","Когтень","Гнус","Хватай","Трещотка","Брюзга","Криволап",
	"Зубастик","Мордоворот","Пузырь","Шкерка","Громых","Лютыш","Плевун","Сопун"
]
var used_goblin_names: Array[String] = []

# --- Upgrades (MVP) ---
var upgrades_open: bool = false
var skill_tree_open: bool = false
var upgrades_panel: PanelContainer:
	get: return hud.upgrades_panel if hud != null else null
var upgrades_list: VBoxContainer:
	get: return hud.upgrades_list if hud != null else null
var king_upgrades := {
	"padded_litter": {"name":"Мягкие подушки", "cost":45, "desc":"+30 HP королю", "prereq":[]},
	"royal_coin_purse": {"name":"Королевский кошель", "cost":40, "desc":"+20% к золоту", "prereq":[]},
	"reinforced_straps": {"name":"Усиленные ремни", "cost":80, "desc":"-20% расход мотивации при переноске", "prereq":["padded_litter"]},
	"war_drum_skin": {"name":"Кожа барабана", "cost":75, "desc":"Барабан: радиус +25%, эффект +15%", "prereq":["royal_coin_purse"]},
	"hearty_stew_pot": {"name":"Сытная похлёбка", "cost":60, "desc":"Еда и мясо: сытость +40%", "prereq":["royal_coin_purse"]},
	"royal_banner": {"name":"Королевское знамя", "cost":200, "desc":"Аура короля (260 px): +10% скорость и урон рядом", "prereq":["reinforced_straps","war_drum_skin"]},
	"iron_frame": {"name":"Железный каркас", "cost":80, "desc":"-25% входящего урона королю", "prereq":["padded_litter"]},
	"repair_kit": {"name":"Походный ремкомплект", "cost":95, "desc":"Король регенерирует под атакой (50% скорости)", "prereq":["iron_frame"]},
	"watchtower": {"name":"Страж короны", "cost":180, "desc":"Страж-лучник всегда следует за королём (80 HP, 5 урона, 220 px, кд 1.1 с; возрождение 22 с)", "prereq":["iron_frame"]},
	"guardian_plate": {"name":"Латы стража", "cost":150, "desc":"Страж: +20 HP, +1 броня, возрождение 22 → 15 с", "prereq":["watchtower"]},
	"guardian_arrows": {"name":"Королевские стрелы", "cost":210, "desc":"Страж: +2 урона, +30 px дальности, кд ×0.85", "prereq":["watchtower"]},
	"trade_charter": {"name":"Торговая грамота", "cost":250, "desc":"Лавка и кузня на стоянке открываются сразу; 3-й слот зелий", "prereq":[], "min_pressure":8},
	"apothecary_patent": {"name":"Аптекарский патент", "cost":450, "desc":"Открывает гоблинам зелья II тира", "prereq":[], "min_pressure":12},
	"forge_patent": {"name":"Кузнечный патент", "cost":650, "desc":"Открывает гоблинам оружие и броню II тира", "prereq":[], "min_pressure":12},
	"royal_warrant": {"name":"Королевский ордер", "cost":1200, "desc":"Открывает III тир зелий и снаряжения; −15% цен для гоблинов", "prereq":[], "min_pressure":18},
}
# P1 (экономика): цена непокупных улучшений растёт с давлением после P10 (до ×2.5).
const KING_UPGRADE_PRICE_MULT_P := 10.0
const KING_UPGRADE_PRICE_MULT_PER_P := 0.04
const KING_UPGRADE_PRICE_MULT_MAX := 2.5
var king_upgrades_order := ["padded_litter","royal_coin_purse","reinforced_straps","war_drum_skin","hearty_stew_pot","royal_banner","iron_frame","repair_kit","watchtower","guardian_plate","guardian_arrows","trade_charter","apothecary_patent","forge_patent","royal_warrant"]
var owned_king_upgrades: Dictionary = {}
var guardian: Node2D = null

# Simple runtime stats for simulations/debug
var sim_stats := {
	"goblin_spawned": 0,
	"enemy_spawned": 0,
	"threat_notified": 0,
	"goblin_died": 0,
	"enemy_died": 0,
	"attack_started": 0,
	"flee_started": 0,
	"no_attack": 0,
	"path_fail": 0,
	"collect_flag_arrived": 0,
	"collect_flag_abort": 0,
	"stone_picked": 0,
	"stone_thrown": 0,
	"carry_attached": 0,
	"carry_relay": 0,
	"curve_applied_fear": 0,
	"curve_applied_hunger": 0,
	"curve_applied_greed": 0,
	"curve_applied_work": 0,
	"curve_identity": 0,
	"carry_detached": 0,
	"reward_claimed": 0,
	"gold_picked": 0,
	"lair_sally": 0,
	"lair_defender_spawn": 0,
	"lair_alarm": 0,
	"lair_hit": 0,
	"lair_retreat": 0,
	"lair_destroyed": 0,
	"enemy_level_up": 0,
	"lair_cap_blocked": 0,
	"global_cap_blocked": 0,
	"attack_lair_started": 0,
	"bounty_lair_claimed": 0,
	"pack_formed": 0,
	"archer_joined_ally": 0,
	"drum_followed_warrior": 0,
	"enemy_passive_xp_tick": 0,
	"enemy_peaceful_state_total": 0,
	# Мир: монстры-падальщики и видимые события взаимодействий
	"enemy_gold_stolen": 0,
	"enemy_food_foraged": 0,
	"king_defended": 0,
	"enemy_stuck_detected": 0,
	"enemy_think_deferred": 0,
	"enemy_investigate_triggered": 0,
	"lair_treasure_added": 0,
	"lair_reinforcement_up": 0,
	"enemy_migration": 0,
	"enemy_spar_pair": 0,
	"enemy_mentor_tick": 0,
	"lair_revenge_sally": 0,
	"lair_heal": 0,
	"goblin_unstuck_teleport": 0,
	"drum_calls": 0,
	"pressure_wave_enemies": 0,
	"enemy_hoard_raid": 0,
	"pack_raid_started": 0,
	"king_under_pressure": 0,
	"lair_social_event": 0,
	"enemy_cascade_retreat": 0,
	"kill_gold_earned": 0,
	"flee_reenter_count": 0,
	"talent_tier_2_picked": 0,
	"goblin_revived": 0,
	"revive_gold_spent": 0,
	"revive_queued": 0,
	"camp_shop_opened": 0,
	"camp_forge_opened": 0,
	"potion_bought": 0,
	"potion_used": 0,
	"gear_bought": 0,
	"gear_upgraded": 0,
	"personal_gold_spent_shop": 0,
	"personal_gold_spent_forge": 0,
	"shop_tax_gold": 0,
	"shop_tax_count": 0,
	"patent_bought": 0,
	"goblin_rescued": 0,
	"king_damage_taken": 0,
	"king_hit_count": 0,
	"explore_claimed": 0,
	"goblin_died_fleeing": 0,
	"pressure_wave_engaged": 0,
	"key_fragments_collected": 0,
	"portal_activated": 0,
	"king_defense_incident": 0,
	"attack_lair_new_target": 0,
	"ritual_started": 0,
	"ritual_completed": 0,
	"ritual_interrupted": 0,
	"goblin_evolved": 0,
	"goblin_specialized": 0,
	"evolution_peon_to_warrior": 0,
	"evolution_peon_to_archer": 0,
	"evolution_peon_to_carrier": 0,
	"evolution_peon_to_gatherer": 0,
	"evolution_peon_to_drummer": 0,
	"leader_carried": 0,
	"return_to_king": 0,
	"roam_events": 0,
	"roam_beyond_leash": 0,
	"dist_sample_total": 0,
	"dist_le_200": 0,
	"dist_gt_500": 0,
	"home_zone_samples": 0,
	"far_zone_samples": 0,
	"camp_formed": 0,
	"camp_broken": 0,
	"camp_tent_heal": 0,
	"camp_pile_level": 0,
	"camp_rat_spawned": 0,
	"camp_vermin_killed": 0,
	# P0: живучесть короля (броня, ремонт под ударом, сторожевая башня)
	"iron_frame_blocked": 0,
	"repair_kit_regen_under_fire": 0,
	"watchtower_spawned": 0,
	"watchtower_shots_fired": 0,
	"watchtower_damage_dealt": 0,
	"watchtower_destroyed": 0,
	"watchtower_kills": 0,
	"guardian_spawned": 0,
	"guardian_respawned": 0,
	"guardian_shots": 0,
	"guardian_damage_dealt": 0,
	"guardian_kills": 0,
	"guardian_destroyed": 0,
	"guardian_damage_taken": 0,
	"guardian_teleported": 0,
	# M1+A: мясо с убитых и аппетит по уровню
	"meat_dropped": 0,
	"meat_eaten": 0,
	"meat_spoiled": 0,
	"meat_fed_total": 0,
	"food_eaten": 0,
	"food_fed_total": 0,
	# P0: враждебные деревни
	"villages_spawned": 0,
	"village_skipped": 0,
	"villagers_spawned": 0,
	"village_alert_started": 0,
	"village_mob_formed": 0,
	"village_battle_started": 0,
	"village_routed": 0,
	"village_raid_started": 0,
	"village_building_looted": 0,
	"village_looted": 0,
	"village_recovered": 0,
	"villager_killed": 0,
	"human_anger_added": 0,
	"human_anger_decay": 0,
	# P1: карательный отряд
	"gold_lure_taken": 0,
	"punitive_squad_approaching": 0,
	"punitive_squad_called": 0,
	"punitive_squad_arrived": 0,
	"punitive_squad_defeated": 0,
	"punitive_squad_withdrew": 0,
	"punitive_units_killed": 0,
	"punitive_stuck_detected": 0,
}

# Decision/event log for AI debugging (capped)
# Архитектурный модуль телеметрии: свойства ниже совместимы с прежними полями.
const DECISION_LOG_MAX := 2000
const WORLD_EVENT_LOG_MAX := 1000
const RAID_THEFTS_MAX := 64
var telemetry_log = TelemetryLogScript.new(DECISION_LOG_MAX, WORLD_EVENT_LOG_MAX)
# Накопительные итоги набегов (не зависят от обрезки журнала событий).
var total_village_raids: int = 0
var total_village_raid_income: int = 0
var total_village_raid_markers: int = 0
var raid_thefts: Array = []
var raid_thefts_truncated: bool = false
var decision_log: Array:
	get:
		return telemetry_log.decisions
var world_event_log: Array:
	get:
		return telemetry_log.events
var total_decisions_recorded: int:
	get:
		return telemetry_log.decisions_total
var total_world_events_recorded: int:
	get:
		return telemetry_log.events_total

func record_decision(d: Dictionary) -> void:
	_accumulate_drive_stats(d)
	telemetry_log.add_decision(d, _world_time)

# --- Этап0 плана кривых (docs/wiki/dev/CurvesRollout.md): аддитивная телеметрия ------
# Накопительные суммы/гистограммы драйвов и разрез по характеру для A/B этапов 3-6.
# Только инкремент счётчиков: без RNG, без влияния на поведение (побитово baseline).
const DRIVE_STAT_KEYS := ["fear", "hunger", "greed", "fatigue", "safety"]
const DRIVE_HIST_KEYS := ["fear", "hunger", "greed", "fatigue"]
const DRIVE_SPLIT_KEYS := ["fear", "hunger", "greed", "safety"]
const DRIVE_PERSONALITIES := ["normal", "brave", "greedy", "coward"]

func _accumulate_drive_stats(d: Dictionary) -> void:
	if str(d.get("team", "")) != "goblin":
		return
	var extra_v: Variant = d.get("extra", null)
	if not (extra_v is Dictionary):
		return
	var extra: Dictionary = extra_v
	var pers: String = str(extra.get("personality", ""))
	# Действия по характеру (дополнение Этапа0): старты побега/переноски — срез для A/B этапа3.
	if pers in DRIVE_PERSONALITIES:
		var act: String = str(d.get("action", ""))
		if act == "flee" or act == "carry_attach":
			var a_k: String = "act_%s_%s" % [act, pers]
			sim_stats[a_k] = int(sim_stats.get(a_k, 0)) + 1
	var drv_v: Variant = extra.get("drives", null)
	if not (drv_v is Dictionary):
		return
	var drv: Dictionary = drv_v
	for k: String in DRIVE_STAT_KEYS:
		if not drv.has(k):
			continue
		var v: float = clampf(float(drv[k]), 0.0, 1.0)
		var sum_k: String = "drv_%s_sum" % [k]
		var n_k: String = "drv_%s_n" % [k]
		sim_stats[sum_k] = float(sim_stats.get(sum_k, 0.0)) + v
		sim_stats[n_k] = int(sim_stats.get(n_k, 0)) + 1
		if k in DRIVE_HIST_KEYS:
			var bin: int = int(clampf(v, 0.0, 0.9999) * 10.0)
			var h_k: String = "drv_%s_h%d" % [k, bin]
			sim_stats[h_k] = int(sim_stats.get(h_k, 0)) + 1
		if k in DRIVE_SPLIT_KEYS and pers in DRIVE_PERSONALITIES:
			var ps_k: String = "drv_%s_sum_%s" % [k, pers]
			var pn_k: String = "drv_%s_n_%s" % [k, pers]
			sim_stats[ps_k] = float(sim_stats.get(ps_k, 0.0)) + v
			sim_stats[pn_k] = int(sim_stats.get(pn_k, 0)) + 1
	if pers in DRIVE_PERSONALITIES:
		var dec_k: String = "decisions_%s" % [pers]
		sim_stats[dec_k] = int(sim_stats.get(dec_k, 0)) + 1
	# extra["curves"] пишет диспетчер кривых (Этап1+): {"<drive>": "identity"|"applied"}.
	# identity — кривая применена и побитово равна старой формуле; applied — реальная дельта.
	var curves_v: Variant = extra.get("curves", null)
	if curves_v is Dictionary:
		for drive_k: Variant in (curves_v as Dictionary):
			var tag: String = str((curves_v as Dictionary)[drive_k])
			if tag == "identity":
				sim_stats["curve_identity"] = int(sim_stats.get("curve_identity", 0)) + 1
			elif tag == "applied":
				var c_k: String = "curve_applied_%s" % [str(drive_k)]
				sim_stats[c_k] = int(sim_stats.get(c_k, 0)) + 1

# --- Запись ручных (живых) игровых прогонов ---------------------------------
# Ручная игра автоматически сохраняется в tools/sim_dashboard/data/live_runs/ и
# помечается scenario="live_play", source="live_gameplay" — чтобы анализ отличал
# живой игровой опыт от headless-симуляций.
const LIVE_RUNS_DIR := "res://tools/sim_dashboard/data/live_runs"
const LIVE_CHECKPOINT_INTERVAL := 15.0
const LIVE_SAMPLE_INTERVAL := 1.0
const LIVE_MIN_SECONDS := 2.0
# Файлы живых прогонов пишутся сжатыми (gzip, читается стандартным gzip) и в фоне.
const LIVE_RUN_SUFFIX := ".json.gz"
var run_source: String = "manual" # "manual" — живая игра, "sim" — headless-симуляции/тесты
# Headless data-only режим (симуляторы, бот): пропускает HUD, текстуры, float-тексты и [GK]-логи.
# Включается явно из tests/{sim_stats,bot_autoplay,blind_batch}.gd до add_child(main).
var headless_data_only: bool = false
var verbose_logs: bool = false
# Стабильный возрастающий id гоблина для геймплейных смещений/тай-брейков
# (не зависит от instance_id и порядка создания презентационных узлов).
var next_goblin_serial: int = 0
var live_runs_dir: String = LIVE_RUNS_DIR
var _live_session_id: String = ""
var _live_started_at: String = ""
var _live_elapsed: float = 0.0
var _live_sample_acc: float = 0.0
var _live_checkpoint_acc: float = 0.0
var _live_state_counts: Dictionary = {"goblin": {}, "enemy": {}}
var _live_timeline: Array = []
var _live_finalized: bool = false
var _live_reason: String = ""
var _live_writer = LiveRunWriterScript.new()
# Метаданные живого прогона считаем один раз на сессию, а не на каждый чекпоинт.
var _live_git_sha: String = ""
var _live_godot_version: String = ""

func record_world_event(event: String, meta: Dictionary = {}) -> void:
	telemetry_log.add_world_event(event, meta, _world_time)

func _init_live_session() -> void:
	MainLiveRunScript.init_live_session(self)

func _resolve_live_runs_dir() -> String:
	return MainLiveRunScript.resolve_live_runs_dir(self)

func _sample_live_state() -> void:
	MainLiveRunScript.sample_live_state(self)

func _build_live_payload(is_final: bool, reason: String) -> Dictionary:
	return MainLiveRunScript.build_live_payload(self, is_final, reason)

func _write_live_run(is_final: bool, reason: String) -> bool:
	return MainLiveRunScript.write_live_run(self, is_final, reason)

func _finalize_live_run(reason: String) -> void:
	MainLiveRunScript.finalize_live_run(self, reason)

func _exit_tree() -> void:
	if run_source == "manual":
		_finalize_live_run("exit")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and run_source == "manual":
		_finalize_live_run("window_close")

func get_ai_config() -> Dictionary:
	return {
		"stim_costs": stim_costs.duplicate(),
		"stim_cooldowns": stim_cooldowns.duplicate(),
		"stim_max_active": stim_max_active.duplicate(),
		"king_upgrades_owned": owned_king_upgrades.keys(),
		"royal_banner": {"radius": Goblin.ROYAL_BANNER_RADIUS, "mult": Goblin.ROYAL_BANNER_MULT},
		"goblin_ai": {
			"FLEE_HP_RATIO": Goblin.FLEE_HP_RATIO, "FLEE_BURST_RATIO": Goblin.FLEE_BURST_RATIO, "MORALE_FLEE": Goblin.MORALE_FLEE,
			"ATTACK_RATIO_REQUIRED": 1.00, "BOUNTY_RATIO_DISCOUNT": 0.25,
			"HOLD_RATIO_MARGIN": 0.15, "ATTACK_COMMIT_TIME": Goblin.ATTACK_COMMIT_TIME, "ENGAGE_LOCK_TIME": Goblin.ENGAGE_LOCK_TIME,
			"AGGRO_SEE_RADIUS": Goblin.AGGRO_SEE_RADIUS, "SAFE_EXTRA_MARGIN": Goblin.SAFE_EXTRA_MARGIN,
			"CHASE_SAFE_RADIUS": Goblin.CHASE_SAFE_RADIUS, "HEAL_EXIT_HP": Goblin.HEAL_EXIT_HP,
		},
		"economy": {"start_gold": START_GOLD, "start_explore_reward_gold": 7, "start_explore_reward_exp": 14,
			"explore_min_king_dist": EXPLORE_MIN_KING_DIST, "explore_flag_lifetime": EXPLORE_FLAG_LIFETIME},
		"pressure": {"interval": _pressure_interval, "wave_min": 5, "wave_max": 15, "spawn_dist_min": PRESSURE_SPAWN_DIST_MIN, "spawn_dist_max": PRESSURE_SPAWN_DIST_MAX, "spawn_dist_fallback": PRESSURE_SPAWN_DIST_FALLBACK, "spawn_min_king_dist": PRESSURE_SPAWN_MIN_KING_DIST, "notify_radius": PRESSURE_SPAWN_NOTIFY_RADIUS, "reserve_slots": PRESSURE_RESERVE_SLOTS, "hunter_fraction": 1.0, "hunter_max": 14, "ranged_max": 3, "brute_min_level": 2, "brute_chance": 0.30},
		"lairs": Lair.get_config_all(),
		"camp": Camp.get_config_all(),
		"global_auto_enemy_cap": global_auto_enemy_cap(),
		"policy_tree_enabled": policy_tree_enabled,
		"development": {
			"evolution_level_min": Goblin.EVOLUTION_LEVEL_MIN,
			"evolution_potential_min": Goblin.EVOLUTION_POTENTIAL_MIN,
			"evolution_profile_min": Goblin.EVOLUTION_PROFILE_MIN,
			"specialization_level": Goblin.SPECIALIZATION_LEVEL,
			"growth_dominant": "+2 профильный стат / +0 второй (мел./переноска -> Сила; дальн./сбор -> Ловкость), иначе +1/+1",
			"carry_aptitude_per_sec": Goblin.CARRY_APTITUDE_PER_SEC,
			"carry_attach_aptitude": Goblin.CARRY_ATTACH_APTITUDE,
			"carry_exp_per_sec": Goblin.CARRY_EXP_PER_SEC,
			"escort_support_per_sec": Goblin.ESCORT_SUPPORT_PER_SEC,
			"escort_exp_per_sec": Goblin.ESCORT_EXP_PER_SEC,
			"gather_aptitude": {"stone": Goblin.GATHER_STONE_APTITUDE, "gold": Goblin.GATHER_GOLD_APTITUDE, "flag": Goblin.GATHER_FLAG_APTITUDE},
			"potential_formula": "0.35 + 0.50*norm(склонность) + 0.25*соответствие_прироста; барабанщик = 0.40 + 0.60*norm(поддержка); norm = clamp((доля - 0.20) / 0.60, 0, 1)",
			"branch_rule": "ветка 4 уровня по второй склонности или характеру (не по основному стату); у барабанщика — боевая вторая склонность -> Вожак, иначе Шаман",
			"drummer_support_aura_per_point": Goblin.DRUMMER_SUPPORT_AURA_PER_POINT,
			"drummer_support_aura_max": Goblin.DRUMMER_SUPPORT_AURA_MAX,
			"initial_party": {"peons": INITIAL_PARTY_TYPES.size(), "peon_start_stones": Goblin.PEON_START_STONES},
		},
		"villages": Village.get_config_all(),
		"meat": MeatDropsScript.get_config(),
		"shop_tax_rate": CampShopScript.SHOP_TAX_RATE,
		"human_anger": {"max": HUMAN_ANGER_MAX, "decay_interval": HUMAN_ANGER_DECAY_INTERVAL, "raid_marker_cost": VILLAGE_RAID_MARKER_COST},
		"punitive": {"anger_threshold": PUNITIVE_ANGER_THRESHOLD, "warning_time": PUNITIVE_WARNING_TIME, "cooldown": PUNITIVE_COOLDOWN, "reward_gold": PUNITIVE_REWARD_GOLD, "xp_reward": PUNITIVE_XP_REWARD},
		"pressure_interval_base": _pressure_interval,
	}

# Вызывается до входа в дерево. UI-тесты тоже работают в headless, но им нужен HUD.
func configure_simulation(without_ui := false) -> void:
	run_source = "sim"
	# В headless симуляторы по умолчанию работают без презентационного слоя;
	# --visuals=1 — явный opt-in для проверок с HUD/сценой (например, UI-тестов).
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var visuals_opt_in: bool = args.has("--visuals=1") or args.has("--visuals=true") or args.has("--visuals")
	if DisplayServer.get_name() == "headless":
		headless_data_only = without_ui or not visuals_opt_in
	else:
		headless_data_only = args.has("--no-visuals") or without_ui

func _ready() -> void:
	RunMetrics.data_only = headless_data_only
	if headless_data_only:
		hide()
	if DisplayServer.get_name() == "headless" and is_inside_tree() and not headless_data_only:
		# Безоконный режим Godot создаёт квадратный вьюпорт 64×64; для тестов с HUD
		# фиксируем базовую видимую область 1280×720 (data-only вьюпорт не трогает).
		var root_vp := get_viewport()
		if root_vp != null and root_vp.size != Vector2i(1280, 720):
			root_vp.size = Vector2i(1280, 720)
	if DisplayServer.get_name() == "headless":
		run_source = "sim"
	if mission != null:
		mission.configure(self)
	_setup_camera()
	_setup_map()
	_setup_king()
	_spawn_initial_goblins()
	_spawn_initial_enemies()
	_setup_hud()
	if mission != null:
		add_child(mission)
		mission.start(self)
	var exp_mode: String = ""
	if mission != null:
		if int(mission.goal) == int(MissionGoal.PORTAL):
			exp_mode = "portal"
		elif int(mission.goal) == int(MissionGoal.RITUAL):
			exp_mode = "ritual"
	else:
		if objective_mode == "expedition":
			exp_mode = "ritual"
		elif objective_mode in ["portal", "ritual"]:
			exp_mode = objective_mode
	if exp_mode != "":
		expedition = Expedition.new()
		expedition.name = "Expedition"
		add_child(expedition)
		expedition.setup(self, exp_mode)
		if mission != null:
			mission.expedition = expedition
			if int(mission.goal) == int(MissionGoal.RITUAL):
				mission.destination = expedition.ritual_pos
				mission.marker = "Обряд"
			else:
				mission.destination = expedition.portal_pos
				mission.marker = "Портал"
			if not headless_data_only:
				mission.queue_redraw()
			mission._update_panel()
	if mission != null:
		_refresh_hud()
	_update_hostile_cache(0.0)
	_center_camera_on_king()
	if run_source == "manual":
		_init_live_session()

func _setup_camera() -> void:
	input_controller = GameInputScript.new()
	input_controller.setup(self)

func _setup_map() -> void:
	map = MapGenerator.new()
	map.name = "Map"
	map.map_width = map_width
	map.map_height = map_height
	map.tile_size = tile_size
	if mission != null:
		map.profile = mission.profile
	if start_seed != 0:
		map.map_seed = start_seed
	add_child(map)
	map.generate()
	_reset_map_rngs()
	_spawn_stones()

func _setup_king() -> void:
	king = KingStretcher.new()
	king.name = "KingStretcher"
	king.tile_size = tile_size
	add_child(king)
	var start_world: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	king.global_position = start_world
	king.max_hp = KING_BASE_HP
	king.hp = king.max_hp
	king.set_map(map)

func _setup_hud() -> void:
	if headless_data_only:
		hud = NullHudScript.new()
	else:
		hud = GameHudScript.new()
	add_child(hud)
	hud.setup(self)
	_init_stim_cooldowns()
	_refresh_hud()

func _spawn_initial_goblins() -> void:
	_clear_goblins()
	var start: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	# П2: стартовый отряд — только пеоны; воины, лучники, носильщики, собиратели и барабанщики
	# появляются по ходу игры через развитие и становление (лидеры прошлых уровней переносятся как есть).
	for snapshot in campaign_leaders:
		var reserved := str(snapshot.get("name", ""))
		if not reserved.is_empty() and not used_goblin_names.has(reserved):
			used_goblin_names.append(reserved)
	for t: int in INITIAL_PARTY_TYPES:
		_spawn_goblin(t as Goblin.GoblinType, start + Vector2(randf_range(-40, 40), randf_range(-40, 40)))
	_spawn_campaign_leaders(start)

func _create_goblin(type: Goblin.GoblinType, pos: Vector2) -> Goblin:
	var g: Goblin = Goblin.new()
	g.stable_id = next_goblin_serial
	next_goblin_serial += 1
	g.goblin_type = type
	add_child(g)
	g.global_position = pos
	g.setup(map, king, self)
	return g

func _spawn_goblin(type: Goblin.GoblinType, pos: Vector2) -> void:
	var g := _create_goblin(type, pos)
	g.goblin_name = _take_goblin_name()
	# At start goblins are maximally motivated to carry
	g.carry_motivation = 100.0
	goblins.append(g)
	_invalidate_world_index()
	sim_stats["goblin_spawned"] = int(sim_stats.get("goblin_spawned",0)) + 1
	if _logs_enabled():
		_log("spawn_goblin name=%s type=%s pos=%s" % [g.goblin_name, str(type), str(pos)])


func _spawn_goblin_from_snapshot(snap: Dictionary, pos: Vector2) -> Goblin:
	var g := _create_goblin(int(snap.get("type", 0)) as Goblin.GoblinType, pos)
	g.apply_snapshot(snap)
	if not used_goblin_names.has(g.goblin_name):
		used_goblin_names.append(g.goblin_name)
	goblins.append(g)
	_invalidate_world_index()
	if _logs_enabled():
		_log("restore_goblin name=%s type=%s lv=%d leader=%s pos=%s" % [g.goblin_name, str(g.goblin_type), g.level, str(g.is_leader), str(pos)])
	return g


func _spawn_campaign_leaders(start: Vector2) -> void:
	if campaign_leaders.is_empty():
		return
	for snap: Dictionary in campaign_leaders:
		if get_goblins().size() >= MAX_GOBLINS:
			break
		var pos: Vector2 = _snap_world_pos(start + Vector2(randf_range(-54, 54), randf_range(-54, 54)))
		var g: Goblin = _spawn_goblin_from_snapshot(snap, pos)
		if g != null:
			g.is_leader = true
			inc_stat("leader_carried")
			record_world_event("leader_carried", {"name": g.goblin_name, "type": str(g.goblin_type), "level": g.level, "talents": g.talents.size(), "personal_gold": g.personal_gold})


func _live_leaders_count() -> int:
	return CampaignScript.live_leaders_count(get_goblins())


func _capture_campaign_leaders() -> void:
	# Всегда заменяем список актуальным составом лидеров, в том числе пустым:
	# снятый лидер (L) не должен возвращаться на следующей карте.
	campaign_leaders = CampaignScript.capture_leader_snapshots(get_goblins(), MAX_LEADERS)


func revive_cost_for(snap: Dictionary) -> int:
	var base: int = CampaignScript.revive_cost(snap, REVIVE_BASE_COST, REVIVE_LEVEL_COST, REVIVE_TALENT_COST)
	var lvl_extra: int = maxi(0, int(snap.get("level", 1)) - 1)
	base += REVIVE_LEVEL_QUAD_COST * lvl_extra * lvl_extra
	# P1: первые 3 оживления по базовой цене; 4-е (revived_before==3) уже ×1.25, только с P>=6.
	# Уже поставленные в очередь оживления учитываются как «уже оживлённые» для инфляции.
	if world_pressure_level < REVIVE_INFLATION_MIN_P:
		return base
	var revived_before: int = int(sim_stats.get("goblin_revived", 0)) + revive_queue.size()
	if revived_before < REVIVE_INFLATION_FREE:
		return base
	var mult: float = minf(REVIVE_INFLATION_MAX, pow(REVIVE_INFLATION_STEP, float(revived_before - (REVIVE_INFLATION_FREE - 1))))
	return maxi(1, int(round(float(base) * mult)))

func revive_duration_for(snap: Dictionary) -> float:
	var lvl: int = maxi(1, int(snap.get("level", 1)))
	var tal_src: Variant = snap.get("talents", [])
	var tal_n: int = (tal_src as Array).size() if tal_src is Array else 0
	return maxf(1.0, REVIVE_DELAY_BASE + REVIVE_DELAY_PER_LEVEL * float(lvl - 1) + REVIVE_DELAY_PER_TALENT * float(tal_n))

func revive_queue_size() -> int:
	return revive_queue.size()

func goblin_roster_free_slots() -> int:
	return MAX_GOBLINS - get_goblins().size() - revive_queue.size()


func _try_spawn_goblin_paid(type: Goblin.GoblinType, at_pos: Vector2 = Vector2.INF) -> bool:
	if not is_command_allowed():
		return false
	if get_goblins().size() + revive_queue.size() >= MAX_GOBLINS:
		_show_note("Отряд заполнен: максимум %d гоблинов (с учётом очереди оживления)" % MAX_GOBLINS)
		return false
	var cost: int = int(goblin_spawn_costs.get(type, 0))
	if not economy.can_afford(cost):
		_show_note("Не хватает золота: гоблин стоит %d зол." % cost)
		return false
	if not economy.spend(cost):
		return false
	var spawn_pos: Vector2 = _mouse_world_snapped() if at_pos == Vector2.INF else _snap_world_pos(at_pos)
	_spawn_goblin(type, spawn_pos)
	inc_stat("gold_flow_hire", cost)
	record_world_event("goblin_hired", {"type": str(type), "cost": cost, "gold": gold})
	_show_note("Нанят гоблин за %d зол." % cost)
	_refresh_hud()
	return true

func _take_goblin_name() -> String:
	# unique name from pool; if exhausted, add suffix
	var available: Array[String] = []
	for n: String in goblin_name_pool:
		if not used_goblin_names.has(n):
			available.append(n)
	var picked: String = ""
	if available.size() > 0:
		picked = available[randi() % available.size()]
	else:
		picked = goblin_name_pool[randi() % goblin_name_pool.size()] + "-" + str(randi() % 100)
	used_goblin_names.append(picked)
	return picked

func _spawn_initial_enemies() -> void:
	_clear_enemies()
	_clear_poi_markers()
	_clear_lairs()
	_clear_camp()
	_clear_villages()
	# Сначала деревни: они резервируют площадки у тракта, затем логова ищут места в своих биомах.
	_spawn_sites()
	_spawn_biome_inhabitants()
	_spawn_biome_resources()

func _spawn_sites() -> void:
	var plan := Generator.new(map, mission.region.title if mission != null else "")
	plan.generate()
	# Финальный отчёт карты — после резерваций POI и расстановки биомных объектов.
	_record_map_report()
	for item in plan.skipped:
		inc_stat("village_skipped")
		record_world_event("village_skipped", item)
	for site in plan.villages:
		var farm = mission.local.villages.get(site.id) if mission != null else null
		var v := RegionLoader.spawn_village(self, site, farm)
		villages.append(v)
		_invalidate_world_index()
		inc_stat("villages_spawned")
		record_world_event("village_spawned", {
			"village_id":v.village_id, "name":v.display_name_ru, "type":site.type, "rich":site.rich,
			"x":site.pos.x, "y":site.pos.y, "houses":v.house_offsets.size(),
			"gardens":v.garden_offsets.size(), "villagers":v.villagers.size()})
	for site in plan.lairs:
		var camp = mission.local.lairs.get(site.id) if mission != null else null
		_lair_id_seq = site.id + 1
		if camp == null or camp.alive:
			_place_poi(site.kind, site.pos, site.id, camp)
	# Этап 8: боссы-POI (2–3 на большой карте, только sc≥4 — на ≤160×120
	# plan.bosses пуст). Роль guard: пост у точки, без брожения и пассивного XP;
	# статы — из каталога (boss=true), без правок баланса.
	for b: Dictionary in plan.bosses:
		var bpos: Vector2 = b["pos"]
		var be = _spawn_enemy_home(int(b["type"]) as Enemy.EnemyType, bpos, bpos, [], true, null, "guard")
		# Видимый POI-маркер босса в мире (миникарта рисует боссов отдельно).
		var bm := PoiMarker.new()
		bm.poi_type = "boss_poi"
		bm.global_position = bpos
		add_child(bm)
		inc_stat("boss_poi_spawned")
		record_world_event("boss_poi_spawned", {
			"type": int(b["type"]), "x": bpos.x, "y": bpos.y,
			"enemy": str(be.name) if be != null and is_instance_valid(be) else ""})
	for mp_data: Dictionary in plan.mini_pois:
		var mp_node = MiniPoiScript.new()
		mp_node.setup(str(mp_data.get("kind", "cache")), mp_data.get("pos", Vector2.ZERO))
		add_child(mp_node)
		mini_pois.append(mp_node)
		record_world_event("mini_poi_spawned", {"kind": str(mp_node.kind), "x": mp_node.global_position.x, "y": mp_node.global_position.y})
	# р11: мосты на пересечениях дороги с рекой + декоративные броды (визуальный слой).
	if map != null and ("river_crossings" in map) and ((map.river_crossings as Array).size() > 0 or (map.extra_fords as Array).size() > 0):
		_river_crossings_node = load("res://scripts/world/river_crossings.gd").new()
		(_river_crossings_node as Node).setup(map)
		add_child(_river_crossings_node)
		record_world_event("river_crossings_spawned", {
			"bridges": (map.river_crossings as Array).size(),
			"fords": (map.extra_fords as Array).size()})
	_world_activity_rng.seed = int(map.map_seed) + 27182
	_caravan_timer = _world_activity_rng.randf_range(45.0, 90.0)
	_pack_timer = _world_activity_rng.randf_range(60.0, 100.0)
	_lair_raid_timer = _world_activity_rng.randf_range(120.0, 180.0)
	_lair_scout_timer = _world_activity_rng.randf_range(70.0, 110.0)

func _clear_poi_markers() -> void:
	for c in get_children():
		if c is PoiMarker:
			c.queue_free()
	for c: Variant in caravans:
		if is_instance_valid(c):
			(c as Node).queue_free()
	caravans.clear()
	for mp: Variant in mini_pois:
		if is_instance_valid(mp):
			(mp as Node).queue_free()
	mini_pois.clear()
	if _river_crossings_node != null and is_instance_valid(_river_crossings_node):
		(_river_crossings_node as Node).queue_free()
	_river_crossings_node = null

# ---------------------------------------------------------------------------
# P0: враждебные деревни, грабёж, злость людей
# ---------------------------------------------------------------------------

func _clear_villages() -> void:
	if _punitive_squad != null and is_instance_valid(_punitive_squad):
		# Ссылку храним до фактического удаления узла; при очистке мира снимаем её принудительно,
		# чтобы отступающий отряд не остался на новой карте.
		if _punitive_squad.has_method("_finish_and_free"):
			_punitive_squad._finish_and_free()
		else:
			_punitive_squad.queue_free()
	_punitive_squad = null
	if _hunter_squad != null and is_instance_valid(_hunter_squad):
		if _hunter_squad.has_method("_finish_and_free"):
			_hunter_squad._finish_and_free()
		else:
			_hunter_squad.queue_free()
	_hunter_squad = null
	_hunter_cooldown = 0.0
	_clear_punitive_marker()
	_punitive_warning_timer = 0.0
	_punitive_cooldown = 0.0
	_punitive_wave = 0
	_punitive_entry_pos = Vector2.ZERO
	_punitive_entry_edge = ""
	_last_looted_village_pos = Vector2.ZERO
	for v: Variant in villages:
		if is_instance_valid(v):
			v.queue_free()
	villages.clear()
	_invalidate_world_index()
	_village_accum = 0.0
	human_anger = 0
	_human_anger_decay_acc = 0.0

func get_villages() -> Array:
	if not is_inside_tree():
		return villages.filter(func(v): return is_instance_valid(v) and not v.is_queued_for_deletion())
	return _world_index.villages(goblins, enemies, lairs, villages)

func get_human_combatants() -> Array:
	var out: Array = []
	for v: Variant in get_villages():
		if "villagers" not in v:
			continue
		for vill: Variant in v.villagers:
			if is_instance_valid(vill) and vill.has_method("is_combatant") and vill.is_combatant():
				out.append(vill)
	if _punitive_squad != null and is_instance_valid(_punitive_squad) and "_alive_count" in _punitive_squad and int(_punitive_squad._alive_count()) > 0:
		var squad_combat_active: bool = true
		if _punitive_squad.has_method("is_combat_active"):
			squad_combat_active = bool(_punitive_squad.is_combat_active())
		if squad_combat_active and "units" in _punitive_squad:
			for u: Variant in _punitive_squad.units:
				if is_instance_valid(u) and (("alive" in u) and bool(u.alive)):
					out.append(u)
	return out

func _find_village_near_point(world_pos: Vector2, radius: float = 80.0) -> Node:
	var best: Node = null
	var best_d: float = radius
	for v: Variant in get_villages():
		var d: float = world_pos.distance_to((v as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = v
	return best

func _update_villages(delta: float) -> void:
	# Деревни и жители обновляются на 20 Гц с накоплением шага; список чистится на месте
	# (без filter-аллокации на каждый кадр).
	_village_accum = 0.0
	_village_tick_accum += delta
	var do_tick: bool = _village_tick_accum >= 0.05
	var step: float = _village_tick_accum if do_tick else 0.0
	if do_tick:
		_village_tick_accum = 0.0
	var w: int = 0
	for i in range(villages.size()):
		var v: Variant = villages[i]
		if is_instance_valid(v) and not v.is_queued_for_deletion():
			if w != i:
				villages[w] = v
			w += 1
			if do_tick and v.has_method("tick"):
				v.tick(step)
	if w != villages.size():
		villages.resize(w)
		_invalidate_world_index()

func add_human_anger(amount: int, reason: String = "") -> void:
	if amount == 0:
		return
	var old_val: int = human_anger
	human_anger = clampi(human_anger + amount, 0, HUMAN_ANGER_MAX)
	var delta: int = human_anger - old_val
	if delta == 0:
		return
	if delta > 0:
		inc_stat("human_anger_added", delta)
		record_world_event("human_anger_change", {"old": old_val, "new": human_anger, "delta": delta, "reason": reason})
		if old_val < 40 and human_anger >= 40:
			_show_note("Люди встревожены (злость %d/%d)" % [human_anger, HUMAN_ANGER_MAX])
		if old_val < 70 and human_anger >= 70:
			_show_note("Люди в тревоге (злость %d/%d)" % [human_anger, HUMAN_ANGER_MAX])
		if old_val < 100 and human_anger >= 100:
			_show_note("Люди в ярости! Злость %d/%d" % [human_anger, HUMAN_ANGER_MAX])
	else:
		record_world_event("human_anger_change", {"old": old_val, "new": human_anger, "delta": delta, "reason": reason})

func _update_human_anger(delta: float) -> void:
	if human_anger <= 0:
		_human_anger_decay_acc = 0.0
		return
	_human_anger_decay_acc += delta
	while _human_anger_decay_acc >= HUMAN_ANGER_DECAY_INTERVAL:
		_human_anger_decay_acc -= HUMAN_ANGER_DECAY_INTERVAL
		if human_anger > 0:
			var old_val: int = human_anger
			human_anger -= 1
			inc_stat("human_anger_decay")
			record_world_event("human_anger_change", {"old": old_val, "new": human_anger, "delta": -1, "reason": "decay"})

func _human_anger_label() -> String:
	if human_anger >= HUMAN_ANGER_MAX:
		return "ярость"
	if human_anger >= 70:
		return "тревога"
	if human_anger >= 40:
		return "напряжение"
	return "спокойно"

func notify_village_state(v: Node, old_state: int, new_state: int) -> void:
	if v == null or not is_instance_valid(v):
		return
	_mark_hostile_cache_dirty()
	record_world_event("village_state_change", {"village_id": int(v.village_id), "name": v.display_name_ru, "old_state": old_state, "new_state": new_state})

func notify_village_loot(v: Node, goblin: Node, result: Dictionary) -> void:
	if v == null or not is_instance_valid(v):
		return
	if mission != null:
		mission.result.looted_buildings += 1
	inc_stat("village_building_looted")
	var raid_treasury: int = int(result.get("treasury", 0))
	total_village_raids += 1
	total_village_raid_income += raid_treasury
	if raid_thefts.size() < RAID_THEFTS_MAX:
		raid_thefts.append([snappedf(_world_time, 0.1), int(v.village_id), str(result.get("kind", "")), raid_treasury, bool(result.get("looted", false))])
	else:
		raid_thefts_truncated = true
	record_world_event("village_raid", {
		"village_id": int(v.village_id), "name": v.display_name_ru, "by": str(result.get("goblin", "")),
		"kind": str(result.get("kind", "")), "treasury": int(result.get("treasury", 0)),
		"personal": int(result.get("personal", 0)), "anger": int(result.get("anger", 0)),
		"looted": bool(result.get("looted", false)),
	})
	var total_gold: int = int(result.get("treasury", 0)) + int(result.get("personal", 0))
	if goblin != null and is_instance_valid(goblin) and total_gold > 0:
		spawn_float_text(goblin.global_position + Vector2(0, -30), "+%d зол." % total_gold, Color(1.0, 0.86, 0.3))

func notify_village_looted(v: Node) -> void:
	if v == null or not is_instance_valid(v):
		return
	if mission != null:
		mission.result.raided_villages.append(v.village_id)
	inc_stat("village_looted")
	_last_looted_village_pos = v.global_position
	record_world_event("village_looted", {"village_id": int(v.village_id), "name": v.display_name_ru, "x": v.global_position.x, "y": v.global_position.y, "anger": human_anger})
	_show_note("%s разграблена! Она восстановится через некоторое время." % v.display_name_ru)
	_spread_rumor("village_looted", int(v.village_id), v.global_position)

func _seed_meat_rng(seed_value: int) -> void:
	_meat_rng.seed = seed_value
	_meat_rng_seeded = true

func _ensure_meat_rng() -> void:
	if _meat_rng_seeded:
		return
	var seed_value: int = 0x4D454154
	if map != null and is_instance_valid(map) and ("map_seed" in map):
		seed_value = int(map.map_seed) * 1000003 + 0x4D454154
	_seed_meat_rng(seed_value)

func _reset_map_rngs() -> void:
	_visual_rng.seed = map.map_seed ^ 0x56495355
	_meat_rng_seeded = false
	_ensure_meat_rng()

func _spawn_meat_stimulus(pos: Vector2, drop: Dictionary) -> Stimulus:
	# M1: мясо — обычный FOOD с метаданными вида, питательности, порции и источника.
	var food := Stimulus.new()
	food.stimulus_type = Stimulus.StimulusType.FOOD
	food.food_kind = "meat"
	food.portion = str(drop.get("portion", ""))
	food.nutrition = float(drop.get("nutrition", 0.0))
	food.source_type = str(drop.get("source", ""))
	food.global_position = pos + Vector2(8, 0)
	food.lifetime = MeatDropsScript.MEAT_LIFETIME
	food.radius = 220.0
	food.amount = 1
	food.is_loot = true
	food.world = self
	food.name = "DropMeat_%d" % _stim_id_seq
	_stim_id_seq += 1
	add_child(food)
	stimuli.append(food)
	inc_stat("meat_dropped")
	inc_stat("meat_by_source_" + food.source_type)
	record_world_event("meat_drop", {
		"source": food.source_type, "chance": float(drop.get("chance", 0.0)), "roll": float(drop.get("roll", 0.0)),
		"nutrition": food.nutrition, "portion": food.portion,
		"lair_bound": bool(drop.get("lair_bound", false)),
		"x": food.global_position.x, "y": food.global_position.y, "stim_id": food.name,
	})
	return food

func _roll_meat_drop(source_key: String, pos: Vector2, lair_bound: bool = false) -> Stimulus:
	if source_key == "" or MeatDropsScript.source_config(source_key).is_empty():
		return null
	_ensure_meat_rng()
	var drop: Dictionary = MeatDropsScript.roll_drop(source_key, _meat_rng, lair_bound)
	if not bool(drop.get("dropped", false)):
		return null
	return _spawn_meat_stimulus(pos, drop)

func _drop_meat_for_enemy(e: Node) -> void:
	if e == null or not is_instance_valid(e) or not ("enemy_type" in e):
		return
	if ("is_camp_vermin" in e) and bool(e.is_camp_vermin):
		return
	var source_key: String = MeatDropsScript.enemy_source_key(int(e.enemy_type))
	if source_key == "":
		return
	var lair_bound: bool = false
	if ("lair_id" in e) and int(e.lair_id) >= 0:
		var role: String = str(e.role) if "role" in e else ""
		lair_bound = role in ["resident", "sally", "defender"]
	_roll_meat_drop(source_key, e.global_position, lair_bound)

func _drop_meat_for_villager(villager: Node) -> void:
	if villager == null or not is_instance_valid(villager):
		return
	var role: String = str(villager.role) if "role" in villager else ""
	var source_key: String = MeatDropsScript.villager_source_key(role)
	_roll_meat_drop(source_key, villager.global_position, false)

func on_human_soldier_killed(unit: Node) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	_remove_hostile(unit)
	var role_key: String = str(unit.role_key) if "role_key" in unit else ""
	var source_key: String = MeatDropsScript.soldier_source_key(role_key)
	var pos: Vector2 = unit.global_position if unit is Node2D else Vector2.ZERO
	_roll_meat_drop(source_key, pos, false)

func on_food_eaten(g: Node, kind: String, base_nutrition: float, gain: float, source_type: String) -> void:
	inc_stat("food_eaten")
	inc_stat("food_fed_total", int(round(gain)))
	if kind != "meat":
		return
	inc_stat("meat_eaten")
	inc_stat("meat_fed_total", int(round(gain)))
	var gname: String = str(g.goblin_name) if g != null and is_instance_valid(g) and ("goblin_name" in g) else ""
	var glevel: int = int(g.level) if g != null and is_instance_valid(g) and ("level" in g) else 0
	var mafter: float = float(g.carry_motivation) if g != null and is_instance_valid(g) and ("carry_motivation" in g) else 0.0
	record_world_event("meat_eaten", {
		"by": gname, "kind": kind, "source": source_type,
		"nutrition": base_nutrition, "gain": snappedf(gain, 0.01),
		"level": glevel, "appetite_mult": MeatDropsScript.appetite_mult(glevel),
		"motivation_after": snappedf(mafter, 0.01),
	})

func on_stimulus_expired(s: Node) -> void:
	if s == null or not is_instance_valid(s):
		return
	if not ("stimulus_type" in s) or int(s.stimulus_type) != int(Stimulus.StimulusType.FOOD):
		return
	if not ("food_kind" in s) or str(s.food_kind) != "meat":
		return
	inc_stat("meat_spoiled")
	record_world_event("meat_spoiled", {
		"source": str(s.source_type) if "source_type" in s else "",
		"nutrition": float(s.nutrition) if "nutrition" in s else 0.0,
		"x": s.global_position.x if s is Node2D else 0.0,
		"y": s.global_position.y if s is Node2D else 0.0,
	})

func notify_villager_killed(v: Node, villager: Node, attacker: Node) -> void:
	_remove_hostile(villager)
	inc_stat("villager_killed")
	var is_elder: bool = villager != null and is_instance_valid(villager) and ("role" in villager) and str(villager.role) == "elder"
	var anger_gain: int = Village.ANGER_ELDER_KILLED if is_elder else Village.ANGER_PEASANT_KILLED
	add_human_anger(anger_gain, "villager_killed")
	record_world_event("villager_killed", {
		"village_id": int(v.village_id) if v != null and is_instance_valid(v) else -1,
		"villager": str(villager.villager_name_ru) if villager != null and is_instance_valid(villager) and ("villager_name_ru" in villager) else "",
		"elder": is_elder, "anger_gain": anger_gain,
		"by": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else "",
	})
	_drop_meat_for_villager(villager)
	if v != null and is_instance_valid(v):
		_show_note("%s: житель убит! Злость людей +%d." % [v.display_name_ru, anger_gain])

func notify_village_recovered(v: Node) -> void:
	if v == null or not is_instance_valid(v):
		return
	inc_stat("village_recovered")
	record_world_event("village_recovered", {"village_id": int(v.village_id), "name": v.display_name_ru, "x": v.global_position.x, "y": v.global_position.y, "villagers": v._alive_count()})
	_show_note("%s восстановлена и снова готова дать отпор." % v.display_name_ru)

func _place_village_raid_marker(v: Node) -> bool:
	if phase != GamePhase.PLAYING or v == null or not is_instance_valid(v):
		return false
	var type: Stimulus.StimulusType = Stimulus.StimulusType.VILLAGE_RAID
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return false
	if _count_active_stimuli(type) >= int(stim_max_active.get(type, 99)):
		_show_note("Лимит меток грабежа")
		return false
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return false
	if not v.has_loot():
		_show_note("В деревне пока нечего грабить — она восстанавливается")
		return false
	for ex: Variant in stimuli:
		if not is_instance_valid(ex) or ("taken" in ex and ex.taken):
			continue
		if "stimulus_type" in ex and int(ex.stimulus_type) == int(type) and "target_village" in ex and int(ex.target_village) == int(v.village_id):
			_show_note("На эту деревню уже есть метка грабежа")
			return false
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = type
	s.global_position = v.global_position + Vector2(0, -42)
	s.lifetime = -1.0
	s.radius = 260.0
	s.power = 1.0
	s.reward_gold = 0
	s.reward_exp = 0
	s.paid_gold = cost
	s.target_village = int(v.village_id)
	s.world = self
	s.name = "VillageRaid_%d" % _stim_id_seq
	_stim_id_seq += 1
	add_child(s)
	stimuli.append(s)
	economy.spend(cost)
	stim_cd_left[type] = float(stim_cooldowns.get(type, 0.0))
	record_noise(v.global_position, 350.0, "village_raid_marker")
	total_village_raid_markers += 1
	record_world_event("village_raid_marked", {"stim_id": s.name, "village_id": int(v.village_id), "name": v.display_name_ru, "cost": cost})
	_poke_goblins()
	_show_note("Гоблинам указано разграбить «%s» (-%dg)" % [v.display_name_ru, cost])
	return true


func _clear_punitive_marker() -> void:
	MainPunitiveScript.clear_punitive_marker(self)

func _update_punitive(delta: float) -> void:
	MainPunitiveScript.update_punitive(self, delta)

func _edge_name_ru(edge: String) -> String:
	return MainPunitiveScript.edge_name_ru(edge)

func _pick_punitive_entry(target_pos: Vector2) -> Dictionary:
	return MainPunitiveScript.pick_punitive_entry(self, target_pos)

func _nearest_edge_point(pos: Vector2) -> Vector2:
	return MainPunitiveScript.nearest_edge_point(self, pos)

func pick_punitive_exit_point(pos: Vector2) -> Vector2:
	return MainPunitiveScript.pick_punitive_exit_point(self, pos)

func _begin_punitive_alert() -> void:
	MainPunitiveScript.begin_punitive_alert(self)

func get_punitive_search_goals() -> Array:
	return MainPunitiveScript.get_punitive_search_goals(self)

func _spawn_punitive_expedition() -> void:
	MainPunitiveScript.spawn_punitive_expedition(self)

func notify_punitive_squad_ended(squad: Node, result: String) -> void:
	MainPunitiveScript.notify_punitive_squad_ended(self, squad, result)

func notify_punitive_squad_finished(squad: Node) -> void:
	MainPunitiveScript.notify_punitive_squad_finished(self, squad)

func _punitive_status_text() -> String:
	return MainPunitiveScript.punitive_status_text(self)

func pressure_hp_mult(level: int) -> float:
	if level <= 0:
		return 1.0
	# P0: до P5 — прежние 1.8%/уровень (ранняя игра не меняется); с P6 — 2.4%/уровень;
	# после P40 — мягкий хвост 1.2%/уровень (до 2.44).
	var early: float = 0.018 * float(mini(level, 5))
	var late: float = 0.024 * float(maxi(level - 5, 0))
	return 1.0 + minf(early + late, 0.96) + minf(0.012 * maxf(float(level - 40), 0.0), 0.72)


func _spawn_enemy(type: Enemy.EnemyType, pos: Vector2) -> Enemy:
	return EnemySpawner.spawn(self, type, pos)

func _random_walkable_pos(rng: RandomNumberGenerator, min_t: float, max_t: float) -> Vector2:
	# pick a point biased between start and finish
	var sc := _world_scale()
	for _i in range(60):
		var t: float = rng.randf_range(min_t, max_t)
		var base: Vector2 = map.grid_to_world(map.start_cell).lerp(map.grid_to_world(map.finish_cell), t)
		var off: Vector2 = Vector2(rng.randf_range(-200 * sc, 200 * sc), rng.randf_range(-200 * sc, 200 * sc))
		var cell: Vector2i = map.world_to_grid(base + off)
		if map.is_walkable(cell):
			return map.grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	return Vector2.ZERO

func _clear_goblins() -> void:
	for g: Variant in goblins:
		if is_instance_valid(g):
			if "alive" in g:
				g.alive = false
			g.queue_free()
	goblins.clear()
	_invalidate_world_index()
	next_goblin_serial = 0

func _clear_enemies() -> void:
	_despawn_guardian()
	for e: Variant in enemies:
		if is_instance_valid(e):
			if "alive" in e:
				e.alive = false
			e.queue_free()
	enemies.clear()
	_invalidate_world_index()
	_hostile_cache.clear()
	_hostile_cache_timer = 0.0
	_mark_hostile_cache_dirty()

func _clear_stimuli() -> void:
	for s: Variant in stimuli:
		if is_instance_valid(s):
			if "taken" in s:
				s.taken = true
			s.queue_free()
	stimuli.clear()
	_reset_stimulus_index()

func _refresh_hud() -> void:
	if hud != null:
		hud.refresh_hud()

func _avg_carry_motivation() -> float:
	var total: float = 0.0
	var count: int = 0
	for g: Variant in goblins:
		if not is_instance_valid(g): continue
		total += float(g.carry_motivation)
		count += 1
	if count == 0:
		return 0.0
	return total / float(count)

func _stretcher_blocker_reason(avg_mot: float) -> String:
	if phase == GamePhase.WON:
		return "ПОБЕДА"
	if phase == GamePhase.LOST:
		return "ПОРАЖЕНИЕ"
	if not king.has_target:
		return "нет цели (ПКМ)"
	if king.attached_carriers < king.carriers_needed:
		return "не хватает носильщиков (%d/%d)" % [king.attached_carriers, king.carriers_needed]
	if avg_mot < 5.0:
		return "мало мотивации (дай еду/барабан)"
	if king.path.is_empty() and king.global_position.distance_to(king.target_position) > 8.0:
		return "нет пути к цели"
	if king.can_move():
		return "движемся"
	return "ждём"

func _count_goblins() -> Array:
	var p := 0; var w := 0; var a := 0; var d := 0
	for gob: Variant in goblins:
		if not is_instance_valid(gob): continue
		match gob.goblin_type:
			Goblin.GoblinType.PEON: p += 1
			Goblin.GoblinType.WARRIOR: w += 1
			Goblin.GoblinType.ARCHER: a += 1
			Goblin.GoblinType.DRUMMER: d += 1
			_:
				p += 1
	return [p, w, a, d]

func _count_enemies() -> Array:
	var r := 0; var a := 0; var b := 0; var bo := 0; var sp := 0; var rr := 0
	for e: Variant in enemies:
		if not is_instance_valid(e): continue
		match e.enemy_type:
			Enemy.EnemyType.RAT: r += 1
			Enemy.EnemyType.ARCHER: a += 1
			Enemy.EnemyType.BRUTE: b += 1
			Enemy.EnemyType.WILD_BOAR: bo += 1
			Enemy.EnemyType.FOREST_SPIDER: sp += 1
			Enemy.EnemyType.ROAD_RAIDER: rr += 1
	return [r, a, b, bo, sp, rr]

func _center_camera_on_king() -> void:
	if input_controller != null:
		input_controller.center_on_king()

func _is_fullscreen() -> bool:
	return input_controller != null and input_controller.is_fullscreen()

func _set_fullscreen(enabled: bool) -> void:
	if input_controller != null:
		input_controller.set_fullscreen(enabled)

func _exit_fullscreen() -> void:
	if input_controller != null:
		input_controller.exit_fullscreen()

func _unhandled_input(event: InputEvent) -> void:
	if input_controller != null:
		input_controller.handle_unhandled_input(event)

func _toggle_debug_draw() -> void:
	debug_draw = not debug_draw
	if not debug_draw and poi_spawn_mode != "":
		_set_poi_spawn_mode("")
	map.debug_draw = debug_draw
	king.debug_draw = debug_draw
	map.queue_redraw(); king.queue_redraw()
	for g in goblins:
		if is_instance_valid(g): g.queue_redraw()
	for e in enemies:
		if is_instance_valid(e): e.queue_redraw()
	for s in stimuli:
		if is_instance_valid(s) and s is Node2D: (s as Node2D).queue_redraw()
	_show_note("Дебаг-режим: " + ("ВКЛ (радиусы/агро/атака/баф)" if debug_draw else "ВЫКЛ"))

func _mouse_world_snapped() -> Vector2:
	if input_controller != null:
		return input_controller.mouse_world_snapped()
	return Vector2.ZERO

func _set_target_at(world_pos: Vector2) -> void:
	var cell: Vector2i = map.world_to_grid(world_pos)
	var target_cell: Vector2i = cell if map.is_walkable(cell) else map.find_nearest_walkable(cell)
	if target_cell == Vector2i(-1, -1): return
	var snapped: Vector2 = map.grid_to_world(target_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	king.set_target(snapped)
	record_world_event("set_target", {"x": snapped.x, "y": snapped.y})
	_place_flag_marker(snapped)
	_poke_goblins()

func _place_flag_marker(pos: Vector2) -> void:
	for s: Variant in stimuli:
		if is_instance_valid(s) and s.stimulus_type == Stimulus.StimulusType.FLAG and s.has_meta("main_flag"):
			s.global_position = pos
			return
	var f: Stimulus = Stimulus.new()
	f.stimulus_type = Stimulus.StimulusType.FLAG
	f.global_position = pos
	f.set_meta("main_flag", true)
	add_child(f)
	stimuli.append(f)

# --- Взведённое действие из нижней панели (курсор-иконка + клик по карте) ---
func arm_action(type_id: int) -> void:
	if not is_command_allowed():
		return
	armed_action_type = type_id
	if hud != null and hud.has_method("set_armed_action_cursor"):
		hud.set_armed_action_cursor(type_id)

func disarm_action() -> void:
	armed_action_type = -1
	if hud != null and hud.has_method("set_armed_action_cursor"):
		hud.set_armed_action_cursor(-1)

func toggle_armed_action(type_id: int) -> void:
	if not is_command_allowed():
		return
	if armed_action_type == type_id:
		disarm_action()
	else:
		arm_action(type_id)

func has_armed_action() -> bool:
	return armed_action_type >= 0

func place_armed_action_at(world_pos: Vector2) -> bool:
	if armed_action_type < 0:
		return false
	var ok: bool = place_action_at(world_pos, armed_action_type)
	if ok:
		disarm_action()
	return ok

func place_action_at(world_pos: Vector2, type_id: int) -> bool:
	if not is_command_allowed():
		return false
	if type_id in [int(Stimulus.StimulusType.FOOD), int(Stimulus.StimulusType.DRUM),
			int(Stimulus.StimulusType.WHIP), int(Stimulus.StimulusType.GOLD)]:
		return _place_stimulus_at(world_pos, type_id)
	if type_id == int(Stimulus.StimulusType.BOUNTY):
		return _place_attack_bounty_at(world_pos)
	if type_id == int(Stimulus.StimulusType.EXPLORE):
		return _place_explore_reward_at(world_pos)
	if type_id == int(Stimulus.StimulusType.VILLAGE_RAID):
		return command_village_raid_at(world_pos)
	return false

func _place_stimulus_at(world_pos: Vector2, type: Stimulus.StimulusType) -> bool:
	if phase != GamePhase.PLAYING:
		return false
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return false
	# Флаг сбора — единая точка сбора: повторная установка переносит существующий флаг на новое место.
	if type == Stimulus.StimulusType.WHIP:
		var existing_flag: Stimulus = _find_active_collection_flag()
		if existing_flag != null:
			if not economy.can_afford(cost):
				_show_note("Не хватает золота (%d)" % cost)
				return false
			var snapped_re: Vector2 = _snap_world_pos(world_pos)
			existing_flag.global_position = snapped_re
			existing_flag.lifetime = 45.0
			existing_flag.radius = 300.0
			existing_flag.paid_gold = int(existing_flag.paid_gold) + cost
			economy.spend(cost)
			stim_cd_left[type] = float(stim_cooldowns.get(type, 0.0))
			record_noise(snapped_re, 120.0, "collection_flag")
			record_world_event("place_stimulus", {"type": str(type), "x": snapped_re.x, "y": snapped_re.y, "cost": cost, "id": existing_flag.name, "lure": false, "moved": true})
			if _logs_enabled():
				_log("Collection flag moved to %s" % str(snapped_re))
			_poke_goblins()
			return true
	if stim_max_active.has(type):
		var max_active: int = int(stim_max_active[type])
		if _count_active_stimuli(type) >= max_active:
			_show_note("Лимит активных стимулов этого типа")
			return false
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return false
	var snapped := _snap_world_pos(world_pos)
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = type
	s.global_position = snapped
	# Some stimuli expire
	match type:
		Stimulus.StimulusType.WHIP:
			# «Флаг сбора»: живёт 45 с (время добраться + постоять на сборе), радиус кольца 300 px.
			s.lifetime = 45.0
			s.radius = 300.0
		Stimulus.StimulusType.DRUM:
			s.lifetime = 12.0
			s.radius = 260.0
		Stimulus.StimulusType.FOOD:
			s.lifetime = 20.0
			s.radius = 220.0
			s.food_kind = "ration"
			s.nutrition = MeatDropsScript.FOOD_DEFAULT_NUTRITION
		Stimulus.StimulusType.GOLD:
			# G — приманка игрока: бесплатная, но при подборе не даёт казне золота и опыта.
			s.lifetime = -1.0
			s.radius = 220.0
			s.is_lure = true
			s.amount = 0
		Stimulus.StimulusType.BOUNTY:
			s.lifetime = 15.0
			s.radius = 260.0
			s.power = 1.5
	s.name = "Stim_%d" % _stim_id_seq
	_stim_id_seq += 1
	s.paid_gold = cost
	s.world = self
	add_child(s)
	stimuli.append(s)
	# Флаг — тихий визуальный ориентир, а не шумный барабан/кнут: не приманивает врагов с 350 px.
	record_noise(snapped, 120.0 if type == Stimulus.StimulusType.WHIP else 350.0, "collection_flag" if type == Stimulus.StimulusType.WHIP else "stimulus")
	record_world_event("place_stimulus", {"type": str(type), "x": snapped.x, "y": snapped.y, "cost": cost, "id": s.name, "lure": s.is_lure})
	economy.spend(cost)
	stim_cd_left[type] = float(stim_cooldowns.get(type, 0.0))
	_poke_goblins()
	return true


func _find_active_collection_flag() -> Stimulus:
	for s: Variant in stimuli:
		if not is_instance_valid(s):
			continue
		if ("taken" in s) and bool(s.taken):
			continue
		if ("stimulus_type" in s) and int(s.stimulus_type) == int(Stimulus.StimulusType.WHIP):
			if ("is_loot" in s) and bool(s.is_loot):
				continue
			return s as Stimulus
	return null

func _count_active_stimuli(type: Stimulus.StimulusType) -> int:
	var n: int = 0
	for s: Variant in stimuli:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		if "stimulus_type" in s and int(s.stimulus_type) == int(type):
			# Природные/трофейные ресурсы не считаются против лимита игрока
			if ("is_loot" in s) and s.is_loot:
				continue
			# Автоматические бесплатные рейд-метки (PackRaid) не занимают лимит наград игрока.
			if int(type) == int(Stimulus.StimulusType.BOUNTY):
				var rg: int = int(s.reward_gold) if "reward_gold" in s else 0
				var lt: float = float(s.lifetime) if "lifetime" in s else 0.0
				if rg <= 0 and lt < 0.0:
					continue
			n += 1
	return n

func _find_enemy_near_point(world_pos: Vector2, radius: float = 40.0) -> Node:
	var best: Node = null
	var best_d: float = radius
	for e: Variant in enemies:
		if not is_instance_valid(e): continue
		if "alive" in e and not e.alive: continue
		var d: float = world_pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

func _find_reward_marker_near_point(world_pos: Vector2, radius: float = 24.0) -> Node:
	for s: Variant in stimuli:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		if not ("stimulus_type" in s): continue
		var st: int = int(s.stimulus_type)
		if st == int(Stimulus.StimulusType.BOUNTY) or st == int(Stimulus.StimulusType.EXPLORE):
			if world_pos.distance_to(s.global_position) < radius:
				return s
	return null

func _boost_reward_marker(marker: Node) -> void:
	if marker == null or not is_instance_valid(marker): return
	if "taken" in marker and marker.taken: return
	if not ("stimulus_type" in marker): return
	var st := int(marker.stimulus_type)
	if st != int(Stimulus.StimulusType.BOUNTY) and st != int(Stimulus.StimulusType.EXPLORE):
		return
	var add_gold := 2
	if not economy.can_afford(add_gold):
		_show_note("Не хватает золота для усиления награды (%dg)" % add_gold)
		return
	if not economy.spend(add_gold):
		return
	if "paid_gold" in marker: marker.paid_gold = int(marker.paid_gold) + add_gold
	if "reward_gold" in marker: marker.reward_gold = int(marker.reward_gold) + add_gold
	if "reward_exp" in marker: marker.reward_exp = int(marker.reward_exp) + 2
	if "radius" in marker: marker.radius = minf(float(marker.radius) + 20.0, 420.0)
	if "power" in marker: marker.power = minf(float(marker.power) + 0.15, 3.0)
	if _logs_enabled():
		_log("reward_boosted id=%s total_gold=%s" % [str(marker.name), str(marker.reward_gold) if "reward_gold" in marker else "?"])
	record_world_event("reward_boosted", {"stim_id": str(marker.name), "type": str(st), "total_gold": int(marker.reward_gold) if "reward_gold" in marker else 0, "power": float(marker.power) if "power" in marker else 0.0, "radius": float(marker.radius) if "radius" in marker else 0.0})
	_poke_goblins()
	_show_note("Награда усилена: +%dg (всего %d)" % [add_gold, int(marker.reward_gold) if "reward_gold" in marker else add_gold])

func _cancel_reward_marker(marker: Node) -> void:
	if marker == null or not is_instance_valid(marker): return
	if "taken" in marker and marker.taken:
		return
	var did_take: bool = true
	if marker.has_method("take"):
		did_take = marker.take()
	else:
		marker.queue_free()
	if not did_take:
		return
	var refund: int = 0
	if "paid_gold" in marker:
		refund = int(marker.paid_gold)
	elif "reward_gold" in marker:
		refund = int(marker.reward_gold)
	if refund > 0:
		economy.refund(refund)
	if _logs_enabled():
		_log("cancel_reward refund=%d type=%s" % [refund, str(marker.stimulus_type) if "stimulus_type" in marker else "?"])
	record_world_event("reward_cancelled", {"type": str(marker.stimulus_type) if "stimulus_type" in marker else "?", "refund": refund, "stim_id": str(marker.name)})
	_show_note("Награда отменена (+%dg в казну)" % refund)

func _place_attack_bounty_at(world_pos: Vector2) -> bool:
	if _logs_enabled():
		_log("place_attack_bounty_at %s" % str(world_pos))
	record_world_event("intent_bounty_place", {"x": world_pos.x, "y": world_pos.y})
	if phase != GamePhase.PLAYING:
		return false
	var village_near: Node = _find_village_near_point(world_pos, 80.0)
	if village_near != null:
		return _place_village_raid_marker(village_near)
	var type: Stimulus.StimulusType = Stimulus.StimulusType.BOUNTY
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return false
	if _count_active_stimuli(type) >= int(stim_max_active.get(type, 99)):
		_show_note("Лимит наград за атаку")
		return false
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return false
	var lair: Node = _find_lair_near_point(world_pos, 32.0)
	if lair != null:
		for ex: Variant in stimuli:
			if not is_instance_valid(ex): continue
			if "taken" in ex and ex.taken: continue
			if "stimulus_type" in ex and int(ex.stimulus_type) == int(Stimulus.StimulusType.BOUNTY):
				if ex.has_meta("pack_raid") and bool(ex.get_meta("pack_raid")):
					continue
				if "target_lair" in ex and int(ex.target_lair) == int(lair.lair_id):
					_show_note("На это логово уже есть награда")
					return false
		var ls: Stimulus = Stimulus.new()
		ls.stimulus_type = type
		ls.global_position = lair.global_position + Vector2(0, -28)
		ls.lifetime = -1.0
		ls.radius = 420.0
		ls.reward_gold = cost
		ls.reward_exp = 18
		ls.paid_gold = cost
		ls.target_lair = int(lair.lair_id)
		ls.world = self
		ls.name = "Stim_%d" % _stim_id_seq
		_stim_id_seq += 1
		add_child(ls)
		stimuli.append(ls)
		economy.spend(cost)
		stim_cd_left[type] = float(stim_cooldowns.get(type, 0.0))
		record_noise(lair.global_position, 350.0, "stimulus")
		record_world_event("bounty_placed_lair", {"stim_id": ls.name, "lair_id": int(lair.lair_id), "name": str(lair.lair_name_ru), "gold": cost, "exp": ls.reward_exp})
		_poke_goblins()
		_show_note("Награда за логово «%s» назначена (%dg)" % [str(lair.lair_name_ru), cost])
		return true
	var enemy: Node = _find_enemy_near_point(world_pos, 50.0)
	if enemy == null:
		_show_note("Кликни по врагу или логову для награды")
		return false
	# prevent duplicate bounty on same enemy
	for ex: Variant in stimuli:
		if not is_instance_valid(ex): continue
		if "taken" in ex and ex.taken: continue
		if "stimulus_type" in ex and int(ex.stimulus_type) == int(Stimulus.StimulusType.BOUNTY):
			if "target_enemy" in ex and ex.target_enemy == enemy:
				_show_note("На этого врага уже есть награда")
				return false
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = type
	s.global_position = enemy.global_position + Vector2(0, -18)
	s.lifetime = -1.0
	s.radius = 260.0
	s.reward_gold = cost
	s.reward_exp = 12
	s.paid_gold = cost
	s.target_enemy = enemy
	s.name = "Stim_%d" % _stim_id_seq
	_stim_id_seq += 1
	add_child(s)
	stimuli.append(s)
	record_noise(s.global_position, 350.0, "stimulus")
	record_world_event("bounty_placed", {"stim_id": s.name, "enemy": str(enemy.name), "enemy_id": str(enemy.get_instance_id()), "x": s.global_position.x, "y": s.global_position.y, "gold": cost})
	economy.spend(cost)
	stim_cd_left[type] = float(stim_cooldowns.get(type, 0.0))
	_poke_goblins()
	_show_note("Награда за врага назначена (%dg)" % cost)
	return true


func _place_explore_reward_at(world_pos: Vector2) -> bool:
	if _logs_enabled():
		_log("place_explore_reward_at %s" % str(world_pos))
	record_world_event("intent_explore_place", {"x": world_pos.x, "y": world_pos.y})
	if phase != GamePhase.PLAYING:
		return false
	var type: Stimulus.StimulusType = Stimulus.StimulusType.EXPLORE
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return false
	if _count_active_stimuli(type) >= int(stim_max_active.get(type, 99)):
		_show_note("Лимит флагов разведки")
		return false
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return false
	var snapped := _snap_world_pos(world_pos)
	# P0: флаг разведки нельзя ставить под носилками и в недостижимую точку.
	if king != null and is_instance_valid(king):
		if king.global_position.distance_to(snapped) < EXPLORE_MIN_KING_DIST:
			_show_note("Флаг разведки — не ближе %d px от носилок" % int(EXPLORE_MIN_KING_DIST))
			return false
		if map != null and map.has_method("get_path_world"):
			var check_path: PackedVector2Array = map.get_path_world(king.global_position, snapped)
			if check_path.is_empty() or check_path[check_path.size() - 1].distance_to(snapped) > float(tile_size) + 4.0:
				_show_note("Точка недостижима")
				return false
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = type
	s.global_position = snapped
	s.lifetime = EXPLORE_FLAG_LIFETIME
	s.radius = 80.0
	s.reward_gold = 7
	s.reward_exp = 14
	s.paid_gold = cost
	s.name = "Stim_%d" % _stim_id_seq
	_stim_id_seq += 1
	add_child(s)
	stimuli.append(s)
	record_noise(snapped, 350.0, "stimulus")
	record_world_event("explore_placed", {"stim_id": s.name, "x": snapped.x, "y": snapped.y, "cost": cost, "reward_gold": s.reward_gold, "reward_exp": s.reward_exp})
	economy.spend(cost)
	stim_cd_left[type] = float(stim_cooldowns.get(type, 0.0))
	_poke_goblins()
	_show_note("Флаг разведки поставлен (%dg)" % cost)
	return true


func _poke_goblins() -> void:
	for g: Variant in goblins:
		if is_instance_valid(g):
			g._think_timer = min(g._think_timer, 0.15)

func _regenerate() -> void:
	if mission != null:
		return
	if run_source == "manual" and not _live_finalized:
		_finalize_live_run("restart")
	_capture_campaign_leaders()
	fallen_goblins.clear()
	revive_queue.clear()
	revive_open = false
	trade_open = false
	if hud != null and hud.has_method("set_trade_open"):
		hud.set_trade_open(false)
	paused = false
	if hud != null and hud.has_method("set_pause_active"):
		hud.set_pause_active(false)
	if revive_panel != null:
		revive_panel.visible = false
	_clear_stimuli(); _clear_goblins(); _clear_enemies(); _clear_poi_markers(); _clear_lairs(); _clear_camp()
	selected_goblin = null
	used_goblin_names.clear()
	poi_spawn_mode = ""
	disarm_action()
	if lair_mode_label != null:
		lair_mode_label.text = "Логова (кнопка + клик по карте):"
	phase = GamePhase.PLAYING
	if hud != null:
		hud.clear_status()
		hud.reset_events()
	economy.reset(START_GOLD)
	owned_king_upgrades.clear()
	upgrades_open = false
	if upgrades_panel != null:
		upgrades_panel.visible = false
	skill_tree_open = false
	if hud != null:
		hud.set_skill_tree_open(false)
	_refresh_upgrades_ui()
	_refresh_revive_ui()
	_init_stim_cooldowns()
	telemetry_log.reset()
	_lair_tick_accum = 0.0
	_village_tick_accum = 0.0
	total_village_raids = 0
	total_village_raid_income = 0
	total_village_raid_markers = 0
	raid_thefts.clear()
	raid_thefts_truncated = false
	for k in sim_stats.keys():
		sim_stats[k] = 0
	world_pressure_level = 0
	_pressure_timer = 0.0
	_treasury_snap_acc = 0.0
	_king_death_logged = false
	_distance_progress = 0.0
	_last_king_pos = Vector2.ZERO
	_world_time = 0.0
	_raider_cleanup_accum = 0.0
	_recent_goblin_falls.clear()
	_goblin_fall_cluster_cd = 0.0
	_noises.clear()
	_recent_enemy_deaths.clear()
	_pack_raid_timer = 0.0
	_pack_raid_cooldown = 0.0
	_king_pressure_cd = 0.0
	_cascade_cd = 0.0
	_home_sample_timer = 0.0
	map.map_seed = start_seed if start_seed != 0 else randi()
	map.generate()
	_reset_map_rngs()
	_spawn_stones()
	var start_world: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	king.global_position = start_world
	_camp_anchor_pos = start_world
	_camp_distance_ref = 0.0
	king.max_hp = KING_BASE_HP
	king.hp = king.max_hp
	king.under_attack_timer = 0.0
	king.speed_boost_timer = 0.0
	king._regen_timer = 0.0
	king.clear_target(); king.detach_all(); king.set_map(map)
	_spawn_initial_goblins(); _spawn_initial_enemies()
	_update_hostile_cache(0.0)
	_center_camera_on_king(); _refresh_hud()
	if _logs_enabled():
		_log("RESET seed=%d" % map.map_seed)
	if run_source == "manual":
		_init_live_session()

func _process(delta: float) -> void:
	if paused:
		# Пауза: мир и таймеры стоят, но камера, HUD и меню продолжают работать.
		_handle_camera_pan(delta)
		_tick_ui(delta)
		return
	_world_time += delta
	_enemy_think_budget = ENEMY_THINK_BUDGET_PER_FRAME
	_enemy_cache_timer -= delta
	if _enemy_cache_timer <= 0.0:
		_enemy_cache_timer = 1.0
		_update_enemy_grid_cache()
	_handle_camera_pan(delta)
	_cleanup_timer -= delta
	if _cleanup_timer <= 0.0:
		_cleanup_timer = 1.0
		_cleanup_arrays()
	_update_stim_cooldowns(delta)
	if phase == GamePhase.PLAYING:
		if run_source == "manual" and not _live_finalized:
			_live_elapsed += delta
			_live_sample_acc += delta
			if _live_sample_acc >= LIVE_SAMPLE_INTERVAL:
				_live_sample_acc -= LIVE_SAMPLE_INTERVAL
				_sample_live_state()
			if _live_elapsed >= LIVE_MIN_SECONDS:
				_live_checkpoint_acc += delta
				if _live_checkpoint_acc >= LIVE_CHECKPOINT_INTERVAL:
					# Если предыдущая фоновая запись ещё идёт — не сбрасываем накопитель
					# и повторяем попытку на следующем кадре.
					if _write_live_run(false, "checkpoint"):
						_live_checkpoint_acc = 0.0
		_update_king_carriers_needed()
		_update_world_pressure(delta)
		_update_lairs(delta)
		_update_world_activities(delta)
		_update_camp(delta)
		_update_villages(delta)
		_update_human_anger(delta)
		_update_punitive(delta)
		_update_world_automation(delta)
		_update_stone_respawn(delta)
		_tick_revive_queue(delta)
		if mission != null:
			mission.update_living_world(self, delta)
		_update_hostile_cache(delta)
		_check_win_lose(delta)
	# Debug-оверлеи перерисовываются только по явному переключению/изменению состояния,
	# а не каждый кадр: постоянный queue_redraw всех юнитов был главным источником лагов.
	# HUD/инспектор обновляем 5 раз в секунду, а не каждый кадр (важно для часа+).
	_tick_ui(delta)
	_tick_float_texts(delta)

func _tick_ui(delta: float) -> void:
	if headless_data_only:
		return
	_ui_refresh_timer -= delta
	if _ui_refresh_timer <= 0.0:
		_ui_refresh_timer = 0.2
		_refresh_hud()
		_update_goblin_info()

func _init_stim_cooldowns() -> void:
	stim_cd_left.clear()
	for k in stim_cooldowns.keys():
		stim_cd_left[k] = 0.0

func _update_stim_cooldowns(delta: float) -> void:
	for k in stim_cd_left.keys():
		stim_cd_left[k] = maxf(0.0, float(stim_cd_left[k]) - delta)

func _update_king_carriers_needed() -> void:
	# Анти-тупик: если в отряде меньше 4 дееспособных гоблинов (или часть лечится/бежит),
	# носилки могут нести все, кто есть, а не ждать четвёртого носильщика бесконечно.
	if king == null or not is_instance_valid(king):
		return
	var avail: int = 0
	var capacity := maxi(1, int(king.max_carriers))
	for g: Variant in goblins:
		if not is_instance_valid(g) or not ("alive" in g) or not bool(g.alive):
			continue
		if "state" in g and int(g.state) in [int(Goblin.State.FLEEING), int(Goblin.State.HEALING)]:
			continue
		avail += 1
		if avail >= capacity:
			break
	king.carriers_needed = maxi(avail, 1)

func pressure_interval_base() -> float:
	# Долгий прогон: интервал плавно растёт, чтобы давление не захлёстывало; после P60 замедляется.
	return _pressure_interval + minf(40.0, float(world_pressure_level) * 2.0) + minf(30.0, maxf(0.0, float(world_pressure_level - 60)) * 0.5)

func pressure_interval_now() -> float:
	var interval := pressure_interval_base()
	if king != null and is_instance_valid(king) and king.has_target and king.can_move():
		interval += 10.0
	return interval

func pressure_wave_progress() -> float:
	# 0..1 — доля пройденного времени до следующей волны давления (прогресс-бар в HUD).
	# Знаменатель — только базовый интервал (без +10 за движение короля): бар монотонен
	# и не откатывается, когда король останавливается (ревью р10).
	var iv := pressure_interval_base()
	if iv <= 0.0:
		return 0.0
	return clampf(_pressure_timer / iv, 0.0, 1.0)

func _update_world_pressure(delta: float) -> void:
	if king == null or not is_instance_valid(king): return
	# Полный скан врагов раз в 0.5 с, а не каждый кадр (до 200 врагов).
	_raider_cleanup_accum += delta
	if _raider_cleanup_accum >= 0.5:
		_cleanup_pressure_raiders(_raider_cleanup_accum)
		_raider_cleanup_accum = 0.0
	# track progress distance (rewards movement slightly, but pressure still grows over time)
	var moved := king.global_position.distance_to(_last_king_pos)
	if _last_king_pos != Vector2.ZERO:
		_distance_progress += moved
	_last_king_pos = king.global_position
	# Горизонт 2: срез казны/личного золота раз в 60 с (schema=2, аддитивно).
	_treasury_snap_acc += delta
	if _treasury_snap_acc >= 60.0:
		_treasury_snap_acc = 0.0
		var personal_sum: int = 0
		var gs_snap: Array = get_goblins()
		for g_s: Variant in gs_snap:
			if is_instance_valid(g_s) and ("personal_gold" in g_s):
				personal_sum += int(g_s.personal_gold)
		record_world_event("gold_treasury_snapshot", {"gold": gold, "personal": personal_sum, "pressure": int(world_pressure_level), "goblins": gs_snap.size()})
	_pressure_timer += delta
	var interval := pressure_interval_now()
	if _pressure_timer < interval:
		return
	_pressure_timer = 0.0
	world_pressure_level += 1
	record_world_event("pressure_up", {"level": world_pressure_level, "dist": _distance_progress})
	_show_note("Мир становится опаснее (уровень %d)" % world_pressure_level)
	_spawn_pressure_wave()

func _cleanup_pressure_raiders(delta: float) -> void:
	# Рейдеры, отставшие от короля, распускаются, чтобы не копились у капа 200.
	if king == null or not is_instance_valid(king):
		return
	var kp: Vector2 = king.global_position
	var to_remove: Array = []
	for e: Variant in enemies:
		if not is_instance_valid(e):
			continue
		if ("alive" in e) and not bool(e.alive):
			continue
		if not ("role" in e) or str(e.role) != "raider":
			continue
		var id: int = int(e.get_instance_id())
		if (e as Node2D).global_position.distance_to(kp) > 1500.0:
			_raider_far_time[id] = float(_raider_far_time.get(id, 0.0)) + delta
			if float(_raider_far_time[id]) >= 30.0:
				_raider_far_time.erase(id)
				to_remove.append(e)
		elif _raider_far_time.has(id):
			_raider_far_time.erase(id)
	if to_remove.is_empty():
		return
	for e: Variant in to_remove:
		enemies.erase(e)
		_remove_hostile(e)
		if is_instance_valid(e):
			(e as Node).queue_free()
	_invalidate_world_index()
	if not _raider_far_time.is_empty():
		# Чистим записи исчезнувших врагов.
		var alive_ids: Dictionary = {}
		for e2: Variant in enemies:
			if is_instance_valid(e2):
				alive_ids[int((e2 as Node).get_instance_id())] = true
		for k: Variant in _raider_far_time.keys():
			if not alive_ids.has(int(k)):
				_raider_far_time.erase(k)

func _alive_villages_list() -> Array:
	var out: Array = []
	for v: Variant in get_villages():
		if not is_instance_valid(v) or not (v is Node2D):
			continue
		if ("alive" in v) and not bool(v.alive):
			continue
		if "state" in v and int(v.state) >= 5:
			continue
		out.append(v)
	return out

var _world_act_scan_acc: float = 0.0
var _treasury_snap_acc: float = 0.0
var _king_death_logged: bool = false

func _update_world_activities(delta: float) -> void:
	if map == null:
		return
	# р15: сканы караванов/POI — раз в 0.1с (раньше полный скан гоблинов каждый кадр).
	_world_act_scan_acc += delta
	var scan_dt: float = _world_act_scan_acc
	if _world_act_scan_acc >= 0.1:
		_world_act_scan_acc = 0.0
		_update_caravans(scan_dt)
		_update_mini_pois()
	_caravan_timer -= delta
	if _caravan_timer <= 0.0:
		_caravan_timer = _world_activity_rng.randf_range(120.0, 180.0)
		_try_spawn_caravan()
	_pack_timer -= delta
	if _pack_timer <= 0.0:
		_pack_timer = _world_activity_rng.randf_range(90.0, 150.0)
		_try_spawn_wandering_pack()
	_lair_raid_timer -= delta
	if _lair_raid_timer <= 0.0:
		_lair_raid_timer = _world_activity_rng.randf_range(220.0, 300.0)
		_try_spawn_lair_village_raid()
	# р14: логова «дышат» — разведка/малые вылазки по расписанию (с P>=2, лимит вылазок общий).
	_lair_scout_timer -= delta
	if _lair_scout_timer <= 0.0:
		_lair_scout_timer = _world_activity_rng.randf_range(90.0, 150.0)
		_try_spawn_lair_scout()

func _award_map_gold(goblin: Variant, total: int, _source: String) -> int:
	# 30% найденного/забранного на карте золота — личный кошелёк сборщика, 70% — казна.
	var share: int = clampi(int(floor(float(total) * 0.30)), 0, total)
	if share > 0 and goblin != null and is_instance_valid(goblin) and ("personal_gold" in goblin):
		goblin.personal_gold += share
		if goblin.has_method("_stat"):
			goblin._stat("gold_personal_share", share)
	add_gold(total - share)
	return share

func _update_caravans(delta: float) -> void:
	if caravans.is_empty():
		return
	var gs: Array = get_goblins()
	var keep: Array = []
	for c: Variant in caravans:
		if not is_instance_valid(c):
			continue
		var arrived: bool = c.tick(delta)
		var plundered: bool = false
		if c.alive:
			for g: Variant in gs:
				if not is_instance_valid(g) or not (g is Node2D):
					continue
				if ("alive" in g) and not bool(g.alive):
					continue
				if "state" in g and int(g.state) in [int(Goblin.State.FLEEING), int(Goblin.State.HEALING)]:
					continue
				var gd: float = (g as Node2D).global_position.distance_to(c.global_position)
				# р14: паника — гоблины рядом (120 px; конвой бдителен — 170), обоз ускоряется,
				# теряет часть золота и шлёт сигнал деревне (слух соседям).
				var panic_r: float = 170.0 if bool(c.escort) else 120.0
				if gd > 42.0 and gd <= panic_r and float(c.panic_cd) <= 0.0:
					var dropped: int = int(c.panic())
					inc_stat("caravan_panic")
					record_world_event("caravan_panic", {"from": int(c.from_village), "to": int(c.to_village), "dropped": dropped, "escort": bool(c.escort), "x": c.global_position.x, "y": c.global_position.y})
					_spread_rumor("caravan_panic", int(c.to_village), c.global_position)
					if dropped > 0:
						MainLairsScript.spawn_gold_stash(self, c.global_position + Vector2(0, 18), dropped)
					spawn_float_text(c.global_position + Vector2(0, -26), "Караван паникует!", Color(1.0, 0.85, 0.4))
				if gd <= 42.0:
					plundered = true
					var by: String = str(g.goblin_name) if ("goblin_name" in g) else str(g.name)
					var personal_share: int = _award_map_gold(g, int(c.gold), "caravan")
					add_human_anger(15, "caravan_raided")
					inc_stat("caravan_raided")
					_spread_rumor("caravan_raided", int(c.to_village), c.global_position)
					record_world_event("caravan_raided", {"by": by, "gold": int(c.gold), "personal_share": personal_share, "from": int(c.from_village), "to": int(c.to_village), "x": c.global_position.x, "y": c.global_position.y})
					spawn_float_text(c.global_position + Vector2(0, -26), "+%d зол. (караван)" % int(c.gold), Color(1.0, 0.86, 0.3))
					c.alive = false
					c.queue_free()
					break
		if (not plundered) and arrived and is_instance_valid(c):
			inc_stat("caravan_arrived")
			record_world_event("caravan_arrived", {"from": int(c.from_village), "to": int(c.to_village), "x": c.global_position.x, "y": c.global_position.y})
			c.queue_free()
		elif (not plundered) and is_instance_valid(c) and c.alive:
			keep.append(c)
	caravans = keep

func _update_mini_pois() -> void:
	if mini_pois.is_empty():
		return
	var gs: Array = get_goblins()
	var keep: Array = []
	for p: Variant in mini_pois:
		if not is_instance_valid(p) or p.used:
			continue
		var used: bool = false
		for g: Variant in gs:
			if not is_instance_valid(g) or not (g is Node2D):
				continue
			if ("alive" in g) and not bool(g.alive):
				continue
			if "state" in g and int(g.state) in [int(Goblin.State.FLEEING), int(Goblin.State.HEALING)]:
				continue
			if (g as Node2D).global_position.distance_to(p.global_position) > 42.0:
				continue
			used = true
			var by: String = str(g.goblin_name) if ("goblin_name" in g) else str(g.name)
			match str(p.kind):
				"shrine":
					for g2: Variant in gs:
						if not is_instance_valid(g2) or not (g2 is Node2D):
							continue
						if ("alive" in g2) and not bool(g2.alive):
							continue
						if (g2 as Node2D).global_position.distance_to(p.global_position) <= 220.0:
							var add_hp: int = int(ceil(float(g2.max_hp) * 0.25))
							g2.hp = mini(int(g2.max_hp), int(g2.hp) + add_hp)
					inc_stat("mini_poi_found")
					record_world_event("mini_poi_found", {"kind": "shrine", "by": by, "x": p.global_position.x, "y": p.global_position.y})
					_show_note("Святилище: отряд немного исцелился")
				"waystone":
					if g.has_method("gain_exp"):
						g.gain_exp(15, "waystone")
					inc_stat("mini_poi_found")
					record_world_event("mini_poi_found", {"kind": "waystone", "by": by, "exp": 15, "x": p.global_position.x, "y": p.global_position.y})
					_show_note("Путевой камень: +15 опыта")
					_share_waystone_rumor(p.global_position, by)
				"well":
					for g2: Variant in gs:
						if not is_instance_valid(g2) or not (g2 is Node2D):
							continue
						if ("alive" in g2) and not bool(g2.alive):
							continue
						if (g2 as Node2D).global_position.distance_to(p.global_position) <= 220.0:
							g2.carry_motivation = minf(100.0, float(g2.carry_motivation) + 20.0)
					inc_stat("mini_poi_found")
					record_world_event("mini_poi_found", {"kind": "well", "by": by, "x": p.global_position.x, "y": p.global_position.y})
					_show_note("Колодец: отряд освежился (+20 мотивации)")
				"mill":
					for g2: Variant in gs:
						if not is_instance_valid(g2) or not (g2 is Node2D):
							continue
						if ("alive" in g2) and not bool(g2.alive):
							continue
						if (g2 as Node2D).global_position.distance_to(p.global_position) <= 220.0:
							var heal: int = int(ceil(float(g2.max_hp) * 0.12))
							g2.hp = mini(int(g2.max_hp), int(g2.hp) + heal)
					inc_stat("mini_poi_found")
					record_world_event("mini_poi_found", {"kind": "mill", "by": by, "x": p.global_position.x, "y": p.global_position.y})
					_show_note("Мельница: свежий хлеб подкрепил отряд")
				"tavern":
					for g2: Variant in gs:
						if not is_instance_valid(g2) or not (g2 is Node2D):
							continue
						if ("alive" in g2) and not bool(g2.alive):
							continue
						if (g2 as Node2D).global_position.distance_to(p.global_position) <= 220.0 and g2.has_method("gain_exp"):
							g2.gain_exp(10, "tavern")
					inc_stat("mini_poi_found")
					record_world_event("mini_poi_found", {"kind": "tavern", "by": by, "x": p.global_position.x, "y": p.global_position.y})
					_show_note("Таверна: слухи и +10 опыта отряду")
				_:
					var personal_share: int = _award_map_gold(g, 20, "cache")
					inc_stat("mini_poi_found")
					record_world_event("mini_poi_found", {"kind": "cache", "by": by, "gold": 20, "personal_share": personal_share, "x": p.global_position.x, "y": p.global_position.y})
					spawn_float_text(p.global_position + Vector2(0, -26), "+20 зол. (схрон)", Color(1.0, 0.86, 0.3))
			# р14: объект у деревни (колодец/мельница/таверна) — гоблины его «портят»: +3 злости.
			var near_v: Node = null
			var best_vd: float = 240.0
			for vv: Variant in get_villages():
				if not is_instance_valid(vv) or not (vv is Node2D):
					continue
				var vd: float = (vv as Node2D).global_position.distance_to(p.global_position)
				if vd < best_vd:
					best_vd = vd
					near_v = vv
			if near_v != null and str(p.kind) in ["well", "mill", "tavern"]:
				add_human_anger(3, "poi_spoiled_%s" % str(p.kind))
			p.used = true
			p.queue_free()
			break
		if not used and is_instance_valid(p):
			keep.append(p)
	mini_pois = keep

func _try_spawn_caravan() -> void:
	if caravans.size() >= 2 or map == null:
		return
	var vs: Array = _alive_villages_list()
	if vs.size() < 2:
		return
	var i1: int = _world_activity_rng.randi_range(0, vs.size() - 1)
	var i2: int = _world_activity_rng.randi_range(0, vs.size() - 2)
	if i2 >= i1:
		i2 += 1
	var v1 = vs[i1]
	var v2 = vs[i2]
	var a: Vector2 = (v1 as Node2D).global_position
	var b: Vector2 = (v2 as Node2D).global_position
	if a.distance_to(b) < 300.0:
		return
	# р15: обоз только по связанным дорогам (иначе «призрачный» караван сквозь стены/реку).
	if map != null and map.has_method("same_component") and not map.same_component(a, b):
		return
	var c = CaravanScript.new()
	add_child(c)
	c.setup(map, a, b, int(v1.village_id), int(v2.village_id), _world_activity_rng)
	if not c.alive:
		c.queue_free()
		return
	# р14: из богатой деревни — конвой (золота больше, паникует раньше).
	if "is_rich" in v1 and bool(v1.is_rich):
		c.escort = true
		c.gold += 12
	caravans.append(c)
	inc_stat("caravan_spawned")
	record_world_event("caravan_spawned", {"from": int(v1.village_id), "to": int(v2.village_id), "gold": int(c.gold), "x": a.x, "y": a.y})

func _try_spawn_wandering_pack() -> void:
	if map == null or lairs.is_empty() or not _can_auto_spawn_enemy(true):
		return
	var alive_lairs: Array = []
	for l: Variant in lairs:
		if is_instance_valid(l) and ("alive" in l) and bool(l.alive):
			alive_lairs.append(l)
	if alive_lairs.is_empty():
		return
	var l1 = alive_lairs[_world_activity_rng.randi_range(0, alive_lairs.size() - 1)]
	var pos: Vector2 = _snap_world_pos((l1 as Node2D).global_position)
	if alive_lairs.size() >= 2:
		var l2 = alive_lairs[_world_activity_rng.randi_range(0, alive_lairs.size() - 1)]
		if l2 == l1:
			l2 = alive_lairs[(alive_lairs.find(l1) + 1) % alive_lairs.size()]
		var path: PackedVector2Array = map.get_path_world((l1 as Node2D).global_position, (l2 as Node2D).global_position)
		if path.size() >= 2:
			pos = _snap_world_pos(path[int(path.size() / 2)])
	var etype: int = int(l1.exit_enemy_type)
	var count: int = _world_activity_rng.randi_range(3, 5)
	var spawned: int = 0
	for _i in range(count):
		if not _can_auto_spawn_enemy(true):
			break
		var off: Vector2 = Vector2(_world_activity_rng.randf_range(-46.0, 46.0), _world_activity_rng.randf_range(-46.0, 46.0))
		var p: Vector2 = _snap_world_pos(pos + off)
		var e = _spawn_enemy_home(etype as Enemy.EnemyType, p, pos, [], false, null, "stray")
		if e != null:
			spawned += 1
	if spawned > 0:
		inc_stat("pack_spawned")
		record_world_event("pack_travel", {"type": str(Enemy.EnemyType.keys()[etype]) if etype >= 0 and etype < Enemy.EnemyType.keys().size() else str(etype), "lair_id": int(l1.lair_id), "count": spawned, "x": pos.x, "y": pos.y})

func _try_spawn_lair_village_raid() -> void:
	if map == null or lairs.is_empty() or not _can_auto_spawn_enemy(true):
		return
	var vs: Array = _alive_villages_list()
	if vs.is_empty():
		return
	var alive_lairs: Array = []
	for l: Variant in lairs:
		if is_instance_valid(l) and ("alive" in l) and bool(l.alive) and l.get_bound_count() >= 2:
			alive_lairs.append(l)
	if alive_lairs.is_empty():
		return
	var l = alive_lairs[_world_activity_rng.randi_range(0, alive_lairs.size() - 1)]
	var best_v: Variant = null
	var best_d: float = 1e18
	for v: Variant in vs:
		var d: float = (l as Node2D).global_position.distance_to((v as Node2D).global_position)
		if d < best_d:
			best_d = d
			best_v = v
	if best_v == null or best_d > 2400.0:
		return
	var vpos: Vector2 = (best_v as Node2D).global_position
	var etype: int = int(l.exit_enemy_type)
	var count: int = mini(3, _world_activity_rng.randi_range(2, 3))
	var spawned: int = 0
	for i in range(count):
		if not _can_auto_spawn_enemy(true):
			break
		var ang: float = _world_activity_rng.randf_range(0.0, TAU)
		var p: Vector2 = _snap_world_pos(vpos + Vector2(cos(ang), sin(ang)) * _world_activity_rng.randf_range(70.0, 120.0))
		var e = _spawn_enemy_home(etype as Enemy.EnemyType, p, vpos, [], false, null, "stray")
		if e != null:
			spawned += 1
	if spawned > 0:
		inc_stat("lair_village_raid")
		record_world_event("lair_village_raid", {"lair_id": int(l.lair_id), "village_id": int(best_v.village_id) if ("village_id" in best_v) else -1, "count": spawned, "x": vpos.x, "y": vpos.y})

## р14: логово отправляет малую группу (2–3) в разведку/вылазку по расписанию.
func _try_spawn_lair_scout() -> void:
	if map == null or lairs.is_empty() or not _can_auto_spawn_enemy(true):
		return
	if int(world_pressure_level) < 2:
		return  # ранняя игра P<2 не трогаем
	var alive_lairs: Array = []
	for l: Variant in lairs:
		if is_instance_valid(l) and ("alive" in l) and bool(l.alive) and l.get_bound_count() >= 2:
			alive_lairs.append(l)
	if alive_lairs.is_empty():
		return
	var lair = alive_lairs[_world_activity_rng.randi_range(0, alive_lairs.size() - 1)]
	if promote_lair_sally(lair, 2, "promote"):
		inc_stat("lair_scout_sally")
		record_world_event("lair_scout_sally", {"lair_id": int(lair.lair_id), "x": lair.global_position.x, "y": lair.global_position.y})

## р14: слухи между поселениями — после грабежа/налёта соседи настораживаются.
## р14: путевой камень сообщает слух о ближайшем логове (тип/направление).
func _share_waystone_rumor(pos: Vector2, by: String) -> void:
	var best_l = null
	var best_d: float = 1e12
	for l: Variant in lairs:
		if not is_instance_valid(l) or not ("alive" in l) or not bool(l.alive):
			continue
		var d: float = (l as Node2D).global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			best_l = l
	if best_l == null:
		return
	var dir_ru: String = "север"
	var dv: Vector2 = best_l.global_position - pos
	if absf(dv.x) >= absf(dv.y):
		dir_ru = "восток" if dv.x > 0.0 else "запад"
	else:
		dir_ru = "юг" if dv.y > 0.0 else "север"
	var kind_ru: String = "логово"
	if "poi_type" in best_l:
		kind_ru = str(best_l.poi_type)
	var dist_m: int = int(best_d / 32.0)
	inc_stat("rumor_heard")
	record_world_event("rumor_heard", {"kind": "waystone", "by": by, "lair_dist_cells": dist_m, "dir": dir_ru, "x": pos.x, "y": pos.y})
	_show_note("Слух у камня: %s — %s, ~%d клеток" % [kind_ru, dir_ru, dist_m])

func _spread_rumor(reason: String, origin_id: int, pos: Vector2) -> void:
	var vs: Array = _alive_villages_list()
	if vs.is_empty():
		return
	var targets: Array = []
	var best_d: Array = []
	for v: Variant in vs:
		if not is_instance_valid(v):
			continue
		if "village_id" in v and int(v.village_id) == origin_id:
			continue
		var d: float = (v as Node2D).global_position.distance_to(pos)
		if d > 1600.0:
			continue
		best_d.append(d)
		targets.append(v)
	if targets.is_empty():
		return
	# ближайшие 2 деревни
	var order: Array = range(targets.size())
	order.sort_custom(func(a, b): return best_d[int(a)] < best_d[int(b)])
	var spread: int = 0
	for oi in order:
		if spread >= 2:
			break
		var tv = targets[int(oi)]
		if tv.has_method("hear_rumor"):
			tv.hear_rumor(30.0)
			spread += 1
	if spread > 0:
		inc_stat("rumor_spread")
		record_world_event("rumor_spread", {"reason": reason, "origin_village": origin_id, "spread": spread, "x": pos.x, "y": pos.y})

func _spawn_biome_resources() -> void:
	if map == null: return
	var rng := RandomNumberGenerator.new()
	rng.seed = map.map_seed + 9090
	var res_n: int = mini(12, int(round(2.0 * _world_scale())))
	# Грибы в тёмном лесу (еда)
	for _i in range(res_n):
		var p := map.get_random_walkable_in_biome(rng, "dark_forest")
		if p != Vector2.ZERO:
			var s := Stimulus.new()
			s.stimulus_type = Stimulus.StimulusType.FOOD
			s.global_position = p
			s.lifetime = -1.0
			s.radius = 240.0
			s.amount = 1
			s.is_loot = true
			s.food_kind = "wild"
			s.source_type = "mushroom"
			s.world = self
			s.name = "ResFood_%d" % _stim_id_seq; _stim_id_seq += 1
			add_child(s); stimuli.append(s)
	# Травы в топи (еда/лечебный бонус)
	for _i in range(res_n):
		var p := map.get_random_walkable_in_biome(rng, "bog")
		if p != Vector2.ZERO:
			var s := Stimulus.new()
			s.stimulus_type = Stimulus.StimulusType.FOOD
			s.global_position = p
			s.lifetime = -1.0
			s.radius = 220.0
			s.amount = 1
			s.is_loot = true
			s.food_kind = "wild"
			s.source_type = "herb"
			s.world = self
			s.name = "ResHerb_%d" % _stim_id_seq; _stim_id_seq += 1
			add_child(s); stimuli.append(s)
	# Золотая жила в каменистом кряже
	for _i in range(res_n):
		var p := map.get_random_walkable_in_biome(rng, "rocky_ridge")
		if p != Vector2.ZERO:
			_spawn_gold_stash(p, 10)
	# Брошенная телега на дороге (золото + камни)
	for _i in range(1):
		var p := map.get_random_walkable_in_biome(rng, "old_road")
		if p != Vector2.ZERO:
			_spawn_gold_stash(p, 8)
			var st := Stimulus.new()
			st.stimulus_type = Stimulus.StimulusType.STONE
			st.global_position = p + Vector2(10, 6)
			st.lifetime = -1.0
			st.amount = 1
			st.name = "ResStone_%d" % _stim_id_seq; _stim_id_seq += 1
			add_child(st); stimuli.append(st)

func _spawn_biome_inhabitants() -> void:
	if map == null: return
	var rng := RandomNumberGenerator.new()
	rng.seed = map.map_seed + 7777
	var inh_n: int = mini(12, int(round(2.0 * _world_scale())))
	# wild boars in meadow
	for _i in range(inh_n):
		var p := map.get_random_walkable_in_biome(rng, "meadow")
		if p != Vector2.ZERO and p.distance_to(king.global_position) > 180.0:
			_spawn_enemy_home(Enemy.EnemyType.WILD_BOAR, p, p, [])
	# forest spiders in dark forest
	for _i in range(inh_n + 1):
		var p := map.get_random_walkable_in_biome(rng, "dark_forest")
		if p != Vector2.ZERO and p.distance_to(king.global_position) > 180.0:
			_spawn_enemy_home(Enemy.EnemyType.FOREST_SPIDER, p, p, [])
	# road raiders on old road
	for _i in range(inh_n):
		var p := map.get_random_walkable_in_biome(rng, "old_road")
		if p != Vector2.ZERO and p.distance_to(king.global_position) > 220.0:
			_spawn_enemy_home(Enemy.EnemyType.ROAD_RAIDER, p, p, [])
	# rocky ridge brute
	var pbr := map.get_random_walkable_in_biome(rng, "rocky_ridge")
	if pbr != Vector2.ZERO and pbr.distance_to(king.global_position) > 220.0:
		_spawn_enemy_home(Enemy.EnemyType.BRUTE, pbr, pbr, [])
	# P0/P1 этап A: новые T1–T2 монстры в биом-населении (без волн).
	for _i in range(2):
		var ph := map.get_random_walkable_in_biome(rng, "meadow")
		if ph != Vector2.ZERO and ph.distance_to(king.global_position) > 180.0:
			_spawn_enemy_home(Enemy.EnemyType.FIELD_HARRIER, ph, ph, [])
	for _i in range(2):
		var pm := map.get_random_walkable_in_biome(rng, "dark_forest")
		if pm != Vector2.ZERO and pm.distance_to(king.global_position) > 200.0:
			_spawn_enemy_home(Enemy.EnemyType.MUSHROOM_SPROUT, pm, pm, [], true)
	for _i in range(1):
		var ps := map.get_random_walkable_in_biome(rng, "meadow")
		if ps != Vector2.ZERO and ps.distance_to(king.global_position) > 220.0:
			_spawn_enemy_home(Enemy.EnemyType.WANDERING_SCARECROW, ps, ps, [])
	var pst := map.get_random_walkable_in_biome(rng, "meadow")
	if pst != Vector2.ZERO and pst.distance_to(king.global_position) > 240.0:
		_spawn_enemy_home(Enemy.EnemyType.STRAW_GOLEM, pst, pst, [])

func _record_map_report() -> void:
	if map == null or not map.has_method("get_generation_report"):
		return
	var rep: Dictionary = map.get_generation_report()
	record_world_event("map_generated", rep)
	if _logs_enabled():
		_log("MAP seed=%d mode=%s route=%d wall=%.2f repairs=%d obj=%d val=%s" % [int(map.map_seed), str(rep.get("mode", "")), int(rep.get("route_cells", 0)), float(rep.get("wall_ratio", 0.0)), int(rep.get("repairs", 0)), int(rep.get("biome_object_count", 0)), str(rep.get("validation", {}))])


func _world_scale() -> float:
	if map == null:
		return 1.0
	return maxf(maxf(1.0, float(map.map_width) / 64.0), float(map.map_height) / 48.0)

func global_auto_enemy_cap() -> int:
	# P0/P1: кап растёт с давлением (до +64) и площадью карты; потолок 200.
	var from_pressure: int = mini(64, world_pressure_level)
	var from_map: int = int(round((_world_scale() - 1.0) * 32.0))
	var cap: int = BASE_GLOBAL_AUTO_ENEMY_CAP + from_pressure + from_map
	if _world_scale() >= 1.5:
		cap = int(ceil(float(cap) * 1.25))
	return mini(200, cap)

func _can_auto_spawn_enemy(allow_reserve: bool = false) -> bool:
	var cap: int = global_auto_enemy_cap()
	if not allow_reserve:
		# P1: не-pressure спавны не занимают резерв под волны давления.
		cap = maxi(0, cap - PRESSURE_RESERVE_SLOTS)
	return get_enemies().size() < cap

func _update_lairs(delta: float) -> void:
	# Логова тикают 1 раз в секунду накопленным шагом (таймеры/социалка/вылазки),
	# уборка невалидных записей — на месте, без filter-аллокации каждый кадр.
	_update_lair_respawns(delta)
	_lair_tick_accum += delta
	var do_tick: bool = _lair_tick_accum >= 1.0
	var step: float = _lair_tick_accum if do_tick else 0.0
	if do_tick:
		_lair_tick_accum = 0.0
	var w: int = 0
	for i in range(lairs.size()):
		var l: Variant = lairs[i]
		if is_instance_valid(l):
			if w != i:
				lairs[w] = l
			w += 1
			if do_tick and l.has_method("tick"):
				l.tick(step)
	if w != lairs.size():
		lairs.resize(w)
		_invalidate_world_index()


func _update_lair_respawns(delta: float) -> void:
	if _lair_respawns.is_empty():
		return
	var i: int = _lair_respawns.size() - 1
	while i >= 0:
		var item: Dictionary = _lair_respawns[i]
		item["timer"] = float(item.get("timer", 0.0)) - delta
		if float(item["timer"]) <= 0.0:
			_lair_respawns.remove_at(i)
			_respawn_lair(item)
		i -= 1

func _respawn_lair(item: Dictionary) -> void:
	if map == null:
		return
	var old: Variant = item.get("old", null)
	if old != null and is_instance_valid(old):
		lairs.erase(old)
		(old as Node).queue_free()
	var pos: Vector2 = item.get("pos", Vector2.ZERO)
	if pos == Vector2.ZERO:
		return
	var kind: String = str(item.get("kind", "rat_nest"))
	var camp: Variant = item.get("campaign", null)
	if camp != null and ("alive" in camp):
		camp.alive = true
	var site_id: int = int(item.get("id", -1))
	_place_poi(kind, pos, site_id, camp)
	inc_stat("lair_respawned")
	record_world_event("lair_respawned", {"lair_id": site_id, "type": kind, "x": pos.x, "y": pos.y})

func _update_world_automation(delta: float) -> void:
	_pack_raid_cooldown = maxf(0.0, _pack_raid_cooldown - delta)
	_king_pressure_cd = maxf(0.0, _king_pressure_cd - delta)
	_king_defense_incident_cd = maxf(0.0, _king_defense_incident_cd - delta)
	_cascade_cd = maxf(0.0, _cascade_cd - delta)
	_update_king_pressure()
	_update_home_metrics(delta)
	# P0: автономный бесплатный PackRaid-штурм отключён (метод остаётся доступным для ручных/тестовых вызовов).
	if false and _pack_raid_cooldown <= 0.0 and int(sim_stats.get("pack_formed", 0)) >= 3 and int(sim_stats.get("attack_lair_started", 0)) == 0:
		_pack_raid_timer += delta
		if _pack_raid_timer >= 30.0:
			if spawn_pack_raid_target():
				_pack_raid_timer = 0.0
				_pack_raid_cooldown = 60.0
	else:
		_pack_raid_timer = 0.0


func _update_home_metrics(delta: float) -> void:
	_home_sample_timer -= delta
	if _home_sample_timer > 0.0:
		return
	_home_sample_timer = 5.0
	for g: Variant in get_goblins():
		if not is_instance_valid(g):
			continue
		var home: Vector2 = king.global_position if king != null and is_instance_valid(king) else g.global_position
		if g.has_method("_home_pos"):
			home = g._home_pos()
		var d: float = g.global_position.distance_to(home)
		var leash: float = 180.0
		if g.has_method("_personal_leash"):
			leash = g._personal_leash()
		inc_stat("dist_sample_total")
		if d <= 200.0:
			inc_stat("dist_le_200")
		if d > 500.0:
			inc_stat("dist_gt_500")
		if d <= leash:
			inc_stat("home_zone_samples")
		if d > leash * 1.8:
			inc_stat("far_zone_samples")


func note_king_defense_incident() -> void:
	if _king_defense_incident_cd > 0.0:
		return
	_king_defense_incident_cd = 5.0
	inc_stat("king_defense_incident")

func _update_king_pressure() -> void:
	if king == null or not is_instance_valid(king):
		return
	if not ("under_attack_timer" in king):
		return
	if float(king.under_attack_timer) > 5.0 and _king_pressure_cd <= 0.0:
		_king_pressure_cd = 10.0
		inc_stat("king_under_pressure")
		record_world_event("king_under_pressure", {"hp": king.hp, "x": king.global_position.x, "y": king.global_position.y})
		for g: Variant in get_goblins():
			if not is_instance_valid(g):
				continue
			if g.global_position.distance_to(king.global_position) <= 200.0 and ("king_loyalty_boost_timer" in g):
				g.king_loyalty_boost_timer = maxf(float(g.king_loyalty_boost_timer), 3.0)


func spawn_pack_raid_target() -> bool:
	if phase != GamePhase.PLAYING or lairs.is_empty():
		return false
	var origin: Vector2 = king.global_position if king != null and is_instance_valid(king) else Vector2.ZERO
	var best: Node = null
	var best_d: float = 1200.0
	for l: Variant in lairs:
		if not is_instance_valid(l) or not l.alive:
			continue
		var has_bounty: bool = false
		for s: Variant in stimuli:
			if not is_instance_valid(s) or ("taken" in s and s.taken):
				continue
			if not ("stimulus_type" in s) or int(s.stimulus_type) != int(Stimulus.StimulusType.BOUNTY):
				continue
			if ("target_lair" in s) and int(s.target_lair) == int(l.lair_id):
				has_bounty = true
				break
		if has_bounty:
			continue
		var d: float = origin.distance_to(l.global_position)
		if d < best_d:
			best_d = d
			best = l
	if best == null:
		return false
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = Stimulus.StimulusType.BOUNTY
	s.global_position = best.global_position + Vector2(0, -28)
	s.lifetime = 45.0
	s.set_meta("pack_raid", true)
	s.radius = 420.0
	s.reward_gold = 0
	s.reward_exp = 14
	s.power = 1.0
	s.target_lair = int(best.lair_id)
	s.world = self
	s.name = "PackRaid_%d" % _stim_id_seq
	_stim_id_seq += 1
	add_child(s)
	stimuli.append(s)
	inc_stat("pack_raid_started")
	record_world_event("pack_raid_target", {"lair_id": int(best.lair_id), "name": str(best.lair_name_ru), "x": best.global_position.x, "y": best.global_position.y})
	return true


func _check_enemy_death_cascade(etype: int, pos: Vector2) -> void:
	_recent_enemy_deaths.append({"type": etype, "pos": pos, "t": _world_time})
	_recent_enemy_deaths = _recent_enemy_deaths.filter(func(d): return _world_time - float(d.get("t", 0.0)) <= 30.0)
	if _cascade_cd > 0.0:
		return
	var near: Array = []
	for d: Variant in _recent_enemy_deaths:
		if int(d.get("type", -1)) == etype and pos.distance_to(d.get("pos", Vector2.ZERO)) <= 300.0:
			near.append(d)
	if near.size() < 4:
		return
	_cascade_cd = 5.0
	_recent_enemy_deaths = _recent_enemy_deaths.filter(func(d): return not near.has(d))
	var affected: int = 0
	for en: Variant in get_enemies():
		if not is_instance_valid(en):
			continue
		if not ("enemy_type" in en) or int(en.enemy_type) != etype:
			continue
		if en.global_position.distance_to(pos) > 300.0:
			continue
		if "state" in en and int(en.state) == Enemy.EnemyState.RETREAT:
			continue
		if ("lair" in en) and en.lair != null and is_instance_valid(en.lair) and en.lair.alive \
				and ("retreat_mode_cfg" in en) and str(en.retreat_mode_cfg) != "never":
			en._enter_state(Enemy.EnemyState.RETREAT)
		else:
			if "life_substate" in en:
				en.life_substate = "investigate"
			if "last_seen_pos" in en:
				en.last_seen_pos = pos
			en._enter_state(Enemy.EnemyState.ALERT)
			if "search_timer" in en:
				en.search_timer = 4.0
			if en.has_method("_go_to"):
				en._go_to(pos)
		affected += 1
	inc_stat("enemy_cascade_retreat")
	record_world_event("enemy_cascade_retreat", {"type": etype, "x": pos.x, "y": pos.y, "deaths": near.size(), "affected": affected})

func _spawn_pressure_wave() -> void:
	# P1: волна давления — единый кластер-перехватчик, идущий к королю, а не одиночки-домоседы.
	if not _can_auto_spawn_enemy(true):
		inc_stat("global_cap_blocked")
		record_world_event("global_cap_blocked", {"enemies": get_enemies().size(), "cap": global_auto_enemy_cap(), "source": "pressure"})
		return
	var pressure_lvl: int = int(world_pressure_level)
	var n: int = 5 + mini(pressure_lvl, 4) + mini(6, int(maxi(0, pressure_lvl - 6) / 2))
	var anchor: Vector2 = _find_pressure_spawn_pos()
	if anchor == Vector2.ZERO:
		record_world_event("pressure_wave_spawned", {"level": world_pressure_level, "count": 0, "reason": "no_spawn_pos"})
		return
	var spawn_dist: float = anchor.distance_to(king.global_position) if king != null and is_instance_valid(king) else 0.0
	var biome: String = map.get_biome_at_world(anchor) if map != null and map.has_method("get_biome_at_world") else "meadow"
	# B2: tier-gated пулы из data/bestiary/pools.json (валидация + fallback).
	if not _wave_pools_checked:
		_wave_pools_checked = true
		var loaded: Dictionary = WavePools.load_pools()
		_wave_pools_ok = bool(loaded.get("ok", false))
		if _wave_pools_ok:
			_wave_pools_data = loaded
			_wave_pools_rules = loaded.get("rules", {})
		else:
			_wave_pools_data = {}
			_wave_pools_rules = WavePools.DEFAULT_RULES.duplicate(true)
			inc_stat("pool_fallback")
			record_world_event("pool_fallback", {"reason": "validation_failed", "errors": loaded.get("errors", [])})
	var win: Dictionary = WavePools.pick_window(_wave_pools_data, biome, int(world_pressure_level)) if _wave_pools_ok else {}
	if win.is_empty():
		win = WavePools.fallback_window(biome)
	var pool_names: Array = win.get("types", [])
	if pressure_lvl >= 14 and pool_names.size() > 1:
		# С P>=14 убираем T1–T2 из старших окон пулов (если остаются старшие типы).
		var filtered_pool: Array = []
		for nm_v: Variant in pool_names:
			var fi: int = EnemyCatalog.enum_index(str(nm_v))
			if fi >= 0 and int(EnemyCatalog.def_for(fi).get("tier", 1)) > 2:
				filtered_pool.append(nm_v)
		if not filtered_pool.is_empty():
			pool_names = filtered_pool
	var pool_slots: Dictionary = {"ranged": 0, "heavy": 0, "controller": 0}
	var non_rat_needed: int = int(ceil(float(n) * 0.5))
	var hunter_cap: int = clampi(int(ceil(float(n) * 1.0)), 1, 14)
	var start_lv: int = clampi(1 + int(pressure_lvl / 2), 1, 12)
	var never_names: Array = _wave_pools_rules.get("never_in_waves", [])
	var pool_has_ranged: bool = false
	for nm_v: Variant in pool_names:
		var nm_s: String = str(nm_v)
		if never_names.has(nm_s):
			continue
		var nm_i: int = EnemyCatalog.enum_index(nm_s)
		if nm_i >= 0 and EnemyCatalog.is_ranged_type(nm_i):
			pool_has_ranged = true
			break
	var forced_ranged: int = 0
	if pool_has_ranged and pressure_lvl >= 6:
		forced_ranged = 2 if pressure_lvl >= 12 else 1
	forced_ranged = mini(forced_ranged, n)
	var forced_heavy: bool = pressure_lvl >= 16 and not (win.get("heavy", []) as Array).is_empty()
	var spawned_meta: Array = []
	var biome_counts: Dictionary = {}
	var hunters_assigned: int = 0
	for i in n:
		if not _can_auto_spawn_enemy(true):
			inc_stat("global_cap_blocked")
			record_world_event("global_cap_blocked", {"enemies": get_enemies().size(), "cap": global_auto_enemy_cap(), "source": "pressure"})
			break
		var want_hunter: bool = hunters_assigned < hunter_cap
		var t: Enemy.EnemyType = Enemy.EnemyType.RAT
		# B2: состав волны — из окна пула биома/давления.
		# С P>=10 убираем RAT-хвост; гарантируем ranged (1-2) и heavy (P>=16).
		var pick_name: String = ""
		if int(pool_slots.get("ranged", 0)) < forced_ranged:
			pick_name = WavePools.pick_type(pool_names, win, _wave_pools_rules, pool_slots, "ranged")
		if pick_name == "" and forced_heavy and int(pool_slots.get("heavy", 0)) == 0:
			pick_name = WavePools.pick_type(pool_names, win, _wave_pools_rules, pool_slots, "heavy")
			forced_heavy = false
		if pick_name == "":
			if pressure_lvl >= 10 or i < non_rat_needed or randf() < 0.55:
				pick_name = WavePools.pick_type(pool_names, win, _wave_pools_rules, pool_slots)
		var pick_idx: int = EnemyCatalog.enum_index(pick_name) if pick_name != "" else -1
		if pick_idx >= 0:
			t = Enemy.EnemyType.values()[pick_idx]
		var is_hunter: bool = want_hunter and t != Enemy.EnemyType.BRUTE
		var p: Vector2 = anchor
		for _try in range(6):
			var ang: float = randf() * TAU
			var r: float = randf_range(12.0, 54.0)
			var cand: Vector2 = _snap_world_pos(anchor + Vector2(cos(ang), sin(ang)) * r)
			if cand != Vector2.ZERO and (map == null or map.is_walkable(map.world_to_grid(cand))):
				p = cand
				break
		var e: Enemy = _spawn_enemy(t, p)
		if e == null:
			continue
		e.role = "raider"
		e.hunts_king = is_hunter
		if is_hunter:
			hunters_assigned += 1
		e.leash_radius = 1200.0
		e.retreat_hp_ratio = 0.15
		if start_lv > 1:
			e.level = mini(start_lv, maxi(1, e.level_cap))
			e._recalc_stats()
			e.hp = e.max_hp
		if king != null and is_instance_valid(king):
			e._target = king
			e.last_seen_pos = king.global_position
			e._target_memory_timer = 8.0
		e._enter_state(Enemy.EnemyState.ALERT)
		e.search_timer = 10.0
		e._counted_engage = false
		inc_stat("pressure_wave_enemies")
		biome_counts[biome] = int(biome_counts.get(biome, 0)) + 1
		spawned_meta.append({"type": str(Enemy.EnemyType.keys()[int(t)]), "biome": biome, "x": p.x, "y": p.y, "level": start_lv, "actual_level": int(e.level), "hunter": is_hunter})
	record_world_event("pressure_wave_spawned", {"level": world_pressure_level, "count": spawned_meta.size(), "biomes": biome_counts, "spawned": spawned_meta, "anchor_x": anchor.x, "anchor_y": anchor.y, "hunters": hunters_assigned, "ranged": int(pool_slots.get("ranged", 0)), "level_cap": int(EnemySpawner.wave_level_cap(int(world_pressure_level))), "wave_size_requested": n, "spawn_dist": snappedf(spawn_dist, 1.0), "fallback": spawn_dist < PRESSURE_SPAWN_MIN_KING_DIST})
	if not spawned_meta.is_empty():
		notify_threat_near(anchor, PRESSURE_SPAWN_NOTIFY_RADIUS, null, 0.3)

func _find_pressure_spawn_pos() -> Vector2:
	if king == null or not is_instance_valid(king) or map == null:
		return Vector2.ZERO
	var king_pos: Vector2 = king.global_position
	var fwd: Vector2 = Vector2.ZERO
	if king.has_target:
		var dt: Vector2 = king.target_position - king_pos
		if dt.length() > 8.0:
			fwd = dt.normalized()
	if fwd == Vector2.ZERO and map != null and "finish_cell" in map:
		var fp: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
		var df: Vector2 = fp - king_pos
		if df.length() > 8.0:
			fwd = df.normalized()
	var best_fallback: Vector2 = Vector2.ZERO
	var best_fallback_score: float = 1e9
	for _i in 24:
		var ang: float = randf() * TAU
		if fwd != Vector2.ZERO and randf() < 0.85:
			ang = fwd.angle() + randf_range(-0.9, 0.9)
		var dist: float = randf_range(PRESSURE_SPAWN_DIST_MIN, PRESSURE_SPAWN_DIST_MAX)
		var p: Vector2 = king_pos + Vector2(cos(ang), sin(ang)) * dist
		var cell: Vector2i = map.world_to_grid(p)
		cell = map.find_nearest_walkable(cell)
		if cell.x < 0:
			continue
		var wp: Vector2 = map.grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
		var d_king: float = wp.distance_to(king_pos)
		# Запасная точка: проходимая клетка рядом с желаемой дистанцией, даже если
		# проверка пути/минимальной дистанции не прошла (нужна и на малых фикстурах).
		var fb_score: float = absf(d_king - PRESSURE_SPAWN_DIST_FALLBACK)
		if fb_score < best_fallback_score:
			best_fallback_score = fb_score
			best_fallback = wp
		if d_king < PRESSURE_SPAWN_MIN_KING_DIST:
			continue
		var path: PackedVector2Array = map.get_path_world(wp, king_pos)
		if path.is_empty():
			continue
		if path[path.size() - 1].distance_to(king_pos) > float(tile_size) * 1.6:
			continue
		# Не берём точку, куда путь идёт огромным крюком.
		var path_len: float = 0.0
		for pi in range(1, path.size()):
			path_len += path[pi - 1].distance_to(path[pi])
		if path_len > maxf(d_king * 2.4, d_king + 400.0):
			continue
		return wp
	return best_fallback

func _show_note(msg: String) -> void:
	if hud != null:
		hud.add_event(msg)
	if _logs_enabled():
		_log("NOTE: " + msg)

func _cleanup_arrays() -> void:
	stimuli = stimuli.filter(func(s): return is_instance_valid(s))
	_reset_stimulus_index()
	goblins = goblins.filter(func(g): return is_instance_valid(g))
	enemies = enemies.filter(func(e): return is_instance_valid(e))
	lairs = lairs.filter(func(l): return is_instance_valid(l) and not l.is_queued_for_deletion())
	villages = villages.filter(func(v): return is_instance_valid(v) and not v.is_queued_for_deletion())
	_invalidate_world_index()

## Горизонт 2: контекст гибели короля (schema=2, аддитивно) — для H2/баланс-анализа.
func _record_king_death_context() -> void:
	if _king_death_logged or king == null or not is_instance_valid(king):
		return
	_king_death_logged = true
	var kp: Vector2 = king.global_position
	var killer: Variant = king.last_attacker if ("last_attacker" in king) else null
	var killer_type: String = ""
	var killer_level: int = 0
	if killer != null and is_instance_valid(killer):
		if "enemy_type" in killer:
			killer_type = str(killer.enemy_type)
		elif "role_key" in killer:
			killer_type = str(killer.role_key)
		if "level" in killer:
			killer_level = int(killer.level)
	var nearest_ally: float = -1.0
	for g: Variant in get_goblins():
		if not is_instance_valid(g) or not (g is Node2D):
			continue
		if ("alive" in g) and not bool(g.alive):
			continue
		var d: float = (g as Node2D).global_position.distance_to(kp)
		if nearest_ally < 0.0 or d < nearest_ally:
			nearest_ally = d
	var enemies_200: int = 0
	for e: Variant in get_enemies():
		if is_instance_valid(e) and (not ("alive" in e) or bool(e.alive)) and (e is Node2D) and (e as Node2D).global_position.distance_to(kp) <= 200.0:
			enemies_200 += 1
	var guardian_alive: bool = guardian != null and is_instance_valid(guardian) and (not ("alive" in guardian) or bool(guardian.alive))
	record_world_event("king_death_context", {
		"killer_type": killer_type, "killer_level": killer_level,
		"king_hp": int(king.hp), "nearest_ally_dist": snappedf(nearest_ally, 1.0),
		"guardian_alive": guardian_alive, "pressure": int(world_pressure_level),
		"enemies_in_200": enemies_200, "anger": human_anger,
	})

func _check_win_lose(delta: float = 0.0) -> void:
	if phase != GamePhase.PLAYING:
		return
	if mission != null:
		var won := king.hp > 0 and mission.tick(self, delta)
		if not won and king.hp > 0:
			return
		phase = GamePhase.WON if won else GamePhase.LOST
		disarm_action()
		last_win_reason = "mission" if won else ""
		last_lose_reason = "" if won else "king_dead"
		if expedition != null and won:
			last_win_reason = "expedition_" + str(expedition.mode)
		if not won:
			_record_king_death_context()
		record_world_event("win_reason" if won else "lose_reason", {"reason": last_win_reason if won else last_lose_reason, "t": _world_time, "king_hp": king.hp})
		_finalize_live_run("win" if won else "loss")
		process_mode = Node.PROCESS_MODE_DISABLED
		mission.result.won = won
		if won:
			_capture_campaign_leaders()
			mission.capture(self)
			mission.result.gold = gold
			mission.result.leaders = campaign_leaders
		mission_finished.emit(mission.result)
		return
	if expedition != null:
		if expedition.is_won():
			last_win_reason = "expedition_" + str(expedition.mode)
			record_world_event("win_reason", {"reason": last_win_reason, "t": _world_time})
			phase = GamePhase.WON
			disarm_action()
			if _logs_enabled():
				_log("WIN " + last_win_reason)
			_show_status("*** ПОБЕДА: поход завершён! ***\nR — новая карта")
			_finalize_live_run("win")
			return
		if king.hp <= 0:
			phase = GamePhase.LOST
			disarm_action()
			last_lose_reason = "king_dead"
			_record_king_death_context()
			record_world_event("lose_reason", {"reason": last_lose_reason, "t": _world_time})
			if _logs_enabled():
				_log("LOSE")
			_show_status("*** ПОРАЖЕНИЕ: короля потеряли! ***\nR — новая карта")
			_finalize_live_run("loss")
		return
	var finish_world: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(tile_size/2.0, tile_size/2.0)
	if king.global_position.distance_to(finish_world) < tile_size * 1.2:
		phase = GamePhase.WON
		disarm_action()
		last_win_reason = "finish"
		record_world_event("win_reason", {"reason": last_win_reason, "t": _world_time})
		if _logs_enabled():
			_log("WIN")
		_show_status("*** ПОБЕДА: короля донесли! ***\nR — новая карта")
		_finalize_live_run("win")
		return
	if king.hp <= 0:
		phase = GamePhase.LOST
		disarm_action()
		last_lose_reason = "king_dead"
		_record_king_death_context()
		record_world_event("lose_reason", {"reason": last_lose_reason, "t": _world_time})
		if _logs_enabled():
			_log("LOSE")
		_show_status("*** ПОРАЖЕНИЕ: короля потеряли! ***\nR — новая карта")
		_finalize_live_run("loss")

func _show_status(text: String) -> void:
	if hud != null:
		hud.show_status(text)

func is_sim_active() -> bool:
	return phase == GamePhase.PLAYING and not paused

func is_command_allowed() -> bool:
	# Игрок может пользоваться меню/наградами/улучшениями, пока идёт игра (в т.ч. на паузе).
	return phase == GamePhase.PLAYING

func _toggle_pause() -> void:
	if phase != GamePhase.PLAYING:
		return
	paused = not paused
	if hud != null and hud.has_method("set_pause_active"):
		hud.set_pause_active(paused)
	if _logs_enabled():
		_log("PAUSE %s" % ("ON" if paused else "OFF"))
	if not paused:
		_refresh_hud()
		_update_goblin_info()

func _handle_camera_pan(delta: float) -> void:
	if input_controller != null:
		input_controller.handle_camera_pan(delta)

# --- API for goblins/enemies ---
const STIMULUS_TYPES := {
	"gold": Stimulus.StimulusType.GOLD,
	"food": Stimulus.StimulusType.FOOD,
	"drum": Stimulus.StimulusType.DRUM,
	"whip": Stimulus.StimulusType.WHIP,
	"collection_flag": Stimulus.StimulusType.WHIP,
	"flag": Stimulus.StimulusType.FLAG,
	"bounty": Stimulus.StimulusType.BOUNTY,
	"explore": Stimulus.StimulusType.EXPLORE,
	"stone": Stimulus.StimulusType.STONE,
	"village_raid": Stimulus.StimulusType.VILLAGE_RAID,
}

func _reset_stimulus_index() -> void:
	_stimuli_by_type.clear()
	_indexed_stimuli = 0

func get_stimuli(kind: String) -> Array:
	# Между очистками стимулы только добавляются, тип задаётся до добавления.
	# Отмеченные taken и удалённые узлы отбрасываем при каждом запросе.
	for i in range(_indexed_stimuli, stimuli.size()):
		var s = stimuli[i]
		if is_instance_valid(s):
			_stimuli_by_type.get_or_add(s.stimulus_type, []).append(s)
	_indexed_stimuli = stimuli.size()
	var out: Array = []
	for s: Variant in _stimuli_by_type.get(STIMULUS_TYPES.get(kind, -1), []):
		if is_instance_valid(s) and not ("taken" in s and s.taken):
			out.append(s)
	return out

func get_goblins() -> Array:
	if not is_inside_tree():
		return goblins.filter(func(g): return is_instance_valid(g) and (not ("alive" in g) or g.alive))
	return _world_index.goblins(goblins, enemies, lairs, villages)

func get_enemies() -> Array:
	if not is_inside_tree():
		return enemies.filter(func(e): return is_instance_valid(e) and (not ("alive" in e) or e.alive))
	return _world_index.enemies(goblins, enemies, lairs, villages)


func request_enemy_think() -> bool:
	if _enemy_think_budget > 0:
		_enemy_think_budget -= 1
		return true
	inc_stat("enemy_think_deferred")
	return false


func record_noise(pos: Vector2, radius: float, source: String = "") -> void:
	_noises.append({"pos": pos, "radius": radius, "t": _world_time, "source": source})
	if _noises.size() > 120:
		_noises = _noises.slice(_noises.size() - 120, _noises.size())


func get_recent_noise(pos: Vector2, max_dist: float = 220.0, max_age: float = 6.0) -> Vector2:
	var best: Vector2 = Vector2.ZERO
	var best_t: float = -1.0
	for n: Variant in _noises:
		if not (n is Dictionary):
			continue
		var age: float = _world_time - float(n.get("t", 0.0))
		if age < 0.0 or age > max_age:
			continue
		var np: Vector2 = n.get("pos", Vector2.ZERO)
		var r: float = minf(max_dist, float(n.get("radius", max_dist)))
		if pos.distance_to(np) <= r and float(n.get("t", 0.0)) > best_t:
			best_t = float(n.get("t", 0.0))
			best = np
	return best


func _mark_hostile_cache_dirty() -> void:
	_hostile_cache_dirty = true

func _remove_hostile(unit: Node) -> void:
	_hostile_cache.erase(unit)
	_mark_hostile_cache_dirty()

# После спавнов мира и до обработки дочерних юнитов. Внеплановое обновление
# не сдвигает периодическую проверку статуса нейтральных целей.
func _update_hostile_cache(delta: float) -> void:
	_hostile_cache_timer -= delta
	if _hostile_cache_timer <= 0.000001:
		_hostile_cache_timer = HOSTILE_CACHE_INTERVAL
		_hostile_cache_dirty = true
	if _hostile_cache_dirty:
		_rebuild_hostile_cache()
		_hostile_cache_dirty = false

## Общий кэш враждебных целей для гоблинов (монстры + люди-комбатанты).
## Возвращает внутренний массив только для чтения; вызывающий не должен его менять.
func get_hostile_targets_cached() -> Array:
	return _hostile_cache

func _rebuild_hostile_cache() -> void:
	_hostile_cache.clear()
	for e: Variant in get_enemies():
		if not is_instance_valid(e) or (("alive" in e) and not bool(e.alive)):
			continue
		# Нейтральные звери не должны провоцировать глобальную защиту короля.
		if ("neutral" in e) and bool(e.neutral) and not (("provoked" in e) and bool(e.provoked)):
			continue
		# р15 (горизонт1): спящие/домашние/страж-враги не «угроза рядом», пока не спровоцированы.
		if "state" in e:
			var st: int = int(e.state)
			var active_exc: bool = ("provoked" in e and bool(e.provoked)) or ("hunts_king" in e and bool(e.hunts_king))
			if st in [0, 1, 2, 4, 9] and not active_exc:  # HOME_IDLE/WANDER_HOME/SLEEP/GUARD/RETREAT
				inc_stat("threat_filtered_passive")
				continue
		_hostile_cache.append(e)
	for h: Variant in get_human_combatants():
		if is_instance_valid(h) and (not ("alive" in h) or bool(h.alive)):
			_hostile_cache.append(h)

func _update_enemy_grid_cache() -> void:
	_enemy_grid_cache.clear()
	if map == null:
		return
	for e: Variant in get_enemies():
		if not is_instance_valid(e):
			continue
		var cell: Vector2i = map.world_to_grid(e.global_position)
		if not _enemy_grid_cache.has(cell):
			_enemy_grid_cache[cell] = []
		_enemy_grid_cache[cell].append(e)


func find_threats(pos: Vector2, radius: float = 320.0, hostile_only: bool = true) -> Array:
	# Единый слой «кто угрожает рядом»: враги из сетки + люди-комбатанты.
	var out: Array = []
	for e: Variant in get_enemies_near(pos, radius):
		if not is_instance_valid(e):
			continue
		if (("alive" in e) and not bool(e.alive)):
			continue
		if hostile_only and ("neutral" in e) and bool(e.neutral) and not (("provoked" in e) and bool(e.provoked)):
			continue
		out.append(e)
	for h: Variant in get_human_combatants():
		if not is_instance_valid(h) or (("alive" in h) and not bool(h.alive)):
			continue
		if h is Node2D and pos.distance_to((h as Node2D).global_position) <= radius:
			out.append(h)
	return out

func find_threat(pos: Vector2, radius: float = 320.0, hostile_only: bool = true) -> Dictionary:
	var best: Node2D = null
	var best_d: float = 1e12
	var count: int = 0
	for e: Variant in find_threats(pos, radius, hostile_only):
		if not (e is Node2D):
			continue
		count += 1
		var d: float = pos.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = e as Node2D
	return {"target": best, "distance": best_d if best != null else -1.0, "count": count}

func notify_threat_near(center: Vector2, radius: float = 520.0, attacker: Node = null, strength: float = 0.6) -> int:
	# Событие «увидел угрозу»: будит ближайших гоблинов (fear + немедленный пересмотр намерения).
	var notified: int = 0
	for g: Variant in get_goblins():
		if not is_instance_valid(g) or not (g is Node2D):
			continue
		if (("alive" in g) and not bool(g.alive)):
			continue
		if center.distance_to((g as Node2D).global_position) > radius:
			continue
		if g.has_method("notify_threat_seen") and bool(g.notify_threat_seen(attacker, center, strength)):
			notified += 1
	if notified > 0:
		inc_stat("threat_notified", notified)
	return notified

var _last_king_threat_notify_t: float = -999.0

func on_king_attacked(attacker: Node = null) -> int:
	# Вызывается из KingStretcher.take_damage: троттлим 0.35 с, чтобы не спамить каждый удар.
	if king == null or not is_instance_valid(king):
		return 0
	if _world_time - _last_king_threat_notify_t < 0.35:
		return 0
	_last_king_threat_notify_t = _world_time
	return notify_threat_near(king.global_position, 560.0, attacker, 0.6)

func get_enemies_near(pos: Vector2, radius: float = 220.0) -> Array:
	if map == null:
		return get_enemies()
	if _enemy_grid_cache.is_empty():
		_update_enemy_grid_cache()
	var out: Array = []
	var cell_r: int = int(ceil(radius / float(maxi(1, tile_size)))) + 1
	var c0: Vector2i = map.world_to_grid(pos)
	for dy in range(-cell_r, cell_r + 1):
		for dx in range(-cell_r, cell_r + 1):
			var key: Vector2i = Vector2i(c0.x + dx, c0.y + dy)
			if not _enemy_grid_cache.has(key):
				continue
			for e: Variant in _enemy_grid_cache[key]:
				if is_instance_valid(e) and e.global_position.distance_to(pos) <= radius:
					out.append(e)
	return out

func add_gold(amount: int) -> void:
	var final_amount: int = amount
	if has_king_upgrade("royal_coin_purse"):
		final_amount = int(ceil(float(amount) * 1.2))
	economy.earn(final_amount)
	if final_amount > 0:
		inc_stat("gold_flow_income", final_amount)


func add_shop_tax(amount: int) -> int:
	# Налог с покупок гоблинов в казну: без множителя «Королевского кошеля».
	var gain: int = maxi(0, amount)
	if gain > 0:
		economy.earn(gain)
		inc_stat("shop_tax_gold", gain)
		inc_stat("shop_tax_count")
	return gain

func on_goblin_died(g: Node, attacker: Node = null) -> void:
	sim_stats["goblin_died"] = int(sim_stats.get("goblin_died",0)) + 1
	# Смерти по характеру (дополнение Этапа0): срез для A/B этапа3.
	if g != null and is_instance_valid(g) and ("personality" in g):
		var d_p: String = str(g.personality)
		if d_p in DRIVE_PERSONALITIES:
			sim_stats["goblin_died_%s" % [d_p]] = int(sim_stats.get("goblin_died_%s" % [d_p], 0)) + 1
	if g != null and is_instance_valid(g):
		record_noise(g.global_position, 300.0, "goblin_death")
	# Убивший гоблина монстр получает опыт (долгий прогон: монстры тоже качаются)
	if attacker != null and is_instance_valid(attacker) and attacker.has_method("gain_exp"):
		var g_level: int = int(g.level) if "level" in g else 1
		attacker.gain_exp(12 + g_level * 3)
		# Клад логова растёт, когда его монстры убивают гоблинов рядом
		if "lair_id" in attacker and int(attacker.lair_id) >= 0:
			for l: Variant in lairs:
				if is_instance_valid(l) and int(l.lair_id) == int(attacker.lair_id) and l.alive and l.has_method("add_treasure"):
					l.add_treasure(5)
					break
	if g != null and is_instance_valid(g) and g.has_method("make_snapshot"):
		var snap: Dictionary = g.make_snapshot()
		fallen_goblins.append(snap)
		record_world_event("goblin_fallen", {"name": str(snap.get("name", "")), "type": int(snap.get("type", 0)), "level": int(snap.get("level", 1)), "talents": (snap.get("talents", []) as Array).size(), "personal_gold": int(snap.get("personal_gold", 0)), "is_leader": bool(snap.get("is_leader", false)), "revive_cost": revive_cost_for(snap)})
		_refresh_revive_ui()
		# Групповой откат: 2+ смерти за 6 с — будим/подбадриваем окружение короля
		# (fear/rethink через notify_threat_near + loyalty-буст), баланс врагов не меняется.
		_recent_goblin_falls.append(_world_time)
		while not _recent_goblin_falls.is_empty() and float(_recent_goblin_falls[0]) < _world_time - 6.0:
			_recent_goblin_falls.pop_front()
		if _recent_goblin_falls.size() >= 2 and _world_time >= _goblin_fall_cluster_cd:
			_goblin_fall_cluster_cd = _world_time + 6.0
			record_world_event("goblin_fallen_cluster", {"count": _recent_goblin_falls.size(), "window": 6.0, "king_x": king.global_position.x if king != null and is_instance_valid(king) else 0.0, "king_y": king.global_position.y if king != null and is_instance_valid(king) else 0.0})
			if king != null and is_instance_valid(king):
				notify_threat_near(king.global_position, 560.0, attacker, 0.35)
				for g2: Variant in get_goblins():
					if is_instance_valid(g2) and ("king_loyalty_boost_timer" in g2) and g2.global_position.distance_to(king.global_position) <= 200.0:
						g2.king_loyalty_boost_timer = maxf(float(g2.king_loyalty_boost_timer), 3.0)
	if selected_goblin == g:
		selected_goblin = null
		if skill_tree_open and hud != null:
			hud.refresh_skill_tree_ui()
	goblins.erase(g)
	_invalidate_world_index()

## Награда за убийство босса-POI: растёт по тиру (T7..T10).
const BOSS_REWARD_BY_TIER := {
	7: {"gold": 150, "exp": 100},
	8: {"gold": 200, "exp": 130},
	9: {"gold": 260, "exp": 160},
	10: {"gold": 320, "exp": 200},
}

static func boss_kill_reward(enemy_type: int) -> Dictionary:
	if enemy_type < 0:
		return {}
	var def: Dictionary = EnemyCatalog.def_for(enemy_type)
	if not bool(def.get("is_boss", false)):
		return {}
	var tier: int = int(def.get("tier", 7))
	var row: Dictionary = BOSS_REWARD_BY_TIER.get(tier, {"gold": 120 + tier * 20, "exp": 80 + tier * 18})
	return {"gold": int(row.get("gold", 0)), "exp": int(row.get("exp", 0))}

func on_enemy_died(e: Node, killer: Node = null) -> void:
	sim_stats["enemy_died"] = int(sim_stats.get("enemy_died",0)) + 1
	if killer != null and is_instance_valid(killer) and ("is_watchtower" in killer) and bool(killer.is_watchtower):
		inc_stat("watchtower_kills")
		inc_stat("guardian_kills")
	var death_type: int = -1
	var death_pos: Vector2 = Vector2.ZERO
	if e != null and is_instance_valid(e):
		record_noise(e.global_position, 300.0, "enemy_death")
		if "enemy_type" in e:
			death_type = int(e.enemy_type)
			death_pos = e.global_position
	enemies.erase(e)
	_invalidate_world_index()
	_remove_hostile(e)
	if death_type >= 0:
		_check_enemy_death_cascade(death_type, death_pos)
	if e != null and is_instance_valid(e) and ("lair" in e) and e.lair != null and is_instance_valid(e.lair) and e.lair.has_method("on_enemy_unbind"):
		e.lair.on_enemy_unbind(e)
	# Крыса стоянки: анти-AFK — без золота, только 1 опыт убийце.
	if e != null and is_instance_valid(e) and ("is_camp_vermin" in e) and bool(e.is_camp_vermin):
		inc_stat("camp_vermin_killed")
		if killer != null and is_instance_valid(killer) and killer.has_method("gain_exp"):
			killer.gain_exp(1)
			if killer.has_method("spawn_float_text") == false and has_method("spawn_float_text"):
				spawn_float_text(e.global_position + Vector2(0, -18), "+1 опыт (лагерь)", Color(0.8, 0.9, 0.7))
		record_world_event("camp_vermin_killed", {"by": str(killer.goblin_name) if killer != null and is_instance_valid(killer) and ("goblin_name" in killer) else "", "camp_id": int(e.camp_id) if "camp_id" in e else -1})
		return
	# Drop gold from enemy (more dangerous / higher level = more)
	var drop_amount: int = 3
	if e != null and is_instance_valid(e):
		var lvl: int = e.level if "level" in e else 1
		var strv: int = e.strength if "strength" in e else 1
		drop_amount = 3 + lvl * 2 + strv
		if "enemy_type" in e:
			drop_amount += int(EnemyCatalog.def_for(int(e.enemy_type)).get("gold_bonus", 0))
		# P1: на большой карте (>=160×120) немного больше золота за убийство для найма/оживления.
		if _world_scale() >= 2.0:
			drop_amount = int(ceil(float(drop_amount) * 1.12))
		# Этап C: боссы-POI дают фиксированную награду (плейсхолдер до P15).
		var boss_reward: Dictionary = boss_kill_reward(death_type)
		if not boss_reward.is_empty():
			drop_amount += int(boss_reward.get("gold", 0))
			inc_stat("boss_poi_killed")
			record_world_event("boss_poi_killed", {
				"enemy": str(e.name), "enemy_type": death_type,
				"level": lvl, "gold": int(boss_reward.get("gold", 0)),
				"exp": int(boss_reward.get("exp", 0)),
				"x": e.global_position.x, "y": e.global_position.y,
			})
			# XP за босса делится между участниками боя; если участников нет — убийце.
			var boss_parts: Array = _enemy_participants(e, killer)
			if not boss_parts.is_empty():
				_split_reward(boss_parts, 0, int(boss_reward.get("exp", 0)), "boss")
			elif killer != null and is_instance_valid(killer) and killer.has_method("gain_exp"):
				killer.gain_exp(int(boss_reward.get("exp", 0)), "boss")
		# M1: мясо с убитых по таблице (пауки и крысы стоянки исключены; привязанные к логову — шанс ×0.6).
		_drop_meat_for_enemy(e)
		_spawn_gold_drop(e.global_position, drop_amount)
		if killer != null and is_instance_valid(killer):
			var killer_name: String = ""
			if "goblin_name" in killer:
				killer_name = str(killer.goblin_name)
			elif "villager_name_ru" in killer:
				killer_name = str(killer.villager_name_ru)
			else:
				killer_name = str(killer.name)
			var by_team: String = "other"
			if "goblin_name" in killer or (("is_watchtower" in killer) and bool(killer.is_watchtower)):
				by_team = "goblin"
			elif ("is_villager" in killer and bool(killer.is_villager)) or ("is_human_soldier" in killer and bool(killer.is_human_soldier)):
				by_team = "human"
			record_world_event("enemy_killed", {
				"by": killer_name, "by_id": str(killer.get_instance_id()), "by_team": by_team,
				"enemy": str(e.name), "enemy_type": death_type, "level": int(e.level) if "level" in e else 1,
				"lair_id": int(e.lair_id) if "lair_id" in e else -1,
				"drop_gold": drop_amount, "x": e.global_position.x, "y": e.global_position.y,
			})
		# Личная доля за убийство делится между всеми, кто участвовал в атаке.
		var parts: Array = _enemy_participants(e, killer)
		if not parts.is_empty():
			var kill_gold: int = maxi(1, int(ceil(float(drop_amount) * 0.35)))
			_split_reward(parts, kill_gold, 0, "kill")
			inc_stat("kill_gold_earned", kill_gold)
	# Attack bounty reward goes to killer
	_claim_kill_bounty_for_enemy(e, killer)
	# EXP is awarded to the killer only (handled in take_damage).

func _dedupe_goblins(src: Array) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for p: Variant in src:
		if not is_instance_valid(p) or not ("goblin_name" in p):
			continue
		if ("alive" in p) and not bool(p.alive):
			continue
		var pid: int = int(p.get_instance_id())
		if seen.has(pid):
			continue
		seen[pid] = true
		out.append(p)
	return out

func _split_reward(participants: Array, gold_total: int, exp_total: int, kind: String) -> Array:
	# Делит награду поровну между участниками (остаток — первым по списку).
	var ps: Array = _dedupe_goblins(participants)
	if ps.is_empty():
		return ps
	var n: int = ps.size()
	var g_base: int = int(gold_total) / n
	var g_rem: int = int(gold_total) % n
	var e_base: int = int(exp_total) / n
	var e_rem: int = int(exp_total) % n
	for i in range(n):
		var pg: int = g_base + (1 if i < g_rem else 0)
		var pe: int = e_base + (1 if i < e_rem else 0)
		if ps[i].has_method("receive_bounty_reward"):
			ps[i].receive_bounty_reward(pg, pe, kind)
	return ps

func split_reward_near(center: Vector2, radius: float, gold_total: int, exp_total: int, kind: String) -> int:
	# Флаг разведки: награда делится между всеми гоблинами в радиусе от флага.
	var parts: Array = []
	for g: Variant in get_goblins():
		if not is_instance_valid(g) or not ("goblin_name" in g):
			continue
		if ("alive" in g) and not bool(g.alive):
			continue
		if center.distance_to((g as Node2D).global_position) <= radius:
			parts.append(g)
	return _split_reward(parts, gold_total, exp_total, kind).size()

func _enemy_participants(e: Node, killer: Node = null) -> Array:
	var parts: Array = []
	if e != null and is_instance_valid(e) and e.has_method("get_attack_participants"):
		parts.append_array(e.get_attack_participants())
	if killer != null and is_instance_valid(killer):
		parts.append(killer)
	return _dedupe_goblins(parts)

func _lair_participants(lair: Node, attacker: Node = null) -> Array:
	var parts: Array = []
	if lair != null and is_instance_valid(lair) and ("attack_participants" in lair):
		for k: Variant in (lair.attack_participants as Dictionary).keys():
			var n: Variant = lair.attack_participants[k]
			if is_instance_valid(n):
				parts.append(n)
	if attacker != null and is_instance_valid(attacker):
		parts.append(attacker)
	return _dedupe_goblins(parts)

func _claim_kill_bounty_for_enemy(enemy: Node, killer: Node) -> void:
	if enemy == null:
		return
	for s: Variant in stimuli:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		if not ("stimulus_type" in s): continue
		if int(s.stimulus_type) != int(Stimulus.StimulusType.BOUNTY): continue
		if "target_lair" in s and int(s.target_lair) >= 0: continue
		if not ("target_enemy" in s): continue
		if s.target_enemy != enemy:
			continue
		# found bounty for this enemy
		var parts: Array = _enemy_participants(enemy, killer)
		if not parts.is_empty():
			var rg: int = int(s.reward_gold) if "reward_gold" in s else 0
			var re: int = int(s.reward_exp) if "reward_exp" in s else 0
			var taken_ok := true
			if s.has_method("take"):
				taken_ok = s.take()
			else:
				s.queue_free()
			if taken_ok:
				_split_reward(parts, rg, re, "kill")
				spawn_float_text((killer as Node2D).global_position + Vector2(0, -28) if killer != null and is_instance_valid(killer) else Vector2.ZERO, "+%d зол. +%d опыта" % [rg, re], Color(1.0,0.9,0.3))
				if _logs_enabled():
					_log("bounty_claimed killer=%s reward=%d exp=%d participants=%d" % [str(killer.goblin_name) if ("goblin_name" in killer) else str(killer), rg, re, parts.size()])
				inc_stat("reward_claimed")
				record_world_event("bounty_claimed", {"by": str(killer.goblin_name) if ("goblin_name" in killer) else str(killer), "by_id": str(killer.get_instance_id()) if killer is Object else "", "gold": rg, "exp": re, "participants": parts.size(), "enemy": str(enemy.name) if enemy != null and is_instance_valid(enemy) else "", "enemy_id": str(enemy.get_instance_id()) if enemy != null and is_instance_valid(enemy) else "", "stim_id": str(s.name)})
		else:
			if _logs_enabled():
				_log("bounty_unclaimed_no_killer enemy=%s (marker kept)" % str(enemy))
			# keep marker; player can cancel it manually
		return

func _spawn_gold_drop(pos: Vector2, amount: int) -> void:
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = Stimulus.StimulusType.GOLD
	s.global_position = pos
	s.amount = amount
	s.lifetime = -1.0
	s.radius = 220.0
	s.is_loot = true
	add_child(s)
	stimuli.append(s)


func _refresh_upgrades_ui() -> void:
	if hud != null:
		hud.refresh_upgrades_ui()

func _refresh_revive_ui() -> void:
	if hud != null:
		hud.refresh_revive_ui()

func _toggle_upgrades_panel() -> void:
	if not is_command_allowed():
		_show_note("Игра окончена (R — рестарт)")
		return
	if revive_open:
		_toggle_revive_panel()
	if skill_tree_open:
		skill_tree_open = false
		if hud != null:
			hud.set_skill_tree_open(false)
	if trade_open:
		trade_open = false
		if hud != null:
			hud.set_trade_open(false)
	upgrades_open = not upgrades_open
	if hud != null:
		hud.set_upgrades_open(upgrades_open)

func _toggle_revive_panel() -> void:
	if phase != GamePhase.PLAYING:
		return
	if upgrades_open:
		upgrades_open = false
		if hud != null:
			hud.set_upgrades_open(false)
	if skill_tree_open:
		skill_tree_open = false
		if hud != null:
			hud.set_skill_tree_open(false)
	if trade_open:
		trade_open = false
		if hud != null:
			hud.set_trade_open(false)
	revive_open = not revive_open
	if hud != null:
		hud.set_revive_open(revive_open)

func _toggle_skill_tree() -> void:
	if not is_command_allowed():
		_show_note("Игра окончена (R — рестарт)")
		return
	if selected_goblin == null or not is_instance_valid(selected_goblin):
		_show_note("Выберите гоблина — ЛКМ по бойцу на карте")
		return
	if upgrades_open:
		upgrades_open = false
		if hud != null:
			hud.set_upgrades_open(false)
	if revive_open:
		revive_open = false
		if hud != null:
			hud.set_revive_open(false)
	if trade_open:
		trade_open = false
		if hud != null:
			hud.set_trade_open(false)
	skill_tree_open = not skill_tree_open
	if hud != null:
		hud.set_skill_tree_open(skill_tree_open)

func _toggle_trade_panel() -> void:
	if not is_command_allowed() and phase != GamePhase.PLAYING:
		_show_note("Игра окончена (R — рестарт)")
		return
	if upgrades_open:
		upgrades_open = false
		if hud != null:
			hud.set_upgrades_open(false)
	if revive_open:
		revive_open = false
		if hud != null:
			hud.set_revive_open(false)
	if skill_tree_open:
		skill_tree_open = false
		if hud != null:
			hud.set_skill_tree_open(false)
	trade_open = not trade_open
	if hud != null:
		hud.set_trade_open(trade_open)

func _close_top_window() -> bool:
	# Единый порядок закрытия верхних окон: сначала окно, потом привал/пауза.
	if trade_open:
		trade_open = false
		if hud != null:
			hud.set_trade_open(false)
		return true
	if skill_tree_open:
		skill_tree_open = false
		if hud != null:
			hud.set_skill_tree_open(false)
		return true
	if upgrades_open:
		upgrades_open = false
		if hud != null:
			hud.set_upgrades_open(false)
		return true
	if revive_open:
		revive_open = false
		if hud != null:
			hud.set_revive_open(false)
		return true
	return false


func command_village_raid_at(world_pos: Vector2) -> bool:
	if not is_command_allowed():
		return false
	var village: Node = _find_village_near_point(world_pos, 120.0)
	if village == null:
		_show_note("Рядом с курсором нет деревни — наведи мышь на деревню и нажми «Разорить деревню» (F)")
		return false
	return _place_village_raid_marker(village)


func _open_trade_at_world(world_pos: Vector2) -> bool:
	var camp_node: Node = get_active_camp()
	if camp_node == null or not is_instance_valid(camp_node):
		return false
	var hit: bool = false
	if "shop_pos" in camp_node and bool(camp_node.shop_open) and world_pos.distance_to(camp_node.shop_pos) <= 36.0:
		hit = true
	if "forge_pos" in camp_node and bool(camp_node.forge_open) and world_pos.distance_to(camp_node.forge_pos) <= 36.0:
		hit = true
	if not hit:
		return false
	if not trade_open:
		_toggle_trade_panel()
	elif hud != null:
		hud.refresh_trade_ui()
	return true

func _learn_selected_tree_talent(node_id: String) -> bool:
	if not is_command_allowed():
		return false
	if selected_goblin == null or not is_instance_valid(selected_goblin):
		_show_note("Сначала выберите гоблина")
		return false
	if not selected_goblin.has_method("learn_tree_talent"):
		return false
	var ok: bool = bool(selected_goblin.learn_tree_talent(node_id))
	if ok:
		_show_note("%s изучил навык" % str(selected_goblin.goblin_name))
		_update_goblin_info()
		if hud != null:
			hud.refresh_skill_tree_ui()
			hud.refresh_hud()
	return ok

func revive_goblin(index: int) -> bool:
	if phase != GamePhase.PLAYING:
		return false
	if index < 0 or index >= fallen_goblins.size():
		return false
	if get_goblins().size() + revive_queue.size() >= MAX_GOBLINS:
		_show_note("Отряд заполнен (%d/%d) — сначала освободи место" % [get_goblins().size() + revive_queue.size(), MAX_GOBLINS])
		return false
	var snap: Dictionary = fallen_goblins[index]
	var cost: int = revive_cost_for(snap)
	if not economy.can_afford(cost):
		_show_note("Не хватает золота на оживление: нужно %dg" % cost)
		return false
	if not economy.spend(cost):
		return false
	fallen_goblins.remove_at(index)
	var delay: float = revive_duration_for(snap)
	revive_queue.append({"snap": snap, "cost": cost, "delay": delay, "remaining": delay})
	inc_stat("revive_gold_spent", cost)
	inc_stat("gold_flow_revive", cost)
	inc_stat("revive_queued")
	record_world_event("revive_queued", {
		"name": str(snap.get("name", "")), "type": int(snap.get("type", 0)),
		"level": int(snap.get("level", 1)), "talents": (snap.get("talents", []) as Array).size(),
		"cost": cost, "delay": delay, "queue": revive_queue.size(), "gold_left": gold,
	})
	_show_note("%s в очереди оживления (%dg, %.1f с)" % [str(snap.get("name", "?")), cost, delay])
	_refresh_revive_ui()
	_refresh_hud()
	return true

func _tick_revive_queue(delta: float) -> void:
	if revive_queue.is_empty() or phase != GamePhase.PLAYING:
		return
	var head: Dictionary = revive_queue[0]
	head["remaining"] = maxf(0.0, float(head.get("remaining", 0.0)) - delta)
	if float(head.get("remaining", 0.0)) > 0.0:
		return
	revive_queue.pop_front()
	_complete_revive(head)

func _complete_revive(entry: Dictionary) -> void:
	var snap: Dictionary = entry.get("snap", {})
	var cost: int = int(entry.get("cost", 0))
	if get_goblins().size() >= MAX_GOBLINS:
		economy.refund(cost)
		inc_stat("revive_gold_spent", -cost)
		fallen_goblins.append(snap)
		_show_note("Отряд заполнен — оживление отменено, золото возвращено")
		return
	var pos: Vector2 = _snap_world_pos(king.global_position + Vector2(randf_range(-34, 34), randf_range(-34, 34))) if king != null and is_instance_valid(king) else Vector2.ZERO
	# Правило лимита: павший лидер не резервирует место. Если живых лидеров уже MAX_LEADERS,
	# персонаж возрождается обычным гоблином (игрок видит это в тексте кнопки/строки лазарета).
	var live_leaders: int = _live_leaders_count()
	var demoted: bool = CampaignScript.revive_leader_status(snap, live_leaders, MAX_LEADERS) == CampaignScript.LEADER_DEMOTED
	var g: Goblin = _spawn_goblin_from_snapshot(snap, pos)
	if g == null:
		economy.refund(cost)
		inc_stat("revive_gold_spent", -cost)
		fallen_goblins.append(snap)
		return
	if demoted:
		g.is_leader = false
	inc_stat("goblin_revived")
	record_world_event("goblin_revived", {"name": g.goblin_name, "type": str(g.goblin_type), "level": g.level, "talents": g.talents.size(), "personal_gold": g.personal_gold, "stones": g.stones, "cost": cost, "gold_left": gold, "is_leader": g.is_leader, "leader_demoted": demoted, "delay": float(entry.get("delay", 0.0))})
	if demoted:
		_show_note("%s оживлён за %dg как обычный гоблин: лимит лидеров %d/%d занят" % [g.goblin_name, cost, MAX_LEADERS, MAX_LEADERS])
	else:
		_show_note("%s оживлён за %dg (ур.%d, талантов: %d)" % [g.goblin_name, cost, g.level, g.talents.size()])
	_refresh_revive_ui()
	_refresh_hud()


func _toggle_selected_leader() -> void:
	if phase != GamePhase.PLAYING:
		return
	if selected_goblin == null or not is_instance_valid(selected_goblin):
		_show_note("Выбери гоблина (ЛКМ), затем L")
		return
	if not ("is_leader" in selected_goblin):
		return
	if selected_goblin.is_leader:
		selected_goblin.is_leader = false
		_show_note("%s больше не лидер" % str(selected_goblin.goblin_name))
	else:
		if _live_leaders_count() >= MAX_LEADERS:
			_show_note("Максимум лидеров: %d" % MAX_LEADERS)
			return
		selected_goblin.is_leader = true
		_show_note("%s — лидер (переносится на новый уровень с вещами и талантами)" % str(selected_goblin.goblin_name))
	record_world_event("leader_toggle", {"goblin": str(selected_goblin.goblin_name), "is_leader": bool(selected_goblin.is_leader)})
	_update_goblin_info()
	_refresh_hud()
	_refresh_revive_ui()


func _prereqs_ok(id: String) -> bool:
	var up: Dictionary = king_upgrades[id]
	for req: Variant in up["prereq"]:
		if not owned_king_upgrades.has(str(req)):
			return false
	return true

func king_upgrade_price_mult() -> float:
	return minf(KING_UPGRADE_PRICE_MULT_MAX, 1.0 + KING_UPGRADE_PRICE_MULT_PER_P * maxf(0.0, float(world_pressure_level) - KING_UPGRADE_PRICE_MULT_P))

func king_upgrade_cost(id: String) -> int:
	if not king_upgrades.has(id):
		return 0
	var base: int = int(king_upgrades[id]["cost"])
	return maxi(1, int(round(float(base) * king_upgrade_price_mult())))

func _can_buy_king_upgrade(id: String) -> bool:
	if owned_king_upgrades.has(id):
		return false
	if not _prereqs_ok(id):
		return false
	if world_pressure_level < int(king_upgrades[id].get("min_pressure", 0)):
		return false
	return economy.can_afford(king_upgrade_cost(id))

func king_upgrade_requirement_text(id: String) -> String:
	if not king_upgrades.has(id):
		return ""
	var req_p: int = int(king_upgrades[id].get("min_pressure", 0))
	if req_p > 0 and world_pressure_level < req_p:
		return "Требуется давление P≥%d (сейчас P%d)" % [req_p, world_pressure_level]
	return ""

func get_active_camp() -> Node:
	if camp != null and is_instance_valid(camp) and ("active" in camp) and bool(camp.active):
		return camp
	return null

func max_potion_slots() -> int:
	return 3 if has_king_upgrade("trade_charter") else 2

func potion_tier_unlocked(tier: int) -> bool:
	if tier <= 1:
		return true
	if tier >= 3:
		return has_king_upgrade("royal_warrant")
	return has_king_upgrade("apothecary_patent") or has_king_upgrade("royal_warrant")

func gear_tier_unlocked(tier: int) -> bool:
	if tier <= 1:
		return true
	if tier >= 3:
		return has_king_upgrade("royal_warrant")
	return has_king_upgrade("forge_patent") or has_king_upgrade("royal_warrant")

func goblin_shop_price_mult() -> float:
	return 1.0 - 0.15 if has_king_upgrade("royal_warrant") else 1.0

func _buy_king_upgrade(id: String) -> void:
	if phase != GamePhase.PLAYING:
		return
	if not _can_buy_king_upgrade(id):
		return
	var cost: int = king_upgrade_cost(id)
	if not economy.spend(cost):
		return
	owned_king_upgrades[id] = true
	inc_stat("gold_flow_upgrades", cost)
	_apply_king_upgrade(id)
	if id in ["trade_charter", "apothecary_patent", "forge_patent", "royal_warrant"]:
		inc_stat("patent_bought")
		_show_note("Куплен патент «%s» за %dg" % [str(king_upgrades[id].get("name", id)), cost])
	record_world_event("buy_upgrade", {"id": id, "cost": cost, "price_mult": king_upgrade_price_mult(), "gold_left": gold})
	_refresh_upgrades_ui()
	_refresh_hud()

func _apply_king_upgrade(id: String) -> void:
	match id:
		"padded_litter":
			king.max_hp += 30
			king.hp += 30
		"royal_coin_purse":
			pass # handled in add_gold
		"reinforced_straps":
			pass # handled in goblin drain
		"war_drum_skin":
			pass # handled in goblin/world
		"hearty_stew_pot":
			pass # handled in goblin food buff
		"royal_banner":
			pass # handled in goblin aura
		"iron_frame":
			pass # handled in king_stretcher.take_damage
		"repair_kit":
			pass # handled in king_stretcher._process
		"watchtower":
			_spawn_guardian()
		"guardian_plate":
			if guardian != null and is_instance_valid(guardian):
				guardian.max_hp += 20
				guardian.hp += 20
				guardian.armor += 1
				guardian.respawn_time = 15.0
		"guardian_arrows":
			if guardian != null and is_instance_valid(guardian):
				guardian.attack_damage += 2
				guardian.attack_range += 30.0
				guardian.attack_cooldown *= 0.85

func get_guardian() -> Node2D:
	if guardian != null and is_instance_valid(guardian) and bool(guardian.alive):
		return guardian
	return null

func _spawn_guardian() -> void:
	if guardian != null and is_instance_valid(guardian):
		return
	var WatchtowerScript = load("res://scripts/watchtower.gd")
	var g: Node2D = WatchtowerScript.new()
	g.name = "Страж"
	var pos: Vector2 = king.global_position + Vector2(-64, 24) if king != null and is_instance_valid(king) else Vector2.ZERO
	if map != null and map.has_method("world_to_grid") and map.has_method("is_walkable"):
		var cell: Vector2i = map.world_to_grid(pos)
		if not map.is_walkable(cell):
			cell = map.find_nearest_walkable(cell)
		if cell.x != -1:
			pos = map.grid_to_world(cell) + Vector2(float(tile_size) / 2.0, float(tile_size) / 2.0)
	g.global_position = pos
	add_child(g)
	g.setup(self, map, null, pos)
	guardian = g
	inc_stat("guardian_spawned")
	inc_stat("watchtower_spawned")
	record_world_event("guardian_spawned", {"x": pos.x, "y": pos.y, "hp": int(g.max_hp)})

func _despawn_guardian() -> void:
	if guardian != null and is_instance_valid(guardian):
		guardian.queue_free()
	guardian = null

func has_king_upgrade(id: String) -> bool:
	return owned_king_upgrades.has(id)

func get_carry_drain_multiplier() -> float:
	var m: float = 1.0
	if has_king_upgrade("reinforced_straps"):
		m *= 0.8
	return m

func get_food_upgrade_multiplier() -> float:
	return MeatDropsScript.FOOD_UPGRADE_MULT if has_king_upgrade("hearty_stew_pot") else 1.0

func get_food_buff_amount() -> float:
	# Совместимость: сытость покупной еды для 1 уровня (без аппетита); гоблины считают через _food_gain_for.
	return MeatDropsScript.food_gain(MeatDropsScript.FOOD_DEFAULT_NUTRITION, 1, get_food_upgrade_multiplier())

func get_drum_radius_bonus() -> float:
	return 1.25 if has_king_upgrade("war_drum_skin") else 1.0

func get_drum_power_bonus() -> float:
	return 1.15 if has_king_upgrade("war_drum_skin") else 1.0


func _spawn_stones() -> void:
	# Scatter stone piles on walkable tiles: часть вокруг старта (стартовое пополнение), часть по карте.
	var rng := RandomNumberGenerator.new()
	rng.seed = map.map_seed + 555
	var sc := _world_scale()
	var count: int = mini(200, int(round(34.0 * sc)))
	var placed: int = 0
	var start_pos: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size/2.0, tile_size/2.0)
	# Небольшое каменистое кольцо вокруг старта, чтобы пеоны сразу видели доступные камни в 180–520 px.
	for i in range(10):
		var ang: float = TAU * float(i) / 10.0 + rng.randf_range(-0.2, 0.2)
		var rad: float = rng.randf_range(180.0, 520.0)
		var p: Vector2 = start_pos + Vector2(cos(ang), sin(ang)) * rad
		var cell_ring: Vector2i = map.world_to_grid(p)
		if not map.is_walkable(cell_ring):
			cell_ring = map.find_nearest_walkable(cell_ring)
		if cell_ring != Vector2i(-1, -1):
			var pos_ring: Vector2 = map.grid_to_world(cell_ring) + Vector2(tile_size/2.0, tile_size/2.0)
			if pos_ring.distance_to(start_pos) >= 150.0 and pos_ring.distance_to(map.grid_to_world(map.finish_cell)) >= 80.0:
				_spawn_stone_node(pos_ring, STONE_STACK_AMOUNT)
				placed += 1
	for _i in range(mini(6000, count * 40)):
		if placed >= count:
			break
		var x: int = rng.randi_range(2, map.map_width - 3)
		var y: int = rng.randi_range(2, map.map_height - 3)
		var cell: Vector2i = Vector2i(x, y)
		if not map.is_walkable(cell):
			continue
		var pos: Vector2 = map.grid_to_world(cell) + Vector2(tile_size/2.0, tile_size/2.0)
		# avoid start/finish
		if pos.distance_to(start_pos) < 80: continue
		if pos.distance_to(map.grid_to_world(map.finish_cell)) < 80: continue
		_spawn_stone_node(pos, STONE_STACK_AMOUNT)
		placed += 1
	_stone_target_nodes = maxi(placed, count)
	_stone_respawn_timer = STONE_RESPAWN_INTERVAL

func _spawn_stone_node(pos: Vector2, amount: int) -> void:
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = Stimulus.StimulusType.STONE
	s.global_position = pos
	s.amount = maxi(1, amount)
	s.lifetime = -1.0
	add_child(s)
	stimuli.append(s)

func _update_stone_respawn(delta: float) -> void:
	_stone_respawn_timer -= delta
	if _stone_respawn_timer > 0.0:
		return
	_stone_respawn_timer = STONE_RESPAWN_INTERVAL
	if map == null or king == null or not is_instance_valid(king):
		return
	var active_nodes: int = _count_active_stimuli(Stimulus.StimulusType.STONE)
	var missing: int = mini(5, _stone_target_nodes - active_nodes)
	if missing <= 0:
		return
	# Природное обновление россыпей в доступных окрестностях лагеря/короля (не под ногами врага).
	var center: Vector2 = king.global_position
	var camp: Variant = get_camp() if has_method("get_camp") else null
	if camp != null and is_instance_valid(camp) and ("active" in camp) and bool(camp.active) and ("global_position" in camp):
		center = (camp as Node2D).global_position
	for _i in range(mini(30, missing * 6)):
		if missing <= 0:
			break
		var ang: float = randf() * TAU
		var rad: float = randf_range(200.0, 520.0)
		var cell: Vector2i = map.world_to_grid(center + Vector2(cos(ang), sin(ang)) * rad)
		if not map.is_walkable(cell):
			continue
		var pos: Vector2 = map.grid_to_world(cell) + Vector2(tile_size/2.0, tile_size/2.0)
		if _find_enemy_near_point(pos, 150.0) != null:
			continue
		_spawn_stone_node(pos, STONE_STACK_AMOUNT)
		missing -= 1


func _king_rally_boost() -> void:
	# Double-click on king: speed up carriers, but slightly reduce their carry motivation.
	for g: Variant in goblins:
		if not is_instance_valid(g):
			continue
		if g.state == Goblin.State.CARRYING:
			g.carry_motivation = maxf(0.0, g.carry_motivation - 10.0)
			if "speed_boost_timer" in g:
				g.speed_boost_timer = 3.0
			else:
				g.set_meta("speed_boost_timer", 3.0)
	# small visual/feedback via king pulse
	king.speed_boost_timer = 3.0


func _try_select_goblin(world_pos: Vector2) -> bool:
	var clicked: Node = null
	for g: Variant in goblins:
		if not is_instance_valid(g): continue
		if world_pos.distance_to(g.global_position) < 14.0:
			clicked = g
			break
	var prev: Node = selected_goblin
	# clear old highlight
	if selected_goblin != null and is_instance_valid(selected_goblin) and "selected" in selected_goblin:
		selected_goblin.selected = false
	selected_goblin = null
	if clicked == null:
		_update_goblin_info()
		if skill_tree_open and hud != null:
			hud.refresh_skill_tree_ui()
		return false
	if prev == clicked:
		_update_goblin_info()
		return true
	selected_goblin = clicked
	if "selected" in selected_goblin:
		selected_goblin.selected = true
	_update_goblin_info()
	if skill_tree_open and hud != null:
		hud.refresh_skill_tree_ui()
	return true

func _update_goblin_info() -> void:
	if hud != null:
		hud.update_goblin_info()

func spawn_damage_number(pos: Vector2, amount: int, color: Color = Color(1,0.4,0.3)) -> void:
	spawn_float_text(pos + Vector2(_visual_rng.randf_range(-10, 10), -20), "-%d" % amount, color)

func _logs_enabled() -> bool:
	return not headless_data_only or verbose_logs


func _log(msg: String) -> void:
	if not _logs_enabled():
		return
	print("[GK] " + msg)

func log_event(msg: String) -> void:
	if _logs_enabled():
		_log(msg)

func inc_stat(name: String, v: int = 1) -> void:
	sim_stats[name] = int(sim_stats.get(name, 0)) + v

# Всплывающие тексты батчимся одной проходкой по кольцу из пула Label:
# без Label.new()/Tween на каждый удар в бою (до 96 одновременных).
# Перепись линейная, как и был твин: y = y0 + (y1-y0)*k, a = a0*(1-k).
const FLOAT_TEXT_MAX := 96
const FLOAT_TEXT_LIFETIME := 0.8
const FLOAT_TEXT_RISE := 28.0
var _float_labels: Array = []
var _float_t: PackedFloat32Array = PackedFloat32Array()
var _float_y0: PackedFloat32Array = PackedFloat32Array()
var _float_y1: PackedFloat32Array = PackedFloat32Array()
var _float_a0: PackedFloat32Array = PackedFloat32Array()
var _float_head: int = 0

func spawn_float_text(pos: Vector2, text: String, color: Color = Color(1,1,1)) -> void:
	if headless_data_only:
		return
	if _float_labels.size() != FLOAT_TEXT_MAX:
		_float_labels.resize(FLOAT_TEXT_MAX)
		_float_t.resize(FLOAT_TEXT_MAX)
		_float_y0.resize(FLOAT_TEXT_MAX)
		_float_y1.resize(FLOAT_TEXT_MAX)
		_float_a0.resize(FLOAT_TEXT_MAX)
		for i in range(FLOAT_TEXT_MAX):
			_float_t[i] = -1.0
	# Кольцевой буфер: при переполнении перезаписываем самый старый текст.
	var idx: int = _float_head
	_float_head = (_float_head + 1) % FLOAT_TEXT_MAX
	var label: Label = _float_labels[idx]
	if label == null:
		label = Label.new()
		label.z_index = 50
		label.scale = Vector2(0.8, 0.8)
		add_child(label)
		_float_labels[idx] = label
	label.text = text
	label.position = pos
	label.modulate = color
	label.visible = true
	_float_t[idx] = 0.0
	_float_y0[idx] = pos.y
	_float_y1[idx] = pos.y - FLOAT_TEXT_RISE
	_float_a0[idx] = color.a

func _tick_float_texts(delta: float) -> void:
	if headless_data_only or _float_t.is_empty():
		return
	for i in range(FLOAT_TEXT_MAX):
		var t: float = _float_t[i]
		if t < 0.0:
			continue
		t += delta
		var lb: Label = _float_labels[i]
		if t >= FLOAT_TEXT_LIFETIME:
			_float_t[i] = -1.0
			if lb != null:
				lb.visible = false
			continue
		_float_t[i] = t
		if lb == null:
			continue
		var k: float = t / FLOAT_TEXT_LIFETIME
		lb.position.y = lerpf(_float_y0[i], _float_y1[i], k)
		lb.modulate.a = _float_a0[i] * (1.0 - k)


func _set_poi_spawn_mode(mode: String) -> void:
	MainLairsScript.set_poi_spawn_mode(self, mode)

func _spawn_poi_at(world_pos: Vector2, poi_type: String) -> void:
	MainLairsScript.spawn_poi_at(self, world_pos, poi_type)

func _snap_world_pos(world_pos: Vector2) -> Vector2:
	return MainLairsScript.snap_world_pos(self, world_pos)

func _place_poi(poi_type: String, center: Vector2, site_id := -1, camp = null) -> void:
	MainLairsScript.place_poi(self, poi_type, center, site_id, camp)

func _spawn_enemy_home(type: Enemy.EnemyType, pos: Vector2, home: Vector2, patrol: Array[Vector2], smart: bool = false, lair: Node = null, role: String = "stray") -> Enemy:
	return MainLairsScript.spawn_enemy_home(self, type, pos, home, patrol, smart, lair, role)

func spawn_lair_enemy(lair: Node, type: int, role: String, is_sally: bool, attacker: Node = null) -> Node:
	return MainLairsScript.spawn_lair_enemy(self, lair, type, role, is_sally, attacker)

func free_sally_slots(lair: Node, mode: String = "promote") -> int:
	return MainLairsScript.free_sally_slots(self, lair, mode)

func promote_lair_sally(lair: Node, min_count: int = 0, mode: String = "promote") -> bool:
	return MainLairsScript.promote_lair_sally(self, lair, min_count, mode)

func spawn_drum_call(pos: Vector2, source: Node = null) -> bool:
	return MainLairsScript.spawn_drum_call(self, pos, source)

func on_lair_alarm(lair: Node, attacker: Node) -> void:
	MainLairsScript.on_lair_alarm(self, lair, attacker)

func on_lair_destroyed(lair: Node, attacker: Node) -> void:
	MainLairsScript.on_lair_destroyed(self, lair, attacker)

func _claim_lair_bounty(lair: Node, killer: Node) -> void:
	MainLairsScript.claim_lair_bounty(self, lair, killer)

func _find_lair_near_point(world_pos: Vector2, radius: float = 30.0) -> Node:
	return MainLairsScript.find_lair_near_point(self, world_pos, radius)

func get_lairs() -> Array:
	return MainLairsScript.get_lairs(self)

func _clear_lairs() -> void:
	MainLairsScript.clear_lairs(self)

func _update_camp(delta: float) -> void:
	MainLairsScript.update_camp(self, delta)

func _form_camp() -> void:
	MainLairsScript.form_camp(self)

func _break_camp(reason: String) -> void:
	MainLairsScript.break_camp(self, reason)

func get_camp() -> Node:
	return MainLairsScript.get_camp(self)

func spawn_camp_rat(camp_node: Node, pile_pos: Vector2) -> Node:
	return MainLairsScript.spawn_camp_rat(self, camp_node, pile_pos)

func _clear_camp() -> void:
	MainLairsScript.clear_camp(self)

func _spawn_gold_stash(pos: Vector2, amount: int) -> void:
	MainLairsScript.spawn_gold_stash(self, pos, amount)

func alert_enemies_near(pos: Vector2, radius: float, target: Node2D = null, lair_id: int = -1) -> void:
	MainLairsScript.alert_enemies_near(self, pos, radius, target, lair_id)
