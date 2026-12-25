extends Node2D
## Main prototype scene.
## Controls:
## - RMB: set stretcher destination (flag marker)
## - G: place GOLD lure (no treasury/XP)
## - H: place FOOD (motivates carriers to carry)
## - B: place DRUM (motivates carriers to carry / rally)
## - V: place WHIP (motivates carriers by fear)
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

@export var map_width: int = 112
@export var map_height: int = 84
@export var tile_size: int = 32
@export var start_seed: int = 0 # 0 = случайный сид; ненулевой — детерминированная карта (для слепых прогонов)

var map: MapGenerator
var king: KingStretcher
var camera: Camera2D
var hud: CanvasLayer
var info_label: Label
var debug_draw: bool = false
var policy_tree_enabled: bool = false # гибрид policy tree + Utility AI (см. scripts/policy_tree.gd)

var goblins: Array = []
var stimuli: Array = []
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
const PUNITIVE_WARNING_TIME: float = 75.0
const PUNITIVE_COOLDOWN: float = 300.0
const PUNITIVE_REWARD_GOLD: int = 45
const PUNITIVE_XP_REWARD: int = 15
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
var _world_time: float = 0.0
var _noises: Array = []
var _enemy_think_budget: int = ENEMY_THINK_BUDGET_PER_FRAME
var _enemy_grid_cache: Dictionary = {}
var _enemy_cache_timer: float = 0.0
# P2: автоматизация реакций мира
var _pack_raid_timer: float = 0.0
var _pack_raid_cooldown: float = 0.0
var _king_pressure_cd: float = 0.0
var _recent_enemy_deaths: Array = []
var _cascade_cd: float = 0.0
var _home_sample_timer: float = 0.0
const START_GOLD: int = 30
# П2: стартовый отряд — только 9 пеонов; профессии они осваивают сами через склонности и становление.
const INITIAL_PARTY_TYPES: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0]
const MAX_GOBLINS: int = 20
const MAX_LEADERS: int = 2
const REVIVE_BASE_COST: int = 8
const REVIVE_LEVEL_COST: int = 6
const REVIVE_TALENT_COST: int = 8
var fallen_goblins: Array[Dictionary] = []
var campaign_leaders: Array[Dictionary] = []
var revive_panel: PanelContainer = null
var revive_list: VBoxContainer = null
var revive_open: bool = false
# Архитектурный модуль экономики: main.gold — совместимое свойство-делегат.
var economy: GameEconomy = GameEconomyScript.new(START_GOLD)
var gold: int:
	get:
		return economy.gold
	set(value):
		economy.reset(value)
var _stim_id_seq: int = 1
# World pressure (gradual difficulty, no hard timer)
var world_pressure_level: int = 0
var _pressure_timer: float = 0.0
var _pressure_interval: float = 45.0
var _distance_progress: float = 0.0
var _last_king_pos: Vector2 = Vector2.ZERO
var _ui_refresh_timer: float = 0.0
var _cleanup_timer: float = 0.0
var selected_goblin: Node = null
var goblin_info_label: Label = null
var poi_spawn_mode: String = "" # "rat_nest", "brute_den", "bandit_camp" or ""
var lair_mode_label: Label = null

# --- Game flow / P0 ---
enum GamePhase { PLAYING, WON, LOST }
var phase: GamePhase = GamePhase.PLAYING
var status_label: Label = null

# Stimulus costs/cooldowns/limits
var stim_costs := {
	Stimulus.StimulusType.FOOD: 4,
	Stimulus.StimulusType.DRUM: 6,
	Stimulus.StimulusType.WHIP: 5,
	Stimulus.StimulusType.BOUNTY: 8,
	Stimulus.StimulusType.GOLD: 0,
	Stimulus.StimulusType.FLAG: 0,
	Stimulus.StimulusType.EXPLORE: 5,
	Stimulus.StimulusType.VILLAGE_RAID: VILLAGE_RAID_MARKER_COST,
}
var stim_cooldowns := {
	Stimulus.StimulusType.FOOD: 2.0,
	Stimulus.StimulusType.DRUM: 4.0,
	Stimulus.StimulusType.WHIP: 3.0,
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
	Stimulus.StimulusType.WHIP: 2,
	Stimulus.StimulusType.BOUNTY: 4,
	Stimulus.StimulusType.GOLD: 8,
	Stimulus.StimulusType.EXPLORE: 4,
	Stimulus.StimulusType.VILLAGE_RAID: 2,
}
var hud_note: String = ""
var hud_note_timer: float = 0.0

var goblin_name_pool: Array[String] = [
	"Кусака","Ломозуб","Кривух","Грызло","Хрипун","Шмыг","Тупорыл","Костолом",
	"Вонючка","Гнилозуб","Царапыч","Бугай","Клепыш","Рвань","Жмур","Скрипун",
	"Пыхтун","Дробила","Когтень","Гнус","Хватай","Трещотка","Брюзга","Криволап",
	"Зубастик","Мордоворот","Пузырь","Шкерка","Громых","Лютыш","Плевун","Сопун"
]
var used_goblin_names: Array[String] = []

# --- Upgrades (MVP) ---
var upgrades_open: bool = false
var upgrades_panel: PanelContainer = null
var upgrades_list: VBoxContainer = null
var king_upgrades := {
	"padded_litter": {"name":"Мягкие подушки", "cost":40, "desc":"+30 HP королю", "prereq":[]},
	"royal_coin_purse": {"name":"Королевский кошель", "cost":35, "desc":"+20% к золоту", "prereq":[]},
	"reinforced_straps": {"name":"Усиленные ремни", "cost":60, "desc":"-20% расход мотивации при переноске", "prereq":["padded_litter"]},
	"war_drum_skin": {"name":"Кожа барабана", "cost":55, "desc":"Барабан: радиус +25%, эффект +15%", "prereq":["royal_coin_purse"]},
	"hearty_stew_pot": {"name":"Сытная похлёбка", "cost":55, "desc":"Еда: бонус мотивации +40%", "prereq":["royal_coin_purse"]},
	"royal_banner": {"name":"Королевское знамя", "cost":100, "desc":"Аура короля (260 px): +10% скорость и урон рядом", "prereq":["reinforced_straps","war_drum_skin"]},
}
var king_upgrades_order := ["padded_litter","royal_coin_purse","reinforced_straps","war_drum_skin","hearty_stew_pot","royal_banner"]
var owned_king_upgrades: Dictionary = {}

# Simple runtime stats for simulations/debug
var sim_stats := {
	"goblin_spawned": 0,
	"enemy_spawned": 0,
	"goblin_died": 0,
	"enemy_died": 0,
	"attack_started": 0,
	"flee_started": 0,
	"no_attack": 0,
	"carry_attached": 0,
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
	"enemy_stuck_detected": 0,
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
var telemetry_log: TelemetryLog = TelemetryLogScript.new(DECISION_LOG_MAX, WORLD_EVENT_LOG_MAX)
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
	telemetry_log.add_decision(d, _world_time)

# --- Запись ручных (живых) игровых прогонов ---------------------------------
# Ручная игра автоматически сохраняется в tools/sim_dashboard/data/live_runs/ и
# помечается scenario="live_play", source="live_gameplay" — чтобы анализ отличал
# живой игровой опыт от headless-симуляций.
const LIVE_RUNS_DIR := "res://tools/sim_dashboard/data/live_runs"
const LIVE_CHECKPOINT_INTERVAL := 15.0
const LIVE_SAMPLE_INTERVAL := 1.0
const LIVE_MIN_SECONDS := 2.0
var run_source: String = "manual" # "manual" — живая игра, "sim" — headless-симуляции/тесты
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

func record_world_event(event: String, meta: Dictionary = {}) -> void:
	telemetry_log.add_world_event(event, meta, _world_time)

func _init_live_session() -> void:
	_live_elapsed = 0.0
	_live_sample_acc = 0.0
	_live_checkpoint_acc = 0.0
	_live_state_counts = {"goblin": {}, "enemy": {}}
	_live_timeline.clear()
	_live_finalized = false
	_live_reason = ""
	_live_started_at = Time.get_datetime_string_from_system(true)
	var stamp: String = _live_started_at.replace(":", "").replace("-", "").replace("T", "_").replace(" ", "_")
	var map_ok: bool = map != null and is_instance_valid(map)
	var seed_val: int = int(map.map_seed) if map_ok else int(start_seed)
	_live_session_id = "live_%s_seed%d_%d" % [stamp, seed_val, int(Time.get_ticks_msec()) % 1000]

func _resolve_live_runs_dir() -> String:
	var dir_abs: String = ProjectSettings.globalize_path(live_runs_dir)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	if DirAccess.dir_exists_absolute(dir_abs):
		return dir_abs
	var user_abs: String = ProjectSettings.globalize_path("user://live_runs")
	DirAccess.make_dir_recursive_absolute(user_abs)
	return user_abs

func _sample_live_state() -> void:
	var g_states: Dictionary = {}
	var e_states: Dictionary = {}
	var gs: Array = get_goblins()
	for g: Variant in gs:
		if not is_instance_valid(g):
			continue
		var gk: String = str(g.state) if "state" in g else "?"
		g_states[gk] = int(g_states.get(gk, 0)) + 1
		_live_state_counts["goblin"][gk] = int(_live_state_counts["goblin"].get(gk, 0)) + 1
	var es: Array = get_enemies()
	for e: Variant in es:
		if not is_instance_valid(e):
			continue
		var ek: String = str(e.state) if "state" in e else "?"
		e_states[ek] = int(e_states.get(ek, 0)) + 1
		_live_state_counts["enemy"][ek] = int(_live_state_counts["enemy"].get(ek, 0)) + 1
	_live_timeline.append({
		"t": snappedf(_live_elapsed, 0.1),
		"g": g_states,
		"e": e_states,
		"g_alive": gs.size(),
		"e_alive": es.size(),
	})
	if _live_timeline.size() > 7200:
		_live_timeline = _live_timeline.slice(_live_timeline.size() - 7200, _live_timeline.size())

func _build_live_payload(is_final: bool, reason: String) -> Dictionary:
	var goblin_rows: Array = []
	for g: Variant in get_goblins():
		if not is_instance_valid(g):
			continue
		var g_type: String = str(g.type_name_ru()) if g.has_method("type_name_ru") else ""
		var g_spec: String = str(g.specialization) if "specialization" in g else ""
		goblin_rows.append({
			"name": str(g.goblin_name),
			"level": int(g.level),
			"hp": int(g.hp),
			"max_hp": int(g.max_hp),
			"motivation": float(g.carry_motivation),
			"personal_gold": int(g.personal_gold),
			"state": str(g.state),
			"talents": g.talents.size() if "talents" in g else 0,
			"talent_branch": str(g.talent_branch) if "talent_branch" in g else "",
			"type": g_type,
			"specialization": g_spec,
			"strength": int(g.strength) if "strength" in g else 0,
			"agility": int(g.agility) if "agility" in g else 0,
			"str_growth": int(g.str_growth) if "str_growth" in g else 0,
			"agi_growth": int(g.agi_growth) if "agi_growth" in g else 0,
			"aptitude": (g.aptitude as Dictionary).duplicate(true) if "aptitude" in g else {},
		})
	var map_ok: bool = map != null and is_instance_valid(map)
	var seed_val: int = int(map.map_seed) if map_ok else int(start_seed)
	var osc_metrics: Dictionary = RunMetrics.compute_osc_metrics(decision_log)
	var config: Dictionary = {
		"sim_seconds": snappedf(_live_elapsed, 0.1),
		"scenario": "live_play",
		"seed": seed_val,
		"engine": "godot4",
		"godot_version": RunMetrics.godot_version_string(),
		"git_sha": RunMetrics.read_git_short_sha(),
		"telemetry_schema": RunMetrics.TELEMETRY_SCHEMA_VERSION,
		"build": "live_gameplay",
		"run_source": "manual",
		"is_live": true,
		"is_final": is_final,
		"session_id": _live_session_id,
		"started_at": _live_started_at,
		"saved_at": Time.get_datetime_string_from_system(true),
		"map_width": int(map.map_width) if map_ok else 0,
		"map_height": int(map.map_height) if map_ok else 0,
		"decisions_total": telemetry_log.decisions_total,
		"decisions_exported": telemetry_log.decisions_exported(),
		"decisions_truncated": telemetry_log.decisions_truncated(),
		"world_events_total": telemetry_log.events_total,
		"world_events_exported": telemetry_log.world_events_exported(),
		"world_events_truncated": telemetry_log.world_events_truncated(),
	}
	if has_method("get_ai_config"):
		config["world"] = get_ai_config()
	return {
		"scenario": "live_play",
		"source": "live_gameplay",
		"tags": ["live", "manual", "gameplay"],
		"is_live": true,
		"is_final": is_final,
		"session_id": _live_session_id,
		"seed": seed_val,
		"seconds": snappedf(_live_elapsed, 0.1),
		"goblins_alive": get_goblins().size(),
		"enemies_alive": get_enemies().size(),
		"gold": int(gold),
		"phase": str(phase),
		"final_reason": reason,
		"counters": sim_stats.duplicate(true),
		"state_samples": {
			"goblin": (_live_state_counts["goblin"] as Dictionary).duplicate(true),
			"enemy": (_live_state_counts["enemy"] as Dictionary).duplicate(true),
		},
		"goblins": goblin_rows,
		"decisions": decision_log.duplicate(true),
		"osc_metrics": osc_metrics,
		"timeline": _live_timeline.duplicate(true),
		"world_events": world_event_log.duplicate(true),
		"config": config,
	}

func _write_live_run(is_final: bool, reason: String) -> bool:
	if run_source != "manual" or _live_session_id == "":
		return false
	var dir_abs: String = _resolve_live_runs_dir()
	var prefix: String = "" if is_final else "_partial_"
	var path: String = "%s/%s%s.json" % [dir_abs, prefix, _live_session_id]
	var payload: Dictionary = _build_live_payload(is_final, reason)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("LIVE run save failed: %s" % path)
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	if is_final:
		var partial_path: String = "%s/_partial_%s.json" % [dir_abs, _live_session_id]
		if FileAccess.file_exists(partial_path):
			DirAccess.remove_absolute(partial_path)
		print("[LIVE] saved manual run %s (%s, %.1fs, seed %d)" % [_live_session_id, reason, _live_elapsed, int(map.map_seed) if (map != null and is_instance_valid(map)) else int(start_seed)])
		record_world_event("live_run_saved", {"session_id": _live_session_id, "reason": reason, "seconds": snappedf(_live_elapsed, 0.1), "file": path})
	return true

func _finalize_live_run(reason: String) -> void:
	if run_source != "manual" or _live_finalized:
		return
	_live_finalized = true
	_live_reason = reason
	var keep: bool = _live_elapsed >= LIVE_MIN_SECONDS or reason in ["win", "loss"]
	if keep:
		_write_live_run(true, reason)
	else:
		var dir_abs: String = _resolve_live_runs_dir()
		var partial_path: String = "%s/_partial_%s.json" % [dir_abs, _live_session_id]
		if FileAccess.file_exists(partial_path):
			DirAccess.remove_absolute(partial_path)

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
			"FLEE_HP_RATIO": 0.30, "FLEE_BURST_RATIO": 0.35, "MORALE_FLEE": 0.25,
			"ATTACK_RATIO_REQUIRED": 1.00, "BOUNTY_RATIO_DISCOUNT": 0.25,
			"HOLD_RATIO_MARGIN": 0.15, "ATTACK_COMMIT_TIME": 1.5, "ENGAGE_LOCK_TIME": 1.5,
			"AGGRO_SEE_RADIUS": 240.0, "SAFE_EXTRA_MARGIN": 25.0,
		},
		"economy": {"start_gold": START_GOLD, "start_explore_reward_gold": 7, "start_explore_reward_exp": 14},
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
		"human_anger": {"max": HUMAN_ANGER_MAX, "decay_interval": HUMAN_ANGER_DECAY_INTERVAL, "raid_marker_cost": VILLAGE_RAID_MARKER_COST},
		"punitive": {"anger_threshold": PUNITIVE_ANGER_THRESHOLD, "warning_time": PUNITIVE_WARNING_TIME, "cooldown": PUNITIVE_COOLDOWN, "reward_gold": PUNITIVE_REWARD_GOLD, "xp_reward": PUNITIVE_XP_REWARD},
		"pressure_interval_base": _pressure_interval,
	}

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		run_source = "sim"
	_setup_camera()
	_setup_map()
	_setup_king()
	_spawn_initial_goblins()
	_spawn_initial_enemies()
	_setup_hud()
	_center_camera_on_king()
	if run_source == "manual":
		_init_live_session()

func _setup_camera() -> void:
	camera = Camera2D.new()
	camera.name = "Camera"
	add_child(camera)

func _setup_map() -> void:
	map = MapGenerator.new()
	map.name = "Map"
	map.map_width = map_width
	map.map_height = map_height
	map.tile_size = tile_size
	if start_seed != 0:
		map.map_seed = start_seed
	add_child(map)
	map.generate()
	_spawn_stones()

func _setup_king() -> void:
	king = KingStretcher.new()
	king.name = "KingStretcher"
	king.tile_size = tile_size
	add_child(king)
	var start_world: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	king.global_position = start_world
	king.set_map(map)

func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)

	# Top-left info panel (compact)
	var panel := PanelContainer.new()
	panel.name = "InfoPanel"
	panel.position = Vector2(10, 10)
	panel.scale = Vector2(1.0, 1.0)
	hud.add_child(panel)
	var margin := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(k, 5)
	panel.add_child(margin)
	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	info_label.add_theme_font_size_override("font_size", 10)
	margin.add_child(info_label)

	# Bottom-left controls hint (compact)
	var controls_panel := PanelContainer.new()
	controls_panel.name = "ControlsPanel"
	controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls_panel.offset_left = 8
	controls_panel.offset_top = -152
	controls_panel.offset_right = 480
	controls_panel.offset_bottom = -8
	controls_panel.scale = Vector2(1.0, 1.0)
	hud.add_child(controls_panel)
	var cm := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		cm.add_theme_constant_override(k, 4)
	controls_panel.add_child(cm)
	var controls_label := Label.new()
	controls_label.add_theme_font_size_override("font_size", 9)
	controls_label.text = "ПКМ цель | H еда B барабан V кнут G приманка-золото T награда E разведка (Ctrl+ЛКМ отмена)\n1-4 наём | 7-9 враги | U прокачка | R новый уровень | Z лазарет | L лидер\n2xЛКМ подгон короля | ЛКМ по награде — отмена/усиление | Esc — выйти из полного экрана | F11 — полный экран"
	cm.add_child(controls_label)

	var lair_box := VBoxContainer.new()
	lair_box.add_theme_constant_override("separation", 1)
	cm.add_child(lair_box)
	lair_mode_label = Label.new()
	lair_mode_label.add_theme_font_size_override("font_size", 9)
	lair_mode_label.text = "Логова (кнопка + клик по карте):"
	lair_box.add_child(lair_mode_label)
	var lair_row := HBoxContainer.new()
	lair_row.add_theme_constant_override("separation", 3)
	lair_box.add_child(lair_row)
	var b1 := Button.new(); b1.text = "Крысы"; b1.add_theme_font_size_override("font_size", 9); b1.pressed.connect(func(): _set_poi_spawn_mode("rat_nest")); lair_row.add_child(b1)
	var b2 := Button.new(); b2.text = "Брут"; b2.add_theme_font_size_override("font_size", 9); b2.pressed.connect(func(): _set_poi_spawn_mode("brute_den")); lair_row.add_child(b2)
	var b3 := Button.new(); b3.text = "Лучники"; b3.add_theme_font_size_override("font_size", 9); b3.pressed.connect(func(): _set_poi_spawn_mode("bandit_camp")); lair_row.add_child(b3)
	var b4 := Button.new(); b4.text = "Отмена"; b4.add_theme_font_size_override("font_size", 9); b4.pressed.connect(func(): _set_poi_spawn_mode("")); lair_row.add_child(b4)

	# Selected goblin info (toggle by click) - top right
	var gob_panel := PanelContainer.new()
	gob_panel.name = "GoblinInfoPanel"
	gob_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gob_panel.offset_left = -370
	gob_panel.offset_top = 10
	gob_panel.offset_right = -10
	gob_panel.offset_bottom = 285
	gob_panel.scale = Vector2(1.0, 1.0)
	hud.add_child(gob_panel)
	var gm := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		gm.add_theme_constant_override(k, 8)
	gob_panel.add_child(gm)
	goblin_info_label = Label.new()
	goblin_info_label.text = ""
	goblin_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goblin_info_label.add_theme_font_size_override("font_size", 10)
	gm.add_child(goblin_info_label)
	gob_panel.visible = false

	# Status overlay (win/lose)
	var status_panel := PanelContainer.new()
	status_panel.name = "StatusPanel"
	status_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status_panel.offset_left = -260
	status_panel.offset_top = 12
	status_panel.offset_right = 260
	status_panel.offset_bottom = 90
	status_panel.visible = false
	hud.add_child(status_panel)
	var sm := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		sm.add_theme_constant_override(k, 10)
	status_panel.add_child(sm)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sm.add_child(status_label)

	_build_upgrades_panel()
	_build_revive_panel()
	_init_stim_cooldowns()
	_refresh_hud()

func _spawn_initial_goblins() -> void:
	_clear_goblins()
	var start: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	# П2: стартовый отряд — только пеоны; воины, лучники, носильщики, собиратели и барабанщики
	# появляются по ходу игры через развитие и становление (лидеры прошлых уровней переносятся как есть).
	for t: int in INITIAL_PARTY_TYPES:
		_spawn_goblin(t as Goblin.GoblinType, start + Vector2(randf_range(-40, 40), randf_range(-40, 40)))
	_spawn_campaign_leaders(start)

func _spawn_goblin(type: Goblin.GoblinType, pos: Vector2) -> void:
	var g: Goblin = Goblin.new()
	g.goblin_type = type
	add_child(g)
	g.global_position = pos
	g.setup(map, king, self)
	g.goblin_name = _take_goblin_name()
	# At start goblins are maximally motivated to carry
	g.carry_motivation = 100.0
	goblins.append(g)
	sim_stats["goblin_spawned"] = int(sim_stats.get("goblin_spawned",0)) + 1
	_log("spawn_goblin name=%s type=%s pos=%s" % [g.goblin_name, str(type), str(pos)])


func _spawn_goblin_from_snapshot(snap: Dictionary, pos: Vector2) -> Goblin:
	var g: Goblin = Goblin.new()
	g.goblin_type = int(snap.get("type", 0)) as Goblin.GoblinType
	add_child(g)
	g.global_position = pos
	g.setup(map, king, self)
	g.apply_snapshot(snap)
	if not used_goblin_names.has(g.goblin_name):
		used_goblin_names.append(g.goblin_name)
	goblins.append(g)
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
	return CampaignScript.revive_cost(snap, REVIVE_BASE_COST, REVIVE_LEVEL_COST, REVIVE_TALENT_COST)


func _try_spawn_goblin_paid(type: Goblin.GoblinType, at_pos: Vector2 = Vector2.INF) -> bool:
	if get_goblins().size() >= MAX_GOBLINS:
		_show_note("Отряд заполнен: максимум %d гоблинов" % MAX_GOBLINS)
		return false
	var cost: int = int(goblin_spawn_costs.get(type, 0))
	if not economy.can_afford(cost):
		_show_note("Не хватает золота: гоблин стоит %d зол." % cost)
		return false
	if not economy.spend(cost):
		return false
	var spawn_pos: Vector2 = _mouse_world_snapped() if at_pos == Vector2.INF else _snap_world_pos(at_pos)
	_spawn_goblin(type, spawn_pos)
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
	# Поселения распределены вдоль маршрута; на выросшей карте их становится больше.
	# Часть логов уводим вбок от прямого коридора, чтобы они были контентом для разведки,
	# а не обязательным «коридором смерти» на пути носилок.
	var types: Array[String] = ["rat_nest", "bandit_camp", "brute_den"]
	var count: int = mini(10, 5 + int(round((_world_scale() - 1.0) * 5.0)))
	for i in range(count):
		var t: float = 0.22 + 0.66 * (float(i) / float(maxi(1, count - 1)))
		var p: Vector2 = _find_poi_spot(t, i)
		if p != Vector2.ZERO:
			_place_poi(types[i % types.size()], p)
	_spawn_villages()
	_spawn_biome_inhabitants()
	_spawn_biome_resources()

func _poi_footprint_clear(pos: Vector2) -> bool:
	# Текстура логова — 88×88 (Rect2(-44,-56,88,88)): центр и соседние клетки
	# под спрайтом должны быть проходимыми, чтобы логово не «наезжало» на горы.
	if map == null:
		return true
	var c: Vector2i = map.world_to_grid(pos)
	for dy in range(-2, 2):
		for dx in range(-1, 2):
			if not map.is_walkable(Vector2i(c.x + dx, c.y + dy)):
				return false
	return true

func _find_poi_spot(t: float, index: int = 0) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.map_seed + int(t * 1000) + index * 131
	var sc := _world_scale()
	var start_w: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size/2.0,tile_size/2.0)
	var finish_w: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(tile_size/2.0,tile_size/2.0)
	var route_dir: Vector2 = (finish_w - start_w).normalized()
	var perp: Vector2 = Vector2(-route_dir.y, route_dir.x)
	var side: float = 1.0 if (index % 2 == 0) else -1.0
	for attempt in range(180):
		var base: Vector2 = map.grid_to_world(map.start_cell).lerp(map.grid_to_world(map.finish_cell), t)
		var off: Vector2
		if attempt < 120:
			# Вбок от маршрута: логова стоят по обе стороны, а не все на линии движения короля.
			off = perp * side * rng.randf_range(220.0 * sc, 440.0 * sc) + route_dir * rng.randf_range(-140.0 * sc, 140.0 * sc)
		else:
			off = Vector2(rng.randf_range(-320.0 * sc, 320.0 * sc), rng.randf_range(-320.0 * sc, 320.0 * sc))
		var pos: Vector2 = _snap_world_pos(base + off)
		if not _poi_footprint_clear(pos):
			continue
		if pos.distance_to(start_w) < 170 * sc:
			continue
		if pos.distance_to(finish_w) < 170 * sc:
			continue
		# Не ставим логова слишком близко друг к другу (смягчаем радиус к концу попыток).
		var min_sep: float = (230.0 if attempt < 120 else 140.0) * sc
		var too_close := false
		for l: Variant in lairs:
			if is_instance_valid(l) and pos.distance_to(l.global_position) < min_sep:
				too_close = true
				break
		if too_close:
			continue
		return pos
	return Vector2.ZERO

func _poi_clear_pos_near(pos: Vector2, radius_cells: int = 10) -> Vector2:
	var base: Vector2i = map.world_to_grid(pos)
	var best := Vector2.ZERO
	var best_d: float = 1e18
	for dy in range(-radius_cells, radius_cells + 1):
		for dx in range(-radius_cells, radius_cells + 1):
			if absi(dx) + absi(dy) > radius_cells:
				continue
			var cell: Vector2i = base + Vector2i(dx, dy)
			if not map.is_walkable(cell):
				continue
			var p: Vector2 = map.grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
			if not _poi_footprint_clear(p):
				continue
			var d: float = pos.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = p
	if best_d < 1e17:
		return best
	return _snap_world_pos(pos)

func _clear_poi_markers() -> void:
	for c in get_children():
		if c is PoiMarker:
			c.queue_free()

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
	_village_accum = 0.0
	human_anger = 0
	_human_anger_decay_acc = 0.0

func _spawn_villages() -> void:
	# 4 деревни на 112×84: 2 луговых, 1 богатый придорожный хутор, 1 лесная заимка.
	var defs: Array = [
		{"type": "meadow", "rich": false, "peasants": 4, "t": 0.25},
		{"type": "meadow", "rich": false, "peasants": 4, "t": 0.44},
		{"type": "old_road", "rich": true, "peasants": 5, "t": 0.62},
		{"type": "dark_forest", "rich": false, "peasants": 3, "t": 0.80},
	]
	for i in range(defs.size()):
		var d: Dictionary = defs[i]
		var placed: bool = _try_place_village(i, str(d["type"]), bool(d["rich"]), int(d["peasants"]), float(d["t"]))
		if not placed and str(d["type"]) != "meadow":
			# Если нужного биома рядом с маршрутом нет — пробуем обычный луговой хутор.
			placed = _try_place_village(i, "meadow", false, int(d["peasants"]), float(d["t"]))
		if not placed:
			inc_stat("village_skipped")
			record_world_event("village_skipped", {"index": i, "type": str(d["type"])})

func _route_sample(t: float, pts: PackedVector2Array) -> Array:
	if pts.is_empty():
		return [Vector2.ZERO, Vector2(1, 0)]
	var total: float = 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	if total <= 0.001:
		return [pts[0], Vector2(1, 0)]
	var want: float = total * clampf(t, 0.0, 1.0)
	var acc: float = 0.0
	for i in range(1, pts.size()):
		var seg: float = pts[i - 1].distance_to(pts[i])
		if acc + seg >= want:
			var frac: float = (want - acc) / maxf(seg, 0.001)
			return [pts[i - 1].lerp(pts[i], frac), (pts[i] - pts[i - 1]).normalized()]
		acc += seg
	return [pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()]

func _try_place_village(index: int, vtype: String, rich: bool, peasants: int, t_base: float) -> bool:
	if map == null:
		return false
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(map.map_seed) + 5555 + index * 131
	var sc: float = _world_scale()
	var start_w: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	var finish_w: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	var route_pts: PackedVector2Array = map.get_path_world(start_w, finish_w)
	var side_base: float = 1.0 if index % 2 == 0 else -1.0
	for attempt in range(360):
		var t: float = clampf(t_base + rng.randf_range(-0.07, 0.07), 0.08, 0.92)
		var lat: float = rng.randf_range(9.0, 14.0) * float(tile_size)
		var side: float = side_base if attempt < 240 else (-side_base)
		if attempt >= 300:
			lat = rng.randf_range(12.0, 20.0) * float(tile_size)
			t = clampf(t_base + rng.randf_range(-0.15, 0.15), 0.08, 0.92)
		var along: float = rng.randf_range(-2.5, 2.5) * float(tile_size)
		var sample: Array = _route_sample(t, route_pts)
		var base: Vector2 = sample[0]
		var dir: Vector2 = sample[1]
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var center_cell: Vector2i = map.world_to_grid(base + perp * side * lat + dir * along)
		# Не ставим вплотную к периметру стен.
		if center_cell.x < 7 or center_cell.y < 6 or center_cell.x > map.map_width - 8 or center_cell.y > map.map_height - 7:
			continue
		var center_world: Vector2 = map.grid_to_world(center_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
		if center_world.distance_to(start_w) < 260.0 * sc or center_world.distance_to(finish_w) < 170.0 * sc:
			continue
		var biome_here: String = map.get_biome_at_cell(center_cell)
		if vtype == "old_road":
			# Придорожный богатый хутор: подходит луг или старая дорога рядом с трактом.
			if biome_here != "meadow" and biome_here != "old_road":
				continue
		elif biome_here != vtype:
			continue
		var too_close: bool = false
		for l: Variant in lairs:
			if is_instance_valid(l) and l.alive and center_world.distance_to(l.global_position) < 200.0 * sc:
				too_close = true
				break
		if too_close:
			continue
		for vv: Variant in villages:
			if is_instance_valid(vv) and center_world.distance_to(vv.global_position) < 260.0 * sc:
				too_close = true
				break
		if too_close:
			continue
		var v: Village = Village.new()
		v.name = "Village_%d" % (index + 1)
		v.village_id = index + 1
		v.village_type = vtype
		v.is_rich = rich
		v.map = map
		v.world = self
		v.display_name_ru = _village_name_ru(index, vtype)
		if not v.plan_layout(center_cell, map, rng):
			v.free()
			continue
		add_child(v)
		v.global_position = center_world
		v.setup_villagers(peasants, true)
		villages.append(v)
		inc_stat("villages_spawned")
		record_world_event("village_spawned", {
			"village_id": v.village_id, "name": v.display_name_ru, "type": vtype, "rich": rich,
			"x": center_world.x, "y": center_world.y, "houses": v.house_offsets.size(),
			"gardens": v.garden_offsets.size(), "villagers": v.villagers.size(),
		})
		return true
	return false

func _village_name_ru(index: int, vtype: String) -> String:
	var names: Array[String] = ["Зелёные Холмы", "Тихий Брод", "Старый Тракт", "Тёмная Чаща", "Светлый Лог", "Медвежий Угол"]
	var base: String = str(Village.VILLAGE_TYPE_NAMES.get(vtype, "Деревня"))
	return "%s «%s»" % [base, names[index % names.size()]]

func get_villages() -> Array:
	return villages.filter(func(v): return is_instance_valid(v) and not v.is_queued_for_deletion())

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
	_village_accum += delta
	if _village_accum < 0.1:
		return
	var dt: float = _village_accum
	_village_accum = 0.0
	for v: Variant in get_villages():
		if is_instance_valid(v) and v.has_method("tick"):
			v.tick(dt)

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
	record_world_event("village_state_change", {"village_id": int(v.village_id), "name": v.display_name_ru, "old_state": old_state, "new_state": new_state})

func notify_village_loot(v: Node, goblin: Node, result: Dictionary) -> void:
	if v == null or not is_instance_valid(v):
		return
	inc_stat("village_building_looted")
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
	inc_stat("village_looted")
	_last_looted_village_pos = v.global_position
	record_world_event("village_looted", {"village_id": int(v.village_id), "name": v.display_name_ru, "x": v.global_position.x, "y": v.global_position.y, "anger": human_anger})
	_show_note("%s разграблена! Она восстановится через некоторое время." % v.display_name_ru)

func notify_villager_killed(v: Node, villager: Node, attacker: Node) -> void:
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
	if v != null and is_instance_valid(v):
		_show_note("%s: житель убит! Злость людей +%d." % [v.display_name_ru, anger_gain])

func notify_village_recovered(v: Node) -> void:
	if v == null or not is_instance_valid(v):
		return
	inc_stat("village_recovered")
	record_world_event("village_recovered", {"village_id": int(v.village_id), "name": v.display_name_ru, "x": v.global_position.x, "y": v.global_position.y, "villagers": v._alive_count()})
	_show_note("%s восстановлена и снова готова дать отпор." % v.display_name_ru)

func _place_village_raid_marker(v: Node) -> void:
	if phase != GamePhase.PLAYING or v == null or not is_instance_valid(v):
		return
	var type: Stimulus.StimulusType = Stimulus.StimulusType.VILLAGE_RAID
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return
	if _count_active_stimuli(type) >= int(stim_max_active.get(type, 99)):
		_show_note("Лимит меток грабежа")
		return
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return
	if not v.has_loot():
		_show_note("В деревне пока нечего грабить — она восстанавливается")
		return
	for ex: Variant in stimuli:
		if not is_instance_valid(ex) or ("taken" in ex and ex.taken):
			continue
		if "stimulus_type" in ex and int(ex.stimulus_type) == int(type) and "target_village" in ex and int(ex.target_village) == int(v.village_id):
			_show_note("На эту деревню уже есть метка грабежа")
			return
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
	record_world_event("village_raid_marked", {"stim_id": s.name, "village_id": int(v.village_id), "name": v.display_name_ru, "cost": cost})
	_poke_goblins()
	_show_note("Гоблинам указано разграбить «%s» (-%dg)" % [v.display_name_ru, cost])

func _clear_punitive_marker() -> void:
	if _punitive_marker != null and is_instance_valid(_punitive_marker):
		_punitive_marker.queue_free()
	_punitive_marker = null

func _update_punitive(delta: float) -> void:
	_punitive_cooldown = maxf(0.0, _punitive_cooldown - delta)
	if _punitive_squad != null and not is_instance_valid(_punitive_squad):
		_punitive_squad = null
	if _punitive_squad != null:
		return
	if _punitive_warning_timer > 0.0:
		_punitive_warning_timer -= delta
		if _punitive_marker != null and is_instance_valid(_punitive_marker) and _punitive_marker.has_method("update_timer"):
			_punitive_marker.update_timer(delta, maxf(0.0, _punitive_warning_timer))
		if _punitive_warning_timer <= 0.0:
			_spawn_punitive_expedition()
		return
	if _punitive_cooldown <= 0.0 and human_anger >= PUNITIVE_ANGER_THRESHOLD:
		_begin_punitive_alert()

func _edge_name_ru(edge: String) -> String:
	match edge:
		"W": return "запад"
		"E": return "восток"
		"N": return "север"
		"S": return "юг"
	return edge

func _pick_punitive_entry(target_pos: Vector2) -> Dictionary:
	if map == null:
		return {}
	var w: int = map.map_width
	var h: int = map.map_height
	var c: Vector2i = map.world_to_grid(target_pos)
	var min_x: int = 3
	var max_x: int = w - 4
	var min_y: int = 3
	var max_y: int = h - 4
	var cx: int = clampi(c.x, min_x, max_x)
	var cy: int = clampi(c.y, min_y, max_y)
	var candidates: Array = [
		{"edge": "W", "cell": Vector2i(min_x, cy)},
		{"edge": "E", "cell": Vector2i(max_x, cy)},
		{"edge": "N", "cell": Vector2i(cx, min_y)},
		{"edge": "S", "cell": Vector2i(cx, max_y)},
	]
	var sc: Vector2i = map.start_cell
	var start_edges: Array = []
	if float(sc.x) < float(w) * 0.3:
		start_edges.append("W")
	elif float(sc.x) > float(w) * 0.7:
		start_edges.append("E")
	if float(sc.y) < float(h) * 0.3:
		start_edges.append("N")
	elif float(sc.y) > float(h) * 0.7:
		start_edges.append("S")
	var best: Dictionary = {}
	var best_score: float = 1e12
	var best_connected: Dictionary = {}
	var best_connected_score: float = 1e12
	var best_target_connected: Dictionary = {}
	var best_target_connected_score: float = 1e12
	var king_pos: Vector2 = Vector2.ZERO
	var have_king: bool = king != null and is_instance_valid(king)
	if have_king:
		king_pos = (king as Node2D).global_position
	var can_path: bool = map.has_method("get_path_world")
	for cand: Variant in candidates:
		var cd: Dictionary = cand
		var cell: Vector2i = map.find_nearest_walkable(cd["cell"], 28)
		if cell.x < 0:
			continue
		var pos: Vector2 = map.grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
		var score: float = target_pos.distance_to(pos)
		if start_edges.has(str(cd["edge"])):
			score *= 1.8
		var to_target_ok: bool = true
		var to_main_ok: bool = true
		if can_path:
			to_target_ok = not map.get_path_world(pos, target_pos).is_empty()
			if have_king:
				to_main_ok = not map.get_path_world(pos, king_pos).is_empty()
			else:
				to_main_ok = to_target_ok
		if score < best_score:
			best_score = score
			best = {"edge": str(cd["edge"]), "pos": pos}
		if to_main_ok:
			if score < best_connected_score:
				best_connected_score = score
				best_connected = {"edge": str(cd["edge"]), "pos": pos}
			if to_target_ok and score < best_target_connected_score:
				best_target_connected_score = score
				best_target_connected = {"edge": str(cd["edge"]), "pos": pos}
	# Вход должен быть связан с основной частью карты (где король/маршрут),
	# чтобы отряд не появлялся в изолированной области. Если цель недостижима,
	# всё равно выбираем связанный с королём вход — цель обработается как недоступная.
	if not best_target_connected.is_empty():
		return best_target_connected
	if not best_connected.is_empty():
		return best_connected
	return best

func _nearest_edge_point(pos: Vector2) -> Vector2:
	if map == null:
		return pos
	var w: int = map.map_width
	var h: int = map.map_height
	var c: Vector2i = map.world_to_grid(pos)
	var min_x: int = 3
	var max_x: int = w - 4
	var min_y: int = 3
	var max_y: int = h - 4
	var cx: int = clampi(c.x, min_x, max_x)
	var cy: int = clampi(c.y, min_y, max_y)
	var cells: Array = [Vector2i(min_x, cy), Vector2i(max_x, cy), Vector2i(cx, min_y), Vector2i(cx, max_y)]
	var best: Vector2 = pos
	var best_d: float = 1e12
	for cell0: Variant in cells:
		var cell: Vector2i = map.find_nearest_walkable(cell0, 28)
		if cell.x < 0:
			continue
		var ep: Vector2 = map.grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
		var d: float = pos.distance_to(ep)
		if d < best_d:
			best_d = d
			best = ep
	return best

func pick_punitive_exit_point(pos: Vector2) -> Vector2:
	return _nearest_edge_point(pos)

func _begin_punitive_alert() -> void:
	if _punitive_warning_timer > 0.0 or _punitive_marker != null:
		return
	var target_pos: Vector2 = _last_looted_village_pos
	if target_pos == Vector2.ZERO and king != null and is_instance_valid(king):
		target_pos = king.global_position
	var entry: Dictionary = _pick_punitive_entry(target_pos)
	if entry.is_empty():
		_punitive_cooldown = 5.0
		return
	_punitive_entry_pos = entry.get("pos", Vector2.ZERO)
	_punitive_entry_edge = str(entry.get("edge", ""))
	_punitive_warning_timer = PUNITIVE_WARNING_TIME
	_clear_punitive_marker()
	_punitive_marker = PunitiveMarkerScript.new()
	_punitive_marker.name = "PunitiveWarningMarker"
	add_child(_punitive_marker)
	_punitive_marker.setup(_punitive_entry_pos, _punitive_entry_edge, PUNITIVE_WARNING_TIME)
	inc_stat("punitive_squad_approaching")
	record_world_event("punitive_squad_approaching", {
		"wave": _punitive_wave + 1, "edge": _punitive_entry_edge,
		"x": _punitive_entry_pos.x, "y": _punitive_entry_pos.y,
		"delay": PUNITIVE_WARNING_TIME, "anger": human_anger,
	})
	_show_note("Король людей шлёт карательный отряд! Край: %s, через %d с." % [_edge_name_ru(_punitive_entry_edge), int(PUNITIVE_WARNING_TIME)])

func get_punitive_search_goals() -> Array:
	var goals: Array = []
	if _last_looted_village_pos != Vector2.ZERO:
		goals.append(_last_looted_village_pos)
	for v: Variant in get_villages():
		if not is_instance_valid(v):
			continue
		if int(v.looted_cycles) > 0 and (v as Node2D).global_position.distance_to(_last_looted_village_pos) > 40.0:
			goals.append((v as Node2D).global_position)
	if camp != null and is_instance_valid(camp) and ("active" in camp) and bool(camp.active):
		goals.append((camp as Node2D).global_position)
	if king != null and is_instance_valid(king):
		goals.append(king.global_position)
	if goals.is_empty() and king != null and is_instance_valid(king):
		goals.append(king.global_position)
	return goals

func _spawn_punitive_expedition() -> void:
	_clear_punitive_marker()
	if map == null or _punitive_entry_pos == Vector2.ZERO:
		_punitive_cooldown = 5.0
		return
	var next_wave: int = _punitive_wave + 1
	var squad: HumanSquad = HumanSquadScript.new()
	squad.name = "PunitiveSquad_%d" % next_wave
	add_child(squad)
	squad.setup(self, map, king, next_wave, get_punitive_search_goals(), _punitive_entry_pos)
	_punitive_squad = squad
	_punitive_wave = next_wave
	_punitive_warning_timer = 0.0
	_punitive_entry_pos = Vector2.ZERO
	_punitive_entry_edge = ""
	inc_stat("punitive_squad_called")
	record_world_event("punitive_squad_called", {
		"wave": next_wave, "units": squad.units.size(), "x": squad.global_position.x, "y": squad.global_position.y,
		"anger": human_anger, "leadership_level": int(squad.units[0].level) if not squad.units.is_empty() else 0,
	})
	_show_note("Карательный отряд короля людей вошёл на карту! (волна %d)" % next_wave)

func notify_punitive_squad_ended(squad: Node, result: String) -> void:
	if squad == null or not is_instance_valid(squad):
		return
	var wave_n: int = int(squad.wave) if "wave" in squad else _punitive_wave
	if result == "defeated":
		inc_stat("punitive_squad_defeated")
		add_gold(PUNITIVE_REWARD_GOLD)
		for g: Variant in get_goblins():
			if is_instance_valid(g) and g.has_method("gain_exp") and g.global_position.distance_to(squad.global_position) <= 520.0:
				g.gain_exp(PUNITIVE_XP_REWARD)
		add_human_anger(-50, "punitive_squad_defeated")
		_show_note("Карательный отряд разбит! +%d зол. в казну, злость людей снижена." % PUNITIVE_REWARD_GOLD)
	else:
		inc_stat("punitive_squad_withdrew")
		add_human_anger(-25, "punitive_squad_withdrew")
		_show_note("Карательный отряд ушёл ни с чем. Люди остывают.")
	_punitive_cooldown = PUNITIVE_COOLDOWN
	# Ссылку не обнуляем: отряд ещё отступает и должен быть очищен миром или
	# уведомить через notify_punitive_squad_finished после фактического удаления.
	record_world_event("punitive_squad_ended", {"wave": wave_n, "result": result, "anger": human_anger, "cooldown": PUNITIVE_COOLDOWN})

func notify_punitive_squad_finished(squad: Node) -> void:
	if _punitive_squad == squad:
		_punitive_squad = null

func _punitive_status_text() -> String:
	if _punitive_squad != null and is_instance_valid(_punitive_squad):
		if _punitive_squad.has_method("is_combat_active") and not bool(_punitive_squad.is_combat_active()):
			return "отряд отступает"
		return "отряд на карте"
	if _punitive_warning_timer > 0.0:
		return "подход через %d с (край: %s)" % [int(ceil(_punitive_warning_timer)), _edge_name_ru(_punitive_entry_edge)]
	if _punitive_cooldown > 0.0 and human_anger >= PUNITIVE_ANGER_THRESHOLD:
		return "люди остывают (%d с)" % int(ceil(_punitive_cooldown))
	return "—"

func pressure_hp_mult(level: int) -> float:
	if level <= 0:
		return 1.0
	# Смягчённый рост HP врагов под давлением (P1: 0.025 -> 0.018), чтобы длинные прогоны не вымирали.
	return 1.0 + minf(float(level) * 0.018, 1.2)


func _spawn_enemy(type: Enemy.EnemyType, pos: Vector2) -> void:
	sim_stats["enemy_spawned"] = int(sim_stats.get("enemy_spawned",0)) + 1
	var e: Enemy = Enemy.new()
	e.enemy_type = type
	add_child(e)
	e.global_position = pos
	e.setup(map, king, self)
	_configure_enemy_progression(e, 16 + int(type) * 3)
	# Плавная эскалация, рассчитанная на час+: не взлетает за первые 10 минут.
	# Множители живут в Enemy и сохраняются при level-up (_recalc_stats).
	if world_pressure_level > 0:
		e.hp_mult = pressure_hp_mult(world_pressure_level)
		e.dmg_mult = 1.0 + minf(float(world_pressure_level) * 0.012, 0.55)
		e._recalc_stats()
		e.hp = e.max_hp
	enemies.append(e)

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

func _clear_enemies() -> void:
	for e: Variant in enemies:
		if is_instance_valid(e):
			if "alive" in e:
				e.alive = false
			e.queue_free()
	enemies.clear()

func _clear_stimuli() -> void:
	for s: Variant in stimuli:
		if is_instance_valid(s):
			if "taken" in s:
				s.taken = true
			s.queue_free()
	stimuli.clear()

func _refresh_hud() -> void:
	if info_label == null or king == null or map == null:
		return
	var carriers := king.attached_carriers
	var dist := 0.0
	if king.has_target:
		dist = king.global_position.distance_to(king.target_position)
	var gc: Array = _count_goblins()
	var ec: Array = _count_enemies()
	var lairs_alive: int = 0
	var bound_total: int = 0
	for l: Variant in lairs:
		if not is_instance_valid(l): continue
		if l.alive:
			lairs_alive += 1
			bound_total += int(l.get_bound_count())
	var camp_txt := "нет"
	if camp != null and is_instance_valid(camp):
		camp_txt = "ур.%d палатки:%d крысы:%d/%d" % [camp.get_level(), camp.tents.size(), camp.get_vermin_count(), int(Camp.CONFIG["max_rats_total"])]
	var avg_mot: float = _avg_carry_motivation()
	var blocker: String = _stretcher_blocker_reason(avg_mot)
	var cd_h: int = int(ceil(float(stim_cd_left.get(Stimulus.StimulusType.FOOD, 0.0))))
	var cd_b: int = int(ceil(float(stim_cd_left.get(Stimulus.StimulusType.DRUM, 0.0))))
	var cd_v: int = int(ceil(float(stim_cd_left.get(Stimulus.StimulusType.WHIP, 0.0))))
	var cd_t: int = int(ceil(float(stim_cd_left.get(Stimulus.StimulusType.BOUNTY, 0.0))))
	var biome := "meadow"
	var biome_ru := "Луг"
	if map != null and map.has_method("get_biome_at_world"):
		biome = map.get_biome_at_world(king.global_position)
		biome_ru = map.get_biome_name_ru(biome) if map.has_method("get_biome_name_ru") else biome
	var leaders_n: int = 0
	for g: Variant in get_goblins():
		if is_instance_valid(g) and ("is_leader" in g) and bool(g.is_leader):
			leaders_n += 1
	info_label.text = "Король гоблинов (прототип)\n" \
		+ "HP короля: %d/%d | Казна: %d | Носильщики: %d/%d (нужно %d)\n" % [king.hp, king.max_hp, gold, carriers, king.max_carriers, king.carriers_needed] \
		+ "Средняя мотивация: %d%% | Статус: %s | Давление: %d | Биом: %s\n" % [int(avg_mot), blocker, world_pressure_level, biome_ru] \
		+ "Отряд: %d/%d | Павшие: %d | Лидеры: %d/%d | Оживление: Z\n" % [get_goblins().size(), MAX_GOBLINS, fallen_goblins.size(), leaders_n, MAX_LEADERS] \
		+ "Гоблины П/В/Л/Б: %d/%d/%d/%d | Враги К/Л/Бр/Каб/Паук/Рейд: %d/%d/%d/%d/%d/%d\n" % [gc[0],gc[1],gc[2],gc[3], ec[0],ec[1],ec[2],ec[3],ec[4],ec[5]] \
		+ "Логова: %d живых | Привязано: %d | Враги (автолимит): %d/%d\n" % [lairs_alive, bound_total, get_enemies().size(), global_auto_enemy_cap()] \
		+ "Стоянка: %s\n" % camp_txt \
		+ "Злость людей: %d/%d (%s) | Деревни: %d | Каратели: %s | T по деревне — грабёж\n" % [human_anger, HUMAN_ANGER_MAX, _human_anger_label(), get_villages().size(), _punitive_status_text()] \
		+ "КД: Еда%d Барабан%d Кнут%d Награда%d | Цель: %s  Дист: %d  Seed: %d | Дебаг:%s" % [cd_h, cd_b, cd_v, cd_t, ("есть" if king.has_target else "нет"), int(dist), map.map_seed, ("ВКЛ" if debug_draw else "выкл")]
	if hud_note != "":
		info_label.text += "\n" + hud_note
	if revive_panel != null and revive_panel.visible:
		_refresh_revive_ui()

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
		return "мало мотивации (дай еду/барабан/кнут)"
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
	if king:
		camera.global_position = king.global_position
		# Карта рисуется одной статичной текстурой и следует за камерой сама — queue_redraw не нужен.

func _is_fullscreen() -> bool:
	var mode: int = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _set_fullscreen(enabled: bool) -> void:
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_show_note("Полноэкранный режим (Esc — выйти)")
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_show_note("Оконный режим (Esc)")


func _exit_fullscreen() -> void:
	if _is_fullscreen():
		_set_fullscreen(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("set_target"):
		if phase == GamePhase.PLAYING:
			_set_target_at(get_global_mouse_position())

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom * 1.1).clamp(Vector2(0.4, 0.4), Vector2(3, 3))
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom / 1.1).clamp(Vector2(0.4, 0.4), Vector2(3, 3))
			elif mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
				var world_pos: Vector2 = get_global_mouse_position()
				if phase == GamePhase.PLAYING and king != null and world_pos.distance_to(king.global_position) < 40.0:
					_king_rally_boost()
			elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.double_click:
				var world_pos: Vector2 = get_global_mouse_position()
				var gob_clicked := _try_select_goblin(world_pos)
				if phase != GamePhase.PLAYING:
					return
				if poi_spawn_mode != "":
					_spawn_poi_at(world_pos, poi_spawn_mode)
					_set_poi_spawn_mode("")
				elif not gob_clicked:
					var marker := _find_reward_marker_near_point(world_pos, 24.0)
					if marker != null:
						if mb.ctrl_pressed:
							_cancel_reward_marker(marker)
						else:
							_boost_reward_marker(marker)

	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.physical_keycode:
			KEY_R: _regenerate()
			KEY_SPACE:
				_toggle_debug_draw()
			KEY_F3:
				_toggle_debug_draw()
			KEY_C:
				if phase == GamePhase.PLAYING: king.attach_carrier()
			KEY_X:
				if phase == GamePhase.PLAYING: king.detach_carrier()
			KEY_G:
				if phase == GamePhase.PLAYING: _place_stimulus_at(get_global_mouse_position(), Stimulus.StimulusType.GOLD)
			KEY_H:
				if phase == GamePhase.PLAYING: _place_stimulus_at(get_global_mouse_position(), Stimulus.StimulusType.FOOD)
			KEY_B:
				if phase == GamePhase.PLAYING: _place_stimulus_at(get_global_mouse_position(), Stimulus.StimulusType.DRUM)
			KEY_V:
				if phase == GamePhase.PLAYING: _place_stimulus_at(get_global_mouse_position(), Stimulus.StimulusType.WHIP)
			KEY_1:
				if phase == GamePhase.PLAYING: _try_spawn_goblin_paid(Goblin.GoblinType.PEON)
			KEY_2:
				if phase == GamePhase.PLAYING: _try_spawn_goblin_paid(Goblin.GoblinType.WARRIOR)
			KEY_3:
				if phase == GamePhase.PLAYING: _try_spawn_goblin_paid(Goblin.GoblinType.ARCHER)
			KEY_4:
				if phase == GamePhase.PLAYING: _try_spawn_goblin_paid(Goblin.GoblinType.DRUMMER)
			KEY_7:
				if phase == GamePhase.PLAYING: _spawn_enemy(Enemy.EnemyType.RAT, _mouse_world_snapped())
			KEY_8:
				if phase == GamePhase.PLAYING: _spawn_enemy(Enemy.EnemyType.ARCHER, _mouse_world_snapped())
			KEY_9:
				if phase == GamePhase.PLAYING: _spawn_enemy(Enemy.EnemyType.BRUTE, _mouse_world_snapped())
			KEY_T:
				if phase == GamePhase.PLAYING: _place_attack_bounty_at(get_global_mouse_position())
			KEY_E:
				if phase == GamePhase.PLAYING: _place_explore_reward_at(get_global_mouse_position())
			KEY_U:
				if phase != GamePhase.PLAYING:
					_show_note("Игра окончена (R - рестарт)")
					return
				upgrades_open = not upgrades_open
				if upgrades_panel != null:
					upgrades_panel.visible = upgrades_open
				_refresh_upgrades_ui()
			KEY_Z:
				_toggle_revive_panel()
			KEY_L:
				_toggle_selected_leader()
			KEY_ESCAPE:
				_exit_fullscreen()
			KEY_F11:
				_set_fullscreen(not _is_fullscreen())

func _toggle_debug_draw() -> void:
	debug_draw = not debug_draw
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
	var world_pos: Vector2 = get_global_mouse_position()
	var cell: Vector2i = map.world_to_grid(world_pos)
	if map.is_walkable(cell):
		return world_pos
	var tc: Vector2i = map.find_nearest_walkable(cell)
	if tc == Vector2i(-1,-1):
		return king.global_position
	return map.grid_to_world(tc) + Vector2(tile_size/2.0, tile_size/2.0)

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

func _place_stimulus_at(world_pos: Vector2, type: Stimulus.StimulusType) -> void:
	if phase != GamePhase.PLAYING:
		return
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return
	if stim_max_active.has(type):
		var max_active: int = int(stim_max_active[type])
		if _count_active_stimuli(type) >= max_active:
			_show_note("Лимит активных стимулов этого типа")
			return
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return
	var snapped := _snap_world_pos(world_pos)
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = type
	s.global_position = snapped
	# Some stimuli expire
	match type:
		Stimulus.StimulusType.WHIP:
			s.lifetime = 6.0
			s.radius = 220.0
		Stimulus.StimulusType.DRUM:
			s.lifetime = 12.0
			s.radius = 260.0
		Stimulus.StimulusType.FOOD:
			s.lifetime = 20.0
			s.radius = 220.0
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
	add_child(s)
	stimuli.append(s)
	record_noise(snapped, 350.0, "stimulus")
	record_world_event("place_stimulus", {"type": str(type), "x": snapped.x, "y": snapped.y, "cost": cost, "id": s.name, "lure": s.is_lure})
	economy.spend(cost)
	stim_cd_left[type] = float(stim_cooldowns.get(type, 0.0))
	_poke_goblins()

func _count_active_stimuli(type: Stimulus.StimulusType) -> int:
	var n: int = 0
	for s: Variant in stimuli:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		if "stimulus_type" in s and int(s.stimulus_type) == int(type):
			# Природные/трофейные ресурсы не считаются против лимита игрока
			if ("is_loot" in s) and s.is_loot:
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
	_log("cancel_reward refund=%d type=%s" % [refund, str(marker.stimulus_type) if "stimulus_type" in marker else "?"])
	record_world_event("reward_cancelled", {"type": str(marker.stimulus_type) if "stimulus_type" in marker else "?", "refund": refund, "stim_id": str(marker.name)})
	_show_note("Награда отменена (+%dg в казну)" % refund)

func _place_attack_bounty_at(world_pos: Vector2) -> void:
	_log("place_attack_bounty_at %s" % str(world_pos))
	record_world_event("intent_bounty_place", {"x": world_pos.x, "y": world_pos.y})
	if phase != GamePhase.PLAYING:
		return
	var village_near: Node = _find_village_near_point(world_pos, 80.0)
	if village_near != null:
		_place_village_raid_marker(village_near)
		return
	var type: Stimulus.StimulusType = Stimulus.StimulusType.BOUNTY
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return
	if _count_active_stimuli(type) >= int(stim_max_active.get(type, 99)):
		_show_note("Лимит наград за атаку")
		return
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return
	var lair: Node = _find_lair_near_point(world_pos, 32.0)
	if lair != null:
		for ex: Variant in stimuli:
			if not is_instance_valid(ex): continue
			if "taken" in ex and ex.taken: continue
			if "stimulus_type" in ex and int(ex.stimulus_type) == int(Stimulus.StimulusType.BOUNTY):
				if "target_lair" in ex and int(ex.target_lair) == int(lair.lair_id):
					_show_note("На это логово уже есть награда")
					return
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
		return
	var enemy: Node = _find_enemy_near_point(world_pos, 50.0)
	if enemy == null:
		_show_note("Кликни по врагу или логову для награды")
		return
	# prevent duplicate bounty on same enemy
	for ex: Variant in stimuli:
		if not is_instance_valid(ex): continue
		if "taken" in ex and ex.taken: continue
		if "stimulus_type" in ex and int(ex.stimulus_type) == int(Stimulus.StimulusType.BOUNTY):
			if "target_enemy" in ex and ex.target_enemy == enemy:
				_show_note("На этого врага уже есть награда")
				return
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

func _place_explore_reward_at(world_pos: Vector2) -> void:
	_log("place_explore_reward_at %s" % str(world_pos))
	record_world_event("intent_explore_place", {"x": world_pos.x, "y": world_pos.y})
	if phase != GamePhase.PLAYING:
		return
	var type: Stimulus.StimulusType = Stimulus.StimulusType.EXPLORE
	var cost: int = int(stim_costs.get(type, 0))
	var cd: float = float(stim_cd_left.get(type, 0.0))
	if cd > 0.0:
		_show_note("Кулдаун: %.1fс" % cd)
		return
	if _count_active_stimuli(type) >= int(stim_max_active.get(type, 99)):
		_show_note("Лимит флагов разведки")
		return
	if not economy.can_afford(cost):
		_show_note("Не хватает золота (%d)" % cost)
		return
	var snapped := _snap_world_pos(world_pos)
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = type
	s.global_position = snapped
	s.lifetime = -1.0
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

func _poke_goblins() -> void:
	for g: Variant in goblins:
		if is_instance_valid(g):
			g._think_timer = min(g._think_timer, 0.15)

func _regenerate() -> void:
	if run_source == "manual" and not _live_finalized:
		_finalize_live_run("restart")
	_capture_campaign_leaders()
	fallen_goblins.clear()
	revive_open = false
	if revive_panel != null:
		revive_panel.visible = false
	_clear_stimuli(); _clear_goblins(); _clear_enemies(); _clear_poi_markers(); _clear_lairs(); _clear_camp()
	selected_goblin = null
	used_goblin_names.clear()
	poi_spawn_mode = ""
	if lair_mode_label != null:
		lair_mode_label.text = "Логова (кнопка + клик по карте):"
	phase = GamePhase.PLAYING
	if status_label != null:
		status_label.text = ""
		var sp := status_label.get_parent().get_parent() as CanvasItem
		if sp: sp.visible = false
	hud_note = ""; hud_note_timer = 0.0
	economy.reset(START_GOLD)
	owned_king_upgrades.clear()
	upgrades_open = false
	if upgrades_panel != null:
		upgrades_panel.visible = false
	_refresh_upgrades_ui()
	_refresh_revive_ui()
	_init_stim_cooldowns()
	telemetry_log.reset()
	for k in sim_stats.keys():
		sim_stats[k] = 0
	world_pressure_level = 0
	_pressure_timer = 0.0
	_distance_progress = 0.0
	_last_king_pos = Vector2.ZERO
	_world_time = 0.0
	_noises.clear()
	_recent_enemy_deaths.clear()
	_pack_raid_timer = 0.0
	_pack_raid_cooldown = 0.0
	_king_pressure_cd = 0.0
	_cascade_cd = 0.0
	_home_sample_timer = 0.0
	map.map_seed = start_seed if start_seed != 0 else randi()
	map.generate()
	_spawn_stones()
	var start_world: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	king.global_position = start_world
	_camp_anchor_pos = start_world
	_camp_distance_ref = 0.0
	king.max_hp = 100
	king.hp = king.max_hp
	king.under_attack_timer = 0.0
	king.speed_boost_timer = 0.0
	king._regen_timer = 0.0
	king.clear_target(); king.detach_all(); king.set_map(map)
	_spawn_initial_goblins(); _spawn_initial_enemies()
	_center_camera_on_king(); _refresh_hud()
	_log("RESET seed=%d" % map.map_seed)
	if run_source == "manual":
		_init_live_session()

func _process(delta: float) -> void:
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
	if hud_note_timer > 0.0:
		hud_note_timer -= delta
		if hud_note_timer <= 0.0:
			hud_note = ""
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
					_live_checkpoint_acc = 0.0
					_write_live_run(false, "checkpoint")
		_update_world_pressure(delta)
		_update_lairs(delta)
		_update_camp(delta)
		_update_villages(delta)
		_update_human_anger(delta)
		_update_punitive(delta)
		_update_world_automation(delta)
		_check_win_lose()
	# Debug-оверлеи перерисовываются только по явному переключению/изменению состояния,
	# а не каждый кадр: постоянный queue_redraw всех юнитов был главным источником лагов.
	# HUD/инспектор обновляем 5 раз в секунду, а не каждый кадр (важно для часа+).
	_ui_refresh_timer -= delta
	if _ui_refresh_timer <= 0.0:
		_ui_refresh_timer = 0.2
		_refresh_hud()
		_update_goblin_info()
	# Avoid per-frame redraw spam; map is static, king redraws on changes
	# (debug redraw kept manual/light)

func _init_stim_cooldowns() -> void:
	stim_cd_left.clear()
	for k in stim_cooldowns.keys():
		stim_cd_left[k] = 0.0

func _update_stim_cooldowns(delta: float) -> void:
	for k in stim_cd_left.keys():
		stim_cd_left[k] = maxf(0.0, float(stim_cd_left[k]) - delta)

func _update_world_pressure(delta: float) -> void:
	if king == null or not is_instance_valid(king): return
	# track progress distance (rewards movement slightly, but pressure still grows over time)
	var moved := king.global_position.distance_to(_last_king_pos)
	if _last_king_pos != Vector2.ZERO:
		_distance_progress += moved
	_last_king_pos = king.global_position
	_pressure_timer += delta
	# Долгий прогон: интервал плавно растёт, чтобы давление не захлёстывало за час
	var interval := _pressure_interval + minf(75.0, float(world_pressure_level) * 3.0)
	if king.has_target and king.can_move():
		interval += 10.0
	if _pressure_timer < interval:
		return
	_pressure_timer = 0.0
	world_pressure_level += 1
	record_world_event("pressure_up", {"level": world_pressure_level, "dist": _distance_progress})
	_show_note("Мир становится опаснее (уровень %d)" % world_pressure_level)
	_spawn_pressure_wave()

func _spawn_biome_resources() -> void:
	if map == null: return
	var rng := RandomNumberGenerator.new()
	rng.seed = map.map_seed + 9090
	var res_n: int = mini(6, int(round(2.0 * _world_scale())))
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
	var inh_n: int = mini(6, int(round(2.0 * _world_scale())))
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

func _world_scale() -> float:
	if map == null:
		return 1.0
	return maxf(maxf(1.0, float(map.map_width) / 64.0), float(map.map_height) / 48.0)

func global_auto_enemy_cap() -> int:
	# Для часового прогона и выросшей карты: кап растёт с давлением и площадью, но ограничен для FPS
	var from_pressure: int = mini(48, world_pressure_level)
	var from_map: int = int(round((_world_scale() - 1.0) * 24.0))
	var cap: int = BASE_GLOBAL_AUTO_ENEMY_CAP + from_pressure + from_map
	if _world_scale() >= 1.5:
		cap = int(ceil(float(cap) * 1.25))
	return mini(140, cap)

func _can_auto_spawn_enemy() -> bool:
	return get_enemies().size() < global_auto_enemy_cap()

func _update_lairs(delta: float) -> void:
	lairs = lairs.filter(func(l): return is_instance_valid(l))
	for l: Variant in lairs:
		if l.has_method("tick"):
			l.tick(delta)


func _update_world_automation(delta: float) -> void:
	_pack_raid_cooldown = maxf(0.0, _pack_raid_cooldown - delta)
	_king_pressure_cd = maxf(0.0, _king_pressure_cd - delta)
	_cascade_cd = maxf(0.0, _cascade_cd - delta)
	_update_king_pressure()
	_update_home_metrics(delta)
	if _pack_raid_cooldown <= 0.0 and int(sim_stats.get("pack_formed", 0)) >= 3 and int(sim_stats.get("attack_lair_started", 0)) == 0:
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
	s.lifetime = -1.0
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
		if ("lair" in en) and en.lair != null and is_instance_valid(en.lair) and en.lair.alive:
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
	# Spawn enemies gradually farther/stronger as pressure grows.
	if not _can_auto_spawn_enemy():
		inc_stat("global_cap_blocked")
		record_world_event("global_cap_blocked", {"enemies": get_enemies().size(), "cap": global_auto_enemy_cap(), "source": "pressure"})
		return
	var n := 1
	if world_pressure_level >= 2: n = 2
	if world_pressure_level >= 4: n = 3
	var spawned_meta: Array = []
	var biome_counts: Dictionary = {}
	for i in n:
		var pos := _find_pressure_spawn_pos()
		if pos == Vector2.ZERO:
			continue
		var biome := map.get_biome_at_world(pos) if map != null and map.has_method("get_biome_at_world") else "meadow"
		var t := Enemy.EnemyType.RAT
		var r := randf()
		match biome:
			"dark_forest":
				t = Enemy.EnemyType.FOREST_SPIDER if r < 0.55 else Enemy.EnemyType.ARCHER
			"rocky_ridge":
				t = Enemy.EnemyType.BRUTE if r < 0.45 else Enemy.EnemyType.ROAD_RAIDER
			"old_road":
				t = Enemy.EnemyType.ROAD_RAIDER if r < 0.6 else Enemy.EnemyType.RAT
			"bog":
				t = Enemy.EnemyType.FOREST_SPIDER if r < 0.4 else Enemy.EnemyType.RAT
			_:
				t = Enemy.EnemyType.WILD_BOAR if r < 0.25 else Enemy.EnemyType.RAT
		if world_pressure_level >= 3 and randf() < 0.2:
			t = Enemy.EnemyType.BRUTE
		if not _can_auto_spawn_enemy():
			inc_stat("global_cap_blocked")
			record_world_event("global_cap_blocked", {"enemies": get_enemies().size(), "cap": global_auto_enemy_cap(), "source": "pressure"})
			break
		_spawn_enemy(t, pos)
		inc_stat("pressure_wave_enemies")
		biome_counts[biome] = int(biome_counts.get(biome, 0)) + 1
		spawned_meta.append({"type": str(Enemy.EnemyType.keys()[int(t)]), "biome": biome, "x": pos.x, "y": pos.y})
	record_world_event("pressure_wave_spawned", {"level": world_pressure_level, "count": spawned_meta.size(), "biomes": biome_counts, "spawned": spawned_meta})
	# small economy drip so player can respond
	if world_pressure_level % 2 == 0:
		economy.earn(2)

func _find_pressure_spawn_pos() -> Vector2:
	if king == null or not is_instance_valid(king) or map == null:
		return Vector2.ZERO
	var sc := _world_scale()
	for _i in 20:
		var ang := randf() * TAU
		var dist := randf_range(260.0, 520.0) * sc
		var p := king.global_position + Vector2(cos(ang), sin(ang)) * dist
		var cell := map.world_to_grid(p)
		cell = map.find_nearest_walkable(cell)
		if cell.x < 0: continue
		var wp := map.grid_to_world(cell) + Vector2(tile_size/2.0, tile_size/2.0)
		if wp.distance_to(king.global_position) < 220.0 * sc: continue
		return wp
	return Vector2.ZERO

func _show_note(msg: String) -> void:
	hud_note = msg
	hud_note_timer = 1.8
	_log("NOTE: " + msg)

func _cleanup_arrays() -> void:
	stimuli = stimuli.filter(func(s): return is_instance_valid(s))
	goblins = goblins.filter(func(g): return is_instance_valid(g))
	enemies = enemies.filter(func(e): return is_instance_valid(e))
	lairs = lairs.filter(func(l): return is_instance_valid(l) and not l.is_queued_for_deletion())
	villages = villages.filter(func(v): return is_instance_valid(v) and not v.is_queued_for_deletion())

func _check_win_lose() -> void:
	if phase != GamePhase.PLAYING:
		return
	var finish_world: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(tile_size/2.0, tile_size/2.0)
	if king.global_position.distance_to(finish_world) < tile_size * 1.2:
		phase = GamePhase.WON
		_log("WIN")
		_show_status("*** ПОБЕДА: короля донесли! ***\nR — новая карта")
		_finalize_live_run("win")
		return
	if king.hp <= 0:
		phase = GamePhase.LOST
		_log("LOSE")
		_show_status("*** ПОРАЖЕНИЕ: короля потеряли! ***\nR — новая карта")
		_finalize_live_run("loss")

func _show_status(text: String) -> void:
	if status_label == null:
		return
	status_label.text = text
	var panel := status_label.get_parent().get_parent() as CanvasItem
	if panel:
		panel.visible = true

func is_sim_active() -> bool:
	return phase == GamePhase.PLAYING

func _handle_camera_pan(delta: float) -> void:
	var speed: float = 600.0 / camera.zoom.x
	var dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"): dir.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"): dir.x += 1
	if dir != Vector2.ZERO:
		camera.global_position += dir.normalized() * speed * delta

# --- API for goblins/enemies ---
func get_stimuli(kind: String) -> Array:
	var out: Array = []
	for s: Variant in stimuli:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		match kind:
			"gold": if s.stimulus_type == Stimulus.StimulusType.GOLD: out.append(s)
			"food": if s.stimulus_type == Stimulus.StimulusType.FOOD: out.append(s)
			"drum": if s.stimulus_type == Stimulus.StimulusType.DRUM: out.append(s)
			"whip": if s.stimulus_type == Stimulus.StimulusType.WHIP: out.append(s)
			"flag": if s.stimulus_type == Stimulus.StimulusType.FLAG: out.append(s)
			"bounty": if s.stimulus_type == Stimulus.StimulusType.BOUNTY: out.append(s)
			"explore": if s.stimulus_type == Stimulus.StimulusType.EXPLORE: out.append(s)
			"stone": if s.stimulus_type == Stimulus.StimulusType.STONE: out.append(s)
			"village_raid": if s.stimulus_type == Stimulus.StimulusType.VILLAGE_RAID: out.append(s)
	return out

func get_goblins() -> Array:
	return goblins.filter(func(g): return is_instance_valid(g) and (not ("alive" in g) or g.alive))

func get_enemies() -> Array:
	return enemies.filter(func(e): return is_instance_valid(e) and (not ("alive" in e) or e.alive))


func request_enemy_think() -> bool:
	if _enemy_think_budget > 0:
		_enemy_think_budget -= 1
		return true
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

func on_goblin_died(g: Node, attacker: Node = null) -> void:
	sim_stats["goblin_died"] = int(sim_stats.get("goblin_died",0)) + 1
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
	if selected_goblin == g:
		selected_goblin = null
	goblins.erase(g)

func on_enemy_died(e: Node, killer: Node = null) -> void:
	sim_stats["enemy_died"] = int(sim_stats.get("enemy_died",0)) + 1
	var death_type: int = -1
	var death_pos: Vector2 = Vector2.ZERO
	if e != null and is_instance_valid(e):
		record_noise(e.global_position, 300.0, "enemy_death")
		if "enemy_type" in e:
			death_type = int(e.enemy_type)
			death_pos = e.global_position
	enemies.erase(e)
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
			match e.enemy_type:
				Enemy.EnemyType.RAT:
					drop_amount += 1
				Enemy.EnemyType.ARCHER:
					drop_amount += 4
				Enemy.EnemyType.BRUTE:
					drop_amount += 8
				Enemy.EnemyType.WILD_BOAR:
					drop_amount += 2
					# кабан даёт еду
					var food := Stimulus.new()
					food.stimulus_type = Stimulus.StimulusType.FOOD
					food.global_position = e.global_position + Vector2(8, 0)
					food.lifetime = -1.0
					food.radius = 220.0
					food.amount = 1
					food.is_loot = true
					food.name = "DropFood_%d" % _stim_id_seq; _stim_id_seq += 1
					add_child(food); stimuli.append(food)
				Enemy.EnemyType.FOREST_SPIDER:
					drop_amount += 2
				Enemy.EnemyType.ROAD_RAIDER:
					drop_amount += 5
		_spawn_gold_drop(e.global_position, drop_amount)
		# Личная доля убийцы: даже без игрока гоблин получает немного личного золота
		# (копит на таланты, видно в инспекторе и телеметрии).
		if killer != null and is_instance_valid(killer) and killer.has_method("receive_bounty_reward"):
			var kill_gold: int = maxi(1, int(ceil(float(drop_amount) * 0.35)))
			killer.receive_bounty_reward(kill_gold, 0, "kill")
			inc_stat("kill_gold_earned", kill_gold)
	# Attack bounty reward goes to killer
	_claim_kill_bounty_for_enemy(e, killer)
	# EXP is awarded to the killer only (handled in take_damage).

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
		if killer != null and is_instance_valid(killer) and killer.has_method("receive_bounty_reward"):
			var rg: int = int(s.reward_gold) if "reward_gold" in s else 0
			var re: int = int(s.reward_exp) if "reward_exp" in s else 0
			var taken_ok := true
			if s.has_method("take"):
				taken_ok = s.take()
			else:
				s.queue_free()
			if taken_ok:
				killer.receive_bounty_reward(rg, re, "kill")
				spawn_float_text(killer.global_position + Vector2(0, -28), "+%d зол. +%d опыта" % [rg, re], Color(1.0,0.9,0.3))
				_log("bounty_claimed killer=%s reward=%d exp=%d" % [str(killer.goblin_name) if ("goblin_name" in killer) else str(killer), rg, re])
				inc_stat("reward_claimed")
				record_world_event("bounty_claimed", {"by": str(killer.goblin_name) if ("goblin_name" in killer) else str(killer), "by_id": str(killer.get_instance_id()) if killer is Object else "", "gold": rg, "exp": re, "enemy": str(enemy.name) if enemy != null and is_instance_valid(enemy) else "", "enemy_id": str(enemy.get_instance_id()) if enemy != null and is_instance_valid(enemy) else "", "stim_id": str(s.name)})
		else:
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


func _build_upgrades_panel() -> void:
	upgrades_panel = PanelContainer.new()
	upgrades_panel.name = "UpgradesPanel"
	upgrades_panel.set_anchors_preset(Control.PRESET_CENTER)
	upgrades_panel.offset_left = -280
	upgrades_panel.offset_top = -220
	upgrades_panel.offset_right = 280
	upgrades_panel.offset_bottom = 220
	upgrades_panel.visible = false
	hud.add_child(upgrades_panel)

	var margin := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(k, 10)
	upgrades_panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	var title := Label.new()
	title.text = "Прокачка короля (U — закрыть)"
	v.add_child(title)

	upgrades_list = VBoxContainer.new()
	upgrades_list.add_theme_constant_override("separation", 4)
	v.add_child(upgrades_list)

	_refresh_upgrades_ui()

func _refresh_upgrades_ui() -> void:
	if upgrades_list == null:
		return
	for c in upgrades_list.get_children():
		c.queue_free()
	for id in king_upgrades_order:
		var up: Dictionary = king_upgrades[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		upgrades_list.add_child(row)

		var owned: bool = owned_king_upgrades.has(id)
		var can_buy: bool = _can_buy_king_upgrade(id)
		var prereq_ok: bool = _prereqs_ok(id)
		var label := Label.new()
		var status: String = "[КУПЛЕНО]" if owned else ("[%dg]" % int(up["cost"]))
		label.text = "%s %s — %s" % [status, str(up["name"]), str(up["desc"])]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not prereq_ok and not owned:
			label.text += " (нужен предыдущий апгрейд)"
		row.add_child(label)

		var btn := Button.new()
		btn.text = "Купить"
		btn.disabled = owned or not can_buy
		btn.pressed.connect(func(): _buy_king_upgrade(id))
		row.add_child(btn)

func _goblin_type_ru(t: int) -> String:
	match t:
		0: return "Пеон"
		1: return "Носильщик"
		2: return "Воин"
		3: return "Собиратель"
		4: return "Лучник"
		5: return "Барабанщик"
	return "Гоблин"


func _build_revive_panel() -> void:
	revive_panel = PanelContainer.new()
	revive_panel.name = "RevivePanel"
	revive_panel.set_anchors_preset(Control.PRESET_CENTER)
	revive_panel.offset_left = -310
	revive_panel.offset_top = -230
	revive_panel.offset_right = 310
	revive_panel.offset_bottom = 230
	revive_panel.visible = false
	hud.add_child(revive_panel)
	var margin := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(k, 10)
	revive_panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)
	var title := Label.new()
	title.text = "Лазарет: оживление павших (Z — закрыть)"
	v.add_child(title)
	var hint := Label.new()
	hint.text = "Цена растёт с уровнем и талантами; возвращаются вещи, личное золото, камни и таланты."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	revive_list = VBoxContainer.new()
	revive_list.add_theme_constant_override("separation", 4)
	v.add_child(revive_list)
	_refresh_revive_ui()


func _refresh_revive_ui() -> void:
	if revive_list == null:
		return
	for c in revive_list.get_children():
		c.queue_free()
	var alive_n: int = get_goblins().size()
	var live_leaders: int = _live_leaders_count()
	var info := Label.new()
	info.text = "Отряд: %d/%d | Казна: %dg | Лидеры: %d/%d" % [alive_n, MAX_GOBLINS, gold, live_leaders, MAX_LEADERS]
	revive_list.add_child(info)
	if fallen_goblins.is_empty():
		var empty := Label.new()
		empty.text = "Пока никто не погиб."
		revive_list.add_child(empty)
		return
	for i in range(fallen_goblins.size()):
		var idx: int = i
		var snap: Dictionary = fallen_goblins[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		revive_list.add_child(row)
		var lvl: int = int(snap.get("level", 1))
		var tal_src: Variant = snap.get("talents", [])
		var tal_n: int = (tal_src as Array).size() if tal_src is Array else 0
		var cost: int = revive_cost_for(snap)
		var leader_status: String = CampaignScript.revive_leader_status(snap, live_leaders, MAX_LEADERS)
		var leader_tag: String = ""
		if leader_status == CampaignScript.LEADER_DEMOTED:
			leader_tag = " ★лидер (оживёт без статуса: лимит лидеров %d/%d)" % [live_leaders, MAX_LEADERS]
		elif leader_status == CampaignScript.LEADER_ACTIVE:
			leader_tag = " ★лидер"
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "%s — %s, ур.%d, талантов: %d, кошелёк: %dg%s | Оживить: %dg" % [
			str(snap.get("name", "?")), _goblin_type_ru(int(snap.get("type", 0))), lvl, tal_n,
			int(snap.get("personal_gold", 0)), leader_tag, cost
		]
		row.add_child(label)
		var btn := Button.new()
		btn.text = "Оживить"
		btn.disabled = gold < cost or alive_n >= MAX_GOBLINS or phase != GamePhase.PLAYING
		btn.pressed.connect(func(): revive_goblin(idx))
		row.add_child(btn)


func _toggle_revive_panel() -> void:
	if phase != GamePhase.PLAYING:
		return
	revive_open = not revive_open
	if revive_panel != null:
		revive_panel.visible = revive_open
	if revive_open:
		_refresh_revive_ui()


func revive_goblin(index: int) -> bool:
	if phase != GamePhase.PLAYING:
		return false
	if index < 0 or index >= fallen_goblins.size():
		return false
	if get_goblins().size() >= MAX_GOBLINS:
		_show_note("Отряд заполнен (%d/%d) — сначала освободи место" % [get_goblins().size(), MAX_GOBLINS])
		return false
	var snap: Dictionary = fallen_goblins[index]
	var cost: int = revive_cost_for(snap)
	if not economy.can_afford(cost):
		_show_note("Не хватает золота на оживление: нужно %dg" % cost)
		return false
	if not economy.spend(cost):
		return false
	fallen_goblins.remove_at(index)
	var pos: Vector2 = _snap_world_pos(king.global_position + Vector2(randf_range(-34, 34), randf_range(-34, 34))) if king != null and is_instance_valid(king) else Vector2.ZERO
	# Правило лимита: павший лидер не резервирует место. Если живых лидеров уже MAX_LEADERS,
	# персонаж возрождается обычным гоблином (игрок видит это в тексте кнопки/строки лазарета).
	var live_leaders: int = _live_leaders_count()
	var demoted: bool = CampaignScript.revive_leader_status(snap, live_leaders, MAX_LEADERS) == CampaignScript.LEADER_DEMOTED
	var g: Goblin = _spawn_goblin_from_snapshot(snap, pos)
	if g == null:
		economy.refund(cost)
		fallen_goblins.insert(index, snap)
		return false
	if demoted:
		g.is_leader = false
	inc_stat("goblin_revived")
	record_world_event("goblin_revived", {"name": g.goblin_name, "type": str(g.goblin_type), "level": g.level, "talents": g.talents.size(), "personal_gold": g.personal_gold, "stones": g.stones, "cost": cost, "gold_left": gold, "is_leader": g.is_leader, "leader_demoted": demoted})
	if demoted:
		_show_note("%s оживлён за %dg как обычный гоблин: лимит лидеров %d/%d занят" % [g.goblin_name, cost, MAX_LEADERS, MAX_LEADERS])
	else:
		_show_note("%s оживлён за %dg (ур.%d, талантов: %d)" % [g.goblin_name, cost, g.level, g.talents.size()])
	_refresh_revive_ui()
	_refresh_hud()
	return true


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

func _can_buy_king_upgrade(id: String) -> bool:
	if owned_king_upgrades.has(id):
		return false
	if not _prereqs_ok(id):
		return false
	return economy.can_afford(int(king_upgrades[id]["cost"]))

func _buy_king_upgrade(id: String) -> void:
	if phase != GamePhase.PLAYING:
		return
	if not _can_buy_king_upgrade(id):
		return
	var up: Dictionary = king_upgrades[id]
	if not economy.spend(int(up["cost"])):
		return
	owned_king_upgrades[id] = true
	_apply_king_upgrade(id)
	record_world_event("buy_upgrade", {"id": id, "gold_left": gold})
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

func has_king_upgrade(id: String) -> bool:
	return owned_king_upgrades.has(id)

func get_carry_drain_multiplier() -> float:
	var m: float = 1.0
	if has_king_upgrade("reinforced_straps"):
		m *= 0.8
	return m

func get_food_buff_amount() -> float:
	var v: float = 70.0
	if has_king_upgrade("hearty_stew_pot"):
		v *= 1.4
	return v

func get_drum_radius_bonus() -> float:
	return 1.25 if has_king_upgrade("war_drum_skin") else 1.0

func get_drum_power_bonus() -> float:
	return 1.15 if has_king_upgrade("war_drum_skin") else 1.0


func _spawn_stones() -> void:
	# Scatter stones on walkable tiles
	var rng := RandomNumberGenerator.new()
	rng.seed = map.map_seed + 555
	var sc := _world_scale()
	var count: int = mini(160, int(round(30.0 * sc)))
	var placed: int = 0
	for _i in range(mini(2400, int(round(400.0 * sc)))):
		if placed >= count:
			break
		var x: int = rng.randi_range(2, map.map_width - 3)
		var y: int = rng.randi_range(2, map.map_height - 3)
		var cell: Vector2i = Vector2i(x, y)
		if not map.is_walkable(cell):
			continue
		var pos: Vector2 = map.grid_to_world(cell) + Vector2(tile_size/2.0, tile_size/2.0)
		# avoid start/finish
		if pos.distance_to(map.grid_to_world(map.start_cell)) < 80: continue
		if pos.distance_to(map.grid_to_world(map.finish_cell)) < 80: continue
		var s: Stimulus = Stimulus.new()
		s.stimulus_type = Stimulus.StimulusType.STONE
		s.global_position = pos
		s.amount = 1
		add_child(s)
		stimuli.append(s)
		placed += 1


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
		return false
	if prev == clicked:
		_update_goblin_info()
		return true
	selected_goblin = clicked
	if "selected" in selected_goblin:
		selected_goblin.selected = true
	_update_goblin_info()
	return true

func _ru_action(a: String) -> String:
	return {
		"wander":"Бродит","carry":"Идёт к носилкам","carry_attach":"Взялся за носилки","detach":"Бросил носилки",
		"attack":"Атакует","attack_hit":"Удар/выстрел","no_attack":"Не атакует","flee":"Бежит","heal":"Лечится/отходит",
		"eat_food":"Идёт за едой","gold":"Идёт за золотом","stone":"Ищет камни","pickup_gold":"Подобрал золото",
		"explore":"Идёт к флагу разведки","claim_explore":"Забрал награду разведки","rally":"К барабану","drummer":"Поднимает мораль",
		"raid_village":"Идёт грабить деревню","loot":"Грабит деревню","loot_abort":"Бросил грабёж",
		"defend_king":"Защищает короля","attack_lair":"Атакует логово","lair_hit":"Удар по логову","defend_self":"Отбивается от угрозы","attack_rejected":"Атака отклонена","attack_lair_rejected":"Штурм логова отклонён","camp_tent_heal":"Лечится в палатке","path_fail":"Нет пути","stuck":"Застрял","damage_taken":"Получил урон","dead":"Погиб","escort":"Сопровождает короля","seek_ally":"Идёт к союзнику","follow_warrior":"Следует за воином","follow_pack":"Держится стаи"
	}.get(a, a)

func _ru_reason(r: String) -> String:
	return {
		"default":"обычное блуждание","carry_target":"есть цель переноски","at_stretcher":"дошёл до носилок","no_target":"нет цели",
		"no_motivation":"нет мотивации","defend_king":"король под угрозой","attack_plan":"выгодная цель","no_target_ratio":"нет выгодной цели",
		"camp_heal":"рядом палатка стоянки",
		"under_attack":"под атакой — переключился на угрозу",
		"low_hp_or_burst_or_morale":"мало HP / сильный урон / упала мораль",
		"danger":"рядом опасность",
		"attack_rejected":"атака отклонена",
		"attack_lair_rejected":"штурм логова отклонён",
		"too_risky_ratio":"слишком рискованно","out_of_range":"вне радиуса","plan_rejected":"план атаки отклонён",
		"gather_stone":"нужны камни","village_bounty":"метка грабежа деревни","greedy_raid":"жадность: можно пограбить","village_loot_start":"начал грабить","village_loot":"добыча из деревни","villager_interrupt":"жители помешали","target_lost":"цель грабежа потеряна","food_or_motivation":"нужна еда/мотивация","gold_nearby":"видит золото","explore_reward":"видит флаг разведки",
		"reward_taken":"награда получена","gold_taken":"золото подобрано","empty_path":"путь не найден","no_progress":"нет прогресса",
		"melee_hit":"удар в ближнем бою","throw_hit":"бросок камня","hit":"получил удар","killed":"погиб","state_transition":"смена состояния",
		"lair_bounty":"награда за логово","defend_lair":"защита логова","lair_destroyed":"логова разрушено","king_moving":"король движется","archer_seek_shield":"лучнику нужна защита","drum_support":"подбадривает воина","pack_follow":"держится вместе с группой"
	}.get(r, r)

func _ru_stim_name(t: int) -> String:
	match t:
		Stimulus.StimulusType.GOLD: return "Золото"
		Stimulus.StimulusType.FOOD: return "Еда"
		Stimulus.StimulusType.DRUM: return "Барабан"
		Stimulus.StimulusType.WHIP: return "Кнут"
		Stimulus.StimulusType.FLAG: return "Флаг"
		Stimulus.StimulusType.BOUNTY: return "Награда за врага или логово"
		Stimulus.StimulusType.STONE: return "Камни"
		Stimulus.StimulusType.EXPLORE: return "Флаг разведки"
		Stimulus.StimulusType.VILLAGE_RAID: return "Метка грабежа деревни"
		_: return "Стимул"

func _update_goblin_info() -> void:
	if goblin_info_label == null:
		return
	var panel := goblin_info_label.get_parent().get_parent() as CanvasItem
	if selected_goblin == null or not is_instance_valid(selected_goblin):
		if panel: panel.visible = false
		return
	var g = selected_goblin
	var role := "Пеон"
	match g.goblin_type:
		Goblin.GoblinType.PEON: role = "Пеон"
		Goblin.GoblinType.WARRIOR: role = "Воин"
		Goblin.GoblinType.ARCHER: role = "Лучник"
		Goblin.GoblinType.DRUMMER: role = "Барабанщик"
		Goblin.GoblinType.CARRIER: role = "Носильщик"
		Goblin.GoblinType.GATHERER: role = "Собиратель"
	var pg: int = int(g.personal_gold) if "personal_gold" in g else 0
	var pers := str(g.personality) if "personality" in g else "normal"
	var pers_ru: String = str({"brave":"Храбрый","greedy":"Жадный","coward":"Трусливый"}.get(pers, "Обычный"))
	var why := _ru_action(str(g._last_logged_action)) if "_last_logged_action" in g else ""
	var why_reason := _ru_reason(str(g._last_logged_reason)) if "_last_logged_reason" in g else ""
	var why_target := str(g._last_logged_target) if "_last_logged_target" in g else ""
	var why_cands_raw := str(g._last_candidates_summary) if "_last_candidates_summary" in g else ""
	# translate candidate action names for UI
	var why_cands := why_cands_raw
	for k in ["wander","carry","attack","attack_lair","gold","stone","explore","eat_food","rally","drummer"]:
		why_cands = why_cands.replace(k + ":", _ru_action(k) + ":")
	if why_cands.length() > 220: why_cands = why_cands.substr(0, 220) + "..."
	var status_extra := ""
	if "slow_timer" in g and float(g.slow_timer) > 0.0:
		status_extra = "\nСтатус: ЗАМЕДЛЕН (%.1fс)" % float(g.slow_timer)
	var talents_txt: String = str(g._talent_names_ru()) if g.has_method("_talent_names_ru") else "нет"
	if policy_tree_enabled and "policy_path" in g and str(g.policy_path) != "":
		status_extra += "\nПолитика: " + str(g.policy_path)
	var eff_armor: int = int(g.armor) + int(g.armor_bonus) if "armor_bonus" in g else int(g.armor)
	var leader_tag: String = " [★ ЛИДЕР]" if ("is_leader" in g and bool(g.is_leader)) else ""
	var dev_txt: String = ""
	if g.has_method("development_summary_ru"):
		dev_txt = "\n" + str(g.development_summary_ru())
	var new_text: String = "%s — %s (ур.%d) [%s]%s\nHP: %d/%d  СИЛ:%d ЛОВ:%d БРОН:%d\nОпыт: %d/%d  Урон:%d  Скор:%d\nМотивация:%d  Камни:%d  Кошелёк:%dg%s\nТаланты: %s\nДействие: %s\nПричина: %s\nЦель: %s\nВарианты: %s%s" % [
		str(g.goblin_name), role, g.level, pers_ru, leader_tag, g.hp, g.max_hp, g.strength, g.agility, eff_armor,
		g.exp_points, g.exp_to_next, g.attack_damage, int(g.move_speed),
		int(g.carry_motivation), g.stones, pg, status_extra, talents_txt,
		why, why_reason, why_target, why_cands, dev_txt
	]
	var text_changed: bool = goblin_info_label.text != new_text
	goblin_info_label.text = new_text
	if panel:
		panel.visible = true
		if text_changed and panel is Control:
			_fit_goblin_panel.call_deferred(panel)

func _fit_goblin_panel(panel: Control) -> void:
	# Панель инспектора растёт вниз под длину текста (склонности, потенциал, ветка), но не выше 560 px.
	if panel == null or not is_instance_valid(panel) or goblin_info_label == null:
		return
	# Ждём кадр разметки, чтобы Label пересчитал высоту с учётом переноса по ширине панели.
	await get_tree().process_frame
	if panel == null or not is_instance_valid(panel) or goblin_info_label == null or not is_instance_valid(goblin_info_label):
		return
	var need_h: float = goblin_info_label.get_minimum_size().y + 40.0
	panel.offset_bottom = panel.offset_top + clampf(maxf(need_h, 120.0), 120.0, 560.0)


func spawn_damage_number(pos: Vector2, amount: int, color: Color = Color(1,0.4,0.3)) -> void:
	spawn_float_text(pos + Vector2(randf_range(-10, 10), -20), "-%d" % amount, color)

func _log(msg: String) -> void:
	print("[GK] " + msg)

func log_event(msg: String) -> void:
	_log(msg)

func inc_stat(name: String, v: int = 1) -> void:
	sim_stats[name] = int(sim_stats.get(name, 0)) + v

func spawn_float_text(pos: Vector2, text: String, color: Color = Color(1,1,1)) -> void:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.modulate = color
	label.z_index = 50
	label.scale = Vector2(0.8, 0.8)
	add_child(label)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y - 28, 0.8)
	tw.tween_property(label, "modulate:a", 0.0, 0.8)
	tw.set_parallel(false)
	tw.tween_callback(label.queue_free)


func _set_poi_spawn_mode(mode: String) -> void:
	poi_spawn_mode = mode
	if lair_mode_label != null:
		if mode == "":
			lair_mode_label.text = "Спавн логова (клик по карте):"
		else:
			lair_mode_label.text = "Режим: " + mode + " (кликни по карте)"

func _spawn_poi_at(world_pos: Vector2, poi_type: String) -> void:
	var pos: Vector2 = _snap_world_pos(world_pos)
	if not _poi_footprint_clear(pos):
		pos = _poi_clear_pos_near(pos, 10)
	_place_poi(poi_type, pos)

func _snap_world_pos(world_pos: Vector2) -> Vector2:
	var cell: Vector2i = map.world_to_grid(world_pos)
	var tc: Vector2i = cell if map.is_walkable(cell) else map.find_nearest_walkable(cell)
	if tc == Vector2i(-1,-1):
		# fallback to king/start
		if king != null and is_instance_valid(king):
			return king.global_position
		return world_pos
	return map.grid_to_world(tc) + Vector2(tile_size/2.0, tile_size/2.0)

func _configure_enemy_progression(e: Node, base_exp: int) -> void:
	e.level_cap = 2 + mini(4, int(world_pressure_level / 6))
	e.exp_to_next_base = base_exp
	e.exp_to_next = base_exp

func _place_poi(poi_type: String, center: Vector2) -> void:
	var safe_center := _snap_world_pos(center)
	var lair := Lair.new()
	lair.poi_type = poi_type
	lair.global_position = safe_center
	lair.lair_id = _lair_id_seq
	_lair_id_seq += 1
	add_child(lair)
	lair.setup(map, king, self, safe_center, lair.lair_id, map.map_seed + lair.lair_id * 97)
	lairs.append(lair)
	var cfg: Dictionary = Lair.get_config(poi_type)
	var et: int = int(cfg.get("enemy_type", Enemy.EnemyType.RAT))
	for _i in range(int(lair.effective_bound_cap())):
		spawn_lair_enemy(lair, et, "resident", false)
	match poi_type:
		"rat_nest":
			_spawn_gold_stash(safe_center + Vector2(12, -10), 6)
		"brute_den":
			_spawn_gold_stash(safe_center + Vector2(-14, -10), 8)
		"bandit_camp":
			_spawn_gold_stash(safe_center + Vector2(0, 18), 12)
	record_world_event("lair_populated", {"lair_id": lair.lair_id, "type": poi_type, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap()})

func _spawn_enemy_home(type: Enemy.EnemyType, pos: Vector2, home: Vector2, patrol: Array[Vector2], smart: bool = false, lair: Node = null, role: String = "stray") -> Enemy:
	sim_stats["enemy_spawned"] = int(sim_stats.get("enemy_spawned",0)) + 1
	var e: Enemy = Enemy.new()
	e.enemy_type = type
	add_child(e)
	var safe_pos := _snap_world_pos(pos)
	var safe_home := _snap_world_pos(home)
	e.global_position = safe_pos
	e.setup(map, king, self, safe_home, patrol)
	_configure_enemy_progression(e, 16 + int(type) * 3)
	e.is_smart = smart
	if type == Enemy.EnemyType.ARCHER:
		e.is_smart = true
	e.lair = lair
	e.lair_id = int(lair.lair_id) if lair != null and ("lair_id" in lair) else -1
	e.role = role
	enemies.append(e)
	return e

func spawn_lair_enemy(lair: Node, type: int, role: String, is_sally: bool, attacker: Node = null) -> Node:
	if lair == null or not is_instance_valid(lair) or not lair.alive:
		return null
	if not lair.can_spawn_more():
		inc_stat("lair_cap_blocked")
		lair.notify_cap_blocked("lair_cap_blocked")
		return null
	if not _can_auto_spawn_enemy():
		inc_stat("global_cap_blocked")
		lair.notify_cap_blocked("global_cap_blocked")
		record_world_event("global_cap_blocked", {"enemies": get_enemies().size(), "cap": global_auto_enemy_cap(), "source": "lair", "lair_id": lair.lair_id})
		return null
	var rng: RandomNumberGenerator = lair.rng
	var pos: Vector2 = lair.global_position + Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(-22.0, 22.0))
	var patrol: Array[Vector2] = []
	if lair.poi_type == "bandit_camp" and role == "resident":
		patrol = [
			_snap_world_pos(lair.global_position + Vector2(80, 0)),
			_snap_world_pos(lair.global_position + Vector2(-70, 30)),
			_snap_world_pos(lair.global_position + Vector2(0, -70)),
		]
	var e: Enemy = _spawn_enemy_home(type as Enemy.EnemyType, pos, lair.global_position, patrol, role == "defender" or type == Enemy.EnemyType.ARCHER, lair, role)
	var map_scale: float = maxf(1.0, float(map.map_width) / 64.0) if map != null and ("map_width" in map) else 1.0
	e.roam_radius = float(lair.roam_radius) * map_scale
	e.sally_duration = float(lair.sally_duration)
	e.retreat_hp_ratio = 0.0 if role == "defender" else float(lair.retreat_hp_ratio)
	# Сначала общая прогрессия (exp-порог), затем кап уровня логова — иначе он затирается.
	_configure_enemy_progression(e, 14 + int(type) * 4)
	e.level_cap = int(lair.level_cap) + mini(3, int(world_pressure_level / 5))
	if role == "defender":
		e.leash_radius = 280.0
		if attacker != null and is_instance_valid(attacker):
			e.last_seen_pos = attacker.global_position
			e._target = attacker
		inc_stat("lair_defender_spawn")
		record_world_event("lair_defender_spawn", {"lair_id": lair.lair_id, "type": str(type), "enemy": e.name, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap()})
		e._enter_state(Enemy.EnemyState.GUARD)
	elif is_sally:
		e._roam_timer = e.sally_duration
		inc_stat("lair_sally")
		record_world_event("lair_sally", {"lair_id": lair.lair_id, "type": str(type), "enemy": e.name, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap()})
		e._enter_state(Enemy.EnemyState.ROAM)
		e._pick_roam_target()
	return e

func promote_lair_sally(lair: Node, min_count: int = 0, mode: String = "promote") -> bool:
	if lair == null or not is_instance_valid(lair) or not lair.alive:
		return false
	var leader: Node = lair.get_leader() if lair.has_method("get_leader") else null
	var candidates: Array = []
	for e: Variant in get_enemies():
		if not is_instance_valid(e): continue
		if not ("lair_id" in e) or int(e.lair_id) != int(lair.lair_id):
			continue
		if ("role" in e) and str(e.role) != "resident":
			continue
		if not ("state" in e): continue
		# Только спокойные жители у логова уходят в вылазку.
		if e.state in [Enemy.EnemyState.HOME_IDLE, Enemy.EnemyState.WANDER_HOME, Enemy.EnemyState.PATROL, Enemy.EnemyState.GUARD, Enemy.EnemyState.SLEEP]:
			if e == leader:
				candidates.push_front(e)
			else:
				candidates.append(e)
	var want: int = maxi(2 if lair.get_bound_count() >= 3 else 1, min_count)
	want = mini(want, 4)
	var promoted: int = 0
	for e: Variant in candidates:
		if promoted >= want:
			break
		e.role = "sally"
		e._roam_timer = float(lair.sally_duration)
		e.roam_radius = float(lair.roam_radius) * _world_scale()
		e.retreat_hp_ratio = float(lair.retreat_hp_ratio)
		inc_stat("lair_sally")
		record_world_event("lair_sally", {"lair_id": lair.lair_id, "type": str(e.enemy_type), "enemy": e.name, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap(), "mode": mode, "leader": e == leader, "paired": want > 1})
		e._enter_state(Enemy.EnemyState.ROAM)
		e._pick_roam_target()
		promoted += 1
	return promoted > 0


func spawn_drum_call(pos: Vector2, source: Node = null) -> bool:
	if phase != GamePhase.PLAYING:
		return false
	if _count_active_stimuli(Stimulus.StimulusType.DRUM) >= int(stim_max_active.get(Stimulus.StimulusType.DRUM, 2)):
		return false
	var snapped: Vector2 = _snap_world_pos(pos)
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = Stimulus.StimulusType.DRUM
	s.global_position = snapped
	s.lifetime = 12.0
	s.radius = 260.0
	s.name = "DrumCall_%d" % _stim_id_seq
	_stim_id_seq += 1
	add_child(s)
	stimuli.append(s)
	record_noise(snapped, 350.0, "drum_call")
	inc_stat("drum_calls")
	record_world_event("drum_call", {"x": snapped.x, "y": snapped.y, "by": str(source.goblin_name) if source != null and is_instance_valid(source) and ("goblin_name" in source) else ""})
	return true

func on_lair_alarm(lair: Node, attacker: Node) -> void:
	if lair == null or not is_instance_valid(lair) or not lair.alive:
		return
	if float(lair._alarm_cd) > 0.0:
		return
	lair._alarm_cd = 12.0
	if lair.has_method("trigger_alarm_visual"):
		lair.trigger_alarm_visual()
	inc_stat("lair_alarm")
	record_world_event("lair_alarm", {"lair_id": lair.lair_id, "type": lair.poi_type, "hp": lair.hp, "attacker": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else ""})
	# По тревоге поднимается весь гарнизон логова (все привязанные защитники).
	alert_enemies_near(lair.global_position, 280.0, attacker, int(lair.lair_id))
	var room: int = mini(int(lair.effective_defense_allowance()) if lair.has_method("effective_defense_allowance") else int(lair.defense_allowance), int(lair.effective_bound_cap()) - lair.get_bound_count())
	for _i in range(maxi(0, room)):
		if not _can_auto_spawn_enemy():
			break
		spawn_lair_enemy(lair, int(lair.exit_enemy_type), "defender", false, attacker)
	lair.queue_redraw()
	_show_note("Логово «%s» атаковано! Выходят защитники" % str(lair.lair_name_ru))
	_poke_goblins()

func on_lair_destroyed(lair: Node, attacker: Node) -> void:
	if lair == null or not is_instance_valid(lair):
		return
	if lair.destroyed_rewarded:
		return
	lair.destroyed_rewarded = true
	var lid: int = int(lair.lair_id)
	var lname: String = str(lair.lair_name_ru)
	inc_stat("lair_destroyed")
	var treasure_bonus: int = mini(int(lair.treasure), 30) if ("treasure" in lair) else 0
	var total_gold: int = int(lair.destroy_gold) + treasure_bonus
	record_noise(lair.global_position, 450.0, "lair_destroyed")
	record_world_event("lair_destroyed", {
		"lair_id": lid, "type": lair.poi_type, "name": lname,
		"by": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else "",
		"gold": total_gold, "exp": int(lair.destroy_exp), "treasure_bonus": treasure_bonus,
		"x": lair.global_position.x, "y": lair.global_position.y,
	})
	_spawn_gold_stash(lair.global_position + Vector2(0, 16), total_gold)
	_show_note("Логово «%s» разрушено! +%d зол." % [lname, total_gold])
	spawn_float_text(lair.global_position + Vector2(0, -30), "Логово разрушено! +%d зол." % total_gold, Color(1.0, 0.8, 0.3))
	if attacker != null and is_instance_valid(attacker) and attacker.has_method("receive_bounty_reward"):
		var personal_gold: int = maxi(3, int(ceil(float(total_gold) * 0.3)))
		attacker.receive_bounty_reward(personal_gold, int(lair.destroy_exp), "lair")
	_claim_lair_bounty(lair, attacker)
	# Оставшиеся монстры логова становятся бродячими, их можно добить обычной наградой
	for e: Variant in get_enemies():
		if "lair_id" in e and int(e.lair_id) == lid:
			e.lair = null
			e.lair_id = -1
			e.role = "stray"
			e.retreat_hp_ratio = 0.0
			e.home_pos = e.global_position
			e.leash_radius = 340.0
			if "state" in e and e.state in [Enemy.EnemyState.ROAM, Enemy.EnemyState.RETREAT]:
				e._enter_state(Enemy.EnemyState.HOME_IDLE)
	lair.queue_redraw()

func _claim_lair_bounty(lair: Node, killer: Node) -> void:
	if lair == null or not is_instance_valid(lair):
		return
	for s: Variant in stimuli:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		if not ("stimulus_type" in s): continue
		if int(s.stimulus_type) != int(Stimulus.StimulusType.BOUNTY): continue
		if not ("target_lair" in s) or int(s.target_lair) != int(lair.lair_id): continue
		if killer == null or not is_instance_valid(killer) or not killer.has_method("receive_bounty_reward"):
			return
		var rg: int = int(s.reward_gold) if "reward_gold" in s else 0
		var re: int = int(s.reward_exp) if "reward_exp" in s else 0
		var taken_ok := true
		if s.has_method("take"):
			taken_ok = s.take()
		else:
			s.queue_free()
		if taken_ok:
			killer.receive_bounty_reward(rg, re, "lair")
			spawn_float_text(killer.global_position + Vector2(0, -28), "+%d зол. +%d опыта" % [rg, re], Color(1.0, 0.9, 0.3))
			inc_stat("bounty_lair_claimed")
			record_world_event("bounty_claimed_lair", {
				"lair_id": int(lair.lair_id),
				"by": str(killer.goblin_name) if ("goblin_name" in killer) else str(killer),
				"gold": rg, "exp": re, "stim_id": str(s.name),
			})
		return

func _find_lair_near_point(world_pos: Vector2, radius: float = 30.0) -> Node:
	var best: Node = null
	var best_d: float = radius
	for l: Variant in lairs:
		if not is_instance_valid(l) or not l.alive: continue
		var d: float = world_pos.distance_to(l.global_position)
		if d < best_d:
			best_d = d
			best = l
	return best

func get_lairs() -> Array:
	return lairs.filter(func(l): return is_instance_valid(l))

func _clear_lairs() -> void:
	for l: Variant in lairs:
		if is_instance_valid(l):
			l.queue_free()
	lairs.clear()
	_lair_id_seq = 1

func _update_camp(delta: float) -> void:
	if king == null or not is_instance_valid(king):
		return
	# Стоянка появляется, когда король стоит на месте без цели переноски.
	var moved: float = king.global_position.distance_to(_camp_anchor_pos)
	if moved > 10.0:
		_camp_anchor_pos = king.global_position
		_camp_distance_ref = 0.0
	if camp != null and is_instance_valid(camp):
		# Король двинулся достаточно далеко — стоянка разбирается.
		if moved > float(Camp.CONFIG["break_dist"]) or king.has_target:
			_break_camp("king_moved")
		else:
			camp.tick(delta)
		return
	# Не ставим лагерь при активной цели переноса или пока король уже едет.
	if king.has_target:
		_camp_distance_ref = 0.0
		_camp_anchor_pos = king.global_position
		return
	_camp_distance_ref += delta
	if _camp_distance_ref >= float(Camp.CONFIG["idle_to_form"]):
		_form_camp()

func _form_camp() -> void:
	if camp != null and is_instance_valid(camp):
		return
	camp = Camp.new()
	camp.global_position = king.global_position
	add_child(camp)
	camp.setup(self, map, king.global_position, _camp_id_seq)
	_camp_id_seq += 1
	inc_stat("camp_formed")
	_show_note("Король разбил стоянку: палатки лечения и... мусор")

func _break_camp(reason: String) -> void:
	if camp != null and is_instance_valid(camp):
		camp.break_camp(reason)
	camp = null
	_camp_distance_ref = 0.0
	_camp_anchor_pos = king.global_position if king != null and is_instance_valid(king) else _camp_anchor_pos

func get_camp() -> Node:
	if camp != null and is_instance_valid(camp):
		return camp
	return null

func spawn_camp_rat(camp_node: Node, pile_pos: Vector2) -> Node:
	if not _can_auto_spawn_enemy():
		inc_stat("global_cap_blocked")
		return null
	sim_stats["enemy_spawned"] = int(sim_stats.get("enemy_spawned", 0)) + 1
	var e: Enemy = Enemy.new()
	e.enemy_type = Enemy.EnemyType.RAT
	add_child(e)
	var pos: Vector2 = _snap_world_pos(pile_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0)))
	e.global_position = pos
	e.setup(map, king, self, _snap_world_pos(pile_pos), [])
	e.is_camp_vermin = true
	e.camp_id = int(camp_node.camp_id) if camp_node != null and ("camp_id" in camp_node) else -1
	e.role = "camp_rat"
	# Множители сохраняются при level-up; кап крыс стоянки — строго 2.
	e.hp_mult = 0.75
	e.dmg_mult = 0.75
	e._recalc_stats()
	e.hp = e.max_hp
	e.aggro_range = 210.0
	e.leash_radius = 240.0
	e.roam_radius = 180.0
	e.sally_duration = 9999.0
	_configure_enemy_progression(e, 10)
	e.level_cap = int(Camp.CONFIG.get("rat_level_cap", 2))
	# Крысы лагеря сразу «бродят» вокруг кучи, но без награды.
	e._enter_state(Enemy.EnemyState.ROAM)
	e._pick_roam_target()
	enemies.append(e)
	inc_stat("camp_rat_spawned")
	record_world_event("camp_rat_spawned", {"camp_id": e.camp_id, "enemy": e.name, "x": pos.x, "y": pos.y})
	return e

func _clear_camp() -> void:
	if camp != null and is_instance_valid(camp):
		camp.queue_free()
	camp = null
	_camp_distance_ref = 0.0
	_camp_id_seq = 1

func _spawn_gold_stash(pos: Vector2, amount: int) -> void:
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = Stimulus.StimulusType.GOLD
	s.global_position = _snap_world_pos(pos)
	s.amount = amount
	s.lifetime = -1.0
	s.radius = 220.0
	s.is_loot = true
	add_child(s)
	stimuli.append(s)

func alert_enemies_near(pos: Vector2, radius: float, target: Node2D = null, lair_id: int = -1) -> void:
	for e: Variant in enemies:
		if not is_instance_valid(e): continue
		if "alive" in e and not e.alive: continue
		var same_lair: bool = lair_id >= 0 and ("lair_id" in e) and int(e.lair_id) == lair_id
		if lair_id >= 0 and not same_lair:
			continue
		var call_radius: float = maxf(radius, 900.0) if same_lair else radius
		if e.global_position.distance_to(pos) > call_radius:
			continue
		if "state" in e and "last_seen_pos" in e:
			# Раненая вылазка в RETREAT продолжает отход в логово, а не бросается в бой.
			if e.state == Enemy.EnemyState.RETREAT:
				continue
			e.last_seen_pos = target.global_position if target != null and is_instance_valid(target) else pos
			if target != null and is_instance_valid(target):
				e._target = target
			var defendable: bool = e.state in [Enemy.EnemyState.HOME_IDLE, Enemy.EnemyState.WANDER_HOME, Enemy.EnemyState.SLEEP, Enemy.EnemyState.PATROL, Enemy.EnemyState.GUARD, Enemy.EnemyState.RETURN_HOME, Enemy.EnemyState.ROAM]
			if defendable:
				if e.has_method("_enter_state"):
					e._enter_state(Enemy.EnemyState.ALERT)
				else:
					e.state = Enemy.EnemyState.ALERT
					e.idle_timer = 0.6
					e.search_timer = 2.0
