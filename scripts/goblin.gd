extends Node2D

class_name Goblin

const SpriteStorage = preload("res://scripts/sprite_storage.gd")
const NavigationScript = preload("res://scripts/navigation.gd")
const GoblinBrainScript = preload("res://scripts/goblin_brain.gd")
const GoblinProgressionScript = preload("res://scripts/goblin_progression.gd")
const GoblinCombatPlannerScript = preload("res://scripts/goblin_combat_planner.gd")
const MeatDropsScript = preload("res://scripts/meat_drops.gd")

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
var _combat_timer: float = 0.0
var _regen_timer: float = 0.0
var stones: int = 0
var throw_range: float = 150.0
var throw_cooldown: float = 1.2
var speed_boost_timer: float = 0.0
var goblin_name: String = "Гоблин"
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
const ALLY_JOIN_RADIUS := 150.0
const MAX_ALLY_COUNT := 3
const ALLY_MIN_HP_RATIO := 0.35
const ATTACK_RATIO_REQUIRED := 1.00
const BOUNTY_RATIO_DISCOUNT := 0.25
const HOLD_RATIO_MARGIN := 0.15
const ATTACK_COMMIT_TIME := 2.0
const ENGAGE_LOCK_TIME := 1.5
const RANGED_POWER_MULT := 1.30
const FLEE_HP_RATIO := 0.30
const FLEE_BURST_RATIO := 0.35
const FLEE_BURST_WINDOW := 0.8
const MORALE_FLEE := 0.25
const MORALE_HIT_LOSS := 0.12
const MORALE_RECOVER_PER_SEC := 0.10
const HEAL_EXIT_HP := 0.65
const SAFE_EXTRA_MARGIN := 25.0
const CHASE_SAFE_RADIUS := 450.0
const CARRY_DRAIN_PER_SEC := 7.5
const FLEE_SPEED_MULT := 1.35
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
const KING_DANGER_RADIUS := 200.0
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
const NEEDS_COMMIT_OVERRIDES := ["attack", "attack_lair", "seek_ally"]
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
var action_history: Dictionary = {}
var talents: Array[String] = []
var talent_branch: String = ""
var armor_bonus: int = 0

# --- Развитие по склонностям (эволюция пеонов и ветки специализации) ---
const EVOLUTION_LEVEL_MIN := 2
const EVOLUTION_POTENTIAL_MIN := 0.70
const EVOLUTION_PROFILE_MIN := 3.0
const EVOLUTION_PROFILE_MIN_BY_CLASS := {"drummer": 2.0}
const SPECIALIZATION_LEVEL := 4
const EVOLUTION_TARGETS := ["warrior", "archer", "carrier", "gatherer", "drummer"]
# P0-баланс: переноска больше не даёт двойной бонус (склонность + опыт) так быстро.
const CARRY_APTITUDE_PER_SEC := 0.25
const CARRY_ATTACH_APTITUDE := 0.75
const CARRY_EXP_PER_SEC := 0.20
const PEON_START_STONES := 4
# P0-баланс: ближний бой и стрельба из лука — 1.0 за удар и +1.0 за добивание.
# Бросок подобранного камня — вспомогательное оружие пеона (мягкий прирост ranged: 0.35 + 0.35 за добивание),
# иначе лавина бросков делает почти всех пеонов лучниками и вытесняет воинов/носильщиков/барабанщиков.
const MELEE_HIT_APTITUDE := 1.0
const THROW_APTITUDE := 0.35
const THROW_KILL_APTITUDE := 0.35
const KILL_BONUS_APTITUDE := 1.0
# P1: поддержка барабанщика усиливает его ауру (до +30% на 300 очках поддержки).
const DRUMMER_SUPPORT_AURA_PER_POINT := 0.001
const DRUMMER_SUPPORT_AURA_MAX := 0.30
# П2: сопровождение короля в походе даёт пеонам склонность к поддержке и опыт — из них вырастают барабанщики.
# Темп подобран так, чтобы пеон, который в основном сопровождает, а не таскает/воюет, успевал стать барабанщиком.
const ESCORT_SUPPORT_PER_SEC := 0.65
const ESCORT_EXP_PER_SEC := 0.20
const DRUM_STIM_SUPPORT_PER_SEC := 0.20
const DRUM_AURA_LEARN_PER_SEC := 0.12
# П1: сбор камня/золота/флага даёт больше склонности, чтобы из пеонов вырастали собиратели.
const GATHER_STONE_APTITUDE := 2.5
const GATHER_GOLD_APTITUDE := 4.5
const GATHER_FLAG_APTITUDE := 4.0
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
var policy_action: String = ""
var policy_path: String = ""
var _last_logged_reason: String = ""
var _last_logged_score: float = 0.0
var _last_logged_target: String = ""
var _last_candidates_summary: String = ""
var _no_attack_log_cd: float = 0.0
var _stuck_check_t: float = 0.0
var _stuck_last_pos: Vector2 = Vector2.ZERO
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

func _refresh_visuals() -> void:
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
	queue_redraw()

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
	_apply_spec_effects()
	var hp_mult_t: float = spec_hp_mult
	var hp_flat: float = 0.0
	var dmg_mult_t: float = 1.0
	var speed_mult_t: float = spec_speed_mult
	armor_bonus = spec_armor_bonus
	if _has_talent("survivor_tough_skin"):
		hp_flat += 10.0
		armor_bonus += 1
	if _has_talent("siege_shield_wall"):
		hp_mult_t *= 1.15
		armor_bonus += 1
	if _has_talent("survivor_veteran"):
		hp_mult_t *= 1.15
		dmg_mult_t *= 1.15
	if _has_talent("scout_light_step"):
		speed_mult_t *= 1.15
	if _has_talent("scout_shadow"):
		speed_mult_t *= 1.20
	max_hp = int(round((base_max_hp + strength * 2 + (level - 1) * 4 + hp_flat) * hp_mult_t))
	attack_damage = int(round((base_damage + int(floor(strength * 0.8)) + (level - 1)) * dmg_mult_t))
	move_speed = (base_speed + agility * 1.8 + (level - 1) * 1.0) * speed_mult_t
	attack_cooldown = maxf(0.35, 0.9 - agility * 0.03 - (level - 1) * 0.02)
	attack_range = base_attack_range * spec_range_mult
	exp_to_next = 20 + (level - 1) * 15

func _has_talent(id: String) -> bool:
	return talents.has(id)

func _record_action_history(action: String) -> void:
	if action == "":
		return
	action_history[action] = int(action_history.get(action, 0)) + 1

func _add_aptitude(kind: String, amount: float = 1.0) -> void:
	if amount <= 0.0 or not aptitude.has(kind):
		return
	aptitude[kind] = float(aptitude[kind]) + amount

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

const DRUMMER_EVOLUTION_PARTY_CAP := 0.20

## Мягкий потолок доли барабанщиков в живом отряде (~20%, максимум 3): защищает от «пяти барабанщиков из одного сопровождения».
func _drummer_cap_available() -> bool:
	if world == null or not world.has_method("get_goblins"):
		return true
	var total: int = 0
	var drums: int = 0
	for o: Variant in world.get_goblins():
		if not is_instance_valid(o) or not ("goblin_type" in o):
			continue
		if ("alive" in o) and not bool(o.alive):
			continue
		total += 1
		if int(o.goblin_type) == int(GoblinType.DRUMMER):
			drums += 1
	var cap: int = mini(3, maxi(1, int(round(float(maxi(total, 1)) * DRUMMER_EVOLUTION_PARTY_CAP))))
	return drums < cap

func evolution_candidate() -> String:
	var cand: String = GoblinProgressionScript.evolution_candidate(int(goblin_type), is_leader, level, aptitude, class_potential(), int(GoblinType.PEON), EVOLUTION_LEVEL_MIN, EVOLUTION_TARGETS, EVOLUTION_POTENTIAL_MIN, EVOLUTION_PROFILE_MIN, POTENTIAL_APTITUDE, EVOLUTION_PROFILE_MIN_BY_CLASS)
	if cand == "drummer" and not _drummer_cap_available():
		# Слоты поддержки заняты — можно развиваться в следующий подходящий класс, а не висеть в ожидании барабанщика.
		var rest: Array = []
		for t: String in EVOLUTION_TARGETS:
			if t != "drummer":
				rest.append(t)
		return GoblinProgressionScript.evolution_candidate(int(goblin_type), is_leader, level, aptitude, class_potential(), int(GoblinType.PEON), EVOLUTION_LEVEL_MIN, rest, EVOLUTION_POTENTIAL_MIN, EVOLUTION_PROFILE_MIN, POTENTIAL_APTITUDE)
	return cand

func _is_safe_to_evolve() -> bool:
	if not alive:
		return false
	if state in [State.ATTACKING, State.FLEEING, State.HEALING, State.CARRYING]:
		return false
	if float(hp) / float(maxi(1, max_hp)) < 0.5:
		return false
	var e: Node2D = _find_nearest_enemy()
	if e != null and is_instance_valid(e) and global_position.distance_to(e.global_position) < 220.0:
		return false
	var near_camp: bool = false
	if world != null and world.has_method("get_camp"):
		var c: Variant = world.get_camp()
		if c != null and is_instance_valid(c) and ("active" in c) and bool(c.active):
			near_camp = global_position.distance_to((c as Node2D).global_position) <= 240.0
	if near_camp:
		return true
	if king != null and is_instance_valid(king):
		return global_position.distance_to(king.global_position) <= 220.0
	return false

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
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("goblin_evolved", {
			"name": goblin_name, "level": level, "from": _type_name_for_id(old_type),
			"to": target_key, "class_ru": _type_name_for_id(new_type),
			"strength": strength, "agility": agility, "str_growth": str_growth, "agi_growth": agi_growth,
			"potential": pot_now, "aptitude": aptitude.duplicate(true),
		})
	_log("EVOLVE %s -> %s lv=%d pot=%.2f str_growth=%d agi_growth=%d" % [_type_name_for_id(old_type), _type_name_for_id(new_type), level, pot_now, str_growth, agi_growth])
	if world != null and world.has_method("_show_note"):
		world._show_note("%s становится: %s!" % [goblin_name, _type_name_for_id(new_type)])
	if world != null and world.has_method("spawn_float_text"):
		world.spawn_float_text(global_position + Vector2(0, -34), "→ %s!" % _type_name_for_id(new_type), Color(1.0, 0.86, 0.3))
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
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("goblin_specialized", {"name": goblin_name, "type": _spec_key_for_type(goblin_type), "spec": pick, "spec_name": specialization_name_ru(), "level": level, "str_growth": str_growth, "agi_growth": agi_growth})
	_log("SPECIALIZE %s %s lv=%d str_growth=%d agi_growth=%d" % [_spec_key_for_type(goblin_type), pick, level, str_growth, agi_growth])
	if world != null and world.has_method("_show_note"):
		world._show_note("%s — новая ветка: %s!" % [goblin_name, specialization_name_ru()])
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
	if not alive:
		return false
	var next_index: int = talents.size()
	if next_index >= 3:
		return false
	if level < (next_index + 1) * 3:
		return false
	var branch: String = _pick_talent_branch()
	var list: Array = TALENT_BRANCHES[branch]["talents"]
	var t: Dictionary = list[next_index]
	var cost: int = int(t["cost"])
	if personal_gold < cost:
		return false
	personal_gold -= cost
	talent_branch = branch
	talents.append(str(t["id"]))
	if next_index >= 1 and world != null and world.has_method("inc_stat"):
		world.inc_stat("talent_tier_2_picked")
	var old_max: int = max_hp
	_recalc_stats()
	hp = mini(max_hp, hp + maxi(0, max_hp - old_max))
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("talent_picked")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("talent_picked", {"goblin": goblin_name, "branch": branch, "talent": str(t["id"]), "cost": cost, "level": level, "personal_gold": personal_gold})
	_log("TALENT %s branch=%s cost=%d wallet=%d" % [str(t["id"]), branch, cost, personal_gold])
	return true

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
		"personal_gold": personal_gold,
		"stones": stones,
		"action_history": action_history.duplicate(true),
		"specialization": specialization,
		"str_growth": str_growth,
		"agi_growth": agi_growth,
		"aptitude": aptitude.duplicate(true),
		"base_attack_range": base_attack_range,
		"is_leader": is_leader,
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
	is_leader = bool(snap.get("is_leader", false))
	_recalc_stats()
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
	return ", ".join(out)

func gain_exp(amount: int) -> void:
	exp_points += amount
	while exp_points >= exp_to_next:
		exp_points -= exp_to_next
		level_up()

func receive_bounty_reward(gold_amount: int, exp_amount: int, _kind: String = "") -> void:
	var g_amt: int = maxi(0, gold_amount)
	var e_amt: int = maxi(0, exp_amount)
	if _has_talent("scout_keen_eye") and _kind == "explore":
		g_amt = int(ceil(float(g_amt) * 1.25))
		e_amt = int(ceil(float(e_amt) * 1.25))
	personal_gold += g_amt
	if e_amt > 0:
		gain_exp(e_amt)
	_maybe_pick_talent()
	_log("REWARD kind=%s +%dg +%dexp wallet=%d" % [_kind, g_amt, e_amt, personal_gold])

func level_up() -> void:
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
	_maybe_pick_talent()

func _process(delta: float) -> void:
	if not alive:
		if _death_anim_active:
			_death_anim_t += delta
			_bob_t += delta
			queue_redraw()
			if _death_anim_t >= _ai_death_time():
				_death_anim_active = false
				queue_free()
		return
	if world != null and world.has_method("is_sim_active") and not world.is_sim_active():
		return
	_bob_t += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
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
	_act(delta)
	if _warrior_ai_ready:
		_update_warrior_ai_anim(delta)
	queue_redraw()

func _count_allies_in_radius(radius: float) -> int:
	if world == null or not world.has_method("get_goblins"):
		return 0
	var n: int = 0
	for g: Variant in world.get_goblins():
		if not is_instance_valid(g) or g == self:
			continue
		if "alive" in g and not g.alive:
			continue
		if global_position.distance_to((g as Node2D).global_position) <= radius:
			n += 1
	return n

func _update_drives(delta: float) -> void:
	var hp_ratio: float = float(hp) / float(maxi(1, max_hp))
	var motiv_norm: float = clampf(carry_motivation / 100.0, 0.0, 1.0)
	var enemy_d: float = 9999.0
	var ne: Node2D = _find_nearest_enemy()
	if ne != null and is_instance_valid(ne):
		enemy_d = global_position.distance_to(ne.global_position)
	var danger_prox: float = clampf(1.0 - enemy_d / 300.0, 0.0, 1.0)
	var king_d: float = 9999.0
	if king != null and is_instance_valid(king):
		king_d = global_position.distance_to(king.global_position)
	var king_threat: float = 1.0 if _king_in_danger() else 0.0
	var base_greed: float = 0.3
	if personality == "greedy":
		base_greed = 0.7
	elif personality == "brave":
		base_greed = 0.2
	var loyalty: float = 0.4 + king_threat * 0.4 + (1.0 - clampf(king_d / 500.0, 0.0, 1.0)) * 0.2
	if personality == "coward":
		loyalty *= 0.8
	var brav: float = _bravado()
	if personality == "brave":
		brav = clampf(brav + 0.2, 0.0, 1.0)
	if state == State.HEALING:
		_time_since_rest = 0.0
	else:
		_time_since_rest = clampf(_time_since_rest + delta, 0.0, 240.0)
	drives["hunger"] = clampf(1.0 - motiv_norm, 0.0, 1.0)
	drives["safety"] = clampf((1.0 - hp_ratio) * 0.5 + danger_prox * 0.3 + (1.0 - _morale) * 0.2, 0.0, 1.0)
	drives["greed"] = clampf(base_greed + float(personal_gold) / 100.0 * 0.2, 0.0, 1.0)
	king_loyalty_boost_timer = maxf(0.0, king_loyalty_boost_timer - delta)
	var loyalty_bonus: float = 0.2 if king_loyalty_boost_timer > 0.0 else 0.0
	drives["loyalty"] = clampf(loyalty + loyalty_bonus, 0.0, 1.0)
	drives["pack"] = clampf(float(_count_allies_in_radius(PACK_FORM_RADIUS)) / 4.0, 0.0, 1.0)
	drives["bravado"] = clampf(brav, 0.0, 1.0)
	drives["fatigue"] = clampf(_time_since_rest / 120.0, 0.0, 1.0)
	drives["fear"] = clampf((1.0 - _morale) * 0.5 + clampf(_burst_damage / float(maxi(1, max_hp)), 0.0, 1.0) * 0.3 + danger_prox * 0.2 + (0.25 if villager_shout_timer > 0.0 else 0.0), 0.0, 1.0)

func _pick_assigned_warrior() -> void:
	_assigned_warrior = null
	if world == null or not world.has_method("get_goblins"):
		return
	var best: Node = null
	var best_score: float = -9999.0
	for g: Variant in world.get_goblins():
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
	if world == null or not world.has_method("get_goblins"):
		return
	var best: Node = null
	var best_score: float = -9999.0
	for g: Variant in world.get_goblins():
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
			if world != null and world.has_method("spawn_drum_call"):
				world.spawn_drum_call(global_position, self)
				_add_aptitude("support", 2.0)
	if goblin_type != GoblinType.ARCHER and goblin_type != GoblinType.DRUMMER:
		_pack_leader_timer -= delta
		if _pack_leader_timer <= 0.0 or _pack_leader == null or not is_instance_valid(_pack_leader) or _unreachable_stimuli.has(int(_pack_leader.get_instance_id())):
			_pack_leader_timer = PACK_LEADER_CHOSEN_TIME
			_pick_pack_leader()

func _find_nearest_ally(max_dist: float = 260.0) -> Node2D:
	if world == null or not world.has_method("get_goblins"):
		return null
	var best: Node2D = null
	var best_d: float = max_dist
	for g: Variant in world.get_goblins():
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
		if _has_talent("survivor_fast_regen"):
			heal_amt *= 1.5
		hp = mini(max_hp, hp + int(ceil(heal_amt)))

func _update_healing(delta: float) -> void:
	if state == State.HEALING:
		_heal_timer -= delta
		if _heal_timer <= 0.0:
			_heal_timer = 1.0
			if _is_escape_complete():
				hp = mini(max_hp, hp + maxi(1, int(ceil(max_hp * 0.06))))
				gain_exp(1) # small exp for recovering/practicing survival
			if float(hp) / float(maxi(1, max_hp)) >= HEAL_EXIT_HP and (_is_escape_complete() or not _has_enemy_within_threat_margin()):
				_log("HEAL_DONE hp=%d/%d" % [hp, max_hp])
				state = State.WANDER
				_engage_lock_cd = ENGAGE_LOCK_TIME
				_flee_exit_cooldown = 8.0
				_pick_wander_target(true)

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
	var motiv_recover_mult: float = 1.25 if _has_talent("carrier_broad_shoulders") else 1.0
	if drum_inf > 0.01:
		carry_motivation += drum_inf * delta * 18.0 * motiv_recover_mult
	if goblin_type == GoblinType.PEON and drum_inf > 0.15:
		# Слушая барабан (в т.ч. барабанный зов), пеон учится ритму и поддержке отряда.
		_add_aptitude("support", delta * DRUM_STIM_SUPPORT_PER_SEC * drum_inf)
	# Drains only when actually moving the stretcher (full crew carrying).
	if state == State.CARRYING and king != null and is_instance_valid(king) and king.can_move():
		var drain_mult: float = 1.0
		if world != null and world.has_method("get_carry_drain_multiplier"):
			drain_mult = world.get_carry_drain_multiplier()
		if _has_talent("carrier_tireless"):
			drain_mult *= 0.70
		carry_motivation -= delta * CARRY_DRAIN_PER_SEC * drain_mult
		_add_aptitude("carry", delta * CARRY_APTITUDE_PER_SEC)
		# Переноска носилок — тоже труд и опыт, но срезана вдвое, чтобы не была единственным путём роста.
		_carry_exp_acc += delta * CARRY_EXP_PER_SEC
		if _carry_exp_acc >= 1.0:
			var ex_gain: int = int(floor(_carry_exp_acc))
			_carry_exp_acc -= float(ex_gain)
			gain_exp(ex_gain)
	carry_motivation = clampf(carry_motivation, 0.0, 100.0)
	if state == State.CARRYING and _has_talent("carrier_iron_grip"):
		carry_motivation = maxf(carry_motivation, 10.0)

func _food_gain_for(food_node: Variant) -> float:
	# Вариант A: аппетит растёт с уровнем; «Сытная похлёбка» умножает базовую сытость до деления.
	var base: float = MeatDropsScript.food_base_nutrition(food_node)
	var upgrade_mult: float = 1.0
	if world != null and world.has_method("get_food_upgrade_multiplier"):
		upgrade_mult = float(world.get_food_upgrade_multiplier())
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
	if world != null and world.has_method("on_food_eaten"):
		world.on_food_eaten(self, kind, base_nutrition, gain, source_type)
	elif world != null and world.has_method("inc_stat"):
		world.inc_stat("food_eaten")
	_log("EAT_FOOD kind=%s base=%.0f gain=%.1f lv=%d appet=%.2f motiv=%.0f" % [kind, base_nutrition, gain, level, MeatDropsScript.appetite_mult(level), carry_motivation])
	if kind == "meat" and world != null and world.has_method("spawn_float_text") and world is Node and (world as Node).is_inside_tree():
		world.spawn_float_text(pos + Vector2(0, -20), "+%d мотивации (мясо)" % int(round(gain)), Color(1.0, 0.62, 0.48))
	return gain

func _maybe_eat_food() -> void:
	# Автопоедание при низкой мотивации: сытость считается с аппетитом уровня (вариант A).
	if carry_motivation >= 90.0:
		return
	if state in [State.FLEEING, State.HEALING]:
		return
	if world == null or not world.has_method("get_stimuli"):
		return
	for s: Variant in world.get_stimuli("food"):
		if not is_instance_valid(s):
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d < 26.0:
			if "taken" in s and s.taken:
				continue
			consume_food_node(s)
			break

func _policy_tree_active() -> bool:
	return world != null and ("policy_tree_enabled" in world) and bool(world.policy_tree_enabled)

func _is_needs_commit_action(action: String) -> bool:
	return brain.is_needs_commit_action(action)

func _policy_bonus_for(action: String, base: float = 0.25, max_bonus: float = POLICY_BONUS_MAX) -> float:
	return brain.policy_bonus_for(action, base, max_bonus)

func _pick_action_with_hysteresis(candidates: Array, raw_best_action: String, raw_best_score: float) -> Dictionary:
	return brain.pick_action_with_hysteresis(candidates, raw_best_action, raw_best_score)

func _pack_follow_needed() -> bool:
	if _pack_leader == null or not is_instance_valid(_pack_leader) or not _free_for_self() \
			or float(drives.get("pack", 0.0)) <= 0.3 or _unreachable_stimuli.has(int(_pack_leader.get_instance_id())):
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
	if world.has_method("inc_stat"):
		world.inc_stat("king_defended")
	if world.has_method("record_world_event"):
		world.record_world_event("king_defended", {
			"by": goblin_name, "by_id": str(get_instance_id()), "mode": mode,
			"enemy": _entity_name(enemy), "x": global_position.x, "y": global_position.y,
		})

func _decide() -> void:
	if king == null or map == null:
		return
	if state == State.FLEEING:
		return
	if state == State.HEALING:
		# only exit healing when safe and recovered enough
		if float(hp) / float(maxi(1, max_hp)) >= HEAL_EXIT_HP and (_is_escape_complete() or not _has_enemy_within_threat_margin()):
			state = State.WANDER
			_flee_exit_cooldown = 8.0
			_pick_wander_target(true)
		return
	if _should_flee():
		_start_flee()
		return
	# SAFETY: если гоблин несёт носилки и HP просел ниже 30% — сначала бросаем носилки, потом бежим.
	if state == State.CARRYING and float(hp) / float(maxi(1, max_hp)) < 0.30:
		_start_flee()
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

	var policy_pref: String = ""
	var policy_path_local: String = ""
	var policy_result: Dictionary = {}
	var policy_trace: Array = []
	_decide_policy_action = ""
	_decide_policy_confidence = 0.0
	if _policy_tree_active():
		var pt: Dictionary = PolicyTree.evaluate(self)
		policy_result = pt
		policy_pref = str(pt.get("action", ""))
		policy_path_local = str(pt.get("path", ""))
		policy_trace = pt.get("trace", [])
		_decide_policy_action = policy_pref
		_decide_policy_confidence = float(pt.get("confidence", 0.0))
		policy_action = policy_pref
		policy_path = policy_path_local
		if policy_pref == "flee" and state != State.FLEEING:
			_start_flee()
			return
	else:
		policy_action = ""
		policy_path = ""

	if state == State.CARRYING:
		_current_choice = "carry"
		_needs_commit_action = ""
		_needs_commit_cd = 0.0
		_record_action_history("carry")
		if not is_instance_valid(king):
			_detach_from_king()
			return
		# If no destination designated, don't hold stretcher
		if not ("has_target" in king and king.has_target):
			_log("DETACH reason=no_target")
			_record_decision("detach", "no_target", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_end"})
			_detach_from_king()
			return
		# King under attack / in danger => drop stretcher and defend (group-aware)
		if _king_in_danger():
			var def_target: Node2D = _find_enemy_near_king()
			if def_target != null:
				var plan_def: Dictionary = _best_attack_plan(true)
				if plan_def.has("target") and plan_def["target"] != null and not plan_def.get("rejected", false):
					_log("DETACH reason=defend_king")
					_record_decision("detach", "defend_king", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_interrupt"})
					_detach_from_king()
					_attack_target = plan_def["target"]
					_attack_commit_cd = ATTACK_COMMIT_TIME
					_current_choice = "attack"
					state = State.ATTACKING
					_note_king_defended(_attack_target, "drop_carry")
					return
		# Meter empty => leave stretcher and go do own business.
		if carry_motivation <= 0.0:
			_log("DETACH reason=no_motivation")
			_record_decision("detach", "no_motivation", 0.0, king, {"motivation": carry_motivation, "state_before": "CARRYING", "chain": "carry_drop"})
			_detach_from_king()
		return

	# Defend king when attacked or enemies are close to him (not carrying)
	if _king_in_danger():
		var def_target2: Node2D = _find_enemy_near_king()
		if def_target2 != null:
			var plan_def2: Dictionary = _best_attack_plan(true)
			if plan_def2.has("target") and plan_def2["target"] != null and not plan_def2.get("rejected", false):
				var was_king_defending: bool = state == State.ATTACKING and _current_choice == "attack"
				_attack_target = plan_def2["target"]
				_attack_commit_cd = ATTACK_COMMIT_TIME
				_current_choice = "attack"
				state = State.ATTACKING
				if not was_king_defending:
					_note_king_defended(_attack_target, "guard_king")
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
			_start_flee()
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
		if _last_logged_action != "escort":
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
		if state != State.GUARDING or path.is_empty():
			_start_escort_king()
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
				_start_flee()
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
	if candidates.is_empty():
		candidates.append({"action":"wander","score":GoblinBrainScript.WANDER_BASE_SCORE,"reason":"default"})
		best_score = GoblinBrainScript.WANDER_BASE_SCORE
		best_action = "wander"

	# --- Fight nearby enemy (group-aware) ---
	var plan: Dictionary = {}
	if _engage_lock_cd <= 0.0:
		plan = _best_attack_plan(false)
		if plan.has("target") and plan["target"] != null and not plan.get("rejected", false):
			var es: float = float(plan["score"])
			# If this enemy has an open bounty, make it more tempting; bravado boosts showoff kills
			var bounty_bonus: float = _bounty_bonus_for_target(plan["target"])
			es += bounty_bonus
			if bounty_bonus > 0.0:
				es += 0.15 * _bravado()
			# high-level goblins may pick a bit more dangerous public fights
			if _bravado() > 0.3 and bounty_bonus > 0.0 and float(hp) / float(maxi(1,max_hp)) >= 0.7:
				es += 0.08 * _bravado()
			# Ролевой вес: воины охотнее идут в бой, а не в переноску/сбор
			if goblin_type == GoblinType.WARRIOR:
				es *= 1.4
			es += float(drives.get("bravado", 0.0)) * 0.15 + float(drives.get("pack", 0.0)) * 0.10 + float(drives.get("loyalty", 0.0)) * 0.10
			es += _policy_bonus_for("attack", 0.25, POLICY_BONUS_MAX)
			candidates.append({"action":"attack","score":es,"reason":"attack_plan","ratio":float(plan.get("ratio",0.0)),"required":float(plan.get("required",0.0)),"target":plan["target"]})
			if es > best_score:
				best_score = es
				best_action = "attack"
				_attack_target = plan["target"]
		elif plan.has("target") and plan.get("rejected", false):
			candidates.append({"action":"attack_rejected","score":float(plan.get("ratio",0.0)),"reason":"too_risky_ratio","ratio":float(plan.get("ratio",0.0)),"required":float(plan.get("required",0.0))})
		else:
			_no_attack_log_cd = maxf(0.0, _no_attack_log_cd - 0.3)
			if _no_attack_log_cd <= 0.0:
				var ne: Node2D = _find_nearest_enemy()
				if ne != null and global_position.distance_to(ne.global_position) < 260.0:
					_no_attack_log_cd = 3.0
					# compute diagnostic reason
					var reason := "plan_rejected"
					var ratio_v := 0.0
					var req_v := 0.0
					var allies_v := 0
					var enemy_power_v := 0.0
					if plan.has("ratio"):
						ratio_v = float(plan.get("ratio", 0.0))
						req_v = float(plan.get("required", 0.0))
						allies_v = int(plan.get("allies", 0))
						enemy_power_v = float(plan.get("enemy_power", 0.0))
						if ratio_v < req_v:
							reason = "too_risky_ratio"
					_log("NO_ATTACK nearby=%s d=%.0f hp=%d/%d motiv=%.0f ratio=%.2f req=%.2f allies=%d" % [str(ne.name), global_position.distance_to(ne.global_position), hp, max_hp, carry_motivation, ratio_v, req_v, allies_v])
					_stat("no_attack")
					_record_decision("no_attack", reason, ratio_v, ne, {"dist": global_position.distance_to(ne.global_position), "hp": hp, "hp_max": max_hp, "motivation": carry_motivation, "ratio": ratio_v, "required": req_v, "allies": allies_v, "enemy_power": enemy_power_v})

	# --- Штурм логова (только если игрок назначил награду за логово) ---
	# Под атакой гоблин не ломает то, что не причиняет вреда, а отвечает угрозе.
	var best_lair_plan: Dictionary = {}
	var under_attack: bool = _under_attack_now()
	if world != null and world.has_method("get_lairs") and _engage_lock_cd <= 0.0 and not under_attack:
		best_lair_plan = _best_lair_attack_plan()
		if best_lair_plan.has("target") and best_lair_plan["target"] != null and not best_lair_plan.get("rejected", false):
			var ls: float = float(best_lair_plan["score"]) + _bounty_bonus_for_target(best_lair_plan["target"])
			ls += float(drives.get("greed", 0.0)) * 0.10 + float(drives.get("bravado", 0.0)) * 0.10
			ls += _policy_bonus_for("attack_lair", 0.25, POLICY_BONUS_MAX)
			candidates.append({"action":"attack_lair","score":ls,"reason":"lair_bounty","ratio":float(best_lair_plan.get("ratio",0.0)),"required":float(best_lair_plan.get("required",0.0)),"target":best_lair_plan["target"]})
			if ls > best_score:
				best_score = ls
				best_action = "attack_lair"
				_attack_target = best_lair_plan["target"]
		elif best_lair_plan.get("rejected", false):
			candidates.append({"action":"attack_lair_rejected","score":float(best_lair_plan.get("ratio",0.0)),"reason":"too_risky_ratio","ratio":float(best_lair_plan.get("ratio",0.0)),"required":float(best_lair_plan.get("required",0.0))})
	elif under_attack and world != null and world.has_method("get_lairs") and _has_lair_bounty():
		candidates.append({"action":"attack_lair_rejected","score":0.0,"reason":"under_attack","ratio":0.0,"required":0.0})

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

	# Idle autonomy: roam/explore when free
	if best_action == "wander" and _free_for_self():
		if _roam_timer <= 0.0 and _roam_cd <= 0.0:
			var roam_leash: float = _personal_leash()
			var roam_home: Vector2 = _home_pos()
			var roam_dist: float = global_position.distance_to(roam_home)
			var roam_dist_factor: float = clampf(roam_dist / maxf(100.0, roam_leash), 0.0, 2.0)
			var base_p_roam: float = 0.05 + 0.15 * _ambition()
			if roam_dist > roam_leash:
				base_p_roam *= 0.1
			var p_roam: float = clampf(base_p_roam * (1.0 + roam_dist_factor * 0.3), 0.0, 0.50)
			if randf() < p_roam:
				_begin_roam()
		# if roaming, keep wandering around anchor
		if _roam_timer > 0.0:
			best_action = "wander"

	# Decision log (throttled by change)
	if best_action != _last_logged_action:
		var prev := _last_logged_action
		if best_action == "follow_pack":
			_stat("pack_formed")
		elif best_action == "seek_ally":
			_stat("archer_joined_ally")
		elif best_action == "follow_warrior":
			_stat("drum_followed_warrior")
			_drum_call_timer = 20.0
		_last_logged_action = best_action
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

	_record_action_history(best_action)
	match best_action:
		"carry":
			_cancel_roam()
			_start_carry()
		"stone":
			_cancel_roam()
			_clear_intents()
			if _gather_target != null and is_instance_valid(_gather_target):
				_go_to(_gather_target.global_position)
				state = State.GATHERING
		"eat_food":
			_cancel_roam()
			_clear_intents()
			if _gather_target != null and is_instance_valid(_gather_target):
				_go_to(_gather_target.global_position)
				state = State.MOVE_TO_TARGET
				set_meta("want_eat", true)
		"gold":
			_clear_intents()
			if _gather_target != null and is_instance_valid(_gather_target):
				# Не пересобираем AStar-маршрут на каждом тике, если уже идём к этой же куче.
				var keep_gold_path: bool = state == State.GATHERING and not path.is_empty() \
					and target_pos.distance_to(_gather_target.global_position) < 10.0
				if not keep_gold_path:
					_go_to(_gather_target.global_position)
				state = State.GATHERING
		"rally":
			_cancel_roam()
			_clear_intents()
			if _gather_target != null and is_instance_valid(_gather_target):
				_go_to(_gather_target.global_position)
				state = State.MOVE_TO_TARGET
		"explore":
			_clear_intents()
			if _gather_target != null and is_instance_valid(_gather_target):
				_go_to(_gather_target.global_position)
				state = State.GATHERING
		"raid_village":
			if raid_village != null and is_instance_valid(raid_village) and not raid_target.is_empty():
				_start_loot(raid_village, raid_target)
		"collect_flag":
			_cancel_roam()
			var flag_target_node: Node2D = _gather_target as Node2D if is_instance_valid(_gather_target) and _gather_target is Node2D else null
			_start_collect_flag(flag_target_node)
		"seek_ally", "follow_warrior", "follow_pack":
			_cancel_roam()
			_clear_intents()
			if _gather_target != null and is_instance_valid(_gather_target):
				_go_to((_gather_target as Node2D).global_position)
				state = State.MOVE_TO_TARGET
		"attack":
			_cancel_roam()
			_clear_intents()
			state = State.ATTACKING
			_attack_commit_cd = ATTACK_COMMIT_TIME
			if _attack_target != null and is_instance_valid(_attack_target):
				var ratio_v: float = float(plan.get("ratio", 0.0))
				var req_v: float = float(plan.get("required", 0.0))
				_log("ATTACK target=%s ratio=%.2f req=%.2f hp=%d/%d motiv=%.0f" % [str(_attack_target.name), ratio_v, req_v, hp, max_hp, carry_motivation])
				_stat("attack_started")
		"attack_lair":
			_cancel_roam()
			_clear_intents()
			state = State.ATTACKING
			_attack_commit_cd = ATTACK_COMMIT_TIME
			if _attack_target != null and is_instance_valid(_attack_target):
				_log("ATTACK_LAIR target=%s ratio=%.2f req=%.2f hp=%d/%d" % [str(_attack_target.name), float(best_lair_plan.get("ratio", 0.0)), float(best_lair_plan.get("required", 0.0)), hp, max_hp])
				_stat("attack_lair_started")
		"wander":
			_clear_intents()
			if state != State.WANDER:
				state = State.WANDER
				_pick_wander_target()
			elif path.is_empty() or _arrived_at_target():
				_pick_wander_target()
		_:
			_clear_intents()
			if state != State.WANDER and state != State.MOVE_TO_TARGET and state != State.GUARDING:
				state = State.WANDER
				_pick_wander_target()
			elif state == State.WANDER and (path.is_empty() or _arrived_at_target()):
				_pick_wander_target()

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
	if world == null or not world.has_method("get_goblins"):
		return
	var aura_radius: float = DRUMMER_AURA_RADIUS * spec_aura_radius_mult
	# П1: накопленная поддержка усиливает ауру (до +30%).
	var support_mult: float = 1.0 + drummer_support_aura_bonus()
	var affected: int = 0
	for g: Variant in world.get_goblins():
		if not is_instance_valid(g): continue
		if g == self: continue
		var d: float = global_position.distance_to((g as Node2D).global_position)
		if d < aura_radius:
			affected += 1
			var t: float = 1.0 - clampf(d / aura_radius, 0.0, 1.0)
			var mult: float = (DRUMMER_AURA_OWN_WARRIOR_MULT if (g == _assigned_warrior) else 1.0) * spec_aura_power_mult * support_mult
			if "carry_motivation" in g:
				g.carry_motivation = clampf(g.carry_motivation + delta * 10.0 * t * mult, 0.0, 100.0)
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
	if world == null or not world.has_method("get_stimuli"):
		return 0.0
	var best: float = 0.0
	for s: Variant in world.get_stimuli(kind):
		if not is_instance_valid(s):
			continue
		var d: float = global_position.distance_to(s.global_position)
		var r: float = s.radius if "radius" in s else 180.0
		var pval: float = s.power if "power" in s else 1.0
		if kind == "drum" and world != null and world.has_method("get_drum_radius_bonus"):
			r *= world.get_drum_radius_bonus()
			pval *= world.get_drum_power_bonus()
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

func _start_carry() -> void:
	if king == null:
		return
	if not ("has_target" in king and king.has_target):
		return
	_cancel_roam()
	_clear_intents()
	var slot: int = king.get_free_slot()
	if slot == -1:
		return
	var handle_pos: Vector2 = king.get_handle_world_positions()[slot]
	if _path_fail_cd > 0.0 and handle_pos.distance_to(_last_failed_pos) < 24.0:
		return
	_go_to(handle_pos)
	state = State.MOVE_TO_TARGET
	set_meta("want_carry", true)

func _start_flee() -> void:
	if not alive or hp <= 0:
		return
	if _flee_exit_cooldown > 0.0 and world != null and world.has_method("inc_stat"):
		world.inc_stat("flee_reenter_count")
	_needs_commit_action = ""
	_needs_commit_cd = 0.0
	_current_choice = "flee"
	_record_action_history("flee")
	_cancel_roam()
	_clear_intents()
	_detach_from_king()
	state = State.FLEEING
	_log("FLEE hp=%d/%d morale=%.2f burst=%.1f" % [hp, max_hp, _morale, _burst_damage])
	_stat("flee_started")
	_record_decision("flee", "low_hp_or_burst_or_morale", 0.0, null, {"morale": _morale, "burst": _burst_damage, "hp": hp, "hp_max": max_hp})
	_attack_target = null
	_flee_replan_needed = true
	_flee_replan_cd = 0.0
	_burst_damage = 0.0
	_think_timer = 0.5
	# pick immediate flee point
	var p: Vector2 = _pick_flee_point()
	_go_to(p)

func _king_in_danger() -> bool:
	if king == null or not is_instance_valid(king):
		return false
	if "under_attack_timer" in king and float(king.under_attack_timer) > 0.0:
		return true
	var e: Node2D = _find_enemy_near_king()
	if e != null and is_instance_valid(e):
		return king.global_position.distance_to(e.global_position) <= KING_DANGER_RADIUS
	return false

func _royal_banner_mult() -> float:
	if king == null or not is_instance_valid(king):
		return 1.0
	if world == null or not world.has_method("has_king_upgrade"):
		return 1.0
	if not bool(world.has_king_upgrade("royal_banner")):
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
	return ESCORT_OFFSETS[int(get_instance_id()) % ESCORT_OFFSETS.size()]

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
	if path.is_empty() or target_pos.distance_to(target) > 28.0 or _arrived_at_target():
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
			# stand and heal; if danger comes back flee again (не чаще кулдауна и только при реальной угрозе)
			_flee_check_cd -= delta
			if _flee_check_cd <= 0.0:
				_flee_check_cd = 0.25
				if not _is_escape_complete() and _flee_exit_cooldown <= 0.0:
					var hp_r_act: float = float(hp) / float(maxi(1, max_hp))
					if _has_enemy_within_threat_margin() or hp_r_act < 0.50:
						_start_flee()
						return
			if float(hp) / float(maxi(1, max_hp)) >= HEAL_EXIT_HP and (_is_escape_complete() or not _has_enemy_within_threat_margin()):
				state = State.WANDER
				_flee_exit_cooldown = 8.0
				_pick_wander_target(true)

func _follow_carry_slot() -> void:
	if king == null or not is_instance_valid(king):
		_detach_from_king(); return
	if _carry_slot < 0 or _carry_slot >= king.slots.size() or king.slots[_carry_slot] != self:
		_detach_from_king(); return
	var handle_pos: Vector2 = king.get_handle_world_positions()[_carry_slot]
	global_position = global_position.lerp(handle_pos, 0.25)

func _log(msg: String) -> void:
	var prefix := "[Goblin:%s]" % goblin_name
	if world != null and world.has_method("log_event"):
		world.log_event(prefix + " " + msg)
	else:
		print(prefix + " " + msg)

func _stat(name: String, v: int = 1) -> void:
	if world != null and world.has_method("inc_stat"):
		world.inc_stat(name, v)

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
	if world == null or not world.has_method("record_decision"):
		return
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
		"prev_action": _last_logged_action,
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
	world.record_decision(d)

func _on_arrived() -> void:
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
	if get_meta("want_carry", false) and king != null:
		var slot: int = king.get_free_slot()
		if slot != -1 and global_position.distance_to(king.global_position) < 70.0:
			slot = king.request_attach(self)
			if slot != -1:
				_carry_slot = slot
				state = State.CARRYING
				_add_aptitude("carry", CARRY_ATTACH_APTITUDE)
				set_meta("want_carry", false)
				_log("CARRY attached slot=%d motiv=%.1f" % [slot, carry_motivation])
				_stat("carry_attached")
				_record_decision("carry_attach", "at_stretcher", carry_motivation, king, {"slot": slot, "king_target": str(king.target_position) if king != null else "", "chain":"carry_start"})
				if world != null and world.has_method("record_world_event"):
					world.record_world_event("carry_attach", {"by": goblin_name, "by_id": str(get_instance_id()), "slot": slot, "king_target": str(king.target_position) if king != null else ""})
				return
		set_meta("want_carry", false)

	# P0: пришли грабить деревню — начинаем потрошить амбар/грядку.
	if get_meta("want_loot", false):
		set_meta("want_loot", false)
		if _can_complete_raid_target():
			_loot_timer = LOOT_TIME
			_loot_shout_timer = 0.0
			state = State.LOOTING
			_stat("village_raid_started")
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
				var taken_ok_e := true
				if _gather_target.has_method("take"):
					taken_ok_e = _gather_target.take()
				else:
					_gather_target.queue_free()
				if taken_ok_e:
					receive_bounty_reward(rg, re, "explore")
					_add_aptitude("gather", GATHER_FLAG_APTITUDE)
					var main_node := get_parent()
					if main_node != null and main_node.has_method("spawn_float_text"):
						main_node.spawn_float_text(global_position + Vector2(0, -28), "+%d зол. +%d опыта" % [rg, re], Color(0.6,0.9,1.0))
					_log("CLAIM_EXPLORE +%d зол. +%d опыта" % [rg, re])
					_stat("reward_claimed")
					var stim_id := str(_gather_target.name) if _gather_target != null and is_instance_valid(_gather_target) else ""
					if world != null and world.has_method("record_world_event"):
						world.record_world_event("explore_claimed", {"by": goblin_name, "gold": rg, "exp": re, "stim_id": stim_id})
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
					if world != null and world.has_method("inc_stat"):
						world.inc_stat("gold_lure_taken")
					_record_decision("pickup_gold", "gold_lure_taken", 0.0, null, {"gold": 0, "lure": true, "stim_id": stim_id, "stim_uid": stim_uid})
					if world != null and world.has_method("record_world_event"):
						world.record_world_event("pickup_gold", {"by": goblin_name, "by_id": str(get_instance_id()), "stim_id": stim_id, "gold": 0, "lure": true})
				else:
					if specialization == "treasure_hunter":
						gold_amount = int(ceil(float(gold_amount) * spec_gold_mult))
					if world != null and world.has_method("add_gold"):
						world.add_gold(gold_amount)
					_add_aptitude("gather", GATHER_GOLD_APTITUDE)
					gain_exp(10 if _has_talent("scout_keen_eye") else 8)
					_stat("gold_picked")
					_record_decision("pickup_gold", "gold_taken", float(gold_amount), gold_target, {"gold": gold_amount, "stim_id": stim_id, "stim_uid": stim_uid})
					if world != null and world.has_method("record_world_event"):
						world.record_world_event("pickup_gold", {"by": goblin_name, "by_id": str(get_instance_id()), "stim_id": stim_id, "gold": gold_amount, "lure": false})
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
	if _has_talent("warrior_hard_hit"):
		dmg *= 1.20
	if _has_talent("warrior_berserk") and float(hp) / float(maxi(1, max_hp)) < 0.40:
		dmg *= 1.30
	if _has_talent("warrior_crit") and randf() < 0.15:
		dmg *= 2.0
	if target != null and is_instance_valid(target) and not ("enemy_type" in target) and not _is_hostile_human_target(target):
		if _has_talent("siege_ram"):
			dmg *= 1.25
	return maxi(1, int(round(dmg)))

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
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("village_raid_failed", {"by": goblin_name, "village_id": int(v.village_id) if "village_id" in v else -1, "reason": "unreachable", "x": pos.x, "y": pos.y})
		_record_decision("loot_abort", "unreachable", 0.0, v, {"kind": str(target.get("kind", "")), "loot_index": int(target.get("index", 0))})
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
		_log("LOOT abort blocked=%s" % str(blocked))

func _village_by_id(vid: int) -> Node:
	if vid < 0 or world == null or not world.has_method("get_villages"):
		return null
	for v: Variant in world.get_villages():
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
	if world != null and world.has_method("get_goblins"):
		var counted: int = 0
		for g: Variant in world.get_goblins():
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
	if _raid_cooldown > 0.0 or world == null or not world.has_method("get_villages"):
		return out
	if _under_attack_now():
		return out
	if float(drives.get("fear", 0.0)) > 0.85:
		return out
	var mark: Node2D = _find_nearest_stimulus("village_raid")
	var marked_vid: int = int(mark.target_village) if mark != null and ("target_village" in mark) else -1
	var greed: float = float(drives.get("greed", 0.0))
	var best_score: float = 0.0
	for v: Variant in world.get_villages():
		if not is_instance_valid(v) or not v.has_method("lootable_targets"):
			continue
		if not v.has_loot():
			continue
		var target: Dictionary = _raid_target_for(v)
		if target.is_empty():
			continue
		var vid: int = int(v.village_id)
		var marked: bool = marked_vid >= 0 and vid == marked_vid
		var dist_v: float = global_position.distance_to((v as Node2D).global_position)
		var ratio: float = _raid_power_ratio(v)
		var score: float = 0.0
		var reason: String = ""
		var required: float = RAID_MIN_RATIO_MARKED
		if marked:
			if dist_v > RAID_MARKED_RADIUS or ratio < RAID_MIN_RATIO_MARKED:
				continue
			score = 1.05 + 0.15 * greed + 0.10 * _bravado() - 0.25 * float(drives.get("fear", 0.0)) + minf(0.20, ratio * 0.10)
			reason = "village_bounty"
		else:
			# Без метки деревню грабят только рядом и по явной жадности.
			if marked_vid >= 0:
				continue
			if dist_v > 280.0 or (personality != "greedy" and greed < 0.45):
				continue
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
			_log("LOOTED village=%s kind=%s treasury=%d personal=%d anger=%d" % [str(vid), str(res.get("kind", "")), int(res.get("treasury", 0)), int(res.get("personal", 0)), int(res.get("anger", 0))])
		_clear_intents()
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
				_attack_target.take_damage(throw_dmg, self)
				var throw_killed: bool = _is_target_dead(_attack_target)
				_add_aptitude("ranged", THROW_APTITUDE + (THROW_KILL_APTITUDE if throw_killed else 0.0))
				if not ("is_camp_vermin" in _attack_target and bool(_attack_target.is_camp_vermin)) and not _is_villager_target(_attack_target):
					gain_exp(1)
				_record_decision("attack_hit", "throw_hit", float(throw_dmg), _attack_target, {"kind":"stone","target_hp": int(_attack_target.hp) if ("hp" in _attack_target) else -1, "target_hp_max": int(_attack_target.max_hp) if ("max_hp" in _attack_target) else -1})
		return
	if d > attack_range:
		target_pos = _attack_target.global_position
		if path.is_empty() or path_index >= path.size():
			_recalc_path()
			if _attack_target == null or not is_instance_valid(_attack_target) or path.is_empty():
				_attack_target = null
				state = State.WANDER
				_pick_wander_target(true)
				return
			# Цель в недостижимой клетке (например, враг в стене): не зависаем в ATTACKING,
			# а помечаем цель недоступной и возвращаемся к обычным делам.
			var path_end: Vector2 = path[path.size() - 1]
			if path_end.distance_to((_attack_target as Node2D).global_position) > attack_range + 40.0:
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
				var melee_kind: String = "ranged" if attack_range > 60.0 else "melee"
				_add_aptitude(melee_kind, MELEE_HIT_APTITUDE + (KILL_BONUS_APTITUDE if melee_killed else 0.0))
				if not ("is_camp_vermin" in _attack_target and bool(_attack_target.is_camp_vermin)) and not _is_villager_target(_attack_target):
					gain_exp(1) # small exp for using attack skill
				_record_decision("attack_hit", "melee_hit", float(melee_dmg), _attack_target, {"kind":"melee","target_hp": int(_attack_target.hp) if ("hp" in _attack_target) else -1, "target_hp_max": int(_attack_target.max_hp) if ("max_hp" in _attack_target) else -1})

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
	var dmg_in: int = amount
	if _has_talent("scout_shadow") and state == State.FLEEING:
		dmg_in = int(ceil(float(dmg_in) * 0.80))
	var reduced: int = maxi(1, dmg_in - (armor + armor_bonus))
	hp -= reduced
	_combat_timer = 5.0
	if _attacker != null and is_instance_valid(_attacker) and _is_hostile_unit(_attacker):
		_last_attacker = _attacker
		_last_attacker_timer = 6.0
	if hp > 0 and _attacker != null and is_instance_valid(_attacker) and _is_hostile_human_target(_attacker):
		if _raid_village != null and (state == State.LOOTING or state == State.MOVE_TO_TARGET):
			_abort_loot(true)
	# статус от лесного паука / кабана
	if _attacker != null and is_instance_valid(_attacker) and ("enemy_type" in _attacker):
		var et := int(_attacker.enemy_type)
		if et == 4: # FOREST_SPIDER (паук)
			slow_timer = maxf(slow_timer, 2.0)
			slow_mult = 0.7
		if et == 3: # WILD_BOAR (кабан)
			slow_timer = maxf(slow_timer, 0.8)
			slow_mult = minf(slow_mult, 0.85)
	var main_node := get_parent()
	if main_node != null and main_node.has_method("spawn_damage_number"):
		main_node.spawn_damage_number(global_position + Vector2(0, -18), reduced, Color(1.0,0.5,0.3))
	if world != null and world.has_method("record_decision"):
		world.record_decision({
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
		alive = false
		_log("DEAD hp=%d" % hp)
		_record_decision("dead", "killed", 0.0, _attacker, {"by": str(_attacker.name) if _attacker != null and is_instance_valid(_attacker) else ""})
		_detach_from_king()
		if world != null and world.has_method("on_goblin_died"):
			world.on_goblin_died(self, _attacker)
		if _warrior_ai_ready and _warrior_ai_frames.has("death"):
			_warrior_anim = "death"
			_death_anim_t = 0.0
			_death_anim_active = true
			queue_redraw()
		else:
			queue_free()
		return
	_on_damage_taken(reduced)

func _detach_from_king() -> void:
	var was_carrying := (_carry_slot != -1 or state == State.CARRYING)
	if king != null and is_instance_valid(king):
		king.detach(self)
	_carry_slot = -1
	set_meta("want_carry", false)
	state = State.WANDER
	_pick_wander_target(true)
	if was_carrying:
		_log("DETACH carry_motivation=%.1f hp=%d/%d" % [carry_motivation, hp, max_hp])
		_stat("carry_detached")
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("carry_detach", {"by": goblin_name, "by_id": str(get_instance_id()), "motivation": carry_motivation, "hp": hp})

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
			if world != null and world.has_method("inc_stat"):
				world.inc_stat("return_to_king")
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
				path_index = 0
				if path.size() > 0 and global_position.distance_to(path[0]) < 4.0:
					path_index = 1
			else:
				_go_to(target)
			state = State.WANDER
			return
	if has_fallback:
		if map.has_method("get_path_world"):
			target_pos = fallback_target
			path = fallback_path
			path_index = 0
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
	if world != null and world.has_method("get_lairs"):
		for l: Variant in world.get_lairs():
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
	if world != null and world.has_method("get_lairs"):
		for l: Variant in world.get_lairs():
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
	var idx: int = int(abs(int(get_instance_id())) % 8)
	var ang: float = TAU * float(idx) / 8.0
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
	if flee_now:
		_start_flee()
	else:
		state = State.WANDER
		_pick_wander_target(true)
		_last_logged_action = ""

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
		_path_fail_streak += 1
		_path_fail_cd = 5.0 + minf(10.0, float(_path_fail_streak - 1) * 1.5)
		if _path_fail_streak >= 5:
			if _try_unstuck_teleport():
				_stat("path_fail_rescue")
			_path_fail_streak = 0
		var failed_id: int = -1
		if _gather_target != null and is_instance_valid(_gather_target) and (_gather_target as Node2D).global_position.distance_to(target_pos) < 16.0:
			failed_id = int(_gather_target.get_instance_id())
			_unreachable_stimuli[failed_id] = 5.0
			_gather_target = null
			if state in [State.GATHERING, State.MOVE_TO_TARGET, State.WANDER]:
				state = State.WANDER
				_pick_wander_target(true)
		elif _attack_target != null and is_instance_valid(_attack_target) and (_attack_target as Node2D).global_position.distance_to(target_pos) < 16.0:
			failed_id = int(_attack_target.get_instance_id())
			_unreachable_stimuli[failed_id] = 5.0
			_attack_target = null
			if state == State.ATTACKING:
				state = State.WANDER
				_pick_wander_target(true)
		_stat("path_fail")
		_log("NAV empty_path to=%s from=%s" % [str(target_pos), str(global_position)])
		_record_decision("path_fail", "empty_path", 0.0, null, {"to_x": target_pos.x, "to_y": target_pos.y, "from_x": global_position.x, "from_y": global_position.y, "failed_id": failed_id})
		return false
	_path_fail_streak = 0
	return true

func _try_unstuck_teleport() -> bool:
	var ally: Node2D = _find_nearest_ally(900.0)
	if ally == null and world != null and ("king" in world) and world.king != null and is_instance_valid(world.king):
		ally = world.king
	if ally == null:
		return false
	var ang: float = randf() * TAU
	var p: Vector2 = ally.global_position + Vector2(cos(ang), sin(ang)) * 60.0
	if map != null and map.has_method("world_to_grid"):
		var cell: Vector2i = map.world_to_grid(p)
		if not map.is_walkable(cell):
			cell = map.find_nearest_walkable(cell)
		if cell.x >= 0:
			p = map.grid_to_world(cell) + Vector2(float(map.tile_size) / 2.0, float(map.tile_size) / 2.0)
	global_position = p
	_stuck_accum_time = 0.0
	_stuck_score = 0.0
	_stuck_last_pos = global_position
	_stat("goblin_unstuck_teleport")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("goblin_unstuck", {"goblin": goblin_name, "to_x": p.x, "to_y": p.y, "ally": str(ally.name), "state": str(state)})
	_recalc_path()
	return true


func _move_along_path(delta: float) -> void:
	if path_index >= path.size():
		return
	var boost: float = 1.25 if speed_boost_timer > 0.0 else 1.0
	var biome_mult := 1.0
	if map != null and map.has_method("get_move_mult_at_world"):
		biome_mult = map.get_move_mult_at_world(global_position)
	var slow_m := slow_mult if slow_timer > 0.0 else 1.0
	var flee_m: float = FLEE_SPEED_MULT if state == State.FLEEING else 1.0
	var escort_m: float = KING_ESCORT_SPEED_MULT if state == State.GUARDING else 1.0
	var catchup_m: float = 1.0
	if global_position.distance_to(_home_pos()) > _personal_leash() * 1.5:
		catchup_m = 1.3
	var shout_m: float = VILLAGER_SHOUT_SPEED_MULT if villager_shout_timer > 0.0 else 1.0
	var banner_m: float = _royal_banner_mult()
	var step: float = move_speed * boost * biome_mult * slow_m * flee_m * escort_m * catchup_m * shout_m * banner_m * delta
	var res: Dictionary = NavigationScript.step_along_path(path, path_index, global_position, step, false)
	global_position = res.position
	path_index = int(res.path_index)
	var move_dir: Vector2 = res.dir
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
	if world == null or not world.has_method("get_stimuli"):
		return null
	var best: Node2D = null
	var best_d: float = 999999.0
	for s: Variant in world.get_stimuli(kind):
		if not is_instance_valid(s):
			continue
		if _unreachable_stimuli.has(int(s.get_instance_id())):
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d < best_d:
			best_d = d; best = s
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
	# В реальном мире берём общий кэш (без аллокации на каждый вызов); в заглушках тестов — старый путь.
	if world != null and world.has_method("get_hostile_targets_cached"):
		return world.get_hostile_targets_cached()
	var out: Array = []
	if world != null and world.has_method("get_enemies"):
		for e: Variant in world.get_enemies():
			if is_instance_valid(e) and (not ("alive" in e) or bool(e.alive)):
				out.append(e)
	if world != null and world.has_method("get_human_combatants"):
		for h: Variant in world.get_human_combatants():
			if is_instance_valid(h) and (not ("alive" in h) or bool(h.alive)):
				out.append(h)
	return out

func _find_enemy_near_king() -> Node2D:
	var best: Node2D = null
	var best_d: float = 999999.0
	var center: Vector2 = king.global_position if king != null else global_position
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e):
			continue
		var d: float = center.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = e
	# only react if reasonably close
	if best != null and best_d > 350.0:
		return null
	return best

func _find_nearest_enemy() -> Node2D:
	# В реальном мире кэшируем ближайшего врага в пределах 0.1 с игрового времени.
	# В заглушках без _world_time (юнит-тесты) всегда считаем заново — поведение как раньше.
	var use_cache: bool = world != null and ("_world_time" in world)
	var bucket: int = -1
	if use_cache:
		bucket = int(floor(float(world._world_time) * 10.0))
		if _nearest_enemy_cache_valid and bucket == _nearest_enemy_cache_bucket:
			if _nearest_enemy_cached != null and is_instance_valid(_nearest_enemy_cached) \
					and (not ("alive" in _nearest_enemy_cached) or bool(_nearest_enemy_cached.alive)):
				return _nearest_enemy_cached
			_nearest_enemy_cache_valid = false
	var best: Node2D = null
	var best_d: float = 999999.0
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e):
			continue
		var d: float = global_position.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d; best = e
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

func _update_morale(delta: float) -> void:
	var danger_near: bool = false
	for e: Variant in _hostile_targets():
		if not is_instance_valid(e): continue
		if global_position.distance_to((e as Node2D).global_position) < 300.0:
			danger_near = true
			break
	if not danger_near:
		_morale = minf(1.0, _morale + MORALE_RECOVER_PER_SEC * delta)
	else:
		_morale = clampf(_morale, 0.0, 1.0)

func _on_damage_taken(amount: int) -> void:
	_burst_damage += float(amount)
	_burst_timer = FLEE_BURST_WINDOW
	_morale = clampf(_morale - MORALE_HIT_LOSS, 0.0, 1.0)
	if hp <= 0:
		return
	if state == State.FLEEING:
		_flee_replan_needed = true
		return
	if _should_flee():
		_start_flee()

func _should_flee() -> bool:
	if hp <= 0:
		return false
	var hp_ratio: float = float(hp) / float(maxi(1, max_hp))
	var flee_hp := FLEE_HP_RATIO
	var morale_flee := MORALE_FLEE
	# Воины держат строй дольше: порог бегства ниже на 0.08
	if goblin_type == GoblinType.WARRIOR:
		flee_hp -= 0.08
	if personality == "brave":
		flee_hp -= 0.08
		morale_flee -= 0.08
	elif personality == "coward":
		flee_hp += 0.05
		morale_flee += 0.10
	if _has_talent("siege_unbreakable") and hp_ratio > 0.20 and state == State.ATTACKING and _attack_target != null and is_instance_valid(_attack_target) and not ("enemy_type" in _attack_target) and not _is_villager_target(_attack_target):
		return false
	if _flee_exit_cooldown > 0.0:
		# После выхода из побега/лечения не циклюем побег по HP; только реальный burst или паника.
		return _burst_damage >= float(max_hp) * FLEE_BURST_RATIO or _morale <= morale_flee
	# В опасности для короля гоблины держатся смелее: игнорируют мораль/бурст,
	# а бегут только при действительно низком HP.
	if _king_in_danger() and hp_ratio > 0.20:
		return hp_ratio < flee_hp * 0.7
	return hp_ratio < flee_hp or _burst_damage >= float(max_hp) * FLEE_BURST_RATIO or _morale <= morale_flee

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
			# prefer closer to king/safety and shorter run
			if king != null and is_instance_valid(king):
				score -= snapped.distance_to(king.global_position) * 0.02
			score -= snapped.distance_to(origin) * 0.01
			if min_clearance >= 0.0:
				score += 200.0
			if score > best_score:
				best_score = score
				best = snapped
				found = true
	if not found and king != null and is_instance_valid(king):
		return king.global_position
	return best

func _do_flee(delta: float) -> void:
	if _flee_replan_cd <= 0.0 and (_flee_replan_needed or _arrived_at_target()):
		_flee_replan_needed = false
		_flee_replan_cd = 0.25
		var p: Vector2 = _pick_flee_point()
		_go_to(p)
	_move_along_path(delta)
	if _is_escape_complete():
		state = State.HEALING
		_heal_timer = 0.5
		_flee_check_cd = 0.25
		_engage_lock_cd = ENGAGE_LOCK_TIME
		_burst_damage = 0.0
		_flee_exit_cooldown = 8.0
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
	if _has_talent("scout_light_step"):
		base += 80.0
	if _has_talent("scout_keen_eye"):
		base += 60.0
	if _has_talent("scout_shadow"):
		base += 100.0
	base += spec_leash_bonus
	return maxf(80.0, base)


func _home_pos() -> Vector2:
	# Дом — активная стоянка (если есть), иначе король.
	if world != null and world.has_method("get_camp"):
		var c: Variant = world.get_camp()
		if c != null and is_instance_valid(c) and ("active" in c) and bool(c.active):
			return (c as Node2D).global_position
	if king != null and is_instance_valid(king):
		return king.global_position
	return global_position


func _explore_eligible() -> float:
	# Кто вообще склонен идти к флагам разведки: следопыты, храбрые воины, опытные не-трусы.
	if goblin_type == GoblinType.WARRIOR and _bravado() > 0.2:
		return 0.3 + 0.3 * _bravado()
	if _has_talent("scout_light_step") or _has_talent("scout_keen_eye") or _has_talent("scout_shadow"):
		return 0.6 + 0.3 * _bravado()
	if level >= 2 and personality != "coward":
		return 0.25 + 0.25 * _bravado()
	return 0.0

func _bravado() -> float:
	var stat_bonus: float = float(maxi(0, strength + agility + armor - 7))
	return clampf(0.08 * float(level - 1) + 0.04 * stat_bonus, 0.0, 1.0)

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
	if state in [State.CARRYING, State.FLEEING, State.HEALING, State.ATTACKING, State.GUARDING]:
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
		if world != null and world.has_method("get_enemies"):
			for en: Variant in world.get_enemies():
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
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("roam_events")
		if best.distance_to(home) > leash:
			world.inc_stat("roam_beyond_leash")
	_log("ROAM start anchor=%s R=%.0f leash=%.0f ambition=%.2f bravado=%.2f" % [str(_roam_anchor), R, leash, _ambition(), _bravado()])
	return true

func _bounty_bonus_for_target(target: Node) -> float:
	return GoblinCombatPlannerScript.bounty_bonus_for_target(self, target)

func _has_lair_bounty(lair_id: int = -1) -> bool:
	return GoblinCombatPlannerScript.has_lair_bounty(self, lair_id)

func _best_lair_attack_plan() -> Dictionary:
	return GoblinCombatPlannerScript.best_lair_attack_plan(self)

func _best_attack_plan(defend_king: bool) -> Dictionary:
	return GoblinCombatPlannerScript.best_attack_plan(self, defend_king)

func _is_debug_draw() -> bool:
	if world != null and "debug_draw" in world:
		return bool(world.debug_draw)
	return false

func _draw() -> void:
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
	if details or is_leader:
		var font := ThemeDB.fallback_font
		var text := "%s · ур. %d" % [label, level] if details else ""
		if is_leader:
			text = "★ " + text
		var pos := Vector2(-40, -40 + bob)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, 3, Color("201904"))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color("ffe691"))
