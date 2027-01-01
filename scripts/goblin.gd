extends Node2D

class_name Goblin
const RunMetrics = preload("res://scripts/run_metrics.gd")

const SpriteStorage = preload("res://scripts/sprite_storage.gd")
const NavigationScript = preload("res://scripts/navigation.gd")
const GoblinBrainScript = preload("res://scripts/goblin_brain.gd")
const GoblinProgressionScript = preload("res://scripts/goblin_progression.gd")
const GoblinCombatPlannerScript = preload("res://scripts/goblin_combat_planner.gd")
const GoblinActionsScript = preload("res://scripts/goblin_actions.gd")
const GWApi = preload("res://scripts/goblin_world_api.gd")
const MeatDropsScript = preload("res://scripts/meat_drops.gd")
const TalentTreesScript = preload("res://scripts/talent_trees.gd")
const GoblinCurvesScript = preload("res://scripts/goblin_curves.gd")
const GoblinProfileScript = preload("res://scripts/goblin_profile.gd")
const CampShopScript = preload("res://scripts/camp_shop.gd")
const InventoryScript = preload("res://scripts/inventory.gd")
const DecisionContextScript = preload("res://scripts/decision_context.gd")

enum GoblinType { PEON, CARRIER, WARRIOR, GATHERER, ARCHER, DRUMMER }
enum State { IDLE, WANDER, MOVE_TO_TARGET, CARRYING, GATHERING, GUARDING, ATTACKING, FLEEING, HEALING, LOOTING }

@export var goblin_type: GoblinType = GoblinType.PEON
@export var move_speed: float = 55.0
@export var max_hp: int = 20
@export var attack_damage: int = 4
@export var attack_range: float = 20.0
@export var attack_cooldown: float = 0.8

# RPG stats
@export var strength: int = 3
@export var agility: int = 3
@export var armor: int = 0
@export var level: int = 1
@export var exp_points: int = 0
@export var exp_to_next: int = 20

var hp: int = 20
var base_max_hp: int = 20
var base_damage: int = 4
var base_speed: float = 70.0
var state: State = State.IDLE
var target_pos: Vector2 = Vector2.ZERO
var path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var _nav_step: Dictionary = {"position": Vector2.ZERO, "path_index": 0, "moved": 0.0, "dir": Vector2.ZERO}
var map: Node = null
var king: Node = null
var world: Node = null

var _think_timer: float = 0.0
var _soft_accum: float = 0.0 # накопитель для «мягких» обновлений (мотивация/драйвы/мораль) на 10 Гц
var _carry_exp_acc: float = 0.0 # опыт за переноску короля (дробный накопитель)
var _escort_exp_acc: float = 0.0 # опыт за сопровождение короля (дробный накопитель)
var _wander_timer: float = 0.0
var _bob_t: float = 0.0
var _carry_slot: int = -1
var _gather_target: Node = null
var _attack_target: Node = null
var _raid_village: Node = null
var _loot_target: Dictionary = {}
var _loot_timer: float = 0.0
var _loot_shout_timer: float = 0.0
var _raid_cooldown: float = 0.0
var villager_shout_timer: float = 0.0
var _last_attacker: Node = null
var _last_attacker_timer: float = 0.0
var _attack_cd: float = 0.0
var carry_motivation: float = 0.0 # 0..100, drains while carrying; 0 => leave stretcher
var _heal_timer: float = 0.0
var _heal_dwell_cd: float = 0.0
var _guard_anchor_pos: Vector2 = Vector2.ZERO
var _last_attack_lair_id: int = -1
var _combat_timer: float = 0.0
var _regen_timer: float = 0.0
var stones: int = 0
var throw_range: float = 150.0
var throw_cooldown: float = 1.2
var speed_boost_timer: float = 0.0
var goblin_name: String = "Гоблин"
# Порядок появления в текущем секторе, включая наём и воскрешение.
var stable_id: int = -1
var selected: bool = false
var alive: bool = true
var is_leader: bool = false

# --- Combat motivation / flee (MVP) ---
var _morale: float = 1.0
var _burst_damage: float = 0.0
var _burst_timer: float = 0.0
var _safe_timer: float = 0.0
var _flee_replan_needed: bool = true
var _flee_replan_cd: float = 0.0
var _flee_exit_cooldown: float = 0.0
var _engage_lock_cd: float = 0.0
var _flee_check_cd: float = 0.0
const AGGRO_SEE_RADIUS := 240.0
const PACK_RADIUS := 140.0
const ALLY_JOIN_RADIUS := 220.0
const MAX_ALLY_COUNT := 6
const ALLY_MIN_HP_RATIO := 0.25
const ATTACK_RATIO_REQUIRED := 1.00
const BOUNTY_RATIO_DISCOUNT := 0.25
const HOLD_RATIO_MARGIN := 0.15
const ATTACK_COMMIT_TIME := 2.0
# Горизонт 2/серия C: экспериментальный env-хук ATTACK_COMMIT_TIME (по умолчанию = константа 2.0).
var attack_commit_time: float = 2.0
const ENGAGE_LOCK_TIME := 1.5
const RANGED_POWER_MULT := 1.30
const FLEE_HP_RATIO := 0.25
const FLEE_BURST_RATIO := 0.40
const FLEE_BURST_WINDOW := 0.8
const MORALE_FLEE := 0.25
const MORALE_HIT_LOSS := 0.12
const MORALE_RECOVER_PER_SEC := 0.10
const HEAL_EXIT_HP := 0.65
const SAFE_EXTRA_MARGIN := 25.0
const CHASE_SAFE_RADIUS := 160.0
const CARRY_DRAIN_PER_SEC := 7.5
# Эстафета носильщиков: низкая мотивация -> замена рядом, пока король ещё может ехать.
const RELAY_LOW := 30.0
const RELIEF_MIN := 70.0
const RELIEF_RADIUS := 110.0
const RELAY_LOCK := 1.5
const RELAY_REST := 6.0
const FLEE_SPEED_MULT := 1.50
# P0 деревни: грабёж, крик жителей и ополчение.
const LOOT_TIME := 3.0
const LOOT_INTERRUPT_SHOUT_TIME := 1.5
const LOOT_ABORT_COOLDOWN := 6.0
const LOOT_REACH_DIST := 64.0
const RAID_MARKED_RADIUS := 1200.0
const RAID_MIN_RATIO_MARKED := 0.60
const RAID_MIN_RATIO_GREEDY := 1.15
const VILLAGER_SHOUT_SPEED_MULT := 0.85
const VILLAGER_SHOUT_DAMAGE_MULT := 0.85
const KING_ESCORT_SPEED_MULT := 1.35
const KING_DANGER_RADIUS := 240.0
# р15: дозированная защита короля — откликаются ближайшие N в пределах leash.
const KING_DEFEND_MAX := 4
const KING_DEFEND_LEASH := 576.0
# Улучшение короля «Королевское знамя»: аура +10% к скорости и урону рядом с королём.
const ROYAL_BANNER_RADIUS := 260.0
const ROYAL_BANNER_MULT := 1.10
# Policy tree / utility AI: гистерезис выбора и commit-окна против осцилляций.
const NEEDS_COMMIT_TIME := 2.5
const ESCORT_COMMIT_TIME := 3.0
const CARRY_COMMIT_TIME := 4.0
const NEEDS_SWITCH_MARGIN := 0.08
const POLICY_CONFIDENCE_MIN := 0.65
const POLICY_BONUS_MAX := 0.40
const NEEDS_COMMIT_ACTIONS := ["carry", "gold", "eat_food", "stone", "explore", "raid_village", "collect_flag"]
const NEEDS_COMMIT_OVERRIDES := ["attack", "attack_lair", "seek_ally", "carry"]
const PACK_FOLLOW_START_DIST := 90.0
const PACK_FOLLOW_STOP_DIST := 45.0
const DRUMMER_FOLLOW_START_DIST := 110.0
const DRUMMER_FOLLOW_STOP_DIST := 55.0
const ESCORT_OFFSETS := [
	Vector2(-70, -50), Vector2(70, -50), Vector2(-70, 50), Vector2(70, 50),
	Vector2(0, -80), Vector2(0, 80), Vector2(-95, 0), Vector2(95, 0),
]
var _attack_commit_cd: float = 0.0
var _king_defend_notice_cd: float = 0.0
# Кэш ближайшего врага на 0.1 с игрового времени: за один тик _decide/_update_drives
# _find_nearest_enemy вызывается несколько раз, а скан 140 целей стоит ~0.06 мс.
var _nearest_enemy_cached: Node2D = null
var _nearest_enemy_cache_bucket: int = -1
var _nearest_enemy_cache_valid: bool = false
var _king_danger_cached: Node2D = null
var _king_danger_cache_bucket: int = -1
var _king_danger_cache_valid: bool = false
var _king_danger_cache_any: bool = false
# Архитектурный модуль выбора намерения; свойства ниже сохраняют прежние имена полей.
var brain = GoblinBrainScript.new()
var _needs_commit_action: String:
	get: return brain.needs_commit_action
	set(value): brain.needs_commit_action = value
var _needs_commit_cd: float:
	get: return brain.needs_commit_cd
	set(value): brain.needs_commit_cd = value
var _escort_commit_cd: float = 0.0
var _carry_commit_cd: float = 0.0
var _relay_cd: float = 0.0
var _idle_fallback_target: Vector2 = Vector2.ZERO
var _carry_no_target_time: float = 0.0
var _exp_goal_kind: String = ""
var _exp_goal_pos: Vector2 = Vector2.ZERO
var _exp_goal_index: int = -1
# «Флаг сбора» (StimulusType.WHIP id=3): удержание на сборе и пауза повторного притяжения.
const FLAG_HOLD_TIME: float = 6.0
const FLAG_REVISIT_CD: float = 10.0
const FLAG_ABORT_HP_RATIO: float = 0.45
const FLAG_ABORT_ENEMY_DIST: float = 150.0
const FLAG_SPOT_RING_R: float = 22.0
var _flag_hold_timer: float = 0.0
var _flag_revisit_cd: float = 0.0
var _flag_hold_node: Node = null
var _current_choice: String:
	get: return brain.current_choice
	set(value): brain.current_choice = value
var _pack_following: bool = false
var _drummer_following: bool = false
var _path_fail_streak: int = 0
var _decide_policy_action: String:
	get: return brain.decide_policy_action
	set(value): brain.decide_policy_action = value
var _decide_policy_confidence: float:
	get: return brain.decide_policy_confidence
	set(value): brain.decide_policy_confidence = value
var personal_gold: int = 0
# Снаряжение из кузни (0 = нет, 1–3 = тир) и зелья из лавки (временные, теряются при смерти).
var gear_weapon_tier: int = 0 # legacy-поле для совместимости (производное от gear_slots)
var gear_armor_tier: int = 0 # legacy-поле для совместимости (производное от gear_slots)
# Слоты предметов: {"right": {"id": String, "tier": int}, "left": {...}, "armor": {...}}; нет ключа = пусто.
var gear_slots: Dictionary = {}
# Слоты зелий: список стаков {"kind": String, "tier": int, "count": 1..10}; один вид на слот.
var potion_slots: Array[Dictionary] = []
var potion_cds: Dictionary = {}
var potion_global_cd: float = 0.0
var potion_buffs: Dictionary = {}
var shopping_cd: float = 0.0
var _shop_scan_acc: float = 0.0
var _shop_trip_kind: String = ""
var _shop_trip_fail: int = 0
var _shop_trip_pos: Vector2 = Vector2.ZERO
var _shop_service_t: float = 0.0
var personality: String = "normal" # brave/greedy/coward

# --- Таланты / ветки прокачки (каждые 3 уровня, покупаются за личные деньги) ---
const TALENT_BRANCHES := {
	"warrior": {
		"name_ru": "Воитель",
		"talents": [
			{"id": "warrior_hard_hit", "name": "Жёсткий удар", "cost": 5, "desc": "+20% урона в ближнем бою"},
			{"id": "warrior_crit", "name": "Критический удар", "cost": 12, "desc": "15% шанс двойного урона"},
			{"id": "warrior_berserk", "name": "Берсерк", "cost": 20, "desc": "+30% урона при HP < 40%"},
		],
	},
	"carrier": {
		"name_ru": "Таскальщик",
		"talents": [
			{"id": "carrier_broad_shoulders", "name": "Широкие плечи", "cost": 5, "desc": "+25% к восстановлению мотивации"},
			{"id": "carrier_tireless", "name": "Неустанный", "cost": 12, "desc": "-30% расход мотивации при переноске"},
			{"id": "carrier_iron_grip", "name": "Стальной хват", "cost": 20, "desc": "Мотивация не падает ниже 10 при переноске"},
		],
	},
	"scout": {
		"name_ru": "Следопыт",
		"talents": [
			{"id": "scout_light_step", "name": "Лёгкая поступь", "cost": 5, "desc": "+15% скорость"},
			{"id": "scout_keen_eye", "name": "Зоркий глаз", "cost": 12, "desc": "+25% к награде за разведку и опыту за золото"},
			{"id": "scout_shadow", "name": "Тень в тумане", "cost": 20, "desc": "+20% скорость и -20% урон при побеге"},
		],
	},
	"siege": {
		"name_ru": "Осадник",
		"talents": [
			{"id": "siege_ram", "name": "Таран", "cost": 5, "desc": "+25% урона по логовам"},
			{"id": "siege_shield_wall", "name": "Стена щитов", "cost": 12, "desc": "+15% HP и +1 броня"},
			{"id": "siege_unbreakable", "name": "Непоколебимый", "cost": 20, "desc": "Не убегает при штурме логова, пока HP > 20%"},
		],
	},
	"survivor": {
		"name_ru": "Выживший",
		"talents": [
			{"id": "survivor_tough_skin", "name": "Крепкая шкура", "cost": 5, "desc": "+10 HP и +1 броня"},
			{"id": "survivor_fast_regen", "name": "Быстрое восстановление", "cost": 12, "desc": "+50% к пассивной регенерации"},
			{"id": "survivor_veteran", "name": "Ветеран", "cost": 20, "desc": "+15% к здоровью и урону"},
		],
	},
}
# P1: старые общие ветки свёрнуты в дерево; таблица ниже — только legacy-эффекты для старых снимков.
const LEGACY_TALENT_FX := {
	"warrior_hard_hit": {"dmg_mult": 0.20},
	"warrior_crit": {"crit_chance": 0.15},
	"warrior_berserk": {"low_hp_dmg_mult": 0.30},
	"carrier_broad_shoulders": {"carry_recover_mult": 0.25},
	"carrier_tireless": {"carry_drain_mult": -0.30},
	"carrier_iron_grip": {"carry_motivation_floor": 10.0},
	"scout_light_step": {"speed_mult": 0.15, "leash_flat": 80.0},
	"scout_keen_eye": {"gather_gold_mult": 0.25, "gather_exp_mult": 0.25, "gold_pickup_exp_mult": 0.25, "leash_flat": 60.0},
	"scout_shadow": {"speed_mult": 0.20, "flee_dr": 0.20, "leash_flat": 100.0},
	"siege_ram": {"siege_dmg_mult": 0.25},
	"siege_shield_wall": {"hp_mult": 0.15, "armor": 1},
	"siege_unbreakable": {"siege_no_flee": 1.0},
	"survivor_tough_skin": {"hp_flat": 10.0, "armor": 1},
	"survivor_fast_regen": {"regen_mult": 0.50},
	"survivor_veteran": {"hp_mult": 0.15, "dmg_mult": 0.15},
}
var action_history: Dictionary = {}
var talents: Array[String] = []
var talent_branch: String = ""
var armor_bonus: int = 0
# P1: дерево навыков по типу гоблина (ручное изучение за очки навыков).
var skill_points: int = 0
var talent_tree: Dictionary = {}
var _effects := {}
var _effects_type := -1
var _effects_tree := {}
var _effects_legacy: Array[String] = []
var _xp_frac: float = 0.0
var xp_curve_version: int = 2
var armor_pierce: int = 0
var _tree_kill_stacks: int = 0
var _tree_kill_timer: float = 0.0
var _tree_think_timer: float = 0.0

# --- Развитие по склонностям (эволюция пеонов и ветки специализации) ---
const EVOLUTION_LEVEL_MIN := 2
const EVOLUTION_POTENTIAL_MIN := 0.70
const EVOLUTION_FALLBACK_POTENTIAL_MIN := 0.60
const EVOLUTION_PROFILE_MIN := 3.0
const EVOLUTION_PROFILE_MIN_BY_CLASS := {"drummer": 2.0, "archer": 2.3}
const SPECIALIZATION_LEVEL := 4
const EVOLUTION_TARGETS := ["warrior", "archer", "carrier", "gatherer", "drummer"]
const EVOLUTION_TARGETS_NO_DRUMMER := ["warrior", "archer", "carrier", "gatherer"]
const EVOLUTION_TARGETS_NO_CARRIER := ["warrior", "archer", "gatherer", "drummer"]
const EVOLUTION_TARGETS_NO_DRUMMER_CARRIER := ["warrior", "archer", "gatherer"]
# P0-баланс: переноска больше не даёт двойной бонус (склонность + опыт) так быстро.
const CARRY_APTITUDE_PER_SEC := 0.25
const CARRY_ATTACH_APTITUDE := 0.75
const CARRY_EXP_PER_SEC := 0.20
const PEON_START_STONES := 4
# P0-баланс: ближний бой и стрельба из лука — 1.0 за удар и +1.0 за добивание.
# Бросок подобранного камня — вспомогательное оружие пеона (мягкий прирост ranged: 0.35 + 0.35 за добивание),
# иначе лавина бросков делает почти всех пеонов лучниками и вытесняет воинов/носильщиков/барабанщиков.
const MELEE_HIT_APTITUDE := 1.0
const THROW_APTITUDE := 0.60
const THROW_KILL_APTITUDE := 0.60
const KILL_BONUS_APTITUDE := 1.0
# P1: поддержка барабанщика усиливает его ауру (до +30% на 300 очках поддержки).
const DRUMMER_SUPPORT_AURA_PER_POINT := 0.001
const DRUMMER_SUPPORT_AURA_MAX := 0.30
# П2: сопровождение короля в походе даёт пеонам склонность к поддержке и опыт — из них вырастают барабанщики.
# Темп подобран так, чтобы пеон, который в основном сопровождает, а не таскает/воюет, успевал стать барабанщиком.
const ESCORT_SUPPORT_PER_SEC := 0.22
const ESCORT_EXP_PER_SEC := 0.20
const DRUM_STIM_SUPPORT_PER_SEC := 0.20
const DRUM_AURA_LEARN_PER_SEC := 0.12
# П1: сбор камня/золота/флага даёт больше склонности, чтобы из пеонов вырастали собиратели.
const GATHER_STONE_APTITUDE := 2.5
const GATHER_GOLD_APTITUDE := 3.7
const GOLD_PICKUP_PERSONAL_SHARE := 0.30
const GATHER_FLAG_APTITUDE := 1.8
const FLAG_REWARD_RADIUS := 220.0
# P1: вторая склонность (не профильная) должна быть заметной, чтобы выбрать ветку.
const SECONDARY_APTITUDE_MIN_POINTS := 3.0
const SECONDARY_APTITUDE_MIN_SHARE := 0.20
const EVOLUTION_TARGET_TYPES := {
	"warrior": GoblinType.WARRIOR,
	"archer": GoblinType.ARCHER,
	"carrier": GoblinType.CARRIER,
	"gatherer": GoblinType.GATHERER,
	"drummer": GoblinType.DRUMMER,
}
const APTITUDE_KINDS := ["melee", "ranged", "carry", "gather", "support"]
const APTITUDE_NAMES_RU := {
	"melee": "ближний бой", "ranged": "дальний бой", "carry": "переноска",
	"gather": "сбор", "support": "поддержка",
}
const POTENTIAL_APTITUDE := {
	"warrior": "melee", "archer": "ranged", "carrier": "carry",
	"gatherer": "gather", "drummer": "support",
}
# Ветки второго уровня (после 4 уровня): выбираются по второй склонности/стилю,
# а не по тому же стату, который дал рост профиля. Подробности — в _pick_specialization().
const SPEC_BRANCHES := {
	"warrior": {
		"veteran": {"name_ru": "Ветеран", "desc": "+20% HP, +15% урона", "hp_mult": 1.20, "dmg_mult": 1.15},
		"berserker": {"name_ru": "Берсерк", "desc": "+25% скорость, +20% урона при HP < 50%", "speed_mult": 1.25, "low_hp_dmg_mult": 1.20},
	},
	"archer": {
		"sniper": {"name_ru": "Снайпер", "desc": "+25% дальность, +15% урона", "range_mult": 1.25, "dmg_mult": 1.15},
		"hunter": {"name_ru": "Охотник", "desc": "+20% скорость, +10% урона", "speed_mult": 1.20, "dmg_mult": 1.10},
	},
	"carrier": {
		"foreman": {"name_ru": "Старший носильщик", "desc": "+20% HP, +15% скорость", "hp_mult": 1.20, "speed_mult": 1.15},
		"porter": {"name_ru": "Грузчик", "desc": "+20% HP, +1 броня", "hp_mult": 1.20, "flat_armor": 1},
	},
	"gatherer": {
		"treasure_hunter": {"name_ru": "Кладоискатель", "desc": "+20% золота с находок, +1 броня", "gold_mult": 1.20, "flat_armor": 1},
		"pathfinder": {"name_ru": "Следопыт", "desc": "+20% скорость, +60 к поводку", "speed_mult": 1.20, "leash_bonus": 60.0},
	},
	"drummer": {
		"shaman": {"name_ru": "Шаман", "desc": "+30% радиус и +20% сила ауры", "aura_radius_mult": 1.30, "aura_power_mult": 1.20},
		"chieftain": {"name_ru": "Вожак", "desc": "+20% HP, +1 броня, +60 к поводку", "hp_mult": 1.20, "flat_armor": 1, "leash_bonus": 60.0},
	},
}
var aptitude: Dictionary = {"melee": 0.0, "ranged": 0.0, "carry": 0.0, "gather": 0.0, "support": 0.0}
var str_growth: int = 0 # суммарный прирост Силы за уровни
var agi_growth: int = 0 # суммарный прирост Ловкости за уровни
var specialization: String = ""
var base_attack_range: float = 20.0
var spec_hp_mult: float = 1.0
var spec_dmg_mult: float = 1.0
var spec_speed_mult: float = 1.0
var spec_range_mult: float = 1.0
var spec_armor_bonus: int = 0
var spec_leash_bonus: float = 0.0
var spec_low_hp_dmg_mult: float = 1.0
var spec_aura_radius_mult: float = 1.0
var spec_aura_power_mult: float = 1.0
var spec_gold_mult: float = 1.0

# --- Drives / гибкая мотивация ---
var drives: Dictionary = {
	"hunger": 0.0, "safety": 0.0, "greed": 0.0, "loyalty": 0.0,
	"pack": 0.0, "bravado": 0.0, "fatigue": 0.0, "fear": 0.0,
}
var _time_since_rest: float = 0.0
# --- Социальное поведение ---
const ARCHER_SOLO_DANGER_DIST := 80.0
const PACK_FORM_RADIUS := 120.0
const PACK_FOLLOW_DIST := 60.0
const PACK_LEADER_CHOSEN_TIME := 8.0
const DRUMMER_WARRIOR_FOLLOW_DIST := 80.0
const DRUMMER_AURA_RADIUS := 160.0
const DRUMMER_AURA_OWN_WARRIOR_MULT := 1.6
var _assigned_warrior: Node = null
var _assigned_warrior_timer: float = 0.0
var _drum_call_timer: float = 20.0
var king_loyalty_boost_timer: float = 0.0
var _pack_leader: Node = null
var _pack_leader_timer: float = 0.0

# --- Autonomy / showoff (MVP hybrid A+B) ---
var _roam_anchor: Vector2 = Vector2.ZERO
var _roam_timer: float = 0.0
var _roam_cd: float = 0.0
var _far_zone_flag: bool = false
var _showoff_cd: float = 0.0
var _last_logged_action: String = ""
var _last_choice_action: String = ""
var policy_action: String = ""
var policy_path: String = ""
var policy_attack_plan_cache: Dictionary = {}
var policy_lair_plan_cache: Dictionary = {}
var _decision_ctx = DecisionContextScript.new()
var _decision_depth: int = 0
var _last_logged_reason: String = ""
var _last_logged_score: float = 0.0
var _last_logged_target: String = ""
var _last_candidates_summary: String = ""
var _last_candidates_debug: Array = []
# П.2: событие «увидел угрозу» — краткий буст страха и мгновенный пересмотр намерения.
var _fear_event_boost: float = 0.0
# Этап1 CurvesRollout.md: диспетчер кривых по характеру. Пустой список (по умолчанию) —
# применяются только кривые, побитово эквивалентные текущей формуле (нулевая дельта);
# неэквивалентные ждут включения поимённо (этап3+ → ["hunger"], этап4 → +["fear"]...).
static var curves_enabled_for: Array = ["hunger", "fear", "greed"]
# Теги применённых кривых текущего цикла решений: {"<drive>": "identity"|"applied"}.
var _curve_tags: Dictionary = {}
var _threat_event_cd: Dictionary = {}
var _no_attack_log_cd: float = 0.0
var _stuck_check_t: float = 0.0
var _stuck_last_pos: Vector2 = Vector2.ZERO
var _unstuck_guard: bool = false
var _stuck_score: float = 0.0
var _stuck_accum_time: float = 0.0
var _path_fail_cd: float = 0.0
var _unreachable_stimuli: Dictionary = {}
var _last_failed_pos: Vector2 = Vector2(-99999.0, -99999.0)
var slow_timer: float = 0.0
var slow_mult: float = 1.0

# --- Стоянка / палатки (Фаза C) ---
var camp_heal_stop: float = 0.45 # индивидуальный порог лечения в палатке (0.30..0.55)
var camp_heal_acc: float = 0.0   # дробный аккумулятор лечения

# --- Спрайт-листы гоблинов (все 6 типов, 4 направления x 8 действий) ---
const GOBLIN_SPRITE_COLS := 4
const GOBLIN_SPRITE_ROWS := 8
const GOBLIN_SPRITE_SCALE := 0.55
var _sprite_tex: Texture2D = null
var _facing_vec: Vector2 = Vector2(0, 1)

# --- AI-анимации гоблинов (один ракурс; вверх/вниз без смены спрайта) ---
# Для движения вверх/вниз модель просто движется по Y, а спрайт сохраняет
# последнее горизонтальное направление (влево/вправо).
const AI_DIRS := {
	"warrior": "res://assets/sprites/goblin_warrior_ai/frames",
	"peon": "res://assets/sprites/goblin_peon_ai/frames",
	"gatherer": "res://assets/sprites/goblin_gatherer_ai/frames",
	"archer": "res://assets/sprites/goblin_archer_ai/frames",
	"drummer": "res://assets/sprites/goblin_drummer_ai/frames",
}
const AI_ANIMS := {
	"warrior": {
		"idle": {"fps": 4.0, "frames": 4}, "walk": {"fps": 8.0, "frames": 4},
		"attack": {"fps": 10.0, "frames": 4}, "death": {"fps": 6.0, "frames": 4},
	},
	"peon": {
		"idle": {"fps": 4.0, "frames": 4}, "walk": {"fps": 8.0, "frames": 4},
		"carry": {"fps": 6.0, "frames": 4}, "rest": {"fps": 4.0, "frames": 4},
	},
	"gatherer": {
		"idle": {"fps": 4.0, "frames": 4}, "walk": {"fps": 8.0, "frames": 4},
		"gather": {"fps": 6.0, "frames": 4}, "rest": {"fps": 4.0, "frames": 4},
	},
	"archer": {
		"idle": {"fps": 1.0, "frames": 1}, "aim": {"fps": 4.0, "frames": 4},
		"draw": {"fps": 4.0, "frames": 4}, "release": {"fps": 5.0, "frames": 4},
		"shoot": {"fps": 6.0, "frames": 4},
	},
	"drummer": {
		"idle": {"fps": 4.0, "frames": 4}, "drum": {"fps": 6.0, "frames": 4},
		"march": {"fps": 8.0, "frames": 4}, "death": {"fps": 6.0, "frames": 4},
	},
}
var _warrior_ai_ready: bool = false
var _warrior_ai_frames: Dictionary = {}
var _warrior_anim: String = "idle"
var _warrior_anim_t: float = 0.0
# Окно анимации удара/выстрела/броска после реальной атаки (в кадрах остаётся state ATTACKING и на подходе).
var _attack_anim_t: float = 0.0
var _last_attack_was_throw: bool = false
var _warrior_face_left: bool = true
var _death_anim_active: bool = false
var _death_anim_t: float = 0.0

func _ai_key() -> String:
	match goblin_type:
		GoblinType.WARRIOR: return "warrior"
		# Носильщик — это пеон (та же внешность и анимации, как и у базового пеона).
		GoblinType.PEON, GoblinType.CARRIER: return "peon"
		GoblinType.GATHERER: return "gatherer"
		GoblinType.ARCHER: return "archer"
		GoblinType.DRUMMER: return "drummer"
	return ""

func _has_ai_sprite() -> bool:
	return _ai_key() != ""

func _ai_dir() -> String:
	return str(AI_DIRS.get(_ai_key(), ""))

func _ai_anims() -> Dictionary:
	return AI_ANIMS.get(_ai_key(), {})

func _ai_cell() -> Vector2:
	return Vector2(208.0, 256.0) if _ai_key() == "warrior" else Vector2(232.0, 272.0)

func _ai_scale() -> float:
	return 0.14 if _ai_key() == "warrior" else 0.13

func _ai_pivot_ratio() -> Vector2:
	return Vector2(0.5, 244.0 / 256.0) if _ai_key() == "warrior" else Vector2(0.5, 260.0 / 272.0)

func _ai_source_faces_left() -> bool:
	# Исходники пеона/носильщика/собирателя/воина/барабанщика нарисованы лицом влево, лучник — вправо.
	return _ai_key() != "archer"

func _ai_death_time() -> float:
	var anims: Dictionary = _ai_anims()
	if anims.has("death"):
		return float(anims["death"]["frames"]) / float(anims["death"]["fps"])
	return 0.0

func setup(_map: Node, _king: Node, _world: Node) -> void:
	map = _map
	king = _king
	world = _world
	attack_commit_time = ATTACK_COMMIT_TIME
	if OS.has_environment("GK_ATTACK_COMMIT_TIME"):
		var v_env: String = OS.get_environment("GK_ATTACK_COMMIT_TIME").strip_edges()
		if v_env.is_valid_float():
			attack_commit_time = clampf(float(v_env), 0.2, 10.0)
	_apply_type_base_stats()
	_recalc_stats()
	hp = max_hp
	camp_heal_stop = randf_range(0.35, 0.70)
	camp_heal_acc = 0.0
	# П2: пеоны выходят с 4 камнями, барабанщик — с 5, чтобы пеоны с нуля осваивали дальний бой
	# и могли пережить первые стычки; остальные камни они добывают сами.
	if goblin_type == GoblinType.DRUMMER:
		stones = 5
	elif goblin_type == GoblinType.PEON:
		stones = PEON_START_STONES
	_refresh_visuals()
	_pick_wander_target()

func _stable_uid() -> int:
	return stable_id if stable_id >= 0 else int(get_instance_id())

func _refresh_visuals() -> void:
	if RunMetrics.data_only:
		_sprite_tex = null
		_warrior_ai_ready = false
		_warrior_ai_frames.clear()
		_warrior_anim = "idle"
		_warrior_anim_t = 0.0
		return
	_sprite_tex = _load_sprite_texture()
	_warrior_ai_ready = false
	_warrior_ai_frames.clear()
	if _has_ai_sprite():
		_warrior_ai_ready = _load_ai_frames()
		_warrior_face_left = _ai_source_faces_left()
	if _warrior_ai_ready:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif _sprite_tex != null:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_warrior_anim = "idle"
	_warrior_anim_t = 0.0
	_request_redraw()

func _base_attack_range_for_type() -> float:
	match goblin_type:
		GoblinType.WARRIOR:
			return 24.0
		GoblinType.ARCHER:
			return 150.0
		_:
			return 20.0

func _goblin_sheet_id() -> String:
	match goblin_type:
		GoblinType.PEON: return "goblin_peon"
		GoblinType.CARRIER: return "goblin_carrier"
		GoblinType.WARRIOR: return "goblin_warrior"
		GoblinType.GATHERER: return "goblin_gatherer"
		GoblinType.ARCHER: return "goblin_archer"
		GoblinType.DRUMMER: return "goblin_drummer"
	return "goblin_peon"

func _load_texture_file(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null

func _load_sprite_texture() -> Texture2D:
	var cid: String = _goblin_sheet_id()
	var path: String = SpriteStorage.sheet_path(cid)
	return _load_texture_file(path)

func _load_warrior_ai_frames() -> bool:
	return _load_ai_frames()

func _load_ai_frames() -> bool:
	_warrior_ai_frames.clear()
	var dir: String = _ai_dir()
	var anims: Dictionary = _ai_anims()
	if dir == "" or anims.is_empty():
		return false
	for anim: String in anims.keys():
		var arr: Array = []
		var count: int = int(anims[anim].get("frames", 4))
		for i in range(count):
			var tex: Texture2D = _load_texture_file("%s/%s_%d.png" % [dir, anim, i])
			if tex == null:
				_warrior_ai_frames.clear()
				return false
			arr.append(tex)
		_warrior_ai_frames[anim] = arr
	return true

func _sprite_dir_col(dirv: Vector2) -> int:
	# Колонки листа: 0=вниз, 1=влево, 2=вправо, 3=вверх
	if dirv.length_squared() < 0.0001:
		return 0
	if absf(dirv.x) >= absf(dirv.y):
		return 1 if dirv.x < 0.0 else 2
	return 0 if dirv.y >= 0.0 else 3

func _sprite_action_row(is_moving: bool, is_attacking: bool) -> int:
	# Ряды листа: 0 idle, 1 walk, 2 carry, 3 melee, 4 throw, 5 gather, 6 flee, 7 rest
	match state:
		State.CARRYING:
			return 2
		State.ATTACKING:
			if not is_attacking:
				return 1 if is_moving else 0
			if _last_attack_was_throw:
				return 4
			if goblin_type == GoblinType.ARCHER and _attack_target != null and is_instance_valid(_attack_target):
				if global_position.distance_to(_attack_target.global_position) > 40.0:
					return 4
			return 3
		State.GATHERING:
			if _gather_target != null and is_instance_valid(_gather_target):
				if global_position.distance_to(_gather_target.global_position) <= 30.0:
					return 5
			return 1 if is_moving else 0
		State.FLEEING:
			return 6
		State.HEALING:
			return 7
		State.LOOTING:
			return 5
		State.WANDER, State.MOVE_TO_TARGET, State.GUARDING:
			return 1 if is_moving else 0
		_:
			return 0

func _warrior_ai_desired_anim(is_moving: bool, is_attacking: bool) -> String:
	var frames: Dictionary = _warrior_ai_frames
	if not alive:
		return "death" if frames.has("death") else "idle"
	if is_attacking:
		if frames.has("attack"):
			return "attack"
		if frames.has("shoot"):
			return "shoot"
		if frames.has("drum"):
			return "drum"
		return "idle"
	# Переноска важнее обычной ходьбы: у пеона/носильщика есть отдельный цикл carry.
	if state == State.CARRYING and frames.has("carry"):
		return "carry"
	if is_moving:
		if frames.has("walk"):
			return "walk"
		if frames.has("march"):
			return "march"
		if frames.has("aim"):
			return "aim"
		return "idle"
	if state == State.GATHERING and frames.has("gather"):
		return "gather"
	if state == State.LOOTING and frames.has("gather"):
		return "gather"
	if state == State.HEALING and frames.has("rest"):
		return "rest"
	return "idle"

func _start_attack_anim(duration: float, is_throw: bool) -> void:
	_attack_anim_t = maxf(0.05, duration)
	_last_attack_was_throw = is_throw

## Анимация удара играет только сразу после реального удара/выстрела/броска в радиусе, а не на подходе.
func _is_attack_strike_anim_active() -> bool:
	if state != State.ATTACKING or _attack_anim_t <= 0.0:
		return false
	if _attack_target == null or not is_instance_valid(_attack_target):
		return true # короткая доводка удара, если цель только что пала от этого удара
	var reach: float = (throw_range + 8.0) if _last_attack_was_throw else (attack_range + 6.0)
	return global_position.distance_to(_attack_target.global_position) <= reach

## Движение в состоянии ATTACKING — это именно сближение с целью (до дальности броска/удара).
func _is_attacking_approach() -> bool:
	if state != State.ATTACKING or _attack_target == null or not is_instance_valid(_attack_target):
		return false
	if _is_attack_strike_anim_active():
		return false
	var stop_d: float = throw_range if (stones > 0 and attack_range < throw_range) else attack_range
	return global_position.distance_to(_attack_target.global_position) > stop_d and path_index < path.size()

func _update_warrior_ai_anim(delta: float) -> void:
	if not _warrior_ai_ready:
		return
	var is_moving := (state in [State.WANDER, State.MOVE_TO_TARGET, State.GATHERING, State.GUARDING, State.FLEEING] or state == State.CARRYING) and path_index < path.size()
	if state == State.ATTACKING:
		is_moving = _is_attacking_approach()
	var is_attacking := _is_attack_strike_anim_active()
	var desired: String = _warrior_ai_desired_anim(is_moving, is_attacking)
	if desired != _warrior_anim:
		_warrior_anim = desired
		_warrior_anim_t = 0.0
	else:
		_warrior_anim_t += delta

func _warrior_ai_current_frame() -> Texture2D:
	var anim: String = _warrior_anim
	var t: float = _warrior_anim_t
	if not alive and _warrior_ai_frames.has("death"):
		anim = "death"
		t = _death_anim_t
	var frames: Array = _warrior_ai_frames.get(anim, [])
	if frames.is_empty():
		return null
	var anim_cfg: Dictionary = _ai_anims().get(anim, {})
	var fps: float = float(anim_cfg.get("fps", 4.0))
	var idx: int = int(t * fps)
	if anim == "death":
		idx = mini(idx, frames.size() - 1)
	else:
		idx = idx % frames.size()
	return frames[idx] as Texture2D

func _draw_warrior_ai_sprite(is_moving: bool, is_attacking: bool, bob: float) -> bool:
	var tex: Texture2D = _warrior_ai_current_frame()
	if tex == null:
		return false
	var dirv: Vector2 = _facing_vec
	if is_attacking and _attack_target != null and is_instance_valid(_attack_target):
		dirv = _attack_target.global_position - global_position
	elif state == State.GATHERING and _gather_target != null and is_instance_valid(_gather_target):
		dirv = _gather_target.global_position - global_position
	elif is_moving and path_index < path.size():
		dirv = path[path_index] - global_position
	# Двигаемся вверх/вниз без смены спрайта: меняем сторону только при заметном X.
	if absf(dirv.x) > 0.05:
		_warrior_face_left = dirv.x < 0.0
	var mirror: bool = (_warrior_face_left != _ai_source_faces_left())
	var feet := Vector2(0.0, 6.0)
	var bob_off := Vector2(0.0, -absf(sin(_bob_t * 10.0)) * 1.5) if is_moving else Vector2(0.0, bob * 0.3)
	if not alive:
		bob_off = Vector2.ZERO
	var cell: Vector2 = _ai_cell()
	var scale_v: float = _ai_scale()
	var pivot: Vector2 = cell * _ai_pivot_ratio()
	var dst_pos: Vector2 = feet + bob_off - pivot * scale_v
	var dst_size: Vector2 = cell * scale_v
	var src := Rect2(Vector2.ZERO, cell)
	if not mirror:
		draw_texture_rect_region(tex, Rect2(dst_pos, dst_size), src, Color(1, 1, 1, 1))
	else:
		# Зеркалим вокруг центра персонажа, если исходник смотрит в другую сторону.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		draw_texture_rect_region(tex, Rect2(dst_pos, dst_size), src, Color(1, 1, 1, 1))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

func _draw_goblin_sprite(is_moving: bool, is_attacking: bool, bob: float) -> bool:
	if _warrior_ai_ready:
		return _draw_warrior_ai_sprite(is_moving, is_attacking, bob)
	if _sprite_tex == null:
		return false
	var dirv: Vector2 = _facing_vec
	if is_attacking and _attack_target != null and is_instance_valid(_attack_target):
		dirv = _attack_target.global_position - global_position
	elif state == State.GATHERING and _gather_target != null and is_instance_valid(_gather_target):
		dirv = _gather_target.global_position - global_position
	elif is_moving and path_index < path.size():
		dirv = path[path_index] - global_position
	var col: int = _sprite_dir_col(dirv)
	var row: int = _sprite_action_row(is_moving, is_attacking)
	var cw: float = float(_sprite_tex.get_width()) / float(GOBLIN_SPRITE_COLS)
	var ch: float = float(_sprite_tex.get_height()) / float(GOBLIN_SPRITE_ROWS)
	var src := Rect2(cw * float(col), ch * float(row), cw, ch)
	# Точка опоры: ступни персонажа в клетке (x=32, y=57 из 64)
	var pivot := Vector2(cw * 0.5, ch * 0.89)
	var feet := Vector2(0.0, 6.0)
	var scale_v := GOBLIN_SPRITE_SCALE
	# Лёгкий шаг при движении, чтобы спрайт не выглядел статичным
	var bob_off := Vector2(0.0, -absf(sin(_bob_t * 10.0)) * 1.5) if is_moving else Vector2(0.0, bob * 0.3)
	var dst_pos := feet + bob_off - pivot * scale_v
	draw_texture_rect_region(_sprite_tex, Rect2(dst_pos, Vector2(cw, ch) * scale_v), src, Color(1, 1, 1, 1))
	return true

func _apply_type_base_stats() -> void:
	attack_range = 20.0
	match goblin_type:
		GoblinType.PEON:
			base_max_hp = 22; base_damage = 3; base_speed = 54.0
			strength = 3; agility = 3; armor = 1
		GoblinType.CARRIER:
			base_max_hp = 24; base_damage = 3; base_speed = 56.0
			strength = 4; agility = 3; armor = 1
		GoblinType.WARRIOR:
			base_max_hp = 30; base_damage = 6; base_speed = 52.0
			strength = 5; agility = 3; armor = 2
			attack_range = 24.0
		GoblinType.GATHERER:
			base_max_hp = 18; base_damage = 2; base_speed = 62.0
			strength = 2; agility = 5; armor = 0
		GoblinType.ARCHER:
			base_max_hp = 20; base_damage = 3; base_speed = 56.0
			strength = 2; agility = 5; armor = 0
			attack_range = 150.0
		GoblinType.DRUMMER:
			base_max_hp = 24; base_damage = 3; base_speed = 54.0
			strength = 2; agility = 4; armor = 1
	base_attack_range = attack_range
	# personality (simple traits)
	var roll := randf()
	if roll < 0.34:
		personality = "brave"
		strength += 1
		base_damage += 1
	elif roll < 0.67:
		personality = "greedy"
		agility += 1
	else:
		personality = "coward"
		base_max_hp = maxi(10, base_max_hp - 2)
		agility += 1

func _spec_key_for_type(t: int) -> String:
	match t:
		GoblinType.WARRIOR: return "warrior"
		GoblinType.ARCHER: return "archer"
		GoblinType.CARRIER: return "carrier"
		GoblinType.GATHERER: return "gatherer"
		GoblinType.DRUMMER: return "drummer"
	return ""

func _apply_spec_effects() -> void:
	spec_hp_mult = 1.0
	spec_dmg_mult = 1.0
	spec_speed_mult = 1.0
	spec_range_mult = 1.0
	spec_armor_bonus = 0
	spec_leash_bonus = 0.0
	spec_low_hp_dmg_mult = 1.0
	spec_aura_radius_mult = 1.0
	spec_aura_power_mult = 1.0
	spec_gold_mult = 1.0
	var base_key: String = _spec_key_for_type(goblin_type)
	if specialization == "" or base_key == "" or not SPEC_BRANCHES.has(base_key):
		return
	var branch: Dictionary = SPEC_BRANCHES[base_key]
	if not branch.has(specialization):
		return
	var fx: Dictionary = branch[specialization]
	spec_hp_mult = float(fx.get("hp_mult", 1.0))
	spec_dmg_mult = float(fx.get("dmg_mult", 1.0))
	spec_speed_mult = float(fx.get("speed_mult", 1.0))
	spec_range_mult = float(fx.get("range_mult", 1.0))
	spec_armor_bonus = int(fx.get("flat_armor", 0))
	spec_leash_bonus = float(fx.get("leash_bonus", 0.0))
	spec_low_hp_dmg_mult = float(fx.get("low_hp_dmg_mult", 1.0))
	spec_aura_radius_mult = float(fx.get("aura_radius_mult", 1.0))
	spec_aura_power_mult = float(fx.get("aura_power_mult", 1.0))
	spec_gold_mult = float(fx.get("gold_mult", 1.0))

func _recalc_stats() -> void:
	_effects.clear()
	_apply_spec_effects()
	var hp_mult_t: float = spec_hp_mult
	var hp_flat: float = 0.0
	var dmg_mult_t: float = 1.0
	var speed_mult_t: float = spec_speed_mult
	armor_bonus = spec_armor_bonus
	# P1: эффекты дерева + legacy-талантов через tree_fx (единый расчёт).
	hp_flat += tree_fx("hp_flat")
	hp_mult_t *= 1.0 + tree_fx("hp_mult")
	dmg_mult_t *= 1.0 + tree_fx("dmg_mult")
	speed_mult_t *= 1.0 + tree_fx("speed_mult")
	armor_bonus += int(round(tree_fx("armor")))
	armor_pierce = int(round(tree_fx("armor_pierce")))
	# Кузня: слоты предметов (правая/левая рука, броня) — только совместимые с классом предметы дают бонус.
	hp_mult_t *= _gear_hp_mult()
	armor_bonus += _gear_armor_extra()
	dmg_mult_t *= _gear_dmg_mult()
	max_hp = int(round((base_max_hp + strength * 2 + (level - 1) * 4 + hp_flat) * hp_mult_t))
	attack_damage = int(round((base_damage + int(floor(strength * 0.8)) + (level - 1)) * dmg_mult_t))
	move_speed = (base_speed + agility * 1.8 + (level - 1) * 1.0) * speed_mult_t
	attack_cooldown = maxf(0.35, 0.9 - agility * 0.03 - (level - 1) * 0.02)
	attack_range = base_attack_range * spec_range_mult * (1.0 + tree_fx("range_mult"))
	if goblin_type == GoblinType.ARCHER:
		attack_range += _gear_range_bonus()
	exp_to_next = exp_curve(level)

static func exp_curve(lvl: int) -> int:
	# P1: ранние уровни (1–5) не меняются; после 5 — квадратичный хвост, чтобы отряд не убегал от мира.
	var over: int = maxi(0, lvl - 5)
	return 20 + (lvl - 1) * 15 + 2 * over * over

func _has_talent(id: String) -> bool:
	return talents.has(id)

# --- P1: дерево навыков по типу ---

func talent_tree_key() -> String:
	return TalentTreesScript.type_key(int(goblin_type))

func talent_tree_data() -> Dictionary:
	return TalentTreesScript.tree_for_type(int(goblin_type))

func tree_has(node_id: String) -> bool:
	# Активен только узел, принадлежащий текущему типу (пеонские после эволюции не действуют).
	return talent_tree.has(node_id) and bool(talent_tree[node_id]) and TalentTreesScript.node_belongs_to_type(node_id, int(goblin_type))

func tree_has_any(node_id: String) -> bool:
	return talent_tree.has(node_id) and bool(talent_tree[node_id])

func tree_fx(key: String) -> float:
	if talent_tree.is_empty() and talents.is_empty():
		return 0.0
	# Снимок учитывает и прямую замену таланта без пересчёта характеристик.
	if _effects_type != int(goblin_type) or talent_tree != _effects_tree or talents != _effects_legacy:
		_effects.clear()
		_effects_type = int(goblin_type)
		_effects_tree = talent_tree.duplicate()
		_effects_legacy = talents.duplicate()
	if _effects.has(key):
		return _effects[key]
	# Пеонские узлы сохраняются в снимке после эволюции, но не дают бонусов не-пеонам.
	var total: float = TalentTreesScript.aggregate(talent_tree, key, int(goblin_type))
	for id: Variant in talents:
		var legacy: Dictionary = LEGACY_TALENT_FX.get(str(id), {})
		if legacy.has(key):
			total += float(legacy[key])
	_effects[key] = total
	return total

func tree_has_flag(node_id: String) -> bool:
	return tree_has(node_id)

func can_learn_tree_talent(node_id: String) -> bool:
	if not alive:
		return false
	var n: Dictionary = TalentTreesScript.node_by_id(node_id)
	if n.is_empty():
		return false
	if not TalentTreesScript.node_belongs_to_type(node_id, int(goblin_type)):
		return false
	if tree_has(node_id):
		return false
	if level < int(n.get("level", 1)):
		return false
	if personal_gold < TalentTreesScript.gold_cost(node_id):
		return false
	var req_src: Variant = n.get("req", [])
	if req_src is Array:
		for r: Variant in req_src:
			if not tree_has(str(r)):
				return false
	return true

func learn_tree_talent(node_id: String) -> bool:
	if not can_learn_tree_talent(node_id):
		return false
	var n: Dictionary = TalentTreesScript.node_by_id(node_id)
	var cost: int = TalentTreesScript.gold_cost(node_id)
	personal_gold -= cost
	talent_tree[node_id] = true
	var old_max: int = max_hp
	_recalc_stats()
	hp = mini(max_hp, hp + maxi(0, max_hp - old_max))
	if GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, "talent_tree_learned")
		GWApi.inc_stat(world, "skill_points_spent", cost)
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "talent_tree_learned", {
			"goblin": goblin_name, "type": talent_tree_key(), "talent": node_id,
			"name": str(n.get("name", node_id)), "cost": cost, "level": level, "personal_gold_left": personal_gold,
		})
	if _logs_enabled():
		_log("TREE_TALENT %s cost=%dg wallet=%d" % [node_id, cost, personal_gold])
	return true

func reset_talent_tree(cost_gold: int = 10) -> bool:
	var active: Array = []
	for id_v: Variant in talent_tree.keys():
		if bool(talent_tree[id_v]) and TalentTreesScript.node_belongs_to_type(str(id_v), int(goblin_type)):
			active.append(str(id_v))
	if active.is_empty():
		return false
	if personal_gold < cost_gold:
		return false
	personal_gold -= cost_gold
	# Чистим только узлы текущего типа; пеонские узлы остаются в снимке как неактивные.
	for id_v2: Variant in active:
		talent_tree.erase(id_v2)
	_recalc_stats()
	hp = mini(hp, max_hp)
	if GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, "talent_tree_reset")
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "talent_tree_reset", {"goblin": goblin_name, "gold_cost": cost_gold})
	return true

func tree_available_nodes() -> Array:
	# Узлы, у которых выполнены уровень и требования-предки (ещё не изучены).
	var out: Array = []
	for id_v: Variant in TalentTreesScript.all_node_ids(int(goblin_type)):
		var id: String = str(id_v)
		if tree_has(id):
			continue
		var n: Dictionary = TalentTreesScript.node_by_id(id)
		if n.is_empty() or level < int(n.get("level", 1)):
			continue
		var ok: bool = true
		var req_src: Variant = n.get("req", [])
		if req_src is Array:
			for r: Variant in req_src:
				if not tree_has(str(r)):
					ok = false
					break
		if ok:
			out.append(id)
	return out

const TREE_FX_SCALE := {
	"hp_flat": 15.0, "armor": 2.0, "armor_pierce": 2.0, "hp_mult": 0.20,
	"dodge_chance": 0.20, "crit_extra_mult": 1.0, "no_flee_low": 2.0,
	"low_hp_dmg_mult": 0.30, "dmg_taken_mult": 0.15, "carry_motivation_floor": 5.0,
}

func tree_node_preference(node_id: String) -> float:
	# Оценка привлекательности узла для конкретного гоблина: роль, склонности, характер.
	var n: Dictionary = TalentTreesScript.node_by_id(node_id)
	if n.is_empty():
		return -999.0
	var fx: Dictionary = n.get("fx", {})
	var melee: float = float(aptitude.get("melee", 0.0))
	var ranged: float = float(aptitude.get("ranged", 0.0))
	var carry_a: float = float(aptitude.get("carry", 0.0))
	var gather_a: float = float(aptitude.get("gather", 0.0))
	var support_a: float = float(aptitude.get("support", 0.0))
	var w_off: float = 1.0 + melee * 0.15 + ranged * 0.10
	var w_def: float = 1.0 + (0.35 if personality == "coward" else 0.0)
	var w_gold: float = 0.9 + gather_a * 0.15 + (0.35 if personality == "greedy" else 0.0)
	var w_carry: float = 0.8 + carry_a * 0.20
	var w_support: float = 0.8 + support_a * 0.20
	var w_growth: float = 1.0
	if personality == "brave":
		w_off *= 1.25
		w_def *= 0.85
	elif personality == "greedy":
		w_gold *= 1.25
		w_growth *= 1.10
	elif personality == "coward":
		w_def *= 1.30
		w_carry *= 0.85
	match int(goblin_type):
		GoblinType.PEON:
			w_growth *= 1.35
		GoblinType.CARRIER:
			w_carry *= 1.50
			w_def *= 1.15
		GoblinType.WARRIOR:
			w_off *= 1.30
			w_def *= 1.20
		GoblinType.GATHERER:
			w_gold *= 1.45
			w_carry *= 0.85
		GoblinType.ARCHER:
			w_off *= 1.30
			w_carry *= 0.75
		GoblinType.DRUMMER:
			w_support *= 1.50
			w_def *= 1.10
	var score: float = 0.05
	for key: Variant in fx.keys():
		# Нормируем сырые величины (hp_flat=15, armor=1–2 и т.п.) к единому масштабу,
		# чтобы плоские бонусы не перевешивали процентные в десятки раз.
		var val: float = absf(float(fx[key])) / float(TREE_FX_SCALE.get(str(key), 1.0))
		match str(key):
			"dmg_mult", "crit_chance", "crit_extra_mult", "cleave", "bloodthirst", "low_hp_dmg_mult", "armor_pierce", "defend_dmg_mult", "range_mult", "siege_dmg_mult":
				score += val * w_off
			"hp_flat", "hp_mult", "armor", "low_hp_dr", "high_hp_dr", "dmg_taken_mult", "dodge_chance", "no_flee_low":
				score += val * w_def
			"speed_mult", "flee_dr", "regen_mult":
				score += val * (1.0 + (0.3 if personality == "coward" else 0.0)) * 0.9
			"carry_drain_mult", "carry_recover_mult", "carry_motivation_floor":
				score += val * w_carry
			"aura_radius_mult", "aura_power_mult", "aura_motiv_mult", "aura_dmg_mult":
				score += val * w_support
			"gather_gold_mult", "gather_exp_mult":
				score += val * w_gold
			"exp_mult", "aptitude_mult":
				score += val * w_growth * 0.8
			_:
				score += val * 0.5
	# Небольшая добавка за ветку, соответствующую типу (чтобы не распыляться).
	var br: String = TalentTreesScript.node_branch_id(node_id)
	if br == "mastery":
		score += 0.12
	elif goblin_type == GoblinType.WARRIOR and br in ["strength", "defense", "tactics"]:
		score += 0.10
	elif goblin_type == GoblinType.CARRIER and br in ["wall", "logistics"]:
		score += 0.10
	elif goblin_type == GoblinType.ARCHER and br in ["accuracy", "mobility", "support"]:
		score += 0.10
	elif goblin_type == GoblinType.GATHERER and br in ["gather", "mobility", "defense"]:
		score += 0.10
	elif goblin_type == GoblinType.DRUMMER and br in ["aura", "survival", "team"]:
		score += 0.10
	elif goblin_type == GoblinType.PEON:
		score += 0.08
	return score

func best_tree_node_available() -> String:
	var best_all: String = ""
	var best_all_score: float = -999.0
	var best_affordable: String = ""
	var best_aff_score: float = -999.0
	for id_v: Variant in tree_available_nodes():
		var id: String = str(id_v)
		var sc: float = tree_node_preference(id)
		if sc > best_all_score:
			best_all_score = sc
			best_all = id
		# Автопокупка: если есть доступный по цене узел — берём лучший из доступных, а не копим на дорогой.
		if can_learn_tree_talent(id) and sc > best_aff_score:
			best_aff_score = sc
			best_affordable = id
	return best_affordable if best_affordable != "" else best_all

func skill_wants_gold() -> bool:
	# Есть доступный по уровню/требованиям узел, но личного золота на него не хватает.
	var best: String = best_tree_node_available()
	if best == "":
		return false
	if tree_has(best):
		return false
	return personal_gold < TalentTreesScript.gold_cost(best)

func _skill_gold_desire_bonus() -> float:
	if not skill_wants_gold():
		return 0.0
	var best: String = best_tree_node_available()
	var cost: int = TalentTreesScript.gold_cost(best)
	var deficit: float = clampf(float(cost - personal_gold) / float(maxi(1, cost)), 0.0, 1.0)
	# Градиент 0.04..0.14 по дефициту золота: чем меньше не хватает, тем сильнее тянемся к кучам.
	return lerpf(0.04, 0.14, deficit)

func _maybe_learn_tree_talent() -> bool:
	if not alive:
		return false
	var best: String = best_tree_node_available()
	if best == "":
		return false
	if not can_learn_tree_talent(best):
		return false
	return learn_tree_talent(best)

func _tree_think(delta: float) -> void:
	_tree_think_timer -= delta
	if _tree_think_timer > 0.0:
		return
	_tree_think_timer = 1.0
	var kit_reserve: int = _kit_gear_reserve()
	if kit_reserve > 0:
		var next_id: String = best_tree_node_available()
		if next_id != "" and not tree_has(next_id):
			var next_cost: int = TalentTreesScript.gold_cost(next_id)
			if personal_gold - next_cost < kit_reserve:
				return
	_maybe_learn_tree_talent()

func tree_learned_count() -> int:
	var n: int = 0
	for id: Variant in talent_tree.keys():
		if bool(talent_tree[id]) and TalentTreesScript.node_belongs_to_type(str(id), int(goblin_type)):
			n += 1
	return n

func tree_total_learned_count() -> int:
	# Все изученные узлы, включая неактивные пеонские после эволюции (для телеметрии).
	var n: int = 0
	for id: Variant in talent_tree.keys():
		if bool(talent_tree[id]):
			n += 1
	return n

func tree_maxed() -> bool:
	return tree_learned_count() >= TalentTreesScript.total_nodes(int(goblin_type))

func tree_progress_text() -> String:
	return "%d/%d" % [tree_learned_count(), TalentTreesScript.total_nodes(int(goblin_type))]

func _record_action_history(action: String) -> void:
	if action == "":
		return
	action_history[action] = int(action_history.get(action, 0)) + 1

func _add_aptitude(kind: String, amount: float = 1.0) -> void:
	if amount <= 0.0 or not aptitude.has(kind):
		return
	aptitude[kind] = float(aptitude[kind]) + amount * (1.0 + tree_fx("aptitude_mult"))

func _aptitude_ratio(kind: String) -> float:
	return GoblinProgressionScript.aptitude_ratio(aptitude, APTITUDE_KINDS, kind)

func dominant_aptitude() -> String:
	return GoblinProgressionScript.dominant_aptitude(aptitude, APTITUDE_KINDS)

func secondary_aptitude_kind() -> String:
	var profile: String = str(POTENTIAL_APTITUDE.get(_spec_key_for_type(goblin_type), ""))
	return GoblinProgressionScript.secondary_aptitude_kind(aptitude, APTITUDE_KINDS, profile, SECONDARY_APTITUDE_MIN_POINTS, SECONDARY_APTITUDE_MIN_SHARE)

func drummer_support_aura_bonus() -> float:
	return GoblinProgressionScript.drummer_aura_bonus(int(goblin_type), int(GoblinType.DRUMMER), float(aptitude.get("support", 0.0)), DRUMMER_SUPPORT_AURA_PER_POINT, DRUMMER_SUPPORT_AURA_MAX)

func _aptitude_dominance_score(kind: String) -> float:
	return GoblinProgressionScript.dominance_score(aptitude, APTITUDE_KINDS, kind)

func class_potential() -> Dictionary:
	return GoblinProgressionScript.class_potential(aptitude, APTITUDE_KINDS, str_growth, agi_growth)

const DRUMMER_EVOLUTION_PARTY_CAP := 0.25
const CARRIER_EVOLUTION_PARTY_CAP := 0.25
const CARRIER_EVOLUTION_PARTY_CAP_MIN_PARTY := 12

## Мягкий потолок доли барабанщиков в живом отряде (~20%, максимум 4): защищает от «пяти барабанщиков из одного сопровождения».
func _drummer_cap_available() -> bool:
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return true
	var total: int = 0
	var drums: int = 0
	for o: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(o) or not ("goblin_type" in o):
			continue
		if ("alive" in o) and not bool(o.alive):
			continue
		total += 1
		if int(o.goblin_type) == int(GoblinType.DRUMMER):
			drums += 1
	var cap: int = mini(3, maxi(1, int(round(float(maxi(total, 1)) * DRUMMER_EVOLUTION_PARTY_CAP))))
	return drums < cap

func _carrier_cap_available() -> bool:
	# Мягкий потолок носильщиков (~25%, не менее 4) действует только в больших отрядах (>=12),
	# чтобы ранние 9 пеонов могли свободно закрыть 4 ручки короля.
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return true
	var total: int = 0
	var carriers: int = 0
	for o: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(o) or not ("goblin_type" in o):
			continue
		if ("alive" in o) and not bool(o.alive):
			continue
		total += 1
		if int(o.goblin_type) == int(GoblinType.CARRIER):
			carriers += 1
	if total < CARRIER_EVOLUTION_PARTY_CAP_MIN_PARTY:
		return true
	var cap: int = maxi(4, int(round(float(total) * CARRIER_EVOLUTION_PARTY_CAP)))
	return carriers < cap

func evolution_candidate() -> String:
	var drum_ok: bool = _drummer_cap_available()
	var carrier_ok: bool = _carrier_cap_available()
	var targets: Array = EVOLUTION_TARGETS
	if not drum_ok and not carrier_ok:
		targets = EVOLUTION_TARGETS_NO_DRUMMER_CARRIER
	elif not drum_ok:
		targets = EVOLUTION_TARGETS_NO_DRUMMER
	elif not carrier_ok:
		targets = EVOLUTION_TARGETS_NO_CARRIER
	var pot: Dictionary = class_potential()
	var cand: String = GoblinProgressionScript.evolution_candidate(int(goblin_type), is_leader, level, aptitude, pot, int(GoblinType.PEON), EVOLUTION_LEVEL_MIN, targets, EVOLUTION_POTENTIAL_MIN, EVOLUTION_PROFILE_MIN, POTENTIAL_APTITUDE, EVOLUTION_PROFILE_MIN_BY_CLASS)
	if cand != "":
		return cand
	# Мягкий fallback: если основной класс занят cap'ом или не дотянул до 0.70,
	# берём лучший из оставшихся с порогом 0.60 (чтобы пеоны не застревали навсегда).
	return GoblinProgressionScript.evolution_candidate(int(goblin_type), is_leader, level, aptitude, pot, int(GoblinType.PEON), EVOLUTION_LEVEL_MIN, targets, EVOLUTION_FALLBACK_POTENTIAL_MIN, EVOLUTION_PROFILE_MIN, POTENTIAL_APTITUDE, EVOLUTION_PROFILE_MIN_BY_CLASS)

func _is_safe_to_evolve() -> bool:
	if not alive:
		return false
	if state in [State.ATTACKING, State.FLEEING, State.HEALING]:
		return false
	if float(hp) / float(maxi(1, max_hp)) < 0.4:
		return false
	var e: Node2D = _find_nearest_enemy()
	if e != null and is_instance_valid(e) and global_position.distance_to(e.global_position) < 300.0:
		return false
	# Становление доступно в любом безопасном месте, не только у короля/стоянки.
	return true

func _maybe_evolve() -> bool:
	var target_key: String = evolution_candidate()
	if target_key == "":
		return false
	if not _is_safe_to_evolve():
		return false
	return _evolve_to(target_key)

func _apply_evolution_type_bases() -> void:
	# Меняем базовые параметры класса, но сохраняем личность, уровень, таланты и накопленный рост.
	match goblin_type:
		GoblinType.WARRIOR:
			base_max_hp = 30; base_damage = 6; base_speed = 52.0; base_attack_range = 24.0
			strength = maxi(strength, 5)
		GoblinType.ARCHER:
			base_max_hp = 20; base_damage = 3; base_speed = 56.0; base_attack_range = 150.0
			agility = maxi(agility, 5)
		GoblinType.CARRIER:
			base_max_hp = 24; base_damage = 3; base_speed = 56.0; base_attack_range = 20.0
			strength = maxi(strength, 4)
		GoblinType.GATHERER:
			base_max_hp = 18; base_damage = 2; base_speed = 62.0; base_attack_range = 20.0
			agility = maxi(agility, 5)
		GoblinType.DRUMMER:
			base_max_hp = 24; base_damage = 3; base_speed = 54.0; base_attack_range = 20.0
			agility = maxi(agility, 4)
			stones = maxi(stones, 5)
		_:
			pass

func _evolve_to(target_key: String) -> bool:
	if not EVOLUTION_TARGET_TYPES.has(target_key):
		return false
	var new_type: int = int(EVOLUTION_TARGET_TYPES[target_key])
	if new_type == int(goblin_type) or is_leader:
		return false
	var old_type: int = int(goblin_type)
	var pot_now: float = float(class_potential().get(target_key, 0.0))
	var old_max: int = max_hp
	goblin_type = new_type as GoblinType
	_apply_evolution_type_bases()
	_recalc_stats()
	hp = mini(max_hp, hp + maxi(0, max_hp - old_max))
	_refresh_visuals()
	_clear_intents()
	_attack_target = null
	_gather_target = null
	_pack_leader = null
	_assigned_warrior = null
	if state != State.CARRYING:
		state = State.WANDER
		_think_timer = 0.0
	_stat("goblin_evolved")
	_stat("evolution_peon_to_" + target_key)
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "goblin_evolved", {
			"name": goblin_name, "level": level, "from": _type_name_for_id(old_type),
			"to": target_key, "class_ru": _type_name_for_id(new_type),
			"strength": strength, "agility": agility, "str_growth": str_growth, "agi_growth": agi_growth,
			"potential": pot_now, "aptitude": aptitude.duplicate(true),
		})
	if _logs_enabled():
		_log("EVOLVE %s -> %s lv=%d pot=%.2f str_growth=%d agi_growth=%d" % [_type_name_for_id(old_type), _type_name_for_id(new_type), level, pot_now, str_growth, agi_growth])
	if GWApi.world_has_method(world, "_show_note"):
		GWApi._show_note(world, "%s становится: %s!" % [goblin_name, _type_name_for_id(new_type)])
	if GWApi.world_has_method(world, "spawn_float_text"):
		GWApi.spawn_float_text(world, global_position + Vector2(0, -34), "→ %s!" % _type_name_for_id(new_type), Color(1.0, 0.86, 0.3))
	_maybe_specialize()
	return true

func _pick_specialization() -> String:
	var base_key: String = _spec_key_for_type(goblin_type)
	if base_key == "" or not SPEC_BRANCHES.has(base_key):
		return ""
	return GoblinProgressionScript.pick_specialization(base_key, secondary_aptitude_kind(), personality, _aptitude_ratio("support"))

func _maybe_specialize() -> bool:
	if specialization != "" or goblin_type == GoblinType.PEON or level < SPECIALIZATION_LEVEL:
		return false
	var pick: String = _pick_specialization()
	if pick == "":
		return false
	specialization = pick
	var old_max: int = max_hp
	_recalc_stats()
	hp = mini(max_hp, hp + maxi(0, max_hp - old_max))
	_stat("goblin_specialized")
	_stat("specialization_" + pick)
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "goblin_specialized", {"name": goblin_name, "type": _spec_key_for_type(goblin_type), "spec": pick, "spec_name": specialization_name_ru(), "level": level, "str_growth": str_growth, "agi_growth": agi_growth})
	if _logs_enabled():
		_log("SPECIALIZE %s %s lv=%d str_growth=%d agi_growth=%d" % [_spec_key_for_type(goblin_type), pick, level, str_growth, agi_growth])
	if GWApi.world_has_method(world, "_show_note"):
		GWApi._show_note(world, "%s — новая ветка: %s!" % [goblin_name, specialization_name_ru()])
	return true

func _type_name_for_id(t: int) -> String:
	match t:
		GoblinType.PEON: return "Пеон"
		GoblinType.CARRIER: return "Носильщик"
		GoblinType.WARRIOR: return "Воин"
		GoblinType.GATHERER: return "Собиратель"
		GoblinType.ARCHER: return "Лучник"
		GoblinType.DRUMMER: return "Барабанщик"
	return "Гоблин"

func type_name_ru() -> String:
	return _type_name_for_id(int(goblin_type))

func specialization_name_ru() -> String:
	if specialization == "":
		return ""
	var base_key: String = _spec_key_for_type(goblin_type)
	if base_key == "" or not SPEC_BRANCHES.has(base_key) or not (SPEC_BRANCHES[base_key] as Dictionary).has(specialization):
		return ""
	return str(SPEC_BRANCHES[base_key][specialization].get("name_ru", specialization))

func specialization_desc_ru() -> String:
	if specialization == "":
		return ""
	var base_key: String = _spec_key_for_type(goblin_type)
	if base_key == "" or not SPEC_BRANCHES.has(base_key) or not (SPEC_BRANCHES[base_key] as Dictionary).has(specialization):
		return ""
	return str(SPEC_BRANCHES[base_key][specialization].get("desc", ""))

func development_summary_ru() -> String:
	var dom: String = dominant_aptitude()
	var apt_txt: String = "Склонность: ровная (СИЛ+%d/ЛОВ+%d)" % [str_growth, agi_growth]
	if dom != "":
		apt_txt = "Склонность: %s %d%% (СИЛ+%d/ЛОВ+%d)" % [str(APTITUDE_NAMES_RU.get(dom, dom)), int(round(_aptitude_ratio(dom) * 100.0)), str_growth, agi_growth]
	var pot: Dictionary = class_potential()
	var parts: Array = []
	for k: Variant in EVOLUTION_TARGETS:
		var cname: String = _type_name_for_id(int(EVOLUTION_TARGET_TYPES[k]))
		parts.append("%s %d%%" % [cname, int(round(float(pot.get(k, 0.0)) * 100.0))])
	var out: String = apt_txt + "\nПотенциал: " + " · ".join(parts)
	if specialization != "":
		out += "\nВетка: %s — %s" % [specialization_name_ru(), specialization_desc_ru()]
	elif goblin_type == GoblinType.PEON and level >= EVOLUTION_LEVEL_MIN:
		var cand: String = evolution_candidate()
		if cand != "":
			out += "\nГотов стать: %s — нужен покой у короля или на стоянке" % _type_name_for_id(int(EVOLUTION_TARGET_TYPES[cand]))
		else:
			out += "\nСтановление: нужен явный перевес склонности (порог %d%%)" % int(round(EVOLUTION_POTENTIAL_MIN * 100.0))
	elif goblin_type == GoblinType.PEON:
		out += "\nСтановление: со 2 уровня, по склонности и приросту статов"
	elif level < SPECIALIZATION_LEVEL:
		out += "\nВетка специализации: с %d уровня" % SPECIALIZATION_LEVEL
	if goblin_type == GoblinType.DRUMMER:
		out += "\nАура поддержки: +%d%% (поддержка %.0f)" % [int(round(drummer_support_aura_bonus() * 100.0)), float(aptitude.get("support", 0.0))]
	return out

func _pick_talent_branch() -> String:
	if talent_branch != "":
		return talent_branch
	var total: int = 0
	for k: Variant in action_history.keys():
		total += int(action_history[k])
	if total <= 0:
		return "survivor"
	var attack_n: int = int(action_history.get("attack", 0)) + int(action_history.get("defend_self", 0))
	var carry_n: int = int(action_history.get("carry", 0))
	var scout_n: int = int(action_history.get("explore", 0)) + int(action_history.get("gold", 0)) + int(action_history.get("stone", 0))
	var siege_n: int = int(action_history.get("attack_lair", 0))
	var f_total: float = float(maxi(1, total))
	if float(siege_n) / f_total >= 0.12:
		return "siege"
	if float(attack_n) / f_total >= 0.35:
		return "warrior"
	if float(carry_n) / f_total >= 0.30:
		return "carrier"
	if float(scout_n) / f_total >= 0.25:
		return "scout"
	return "survivor"

func _maybe_pick_talent() -> bool:
	# Legacy-ветки свёрнуты в дерево: новые старые таланты не выдаются.
	return false

func make_snapshot() -> Dictionary:
	return {
		"name": goblin_name,
		"type": int(goblin_type),
		"personality": personality,
		"level": level,
		"exp_points": exp_points,
		"exp_to_next": exp_to_next,
		"strength": strength,
		"agility": agility,
		"armor": armor,
		"base_max_hp": base_max_hp,
		"base_damage": base_damage,
		"base_speed": base_speed,
		"attack_range": attack_range,
		"talents": talents.duplicate(),
		"talent_branch": talent_branch,
		"skill_points": skill_points,
		"talent_tree": talent_tree.duplicate(true),
		"xp_curve_version": xp_curve_version,
		"xp_frac": _xp_frac,
		"personal_gold": personal_gold,
		"stones": stones,
		"action_history": action_history.duplicate(true),
		"specialization": specialization,
		"str_growth": str_growth,
		"agi_growth": agi_growth,
		"aptitude": aptitude.duplicate(true),
		"base_attack_range": base_attack_range,
		"is_leader": is_leader,
		"gear_slots": InventoryScript.normalize_slots(gear_slots),
		"gear_weapon_tier": gear_weapon_tier,
		"gear_armor_tier": gear_armor_tier,
	}


func apply_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	goblin_name = str(snap.get("name", goblin_name))
	personality = str(snap.get("personality", personality))
	level = int(snap.get("level", 1))
	exp_points = int(snap.get("exp_points", 0))
	exp_to_next = int(snap.get("exp_to_next", 20))
	strength = int(snap.get("strength", strength))
	agility = int(snap.get("agility", agility))
	armor = int(snap.get("armor", armor))
	base_max_hp = int(snap.get("base_max_hp", base_max_hp))
	base_damage = int(snap.get("base_damage", base_damage))
	base_speed = float(snap.get("base_speed", base_speed))
	base_attack_range = float(snap.get("base_attack_range", _base_attack_range_for_type()))
	attack_range = float(snap.get("attack_range", base_attack_range))
	talents.clear()
	var tal_src: Variant = snap.get("talents", [])
	if tal_src is Array:
		for t: Variant in tal_src:
			talents.append(str(t))
	talent_branch = str(snap.get("talent_branch", ""))
	skill_points = int(snap.get("skill_points", 0))
	talent_tree.clear()
	var tt_src: Variant = snap.get("talent_tree", {})
	if tt_src is Dictionary:
		for tk: Variant in (tt_src as Dictionary).keys():
			if bool((tt_src as Dictionary)[tk]):
				talent_tree[str(tk)] = true
	_xp_frac = float(snap.get("xp_frac", 0.0))
	xp_curve_version = int(snap.get("xp_curve_version", 1))
	specialization = str(snap.get("specialization", ""))
	str_growth = int(snap.get("str_growth", 0))
	agi_growth = int(snap.get("agi_growth", 0))
	var apt_src: Variant = snap.get("aptitude", {})
	if apt_src is Dictionary:
		for k: Variant in aptitude.keys():
			aptitude[k] = float((apt_src as Dictionary).get(k, 0.0))
	personal_gold = int(snap.get("personal_gold", 0))
	stones = int(snap.get("stones", 0))
	var hist_src: Variant = snap.get("action_history", {})
	action_history = (hist_src as Dictionary).duplicate(true) if hist_src is Dictionary else {}
	gear_slots = InventoryScript.from_snapshot(snap, int(goblin_type))
	_sync_legacy_gear_tiers()
	potion_slots.clear()
	is_leader = bool(snap.get("is_leader", false))
	_recalc_stats()
	# Миграция старых снимков на новую кривую опыта: не даём мгновенный multi-level.
	if xp_curve_version < 2:
		exp_points = clampi(exp_points, 0, maxi(0, exp_to_next - 1))
		xp_curve_version = 2
		_xp_frac = 0.0
	hp = max_hp
	carry_motivation = 100.0
	_morale = 1.0
	_burst_damage = 0.0
	_burst_timer = 0.0
	_attack_target = null
	_gather_target = null
	_unreachable_stimuli.clear()
	_path_fail_cd = 0.0
	_path_fail_streak = 0
	_flee_exit_cooldown = 0.0
	_combat_timer = 0.0
	_needs_commit_action = ""
	_needs_commit_cd = 0.0
	_escort_commit_cd = 0.0
	_carry_commit_cd = 0.0
	_current_choice = ""
	_pack_following = false
	_drummer_following = false
	slow_timer = 0.0
	slow_mult = 1.0
	state = State.WANDER
	if map != null:
		_pick_wander_target(true)


func _talent_names_ru() -> String:
	if talents.is_empty():
		return "нет"
	var out: Array[String] = []
	for branch_key: Variant in TALENT_BRANCHES.keys():
		for t: Variant in TALENT_BRANCHES[branch_key]["talents"]:
			if talents.has(str(t["id"])):
				out.append(str(t["name"]))
	return "Старые таланты (наследие): " + ", ".join(out)

func _xp_level_factor() -> float:
	# P0/P1: анти-оверлевел для всех источников XP. Уровни <=5 и P<6 не затрагиваются.
	if level <= 5 or world == null or not (GWApi.has_prop(world, "world_pressure_level")):
		return 1.0
	var p_lvl: int = int(GWApi.world_pressure_level(world))
	if p_lvl < 6:
		return 1.0
	var frontier: int = 5 + int((p_lvl - 6) / 8)
	var cut: float = 0.20 * float(maxi(0, level - frontier))
	return maxf(0.25, 1.0 - cut)

func gain_exp(amount: int, source: String = "") -> void:
	var raw: float = 0.0
	if amount > 0:
		raw = float(amount) * (1.0 + tree_fx("exp_mult")) * _xp_level_factor()
		_xp_frac += raw
		var whole: int = int(floor(_xp_frac + 0.000001))
		_xp_frac = maxf(0.0, _xp_frac - float(whole))
		amount = whole
		if amount <= 0:
			if source != "" and GWApi.world_has_method(world, "inc_stat"):
				GWApi.inc_stat(world, "goblin_xp_overlevel_cut", int(round(raw)))
			return
		if raw < float(amount) and source != "" and GWApi.world_has_method(world, "inc_stat"):
			GWApi.inc_stat(world, "goblin_xp_overlevel_cut", 0)
	exp_points += amount
	if source != "" and GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, "goblin_xp_" + source, amount)
	while exp_points >= exp_to_next:
		exp_points -= exp_to_next
		level_up(source)

func receive_bounty_reward(gold_amount: int, exp_amount: int, _kind: String = "") -> void:
	var g_amt: int = maxi(0, gold_amount)
	var e_amt: int = maxi(0, exp_amount)
	if _kind in ["explore", "gold"]:
		g_amt = int(ceil(float(g_amt) * (1.0 + tree_fx("gather_gold_mult"))))
	if _kind in ["explore", "gold", "stone"]:
		e_amt = int(ceil(float(e_amt) * (1.0 + tree_fx("gather_exp_mult"))))
	personal_gold += g_amt
	if e_amt > 0:
		gain_exp(e_amt, "reward")
	if _logs_enabled():
		_log("REWARD kind=%s +%dg +%dexp wallet=%d" % [_kind, g_amt, e_amt, personal_gold])

func level_up(source: String = "") -> void:
	level += 1
	# Дифференцированный рост: ведущая склонность усиливает профильный стат (+2/+0),
	# без явного перевеса — прежний сбалансированный рост (+1/+1).
	var dom: String = dominant_aptitude()
	var str_gain: int = 1
	var agi_gain: int = 1
	match dom:
		"melee", "carry":
			str_gain = 2
			agi_gain = 0
		"ranged", "gather":
			str_gain = 0
			agi_gain = 2
		_:
			str_gain = 1
			agi_gain = 1
	strength += str_gain
	agility += agi_gain
	str_growth += str_gain
	agi_growth += agi_gain
	if level % 2 == 0:
		armor += 1
	var old_max: int = max_hp
	_recalc_stats()
	hp = min(max_hp, hp + (max_hp - old_max))
	_maybe_specialize()
	if world != null:
		if GWApi.world_has_method(world, "inc_stat"):
			GWApi.inc_stat(world, "goblin_level_up_count")
		if GWApi.world_has_method(world, "record_world_event"):
			GWApi.record_world_event(world, "goblin_level_up", {"name": goblin_name, "type": talent_tree_key(), "level": level, "source": source})

func _process(delta: float) -> void:
	if not alive:
		if _death_anim_active:
			_death_anim_t += delta
			_bob_t += delta
			_request_redraw()
			if _death_anim_t >= _ai_death_time():
				_death_anim_active = false
				queue_free()
		return
	if GWApi.world_has_method(world, "is_sim_active") and not GWApi.is_sim_active(world):
		return
	_bob_t += delta
	_update_lod(delta)
	if _tree_kill_timer > 0.0:
		_tree_kill_timer -= delta
		if _tree_kill_timer <= 0.0:
			_tree_kill_stacks = 0
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_update_shop_potions_timers(delta)
	_tree_think(delta)
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)
	_combat_timer = maxf(0.0, _combat_timer - delta)
	speed_boost_timer = maxf(0.0, speed_boost_timer - delta)
	slow_timer = maxf(0.0, slow_timer - delta)
	if slow_timer <= 0.0:
		slow_mult = 1.0
	_path_fail_cd = maxf(0.0, _path_fail_cd - delta)
	brain.tick(delta)
	_escort_commit_cd = maxf(0.0, _escort_commit_cd - delta)
	_carry_commit_cd = maxf(0.0, _carry_commit_cd - delta)
	_relay_cd = maxf(0.0, _relay_cd - delta)
	if state == State.CARRYING and king != null and is_instance_valid(king) and not ("has_target" in king and king.has_target):
		_carry_no_target_time += delta
	else:
		_carry_no_target_time = 0.0
	if not _unreachable_stimuli.is_empty():
		for key: Variant in _unreachable_stimuli.keys():
			var t_left: float = float(_unreachable_stimuli[key]) - delta
			if t_left <= 0.0:
				_unreachable_stimuli.erase(key)
			else:
				_unreachable_stimuli[key] = t_left
	# Тяжёлые сканы окружения (драйвы/мотивация/мораль/социальные роли) обновляем 10 раз в секунду
	# накопленным dt, а не каждый кадр: поведение то же, нагрузка на 50+ монстров и 20 гоблинов ниже в 6 раз.
	_soft_accum += delta
	if _soft_accum >= 0.1:
		var soft_dt: float = _soft_accum
		_soft_accum = 0.0
		_update_drives(soft_dt)
		_update_social_roles(soft_dt)
		_update_morale(soft_dt)
		_maybe_eat_food()
		_update_carry_motivation(soft_dt)
		_update_healing(soft_dt)
		_update_passive_regen(soft_dt)
		_maybe_evolve()
	_tick_combat_timers(delta)
	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = randf_range(0.35, 0.7)
		_decide()
	if _shop_trip_kind != "":
		_act_shop_trip(delta)
	else:
		_act(delta)
	if _warrior_ai_ready:
		_update_warrior_ai_anim(delta)
	_request_redraw()

func _count_allies_in_radius(radius: float, limit: int = 2147483647) -> int:
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return 0
	var n: int = 0
	var allies: Array = GWApi.goblins(world) if GWApi.has_prop(world, "goblins") else GWApi.get_goblins(world)
	for g: Variant in allies:
		if not is_instance_valid(g) or g == self:
			continue
		if "alive" in g and not g.alive:
			continue
		if global_position.distance_to((g as Node2D).global_position) <= radius:
			n += 1
			if n >= limit:
				break
	return n

const CURVE_FUNCTION_NAMES := ["clamp01", "linear", "quadratic", "inverse", "exp_decay", "bell", "threshold"]
# Этап4 (ai-tuner): калибровка fear-кривых (endpoints 0→0, 1→1, порог 0.85 достижим на x≈0.81):
# exp_decay → «страх = 1 − спокойствие»: (1 − exp(−FEAR_EXP_K·x)) / (1 − exp(−FEAR_EXP_K)).
const FEAR_EXP_K := 0.6
const FEAR_EXP_DEN := 0.451188

## Этап1: кривая из пресета характера для драйва. Эквивалентная текущей формуле кривая
## помечается identity и возвращает ИСХОДНОЕ значение (побитовый no-op); неэквивалентная
## применяется только если драйв в curves_enabled_for, иначе — без изменений.
func _apply_profile_curve(prof: Dictionary, drive_key: String, x: float, current: float) -> float:
	_curve_tags.erase(drive_key)
	var curves_v: Variant = prof.get("curves", null)
	if not (curves_v is Dictionary):
		return current
	var cname: String = str((curves_v as Dictionary).get(drive_key, ""))
	if cname == "" or not (cname in CURVE_FUNCTION_NAMES):
		return current
	var cand: float = _curve_call(cname, x)
	if drive_key == "fear":
		var xf: float = GoblinCurvesScript.clamp01(x)
		match cname:
			"exp_decay":
				cand = (1.0 - exp(-FEAR_EXP_K * xf)) / FEAR_EXP_DEN
			"quadratic":
				cand = GoblinCurvesScript.quadratic(xf, 2.0)
	if absf(cand - current) <= 0.000001:
		_curve_tags[drive_key] = "identity"
		return current
	if drive_key in curves_enabled_for:
		_curve_tags[drive_key] = "applied"
		return cand
	return current

## Этап6 CurvesRollout: вес кандидата из пресета характера (carry/raid/loot/bravado_weight).
## normal = 1.0 → дефолтные фикстуры бит-в-бит.
static func _profile_weight_static(personality_key: String, key: String) -> float:
	return float(GoblinProfileScript.for_personality(personality_key).get(key, 1.0))

func _profile_weight(key: String) -> float:
	return float(GoblinProfileScript.for_personality(personality).get(key, 1.0))

static func _curve_call(cname: String, x: float) -> float:
	match cname:
		"clamp01":
			return GoblinCurvesScript.clamp01(x)
		"linear":
			return GoblinCurvesScript.linear(x)
		"quadratic":
			return GoblinCurvesScript.quadratic(x)
		"inverse":
			return GoblinCurvesScript.inverse(x)
		"exp_decay":
			return GoblinCurvesScript.exp_decay(x)
		"bell":
			return GoblinCurvesScript.bell(x)
		"threshold":
			return GoblinCurvesScript.threshold(x)
	return x

func _update_drives(delta: float) -> void:
	_curve_tags.clear()
	var hp_ratio: float = float(hp) / float(maxi(1, max_hp))
	var motiv_norm: float = clampf(carry_motivation / 100.0, 0.0, 1.0)
	var enemy_d: float = 9999.0
	var ne: Node2D = _find_nearest_enemy()
	if ne != null and is_instance_valid(ne):
		enemy_d = global_position.distance_to(ne.global_position)
	var danger_prox: float = GoblinCurvesScript.inverse(enemy_d / 300.0)
	var king_d: float = 9999.0
	if king != null and is_instance_valid(king):
		king_d = global_position.distance_to(king.global_position)
	var king_threat: float = 1.0 if _king_in_danger() else 0.0
	var prof: Dictionary = GoblinProfileScript.for_personality(personality)
	var base_greed: float = float(prof.get("greed_base", 0.3))
	var loyalty: float = 0.4 + king_threat * 0.4 + (1.0 - clampf(king_d / 500.0, 0.0, 1.0)) * 0.2
	loyalty *= float(prof.get("loyalty_mult", 1.0))
	var brav: float = _bravado_effective()
	if state == State.HEALING:
		_time_since_rest = 0.0
	else:
		_time_since_rest = clampf(_time_since_rest + delta, 0.0, 240.0)
	drives["hunger"] = _apply_profile_curve(prof, "hunger", 1.0 - motiv_norm, GoblinCurvesScript.inverse(motiv_norm))
	drives["safety"] = GoblinCurvesScript.clamp01((1.0 - hp_ratio) * 0.5 + danger_prox * 0.3 + (1.0 - _morale) * 0.2)
	var greed_cur: float = clampf(base_greed + float(personal_gold) / 100.0 * 0.2, 0.0, 1.0)
	drives["greed"] = _apply_profile_curve(prof, "greed", greed_cur, greed_cur)
	king_loyalty_boost_timer = maxf(0.0, king_loyalty_boost_timer - delta)
	var loyalty_bonus: float = 0.2 if king_loyalty_boost_timer > 0.0 else 0.0
	drives["loyalty"] = clampf(loyalty + loyalty_bonus, 0.0, 1.0)
	drives["pack"] = clampf(float(_count_allies_in_radius(PACK_FORM_RADIUS, 4)) / 4.0, 0.0, 1.0)
	drives["bravado"] = clampf(brav, 0.0, 1.0)
	drives["fatigue"] = clampf(_time_since_rest / 120.0, 0.0, 1.0)
	var fear_cur: float = GoblinCurvesScript.clamp01((1.0 - _morale) * 0.5 + GoblinCurvesScript.clamp01(_burst_damage / float(maxi(1, max_hp))) * 0.3 + danger_prox * 0.2 + (0.25 if villager_shout_timer > 0.0 else 0.0) + _fear_event_boost)
	drives["fear"] = _apply_profile_curve(prof, "fear", fear_cur, fear_cur)

func _pick_assigned_warrior() -> void:
	_assigned_warrior = null
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return
	var best: Node = null
	var best_score: float = -9999.0
	for g: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(g) or g == self:
			continue
		if _unreachable_stimuli.has(int(g.get_instance_id())):
			continue
		if not ("goblin_type" in g) or int(g.goblin_type) != int(GoblinType.WARRIOR):
			continue
		if "alive" in g and not g.alive:
			continue
		if "state" in g and int(g.state) in [State.FLEEING, State.HEALING]:
			continue
		var d: float = global_position.distance_to((g as Node2D).global_position)
		if d > _personal_leash() * 1.5:
			continue
		if (g as Node2D).global_position.distance_to(_home_pos()) > _personal_leash() * 1.6:
			continue
		var s: float = float(g.level) * 2.0 + float(g.attack_damage) * 0.5 + float(g.hp) / float(maxi(1, g.max_hp)) * 3.0 - d / 100.0
		if s > best_score:
			best_score = s
			best = g
	_assigned_warrior = best

func _pick_pack_leader() -> void:
	_pack_leader = null
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return
	var best: Node = null
	var best_score: float = -9999.0
	for g: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(g) or g == self:
			continue
		if _unreachable_stimuli.has(int(g.get_instance_id())):
			continue
		if "alive" in g and not g.alive:
			continue
		if "state" in g and int(g.state) in [State.FLEEING, State.HEALING]:
			continue
		if "goblin_type" in g and int(g.goblin_type) == int(GoblinType.ARCHER):
			continue
		var d: float = global_position.distance_to((g as Node2D).global_position)
		if d > PACK_FORM_RADIUS * 2.0:
			continue
		var s: float = float(g.level) * 0.5 + float(g.hp) / float(maxi(1, g.max_hp))
		if "goblin_type" in g and int(g.goblin_type) == int(GoblinType.WARRIOR):
			s += 3.0
		elif "goblin_type" in g and int(g.goblin_type) == int(GoblinType.DRUMMER):
			s += 1.5
		s -= d / 100.0
		if s > best_score:
			best_score = s
			best = g
	_pack_leader = best

func _update_social_roles(delta: float) -> void:
	if goblin_type == GoblinType.DRUMMER:
		_assigned_warrior_timer -= delta
		if _assigned_warrior != null and is_instance_valid(_assigned_warrior):
			if global_position.distance_to((_assigned_warrior as Node2D).global_position) > _personal_leash() * 1.5 or ( _assigned_warrior as Node2D).global_position.distance_to(_home_pos()) > _personal_leash() * 1.6 or _unreachable_stimuli.has(int(_assigned_warrior.get_instance_id())):
				_assigned_warrior = null
				_assigned_warrior_timer = 4.0
		if _assigned_warrior_timer <= 0.0:
			_assigned_warrior_timer = 4.0
			_pick_assigned_warrior()
		# Барабанный зов: если барабанщик долго не вёл воина, он сам созывает отряд барабаном.
		_drum_call_timer -= delta
		if _drum_call_timer <= 0.0:
			_drum_call_timer = 25.0
			if GWApi.world_has_method(world, "spawn_drum_call"):
				GWApi.spawn_drum_call(world, global_position, self)
				_add_aptitude("support", 2.0)
	if goblin_type != GoblinType.ARCHER and goblin_type != GoblinType.DRUMMER:
		_pack_leader_timer -= delta
		if _pack_leader_timer <= 0.0 or _pack_leader == null or not is_instance_valid(_pack_leader) or _unreachable_stimuli.has(int(_pack_leader.get_instance_id())):
			_pack_leader_timer = PACK_LEADER_CHOSEN_TIME
			_pick_pack_leader()

func _find_nearest_ally(max_dist: float = 260.0) -> Node2D:
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return null
	var best: Node2D = null
	var best_d: float = max_dist
	for g: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(g) or g == self:
			continue
		if "alive" in g and not g.alive:
			continue
		if "state" in g and int(g.state) in [State.FLEEING, State.HEALING]:
			continue
		if _unreachable_stimuli.has(int(g.get_instance_id())):
			continue
		var d: float = global_position.distance_to((g as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = g
	return best

func _update_passive_regen(delta: float) -> void:
	# Out of combat -> gradually restore HP
	if state == State.ATTACKING or _combat_timer > 0.0:
		return
	if hp >= max_hp or hp <= 0:
		return
	_regen_timer -= delta
	if _regen_timer <= 0.0:
		_regen_timer = 1.0
		var heal_amt: float = float(maxi(1, int(ceil(max_hp * 0.04))))
		heal_amt *= 1.0 + tree_fx("regen_mult")
		hp = mini(max_hp, hp + int(ceil(heal_amt)))

func _update_healing(delta: float) -> void:
	if state == State.HEALING:
		_heal_timer -= delta
		_heal_dwell_cd = maxf(0.0, _heal_dwell_cd - delta)
		if _heal_timer <= 0.0:
			_heal_timer = 1.0
			if _is_escape_complete():
				hp = mini(max_hp, hp + maxi(1, int(ceil(max_hp * 0.06))))
			if _can_exit_heal():
				if _logs_enabled():
					_log("HEAL_DONE hp=%d/%d" % [hp, max_hp])
				state = State.WANDER
				_engage_lock_cd = ENGAGE_LOCK_TIME
				_flee_exit_cooldown = 8.0
				_pick_wander_target(true)

func _can_exit_heal() -> bool:
	if state != State.HEALING:
		return true
	if _heal_dwell_cd > 0.0:
		return false
	var hp_ratio: float = float(hp) / float(maxi(1, max_hp))
	if _is_escape_complete():
		return hp_ratio >= HEAL_EXIT_HP
	if not _has_enemy_within_threat_margin():
		return hp_ratio >= 0.80
	return false

func _update_carry_motivation(delta: float) -> void:
	# Drum replenishes motivation (weaker with distance); «Флаг сбора» не даёт мотивации/страха.
	var drum_inf: float = _stimulus_influence("drum")
	# Drummer role: motivates self and nearby goblins
	if goblin_type == GoblinType.DRUMMER:
		if _assigned_warrior != null and is_instance_valid(_assigned_warrior):
			if global_position.distance_to((_assigned_warrior as Node2D).global_position) < 100.0:
				drum_inf = maxf(drum_inf, 0.7)
		drum_inf = maxf(drum_inf, 0.6)
		_apply_drummer_aura(delta)
	if drum_inf > 0.01:
		var motiv_recover_mult: float = 1.0 + tree_fx("carry_recover_mult")
		carry_motivation += drum_inf * delta * 18.0 * motiv_recover_mult
	if goblin_type == GoblinType.PEON and drum_inf > 0.15:
		# Слушая барабан (в т.ч. барабанный зов), пеон учится ритму и поддержке отряда.
		_add_aptitude("support", delta * DRUM_STIM_SUPPORT_PER_SEC * drum_inf)
	# Drains only when actually moving the stretcher (full crew carrying).
	if state == State.CARRYING and king != null and is_instance_valid(king) and king.can_move():
		var drain_mult: float = 1.0
		if GWApi.world_has_method(world, "get_carry_drain_multiplier"):
			drain_mult = GWApi.get_carry_drain_multiplier(world)
		drain_mult *= maxf(0.1, 1.0 + tree_fx("carry_drain_mult"))
		drain_mult *= maxf(0.1, 1.0 + _gear_bonus_sum("carry_drain"))
		carry_motivation -= delta * CARRY_DRAIN_PER_SEC * drain_mult
		_add_aptitude("carry", delta * CARRY_APTITUDE_PER_SEC)
		# Переноска носилок — тоже труд и опыт, но срезана вдвое, чтобы не была единственным путём роста.
		_carry_exp_acc += delta * CARRY_EXP_PER_SEC
		if _carry_exp_acc >= 1.0:
			var ex_gain: int = int(floor(_carry_exp_acc))
			_carry_exp_acc -= float(ex_gain)
			gain_exp(ex_gain)
	carry_motivation = clampf(carry_motivation, 0.0, 100.0)
	if state == State.CARRYING:
		var floor_m: float = tree_fx("carry_motivation_floor")
		if floor_m > 0.0:
			carry_motivation = maxf(carry_motivation, floor_m)

func _food_gain_for(food_node: Variant) -> float:
	# Вариант A: аппетит растёт с уровнем; «Сытная похлёбка» умножает базовую сытость до деления.
	var base: float = MeatDropsScript.food_base_nutrition(food_node)
	var upgrade_mult: float = 1.0
	if GWApi.world_has_method(world, "get_food_upgrade_multiplier"):
		upgrade_mult = float(GWApi.get_food_upgrade_multiplier(world))
	return MeatDropsScript.food_gain(base, level, upgrade_mult)

func consume_food_node(food_node: Variant) -> float:
	# Единая точка поедания для FOOD (M1: рацион, дикие ресурсы и мясо с убитых).
	if food_node == null or not is_instance_valid(food_node):
		return 0.0
	if ("taken" in food_node) and bool(food_node.taken):
		return 0.0
	var base_nutrition: float = MeatDropsScript.food_base_nutrition(food_node)
	var gain: float = _food_gain_for(food_node)
	carry_motivation = clampf(carry_motivation + gain, 0.0, 100.0)
	var kind: String = str(food_node.food_kind) if "food_kind" in food_node else ""
	var source_type: String = str(food_node.source_type) if "source_type" in food_node else ""
	var pos: Vector2 = (food_node as Node2D).global_position if food_node is Node2D else global_position
	if food_node.has_method("take"):
		food_node.take()
	else:
		food_node.queue_free()
	if GWApi.world_has_method(world, "on_food_eaten"):
		GWApi.on_food_eaten(world, self, kind, base_nutrition, gain, source_type)
	elif GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, "food_eaten")
	if _logs_enabled():
		_log("EAT_FOOD kind=%s base=%.0f gain=%.1f lv=%d appet=%.2f motiv=%.0f" % [kind, base_nutrition, gain, level, MeatDropsScript.appetite_mult(level), carry_motivation])
	if kind == "meat" and GWApi.world_has_method(world, "spawn_float_text") and world is Node and (world as Node).is_inside_tree():
		GWApi.spawn_float_text(world, pos + Vector2(0, -20), "+%d мотивации (мясо)" % int(round(gain)), Color(1.0, 0.62, 0.48))
	return gain

func _maybe_eat_food() -> void:
	# Автопоедание при низкой мотивации: сытость считается с аппетитом уровня (вариант A).
	if carry_motivation >= 90.0:
		return
	if state in [State.FLEEING, State.HEALING]:
		return
	if world == null or not GWApi.world_has_method(world, "get_stimuli"):
		return
	for s: Variant in GWApi.get_stimuli(world, "food"):
		if not is_instance_valid(s):
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d < 26.0:
			if "taken" in s and s.taken:
				continue
			consume_food_node(s)
			break

func _policy_tree_active() -> bool:
	return world != null and (GWApi.has_prop(world, "policy_tree_enabled")) and bool(GWApi.policy_tree_enabled(world))

func _is_needs_commit_action(action: String) -> bool:
	return brain.is_needs_commit_action(action)

func _policy_bonus_for(action: String, base: float = 0.25, max_bonus: float = POLICY_BONUS_MAX) -> float:
	return brain.policy_bonus_for(action, base, max_bonus)

func _pick_action_with_hysteresis(candidates: Array, raw_best_action: String, raw_best_score: float) -> Dictionary:
	return brain.pick_action_with_hysteresis(candidates, raw_best_action, raw_best_score)

func _pack_follow_needed() -> bool:
	if _pack_leader == null or not is_instance_valid(_pack_leader) or not _free_for_self() \
			or float(drives.get("pack", 0.0)) <= 0.25 or _unreachable_stimuli.has(int(_pack_leader.get_instance_id())):
		_pack_following = false
		return false
	var ld: float = global_position.distance_to((_pack_leader as Node2D).global_position)
	if _pack_following:
		if ld <= PACK_FOLLOW_STOP_DIST:
			_pack_following = false
	elif ld > PACK_FOLLOW_START_DIST:
		_pack_following = true
	return _pack_following

func _drummer_follow_needed() -> bool:
	if goblin_type != GoblinType.DRUMMER or not _free_for_self() or _assigned_warrior == null \
			or not is_instance_valid(_assigned_warrior) or _unreachable_stimuli.has(int(_assigned_warrior.get_instance_id())):
		_drummer_following = false
		return false
	var wd: float = global_position.distance_to((_assigned_warrior as Node2D).global_position)
	if wd > _personal_leash() * 1.5:
		_drummer_following = false
		return false
	if _drummer_following:
		if wd <= DRUMMER_FOLLOW_STOP_DIST:
			_drummer_following = false
	elif wd > DRUMMER_FOLLOW_START_DIST:
		_drummer_following = true
	return _drummer_following

func _note_king_defended(enemy: Variant, mode: String) -> void:
	if _king_defend_notice_cd > 0.0 or world == null:
		return
	_king_defend_notice_cd = 20.0
	if GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, "king_defended")
	if GWApi.world_has_method(world, "note_king_defense_incident"):
		GWApi.note_king_defense_incident(world)
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "king_defended", {
			"by": goblin_name, "by_id": str(get_instance_id()), "mode": mode,
			"enemy": _entity_name(enemy), "x": global_position.x, "y": global_position.y,
		})

func _decide() -> void:
	_decision_depth += 1
	if _decision_depth == 1:
		_decision_ctx.begin()
	_decide_impl()
	_decision_depth -= 1
	if _decision_depth == 0:
		_decision_ctx.end()


func _decide_impl() -> void:
	if king == null or map == null:
		return
	if state == State.FLEEING:
		return
	if state == State.HEALING:
		# Единое правило выхода из лечения (dwell + HP + безопасность).
		if _can_exit_heal():
			state = State.WANDER
			_engage_lock_cd = ENGAGE_LOCK_TIME
			_flee_exit_cooldown = 8.0
			_pick_wander_target(true)
		return
	# P1-A: policy tree оценивается до _should_flee(), чтобы policy-trace попадал и в штатный побег;
	# сам побег остаётся за _should_flee() и правилами носильщика (без принудительного policy-возврата).
	var policy_pref: String = ""
	var policy_path_local: String = ""
	var policy_result: Dictionary = {}
	var policy_trace: Array = []
	_decide_policy_action = ""
	_decide_policy_confidence = 0.0
	if _policy_tree_active():
		policy_result = PolicyTree.evaluate(self)
		policy_pref = str(policy_result.get("action", ""))
		policy_path_local = str(policy_result.get("path", ""))
		policy_trace = policy_result.get("trace", [])
		_decide_policy_action = policy_pref
		_decide_policy_confidence = float(policy_result.get("confidence", 0.0))
		policy_action = policy_pref
		policy_path = policy_path_local
	else:
		policy_action = ""
		policy_path = ""
	var flee_extra: Dictionary = {}
	if policy_pref == "flee":
		flee_extra = {
			"policy_action": policy_pref,
			"policy_path": policy_path_local,
			"policy_weight": float(policy_result.get("weight", 0.0)),
			"policy_confidence": float(policy_result.get("confidence", 0.0)),
			"policy_reason": str(policy_result.get("reason", "")),
			"policy_alternatives": policy_result.get("alternatives", []),
			"policy_trace": policy_trace,
		}
	if _should_flee():
		_start_flee(flee_extra)
		return
	# SAFETY: носильщик держит носилки, пока HP выше 22% и король ещё может ехать.
	if state == State.CARRYING and float(hp) / float(maxi(1, max_hp)) < 0.22:
		_start_flee(flee_extra)
		return
	if state == State.CARRYING and float(hp) / float(maxi(1, max_hp)) < 0.30 \
			and (king == null or not is_instance_valid(king) or not king.can_move()):
		_start_flee(flee_extra)
		return
	# Поход на стоянку в лавку/кузню: держим намерение, пока стоянка жива и нет угрозы рядом.
	if _shop_trip_kind != "":
		if _shop_trip_continues():
			return
	# P0: пока идём к цели грабежа или уже грабим, держим намерение (не сбрасываем путь/таймер на каждом think).
	if state == State.LOOTING or (state == State.MOVE_TO_TARGET and bool(get_meta("want_loot", false))):
		if (state == State.LOOTING and _can_complete_raid_target()) or (state != State.LOOTING and _can_keep_raid_target()):
			_current_choice = "raid_village"
			return
		if state == State.LOOTING and not _can_complete_raid_target() and _can_keep_raid_target():
			# Гоблина слегка оттеснили от здания (<LOOT_REACH_DIST): дойдём обратно, а не начинаем рейд заново.
			state = State.MOVE_TO_TARGET
			_go_to(_loot_target.get("pos", (_raid_village as Node2D).global_position))
			return
		_abort_loot(false)
		return

	if state == State.CARRYING:
		_current_choice = "carry"
		_needs_commit_action = ""
		_needs_commit_cd = 0.0
		_record_action_history("carry")
		if not is_instance_valid(king):
			_detach_from_king(true, "king_invalid")
			return
		# If no destination designated, hold a short grace period (waypoint/pause tolerance) before detaching.
		if not ("has_target" in king and king.has_target):
			# После прибытия короля даём отряду 4.5 с на стыковку/защиту у носилок,
			# затем оставляем гоблина у короля (wander_away=false), а не уводим в сторону.
			if _carry_no_target_time < 4.5:
				return
			if _logs_enabled():
				_log("DETACH reason=no_target")
			_record_decision("detach", "no_target", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_end"})
			_detach_from_king(false, "no_target")
			return
		# King under attack / in danger => drop stretcher and defend (group-aware).
		# P1: пока король ещё может ехать (экипаж >= carriers_needed), носильщики не бросают носилки.
		if not king.can_move():
			var def_target: Node2D = _find_enemy_near_king()
			if def_target != null:
				var plan_def: Dictionary = _best_attack_plan(true)
				if plan_def.has("target") and plan_def["target"] != null and not plan_def.get("rejected", false):
					if _logs_enabled():
						_log("DETACH reason=defend_king")
					_record_decision("detach", "defend_king", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_interrupt"})
					_detach_from_king(false, "defend_king")
					_attack_target = plan_def["target"]
					_attack_commit_cd = attack_commit_time
					_current_choice = "attack"
					state = State.ATTACKING
					path = PackedVector2Array()
					path_index = 0
					_go_to((_attack_target as Node2D).global_position)
					_note_king_defended(_attack_target, "drop_carry")
					return
				# План отклонён (силы/ratio), но король реально в опасности: не бежать блуждать, а занять позицию у короля.
				if ("under_attack_timer" in king) and float(king.under_attack_timer) > 0.0:
					if _logs_enabled():
						_log("DETACH reason=defend_king_guard")
					_record_decision("detach", "defend_king_guard", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_interrupt"})
					_detach_from_king(false, "defend_king_guard")
					state = State.MOVE_TO_TARGET
					_current_choice = "defend_king"
					_attack_target = def_target
					_guard_anchor_pos = _king_guard_point()
					_go_to(_guard_anchor_pos)
					_note_king_defended(def_target, "guard_king")
					return
		# Эстафета: на низкой мотивации отдаём слот relief-гоблину рядом, пока король ещё может ехать.
		# Один relay на короля за RELAY_LOCK (защита от одновременного сброса всех 4 носильщиков).
		if carry_motivation > 0.0 and carry_motivation <= RELAY_LOW and king.can_move() \
				and not king.has_free_slot() and ("relay_lock" in king) and float(king.relay_lock) <= 0.0:
			var relief: Node = _find_relief_carrier()
			if relief != null:
				if "relay_lock" in king:
					king.relay_lock = RELAY_LOCK
				_relay_cd = RELAY_REST
				_record_decision("detach", "relay", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_relay", "relief": str(relief.name)})
				_detach_from_king(false, "relay")
				if relief.has_method("_start_carry"):
					relief._start_carry()
				_stat("carry_relay")
				return
		# Meter empty => leave stretcher and go do own business.
		if carry_motivation <= 0.0:
			if _logs_enabled():
				_log("DETACH reason=no_motivation")
			_record_decision("detach", "no_motivation", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_drop"})
			_detach_from_king(true, "no_motivation")
		return

	# Defend king when attacked or enemies are close to him (not carrying)
	if is_instance_valid(king):
		var def_target2: Node2D = _find_enemy_near_king()
		if def_target2 != null and not _should_defend_king():
			def_target2 = null
		if def_target2 != null:
			var plan_def2: Dictionary = _best_attack_plan(true)
			var was_king_defending: bool = state == State.ATTACKING and _current_choice == "attack"
			if plan_def2.has("target") and plan_def2["target"] != null and not plan_def2.get("rejected", false):
				var same_target: bool = _attack_target == plan_def2["target"] and state == State.ATTACKING
				_attack_target = plan_def2["target"]
				_attack_commit_cd = attack_commit_time
				_current_choice = "attack"
				state = State.ATTACKING
				if not same_target:
					path = PackedVector2Array()
					path_index = 0
					_go_to((_attack_target as Node2D).global_position)
				if not was_king_defending:
					_note_king_defended(_attack_target, "guard_king")
				return
			if ("under_attack_timer" in king) and king != null and is_instance_valid(king) and float(king.under_attack_timer) > 0.0:
				# Нет валидного плана атаки — встать рядом с королём (фиксированная точка, не каждый think новая).
				var anchor: Vector2 = _king_guard_point()
				var already_guarding: bool = _current_choice == "defend_king" and state in [State.MOVE_TO_TARGET, State.IDLE]
				state = State.MOVE_TO_TARGET
				_current_choice = "defend_king"
				_attack_target = def_target2
				_guard_anchor_pos = anchor
				if not already_guarding or path.is_empty() or path_index >= path.size() or target_pos.distance_to(anchor) > 32.0:
					_go_to(anchor)
				if not was_king_defending:
					_note_king_defended(def_target2, "guard_king")
				return

	# Лучник не любит ближний бой: если враг подошёл вплотную — сбрасываем атаку и ищем союзника.
	if goblin_type == GoblinType.ARCHER and state == State.ATTACKING and _attack_target != null and is_instance_valid(_attack_target) and not ("lair_id" in _attack_target and not ("enemy_type" in _attack_target)):
		if global_position.distance_to(_attack_target.global_position) < ARCHER_SOLO_DANGER_DIST:
			_attack_target = null
			state = State.WANDER

	# If currently attacking, keep commitment unless situation got bad / we must flee
	if state == State.ATTACKING and _attack_target != null and is_instance_valid(_attack_target):
		if _unreachable_stimuli.has(int(_attack_target.get_instance_id())):
			_attack_target = null
			state = State.WANDER
			_pick_wander_target(true)
		if _should_flee():
			_start_flee(flee_extra)
			return
		if "lair_id" in _attack_target and not ("enemy_type" in _attack_target):
			# Атака логова держится, пока жива награда и план остаётся выгодным
			var lair_plan: Dictionary = _best_lair_attack_plan()
			if _has_lair_bounty(int(_attack_target.lair_id)) and lair_plan.has("target") and lair_plan["target"] == _attack_target and not lair_plan.get("rejected", false):
				var r_lair: float = float(lair_plan.get("ratio", 0.0))
				var req_lair: float = float(lair_plan.get("required", ATTACK_RATIO_REQUIRED))
				if r_lair >= req_lair - HOLD_RATIO_MARGIN or _attack_commit_cd > 0.0:
					_current_choice = "attack_lair"
					return
		else:
			var keep_plan: Dictionary = _best_attack_plan(false)
			if keep_plan.has("target") and keep_plan["target"] == _attack_target and not keep_plan.get("rejected", false):
				var r_keep: float = float(keep_plan.get("ratio", 0.0))
				var req_keep: float = float(keep_plan.get("required", ATTACK_RATIO_REQUIRED))
				if r_keep >= req_keep - HOLD_RATIO_MARGIN or _attack_commit_cd > 0.0:
					_current_choice = "attack"
					return
		# target lost/bad: disengage
		_attack_target = null
		state = State.WANDER
		_engage_lock_cd = 0.5

	# Короля несут к точке — остальные гоблины сбегаются вокруг и сопровождают его.
	# Гистерезис: только что выбранный carry не прерывается escort-веткой 4 с.
	if _should_escort_king() and _carry_commit_cd <= 0.0:
		_current_choice = "escort"
		if _escort_commit_cd <= 0.0:
			_escort_commit_cd = ESCORT_COMMIT_TIME
		_record_action_history("escort")
		if _last_choice_action != "escort":
			var escort_extra: Dictionary = {"carry_need": _carry_need_factor()}
			if policy_pref == "escort":
				escort_extra["policy_action"] = policy_pref
				escort_extra["policy_path"] = policy_path_local
				escort_extra["policy_weight"] = float(policy_result.get("weight", 0.0))
				escort_extra["policy_confidence"] = float(policy_result.get("confidence", 0.0))
				escort_extra["policy_reason"] = str(policy_result.get("reason", ""))
				escort_extra["policy_alternatives"] = policy_result.get("alternatives", [])
				escort_extra["policy_trace"] = policy_trace
			_record_decision("escort", "king_moving", 0.5, king, escort_extra)
			_last_choice_action = "escort"
		if state != State.GUARDING or path.is_empty():
			_start_escort_king()
		return

	# --- Экспедиция: удержание на ключе/клетке до завершения подбора/канала ---
	if _exp_goal_kind != "":
		if _keep_expedition_intent():
			_current_choice = _exp_goal_kind
			return
	# --- «Флаг сбора»: удержание на точке сбора и безопасный путь к флагу ---
	if _flag_hold_timer > 0.0 or _flag_hold_node != null:
		var fl_h: Node = _flag_hold_node
		var hold_ok: bool = false
		if _flag_hold_timer > 0.0 and fl_h != null and is_instance_valid(fl_h) and (fl_h is Node2D):
			var fl2: Node2D = fl_h as Node2D
			var taken_h: bool = ("taken" in fl_h) and bool(fl_h.taken)
			var ne_h: Node2D = _find_nearest_enemy()
			var foe_hd: float = global_position.distance_to(ne_h.global_position) if ne_h != null and is_instance_valid(ne_h) else 9999.0
			if not taken_h and float(hp) / float(maxi(1, max_hp)) >= FLAG_ABORT_HP_RATIO and foe_hd >= 160.0 \
					and global_position.distance_to(fl2.global_position) <= 110.0 and not _flag_node_unsafe(fl2.global_position):
				hold_ok = true
				_current_choice = "collect_flag"
				state = State.IDLE
				return
		if not hold_ok:
			_exit_flag_hold(FLAG_REVISIT_CD)
			var foe_after: Node2D = _find_nearest_enemy()
			if (foe_after != null and is_instance_valid(foe_after) and global_position.distance_to(foe_after.global_position) < 125.0) or float(hp) / float(maxi(1, max_hp)) < 0.35:
				_start_flee(flee_extra)
				return

	if state == State.MOVE_TO_TARGET and bool(get_meta("want_collect_flag", false)):
		var f_en: Node2D = _gather_target as Node2D if is_instance_valid(_gather_target) and _gather_target is Node2D else null
		var ne_ef: Node2D = _find_nearest_enemy()
		var ef_d: float = global_position.distance_to(ne_ef.global_position) if ne_ef != null and is_instance_valid(ne_ef) else 9999.0
		var low_hp_ef: bool = float(hp) / float(maxi(1, max_hp)) < FLAG_ABORT_HP_RATIO
		var foe_close_ef: bool = ef_d < FLAG_ABORT_ENEMY_DIST
		var flag_bad_ef: bool = f_en == null or not is_instance_valid(f_en) or (("taken" in f_en) and bool(f_en.taken)) or _flag_node_unsafe(f_en.global_position)
		if low_hp_ef or foe_close_ef or flag_bad_ef:
			var reason_ef: String = "low_hp" if low_hp_ef else ("enemy_close" if foe_close_ef else "flag_danger")
			var flee_ef: bool = _should_flee() or low_hp_ef or ef_d < 120.0
			_abort_collect_flag(f_en, reason_ef, flee_ef)
			return
		# Если королю срочно нужны носильщики — не блокируем пересмотр в пользу carry (ниже по обычной utility).
		var carrier_need_ef: bool = king != null and is_instance_valid(king) and ("has_target" in king) and bool(king.has_target) and king.has_free_slot() and carry_motivation > 5.0
		if not carrier_need_ef:
			_current_choice = "collect_flag"
			return

	var best_action: String = "wander"
	var best_score: float = -1.0
	var candidates: Array = []

	# cancel roam when king needs help
	if king != null and is_instance_valid(king):
		if _king_in_danger() or (king.has_target and king.has_free_slot() and carry_motivation > 5.0):
			_cancel_roam()

	# --- Оценка потребностей и ресурсов вынесена в GoblinBrain ---
	var raid_village: Node = null
	var raid_target: Dictionary = {}
	var needs_res: Dictionary = brain.evaluate_needs(self, policy_pref)
	var raid_cand_reason: String = str(needs_res.get("raid_reason", ""))
	for cand: Variant in needs_res.get("candidates", []):
		if not (cand is Dictionary):
			continue
		var ncd: Dictionary = cand
		candidates.append(ncd)
		var nsc: float = float(ncd.get("score", 0.0))
		if nsc > best_score:
			best_score = nsc
			best_action = str(ncd.get("action", "wander"))
	# --- Экспедиционные цели (ключи/клетки рядом с королём) — консервативно ---
	var exp_cand: Dictionary = brain.evaluate_expedition(self)
	if not exp_cand.is_empty():
		candidates.append(exp_cand)
		var ecs: float = float(exp_cand.get("score", 0.0))
		if ecs > best_score:
			best_score = ecs
			best_action = str(exp_cand.get("action", ""))
	if candidates.is_empty():
		candidates.append({"action":"wander","score":GoblinBrainScript.WANDER_BASE_SCORE,"reason":"default"})
		best_score = GoblinBrainScript.WANDER_BASE_SCORE
		best_action = "wander"

	# --- Fight nearby enemy (group-aware): скоринг вынесен в GoblinCombatPlanner (шаг 10) ---
	var decide_state: Dictionary = {"candidates": candidates, "best_score": best_score, "best_action": best_action}
	var plan: Dictionary = GoblinCombatPlannerScript.evaluate_attack_candidate(self, policy_pref, decide_state)
	# --- Штурм логова (только если игрок назначил награду за логово) ---
	# Под атакой гоблин не ломает то, что не причиняет вреда, а отвечает угрозе.
	var under_attack: bool = _under_attack_now()
	var best_lair_plan: Dictionary = GoblinCombatPlannerScript.evaluate_lair_candidate(self, policy_pref, under_attack, decide_state)
	best_score = float(decide_state["best_score"])
	best_action = str(decide_state["best_action"])

	# --- Социальные действия: оценка вынесена в GoblinBrain ---
	for cand: Variant in brain.evaluate_social(self):
		if not (cand is Dictionary):
			continue
		var scd: Dictionary = cand
		candidates.append(scd)
		var ssc: float = float(scd.get("score", 0.0))
		if ssc > best_score:
			best_score = ssc
			best_action = str(scd.get("action", "wander"))

	# --- Гистерезис выбора: инерция/маржа и commit-окно needs-действий ---
	var raw_best_action: String = best_action
	var chosen_res: Dictionary = _pick_action_with_hysteresis(candidates, best_action, best_score)
	best_action = str(chosen_res.get("action", best_action))
	best_score = float(chosen_res.get("score", best_score))
	var hysteresis_kept: bool = best_action != raw_best_action
	# Горизонт 2 (schema=2, аддитивно): счётчики гистерезиса/commit в обход обрезки логов.
	if hysteresis_kept:
		_stat("hyst_kept")
		if str(chosen_res.get("source", "")) == "commit":
			_stat("commit_kept")
		else:
			_stat("margin_kept")
	var chosen_cand: Dictionary = {}
	if chosen_res.has("candidate") and chosen_res["candidate"] is Dictionary:
		chosen_cand = chosen_res["candidate"]
	if best_action == "attack" or best_action == "attack_lair":
		if chosen_cand.has("target") and chosen_cand.get("target") != null and is_instance_valid(chosen_cand.get("target")):
			_attack_target = chosen_cand.get("target")
	elif state != State.ATTACKING:
		_attack_target = null
	if chosen_cand.has("target") and best_action in ["stone", "eat_food", "gold", "rally", "explore", "seek_ally", "follow_warrior", "follow_pack", "collect_flag"]:
		_gather_target = chosen_cand.get("target")
	elif best_action == "raid_village":
		raid_village = chosen_cand.get("village", null)
		raid_target = chosen_cand.get("loot_target", {})
	else:
		_gather_target = null
	if best_action not in ["collect_key", "rescue_cage"]:
		_exp_goal_kind = ""
	_current_choice = best_action
	if _is_needs_commit_action(best_action):
		if _needs_commit_action != best_action or _needs_commit_cd <= 0.0:
			_needs_commit_action = best_action
			_needs_commit_cd = NEEDS_COMMIT_TIME
	else:
		_needs_commit_action = ""
		_needs_commit_cd = 0.0
	if best_action == "carry":
		_carry_commit_cd = CARRY_COMMIT_TIME

	# Idle autonomy: лечение на стоянке (низкий HP без цели короля) приоритетно над
	# мирными сборами, но не прерывает бой/переноску/экспедицию/флаг.
	var used_idle_fallback: bool = false
	if best_action not in ["carry", "attack", "attack_lair", "flee", "defend_king", "escort", "collect_key", "rescue_cage"]:
		used_idle_fallback = _try_idle_fallback()
		if used_idle_fallback:
			best_action = "wander"
	# Лагерное дежурство: пока король без цели и в лагере/рядом, бойцы (2 пары по
	# formation_slot, без лучников/барабанщиков) стоят у носилок, а не разбегаются.
	if best_action == "wander" and not used_idle_fallback and _camp_active_without_target() \
			and not _king_in_danger() and not _under_attack_now() \
			and goblin_type != GoblinType.ARCHER and goblin_type != GoblinType.DRUMMER \
			and formation_slot() <= 3 and float(hp) / float(maxi(1, max_hp)) >= 0.55:
		var standby_enemy: Node2D = _find_nearest_enemy()
		if standby_enemy == null or global_position.distance_to(standby_enemy.global_position) >= 140.0:
			_idle_fallback_target = _king_guard_point()
			used_idle_fallback = true
	if best_action == "wander" and not used_idle_fallback and _free_for_self() and _roam_timer <= 0.0 and _roam_cd <= 0.0:
		var roam_leash: float = _personal_leash()
		var roam_home: Vector2 = _home_pos()
		var roam_dist: float = global_position.distance_to(roam_home)
		var roam_dist_factor: float = clampf(roam_dist / maxf(100.0, roam_leash), 0.0, 2.0)
		var base_p_roam: float = 0.05 + 0.15 * _ambition()
		if roam_dist > roam_leash:
			base_p_roam *= 0.1
		if _camp_active_without_target():
			base_p_roam *= 0.25
		var p_roam: float = clampf(base_p_roam * (1.0 + roam_dist_factor * 0.3), 0.0, 0.50)
		if randf() < p_roam:
			_begin_roam()
		# if roaming, keep wandering around anchor
		if _roam_timer > 0.0:
			best_action = "wander"

	# Совместимость геймплея: таймер барабанного зова исторически сбрасывался при любом
	# расхождении best_action с последней записанной записью (включая события). Сохраняем это
	# поведение до отдельного балансового батча, чтобы фикс телеметрии не менял бой.
	if best_action != _last_logged_action:
		if best_action == "follow_warrior":
			_drum_call_timer = 20.0
		_last_logged_action = best_action

	# Decision log (throttled by change of the chosen action; событийные записи _last_choice_action не меняют)
	if best_action != _last_choice_action:
		var prev := _last_choice_action
		if best_action == "follow_pack":
			_stat("pack_formed")
		elif best_action == "seek_ally":
			_stat("archer_joined_ally")
		elif best_action == "follow_warrior":
			_stat("drum_followed_warrior")
		var reason := "utility"
		if best_action == "carry": reason = "carry_target"
		elif best_action == "attack": reason = "attack_plan"
		elif best_action == "flee": reason = "danger"
		elif best_action == "eat_food": reason = "food_or_motivation"
		elif best_action == "gold": reason = "gold_nearby"
		elif best_action == "explore": reason = "explore_reward"
		elif best_action == "stone": reason = "gather_stone"
		elif best_action == "raid_village": reason = str(raid_cand_reason) if raid_cand_reason != "" else "village_raid"
		elif best_action == "attack_lair": reason = "lair_bounty"
		elif best_action == "seek_ally": reason = "archer_seek_shield"
		elif best_action == "follow_warrior": reason = "drum_support"
		elif best_action == "follow_pack": reason = "pack_follow"
		elif best_action == "wander": reason = str(chosen_cand.get("reason", "default"))
		elif best_action == "collect_flag": reason = str(chosen_cand.get("reason", "collection_flag"))
		# pick top alternatives (excluding chosen action when possible)
		var sorted_cands := candidates.duplicate()
		sorted_cands.sort_custom(func(a,b): return float(a.get("score",0.0)) > float(b.get("score",0.0)))
		var alts: Array = []
		for c in sorted_cands:
			if str(c.get("action","")) == best_action:
				continue
			alts.append(c)
			if alts.size() >= 2:
				break
		if _logs_enabled():
			_log("DECIDE action=%s score=%.2f hp=%d/%d motiv=%.0f carry_need=%.2f roam=%s alt1=%s/%.2f alt2=%s/%.2f" % [best_action, best_score, hp, max_hp, carry_motivation, _carry_need_factor(), str(_roam_timer > 0.0), str(alts[0].get("action","")) if alts.size()>0 else "-", float(alts[0].get("score",0.0)) if alts.size()>0 else 0.0, str(alts[1].get("action","")) if alts.size()>1 else "-", float(alts[1].get("score",0.0)) if alts.size()>1 else 0.0])
		var nearest := _find_nearest_enemy()
		var extra := {
			"prev": prev,
			"hysteresis_kept": hysteresis_kept,
			"needs_commit": _needs_commit_action,
			"carry_need": _carry_need_factor(),
			"roam": _roam_timer > 0.0,
			"state": str(state),
			"hp_pct": float(hp) / float(maxi(1,max_hp)),
			"dist_king": global_position.distance_to(king.global_position) if king != null and is_instance_valid(king) else 0.0,
			"leash": _personal_leash(),
			"danger_now": clampf(1.0 - (global_position.distance_to(nearest.global_position) / 250.0), 0.0, 1.0) if nearest != null else 0.0,
		}
		if policy_pref != "":
			extra["policy_action"] = policy_pref
			extra["policy_path"] = policy_path_local
			extra["policy_weight"] = float(policy_result.get("weight", 0.0))
			extra["policy_confidence"] = float(policy_result.get("confidence", 0.0))
			extra["policy_reason"] = str(policy_result.get("reason", ""))
			extra["policy_alternatives"] = policy_result.get("alternatives", [])
			extra["policy_trace"] = policy_trace
		var all_slim: Array = []
		for c in sorted_cands:
			all_slim.append({"action": str(c.get("action","")), "score": float(c.get("score",0.0)), "reason": str(c.get("reason",""))})
			if all_slim.size() >= 8:
				break
		extra["all_candidates"] = all_slim
		_last_candidates_debug = all_slim.duplicate(true)
		if best_action == "attack" and _attack_target != null and is_instance_valid(_attack_target):
			extra["ratio"] = float(plan.get("ratio", 0.0))
			extra["required"] = float(plan.get("required", 0.0))
			extra["allies"] = int(plan.get("allies", 0))
			extra["enemy_power"] = float(plan.get("enemy_power", 0.0))
		elif best_action == "attack_lair" and _attack_target != null and is_instance_valid(_attack_target):
			extra["ratio"] = float(best_lair_plan.get("ratio", 0.0))
			extra["required"] = float(best_lair_plan.get("required", 0.0))
			extra["allies"] = int(best_lair_plan.get("allies", 0))
			extra["enemy_power"] = float(best_lair_plan.get("enemy_power", 0.0))
			extra["lair_id"] = int(_attack_target.lair_id) if ("lair_id" in _attack_target) else -1
			extra["lair_hp"] = int(_attack_target.hp) if ("hp" in _attack_target) else -1
		var dec_target: Variant = _attack_target if (best_action == "attack" or best_action == "attack_lair") else _gather_target
		_record_decision(best_action, reason, best_score, dec_target, extra, alts)
		_last_choice_action = best_action

	GoblinActionsScript.execute(self, {
		"best_action": best_action,
		"plan": plan,
		"best_lair_plan": best_lair_plan,
		"raid_village": raid_village,
		"raid_target": raid_target,
		"chosen_cand": chosen_cand,
	})

func _carry_need_factor() -> float:
	if king == null:
		return 0.0
	if not king.has_free_slot():
		return 0.0
	# Carry only when there is a designated movement target
	if not king.has_target:
		return 0.0
	var need: float = 1.0
	if king.attached_carriers < king.carriers_needed:
		need += 0.6
	# Slight distance factor
	var d: float = global_position.distance_to(king.global_position)
	var dist_factor: float = 1.0 - clampf(d / 700.0, 0.0, 1.0)
	return need * (0.5 + 0.5 * dist_factor)

func _apply_drummer_aura(delta: float) -> void:
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return
	var aura_radius: float = DRUMMER_AURA_RADIUS * spec_aura_radius_mult * (1.0 + tree_fx("aura_radius_mult"))
	if goblin_type == GoblinType.DRUMMER:
		aura_radius *= 1.0 + _gear_bonus_sum("aura_radius")
	# П1: накопленная поддержка усиливает ауру (до +30%).
	var support_mult: float = 1.0 + drummer_support_aura_bonus()
	var tree_power: float = 1.0 + tree_fx("aura_power_mult")
	var tree_motiv: float = 1.0 + tree_fx("aura_motiv_mult")
	var affected: int = 0
	for g: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(g): continue
		if g == self: continue
		var d: float = global_position.distance_to((g as Node2D).global_position)
		if d < aura_radius:
			affected += 1
			var t: float = 1.0 - clampf(d / aura_radius, 0.0, 1.0)
			var mult: float = (DRUMMER_AURA_OWN_WARRIOR_MULT if (g == _assigned_warrior) else 1.0) * spec_aura_power_mult * support_mult * tree_power
			if "carry_motivation" in g:
				# P1: аура барабанщика не перекрывает расход мотивации при переноске носилок.
				var is_carrying: bool = ("state" in g) and int(g.state) == int(State.CARRYING)
				if not is_carrying:
					g.carry_motivation = clampf(g.carry_motivation + delta * 10.0 * t * mult * tree_motiv, 0.0, 100.0)
			# Исправлено отсутствие delta: обучение у ауры барабанщика идёт по игровому времени, а не по числу тиков.
			if ("goblin_type" in g and int(g.goblin_type) == int(GoblinType.PEON)) and g.has_method("_add_aptitude"):
				g._add_aptitude("support", delta * DRUM_AURA_LEARN_PER_SEC * t * mult)
	if affected > 0:
		_add_aptitude("support", delta * 0.25 * float(affected))

func _stimulus_influence(kind: String) -> float:
	# Returns 0..~1 influence based on nearest stimulus of kind and its radius/power.
	# Исторический id "whip" — это сборный флаг: влияния страха/мотивации у него больше нет.
	if kind == "whip":
		return 0.0
	if world == null or not GWApi.world_has_method(world, "get_stimuli"):
		return 0.0
	var best: float = 0.0
	for s: Variant in GWApi.get_stimuli(world, kind):
		if not is_instance_valid(s):
			continue
		var d: float = global_position.distance_to(s.global_position)
		var r: float = s.radius if "radius" in s else 180.0
		var pval: float = s.power if "power" in s else 1.0
		if kind == "drum" and GWApi.world_has_method(world, "get_drum_radius_bonus"):
			r *= GWApi.get_drum_radius_bonus(world)
			pval *= GWApi.get_drum_power_bonus(world)
		var t: float = 1.0 - clampf(d / maxf(r, 1.0), 0.0, 1.0)
		# quadratic falloff: farther from source = much less motivation
		var inf: float = pval * t * t
		if inf > best:
			best = inf
	return clampf(best, 0.0, 1.5)

func _clear_intents() -> void:
	set_meta("want_carry", false)
	set_meta("want_eat", false)
	set_meta("want_loot", false)
	set_meta("want_collect_flag", false)
	_flag_hold_timer = 0.0
	_flag_hold_node = null
	_raid_village = null
	_loot_target = {}
	_loot_timer = 0.0
	_loot_shout_timer = 0.0

func _try_attach_to_king() -> bool:
	if not bool(get_meta("want_carry", false)) or king == null or not is_instance_valid(king):
		return false
	# P0: не прикрепляемся с мотивацией <=5 (защита от attach/detach-цикла на 0).
	if float(carry_motivation) <= 5.0:
		set_meta("want_carry", false)
		return false
	if state == State.CARRYING:
		return true
	if global_position.distance_to(king.global_position) >= 70.0:
		return false
	var slot: int = king.get_free_slot()
	if slot == -1:
		set_meta("want_carry", false)
		return false
	slot = king.request_attach(self)
	if slot == -1:
		return false
	_carry_slot = slot
	state = State.CARRYING
	_add_aptitude("carry", CARRY_ATTACH_APTITUDE)
	set_meta("want_carry", false)
	if _logs_enabled():
		_log("CARRY attached slot=%d motiv=%.1f" % [slot, carry_motivation])
	_stat("carry_attached")
	_record_decision("carry_attach", "at_stretcher", carry_motivation, king, {"slot": slot, "king_target": str(king.target_position) if king != null else "", "chain": "carry_start"})
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "carry_attach", {"by": goblin_name, "by_id": str(get_instance_id()), "slot": slot, "king_target": str(king.target_position) if king != null else ""})
	return true

func _find_relief_carrier() -> Node:
	if world == null or not GWApi.world_has_method(world, "get_goblins") or king == null or not is_instance_valid(king):
		return null
	var best: Node = null
	var best_d: float = 1e9
	var best_uid: int = 0
	for o_v: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(o_v) or o_v == self:
			continue
		var o: Node = o_v as Node
		if o == null or not ("alive" in o) or not bool(o.alive):
			continue
		if not ("state" in o):
			continue
		var ost: int = int(o.state)
		if ost in [int(State.FLEEING), int(State.HEALING), int(State.ATTACKING), int(State.CARRYING), int(State.LOOTING)]:
			continue
		# Не рвём чужие удерживаемые намерения (экспедиция/магазин/флаг сбора).
		if ("_exp_goal_kind" in o and str(o._exp_goal_kind) != "") or ("_shop_trip_kind" in o and str(o._shop_trip_kind) != ""):
			continue
		if ("_flag_hold_timer" in o and float(o._flag_hold_timer) > 0.0) or ("_flag_hold_node" in o and o._flag_hold_node != null):
			continue
		if bool(o.get_meta("want_carry", false)):
			continue
		if float(o._relay_cd) > 0.0:
			continue
		if float(o.carry_motivation) < RELIEF_MIN:
			continue
		var ohp: int = int(o.hp) if "hp" in o else 1
		var omax: int = int(o.max_hp) if "max_hp" in o else 1
		if float(ohp) / float(maxi(1, omax)) < 0.55:
			continue
		var op: Vector2 = (o as Node2D).global_position
		var dk: float = op.distance_to(king.global_position)
		if dk > RELIEF_RADIUS:
			continue
		if o.has_method("_king_in_danger") and bool(o._king_in_danger()):
			continue
		if o.has_method("_under_attack_now") and bool(o._under_attack_now()):
			continue
		var ne_o: Node2D = o._find_nearest_enemy() if o.has_method("_find_nearest_enemy") else null
		if ne_o != null and is_instance_valid(ne_o) and op.distance_to(ne_o.global_position) < 140.0:
			continue
		var uid: int = int(o._stable_uid()) if o.has_method("_stable_uid") else int(o.get_instance_id())
		if dk < best_d - 0.001 or (absf(dk - best_d) <= 0.001 and (best == null or uid < best_uid)):
			best = o
			best_d = dk
			best_uid = uid
	return best

func _camp_active_without_target() -> bool:
	if king != null and is_instance_valid(king) and ("has_target" in king) and bool(king.has_target):
		return false
	if world == null or not GWApi.world_has_method(world, "get_active_camp"):
		return false
	var c: Variant = GWApi.get_active_camp(world)
	return c != null and is_instance_valid(c) and ("active" in c) and bool(c.active)

func _try_idle_fallback() -> bool:
	if king != null and is_instance_valid(king) and ("has_target" in king) and bool(king.has_target):
		return false
	if state in [State.CARRYING, State.FLEEING, State.HEALING, State.ATTACKING]:
		return false
	if _king_in_danger() or _under_attack_now():
		return false
	var ne_fb: Node2D = _find_nearest_enemy()
	if ne_fb != null and is_instance_valid(ne_fb) and global_position.distance_to(ne_fb.global_position) < 140.0:
		return false
	if world == null or not GWApi.world_has_method(world, "get_active_camp"):
		return false
	var c: Variant = GWApi.get_active_camp(world)
	if c == null or not is_instance_valid(c) or not ("active" in c) or not bool(c.active):
		return false
	if not ("tents" in c) or not ("global_position" in c):
		return false
	var cpos: Vector2 = (c as Node2D).global_position
	var hp_ratio: float = float(hp) / float(maxi(1, max_hp))
	var stop_ratio: float = clampf(float(camp_heal_stop), 0.35, 0.70)
	if hp_ratio < stop_ratio and not (c.has_method("is_near_tent") and bool(c.is_near_tent(global_position))):
		var tents: Array = c.tents
		var best_t: Vector2 = Vector2.ZERO
		var best_d: float = 1e9
		for t_v: Variant in tents:
			var tp: Vector2 = t_v
			var d: float = global_position.distance_to(tp)
			if d < best_d:
				best_d = d
				best_t = tp
		if best_d < 1e9:
			_idle_fallback_target = best_t
			return true
	if global_position.distance_to(cpos) > 110.0:
		_idle_fallback_target = cpos
		return true
	return false

func _start_carry() -> void:
	if king == null:
		return
	if float(carry_motivation) <= 5.0:
		set_meta("want_carry", false)
		return
	if not ("has_target" in king and king.has_target):
		return
	_cancel_roam()
	_clear_intents()
	_exp_goal_kind = ""
	_exp_goal_index = -1
	_shop_trip_kind = ""
	_shop_service_t = 0.0
	var slot: int = king.get_free_slot()
	if slot == -1:
		return
	var handle_pos: Vector2 = king.get_handle_world_positions()[slot]
	if _path_fail_cd > 0.0 and handle_pos.distance_to(_last_failed_pos) < 24.0:
		return
	_go_to(handle_pos)
	state = State.MOVE_TO_TARGET
	set_meta("want_carry", true)

func _start_flee(policy_extra: Dictionary = {}) -> void:
	if not alive or hp <= 0:
		return
	_shop_trip_kind = ""
	_shop_service_t = 0.0
	if _flee_exit_cooldown > 0.0 and GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, "flee_reenter_count")
	_needs_commit_action = ""
	_needs_commit_cd = 0.0
	_current_choice = "flee"
	_record_action_history("flee")
	_cancel_roam()
	_clear_intents()
	_exp_goal_kind = ""
	_detach_from_king(true, "flee")
	state = State.FLEEING
	if _logs_enabled():
		_log("FLEE hp=%d/%d morale=%.2f burst=%.1f" % [hp, max_hp, _morale, _burst_damage])
	_stat("flee_started")
	# Горизонт 2: причина побега (грубая классификация по текущим драйвам).
	var flee_kind: String = "low_hp"
	if _burst_damage > 0.0:
		flee_kind = "burst"
	elif _morale < 0.35:
		flee_kind = "morale"
	_stat("flee_reason_" + flee_kind)
	var flee_extra: Dictionary = {"morale": _morale, "burst": _burst_damage, "hp": hp, "hp_max": max_hp}
	for pk: Variant in policy_extra.keys():
		flee_extra[pk] = policy_extra[pk]
	_record_decision("flee", "low_hp_or_burst_or_morale", 0.0, null, flee_extra)
	_attack_target = null
	_flee_replan_needed = true
	_flee_replan_cd = 0.0
	_burst_damage = 0.0
	_think_timer = 0.5
	# pick immediate flee point
	var p: Vector2 = _pick_flee_point()
	_go_to(p)

func _keep_expedition_intent() -> bool:
	if world == null or not (GWApi.has_prop(world, "expedition")):
		_exp_goal_kind = ""
		return false
	var exp: Variant = GWApi.expedition(world)
	if exp == null or not is_instance_valid(exp) or not ("key_points" in exp) or not ("cages" in exp):
		_exp_goal_kind = ""
		return false
	if not _free_for_self():
		_exp_goal_kind = ""
		return false
	var taken: bool = true
	if _exp_goal_kind == "collect_key" and _exp_goal_index >= 0 and _exp_goal_index < exp.key_points.size():
		taken = bool((exp.key_points[_exp_goal_index] as Dictionary).get("taken", false))
	elif _exp_goal_kind == "rescue_cage" and _exp_goal_index >= 0 and _exp_goal_index < exp.cages.size():
		taken = bool((exp.cages[_exp_goal_index] as Dictionary).get("taken", false))
	if taken:
		_exp_goal_kind = ""
		_exp_goal_pos = Vector2.ZERO
		_exp_goal_index = -1
		return false
	# Король уходит — бросаем экспедиционную цель и возвращаемся к сопровождению.
	if king != null and is_instance_valid(king) and ("has_target" in king) and bool(king.has_target) \
			and king.has_method("can_move") and king.can_move() \
			and global_position.distance_to(king.global_position) > 140.0:
		_exp_goal_kind = ""
		return false
	if global_position.distance_to(_exp_goal_pos) > _personal_leash() * 1.4:
		_exp_goal_kind = ""
		return false
	var ne: Node2D = _find_nearest_enemy()
	if ne != null and is_instance_valid(ne) \
			and (global_position.distance_to(ne.global_position) < 150.0 or _exp_goal_pos.distance_to(ne.global_position) < 150.0):
		_exp_goal_kind = ""
		return false
	if global_position.distance_to(_exp_goal_pos) <= (44.0 if _exp_goal_kind == "collect_key" else 64.0):
		if state != State.IDLE:
			path = PackedVector2Array()
			path_index = 0
			target_pos = global_position
			state = State.IDLE
	return true

func _king_in_danger() -> bool:
	if king == null or not is_instance_valid(king):
		return false
	if "under_attack_timer" in king and float(king.under_attack_timer) > 0.0:
		return true
	return _find_enemy_near_king(true) != null

func formation_slot() -> int:
	return _stable_uid() % ESCORT_OFFSETS.size()

func _king_guard_point() -> Vector2:
	var ang: float = TAU * formation_slot() / ESCORT_OFFSETS.size()
	var p: Vector2 = king.global_position + Vector2(cos(ang), sin(ang)) * 42.0
	if map != null and map.has_method("world_to_grid"):
		var cell: Vector2i = map.world_to_grid(p)
		if not map.is_walkable(cell):
			cell = map.find_nearest_walkable(cell)
		if cell.x >= 0:
			p = map.grid_to_world(cell) + Vector2(map.tile_size / 2.0, map.tile_size / 2.0)
	return p

func _royal_banner_mult() -> float:
	if king == null or not is_instance_valid(king):
		return 1.0
	if world == null or not GWApi.world_has_method(world, "has_king_upgrade"):
		return 1.0
	if not bool(GWApi.has_king_upgrade(world, "royal_banner")):
		return 1.0
	if global_position.distance_to(king.global_position) > ROYAL_BANNER_RADIUS:
		return 1.0
	return ROYAL_BANNER_MULT

func _should_escort_king() -> bool:
	if not alive or state in [State.FLEEING, State.HEALING, State.CARRYING, State.ATTACKING]:
		return false
	if goblin_type == GoblinType.ARCHER or goblin_type == GoblinType.DRUMMER:
		return false
	if king == null or not is_instance_valid(king):
		return false
	if not ("has_target" in king and king.has_target):
		return false
	if not king.has_method("can_move") or not king.can_move():
		return false
	return true

func _escort_offset() -> Vector2:
	return ESCORT_OFFSETS[formation_slot()]

func _start_escort_king() -> void:
	_cancel_roam()
	_clear_intents()
	state = State.GUARDING
	_go_to(king.global_position + _escort_offset())

func _update_escort(delta: float) -> void:
	if not _should_escort_king():
		state = State.WANDER
		_pick_wander_target()
		return
	var target: Vector2 = king.global_position + _escort_offset()
	var need_repath: bool = path.is_empty() or path_index >= path.size() or target_pos.distance_to(target) > 28.0
	if need_repath and _path_fail_cd <= 0.0:
		_go_to(target)
	_move_along_path(delta)
	# П2: сопровождение короля в походе — это поддержка отряда; из таких пеонов растут барабанщики.
	# Характер разводит склонности: трусоватый держится рядом и осваивает поддержку, храбрый тянется в бой.
	var sup_pers: float = 1.35 if personality == "coward" else (0.65 if personality == "brave" else 1.0)
	_add_aptitude("support", delta * ESCORT_SUPPORT_PER_SEC * sup_pers)
	_escort_exp_acc += delta * ESCORT_EXP_PER_SEC
	if _escort_exp_acc >= 1.0:
		var escort_ex: int = int(floor(_escort_exp_acc))
		_escort_exp_acc -= float(escort_ex)
		gain_exp(escort_ex)

func _act(delta: float) -> void:
	match state:
		State.CARRYING:
			_follow_carry_slot()
		State.WANDER:
			_move_along_path(delta)
			if _arrived_at_target():
				_wander_timer -= delta
				if _wander_timer <= 0.0:
					_pick_wander_target()
		State.GUARDING:
			_update_escort(delta)
		State.MOVE_TO_TARGET, State.GATHERING:
			# Если гоблин уже рядом с королём (например, путь к ручке не построился) — прикрепляемся сразу.
			if _try_attach_to_king():
				return
			_move_along_path(delta)
			if _arrived_at_target():
				_on_arrived()
		State.LOOTING:
			_update_looting(delta)
		State.ATTACKING:
			_do_attack(delta)
		State.FLEEING:
			_do_flee(delta)
		State.HEALING:
			# stand and heal; при реальной угрозе — аварийный повторный побег (без пинг-понга от одного удара).
			_flee_check_cd -= delta
			if _flee_check_cd <= 0.0:
				_flee_check_cd = 0.25
				var hp_r_act: float = float(hp) / float(maxi(1, max_hp))
				var in_threat: bool = _has_enemy_within_threat_margin()
				var contact: bool = false
				for te: Variant in _hostile_targets():
					if is_instance_valid(te) and global_position.distance_to((te as Node2D).global_position) <= 45.0:
						contact = true
						break
				if (hp_r_act < 0.28 and in_threat) \
						or _burst_damage >= float(max_hp) * FLEE_BURST_RATIO \
						or (contact and hp_r_act < 0.38):
					_start_flee()
					return
			if _can_exit_heal():
				state = State.WANDER
				_engage_lock_cd = ENGAGE_LOCK_TIME
				_flee_exit_cooldown = 8.0
				_pick_wander_target(true)

func _follow_carry_slot() -> void:
	if king == null or not is_instance_valid(king):
		_detach_from_king(true, "king_invalid"); return
	if _carry_slot < 0 or _carry_slot >= king.slots.size() or king.slots[_carry_slot] != self:
		_detach_from_king(true, "slot_lost"); return
	var handle_pos: Vector2 = king.get_handle_world_positions()[_carry_slot]
	global_position = global_position.lerp(handle_pos, 0.25)

func active_potion_value(kind: String) -> float:
	if potion_buffs.has(kind):
		var b: Dictionary = potion_buffs[kind]
		if float(b.get("t", 0.0)) > 0.0:
			return float(b.get("value", 0.0))
	return 0.0

func _update_shop_potions_timers(delta: float) -> void:
	potion_global_cd = maxf(0.0, potion_global_cd - delta)
	shopping_cd = maxf(0.0, shopping_cd - delta)
	if not potion_cds.is_empty():
		for k: Variant in potion_cds.keys():
			potion_cds[k] = maxf(0.0, float(potion_cds[k]) - delta)
	if not potion_buffs.is_empty():
		var expired: Array = []
		for k: Variant in potion_buffs.keys():
			var b: Dictionary = potion_buffs[k]
			b["t"] = float(b.get("t", 0.0)) - delta
			if float(b["t"]) <= 0.0:
				expired.append(k)
		for k: Variant in expired:
			potion_buffs.erase(k)
	_shop_scan_acc += delta
	if _shop_scan_acc >= 0.25:
		_shop_scan_acc = 0.0
		if _shop_trip_kind == "":
			_maybe_start_shop_trip()
		_maybe_use_potions()

func gear_item(slot: String) -> Dictionary:
	return InventoryScript.slot_item(gear_slots, slot)


func _gear_item_tier(slot: String) -> int:
	var it: Dictionary = gear_item(slot)
	return int(it.get("tier", 0)) if not it.is_empty() else 0


func _gear_bonus_sum(kind: String) -> float:
	# Двуручный предмет (лук) лежит и в right, и в left — Inventory учитывает его один раз.
	return InventoryScript.bonus_sum(gear_slots, int(goblin_type), kind)


func _gear_hp_mult() -> float:
	var total: float = _gear_bonus_sum("armor_hp") + _gear_bonus_sum("hp")
	return 1.0 + total


func _gear_dmg_mult() -> float:
	var b: float = 0.0
	if goblin_type == GoblinType.WARRIOR or goblin_type == GoblinType.PEON:
		b += _gear_bonus_sum("melee_dmg")
	if goblin_type == GoblinType.ARCHER:
		b += _gear_bonus_sum("ranged_dmg")
	return 1.0 + b


func _gear_range_bonus() -> float:
	if goblin_type != GoblinType.ARCHER:
		return 0.0
	return InventoryScript.range_bonus(gear_slots, int(goblin_type))


func _gear_armor_extra() -> int:
	return InventoryScript.armor_extra(gear_slots, int(goblin_type))


func _sync_legacy_gear_tiers() -> void:
	# Производные legacy-поля: тир классового оружия (правая рука; для лука — оба) и тир брони.
	var lt: Dictionary = InventoryScript.legacy_tiers(gear_slots)
	gear_weapon_tier = int(lt.get("weapon", 0))
	gear_armor_tier = int(lt.get("armor", 0))


func _potion_tier_by_kind(kind: String) -> int:
	return InventoryScript.potion_tier(potion_slots, kind)


func _potion_count_by_kind(kind: String) -> int:
	return InventoryScript.potion_count(potion_slots, kind)


func potion_stack_total() -> int:
	return InventoryScript.potion_total(potion_slots)


func _can_use_potion(kind: String) -> bool:
	if potion_global_cd > 0.0:
		return false
	if float(potion_cds.get(kind, 0.0)) > 0.0:
		return false
	return _potion_tier_by_kind(kind) > 0


func _use_potion(kind: String) -> bool:
	var res: Dictionary = InventoryScript.use_potion(potion_slots, kind)
	if not bool(res.get("ok", false)):
		return false
	var tier: int = int(res.get("tier", 1))
	var val: float = float(res.get("value", 0.0))
	if kind == "vigor":
		carry_motivation = clampf(carry_motivation + val, 0.0, 100.0)
	else:
		potion_buffs[kind] = {"t": float(res.get("duration", 0.0)), "value": val, "tier": tier}
	potion_cds[kind] = float(res.get("cooldown", 0.0))
	potion_global_cd = CampShopScript.POTION_GLOBAL_CD
	_stat("potion_used")
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "potion_used", {"goblin": goblin_name, "potion": kind, "tier": tier, "value": val, "hp": hp, "state": str(state)})
	_record_decision("use_potion", "camp_shop", val, null, {"potion": kind, "tier": tier})
	return true


func _maybe_use_potions() -> void:
	if potion_slots.is_empty() or potion_global_cd > 0.0:
		return
	var ratio: float = float(hp) / float(maxi(1, max_hp))
	var e: Node2D = _find_nearest_enemy()
	var ed: float = 9999.0
	if e != null and is_instance_valid(e):
		ed = global_position.distance_to(e.global_position)
	if goblin_type == GoblinType.CARRIER and carry_motivation < 25.0 and _can_use_potion("vigor"):
		if _use_potion("vigor"):
			return
	if ratio < 0.50 and (ed <= 180.0 or state == State.ATTACKING or _combat_timer > 0.0) and _can_use_potion("stoneskin"):
		if _use_potion("stoneskin"):
			return
	if ratio > 0.40 and (state == State.ATTACKING or (_combat_timer > 0.0 and _attack_target != null and is_instance_valid(_attack_target))) and _can_use_potion("rage"):
		if _use_potion("rage"):
			return
	if _can_use_potion("swift"):
		var want: bool = false
		if state == State.CARRYING and king != null and is_instance_valid(king) and ("has_target" in king and bool(king.has_target)):
			want = true
		elif state == State.FLEEING and ed <= 200.0:
			want = true
		elif (goblin_type == GoblinType.ARCHER or goblin_type == GoblinType.WARRIOR) and state == State.MOVE_TO_TARGET and _current_choice == "attack" and _attack_target != null and is_instance_valid(_attack_target) and global_position.distance_to(_attack_target.global_position) > 120.0:
			want = true
		if want:
			_use_potion("swift")


func _has_class_gear() -> bool:
	var default_id: String = CampShopScript.item_for_class_default(int(goblin_type))
	if default_id == "" or not CampShopScript.item_allowed(int(goblin_type), default_id):
		return true
	var right: Dictionary = gear_item("right")
	var left: Dictionary = gear_item("left")
	return str(right.get("id", "")) == default_id or str(left.get("id", "")) == default_id


func _base_kit_complete() -> bool:
	return _has_class_gear() and not gear_item("armor").is_empty()


func _kit_gear_reserve() -> int:
	# Сколько личного золота придерживать на базовый комплект (классовый предмет T1 + броня T1).
	if _base_kit_complete():
		return 0
	var mult: float = float(GWApi.goblin_shop_price_mult(world)) if world != null and GWApi.world_has_method(world, "goblin_shop_price_mult") else 1.0
	if not _has_class_gear():
		var default_id: String = CampShopScript.item_for_class_default(int(goblin_type))
		return CampShopScript.item_price(default_id, 1, mult)
	return CampShopScript.item_price("armor", 1, mult)


func _shop_reserve() -> int:
	# После базового комплекта резервируем цену следующего узла дерева; до комплекта не резервируем —
	# деньги идут на снаряжение, а _tree_think не тратит неприкосновенный остаток на комплект.
	if not _base_kit_complete():
		return 0
	var best: String = best_tree_node_available()
	if best == "" or tree_has(best):
		return 0
	var cost: int = TalentTreesScript.gold_cost(best)
	if skill_wants_gold() or can_learn_tree_talent(best):
		return cost
	return 0


func _potion_stock_target(max_slots: int) -> int:
	var target: int = 2
	if max_slots >= 3:
		target += 1
	if world != null and GWApi.has_prop(world, "world_pressure_level") and int(GWApi.world_pressure_level(world)) >= 10:
		target += 1
	return target


func _shop_tax_for(paid: int) -> int:
	return maxi(0, int(round(float(maxi(0, paid)) * CampShopScript.SHOP_TAX_RATE)))


func _credit_shop_tax(tax: int) -> void:
	if tax <= 0:
		return
	if world != null and GWApi.world_has_method(world, "add_shop_tax"):
		GWApi.add_shop_tax(world, tax)
		return
	_stat("shop_tax_gold", tax)
	_stat("shop_tax_count")
	if world != null and GWApi.world_has_method(world, "add_gold"):
		GWApi.add_gold(world, tax)


func _potion_preference() -> Array:
	match goblin_type:
		GoblinType.CARRIER: return ["vigor", "swift"]
		GoblinType.WARRIOR: return ["rage", "stoneskin"]
		GoblinType.ARCHER: return ["rage", "swift"]
		GoblinType.DRUMMER: return ["vigor", "stoneskin"]
		GoblinType.GATHERER: return ["swift", "stoneskin"]
		_: return ["rage", "swift"]


func _shop_pick_potion(camp: Node) -> Dictionary:
	# Возвращает кандидата на покупку зелья: пока запас ниже цели, сначала заполняем
	# второй слот/виды с наименьшим стаком; затем докладываем предпочтительный вид.
	if camp == null or not is_instance_valid(camp) or not bool(camp.shop_open):
		return {}
	var budget: int = personal_gold - _shop_reserve()
	if budget <= 0:
		return {}
	var max_slots: int = int(GWApi.max_potion_slots(world))
	var mult: float = float(GWApi.goblin_shop_price_mult(world))
	var prefs: Array = _potion_preference()
	var all_kinds: Array = []
	for k: Variant in prefs:
		if not all_kinds.has(k):
			all_kinds.append(k)
	for k: String in CampShopScript.POTION_ORDER:
		if not all_kinds.has(k):
			all_kinds.append(k)
	var target_total: int = _potion_stock_target(max_slots)
	var total_now: int = potion_stack_total()
	var ordered: Array = all_kinds.duplicate()
	if total_now < target_total:
		ordered.sort_custom(func(a: Variant, b: Variant) -> bool:
			var ca: int = InventoryScript.potion_count(potion_slots, str(a))
			var cb: int = InventoryScript.potion_count(potion_slots, str(b))
			if ca != cb:
				return ca < cb
			return all_kinds.find(a) < all_kinds.find(b)
		)
	for kind_v: Variant in ordered:
		var kind: String = str(kind_v)
		var idx: int = InventoryScript.potion_index(potion_slots, kind)
		if idx >= 0:
			var existing_count: int = int((potion_slots[idx] as Dictionary).get("count", 0))
			if existing_count >= CampShopScript.POTION_STACK_MAX:
				continue
			var cur_tier: int = InventoryScript.potion_tier(potion_slots, kind)
			for tier: int in [3, 2, 1]:
				if tier < cur_tier or not bool(GWApi.potion_tier_unlocked(world, tier)):
					continue
				# Стоимость с учётом апгрейда всего стака (разница за все имеющиеся зелья + новое).
				var full_cost: int = InventoryScript.potion_purchase_cost(potion_slots, kind, tier, mult)
				if full_cost <= 0:
					continue
				if full_cost <= budget:
					return {"kind": "potion", "id": kind, "tier": tier, "cost": full_cost, "stacked": true}
		else:
			if potion_slots.size() >= max_slots:
				continue
			for tier2: int in [3, 2, 1]:
				if not bool(GWApi.potion_tier_unlocked(world, tier2)):
					continue
				var c2: int = CampShopScript.potion_price(kind, tier2, mult)
				if c2 <= budget:
					return {"kind": "potion", "id": kind, "tier": tier2, "cost": c2, "stacked": false}
	return {}


func _gear_option_for(id: String, tier: int, mult: float) -> Dictionary:
	var def: Dictionary = CampShopScript.item_def(id)
	if def.is_empty():
		return {}
	var slots: Array = def.get("slots", [])
	var cur: int = 0
	match id:
		"armor":
			var it: Dictionary = gear_item("armor")
			if not it.is_empty() and str(it.get("id", "")) == id:
				cur = int(it.get("tier", 0))
		"shield":
			var it2: Dictionary = gear_item("left")
			if not it2.is_empty() and str(it2.get("id", "")) == id:
				cur = int(it2.get("tier", 0))
		"bow":
			var it3: Dictionary = gear_item("right")
			if not it3.is_empty() and str(it3.get("id", "")) == id:
				cur = int(it3.get("tier", 0))
		_:
			var it4: Dictionary = gear_item("right")
			if not it4.is_empty() and str(it4.get("id", "")) == id:
				cur = int(it4.get("tier", 0))
	var next_t: int = cur + 1
	if next_t > 3 or not bool(GWApi.gear_tier_unlocked(world, next_t)):
		return {}
	if not bool(GWApi.gear_tier_unlocked(world, next_t)):
		return {}
	var full: int = CampShopScript.item_price(id, next_t, mult)
	var trade: int = CampShopScript.item_price(id, cur, mult) if cur > 0 else 0
	var cost: int = maxi(1, full - trade)
	return {"kind": "gear", "id": id, "slot": str(slots[0]), "tier": next_t, "cost": cost, "missing": cur == 0}


func _shop_pick_gear(camp: Node) -> Dictionary:
	if camp == null or not is_instance_valid(camp) or not bool(camp.forge_open):
		return {}
	var budget: int = personal_gold - _shop_reserve()
	if budget <= 0:
		return {}
	var mult: float = float(GWApi.goblin_shop_price_mult(world))
	var order: Array = []
	var default_id: String = CampShopScript.item_for_class_default(int(goblin_type))
	if CampShopScript.item_allowed(int(goblin_type), default_id):
		order.append(default_id)
	order.append("armor")
	if CampShopScript.item_allowed(int(goblin_type), "shield"):
		order.append("shield")
	# Приоритет: сначала закрыть пустые слоты (классовый предмет → броня → щит), затем апгрейды по тирам.
	var best: Dictionary = {}
	var best_rank: int = 999999
	for i in range(order.size()):
		var id: String = str(order[i])
		var opt: Dictionary = _gear_option_for(id, 1, mult)
		if opt.is_empty():
			continue
		var cost: int = int(opt.get("cost", 0))
		if cost > budget:
			continue
		var rank: int = (0 if bool(opt.get("missing", false)) else 1000) + int(opt.get("tier", 1)) * 10 + i
		if rank < best_rank:
			best_rank = rank
			best = opt
	return best


func _shop_trip_candidate(camp: Node) -> Dictionary:
	var p: Dictionary = _shop_pick_potion(camp)
	var g: Dictionary = _shop_pick_gear(camp)
	var max_slots: int = int(GWApi.max_potion_slots(world))
	var target: int = _potion_stock_target(max_slots)
	var total: int = potion_stack_total()
	# 1) зелий нет — сначала зелье; 2) пустой слот снаряжения — в кузню;
	# 3) добираем зелья до целевого запаса; 4) апгрейды снаряжения; 5) остаток зелий.
	if total == 0 and not p.is_empty():
		p["trip"] = "shop"
		return p
	if not g.is_empty() and bool(g.get("missing", false)):
		g["trip"] = "forge"
		return g
	if total < target and not p.is_empty():
		p["trip"] = "shop"
		return p
	if not g.is_empty():
		g["trip"] = "forge"
		return g
	if not p.is_empty():
		p["trip"] = "shop"
		return p
	return {}


func _maybe_start_shop_trip() -> void:
	if not alive or world == null or not GWApi.world_has_method(world, "get_active_camp"):
		return
	if shopping_cd > 0.0:
		return
	if state in [State.CARRYING, State.ATTACKING, State.FLEEING, State.HEALING, State.LOOTING]:
		return
	if bool(get_meta("want_carry", false)) or bool(get_meta("want_loot", false)):
		return
	var camp: Node = GWApi.get_active_camp(world)
	if camp == null or not is_instance_valid(camp) or not bool(camp.active):
		return
	var cand: Dictionary = _shop_trip_candidate(camp)
	if cand.is_empty():
		return
	var e: Node2D = _find_nearest_enemy()
	if e != null and is_instance_valid(e) and global_position.distance_to(e.global_position) < 180.0:
		return
	var trip_kind: String = str(cand.get("trip", "shop"))
	var pos: Vector2 = camp.shop_world_pos() if trip_kind == "shop" else camp.forge_world_pos()
	if global_position.distance_to(pos) > 650.0:
		return
	# До 3 одновременных покупателей у одной точки (блок 70px снят).
	if GWApi.world_has_method(world, "get_goblins"):
		var buyers: int = 0
		for o: Variant in GWApi.get_goblins(world):
			if o == self or not is_instance_valid(o):
				continue
			if ("_shop_trip_kind" in o) and str(o._shop_trip_kind) == trip_kind:
				buyers += 1
		if buyers >= 3:
			return
	_shop_trip_kind = trip_kind
	_shop_trip_pos = pos
	_shop_service_t = 0.0
	_shop_trip_fail = 0
	_attack_target = null
	_gather_target = null
	state = State.MOVE_TO_TARGET
	_current_choice = trip_kind
	if not _go_to(pos):
		_cancel_shop_trip()
		return
	_record_decision(trip_kind, "camp_shop", float(personal_gold), camp, {"camp_id": int(camp.camp_id), "tier": int(cand.get("tier", 1)), "cost": int(cand.get("cost", 0))})


func _shop_trip_continues() -> bool:
	if _shop_trip_kind == "":
		return false
	if world == null or not GWApi.world_has_method(world, "get_active_camp"):
		_cancel_shop_trip()
		return false
	var camp: Node = GWApi.get_active_camp(world)
	if camp == null or not is_instance_valid(camp) or not bool(camp.active) \
			or (_shop_trip_kind == "shop" and not bool(camp.shop_open)) \
			or (_shop_trip_kind == "forge" and not bool(camp.forge_open)):
		_cancel_shop_trip()
		return false
	if state in [State.CARRYING, State.ATTACKING, State.FLEEING, State.HEALING]:
		_cancel_shop_trip()
		return false
	var e: Node2D = _find_nearest_enemy()
	if e != null and is_instance_valid(e) and global_position.distance_to(e.global_position) < 150.0:
		_cancel_shop_trip()
		return false
	var pos: Vector2 = camp.shop_world_pos() if _shop_trip_kind == "shop" else camp.forge_world_pos()
	_shop_trip_pos = pos
	state = State.MOVE_TO_TARGET
	_current_choice = _shop_trip_kind
	if global_position.distance_to(pos) > 44.0 and (path.is_empty() or path_index >= path.size() or target_pos.distance_to(pos) > 24.0):
		if not _go_to(pos):
			_shop_trip_fail += 1
			if _shop_trip_fail >= 2:
				_cancel_shop_trip()
				return false
	return true


func _act_shop_trip(delta: float) -> void:
	if not _shop_trip_continues():
		return
	if global_position.distance_to(_shop_trip_pos) <= 46.0:
		state = State.IDLE
		_shop_service_t += delta
		if _shop_service_t >= CampShopScript.SERVICE_TIME:
			_shop_complete_purchase(_shop_trip_kind)
			_finish_shop_trip()
		return
	_move_along_path(delta)
	if global_position.distance_to(_shop_trip_pos) <= 44.0:
		state = State.IDLE


func _sell_item_half(slot: String, mult: float) -> int:
	var res: Dictionary = InventoryScript.sell_slot(gear_slots, slot, mult)
	if bool(res.get("sold", false)):
		_stat("gear_sold")
	return int(res.get("refund", 0))


func _shop_complete_purchase(trip_kind: String) -> bool:
	var camp: Node = GWApi.get_active_camp(world) if GWApi.world_has_method(world, "get_active_camp") else null
	if camp == null or not is_instance_valid(camp):
		return false
	var mult: float = float(GWApi.goblin_shop_price_mult(world))
	if trip_kind == "shop":
		var cand: Dictionary = _shop_pick_potion(camp)
		if cand.is_empty():
			return false
		var max_slots: int = int(GWApi.max_potion_slots(world)) if GWApi.world_has_method(world, "max_potion_slots") else 2
		var pres: Dictionary = InventoryScript.apply_potion_purchase(potion_slots, personal_gold, cand, max_slots)
		if not bool(pres.get("ok", false)):
			return false
		var cost: int = int(pres.get("cost", 0))
		personal_gold = int(pres.get("gold_after", personal_gold))
		var pid: String = str(pres.get("item", ""))
		var ptier: int = int(pres.get("tier", 1))
		var after_count: int = int(pres.get("count", 0))
		_stat("potion_bought")
		_stat("personal_gold_spent_shop", cost)
		var p_tax: int = _shop_tax_for(cost)
		_credit_shop_tax(p_tax)
		if world != null:
			if GWApi.world_has_method(world, "record_world_event"):
				GWApi.record_world_event(world, "shop_purchase", {"goblin": goblin_name, "item": pid, "tier": ptier, "cost": cost, "tax": p_tax, "count": after_count, "personal_gold_after": personal_gold, "camp_id": int(camp.camp_id)})
		_record_decision("buy_potion", "camp_shop", float(cost), camp, {"item": pid, "tier": ptier, "count": after_count, "tax": p_tax, "personal_gold_after": personal_gold})
		return true
	var gear: Dictionary = _shop_pick_gear(camp)
	if gear.is_empty():
		return false
	var old_max: int = max_hp
	var gres: Dictionary = InventoryScript.apply_gear_purchase(gear_slots, personal_gold, gear, mult)
	if not bool(gres.get("ok", false)):
		return false
	var g_cost: int = int(gres.get("cost", 0))
	var refund: int = int(gres.get("refund", 0))
	var gid: String = str(gres.get("item", ""))
	var g_tier: int = int(gres.get("tier", 1))
	var gslots: Array = CampShopScript.item_slots(gid)
	personal_gold = int(gres.get("gold_after", personal_gold))
	var sold_count: int = int(gres.get("sold_count", 0))
	if sold_count > 0:
		_stat("gear_sold", sold_count)
	_sync_legacy_gear_tiers()
	_recalc_stats()
	if gid == "armor":
		hp = min(max_hp, hp + maxi(0, max_hp - old_max))
	_stat("gear_upgraded" if bool(gres.get("upgraded", false)) else "gear_bought")
	_stat("personal_gold_spent_forge", maxi(0, g_cost - refund))
	var g_tax: int = _shop_tax_for(g_cost)
	_credit_shop_tax(g_tax)
	if world != null:
		if GWApi.world_has_method(world, "record_world_event"):
			GWApi.record_world_event(world, "gear_equipped", {"goblin": goblin_name, "item": gid, "slot": str(gres.get("slot", ggear_slot_for_event(gid))), "tier": g_tier, "cost": g_cost, "tax": g_tax, "refund": refund, "personal_gold_after": personal_gold, "camp_id": int(camp.camp_id)})
	_record_decision("buy_gear", "camp_shop", float(g_cost), camp, {"item": gid, "tier": g_tier, "slot": str(gres.get("slot", gslots[0] if not gslots.is_empty() else "")), "tax": g_tax, "personal_gold_after": personal_gold})
	if GWApi.world_has_method(world, "_show_note"):
		GWApi._show_note(world, "%s: %s (−%dg)" % [goblin_name, CampShopScript.item_name(gid, g_tier), g_cost - refund])
	return true


func ggear_slot_for_event(id: String) -> String:
	var sl: Array = CampShopScript.item_slots(id)
	return str(sl[0]) if not sl.is_empty() else ""


func _finish_shop_trip() -> void:
	_shop_trip_kind = ""
	_shop_service_t = 0.0
	_shop_trip_fail = 0
	shopping_cd = CampShopScript.SHOPPING_COOLDOWN
	if state in [State.IDLE, State.MOVE_TO_TARGET]:
		state = State.WANDER
		_current_choice = ""
		_pick_wander_target(true)

func _cancel_shop_trip() -> void:
	_shop_trip_kind = ""
	_shop_service_t = 0.0
	_shop_trip_fail = 0
	shopping_cd = 5.0
	if state in [State.IDLE, State.MOVE_TO_TARGET]:
		state = State.WANDER
		_current_choice = ""
		_pick_wander_target(true)

func _logs_enabled() -> bool:
	if not RunMetrics.data_only:
		return true
	return world != null and (GWApi.has_prop(world, "verbose_logs")) and bool(GWApi.verbose_logs(world))


# Полосы перерисовки гоблина: внутри экрана рисуем каждый кадр,
# под экраном — реже, дальше от экрана — чаще или вообще не требуется.
# Числовая/ИИ не меняются — это только поверхностный слой.
const REDRAW_BAND_1 := 512.0
const REDRAW_BAND_2 := 2048.0
var _redraw_last_frame: int = -1000000
# 4-полосный LOD гоблина (по расстоянию до короля, как у врагов):
# 0 — рядом, полный ритм; 1 — умеренно, рисуем каждый 2-й кадр; 2 — далеко,
# каждый 4-й; 3 — очень далеко, каждый 12-й. Числа/ИИ/таймеры не меняются.
const LOD_RECALC_INTERVAL := 0.5
const LOD_BAND_1 := 640.0
const LOD_BAND_2 := 1400.0
const LOD_REDRAW_STEP := [1, 2, 4, 12]
var _lod_level: int = 0
var _lod_recalc_acc: float = 0.0

func _redraw_band() -> int:
	if world == null or not (GWApi.has_prop(world, "camera")):
		return 0
	var cam: Variant = GWApi.camera(world)
	if cam == null or not is_instance_valid(cam) or not (cam is Camera2D):
		return 0
	var vp := get_viewport()
	if vp == null:
		return 0
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return 0
	var zoom: Vector2 = (cam as Camera2D).zoom
	var z: float = maxf(0.001, maxf(absf(zoom.x), absf(zoom.y)))
	# Полудиагональ экрана + запас: всё видимое попадает в полосу 0.
	var visible_r: float = 0.5 * sqrt(vp_size.x * vp_size.x + vp_size.y * vp_size.y) / z + 32.0
	var d: float = global_position.distance_to((cam as Camera2D).get_screen_center_position())
	if d <= visible_r:
		return 0
	if d <= visible_r + REDRAW_BAND_1:
		return 1
	if d <= visible_r + REDRAW_BAND_2:
		return 2
	return 3

func _update_lod(delta: float) -> void:
	# LOD пересчитываем 2 раза в секунду, а не каждый кадр: расстояние меняется плавно.
	_lod_recalc_acc += delta
	if _lod_recalc_acc < LOD_RECALC_INTERVAL:
		return
	_lod_recalc_acc = 0.0
	# Якорь — король (как у врагов): иначе гоблины уехавшего от камеры короля «слепнут».
	var anchor: Variant = null
	if is_instance_valid(king):
		anchor = king
	elif world != null and GWApi.has_prop(world, "camera") and is_instance_valid(GWApi.camera(world)):
		anchor = GWApi.camera(world)
	if anchor == null or not (anchor is Node2D):
		_lod_level = 0
		return
	var d: float = global_position.distance_to((anchor as Node2D).global_position)
	_lod_level = 3 if d > LOD_BAND_2 else (2 if d > LOD_BAND_1 else (1 if d > REDRAW_BAND_1 else 0))


## Разрешена ли перерисовка в этом кадре (data-only и LOD-полосы 1+).
func _redraw_allowed() -> bool:
	if RunMetrics.data_only:
		return false
	# LOD-полоса 1+: перерисовка реже (по расстоянию до короля); полоса 0 — каждый кадр.
	if _lod_level > 0 and Engine.get_process_frames() % LOD_REDRAW_STEP[_lod_level] != 0:
		return false
	return true


func _request_redraw() -> void:
	if not _redraw_allowed():
		return
	var band: int = _redraw_band()
	if band > 0:
		# Интервал в кадрах при 60 к/с: полоса 1 — каждый 3-#9 кадр (~20 Гц),
		# полоса 2 — каждый 12-й (~5 Гц), полоса 3 — не требует перерисовки.
		var step: int = 3 if band == 1 else 12
		var frame: int = Engine.get_process_frames()
		if frame - _redraw_last_frame < step:
			return
		_redraw_last_frame = frame
	queue_redraw()


func _log(msg: String) -> void:
	if not _logs_enabled():
		return
	var prefix := "[Goblin:%s]" % goblin_name
	if GWApi.world_has_method(world, "log_event"):
		GWApi.log_event(world, prefix + " " + msg)
	else:
		print(prefix + " " + msg)

func _stat(name: String, v: int = 1) -> void:
	if GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, name, v)

func _entity_id(node: Variant) -> String:
	if node == null or not is_instance_valid(node):
		return ""
	if node is Node:
		var n := node as Node
		if n.name != "":
			return str(n.name) + "#" + str(n.get_instance_id())
		return str(n.get_instance_id())
	return str(node)

func _entity_name(node: Variant) -> String:
	if node == null or not is_instance_valid(node):
		return ""
	if "goblin_name" in node:
		return str(node.goblin_name)
	if "stimulus_type" in node:
		return "stim:" + str(node.stimulus_type) + ":" + str((node as Node).name)
	if "enemy_type" in node:
		return "enemy:" + str(node.enemy_type) + ":" + str((node as Node).name)
	if "lair_id" in node and "lair_name_ru" in node:
		return "lair:" + str(node.lair_id) + ":" + str(node.lair_name_ru)
	if node is Node:
		return str((node as Node).name)
	return str(node)

func _record_decision(action: String, reason: String, score: float, target: Variant = null, extra: Dictionary = {}, alts: Array = []) -> void:
	if world == null or not GWApi.world_has_method(world, "record_decision"):
		return
	# Горизонт 2: гистограмма действий в sim_stats (не зависит от обрезки decision_log).
	_stat("choice_" + action)
	if reason != "":
		_stat("choice_reason_" + action + "_" + reason)
	var target_name := _entity_name(target)
	var target_id := _entity_id(target)
	var dist_target := 0.0
	var danger := 0.0
	if target != null and is_instance_valid(target) and target is Node2D:
		dist_target = global_position.distance_to((target as Node2D).global_position)
	# rough danger: nearest enemy
	var ne := _find_nearest_enemy()
	if ne != null and is_instance_valid(ne):
		var d := global_position.distance_to(ne.global_position)
		danger = clampf(1.0 - d / 250.0, 0.0, 1.0)
	var alt1_action := ""
	var alt1_score := 0.0
	var alt2_action := ""
	var alt2_score := 0.0
	if alts.size() > 0:
		alt1_action = str(alts[0].get("action",""))
		alt1_score = float(alts[0].get("score",0.0))
		if alts[0].has("reason"): extra["alt1_reason"] = str(alts[0].get("reason",""))
	if alts.size() > 1:
		alt2_action = str(alts[1].get("action",""))
		alt2_score = float(alts[1].get("score",0.0))
		if alts[1].has("reason"): extra["alt2_reason"] = str(alts[1].get("reason",""))
	extra["pos_x"] = global_position.x
	extra["pos_y"] = global_position.y
	extra["state"] = str(state)
	extra["target_id"] = target_id
	extra["personality"] = personality
	extra["drives"] = drives.duplicate()
	if not _curve_tags.is_empty() and extra.has("drives"):
		extra["curves"] = _curve_tags.duplicate()
	if not alts.is_empty():
		var slim: Array = []
		for c in alts:
			slim.append({"action": str(c.get("action","")), "score": float(c.get("score",0.0)), "reason": str(c.get("reason",""))})
		extra["candidates_top"] = slim
	var d := {
		"unit_name": goblin_name,
		"unit_type": str(goblin_type),
		"unit_id": str(get_instance_id()),
		"team": "goblin",
		"action": action,
		"prev_action": _last_choice_action,
		"target": target_name,
		"reason": reason,
		"score": score,
		"alt1_action": alt1_action,
		"alt1_score": alt1_score,
		"alt2_action": alt2_action,
		"alt2_score": alt2_score,
		"hp": hp,
		"hp_max": max_hp,
		"motivation": carry_motivation,
		"danger": danger,
		"dist_target": dist_target,
		"extra": extra,
	}
	_last_logged_action = action
	_last_logged_reason = reason
	_last_logged_score = score
	_last_logged_target = target_name
	if extra.has("all_candidates"):
		var parts: Array = []
		for c in extra["all_candidates"]:
			parts.append(str(c.get("action","")) + ":" + str(snappedf(float(c.get("score",0.0)), 0.01)) + "(" + str(c.get("reason","")) + ")")
		_last_candidates_summary = " | ".join(parts)
	GWApi.record_decision(world, d)

func debug_ai_snapshot(include_candidates: bool = true) -> Dictionary:
	# Компактный снимок ИИ гоблина для отладочной панели/тестов (без побочных эффектов и RNG).
	var ne: Node2D = _find_nearest_enemy()
	var nearest_type: int = -1
	var nearest_dist: float = -1.0
	if ne != null and is_instance_valid(ne):
		nearest_dist = global_position.distance_to(ne.global_position)
		if "enemy_type" in ne:
			nearest_type = int(ne.enemy_type)
	var cands: Array = []
	if include_candidates:
		for c: Variant in _last_candidates_debug:
			if c is Dictionary:
				cands.append({
					"action": str((c as Dictionary).get("action", "")),
					"score": float((c as Dictionary).get("score", 0.0)),
					"reason": str((c as Dictionary).get("reason", "")),
				})
	return {
		"name": goblin_name,
		"type": int(goblin_type),
		"type_name": str(GoblinType.keys()[clampi(int(goblin_type), 0, GoblinType.keys().size() - 1)]) if goblin_type < GoblinType.keys().size() else str(goblin_type),
		"personality": personality,
		"level": level,
		"hp_ratio": float(hp) / float(maxi(1, max_hp)),
		"motivation": carry_motivation,
		"drives": drives.duplicate(),
		"intent": _last_choice_action if _last_choice_action != "" else _current_choice,
		"last_action": _last_logged_action,
		"last_reason": _last_logged_reason,
		"last_score": _last_logged_score,
		"last_target": _last_logged_target,
		"last_candidates": cands,
		"threat": {
			"under_attack": _under_attack_now(),
			"king_in_danger": _king_in_danger(),
			"nearest_enemy_type": nearest_type,
			"nearest_enemy_dist": nearest_dist,
			"burst_damage": _burst_damage,
			"morale": _morale,
		},
		"plan": {
			"state": str(state),
			"choice": _current_choice,
			"attack_target": _entity_name(_attack_target),
			"gather_target": _entity_name(_gather_target),
			"shop_trip": _shop_trip_kind,
			"exp_goal": _exp_goal_kind,
			"flag_hold_timer": _flag_hold_timer,
			"want_carry": bool(get_meta("want_carry", false)),
			"want_loot": bool(get_meta("want_loot", false)),
			"carry_need": _carry_need_factor(),
			"needs_commit": _needs_commit_action,
			"needs_commit_cd": _needs_commit_cd,
			"path_fail_streak": _path_fail_streak,
		},
	}

func _on_arrived() -> void:
	# Экспедиция: пришли на ключ/клетку — стоим и держим точку (канал ведёт Expedition._process).
	if _exp_goal_kind != "" and global_position.distance_to(_exp_goal_pos) <= (48.0 if _exp_goal_kind == "collect_key" else 68.0):
		path = PackedVector2Array()
		path_index = 0
		target_pos = global_position
		state = State.IDLE
		return
	# P1: guard-fallback у короля — по прибытии остаёмся рядом, не уходим в WANDER.
	if _current_choice == "defend_king":
		if king != null and is_instance_valid(king) and _king_in_danger():
			state = State.IDLE
			path = PackedVector2Array()
			path_index = 0
			_think_timer = 0.25
			return
		_current_choice = ""
	# Прибытие к «Флагу сбора»: проверка безопасности и короткая стоянка сбора у знамени.
	if bool(get_meta("want_collect_flag", false)):
		var fl_a: Node2D = _gather_target as Node2D if is_instance_valid(_gather_target) and _gather_target is Node2D else null
		if fl_a != null and is_instance_valid(fl_a) and not (("taken" in fl_a) and bool(fl_a.taken)) \
				and global_position.distance_to(fl_a.global_position) <= 85.0 and not _flag_node_unsafe(fl_a.global_position):
			_enter_flag_hold(fl_a)
		else:
			_abort_collect_flag(fl_a, "arrive_unsafe_or_lost", false)
		return
	# Try to attach if wanted
	if _try_attach_to_king():
		return
	if get_meta("want_carry", false):
		set_meta("want_carry", false)

	# P0: пришли грабить деревню — начинаем потрошить амбар/грядку.
	if get_meta("want_loot", false):
		set_meta("want_loot", false)
		if _can_complete_raid_target():
			_loot_timer = LOOT_TIME
			_loot_shout_timer = 0.0
			state = State.LOOTING
			_stat("village_raid_started")
			if _logs_enabled():
				_log("LOOT start %s/%s village=%s" % [str(_loot_target.get("kind","")), str(_loot_target.get("index",0)), str(_raid_village.village_id) if _raid_village != null else "?"])
			_record_decision("loot", "village_loot_start", 0.0, _raid_village, {"kind": str(_loot_target.get("kind","")), "loot_index": int(_loot_target.get("index", 0))})
			return
		_abort_loot(true)
		return

	# Eat food to gain temporary carry motivation
	if get_meta("want_eat", false):
		set_meta("want_eat", false)
		var food_node: Node2D = _find_nearest_stimulus("food")
		if food_node != null and global_position.distance_to(food_node.global_position) < 30.0:
			if (not ("taken" in food_node) or not food_node.taken):
				consume_food_node(food_node)
			# After eating, re-decide immediately (likely to carry if needed)
			_think_timer = 0.0
			state = State.WANDER
			return

	# Gather gold / pick stone / claim explore flag
	if state == State.GATHERING and _gather_target != null and is_instance_valid(_gather_target):
		if global_position.distance_to(_gather_target.global_position) < 24.0:
			if "taken" in _gather_target and _gather_target.taken:
				_gather_target = null
				state = State.WANDER
				_pick_wander_target()
				return
			# Explore reward flag (open until someone reaches it)
			if "stimulus_type" in _gather_target and int(_gather_target.stimulus_type) == int(Stimulus.StimulusType.EXPLORE):
				var rg: int = int(_gather_target.reward_gold) if "reward_gold" in _gather_target else 0
				var re: int = int(_gather_target.reward_exp) if "reward_exp" in _gather_target else 0
				var flag_pos: Vector2 = (_gather_target as Node2D).global_position
				var taken_ok_e := true
				if _gather_target.has_method("take"):
					taken_ok_e = _gather_target.take()
				else:
					_gather_target.queue_free()
				if taken_ok_e:
					# Награда за флаг делится между всеми гоблинами в радиусе от флага.
					var main_node_f := get_parent()
					var paid_n: int = 0
					if main_node_f != null and main_node_f.has_method("split_reward_near"):
						paid_n = int(main_node_f.split_reward_near(flag_pos, FLAG_REWARD_RADIUS, rg, re, "explore"))
					if paid_n <= 0:
						receive_bounty_reward(rg, re, "explore")
					_add_aptitude("gather", GATHER_FLAG_APTITUDE)
					var main_node := get_parent()
					if main_node != null and main_node.has_method("spawn_float_text"):
						main_node.spawn_float_text(global_position + Vector2(0, -28), "+%d зол. +%d опыта" % [rg, re], Color(0.6,0.9,1.0))
					if _logs_enabled():
						_log("CLAIM_EXPLORE +%d зол. +%d опыта" % [rg, re])
					_stat("reward_claimed")
					_stat("explore_claimed")
					var stim_id := str(_gather_target.name) if _gather_target != null and is_instance_valid(_gather_target) else ""
					if GWApi.world_has_method(world, "record_world_event"):
						GWApi.record_world_event(world, "explore_claimed", {"by": goblin_name, "gold": rg, "exp": re, "stim_id": stim_id})
					_record_decision("claim_explore", "reward_taken", float(rg), _gather_target, {"stim_id": stim_id, "exp": re})
				_gather_target = null
				state = State.WANDER
				_pick_wander_target(true)
				return
			if "stimulus_type" in _gather_target and int(_gather_target.stimulus_type) == int(Stimulus.StimulusType.STONE):
				var stone_tgt: Node = _gather_target
				var avail: int = maxi(1, int(stone_tgt.amount)) if "amount" in stone_tgt else 1
				var take_n: int = mini(maxi(0, 5 - stones), mini(avail, 3))
				if take_n > 0:
					var remaining: int = avail - take_n
					if "amount" in stone_tgt:
						stone_tgt.amount = remaining
					var consumed: bool = false
					if remaining <= 0:
						if stone_tgt.has_method("take"):
							consumed = stone_tgt.take()
						else:
							stone_tgt.queue_free()
							consumed = true
					else:
						# Кучка камней частично разобрана — остаток остаётся лежать на месте.
						consumed = true
						if stone_tgt is Node2D:
							if not RunMetrics.data_only:
								(stone_tgt as Node2D).queue_redraw()
					if consumed:
						stones += take_n
						# Боеприпасный камень даёт совсем лёгкую долю склонности к сбору (не превращает пеонов в собирателей).
						_add_aptitude("gather", GATHER_STONE_APTITUDE * 0.2 * float(take_n))
						gain_exp(2)
						_stat("stone_picked", take_n)
						_record_decision("stone", "stones_taken", float(take_n), null, {"count": take_n, "stones_after": stones})
				_gather_target = null
				state = State.WANDER
				_pick_wander_target()
				return
			var gold_target: Node = _gather_target
			var gold_amount: int = 5
			if "amount" in gold_target:
				gold_amount = int(gold_target.amount)
			var is_gold_lure: bool = ("is_lure" in gold_target and bool(gold_target.is_lure))
			var taken_ok := true
			if gold_target.has_method("take"):
				taken_ok = gold_target.take()
			else:
				gold_target.queue_free()
			var stim_id := str(gold_target.name) if is_instance_valid(gold_target) else ""
			var stim_uid := str(gold_target.get_instance_id()) if is_instance_valid(gold_target) else ""
			if taken_ok:
				if is_gold_lure:
					# Приманка игрока (G): только отвлекает/приманивает, без золота в казну, опыта и склонности.
					if GWApi.world_has_method(world, "inc_stat"):
						GWApi.inc_stat(world, "gold_lure_taken")
					_record_decision("pickup_gold", "gold_lure_taken", 0.0, null, {"gold": 0, "lure": true, "stim_id": stim_id, "stim_uid": stim_uid})
					if GWApi.world_has_method(world, "record_world_event"):
						GWApi.record_world_event(world, "pickup_gold", {"by": goblin_name, "by_id": str(get_instance_id()), "stim_id": stim_id, "gold": 0, "lure": true, "personal_share": 0})
				else:
					if specialization == "treasure_hunter":
						gold_amount = int(ceil(float(gold_amount) * spec_gold_mult))
					# 30% кучи — в личный кошелёк сборщика, 70% — в казну (личные деньги идут на навыки/зелья/снаряжение).
					var personal_share: int = clampi(int(floor(float(gold_amount) * GOLD_PICKUP_PERSONAL_SHARE)), 0, gold_amount)
					if personal_share > 0:
						personal_gold += personal_share
					if GWApi.world_has_method(world, "add_gold"):
						GWApi.add_gold(world, gold_amount - personal_share)
					_add_aptitude("gather", GATHER_GOLD_APTITUDE)
					gain_exp(int(round(8.0 * (1.0 + tree_fx("gold_pickup_exp_mult")))), "gold")
					_stat("gold_picked")
					if personal_share > 0:
						_stat("gold_personal_share", personal_share)
					_record_decision("pickup_gold", "gold_taken", float(gold_amount), gold_target, {"gold": gold_amount, "personal_share": personal_share, "stim_id": stim_id, "stim_uid": stim_uid})
					if GWApi.world_has_method(world, "record_world_event"):
						GWApi.record_world_event(world, "pickup_gold", {"by": goblin_name, "by_id": str(get_instance_id()), "stim_id": stim_id, "gold": gold_amount, "lure": false, "personal_share": personal_share})
			_gather_target = null
			state = State.WANDER
			_pick_wander_target()
			return

	state = State.WANDER
	_pick_wander_target()

func _is_safe_enough() -> bool:
	var enemy: Node2D = _find_nearest_enemy()
	if enemy == null:
		return true
	return global_position.distance_to(enemy.global_position) > 140.0

func _calc_outgoing_damage(target: Variant, base_dmg: int) -> int:
	var dmg: float = float(base_dmg) * spec_dmg_mult
	var banner_m: float = _royal_banner_mult()
	if banner_m > 1.0:
		dmg *= banner_m
	if villager_shout_timer > 0.0:
		dmg *= VILLAGER_SHOUT_DAMAGE_MULT
	if spec_low_hp_dmg_mult > 1.0 and float(hp) / float(maxi(1, max_hp)) < 0.50:
		dmg *= spec_low_hp_dmg_mult
	# P1: эффекты дерева навыков (включая legacy-таланты через tree_fx).
	var tree_crit: float = tree_fx("crit_chance")
	if tree_crit > 0.0 and randf() < tree_crit:
		dmg *= 2.0 + tree_fx("crit_extra_mult")
	var hp_ratio_now: float = float(hp) / float(maxi(1, max_hp))
	if hp_ratio_now < 0.50:
		dmg *= 1.0 + tree_fx("low_hp_dmg_mult")
	if tree_has("warrior_bloodthirst") and _tree_kill_stacks > 0:
		dmg *= 1.0 + 0.05 * float(mini(6, _tree_kill_stacks))
	var defend_mult: float = tree_fx("defend_dmg_mult")
	if defend_mult > 0.0 and target != null and is_instance_valid(target) and ("_target" in target) and is_instance_valid(target._target) and target._target == king:
		dmg *= 1.0 + defend_mult
	dmg *= 1.0 + _tree_aura_dmg_bonus()
	dmg *= 1.0 + active_potion_value("rage")
	if target != null and is_instance_valid(target) and not ("enemy_type" in target) and not _is_hostile_human_target(target):
		var siege_mult: float = tree_fx("siege_dmg_mult")
		if siege_mult > 0.0:
			dmg *= 1.0 + siege_mult
	return maxi(1, int(round(dmg)))

func _tree_aura_dmg_bonus() -> float:
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return 0.0
	if tree_fx("aura_dmg_mult") > 0.0 and goblin_type == GoblinType.DRUMMER:
		return tree_fx("aura_dmg_mult")
	var best_bonus: float = 0.0
	for g: Variant in GWApi.get_goblins(world):
		if not is_instance_valid(g) or g == self:
			continue
		if not ("goblin_type" in g) or int(g.goblin_type) != int(GoblinType.DRUMMER):
			continue
		if ("alive" in g) and not bool(g.alive):
			continue
		if not g.has_method("tree_fx"):
			continue
		var b: float = float(g.tree_fx("aura_dmg_mult"))
		if b <= 0.0:
			continue
		var rad: float = DRUMMER_AURA_RADIUS * float(g.spec_aura_radius_mult) * (1.0 + float(g.tree_fx("aura_radius_mult")))
		if global_position.distance_to((g as Node2D).global_position) <= rad:
			best_bonus = maxf(best_bonus, b)
	# Ауры барабанщиков не перемножаются, берём максимальную аддитивную.
	return best_bonus

func _can_keep_raid_target() -> bool:
	if _raid_village == null or not is_instance_valid(_raid_village) or _loot_target.is_empty():
		return false
	if not _raid_village.has_method("can_loot"):
		return false
	return bool(_raid_village.can_loot(str(_loot_target.get("kind", "")), int(_loot_target.get("index", 0))))

func _can_complete_raid_target() -> bool:
	if _raid_village == null or not is_instance_valid(_raid_village) or _loot_target.is_empty():
		return false
	if not _raid_village.has_method("can_loot"):
		return false
	var target_pos: Vector2 = _loot_target.get("pos", (_raid_village as Node2D).global_position)
	if global_position.distance_to(target_pos) > LOOT_REACH_DIST:
		return false
	return bool(_raid_village.can_loot(str(_loot_target.get("kind", "")), int(_loot_target.get("index", 0))))

func _start_loot(v: Node, target: Dictionary) -> void:
	if v == null or not is_instance_valid(v) or target.is_empty():
		return
	_cancel_roam()
	_clear_intents()
	var pos: Vector2 = target.get("pos", v.global_position)
	# Недостижимая деревня/цель: не начинаем рейд, если AStar не построил путь.
	if not _go_to(pos):
		_raid_cooldown = maxf(_raid_cooldown, LOOT_ABORT_COOLDOWN)
		if GWApi.world_has_method(world, "record_world_event"):
			GWApi.record_world_event(world, "village_raid_failed", {"by": goblin_name, "village_id": int(v.village_id) if "village_id" in v else -1, "reason": "unreachable", "x": pos.x, "y": pos.y})
		_record_decision("loot_abort", "unreachable", 0.0, v, {"kind": str(target.get("kind", "")), "loot_index": int(target.get("index", 0))})
		if _logs_enabled():
			_log("RAID unreachable village=%s kind=%s dist=%.0f" % [str(v.village_id) if "village_id" in v else "?", str(target.get("kind", "")), global_position.distance_to(pos)])
		state = State.WANDER
		_pick_wander_target(true)
		return
	_raid_village = v
	_loot_target = target.duplicate()
	_loot_timer = 0.0
	_loot_shout_timer = 0.0
	state = State.MOVE_TO_TARGET
	set_meta("want_loot", true)
	_record_decision("raid_village", str(target.get("reason", "village_raid")), 0.0, v, {"kind": str(target.get("kind", "")), "loot_index": int(target.get("index", 0))})
	if _logs_enabled():
		_log("RAID -> village=%s kind=%s dist=%.0f" % [str(v.village_id), str(target.get("kind", "")), global_position.distance_to(pos)])

func _abort_loot(blocked: bool = true) -> void:
	var was_looting: bool = state == State.LOOTING or (state == State.MOVE_TO_TARGET and _raid_village != null)
	_clear_intents()
	if state == State.LOOTING or state == State.MOVE_TO_TARGET:
		state = State.WANDER
		_pick_wander_target(true)
	if blocked:
		_raid_cooldown = maxf(_raid_cooldown, LOOT_ABORT_COOLDOWN)
	if was_looting:
		_record_decision("loot_abort", "villager_interrupt" if blocked else "target_lost", 0.0, null, {})
		if _logs_enabled():
			_log("LOOT abort blocked=%s" % str(blocked))

func _village_by_id(vid: int) -> Node:
	if vid < 0 or world == null or not GWApi.world_has_method(world, "get_villages"):
		return null
	for v: Variant in GWApi.get_villages(world):
		if is_instance_valid(v) and int(v.village_id) == vid:
			return v
	return null

func _village_raid_hint() -> Dictionary:
	var mark: Node2D = _find_nearest_stimulus("village_raid")
	if mark == null or not ("target_village" in mark):
		return {"marked": false, "dist": 9999.0, "village_id": -1}
	var v: Node = _village_by_id(int(mark.target_village))
	if v == null:
		return {"marked": false, "dist": 9999.0, "village_id": -1}
	return {"marked": true, "dist": global_position.distance_to((v as Node2D).global_position), "village_id": int(v.village_id)}

func _raid_target_for(v: Node) -> Dictionary:
	if v == null or not is_instance_valid(v) or not v.has_method("lootable_targets"):
		return {}
	var targets: Array = v.lootable_targets()
	if targets.is_empty():
		return {}
	var best: Dictionary = {}
	var best_d: float = 1e12
	for t: Variant in targets:
		var td: Dictionary = t
		var pos: Vector2 = td.get("pos", (v as Node2D).global_position)
		var d: float = global_position.distance_to(pos)
		# Амбар чуть приоритетнее грядки, если он рядом.
		if str(td.get("kind", "")) == "barn":
			d *= 0.85
		if d < best_d:
			best_d = d
			best = td
	return best

func _raid_power_ratio(v: Node) -> float:
	if v == null or not is_instance_valid(v):
		return 0.0
	var enemy_power: float = 0.0
	if "villagers" in v:
		for vill: Variant in v.villagers:
			if is_instance_valid(vill) and ("alive" in vill) and bool(vill.alive) and ("hp" in vill):
				enemy_power += _power(vill, self)
	enemy_power = maxf(enemy_power, 1.0)
	var target_pos: Vector2 = (v as Node2D).global_position
	var ally_power: float = _power(self, v)
	if GWApi.world_has_method(world, "get_goblins"):
		var counted: int = 0
		for g: Variant in GWApi.get_goblins(world):
			if counted >= 8:
				break
			if not is_instance_valid(g) or g == self:
				continue
			if "alive" in g and not bool(g.alive):
				continue
			if "hp" in g and "max_hp" in g and float(g.hp) / float(maxi(1, int(g.max_hp))) < 0.35:
				continue
			if "state" in g and int(g.state) in [7, 8]:
				continue
			var gp: Vector2 = (g as Node2D).global_position
			if gp.distance_to(global_position) <= 260.0 or gp.distance_to(target_pos) <= 280.0:
				ally_power += _power(g, v)
				counted += 1
	return ally_power / enemy_power

func _find_raid_candidate() -> Dictionary:
	var out: Dictionary = {}
	if _raid_cooldown > 0.0 or world == null or not GWApi.world_has_method(world, "get_villages"):
		return out
	if _under_attack_now():
		return out
	if float(drives.get("fear", 0.0)) > 0.85:
		return out
	var mark: Node2D = _find_nearest_stimulus("village_raid")
	var marked_vid: int = int(mark.target_village) if mark != null and ("target_village" in mark) else -1
	var greed: float = float(drives.get("greed", 0.0))
	var marked := marked_vid >= 0
	# р15: помеченный грабёж — с ограничениями (HP/король/расстояние до короля).
	if marked:
		if float(hp) < float(max_hp) * 0.55:
			return out
		if _king_in_danger():
			return out
		if king != null and is_instance_valid(king) and global_position.distance_to(king.global_position) > 1600.0:
			return out
	var radius := RAID_MARKED_RADIUS if marked else 280.0
	if not marked and personality != "greedy" and greed < 0.45:
		return out
	var best_score: float = 0.0
	for v: Variant in GWApi.get_villages(world):
		if not is_instance_valid(v) or not v.has_method("lootable_targets"):
			continue
		if marked and int(v.village_id) != marked_vid:
			continue
		if global_position.distance_to((v as Node2D).global_position) > radius or not v.has_loot():
			continue
		var target: Dictionary = _raid_target_for(v)
		if target.is_empty():
			continue
		var ratio: float = _raid_power_ratio(v)
		var score: float = 0.0
		var reason: String = ""
		var required: float = RAID_MIN_RATIO_MARKED
		if marked:
			if ratio < RAID_MIN_RATIO_MARKED:
				continue
			score = 1.05 + 0.15 * greed + 0.10 * _bravado() - 0.25 * float(drives.get("fear", 0.0)) + minf(0.20, ratio * 0.10)
			reason = "village_bounty"
		else:
			if ratio < RAID_MIN_RATIO_GREEDY or not _free_for_self():
				continue
			score = 0.55 + 0.25 * greed + 0.10 * _bravado() - 0.15 * float(drives.get("fear", 0.0))
			reason = "greedy_raid"
			required = RAID_MIN_RATIO_GREEDY
		if score > best_score:
			best_score = score
			var tcopy: Dictionary = target.duplicate()
			tcopy["reason"] = reason
			out = {"village": v, "target": tcopy, "score": score, "reason": reason, "ratio": ratio, "required": required, "marked": marked}
	return out

func _update_looting(delta: float) -> void:
	if not _can_complete_raid_target():
		_abort_loot(false)
		return
	# Крик жителей сам по себе не сбивает с ног, но трусливые/простые гоблины бросают грабёж.
	if villager_shout_timer > 0.0 and goblin_type != GoblinType.WARRIOR and personality != "brave":
		_loot_shout_timer += delta
		if _loot_shout_timer >= LOOT_INTERRUPT_SHOUT_TIME:
			_abort_loot(true)
			return
	else:
		_loot_shout_timer = maxf(0.0, _loot_shout_timer - delta)
	_loot_timer -= delta
	if _loot_timer <= 0.0:
		var kind: String = str(_loot_target.get("kind", ""))
		var idx: int = int(_loot_target.get("index", 0))
		var vid: int = int(_raid_village.village_id) if _raid_village != null and is_instance_valid(_raid_village) else -1
		var res: Dictionary = _raid_village.apply_loot(kind, idx, self) if _raid_village != null and is_instance_valid(_raid_village) else {}
		if not res.is_empty():
			if _logs_enabled():
				_log("LOOTED village=%s kind=%s treasury=%d personal=%d anger=%d" % [str(vid), str(res.get("kind", "")), int(res.get("treasury", 0)), int(res.get("personal", 0)), int(res.get("anger", 0))])
		_clear_intents()
		if _under_attack_now() and hp < int(float(max_hp) * 0.65):
			# Горизонт 3: отход с добычей — не остаёмся в деревне под ударом, уходим.
			_raid_cooldown = maxf(_raid_cooldown, 6.0)
			_start_flee()
		else:
			state = State.WANDER
			_pick_wander_target(true)
		_think_timer = 0.0

func _do_attack(delta: float) -> void:
	if _attack_target == null or not is_instance_valid(_attack_target):
		_attack_target = null
		state = State.WANDER
		_pick_wander_target()
		return
	# Если бьют логово — переключаемся на напавшего, но не бросаем штурм просто из-за старого combat_timer.
	var is_lair_target: bool = _attack_target is Lair
	if is_lair_target or ("poi_type" in _attack_target and "hp" in _attack_target and not ("enemy_type" in _attack_target)):
		var threat: Node2D = _recent_attacker(360.0)
		if threat != null:
			_attack_target = threat
			_record_decision("defend_self", "under_attack", global_position.distance_to(threat.global_position), threat, {"switched_from": "structure"})
		elif not is_lair_target and (_combat_timer > 0.0 or _burst_damage > 0.0):
			_attack_target = null
			state = State.WANDER
			_pick_wander_target(true)
			return
	var d: float = global_position.distance_to(_attack_target.global_position)
	var use_throw: bool = stones > 0 and d <= throw_range and d > attack_range
	if use_throw:
		if _attack_cd <= 0.0:
			_attack_cd = throw_cooldown
			_combat_timer = 5.0
			stones -= 1
			_stat("stone_thrown")
			_start_attack_anim(minf(0.40, throw_cooldown * 0.7), true)
			if _attack_target.has_method("take_damage"):
				var throw_dmg: int = _calc_outgoing_damage(_attack_target, maxi(2, attack_damage))
				if goblin_type == GoblinType.PEON:
					throw_dmg = maxi(1, int(round(float(throw_dmg) * (1.0 + _gear_bonus_sum("throw_dmg")))))
				_attack_target.take_damage(throw_dmg, self)
				var throw_killed: bool = _is_target_dead(_attack_target)
				if throw_killed:
					_tree_on_kill()
				_add_aptitude("ranged", THROW_APTITUDE + (THROW_KILL_APTITUDE if throw_killed else 0.0))
				_record_decision("attack_hit", "throw_hit", float(throw_dmg), _attack_target, {"kind":"stone","target_hp": int(_attack_target.hp) if ("hp" in _attack_target) else -1, "target_hp_max": int(_attack_target.max_hp) if ("max_hp" in _attack_target) else -1})
		return
	if d > attack_range:
		target_pos = _attack_target.global_position
		var need_repath: bool = path.is_empty() or path_index >= path.size()
		if not need_repath and path.size() > 0:
			var path_end: Vector2 = path[path.size() - 1]
			if path_end.distance_to((_attack_target as Node2D).global_position) > attack_range + 60.0 and _path_fail_cd <= 0.0:
				need_repath = true
		if need_repath:
			_recalc_path()
			if _attack_target == null or not is_instance_valid(_attack_target) or path.is_empty():
				_attack_target = null
				state = State.WANDER
				_pick_wander_target(true)
				return
			# Цель в недостижимой клетке (например, враг в стене): не зависаем в ATTACKING,
			# а помечаем цель недоступной и возвращаемся к обычным делам.
			var path_end2: Vector2 = path[path.size() - 1]
			if path_end2.distance_to((_attack_target as Node2D).global_position) > attack_range + 40.0:
				var king_threat: bool = king != null and is_instance_valid(king) and _king_in_danger() and (_attack_target as Node2D).global_position.distance_to(king.global_position) <= KING_DANGER_RADIUS + 40.0
				if not king_threat:
					_unreachable_stimuli[int(_attack_target.get_instance_id())] = 8.0
					_attack_target = null
					state = State.WANDER
					_pick_wander_target(true)
					return
		_move_along_path(delta)
	else:
		if _attack_cd <= 0.0:
			_attack_cd = attack_cooldown
			_combat_timer = 5.0
			if _attack_target.has_method("take_damage"):
				# Синхронно с уроном: один цикл анимации удара/выстрела (округлённый под кадры клипа).
				var clip_dur: float = 0.40
				if attack_range > 60.0:
					clip_dur = 0.667
				_start_attack_anim(minf(clip_dur, attack_cooldown * 0.95), false)
				var melee_dmg: int = _calc_outgoing_damage(_attack_target, attack_damage)
				_attack_target.take_damage(melee_dmg, self)
				var melee_killed: bool = _is_target_dead(_attack_target)
				if melee_killed:
					_tree_on_kill()
				# P1: Рассечение — урон соседним врагам рядом с целью.
				var cleave_fx: float = tree_fx("cleave")
				if cleave_fx > 0.0 and _attack_target != null and is_instance_valid(_attack_target) and ("enemy_type" in _attack_target):
					_tree_cleave((_attack_target as Node2D).global_position, melee_dmg, float(tree_fx("cleave_radius")), cleave_fx)
				var melee_kind: String = "ranged" if attack_range > 60.0 else "melee"
				_add_aptitude(melee_kind, MELEE_HIT_APTITUDE + (KILL_BONUS_APTITUDE if melee_killed else 0.0))
				_record_decision("attack_hit", "melee_hit", float(melee_dmg), _attack_target, {"kind":"melee","target_hp": int(_attack_target.hp) if ("hp" in _attack_target) else -1, "target_hp_max": int(_attack_target.max_hp) if ("max_hp" in _attack_target) else -1})

func _tree_on_kill() -> void:
	if not tree_has("warrior_bloodthirst"):
		return
	_tree_kill_stacks = mini(6, _tree_kill_stacks + 1)
	_tree_kill_timer = 10.0

func _tree_cleave(center: Vector2, base_dmg: int, radius: float, ratio: float) -> void:
	if world == null or not GWApi.world_has_method(world, "get_enemies"):
		return
	var splash: int = maxi(1, int(round(float(base_dmg) * ratio)))
	for e: Variant in GWApi.get_enemies(world):
		if not is_instance_valid(e) or e == _attack_target:
			continue
		if ("alive" in e) and not bool(e.alive):
			continue
		if ("neutral" in e) and bool(e.neutral) and not (("provoked" in e) and bool(e.provoked)):
			continue
		if center.distance_to((e as Node2D).global_position) <= radius and e.has_method("take_damage"):
			e.take_damage(splash, self)

func _is_target_dead(target: Variant) -> bool:
	if target == null:
		return true
	if not is_instance_valid(target):
		return true
	if "alive" in target:
		return not bool(target.alive)
	if "hp" in target:
		return int(target.hp) <= 0
	return false

func take_damage(amount: int, _attacker: Node = null) -> void:
	if not alive:
		return
	var dodge_ch: float = tree_fx("dodge_chance")
	if dodge_ch > 0.0 and randf() < dodge_ch:
		if _logs_enabled():
			_log("DODGE")
		return
	var dmg_in: int = amount
	var hp_ratio_td: float = float(hp) / float(maxi(1, max_hp))
	var taken_m: float = 1.0 + tree_fx("dmg_taken_mult")
	if hp_ratio_td > 0.60:
		taken_m *= 1.0 - clampf(tree_fx("high_hp_dr"), 0.0, 0.6)
	if hp_ratio_td < 0.40:
		taken_m *= 1.0 - clampf(tree_fx("low_hp_dr"), 0.0, 0.6)
	if state == State.FLEEING:
		taken_m *= 1.0 - clampf(tree_fx("flee_dr"), 0.0, 0.5)
	taken_m *= 1.0 - clampf(active_potion_value("stoneskin"), 0.0, 0.9)
	dmg_in = maxi(1, int(round(float(dmg_in) * maxf(0.2, taken_m))))
	var reduced: int = maxi(1, dmg_in - (armor + armor_bonus))
	if _attacker != null and is_instance_valid(_attacker) and ("armor_pen" in _attacker):
		reduced = maxi(1, dmg_in - maxi(0, (armor + armor_bonus) - int(_attacker.armor_pen)))
	hp -= reduced
	_combat_timer = 5.0
	if _attacker != null and is_instance_valid(_attacker) and _is_hostile_unit(_attacker):
		_last_attacker = _attacker
		_last_attacker_timer = 6.0
	if hp > 0 and _attacker != null and is_instance_valid(_attacker) and _is_hostile_human_target(_attacker):
		if _raid_village != null and (state == State.LOOTING or state == State.MOVE_TO_TARGET):
			_abort_loot(true)
	# статус от врага: slow_on_hit из каталога (паук/кабан/слизни/кракен и т.д.)
	if _attacker != null and is_instance_valid(_attacker) and ("enemy_type" in _attacker):
		if "slow_time_on_hit" in _attacker and float(_attacker.slow_time_on_hit) > 0.0:
			slow_timer = maxf(slow_timer, float(_attacker.slow_time_on_hit))
			slow_mult = minf(slow_mult, float(_attacker.slow_mult_on_hit))
		else:
			var et := int(_attacker.enemy_type)
			if et == 4:
				slow_timer = maxf(slow_timer, 2.0)
				slow_mult = minf(slow_mult, 0.7)
			if et == 3:
				slow_timer = maxf(slow_timer, 0.8)
				slow_mult = minf(slow_mult, 0.85)
	var main_node := get_parent()
	if main_node != null and main_node.has_method("spawn_damage_number"):
		main_node.spawn_damage_number(global_position + Vector2(0, -18), reduced, Color(1.0,0.5,0.3))
	if GWApi.world_has_method(world, "record_decision"):
		GWApi.record_decision(world, {
			"unit_name": goblin_name,
			"unit_type": str(goblin_type),
			"team": "goblin",
			"action": "damage_taken",
			"prev_action": str(state),
			"target": str(_attacker.name) if _attacker != null and is_instance_valid(_attacker) else "",
			"reason": "hit",
			"score": float(reduced),
			"hp": hp,
			"hp_max": max_hp,
			"motivation": carry_motivation,
			"danger": 1.0,
			"dist_target": 0.0,
			"extra": {"damage": reduced, "by": str(_attacker.name) if _attacker != null and is_instance_valid(_attacker) else ""}
		})
	if hp <= 0:
		if state == State.FLEEING and GWApi.world_has_method(world, "inc_stat"):
			GWApi.inc_stat(world, "goblin_died_fleeing")
		alive = false
		if _logs_enabled():
			_log("DEAD hp=%d" % hp)
		_record_decision("dead", "killed", 0.0, _attacker, {"by": str(_attacker.name) if _attacker != null and is_instance_valid(_attacker) else ""})
		_detach_from_king(true, "dead")
		if GWApi.world_has_method(world, "on_goblin_died"):
			GWApi.on_goblin_died(world, self, _attacker)
		if _warrior_ai_ready and _warrior_ai_frames.has("death"):
			_warrior_anim = "death"
			_death_anim_t = 0.0
			_death_anim_active = true
			_request_redraw()
		else:
			queue_free()
		return
	_on_damage_taken(reduced, _attacker)

func _detach_from_king(wander_away: bool = true, reason: String = "") -> void:
	var was_carrying := (_carry_slot != -1 or state == State.CARRYING)
	if king != null and is_instance_valid(king):
		king.detach(self)
	_carry_slot = -1
	set_meta("want_carry", false)
	state = State.WANDER
	if wander_away:
		_pick_wander_target(true)
	else:
		path = PackedVector2Array()
		path_index = 0
		if reason == "relay":
			var relay_pos: Vector2 = _king_guard_point()
			if map != null:
				_go_to(relay_pos)
			else:
				target_pos = relay_pos
		elif king != null and is_instance_valid(king):
			target_pos = king.global_position + Vector2(randf_range(-28.0, 28.0), randf_range(-28.0, 28.0))
		else:
			_pick_wander_target(false)
	if was_carrying:
		if _logs_enabled():
			_log("DETACH reason=%s carry_motivation=%.1f hp=%d/%d" % [reason, carry_motivation, hp, max_hp])
		_stat("carry_detached")
		_stat("carry_detach_" + reason)
		if GWApi.world_has_method(world, "record_world_event"):
			GWApi.record_world_event(world, "carry_detach", {"by": goblin_name, "by_id": str(get_instance_id()), "motivation": carry_motivation, "hp": hp, "wander_away": wander_away, "reason": reason})

func _go_to(pos: Vector2) -> bool:
	target_pos = pos
	return _recalc_path()

func _pick_wander_target(away_from_king: bool = false) -> void:
	_wander_timer = randf_range(0.5, 1.5)
	if map == null:
		return
	var home: Vector2 = _home_pos()
	var leash: float = _personal_leash()
	var center: Vector2 = home
	var radius: float = minf(160.0, leash * 0.9)
	if away_from_king:
		# Go do own business away from stretcher, but stay within personal leash.
		var away_dir: Vector2 = Vector2(1, 0)
		if king != null and is_instance_valid(king):
			var delta_k: Vector2 = global_position - king.global_position
			if delta_k.length() > 10.0:
				away_dir = delta_k.normalized()
			else:
				away_dir = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
		center = global_position + away_dir * minf(80.0, leash * 0.4)
		radius = minf(200.0, leash * 0.8)
	# P1: если гоблин ушёл слишком далеко от дома — возвращаем к королю/стоянке.
	var dist_home: float = global_position.distance_to(home)
	if dist_home > leash * 1.8:
		if not _far_zone_flag:
			_far_zone_flag = true
			if GWApi.world_has_method(world, "inc_stat"):
				GWApi.inc_stat(world, "return_to_king")
		center = home
		radius = maxf(40.0, leash * 0.5)
		if _roam_timer > 0.0:
			_roam_timer = 0.0
			_roam_anchor = Vector2.ZERO
			_roam_cd = maxf(_roam_cd, 4.0)
	else:
		_far_zone_flag = false
		# Roam/explore mode: wander around anchor within leash.
		if _roam_timer > 0.0 and _roam_anchor != Vector2.ZERO:
			center = _roam_anchor
			radius = minf(180.0, leash * 0.7)
	var ne: Node2D = _find_nearest_enemy() if not away_from_king else null
	var fallback_target: Vector2 = Vector2.ZERO
	var fallback_path: PackedVector2Array = PackedVector2Array()
	var has_fallback: bool = false
	for _i in range(10):
		var offset: Vector2 = Vector2(randf_range(-radius, radius), randf_range(-radius, radius))
		var cell: Vector2i = map.world_to_grid(center + offset)
		if map.is_walkable(cell):
			var target: Vector2 = map.grid_to_world(cell) + Vector2(map.tile_size / 2.0, map.tile_size / 2.0)
			var pth: PackedVector2Array = PackedVector2Array()
			if map.has_method("get_path_world"):
				pth = map.get_path_world(global_position, target)
				if pth.is_empty() and global_position.distance_to(target) > 16.0:
					continue
			if not has_fallback:
				fallback_target = target
				fallback_path = pth
				has_fallback = true
			# Не выбираем точку блуждания прямо под ноги ближайшему врагу.
			if ne != null and is_instance_valid(ne) and target.distance_to(ne.global_position) < 120.0:
				continue
			if map.has_method("get_path_world"):
				target_pos = target
				path = pth
				path_index = NavigationScript.start_index(path, global_position, 4.0)
			else:
				_go_to(target)
			state = State.WANDER
			return
	if has_fallback:
		if map.has_method("get_path_world"):
			target_pos = fallback_target
			path = fallback_path
			path_index = NavigationScript.start_index(path, global_position, 4.0)
		else:
			_go_to(fallback_target)
		state = State.WANDER

# --- Маршрут и поведение «Флага сбора» (без изменения map_generator/AStar весов) ---

## Опасна ли точка для стоянки флага: живые враги в ~200 px (дальнобойные — с учётом дистанции) или живое логово в 185 px.
func _flag_node_unsafe(pos: Vector2) -> bool:
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e):
			continue
		if ("alive" in e) and not bool(e.alive):
			continue
		if not (e is Node2D):
			continue
		var r: float = maxf(200.0, _danger_radius(e as Node) + 70.0)
		if pos.distance_to((e as Node2D).global_position) < r:
			return true
	if GWApi.world_has_method(world, "get_lairs"):
		for l: Variant in GWApi.get_lairs(world):
			if is_instance_valid(l) and ("alive" in l) and bool(l.alive) and (l is Node2D):
				if pos.distance_to((l as Node2D).global_position) < 185.0:
					return true
	return false

func _flag_route_threats() -> Array:
	var out: Array = []
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if ("alive" in e) and not bool(e.alive):
			continue
		var clear_r: float = maxf(120.0, _danger_radius(e as Node) + 45.0)
		out.append({"pos": (e as Node2D).global_position, "r": clear_r})
	if GWApi.world_has_method(world, "get_lairs"):
		for l: Variant in GWApi.get_lairs(world):
			if is_instance_valid(l) and ("alive" in l) and bool(l.alive) and (l is Node2D):
				out.append({"pos": (l as Node2D).global_position, "r": 155.0})
	return out

## Число точек маршрута внутри жёстких радиусов угроз и мягкий штраф близости.
func _eval_flag_route_safety(pts: PackedVector2Array, threats: Array) -> Dictionary:
	var violations: int = 0
	var penalty: float = 0.0
	var cur: Vector2 = global_position
	for p: Variant in pts:
		var pv: Vector2 = p
		var seg: Vector2 = pv - cur
		var steps: int = maxi(1, int(ceil(seg.length() / 24.0)))
		for k in range(1, steps + 1):
			var sp: Vector2 = cur + seg * (float(k) / float(steps))
			for t: Variant in threats:
				var tp: Vector2 = (t as Dictionary)["pos"]
				var tr: float = float((t as Dictionary)["r"])
				var d: float = sp.distance_to(tp)
				if d < tr:
					violations += 1
				penalty += maxf(0.0, tr + 50.0 - d) * 0.05
		cur = pv
	return {"violations": violations, "penalty": penalty}

func _flag_poly_len(start_p: Vector2, pts: PackedVector2Array) -> float:
	var total: float = 0.0
	var prev: Vector2 = start_p
	for p: Vector2 in pts:
		total += prev.distance_to(p)
		prev = p
	return total

func _flag_point_walkable(p: Vector2) -> bool:
	if map == null or not map.has_method("world_to_grid") or not map.has_method("is_walkable"):
		return true
	return bool(map.is_walkable(map.world_to_grid(p)))

func _flag_path_via(wps: Array, final_pos: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var cur: Vector2 = global_position
	var targets: Array = wps.duplicate()
	targets.append(final_pos)
	for t: Variant in targets:
		var target_p: Vector2 = t
		var seg: PackedVector2Array = map.get_path_world(cur, target_p)
		if seg.is_empty() and cur.distance_to(target_p) > 16.0:
			return PackedVector2Array()
		for j in range(seg.size()):
			if out.is_empty() or out[out.size() - 1].distance_to(seg[j]) > 2.0:
				out.append(seg[j])
		if seg.size() > 0:
			cur = seg[seg.size() - 1]
		else:
			cur = target_p
	return out

## Безопасный путь к флагу: прямой путь, если он не пересекает опасные радиусы; иначе перебор обходных
## waypoint-ов с проверкой обеих частей пути. Если безопасного обхода нет — пустой путь (отказ от маршрута).
func _build_safe_flag_path(final_pos: Vector2) -> PackedVector2Array:
	if map == null or not map.has_method("get_path_world"):
		return PackedVector2Array()
	var threats: Array = _flag_route_threats()
	var direct: PackedVector2Array = map.get_path_world(global_position, final_pos)
	if direct.is_empty():
		return direct if global_position.distance_to(final_pos) <= 16.0 else PackedVector2Array()
	if threats.is_empty():
		return direct
	var d_eval: Dictionary = _eval_flag_route_safety(direct, threats)
	if int(d_eval["violations"]) == 0:
		return direct
	var dir_v: Vector2 = final_pos - global_position
	var base_dir: Vector2 = dir_v.normalized() if dir_v.length_squared() > 1.0 else Vector2.RIGHT
	var perp: Vector2 = Vector2(-base_dir.y, base_dir.x)
	var candidates: Array = []
	for frac: float in [0.35, 0.5, 0.65]:
		for off: float in [-180.0, 180.0, -260.0, 260.0, -360.0, 360.0]:
			candidates.append(global_position + dir_v * frac + perp * off)
	for t: Variant in threats:
		var tp: Vector2 = (t as Dictionary)["pos"]
		if global_position.distance_to(tp) < 520.0 or tp.distance_to(final_pos) < 520.0:
			for side: float in [-1.0, 1.0]:
				candidates.append(tp + perp * (float((t as Dictionary)["r"]) + 75.0) * side)
	var best: PackedVector2Array = PackedVector2Array()
	var best_score: float = 1.0e18
	var direct_len: float = maxf(1.0, _flag_poly_len(global_position, direct))
	for wp_v: Variant in candidates:
		var wp: Vector2 = wp_v
		if not _flag_point_walkable(wp):
			continue
		var cand_path: PackedVector2Array = _flag_path_via([wp], final_pos)
		if cand_path.is_empty():
			continue
		var plen: float = _flag_poly_len(global_position, cand_path)
		if plen > direct_len * 2.2 + 220.0:
			continue
		var ev: Dictionary = _eval_flag_route_safety(cand_path, threats)
		if int(ev["violations"]) > 0:
			continue
		var sc: float = plen + float(ev["penalty"]) * 0.5
		if sc < best_score:
			best_score = sc
			best = cand_path
	return best

func _flag_hold_spot(flag_pos: Vector2) -> Vector2:
	var ang: float = TAU * formation_slot() / ESCORT_OFFSETS.size()
	var cand: Vector2 = flag_pos + Vector2(cos(ang), sin(ang)) * FLAG_SPOT_RING_R
	if _flag_point_walkable(cand):
		return cand
	return flag_pos

func _start_collect_flag(flag_node: Node2D) -> void:
	_clear_intents()
	if flag_node == null or not is_instance_valid(flag_node):
		state = State.WANDER
		return
	var flag_pos: Vector2 = flag_node.global_position
	if _flag_revisit_cd > 0.0 or _flag_node_unsafe(flag_pos):
		_abort_collect_flag(flag_node, "flag_unsafe_start", false)
		return
	var spot: Vector2 = _flag_hold_spot(flag_pos)
	target_pos = spot
	var safe_p: PackedVector2Array = _build_safe_flag_path(spot)
	if safe_p.is_empty() and global_position.distance_to(spot) > 16.0:
		_abort_collect_flag(flag_node, "no_safe_route", false)
		return
	set_meta("want_collect_flag", true)
	_gather_target = flag_node
	path = safe_p
	path_index = NavigationScript.start_index(path, global_position, 4.0)
	if global_position.distance_to(flag_pos) <= 60.0 and (path_index >= path.size() or _arrived_at_target()):
		_enter_flag_hold(flag_node)
		return
	state = State.MOVE_TO_TARGET

func _enter_flag_hold(flag_node: Node2D) -> void:
	set_meta("want_collect_flag", false)
	_flag_hold_timer = FLAG_HOLD_TIME
	_flag_hold_node = flag_node
	_gather_target = null
	_attack_target = null
	path = PackedVector2Array()
	path_index = 0
	target_pos = global_position
	state = State.IDLE
	_stat("collect_flag_arrived")
	_record_decision("collect_flag", "flag_muster", 0.0, flag_node, {"hold_s": FLAG_HOLD_TIME, "chain": "collect_flag"})

func _exit_flag_hold(revisit_cd: float = FLAG_REVISIT_CD) -> void:
	_flag_hold_timer = 0.0
	_flag_hold_node = null
	_flag_revisit_cd = maxf(_flag_revisit_cd, revisit_cd)
	set_meta("want_collect_flag", false)
	if state == State.IDLE:
		state = State.WANDER
		_pick_wander_target()
	_last_logged_action = ""
	_last_choice_action = ""

func _abort_collect_flag(flag_node: Node2D, reason: String, flee_now: bool) -> void:
	_flag_hold_timer = 0.0
	_flag_hold_node = null
	_flag_revisit_cd = 8.0
	set_meta("want_collect_flag", false)
	if flag_node != null and is_instance_valid(flag_node):
		_unreachable_stimuli[int(flag_node.get_instance_id())] = 6.0
	_gather_target = null
	_needs_commit_action = ""
	_needs_commit_cd = 0.0
	_stat("collect_flag_abort")
	_record_decision("collect_flag", reason, 0.0, flag_node, {"abort": true, "chain": "collect_flag"})
	_last_logged_action = "collect_flag"
	_last_choice_action = "collect_flag"
	if flee_now:
		_start_flee()
	else:
		state = State.WANDER
		_pick_wander_target(true)
		_last_logged_action = ""
		_last_choice_action = ""

func _recalc_path() -> bool:
	if map == null:
		path = PackedVector2Array(); path_index = 0; return false
	if bool(get_meta("want_collect_flag", false)):
		path = _build_safe_flag_path(target_pos)
	else:
		path = map.get_path_world(global_position, target_pos)
	path_index = NavigationScript.start_index(path, global_position, 4.0)
	if path.is_empty() and global_position.distance_to(target_pos) > 16.0:
		_last_failed_pos = target_pos
		if _path_fail_cd > 0.0:
			return false
		_path_fail_streak += 1
		_path_fail_cd = 5.0 + minf(10.0, float(_path_fail_streak - 1) * 1.5)
		if _path_fail_streak >= 5:
			_path_fail_streak = 0
			if _try_unstuck_teleport():
				_stat("path_fail_rescue")
				# Перестраиваем путь из новой позиции один раз, без повторного unstuck-цикла.
				if bool(get_meta("want_collect_flag", false)):
					path = _build_safe_flag_path(target_pos)
				else:
					path = map.get_path_world(global_position, target_pos)
				path_index = NavigationScript.start_index(path, global_position, 4.0)
				if not path.is_empty():
					return true
		var failed_id: int = -1
		if _gather_target != null and is_instance_valid(_gather_target) and (_gather_target as Node2D).global_position.distance_to(target_pos) < 16.0:
			failed_id = int(_gather_target.get_instance_id())
			_unreachable_stimuli[failed_id] = maxf(10.0, _path_fail_cd + 2.0)
			_gather_target = null
			if state in [State.GATHERING, State.MOVE_TO_TARGET, State.WANDER]:
				state = State.WANDER
				_pick_wander_target(true)
		elif _attack_target != null and is_instance_valid(_attack_target) and (_attack_target as Node2D).global_position.distance_to(target_pos) < 16.0:
			failed_id = int(_attack_target.get_instance_id())
			# Не блэклистим угрозу у короля на длинный срок: иначе защита короля срывается.
			var king_threat: bool = king != null and is_instance_valid(king) and _king_in_danger() and target_pos.distance_to(king.global_position) <= KING_DANGER_RADIUS + 40.0
			if not king_threat:
				_unreachable_stimuli[failed_id] = maxf(10.0, _path_fail_cd + 2.0)
				_attack_target = null
				if state == State.ATTACKING:
					state = State.WANDER
					_pick_wander_target(true)
		_stat("path_fail")
		_stat("path_fail_reason_empty_path")
		if _logs_enabled():
			_log("NAV empty_path to=%s from=%s" % [str(target_pos), str(global_position)])
		_record_decision("path_fail", "empty_path", 0.0, null, {"to_x": target_pos.x, "to_y": target_pos.y, "from_x": global_position.x, "from_y": global_position.y, "failed_id": failed_id})
		return false
	_path_fail_streak = 0
	return true

func _try_unstuck_teleport() -> bool:
	if _unstuck_guard:
		return false
	_unstuck_guard = true
	var ally: Node2D = _find_nearest_ally(900.0)
	if ally == null and world != null and (GWApi.has_prop(world, "king")) and GWApi.king(world) != null and is_instance_valid(GWApi.king(world)):
		ally = GWApi.king(world)
	if ally == null:
		_unstuck_guard = false
		return false
	var chosen: Vector2 = Vector2.ZERO
	var found := false
	for i: int in range(8):
		var ang: float = randf() * TAU
		var dist: float = 60.0 + float(i % 4) * 18.0
		var p: Vector2 = ally.global_position + Vector2(cos(ang), sin(ang)) * dist
		if map != null and map.has_method("world_to_grid"):
			var cell: Vector2i = map.world_to_grid(p)
			if not map.is_walkable(cell):
				cell = map.find_nearest_walkable(cell)
			if cell.x < 0:
				continue
			p = map.grid_to_world(cell) + Vector2(float(map.tile_size) / 2.0, float(map.tile_size) / 2.0)
		# Телепортируем только туда, откуда действительно есть путь к цели.
		if map != null and map.has_method("get_path_world") and global_position.distance_to(target_pos) > 16.0:
			var test_path: PackedVector2Array = map.get_path_world(p, target_pos)
			if test_path.is_empty():
				continue
		chosen = p
		found = true
		break
	if not found:
		_unstuck_guard = false
		return false
	global_position = chosen
	path = PackedVector2Array()
	path_index = 0
	_stuck_accum_time = 0.0
	_stuck_score = 0.0
	_stuck_last_pos = global_position
	_path_fail_cd = maxf(_path_fail_cd, 1.0)
	_stat("goblin_unstuck_teleport")
	if GWApi.world_has_method(world, "record_world_event"):
		GWApi.record_world_event(world, "goblin_unstuck", {"goblin": goblin_name, "to_x": chosen.x, "to_y": chosen.y, "ally": str(ally.name), "state": str(state)})
	_unstuck_guard = false
	return true


func _move_along_path(delta: float) -> void:
	if path_index >= path.size():
		return
	var boost: float = 1.25 if speed_boost_timer > 0.0 else 1.0
	var biome_mult := 1.0
	if map != null and map.has_method("get_move_mult_at_world"):
		biome_mult = map.get_move_mult_at_world(global_position)
	var slow_m := slow_mult if slow_timer > 0.0 else 1.0
	# P1: в побеге slow не должен делать гоблина медленнее крысы (паук вешает 0.7).
	if state == State.FLEEING:
		slow_m = maxf(slow_m, 0.85)
	var flee_m: float = FLEE_SPEED_MULT if state == State.FLEEING else 1.0
	var escort_m: float = KING_ESCORT_SPEED_MULT if state == State.GUARDING else 1.0
	var catchup_m: float = 1.0
	if global_position.distance_to(_home_pos()) > _personal_leash() * 1.5:
		catchup_m = 1.3
	var shout_m: float = VILLAGER_SHOUT_SPEED_MULT if villager_shout_timer > 0.0 else 1.0
	var banner_m: float = _royal_banner_mult()
	var swift_m: float = 1.0 + active_potion_value("swift")
	var gather_m: float = 1.0
	if goblin_type == GoblinType.GATHERER and _current_choice in ["gold", "stone", "collect_flag", "explore"]:
		gather_m = 1.0 + _gear_bonus_sum("gather_speed")
	var step: float = move_speed * boost * biome_mult * slow_m * flee_m * escort_m * catchup_m * shout_m * banner_m * swift_m * gather_m * delta
	NavigationScript.step_along_path_into(path, path_index, global_position, step, false, _nav_step)
	global_position = _nav_step["position"]
	path_index = int(_nav_step["path_index"])
	var move_dir: Vector2 = _nav_step["dir"]
	if move_dir.length_squared() > 0.0001:
		_facing_vec = move_dir
	_stuck_check_t -= delta
	if _stuck_check_t <= 0.0:
		_stuck_check_t = 0.6
		var moved := global_position.distance_to(_stuck_last_pos)
		if moved < 1.5 and path_index < path.size() and state not in [State.ATTACKING, State.IDLE, State.CARRYING]:
			_stuck_score += 1.0
			_stuck_accum_time += 0.6
			if _stuck_score >= 3.0:
				_stuck_score = 0.0
				_stat("stuck_events")
				_record_decision("stuck", "no_progress", moved, null, {"x": global_position.x, "y": global_position.y, "target_x": target_pos.x, "target_y": target_pos.y, "state": str(state), "path_len": path.size(), "path_idx": path_index})
				if _stuck_accum_time >= 45.0 and _try_unstuck_teleport():
					return
				_recalc_path()
		else:
			_stuck_score = maxf(0.0, _stuck_score - 1.0)
			_stuck_accum_time = 0.0
		_stuck_last_pos = global_position

func _arrived_at_target() -> bool:
	return NavigationScript.arrived(path, path_index, global_position, target_pos, 6.0)

func _find_nearest_stimulus(kind: String) -> Node2D:
	if world == null or not GWApi.world_has_method(world, "get_stimuli"):
		return null
	var best: Node2D = null
	var best_d: float = 999999.0
	var check_path := map != null and map.has_method("same_component")
	var stim_list: Array = _decision_ctx.stimuli(self, kind) if _decision_ctx.active else GWApi.get_stimuli(world, kind)
	for s: Variant in stim_list:
		if not is_instance_valid(s):
			continue
		if _unreachable_stimuli.has(int(s.get_instance_id())):
			continue
		var pos := (s as Node2D).global_position
		var d := global_position.distance_to(pos)
		if d >= best_d or (check_path and not map.same_component(global_position, pos)):
			continue
		best_d = d
		best = s
	return best

func _is_villager_target(t: Variant) -> bool:
	return t != null and is_instance_valid(t) and ("is_villager" in t) and bool(t.is_villager)

func _is_hostile_human_target(t: Variant) -> bool:
	return t != null and is_instance_valid(t) and (("is_villager" in t) and bool(t.is_villager) or ("is_human_soldier" in t) and bool(t.is_human_soldier))

func _is_hostile_unit(n: Variant) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	return ("enemy_type" in n) or (("is_villager" in n) and bool(n.is_villager)) or (("is_human_soldier" in n) and bool(n.is_human_soldier))

func _hostile_targets() -> Array:
	# Все, кого гоблин считает боевой угрозой: монстры/логова-защитники + ополчение деревень.
	# Нейтральные звери (напр. кабан) не считаются угрозой, пока не спровоцированы.
	# В реальном мире берём общий кэш (без аллокации на каждый вызов); в заглушках тестов — старый путь.
	if GWApi.world_has_method(world, "get_hostile_targets_cached"):
		return GWApi.get_hostile_targets_cached(world)
	var out: Array = []
	if GWApi.world_has_method(world, "get_enemies"):
		for e: Variant in GWApi.get_enemies(world):
			if not is_instance_valid(e) or (("alive" in e) and not bool(e.alive)):
				continue
			if ("neutral" in e) and bool(e.neutral) and not (("provoked" in e) and bool(e.provoked)):
				continue
			out.append(e)
	if GWApi.world_has_method(world, "get_human_combatants"):
		for h: Variant in GWApi.get_human_combatants(world):
			if is_instance_valid(h) and (not ("alive" in h) or bool(h.alive)):
				out.append(h)
	return out

func _find_enemy_near_king(any_threat: bool = false) -> Node2D:
	var center: Vector2 = king.global_position if king != null else global_position
	# P1: реальный нападающий на короля — приоритетная цель защиты.
	if king != null and is_instance_valid(king) and ("last_attacker" in king):
		var la: Variant = king.last_attacker
		if la != null and is_instance_valid(la) and (not ("alive" in la) or bool(la.alive)):
			if center.distance_to((la as Node2D).global_position) <= 320.0:
				return la
	# Кэш 0.1 с на гоблина: _king_in_danger() вызывается в drives/free_for_self/
	# idle-fallback/decide и раньше сканировал до 200 врагов на каждый вызов.
	var use_cache: bool = world != null and GWApi.has_prop(world, "_world_time")
	var c_bucket: int = -1
	if use_cache:
		c_bucket = int(floor(float(GWApi._world_time(world)) * 10.0))
		if _king_danger_cache_valid and c_bucket == _king_danger_cache_bucket and _king_danger_cache_any == any_threat:
			if _king_danger_cached == null or (is_instance_valid(_king_danger_cached) and (not ("alive" in _king_danger_cached) or bool(_king_danger_cached.alive))):
				return _king_danger_cached
			_king_danger_cache_valid = false
	var best: Node2D = null
	var best_d: float = 999999.0
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e):
			continue
		var d: float = center.distance_to((e as Node2D).global_position)
		if d > KING_DANGER_RADIUS or d >= best_d:
			continue
		if "state" in e:
			var st: int = int(e.state)
			if st == 7 or st == 9: # RETURN_HOME / RETREAT
				continue
			if st >= 0 and st <= 2: # HOME_IDLE / WANDER_HOME / SLEEP
				if not (("hunts_king" in e) and bool(e.hunts_king)):
					continue
		if any_threat:
			if use_cache:
				_king_danger_cached = e
				_king_danger_cache_bucket = c_bucket
				_king_danger_cache_valid = true
				_king_danger_cache_any = true
			return e
		best_d = d
		best = e
	if use_cache:
		_king_danger_cached = best
		_king_danger_cache_bucket = c_bucket
		_king_danger_cache_valid = true
		_king_danger_cache_any = false
	return best

## р15: дозированная защита короля — только ближайшие KING_DEFEND_MAX гоблинов
## в пределах KING_DEFEND_LEASH (раньше любой гоблин на карте бросал свои цели).
func _should_defend_king() -> bool:
	if king == null or not is_instance_valid(king):
		return false
	var kp: Vector2 = king.global_position
	var my_d: float = global_position.distance_to(kp)
	if my_d > KING_DEFEND_LEASH:
		return false
	if world == null or not GWApi.world_has_method(world, "get_goblins"):
		return true
	var closer: int = 0
	for g: Variant in GWApi.get_goblins(world):
		if g == self or not is_instance_valid(g):
			continue
		if ("alive" in g) and not bool(g.alive):
			continue
		if (g as Node2D).global_position.distance_to(kp) < my_d:
			closer += 1
			if closer >= KING_DEFEND_MAX:
				if _logs_enabled():
					_log("DEFEND_KING skip (dosage)")
				_stat("defend_king_skip")
				return false
	return true

func _find_nearest_enemy() -> Node2D:
	# В реальном мире кэшируем ближайшего врага в пределах 0.1 с игрового времени.
	# В заглушках без _world_time (юнит-тесты) всегда считаем заново — поведение как раньше.
	var use_cache: bool = world != null and (GWApi.has_prop(world, "_world_time"))
	var bucket: int = -1
	if use_cache:
		bucket = int(floor(float(GWApi._world_time(world)) * 10.0))
		if _nearest_enemy_cache_valid and bucket == _nearest_enemy_cache_bucket:
			if _nearest_enemy_cached != null and is_instance_valid(_nearest_enemy_cached) \
					and (not ("alive" in _nearest_enemy_cached) or bool(_nearest_enemy_cached.alive)):
				return _nearest_enemy_cached
			_nearest_enemy_cache_valid = false
	var best: Node2D = null
	var best_d2: float = 1e12
	var my_pos: Vector2 = global_position
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e):
			continue
		var d2: float = my_pos.distance_squared_to((e as Node2D).global_position)
		if d2 < best_d2:
			best_d2 = d2; best = e
	if use_cache:
		_nearest_enemy_cached = best
		_nearest_enemy_cache_bucket = bucket
		_nearest_enemy_cache_valid = true
	return best

func _recent_attacker(max_dist: float = 360.0) -> Node2D:
	if _last_attacker == null or not is_instance_valid(_last_attacker):
		_last_attacker = null
		_last_attacker_timer = 0.0
		return null
	if _last_attacker_timer <= 0.0:
		_last_attacker = null
		return null
	if "alive" in _last_attacker and not _last_attacker.alive:
		_last_attacker = null
		_last_attacker_timer = 0.0
		return null
	if global_position.distance_to(_last_attacker.global_position) > max_dist:
		return null
	return _last_attacker

func _under_attack_now() -> bool:
	return _combat_timer > 0.0 or _burst_damage > 0.0 or _recent_attacker(360.0) != null

func _tick_combat_timers(delta: float) -> void:
	_flag_hold_timer = maxf(0.0, _flag_hold_timer - delta)
	_flag_revisit_cd = maxf(0.0, _flag_revisit_cd - delta)
	_last_attacker_timer = maxf(0.0, _last_attacker_timer - delta)
	if _last_attacker_timer <= 0.0:
		_last_attacker = null
	_raid_cooldown = maxf(0.0, _raid_cooldown - delta)
	villager_shout_timer = maxf(0.0, villager_shout_timer - delta)
	_engage_lock_cd = maxf(0.0, _engage_lock_cd - delta)
	_flee_replan_cd = maxf(0.0, _flee_replan_cd - delta)
	_flee_check_cd = maxf(0.0, _flee_check_cd - delta)
	_flee_exit_cooldown = maxf(0.0, _flee_exit_cooldown - delta)
	_attack_commit_cd = maxf(0.0, _attack_commit_cd - delta)
	_king_defend_notice_cd = maxf(0.0, _king_defend_notice_cd - delta)
	_roam_cd = maxf(0.0, _roam_cd - delta)
	_showoff_cd = maxf(0.0, _showoff_cd - delta)
	if _roam_timer > 0.0:
		_roam_timer -= delta
		if _roam_timer <= 0.0:
			_roam_timer = 0.0
			_roam_anchor = Vector2.ZERO
			_roam_cd = randf_range(5.0, 9.0)
	if _burst_timer > 0.0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer = 0.0
			_burst_damage = 0.0
	if _fear_event_boost > 0.0:
		_fear_event_boost = maxf(0.0, _fear_event_boost - delta * 0.12)
	if not _threat_event_cd.is_empty():
		var expired_cd: Array = []
		for k: Variant in _threat_event_cd.keys():
			var left: float = float(_threat_event_cd[k]) - delta
			if left <= 0.0:
				expired_cd.append(k)
			else:
				_threat_event_cd[k] = left
		for k2: Variant in expired_cd:
			_threat_event_cd.erase(k2)

func _update_morale(delta: float) -> void:
	if _morale == 1.0:
		return
	var danger_near: bool = false
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e): continue
		var d: float = global_position.distance_to((e as Node2D).global_position)
		# Радиус подавления морали синхронизирован с реальной угрозой/побегом, а не 300 px.
		if d <= maxf(_danger_radius(e) + SAFE_EXTRA_MARGIN + 40.0, 140.0):
			danger_near = true
			break
	if not danger_near:
		_morale = minf(1.0, _morale + MORALE_RECOVER_PER_SEC * delta)
	else:
		_morale = clampf(_morale, 0.0, 1.0)

func _register_threat_event(attacker: Node, strength: float) -> bool:
	# Краткий буст fear + сброс таймера размышления; одинаковый источник охлаждается 4 с.
	var tid: int = -1
	if attacker != null and is_instance_valid(attacker):
		tid = int(attacker.get_instance_id())
	if tid >= 0 and float(_threat_event_cd.get(tid, 0.0)) > 0.0:
		return false
	if tid >= 0:
		_threat_event_cd[tid] = 4.0
	_fear_event_boost = clampf(_fear_event_boost + maxf(0.0, strength), 0.0, 1.0)
	if attacker != null and is_instance_valid(attacker) and attacker is Node2D:
		if not ("alive" in attacker) or bool(attacker.alive):
			_last_attacker = attacker
			_last_attacker_timer = maxf(_last_attacker_timer, 3.0)
	if state != State.FLEEING:
		_think_timer = 0.0
	return true

func notify_threat_seen(attacker: Node = null, _threat_pos: Vector2 = Vector2.ZERO, strength: float = 0.6) -> bool:
	# Внешнее событие «увидел угрозу / король под атакой / рядом появилась волна».
	# Немедленно поднимает fear (в drives) и переоценивает намерение, не дожидаясь think-таймера.
	var accepted: bool = _register_threat_event(attacker, strength)
	if not accepted:
		return false
	if state != State.FLEEING and _should_flee():
		_start_flee()
	return true

func _on_damage_taken(amount: int, attacker: Node = null) -> void:
	_burst_damage += float(amount)
	_burst_timer = FLEE_BURST_WINDOW
	_morale = clampf(_morale - MORALE_HIT_LOSS, 0.0, 1.0)
	if hp <= 0:
		return
	if state == State.FLEEING:
		if _flee_replan_cd <= 0.0:
			_flee_replan_needed = true
		return
	if attacker != null and is_instance_valid(attacker):
		_register_threat_event(attacker, 0.45)
	if _should_flee():
		_start_flee()

func _should_flee() -> bool:
	if hp <= 0:
		return false
	var hp_ratio: float = float(hp) / float(maxi(1, max_hp))
	var prof: Dictionary = GoblinProfileScript.for_personality(personality)
	var flee_hp: float = FLEE_HP_RATIO + float(prof.get("flee_hp_delta", 0.0))
	var morale_flee: float = MORALE_FLEE + float(prof.get("flee_morale_delta", 0.0))
	# Воины держат строй дольше: порог бегства ниже на 0.08
	if goblin_type == GoblinType.WARRIOR:
		flee_hp -= 0.08
	if tree_fx("siege_no_flee") > 0.0 and hp_ratio > 0.20 and state == State.ATTACKING and _attack_target != null and is_instance_valid(_attack_target) and not ("enemy_type" in _attack_target) and not _is_villager_target(_attack_target):
		return false
	if state == State.CARRYING and tree_has("carrier_unyielding") and hp_ratio > 0.15:
		return false
	if state == State.CARRYING and hp_ratio > 0.22 and hp_ratio < 0.30 \
			and king != null and is_instance_valid(king) and king.can_move():
		return false
	if hp_ratio < 0.30 and tree_fx("no_flee_low") > 0.0:
		# Держится только в бою или при непосредственной угрозе королю; вне боя низкое HP — повод лечиться.
		if state == State.ATTACKING or _under_attack_now() or _king_in_danger():
			return false
	var burst_flee: bool = _burst_damage >= float(max_hp) * FLEE_BURST_RATIO
	var panic_morale: bool = _morale <= morale_flee and _has_enemy_within_threat_margin()
	if _flee_exit_cooldown > 0.0:
		# После выхода из побега/лечения не циклюем по HP/морали: только реальный burst или критическое HP.
		return burst_flee or hp_ratio < maxf(0.18, flee_hp * 0.6)
	# В опасности для короля гоблины держатся смелее: игнорируют мораль/обычный burst,
	# а бегут только при действительно низком HP.
	if hp_ratio >= flee_hp and not burst_flee and not panic_morale:
		return false
	if hp_ratio > 0.20 and _king_in_danger():
		return hp_ratio < flee_hp * 0.7
	return hp_ratio < flee_hp or burst_flee or panic_morale

func _danger_radius(e: Node) -> float:
	var ar: float = 18.0
	if "attack_range" in e:
		ar = float(e.attack_range)
	if ar > 45.0:
		return ar + 35.0
	return ar + 40.0

func _is_enemy_chasing(e: Node) -> bool:
	if not ("state" in e):
		return false
	# Enemy.EnemyState.CHASE == 6 in enemy.gd
	return int(e.state) == 6

func _is_enemy_returning(e: Node) -> bool:
	if not ("state" in e):
		return false
	return int(e.state) == 7 # RETURN_HOME

func _has_enemy_within_threat_margin() -> bool:
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e):
			continue
		if global_position.distance_to((e as Node2D).global_position) <= _danger_radius(e) + SAFE_EXTRA_MARGIN:
			return true
	return false


func _is_escape_complete() -> bool:
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e): continue
		var d: float = global_position.distance_to((e as Node2D).global_position)
		if d <= _danger_radius(e) + SAFE_EXTRA_MARGIN:
			return false
		if _is_enemy_chasing(e) and d < CHASE_SAFE_RADIUS:
			return false
	return true

func _nearby_threats(radius: float = 500.0) -> Array:
	var out: Array = []
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e): continue
		if _is_enemy_returning(e):
			continue
		if global_position.distance_to((e as Node2D).global_position) <= radius:
			out.append(e)
	return out

func _pick_flee_point() -> Vector2:
	var threats: Array = _nearby_threats(550.0)
	var origin: Vector2 = global_position
	var ally_positions: Array[Vector2] = []
	if GWApi.world_has_method(world, "get_goblins"):
		for ag: Variant in GWApi.get_goblins(world):
			if ag == self or not is_instance_valid(ag) or not (ag is Node2D):
				continue
			if "alive" in ag and not ag.alive:
				continue
			if "state" in ag and int(ag.state) in [int(State.FLEEING), int(State.HEALING)]:
				continue
			var ap: Vector2 = (ag as Node2D).global_position
			if ap.distance_to(origin) <= 420.0:
				ally_positions.append(ap)
				if ally_positions.size() >= 6:
					break
	var best: Vector2 = origin
	var best_score: float = -999999.0
	var found: bool = false
	var radii: Array[float] = [160.0, 260.0, 360.0]
	for i in range(16):
		var ang: float = TAU * float(i) / 16.0
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		for rr: float in radii:
			var cand: Vector2 = origin + dir * rr + Vector2(randf_range(-12, 12), randf_range(-12, 12))
			if map == null:
				continue
			var cell: Vector2i = map.world_to_grid(cand)
			if not map.is_walkable(cell):
				continue
			var snapped: Vector2 = map.grid_to_world(cell) + Vector2(map.tile_size/2.0, map.tile_size/2.0)
			var score: float = 0.0
			var min_clearance: float = 99999.0
			for t: Variant in threats:
				if not is_instance_valid(t): continue
				var de: float = snapped.distance_to(t.global_position)
				var danger: float = _danger_radius(t) + SAFE_EXTRA_MARGIN
				var clearance: float = de - danger
				min_clearance = minf(min_clearance, clearance)
				score += clearance * 0.8
				# penalize path that goes through threat
				var to_cand: Vector2 = snapped - origin
				var to_t: Vector2 = t.global_position - origin
				var denom: float = maxf(to_cand.length_squared(), 1.0)
				var proj: float = clampf(to_t.dot(to_cand) / denom, 0.0, 1.0)
				var closest: Vector2 = origin + to_cand * proj
				var seg_d: float = closest.distance_to(t.global_position)
				if seg_d < danger:
					score -= (danger - seg_d) * 2.0
			if threats.is_empty():
				min_clearance = 999.0
				score = 100.0
			# P1: не тянем паникующего гоблина обратно к королю/толпе; только короткий путь.
			score -= snapped.distance_to(origin) * 0.01
			# P0: умеренный бонус кандидатам, остающимся рядом с королём/союзником (не в одиночестве).
			if king != null and is_instance_valid(king) and king is Node2D:
				var dk_f: float = snapped.distance_to((king as Node2D).global_position)
				if dk_f < 260.0:
					score += (1.0 - dk_f / 260.0) * 40.0
			for ally_p: Vector2 in ally_positions:
				var da_f: float = snapped.distance_to(ally_p)
				if da_f < 140.0:
					score += (1.0 - da_f / 140.0) * 30.0
					break
			if min_clearance >= 0.0:
				score += 200.0
			if score > best_score:
				best_score = score
				best = snapped
				found = true
	if not found and best != origin:
		return best
	if not found:
		# Все кандидаты в стене/опасны: бежим от центра угроз к ближайшей проходимой клетке, а не к королю.
		var threat_dir: Vector2 = Vector2.ZERO
		for t: Variant in threats:
			if is_instance_valid(t):
				threat_dir += (t.global_position - origin).normalized()
		threat_dir = threat_dir.normalized() if threat_dir.length() > 0.001 else Vector2.RIGHT
		var away: Vector2 = origin - threat_dir * 200.0
		if map != null:
			var ac: Vector2i = map.world_to_grid(away)
			if not map.is_walkable(ac):
				ac = map.find_nearest_walkable(ac)
			if ac.x >= 0:
				return map.grid_to_world(ac) + Vector2(map.tile_size / 2.0, map.tile_size / 2.0)
		return away
	return best

func _do_flee(delta: float) -> void:
	if _flee_replan_cd <= 0.0 and (_flee_replan_needed or _arrived_at_target()):
		_flee_replan_needed = false
		_flee_replan_cd = 0.6
		var p: Vector2 = _pick_flee_point()
		_go_to(p)
	_move_along_path(delta)
	if _is_escape_complete():
		state = State.HEALING
		_heal_timer = 0.5
		_heal_dwell_cd = 1.5
		_flee_check_cd = 0.25
		_engage_lock_cd = ENGAGE_LOCK_TIME
		_burst_damage = 0.0
		_flee_exit_cooldown = 8.0
		if _logs_enabled():
			_log("HEAL_START hp=%d/%d" % [hp, max_hp])
		return
	# if arrived but still not safe, force replan next frame
	if _arrived_at_target():
		_flee_replan_needed = true

static func calc_power_from_stats(att_dmg: int, att_cd: float, att_hp: int, att_armor: int, att_range: float, def_armor: int, target_dist: float) -> float:
	return GoblinCombatPlannerScript.calc_power_from_stats(att_dmg, att_cd, att_hp, att_armor, att_range, def_armor, target_dist)

static func calc_attack_ratio(my_power: float, enemy_power: float) -> float:
	return GoblinCombatPlannerScript.calc_attack_ratio(my_power, enemy_power)

static func calc_required_attack_ratio(bounty: float, defend_king: bool) -> float:
	return GoblinCombatPlannerScript.calc_required_attack_ratio(bounty, defend_king)

func _power(att: Node, def: Node) -> float:
	return GoblinCombatPlannerScript.power(self, att, def)

func _role_aggression() -> float:
	match goblin_type:
		GoblinType.WARRIOR: return 1.25
		GoblinType.ARCHER: return 0.90
		GoblinType.PEON: return 0.90
		GoblinType.CARRIER: return 0.70
		GoblinType.DRUMMER: return 0.60
		GoblinType.GATHERER: return 0.55
		_:
			return 0.75

func _ally_ready(g: Variant) -> bool:
	if not is_instance_valid(g): return false
	if g == self: return false
	if not ("hp" in g) or not ("max_hp" in g): return false
	if float(g.hp) / float(maxi(1, int(g.max_hp))) < ALLY_MIN_HP_RATIO:
		return false
	if "state" in g:
		var st: int = int(g.state)
		# FLEEING=7, HEALING=8, CARRYING=3
		if st == 3 or st == 7 or st == 8:
			return false
		# if attacking a far target, don't count
		if st == 6 and "_attack_target" in g and g._attack_target != null and is_instance_valid(g._attack_target):
			if g.global_position.distance_to(g._attack_target.global_position) > 180.0:
				return false
	return true

func _ambition() -> float:
	return clampf(0.06 * float(level - 1) + 0.025 * float(agility), 0.0, 1.0)


func _personal_leash() -> float:
	# Комфортный радиус жизни: базовые гоблины держатся у короля/стоянки,
	# тяга к приключениям растёт с уровнем, профессией, характером и талантами следопыта.
	var base: float = 180.0 + 30.0 * float(level - 1)
	match goblin_type:
		GoblinType.CARRIER:
			base -= 30.0
		GoblinType.GATHERER:
			base += 40.0
		GoblinType.ARCHER:
			base += 20.0
		GoblinType.DRUMMER:
			base -= 20.0
	if personality == "brave":
		base += 60.0
	elif personality == "greedy":
		base += 40.0
	elif personality == "coward":
		base -= 60.0
	base += tree_fx("leash_flat")
	base += spec_leash_bonus
	return maxf(80.0, base)


func _home_pos() -> Vector2:
	# Дом — активная стоянка (если есть), иначе король.
	if GWApi.world_has_method(world, "get_camp"):
		var c: Variant = GWApi.get_camp(world)
		if c != null and is_instance_valid(c) and ("active" in c) and bool(c.active):
			return (c as Node2D).global_position
	if king != null and is_instance_valid(king):
		return king.global_position
	return global_position


func _explore_eligible() -> float:
	# Кто вообще склонен идти к флагам разведки: следопыты, храбрые воины, опытные не-трусы.
	var br: float = _bravado_effective()
	if goblin_type == GoblinType.WARRIOR and br > 0.2:
		return 0.3 + 0.3 * br
	if tree_fx("leash_flat") > 0.0 or tree_fx("gather_gold_mult") > 0.0:
		return 0.6 + 0.3 * br
	if level >= 2 and personality != "coward":
		return 0.25 + 0.25 * br
	return 0.0

func _bravado() -> float:
	var stat_bonus: float = float(maxi(0, strength + agility + armor - 7))
	return clampf(0.08 * float(level - 1) + 0.04 * stat_bonus, 0.0, 1.0)

func _bravado_effective() -> float:
	var b: float = _bravado()
	if personality == "brave":
		b = clampf(b + 0.20, 0.0, 1.0)
	elif personality == "coward":
		b = clampf(b * 0.80, 0.0, 1.0)
	return b

func _stone_motivation(stone_node: Node2D, carry_drive: float = 0.0) -> float:
	if stone_node == null or not is_instance_valid(stone_node):
		return 0.0
	var s_n: int = clampi(stones, 0, 5)
	if s_n >= 5:
		return 0.0
	var d: float = global_position.distance_to(stone_node.global_position)
	var proximity: float = 1.0 - clampf(d / 650.0, 0.0, 1.0)
	# Явная шкала пополнения: 0 камней — срочно, 1–2 — желательно, 3–4 — докупить рядом, 5 — не надо.
	var urgency: float = 1.0 - 0.185 * float(s_n)
	var score: float = proximity * (0.26 + 0.36 * urgency)
	if not _free_for_self():
		score *= 0.55
	# Сытость/мотивация переноски сама по себе не отменяет потребность в боеприпасах: штраф мягкий.
	score *= lerpf(1.0, 0.78, clampf(carry_drive, 0.0, 1.0))
	if goblin_type == GoblinType.PEON:
		score *= 1.15
	elif goblin_type == GoblinType.GATHERER:
		score *= 1.20
	elif goblin_type == GoblinType.WARRIOR or goblin_type == GoblinType.ARCHER:
		score *= 0.75
	elif goblin_type == GoblinType.DRUMMER:
		score *= 0.75
	if personality == "greedy":
		score *= 0.85
	elif personality == "brave":
		score *= 1.05
	if s_n >= 3:
		# Докупка 3–4 камней — умеренная; основной поход за камнями идёт при 0–2.
		score *= 0.72
	return clampf(score, 0.0, 0.65)

func _free_for_self() -> bool:
	if state in [State.CARRYING, State.FLEEING, State.HEALING, State.ATTACKING]:
		return false
	if state == State.GUARDING and _should_escort_king():
		return false
	if king == null or not is_instance_valid(king):
		return false
	if _king_in_danger():
		return false
	if king.has_target and king.has_free_slot() and carry_motivation > 5.0:
		return false
	if float(hp) / float(maxi(1, max_hp)) < 0.55:
		return false
	var e: Node2D = _find_nearest_enemy()
	if e != null and is_instance_valid(e):
		if global_position.distance_to(e.global_position) < 140.0:
			return false
	return true

func _cancel_roam() -> void:
	if _roam_timer > 0.0:
		_roam_cd = maxf(_roam_cd, randf_range(4.0, 8.0))
	_roam_timer = 0.0
	_roam_anchor = Vector2.ZERO

func _begin_roam() -> bool:
	if not _free_for_self() or _roam_cd > 0.0 or map == null or king == null:
		return false
	var home: Vector2 = _home_pos()
	var leash: float = _personal_leash()
	# P0: радиус roam привязан к персональному leash, а не к фиксированным 220–700 px.
	var R: float = clampf(leash * 0.8 + 10.0 * float(agility), 100.0, leash * 1.5)
	if _camp_active_without_target():
		R = minf(R, 60.0)
	var best: Vector2 = Vector2.ZERO
	var found: bool = false
	for _i in range(14):
		var ang: float = randf() * TAU
		var dist: float = randf_range(R * 0.6, R)
		var cand: Vector2 = home + Vector2(cos(ang), sin(ang)) * dist
		var cell: Vector2i = map.world_to_grid(cand)
		if not map.is_walkable(cell):
			cell = map.find_nearest_walkable(cell)
			if cell == Vector2i(-1,-1):
				continue
		var pos: Vector2 = map.grid_to_world(cell) + Vector2(map.tile_size/2.0, map.tile_size/2.0)
		# avoid dangerous anchors
		var danger: bool = false
		if GWApi.world_has_method(world, "get_enemies"):
			for en: Variant in GWApi.get_enemies(world):
				if not is_instance_valid(en): continue
				if pos.distance_to(en.global_position) < 160.0:
					danger = true
					break
		if danger:
			continue
		best = pos
		found = true
		break
	if not found:
		return false
	_roam_anchor = best
	_roam_timer = randf_range(8.0, 12.0)
	if GWApi.world_has_method(world, "inc_stat"):
		GWApi.inc_stat(world, "roam_events")
		if best.distance_to(home) > leash:
			GWApi.inc_stat(world, "roam_beyond_leash")
	if _logs_enabled():
		_log("ROAM start anchor=%s R=%.0f leash=%.0f ambition=%.2f bravado=%.2f" % [str(_roam_anchor), R, leash, _ambition(), _bravado()])
	return true

func _bounty_bonus_for_target(target: Node) -> float:
	if _decision_ctx.active:
		return GoblinCombatPlannerScript.bounty_bonus_for_target_list(self, target, _decision_ctx.stimuli(self, "bounty"))
	return GoblinCombatPlannerScript.bounty_bonus_for_target(self, target)

func _has_lair_bounty(lair_id: int = -1) -> bool:
	if _decision_ctx.active:
		return GoblinCombatPlannerScript.has_lair_bounty(self, lair_id, _decision_ctx)
	return GoblinCombatPlannerScript.has_lair_bounty(self, lair_id)

func _best_lair_attack_plan() -> Dictionary:
	if _decision_ctx.active:
		return _decision_ctx.lair_attack_plan(self, GoblinCombatPlannerScript)
	return GoblinCombatPlannerScript.best_lair_attack_plan(self)

func _best_attack_plan(defend_king: bool) -> Dictionary:
	if _decision_ctx.active:
		return _decision_ctx.attack_plan(self, defend_king, GoblinCombatPlannerScript)
	return GoblinCombatPlannerScript.best_attack_plan(self, defend_king)

func _is_debug_draw() -> bool:
	if world != null and GWApi.has_prop(world, "debug_draw"):
		return bool(GWApi.debug_draw(world))
	return false

func _draw() -> void:
	if RunMetrics.data_only:
		return
	if not alive:
		if _death_anim_active:
			_draw_goblin_sprite(false, false, 0.0)
		return
	var bob := sin(_bob_t * 5.0) * 1.0
	var is_moving := state in [State.WANDER, State.MOVE_TO_TARGET, State.GATHERING, State.GUARDING, State.FLEEING] and path_index < path.size()
	if state == State.ATTACKING:
		is_moving = _is_attacking_approach()
	var is_attacking := _is_attack_strike_anim_active()
	var move_lean := sin(_bob_t * 10.0) * 2.0 if is_moving else 0.0
	var step := sin(_bob_t * 12.0) * 2.0 if is_moving else 0.0
	var debug := _is_debug_draw()
	if debug:
		# attack range
		draw_arc(Vector2.ZERO, attack_range, 0, TAU, 28, Color(1.0,0.4,0.3,0.35), 1.5)
		# aggro/vision
		draw_arc(Vector2.ZERO, AGGRO_SEE_RADIUS, 0, TAU, 40, Color(1.0,0.8,0.2,0.12), 1.0)
		# drum aura
		if goblin_type == GoblinType.DRUMMER:
			draw_arc(Vector2.ZERO, 180.0, 0, TAU, 36, Color(0.5,0.9,1.0,0.25), 1.5)
		# flee/safety hint
		if state == State.FLEEING or state == State.HEALING:
			draw_arc(Vector2.ZERO, SAFE_EXTRA_MARGIN + 10.0, 0, TAU, 20, Color(0.4,1.0,0.6,0.2), 1.0)

	var col := Color(0.45, 0.62, 0.35)
	var accent := Color(0.35, 0.45, 0.25)
	var label := "П"
	match goblin_type:
		GoblinType.PEON:
			col = Color(0.45, 0.62, 0.35); accent = Color(0.35, 0.45, 0.25); label = "П"
		GoblinType.CARRIER:
			col = Color(0.45, 0.72, 0.32); accent = Color(0.55, 0.4, 0.2); label = "Н"
		GoblinType.WARRIOR:
			col = Color(0.6, 0.35, 0.3); accent = Color(0.7, 0.2, 0.2); label = "В"
		GoblinType.GATHERER:
			col = Color(0.35, 0.6, 0.45); accent = Color(0.9, 0.75, 0.2); label = "С"
		GoblinType.ARCHER:
			col = Color(0.4, 0.55, 0.35); accent = Color(0.7, 0.7, 0.6); label = "Л"
		GoblinType.DRUMMER:
			col = Color(0.55, 0.45, 0.6); accent = Color(0.9, 0.75, 0.3); label = "Б"

	# selection highlight
	if selected:
		draw_arc(Vector2(0, 0), 14, 0, TAU, 24, Color(1.0, 1.0, 0.4, 0.9), 2.0)
		draw_circle(Vector2(0, 0), 14, Color(1.0, 1.0, 0.3, 0.08))

	# shadow
	draw_circle(Vector2(0, 6), 6, Color(0, 0, 0, 0.18))
	# Золотой ромб над пеоном, который созрел для становления классом.
	if goblin_type == GoblinType.PEON and level >= EVOLUTION_LEVEL_MIN and evolution_candidate() != "":
		var marker_y: float = -27.0 + sin(_bob_t * 4.0) * 1.5
		var mc := Color(1.0, 0.85, 0.25, 0.85 + 0.15 * sin(_bob_t * 5.0))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, marker_y + 5), Vector2(-4, marker_y), Vector2(0, marker_y - 5), Vector2(4, marker_y)
		]), mc)

	var drew_sprite: bool = _draw_goblin_sprite(is_moving, is_attacking, bob)
	if not drew_sprite:
		# legs/feet when moving
		if is_moving:
			draw_line(Vector2(-3, 2 + bob), Vector2(-5 + step, 7), Color(0.25,0.2,0.15), 2.0)
			draw_line(Vector2(3, 2 + bob), Vector2(5 - step, 7), Color(0.25,0.2,0.15), 2.0)

		# body
		draw_circle(Vector2(move_lean * 0.2, -2 + bob), 6, col)
		# head
		draw_circle(Vector2(move_lean * 0.3, -10 + bob), 4.5, col)
		# ears
		draw_circle(Vector2(-5 + move_lean * 0.2, -10 + bob), 2.2, accent)
		draw_circle(Vector2(5 + move_lean * 0.2, -10 + bob), 2.2, accent)
		# eyes
		draw_circle(Vector2(-1.5 + move_lean * 0.2, -11 + bob), 1.0, Color.WHITE)
		draw_circle(Vector2(1.5 + move_lean * 0.2, -11 + bob), 1.0, Color.WHITE)
		draw_circle(Vector2(-1.2 + move_lean * 0.2, -10.8 + bob), 0.5, Color.BLACK)
		draw_circle(Vector2(1.8 + move_lean * 0.2, -10.8 + bob), 0.5, Color.BLACK)

		# type-specific gear
		if goblin_type == GoblinType.CARRIER:
			draw_line(Vector2(-4, -6 + bob), Vector2(4, -6 + bob), accent, 1.5)
		elif goblin_type == GoblinType.WARRIOR:
			var swing := sin(_bob_t * 18.0) * 4.0 if is_attacking else 0.0
			draw_line(Vector2(5, 2 + bob), Vector2(9 + swing, -16 + bob + swing * 0.2), Color(0.5, 0.35, 0.2), 1.8)
			draw_circle(Vector2(9 + swing, -17 + bob + swing * 0.2), 2.2, Color(0.85, 0.85, 0.9))
		elif goblin_type == GoblinType.GATHERER:
			draw_circle(Vector2(5, 0 + bob), 3, accent)
		elif goblin_type == GoblinType.ARCHER:
			var aim := 2.0 if is_attacking else 0.0
			draw_line(Vector2(-5, -2 + bob), Vector2(6 + aim, -9 + bob), Color(0.6,0.5,0.35), 1.4)
			draw_circle(Vector2(6 + aim, -10 + bob), 2, Color(0.6,0.6,0.62))
		elif goblin_type == GoblinType.DRUMMER:
			draw_circle(Vector2(7, -2 + bob), 4.2, Color(0.7, 0.5, 0.25))
			draw_arc(Vector2(7, -2 + bob), 4.2, 0, TAU, 12, Color(0.4,0.25,0.1), 1.0)
			if is_attacking or (sin(_bob_t * 8.0) > 0.0):
				draw_line(Vector2(4, -8 + bob), Vector2(8, -4 + bob), Color(0.85,0.75,0.55), 1.2)
		elif goblin_type == GoblinType.PEON:
			# small club/stick
			draw_line(Vector2(5, 1 + bob), Vector2(7, -8 + bob), Color(0.5,0.38,0.2), 1.5)

	# attack/moving state visuals
	if is_attacking:
		# slash arc
		draw_arc(Vector2(8, -6 + bob), 8, -0.8, 0.8, 8, Color(1.0, 0.4, 0.3, 0.8), 2.0)
		# hit spark
		if int(_bob_t * 10.0) % 2 == 0:
			draw_circle(Vector2(14, -8 + bob), 2.0, Color(1.0, 0.9, 0.4, 0.8))
		# thrown stone indicator — только во время броска, не во время сближения
		if _last_attack_was_throw and _attack_target != null and is_instance_valid(_attack_target):
			var dir: Vector2 = (_attack_target.global_position - global_position).normalized()
			draw_circle(dir * 16 + Vector2(0, -6 + bob), 2.5, Color(0.7,0.7,0.72,0.9))
	elif is_moving:
		# small dust/motion line
		draw_line(Vector2(-8, 6), Vector2(-14, 6), Color(0.8,0.8,0.7,0.25), 1.5)

	# carrying marker
	if state == State.CARRYING:
		draw_arc(Vector2(0, -16 + bob), 4, 0, TAU, 12, Color(0.3, 1.0, 0.4, 0.7), 1.0)

	var details := selected or debug
	# Полоски статуса всегда видны над каждым живым гоблином:
	# здоровье (зелёная), мотивация (золотая), опыт (синяя).
	var hp_ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var mot_ratio := clampf(carry_motivation / 100.0, 0.0, 1.0)
	var xp_ratio := clampf(float(exp_points) / float(maxi(1, exp_to_next)), 0.0, 1.0)
	var bar_w := 16.0
	var bar_h := 2.0
	var bar_x := -bar_w * 0.5
	var hp_y := -30.0 + bob
	draw_rect(Rect2(bar_x, hp_y, bar_w, bar_h), Color(0.06, 0.08, 0.07, 0.78))
	draw_rect(Rect2(bar_x, hp_y, bar_w * hp_ratio, bar_h), Color(0.4, 0.9, 0.3, 0.96))
	var mot_y := hp_y - 3.0
	draw_rect(Rect2(bar_x, mot_y, bar_w, bar_h), Color(0.06, 0.08, 0.07, 0.78))
	draw_rect(Rect2(bar_x, mot_y, bar_w * mot_ratio, bar_h), Color(0.95, 0.75, 0.2, 0.96))
	var xp_y := mot_y - 3.0
	draw_rect(Rect2(bar_x, xp_y, bar_w, bar_h), Color(0.06, 0.08, 0.07, 0.78))
	draw_rect(Rect2(bar_x, xp_y, bar_w * xp_ratio, bar_h), Color(0.35, 0.72, 1.0, 0.96))
	# stones indicator
	if stones > 0:
		draw_circle(Vector2(9, -8 + bob), 3, Color(0.6,0.6,0.62))
		var font2 := ThemeDB.fallback_font
		if details and font2 != null:
			draw_string(font2, Vector2(11, -5 + bob), str(stones), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9,0.9,0.9,0.9))
	var font := ThemeDB.fallback_font
	if font != null:
		# Указатель уровня всегда виден над каждым гоблином; при выборе/отладке добавляем имя.
		var text := "%s · ур. %d" % [label, level] if details else "ур. %d" % level
		if is_leader:
			text = "★ " + text
		var pos := Vector2(-40, -40 + bob)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, 3, Color("201904"))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color("ffe691"))
