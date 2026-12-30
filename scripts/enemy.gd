extends Node2D

class_name Enemy
const RunMetrics = preload("res://scripts/run_metrics.gd")

const SpriteStorage = preload("res://scripts/sprite_storage.gd")
const NavigationScript = preload("res://scripts/navigation.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

enum EnemyType { RAT, ARCHER, BRUTE, WILD_BOAR, FOREST_SPIDER, ROAD_RAIDER, FIELD_HARRIER, MUSHROOM_SPROUT, WANDERING_SCARECROW, BONE_SLIME, DROWNED_ONE, STRAW_GOLEM, SICKLE_BANDIT, SHADOW_ARCHER, MUD_ELEMENTAL, OGRE_FLAME, ROT_SAPLING, MOSS_TROLL, FALLEN_DRUID, FALLEN_KNIGHT, BONE_DRAGONKIN, GOLIATH_SNAIL, CROWNED_SPIDER, BOG_KRAKEN }
enum EnemyState { HOME_IDLE, WANDER_HOME, SLEEP, PATROL, GUARD, ALERT, CHASE, RETURN_HOME, ROAM, RETREAT }

@export var enemy_type: EnemyType = EnemyType.RAT
@export var move_speed: float = 55.0
@export var max_hp: int = 18
@export var attack_damage: int = 4
@export var attack_range: float = 18.0
@export var attack_cooldown: float = 1.0
@export var aggro_range: float = 220.0

# RPG stats
@export var strength: int = 2
@export var agility: int = 2
@export var armor: int = 0
@export var level: int = 1
@export var exp_reward: int = 10

var hp: int = 18
var map: Node = null
var king: Node = null
var _has_sim_gate := false
var world: Node = null:
	set(value):
		world = value
		_has_sim_gate = value != null and value.has_method("is_sim_active")

var path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var _nav_step: Dictionary = {"position": Vector2.ZERO, "path_index": 0, "moved": 0.0, "dir": Vector2.ZERO}
var _think_timer: float = 0.0
var _repath_timer: float = 0.0
var _path_fail_cd: float = 0.0
var _path_fail_streak: int = 0
const REPATH_INTERVAL := 0.75
const PATH_FAIL_BASE_CD := 0.75
const PATH_FAIL_MAX_CD := 6.0
var _attack_cd: float = 0.0
var _target: Node2D = null

# home/life
var state: EnemyState = EnemyState.HOME_IDLE
var home_pos: Vector2 = Vector2.ZERO
var home_radius: float = 120.0
var leash_radius: float = 260.0
var idle_timer: float = 0.0
var patrol_points: Array[Vector2] = []
var patrol_idx: int = 0
var last_seen_pos: Vector2 = Vector2.ZERO
var is_smart: bool = false
var search_timer: float = 0.0
var alive: bool = true

# --- Привязка к логову, вылазки и собственная прокачка ---
var lair: Node = null
var lair_id: int = -1
var role: String = "stray" # resident / sally / defender / stray
var roam_radius: float = 0.0
var sally_duration: float = 0.0
# Live-телеметрия вылазки: исход и дистанция до короля (на геймплей не влияет).
var _sally_metric_active: bool = false
var _sally_mode: String = ""
var _sally_t: float = 0.0
var _sally_min_king_dist: float = -1.0
var _sally_max_king_dist: float = 0.0
var _sally_chased_king: bool = false
var retreat_hp_ratio: float = 0.0
var level_cap: int = 2
var exp_points: int = 0
var exp_to_next: int = 18
var exp_to_next_base: int = 18
var _roam_timer: float = 0.0
var _retreat_cd: float = 0.0
var _xp_timer: float = 0.0
var is_camp_vermin: bool = false # крыса стоянки: 0 зол. / 1 опыт (анти-AFK)
var camp_id: int = -1
var _sprite_tex: Texture2D = null
var _facing_vec: Vector2 = Vector2(0, 1)
const ENEMY_SPRITE_COLS := 4
const ENEMY_SPRITE_ROWS := 8
const BOSS_BAR_SIZE := Vector2(64, 6)
const PASSIVE_XP_INTERVAL := 35.0
const LOD2_TICK_INTERVAL := 0.1

# --- Мирная жизнь вне агро-зоны ---
var life_substate: String = "idle_none"
var _life_timer: float = 0.0
var _noise_cd: float = 0.0
var _spar_timer: float = 0.0
var _mentor_timer: float = 0.0
var _migrate_timer: float = 0.0
var _stuck_check_t: float = 0.0
var _stuck_last_pos: Vector2 = Vector2.ZERO
var _stuck_accum: float = 0.0
var _lod_level: int = 0
var _lod2_accum: float = 0.0
var age_sec: float = 0.0
var _lair_heal_timer: float = 0.0
var _lair_heal_acc: float = 0.0
# Падальщик (life_substate == "scavenge"): идёт к брошенной еде/мясу или золоту-добыче,
# чтобы подобрать их и (если привязан к логову) унести золото в клад.
var _forage_target: Node2D = null

func setup(_map: Node, _king: Node, _world: Node, home: Vector2 = Vector2.ZERO, patrol: Array[Vector2] = []) -> void:
	map = _map
	king = _king
	world = _world
	home_pos = home if home != Vector2.ZERO else global_position
	patrol_points = patrol
	_apply_type_stats()
	hp = max_hp
	_stuck_last_pos = global_position
	_spar_timer = 0.0
	_mentor_timer = randf_range(5.0, 15.0)
	_migrate_timer = randf_range(35.0, 65.0)
	_life_timer = 0.0
	life_substate = "idle_none"
	_forage_target = null
	_lod2_accum = 0.0
	_repath_timer = 0.0
	_path_fail_cd = 0.0
	_path_fail_streak = 0
	if not RunMetrics.data_only:
		_sprite_tex = _load_sprite_texture()
		if _sprite_tex != null:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_enter_state(_default_idle_state())

func _enemy_sheet_id() -> String:
	return EnemyCatalog.sheet_id(int(enemy_type))

func _load_sprite_texture() -> Texture2D:
	var cid: String = _enemy_sheet_id()
	var path: String = SpriteStorage.sheet_path(cid)
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null

func _sprite_dir_col(dirv: Vector2) -> int:
	if dirv.length_squared() < 0.0001:
		return 0
	if absf(dirv.x) >= absf(dirv.y):
		return 1 if dirv.x < 0.0 else 2
	return 0 if dirv.y >= 0.0 else 3

func _sprite_action_row() -> int:
	# Ряды листа врагов: 0 idle, 1 move, 2 run, 3 attack, 4 shot, 5 sniff, 6 flee, 7 rest
	match state:
		EnemyState.SLEEP:
			return 7
		EnemyState.RETREAT:
			return 6
		EnemyState.CHASE:
			if _target != null and is_instance_valid(_target):
				var d: float = global_position.distance_to(_target.global_position)
				if d <= attack_range + 16.0:
					if attack_range > 60.0 and d > 42.0:
						return 4
					return 3
			return 1
		EnemyState.WANDER_HOME, EnemyState.PATROL, EnemyState.RETURN_HOME, EnemyState.ROAM, EnemyState.ALERT:
			return 1
		_:
			return 0

func _shadow_radius() -> float:
	# Тени пропорциональны визуальному размеру (гоблин ~35.2 px = 1.0).
	match enemy_type:
		EnemyType.FIELD_HARRIER: return 5.0
		EnemyType.MUSHROOM_SPROUT: return 5.0
		EnemyType.RAT: return 5.0
		EnemyType.WANDERING_SCARECROW: return 6.0
		EnemyType.FOREST_SPIDER: return 7.0
		EnemyType.BONE_SLIME: return 6.0
		EnemyType.DROWNED_ONE: return 7.0
		EnemyType.ARCHER: return 6.0
		EnemyType.WILD_BOAR: return 8.0
		EnemyType.STRAW_GOLEM: return 9.0
		EnemyType.SICKLE_BANDIT: return 6.0
		EnemyType.SHADOW_ARCHER: return 6.0
		EnemyType.ROAD_RAIDER: return 7.0
		EnemyType.MUD_ELEMENTAL: return 9.0
		EnemyType.OGRE_FLAME: return 8.0
		EnemyType.ROT_SAPLING: return 9.0
		EnemyType.MOSS_TROLL: return 10.0
		EnemyType.BRUTE: return 11.0
		EnemyType.FALLEN_DRUID: return 11.0
		EnemyType.FALLEN_KNIGHT: return 12.0
		EnemyType.BONE_DRAGONKIN: return 14.0
		EnemyType.GOLIATH_SNAIL: return 14.0
		EnemyType.CROWNED_SPIDER: return 15.0
		EnemyType.BOG_KRAKEN: return 16.0
		_: return 6.0

func _sprite_scale() -> float:
	# Визуальный размер относительно гоблина (кадр 64 px × 0.55 = 35.2 px = 1.0).
	# scale = (35.2 × ratio) / frame_px; frame_px: 64 (T1–T7), 80 (BRUTE), 96 (T8–T10).
	match enemy_type:
		EnemyType.FIELD_HARRIER: return 0.41
		EnemyType.MUSHROOM_SPROUT: return 0.38
		EnemyType.RAT: return 0.44
		EnemyType.WANDERING_SCARECROW: return 0.52
		EnemyType.FOREST_SPIDER: return 0.60
		EnemyType.BONE_SLIME: return 0.49
		EnemyType.DROWNED_ONE: return 0.63
		EnemyType.ARCHER: return 0.55
		EnemyType.WILD_BOAR: return 0.74
		EnemyType.STRAW_GOLEM: return 0.82
		EnemyType.SICKLE_BANDIT: return 0.58
		EnemyType.SHADOW_ARCHER: return 0.55
		EnemyType.ROAD_RAIDER: return 0.60
		EnemyType.MUD_ELEMENTAL: return 0.88
		EnemyType.OGRE_FLAME: return 0.80
		EnemyType.ROT_SAPLING: return 0.85
		EnemyType.MOSS_TROLL: return 0.94
		EnemyType.BRUTE: return 0.79
		EnemyType.FALLEN_DRUID: return 1.05
		EnemyType.FALLEN_KNIGHT: return 1.10
		EnemyType.BONE_DRAGONKIN: return 0.92
		EnemyType.GOLIATH_SNAIL: return 0.90
		EnemyType.CROWNED_SPIDER: return 1.03
		EnemyType.BOG_KRAKEN: return 1.17
		_: return 0.55

func boss_bar_rect(bob: float = 0.0) -> Rect2:
	# Отдельный HP-бар боссов 64×6 над спрайтом (T7 — клетка 64, T8–T10 — 96).
	var cell: float = 64.0 if type_tier <= 7 else 96.0
	var y: float = 5.0 - 0.89 * cell * _sprite_scale() - BOSS_BAR_SIZE.y - 8.0 + bob
	return Rect2(-BOSS_BAR_SIZE.x * 0.5, y, BOSS_BAR_SIZE.x, BOSS_BAR_SIZE.y)

func _draw_enemy_sprite(bob: float) -> bool:
	if _sprite_tex == null:
		return false
	var dirv: Vector2 = _facing_vec
	if state == EnemyState.CHASE and _target != null and is_instance_valid(_target):
		dirv = _target.global_position - global_position
	elif path_index < path.size():
		dirv = path[path_index] - global_position
	var col: int = _sprite_dir_col(dirv)
	var row: int = _sprite_action_row()
	var cw: float = float(_sprite_tex.get_width()) / float(ENEMY_SPRITE_COLS)
	var ch: float = float(_sprite_tex.get_height()) / float(ENEMY_SPRITE_ROWS)
	var src := Rect2(cw * float(col), ch * float(row), cw, ch)
	var pivot := Vector2(cw * 0.5, ch * 0.89)
	var feet := Vector2(0.0, 5.0)
	var s: float = _sprite_scale()
	var moving_row: bool = row in [1, 2, 6]
	var bob_off := Vector2(0.0, -absf(sin(age_sec * 8.0)) * 1.5) if moving_row else Vector2(0.0, bob * 0.25)
	var dst_pos := feet + bob_off - pivot * s
	draw_texture_rect_region(_sprite_tex, Rect2(dst_pos, Vector2(cw, ch) * s), src, Color(1, 1, 1, 1))
	return true

func _default_idle_state() -> EnemyState:
	# Стражи клетки не спят и не бродят: всегда караулят пост.
	if role == "guard":
		return EnemyState.GUARD
	match enemy_type:
		EnemyType.BRUTE:
			return EnemyState.SLEEP
		EnemyType.ARCHER:
			return EnemyState.PATROL if patrol_points.size() > 0 else EnemyState.HOME_IDLE
		_:
			return EnemyState.HOME_IDLE

var _base_max_hp: int = 18
var _base_attack_damage: int = 4
var _base_move_speed: float = 55.0
var _base_attack_cooldown: float = 1.0
var _base_exp_reward: int = 10
var provoked: bool = false
var prefers_king: bool = false
var kiting_mode: String = "none"
var kite_min_range: float = 0.0
var slow_mult_on_hit: float = 1.0
var slow_time_on_hit: float = 0.0
var charge_speed_mult: float = 1.0
var regen_pct_per_sec: float = 0.0
var retreat_mode_cfg: String = "default"
var retreat_ratio_cfg: float = 0.3
var gold_bonus: int = 0
var passive_interval_cfg: float = 45.0
var is_boss: bool = false
var type_tier: int = 1
var neutral: bool = false
# Множители, которые сохраняются при пересчёте статов (давление мира / крысы стоянки)
var hp_mult: float = 1.0
var dmg_mult: float = 1.0
# P0/P1 ИИ: память внешней цели, блокировка цели при peel, пробитие брони, роль рейдера давления.
var _target_memory_timer: float = 0.0
var _target_lock_timer: float = 0.0
var armor_pen: int = 0
var hunts_king: bool = false
var _defender_idle_t: float = 0.0
var _counted_engage: bool = false
# P1: участники атаки (для деления награды между всеми, кто бил цель).
var _hit_xp_total: int = 0
var _hit_xp_by: Dictionary = {}
var _regen_combat_timer: float = 0.0
var _regen_acc: float = 0.0
var attack_participants: Dictionary = {}

func _apply_type_stats() -> void:
	neutral = false
	provoked = false
	armor_pen = 0
	var d: Dictionary = EnemyCatalog.def_for(int(enemy_type))
	_base_move_speed = float(d.get("base_speed", 55.0))
	_base_max_hp = int(d.get("base_hp", 18))
	_base_attack_damage = int(d.get("base_dmg", 4))
	attack_range = float(d.get("attack_range", 18.0))
	_base_attack_cooldown = float(d.get("base_cooldown", 1.0))
	aggro_range = float(d.get("aggro_range", 220.0))
	strength = int(d.get("strength", 2))
	agility = int(d.get("agility", 2))
	armor = int(d.get("armor", 0))
	armor_pen = int(d.get("armor_pen", 0))
	_base_exp_reward = int(d.get("exp_reward", 10))
	home_radius = float(d.get("home_radius", 120.0))
	leash_radius = float(d.get("leash_radius", 260.0))
	is_smart = bool(d.get("is_smart", false))
	neutral = bool(d.get("neutral", false))
	prefers_king = bool(d.get("prefers_king", false))
	kiting_mode = str(d.get("kiting", "none"))
	kite_min_range = float(d.get("kite_min_range", 0.0))
	slow_mult_on_hit = float(d.get("slow_mult", 1.0))
	slow_time_on_hit = float(d.get("slow_time", 0.0))
	charge_speed_mult = float(d.get("charge_speed_mult", 1.0))
	regen_pct_per_sec = float(d.get("regen_pct_per_sec", 0.0))
	retreat_mode_cfg = str(d.get("retreat_mode", "default"))
	retreat_ratio_cfg = float(d.get("retreat_ratio", 0.3))
	gold_bonus = int(d.get("gold_bonus", 0))
	passive_interval_cfg = float(d.get("passive_xp_interval", 45.0))
	is_boss = bool(d.get("is_boss", false))
	type_tier = int(d.get("tier", 1))
	_recalc_stats()

func _tier_growth_factor() -> float:
	# Чем выше тир монстра, тем быстрее растёт его сила за уровень (T1-T2 без изменений).
	return 1.0 + 0.25 * float(clampi(type_tier - 2, 0, 5))


func _passive_ticks_per_level() -> float:
	# Целевое число тиков пассивного опыта на уровень: высокие тиры растут быстрее.
	return maxf(1.5, 6.0 - 0.8 * float(clampi(type_tier, 1, 6)))


func _recalc_stats() -> void:
	# P0/P1: мультипликативный рост за уровень; уровень 1 совпадает с базовыми статами.
	# Кривая роста силы привязана к тиру: T3+ получает ускоренный прирост HP/урона за уровень.
	var lv1: int = level - 1
	var tg: float = _tier_growth_factor()
	var raw_hp: float = float(_base_max_hp + strength + 2 * lv1) * (1.0 + 0.05 * tg * float(lv1))
	var raw_dmg: float = float(_base_attack_damage + int(floor(strength * 0.5)) + lv1) * (1.0 + 0.03 * tg * float(lv1))
	max_hp = maxi(1, int(round(raw_hp * maxf(0.05, hp_mult))))
	attack_damage = maxi(1, int(round(raw_dmg * maxf(0.05, dmg_mult))))
	move_speed = _base_move_speed + agility * 1.0
	attack_cooldown = maxf(0.3, _base_attack_cooldown - agility * 0.02)
	exp_reward = _base_exp_reward + (level - 1) * 5

const TIER_LEVEL_SECONDS := [115.0, 90.0, 70.0, 55.0, 42.0, 26.0]


func _tier_level_seconds() -> float:
	var idx: int = clampi(type_tier - 1, 0, TIER_LEVEL_SECONDS.size() - 1)
	return float(TIER_LEVEL_SECONDS[idx])


func passive_xp_rate() -> float:
	# Кривая роста привязана к тиру: T1 ~115с/уровень, T6 ~26с/уровень (логово, ур.1, P0).
	var base_interval: float = _tier_level_seconds() / _passive_ticks_per_level()
	# У логова скорость выше, чем у бродячих (прежнее отношение 0.75).
	if lair_id < 0:
		base_interval /= 0.75
	if lair != null and is_instance_valid(lair) and lair.has_method("is_leader") and lair.is_leader(self):
		base_interval *= 0.5
	base_interval *= 1.0 + 0.12 * float(maxi(0, level - 1))
	if world != null and "world_pressure_level" in world:
		base_interval *= maxf(0.5, 1.0 - float(world.world_pressure_level) * 0.015)
	return maxf(3.0, base_interval)


func passive_xp_amount() -> int:
	# Порция пассивного опыта за тик — доля от exp_to_next, чтобы темп уровня
	# задавался тиром (высокие тиры — за 1.5–3 тика, низкие — за 4–5).
	var need: int = maxi(1, exp_to_next)
	return maxi(1, int(ceil(float(need) / _passive_ticks_per_level())))


func _passive_level_cap() -> int:
	# Пассивный опыт не поднимает выше конфиг-капа логова + min(2, укрепление); выше — только убийства/ментор/спарринг.
	if lair != null and is_instance_valid(lair):
		var base_cap: int = int(lair.level_cap) if "level_cap" in lair else 5
		var re: int = int(lair.reinforcement) if "reinforcement" in lair else 0
		return base_cap + mini(2, re)
	return 999


func _update_passive_xp(delta: float) -> void:
	if is_camp_vermin:
		return
	if role == "guard":
		return
	if level >= _passive_level_cap():
		return
	_xp_timer += delta
	var interval: float = passive_xp_rate()
	if _xp_timer >= interval:
		_xp_timer = 0.0
		var before: int = level
		gain_exp(passive_xp_amount())
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("enemy_passive_xp_tick")
			if level >= _passive_level_cap() and lair != null:
				world.inc_stat("lair_passive_capped")
		if level > before and world != null and world.has_method("record_world_event"):
			world.record_world_event("enemy_level_up_passive", {"enemy": name, "level": level, "lair_id": lair_id})


func _update_lod() -> void:
	if state == EnemyState.CHASE or state == EnemyState.ALERT:
		_lod_level = 0
		return
	# P0: LOD считается от короля/игровых сущностей, а не от камеры.
	# Иначе отъехавший от стартовой камеры король попадает в LOD2, и враги рядом с ним «слепнут».
	var anchor: Vector2
	if is_instance_valid(king):
		anchor = king.global_position
	elif world != null and "camera" in world and is_instance_valid(world.camera):
		anchor = world.camera.global_position
	else:
		_lod_level = 0
		return
	var d := global_position.distance_to(anchor)
	_lod_level = 2 if d > 800.0 else (1 if d > 650.0 else 0)


func _find_same_type_ally(max_dist: float, min_level: int = 0) -> Node2D:
	if world == null or not world.has_method("get_enemies"):
		return null
	var best: Node2D = null
	var best_d: float = max_dist
	var list: Array = []
	if world.has_method("get_enemies_near"):
		list = world.get_enemies_near(global_position, max_dist)
	else:
		list = world.get_enemies()
	for e: Variant in list:
		if not is_instance_valid(e) or e == self:
			continue
		if "alive" in e and not e.alive:
			continue
		if "enemy_type" in e and int(e.enemy_type) != int(enemy_type):
			continue
		if int(e.level) < min_level:
			continue
		var d: float = global_position.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _find_hoard_raid_lair(max_dist: float = 1200.0) -> Node:
	if world == null or not world.has_method("get_lairs"):
		return null
	var best: Node = null
	var best_d: float = max_dist
	for l: Variant in world.get_lairs():
		if not is_instance_valid(l) or not l.alive:
			continue
		if not ("treasure" in l) or int(l.treasure) < 30:
			continue
		var d: float = global_position.distance_to(l.global_position)
		if d < best_d:
			best_d = d
			best = l
	return best


func _migrate_home() -> void:
	if map == null or lair_id >= 0 or role == "guard":
		return
	if enemy_type != EnemyType.WILD_BOAR and enemy_type != EnemyType.FOREST_SPIDER and enemy_type != EnemyType.ROAD_RAIDER:
		return
	var cur_biome: String = ""
	if map.has_method("get_biome_at_world"):
		cur_biome = str(map.get_biome_at_world(home_pos))
	# P2.1: если рядом есть богатое логово (клад >= 30), кабан/разбойник смещается к нему за добычей.
	if enemy_type == EnemyType.WILD_BOAR or enemy_type == EnemyType.ROAD_RAIDER:
		var raid_lair: Node = _find_hoard_raid_lair(1200.0)
		if raid_lair != null:
			var to_lair: Vector2 = raid_lair.global_position - home_pos
			if to_lair.length() > 40.0:
				var p_raid: Vector2 = home_pos + to_lair.normalized() * randf_range(20.0, 40.0)
				var cell_raid: Vector2i = map.world_to_grid(p_raid)
				if map.is_walkable(cell_raid):
					home_pos = map.grid_to_world(cell_raid) + Vector2(map.tile_size / 2.0, map.tile_size / 2.0)
					if world != null and world.has_method("inc_stat"):
						world.inc_stat("enemy_migration")
						world.inc_stat("enemy_hoard_raid")
					if world != null and world.has_method("record_world_event"):
						world.record_world_event("enemy_migration", {"enemy": name, "x": home_pos.x, "y": home_pos.y, "reason": "hoard_raid", "lair_id": int(raid_lair.lair_id), "biome": cur_biome})
					return
	for _i in range(8):
		var ang: float = randf() * TAU
		var dist: float = randf_range(20.0, 40.0)
		var p: Vector2 = home_pos + Vector2(cos(ang), sin(ang)) * dist
		var cell: Vector2i = map.world_to_grid(p)
		if not map.is_walkable(cell):
			continue
		if cur_biome != "" and map.has_method("get_biome_at_world") and str(map.get_biome_at_world(p)) != cur_biome:
			continue
		home_pos = map.grid_to_world(cell) + Vector2(map.tile_size / 2.0, map.tile_size / 2.0)
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("enemy_migration")
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("enemy_migration", {"enemy": name, "x": home_pos.x, "y": home_pos.y, "reason": "roam", "biome": cur_biome})
		return


func _update_life_systems(delta: float) -> void:
	_noise_cd = maxf(0.0, _noise_cd - delta)
	if _life_timer > 0.0:
		_life_timer = maxf(0.0, _life_timer - delta)
	# Спарринг: два монстра одного типа рядом набираются опыта
	if life_substate == "spar":
		var ally: Node2D = _find_same_type_ally(home_radius * 1.5)
		if ally != null:
			_spar_timer += delta
			if _spar_timer >= 12.0:
				_spar_timer = 0.0
				gain_exp(1)
				if world != null and world.has_method("inc_stat"):
					world.inc_stat("enemy_spar_pair")
		else:
			_spar_timer = 0.0
	# Менторство: молодой монстр у логова учится у старшего того же типа (на 1+ уровня выше)
	if lair_id >= 0 and level < 3:
		_mentor_timer -= delta
		if _mentor_timer <= 0.0:
			_mentor_timer = 30.0
			if _find_same_type_ally(home_radius * 1.5, level + 1) != null:
				gain_exp(1)
				if world != null and world.has_method("inc_stat"):
					world.inc_stat("enemy_mentor_tick")
	# Миграция биомных кабанов/пауков/разбойников
	if lair_id < 0 and (enemy_type == EnemyType.WILD_BOAR or enemy_type == EnemyType.FOREST_SPIDER or enemy_type == EnemyType.ROAD_RAIDER):
		_migrate_timer -= delta
		if _migrate_timer <= 0.0:
			_migrate_timer = randf_range(60.0, 120.0)
			_migrate_home()
	# Детект застревания (не считаем сон/охрану/ожидание и оффскрин-LOD)
	_stuck_check_t -= delta
	if _stuck_check_t <= 0.0:
		_stuck_check_t = 1.0
		if _lod_level < 2 and state in [EnemyState.WANDER_HOME, EnemyState.PATROL, EnemyState.ROAM, EnemyState.RETURN_HOME, EnemyState.ALERT]:
			if global_position.distance_to(_stuck_last_pos) < 2.0:
				_stuck_accum += 1.0
				if _stuck_accum >= 60.0:
					_stuck_accum = 0.0
					if world != null and world.has_method("inc_stat"):
						world.inc_stat("enemy_stuck_detected")
					if world != null and world.has_method("record_world_event"):
						world.record_world_event("enemy_stuck", {"enemy": name, "x": global_position.x, "y": global_position.y, "state": str(state)})
			else:
				_stuck_accum = 0.0
				_stuck_last_pos = global_position


func _forage_radius() -> float:
	return maxf(140.0, home_radius * 1.7)


## Ищет добычу для падальщика в радиусе вокруг дома/логова: еду/мясо или
## золотую кучу-добычу (is_loot, не приманка игрока). Залежи у живых логов
## не трогаем, чтобы не обнулять стартовые клады, которые должны достаться гоблинам.
func _is_lair_stash(pos: Vector2) -> bool:
	if lair != null and is_instance_valid(lair) and ("alive" in lair) and bool(lair.alive) \
			and (lair is Node2D) and pos.distance_to((lair as Node2D).global_position) < 150.0:
		return true
	if world != null and world.has_method("get_lairs"):
		for l: Variant in world.get_lairs():
			if not is_instance_valid(l) or not (l is Node2D):
				continue
			if ("alive" in l) and not bool(l.alive):
				continue
			if pos.distance_to((l as Node2D).global_position) < 150.0:
				return true
	return false

func _find_forage_target() -> Node2D:
	if is_camp_vermin or world == null or not world.has_method("get_stimuli"):
		return null
	var radius: float = _forage_radius()
	var best: Node2D = null
	var best_score: float = 1.0e9
	for kind: String in ["food", "gold"]:
		for s: Variant in world.get_stimuli(kind):
			if not is_instance_valid(s) or not (s is Node2D):
				continue
			if "taken" in s and bool(s.taken):
				continue
			if "stimulus_type" in s:
				var st: int = int(s.stimulus_type)
				if kind == "gold" and st != 0: # StimulusType.GOLD
					continue
				if kind == "food" and st != 1: # StimulusType.FOOD
					continue
			var sp: Vector2 = (s as Node2D).global_position
			var home_d: float = home_pos.distance_to(sp)
			if home_d > radius:
				continue
			if kind == "gold":
				if ("is_lure" in s) and bool(s.is_lure):
					continue
				if not ("is_loot" in s and bool(s.is_loot)):
					continue
				# Даём гоблинам шанс забрать свежую добычу: падальщик трогает кучу,
				# только если она пролежала >= 8 секунд.
				if ("_t" in s) and float(s._t) < 8.0:
					continue
				if _is_lair_stash(sp):
					continue
			var score: float = global_position.distance_to(sp)
			if kind == "gold":
				score *= 0.9
			if score < best_score:
				best_score = score
				best = s as Node2D
	return best


func _consume_forage_target() -> void:
	var s: Node2D = _forage_target
	_forage_target = null
	if s == null or not is_instance_valid(s):
		return
	if "taken" in s and bool(s.taken):
		return
	var st: int = int(s.stimulus_type) if "stimulus_type" in s else -1
	var pos: Vector2 = s.global_position
	var food_kind: String = str(s.food_kind) if "food_kind" in s else ""
	var food_source: String = str(s.source_type) if "source_type" in s else ""
	var gold_amount: int = int(s.amount) if "amount" in s else 0
	var took: bool = true
	if s.has_method("take"):
		took = bool(s.take())
	else:
		s.queue_free()
	if not took:
		return
	if st == 0: # StimulusType.GOLD
		if lair != null and is_instance_valid(lair) and lair.alive and lair.has_method("add_treasure"):
			lair.add_treasure(1)
		if world != null:
			if world.has_method("inc_stat"):
				world.inc_stat("enemy_gold_stolen")
			if world.has_method("record_world_event"):
				world.record_world_event("monster_stole_gold", {
					"enemy": name, "enemy_type": int(enemy_type), "lair_id": lair_id,
					"gold": gold_amount, "x": pos.x, "y": pos.y,
				})
		if _logs_enabled():
			_log("STOLE gold=%d lair=%d" % [gold_amount, lair_id])
	else:
		if world != null:
			if world.has_method("inc_stat"):
				world.inc_stat("enemy_food_foraged")
			if world.has_method("record_world_event"):
				world.record_world_event("monster_foraged", {
					"enemy": name, "enemy_type": int(enemy_type), "lair_id": lair_id,
					"food_kind": food_kind, "source": food_source, "x": pos.x, "y": pos.y,
				})
		if _logs_enabled():
			_log("FORAGE food=%s src=%s" % [food_kind, food_source])
	_enter_state(EnemyState.HOME_IDLE)


func _pick_life_substate() -> String:
	# P0: страж клетки/логовa не уходит в падальщики/клад/миграцию.
	if role == "guard":
		return "train" if enemy_type == EnemyType.ARCHER else "idle_none"
	var r: float = randf()
	match enemy_type:
		EnemyType.RAT:
			if r < 0.60: return "hunt"
			elif r < 0.80: return "scavenge"
			elif r < 0.90: return "idle_none"
			return "socialize"
		EnemyType.ARCHER:
			if r < 0.25: return "train"
			elif r < 0.50: return "hoard"
			elif r < 0.65: return "idle_none"
			elif r < 0.80: return "socialize"
			return "scavenge"
		EnemyType.BRUTE:
			if r < 0.40: return "rest"
			elif r < 0.65: return "train"
			elif r < 0.85: return "spar"
			elif r < 0.95: return "idle_none"
			return "socialize"
		EnemyType.WILD_BOAR:
			if r < 0.40: return "hunt"
			elif r < 0.60: return "mark"
			elif r < 0.75: return "rest"
			elif r < 0.90: return "migrate"
			return "idle_none"
		EnemyType.FOREST_SPIDER:
			if r < 0.35: return "hunt"
			elif r < 0.60: return "mark"
			elif r < 0.75: return "idle_none"
			elif r < 0.90: return "scavenge"
			return "migrate"
		EnemyType.ROAD_RAIDER:
			if r < 0.20: return "hunt"
			elif r < 0.45: return "hoard"
			elif r < 0.60: return "train"
			elif r < 0.75: return "socialize"
			elif r < 0.90: return "scavenge"
			return "idle_none"
	return "idle_none"


func _start_life_substate(sub: String) -> void:
	if role == "guard" and sub in ["scavenge", "hoard", "migrate"]:
		sub = "idle_none"
	if sub == "hoard" and (lair_id < 0 or lair == null or not is_instance_valid(lair) or not lair.alive):
		sub = "scavenge"
	life_substate = sub
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("enemy_peaceful_state_total")
	# P0-G: подробный enemy_life_state в world_event_log отключён (забивал кольцо событий).
	# Для анализа остаётся агрегатный счётчик enemy_peaceful_state_total.
	var dur: float = randf_range(4.0, 8.0)
	match sub:
		"rest":
			dur = randf_range(10.0, 25.0)
			_enter_state(EnemyState.SLEEP)
		"train":
			dur = randf_range(12.0, 20.0)
			if enemy_type == EnemyType.WILD_BOAR or enemy_type == EnemyType.FOREST_SPIDER or enemy_type == EnemyType.ROAD_RAIDER:
				_enter_state(EnemyState.WANDER_HOME)
			else:
				_enter_state(EnemyState.HOME_IDLE)
		"spar":
			dur = randf_range(6.0, 12.0)
			_enter_state(EnemyState.HOME_IDLE)
		"socialize":
			dur = randf_range(4.0, 10.0)
			if enemy_type == EnemyType.WILD_BOAR or enemy_type == EnemyType.FOREST_SPIDER or enemy_type == EnemyType.ROAD_RAIDER:
				_enter_state(EnemyState.WANDER_HOME)
			else:
				_enter_state(EnemyState.HOME_IDLE)
		"hoard":
			dur = randf_range(12.0, 20.0)
			_enter_state(EnemyState.WANDER_HOME)
		"migrate":
			dur = randf_range(8.0, 15.0)
			_enter_state(EnemyState.WANDER_HOME)
		"hunt", "scavenge", "mark":
			dur = randf_range(8.0, 15.0)
			_enter_state(EnemyState.WANDER_HOME)
		_:
			dur = randf_range(3.0, 6.0)
			if enemy_type == EnemyType.ARCHER:
				if state == EnemyState.PATROL:
					_enter_state(EnemyState.GUARD)
				else:
					_enter_state(EnemyState.PATROL)
			elif enemy_type == EnemyType.BRUTE:
				if state == EnemyState.SLEEP:
					_enter_state(EnemyState.WANDER_HOME)
				elif state == EnemyState.WANDER_HOME:
					_enter_state(EnemyState.GUARD)
				else:
					_enter_state(EnemyState.SLEEP)
			else:
				_enter_state(EnemyState.WANDER_HOME)
	_life_timer = dur
	if state in [EnemyState.HOME_IDLE, EnemyState.SLEEP, EnemyState.GUARD]:
		idle_timer = maxf(idle_timer, dur)
	# Падальщик выбирает конкретную добычу рядом с домом и идёт к ней.
	if sub == "scavenge" and not is_camp_vermin:
		_forage_target = _find_forage_target()
		if _forage_target != null:
			_go_to(_forage_target.global_position)
			if map != null and path.is_empty():
				_forage_target = null


func _try_hear_noise() -> bool:
	if role == "guard" and is_boss:
		return false
	if not is_smart or _noise_cd > 0.0 or world == null or not world.has_method("get_recent_noise"):
		return false
	if state not in [EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.PATROL, EnemyState.GUARD, EnemyState.SLEEP]:
		return false
	var np: Vector2 = world.get_recent_noise(global_position, 350.0)
	if np == Vector2.ZERO:
		return false
	_noise_cd = 3.0
	last_seen_pos = np
	life_substate = "investigate"
	if world.has_method("inc_stat"):
		world.inc_stat("enemy_investigate_triggered")
	if world.has_method("record_world_event"):
		world.record_world_event("enemy_investigate", {"enemy": name, "x": np.x, "y": np.y, "age": age_sec})
	_enter_state(EnemyState.ALERT)
	search_timer = 4.0
	_go_to(np)
	return true


func _update_lair_healing(delta: float) -> void:
	if _lair_heal_timer <= 0.0 or hp <= 0 or hp >= max_hp:
		return
	if lair == null or not is_instance_valid(lair) or not lair.alive:
		return
	if global_position.distance_to(lair.global_position) > 130.0:
		return
	_lair_heal_timer = maxf(0.0, _lair_heal_timer - delta)
	_lair_heal_acc += float(max_hp) * 0.025 * delta
	if _lair_heal_acc >= 1.0:
		var amt: int = int(_lair_heal_acc)
		_lair_heal_acc -= float(amt)
		hp = mini(max_hp, hp + amt)
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("lair_heal", amt)


func _process(delta: float) -> void:
	if not alive:
		return
	if _has_sim_gate and not world.is_sim_active():
		return
	age_sec += delta
	if _sally_metric_active:
		_sally_t += delta
		if king != null and is_instance_valid(king):
			var kd_sally: float = global_position.distance_to(king.global_position)
			if _sally_min_king_dist < 0.0 or kd_sally < _sally_min_king_dist:
				_sally_min_king_dist = kd_sally
			if kd_sally > _sally_max_king_dist:
				_sally_max_king_dist = kd_sally
		if _target != null and _target == king:
			_sally_chased_king = true
	_update_lod()
	_target_memory_timer = maxf(0.0, _target_memory_timer - delta)
	_target_lock_timer = maxf(0.0, _target_lock_timer - delta)
	# P1: временный защитник логова не должен бесконечно висеть и занимать глобальный кап.
	if role == "defender":
		var lair_dead: bool = lair == null or not is_instance_valid(lair) or not lair.alive
		if lair_dead or ((state == EnemyState.HOME_IDLE or state == EnemyState.GUARD or state == EnemyState.WANDER_HOME) and not is_instance_valid(_target)):
			_defender_idle_t += delta
		else:
			_defender_idle_t = 0.0
		if lair_dead or _defender_idle_t >= 25.0:
			role = "stray"
			lair_id = -1
			lair = null
			home_pos = global_position
			leash_radius = 340.0
			_defender_idle_t = 0.0
	# Далёкий оффскрин (LOD 2, кроме CHASE/ALERT): обновляем пачками по 0.1 с,
	# чтобы монстры за пределами экрана не тикали полный _process каждый кадр.
	if _lod_level >= 2:
		_lod2_accum += delta
		if _lod2_accum < LOD2_TICK_INTERVAL:
			return
		delta = _lod2_accum
		_lod2_accum = 0.0
	else:
		_lod2_accum = 0.0
	_tick_path_timers(delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	idle_timer = maxf(0.0, idle_timer - delta)
	search_timer = maxf(0.0, search_timer - delta)
	_retreat_cd = maxf(0.0, _retreat_cd - delta)
	_regen_combat_timer = maxf(0.0, _regen_combat_timer - delta)
	_update_passive_xp(delta)
	_update_life_systems(delta)
	_update_lair_healing(delta)
	# H6: реген вне боя у логовных типов и боссов-POI (regen_pct_per_sec — проценты в секунду,
	# moss_troll 1.0%/с, боссы 0.5–1.0%/с). У логовных — только при живом логове и уступая
	# лаир-хилу (потолок 2.5%/с в 130 px). У боссов (lair == null, роль guard) — только у поста
	# (GUARD/HOME_IDLE/PATROL), не в ALERT/CHASE/RETURN_HOME, и после 4 с без урона.
	var regen_source: bool = false
	if lair != null and is_instance_valid(lair) and lair.alive:
		regen_source = true
	elif is_boss and lair == null and state in [EnemyState.GUARD, EnemyState.HOME_IDLE, EnemyState.PATROL]:
		regen_source = true
	if regen_pct_per_sec > 0.0 and _regen_combat_timer <= 0.0 and hp > 0 and hp < max_hp \
			and regen_source and _lair_heal_timer <= 0.0:
		_regen_acc += float(max_hp) * (regen_pct_per_sec / 100.0) * delta
		if _regen_acc >= 1.0:
			var regen_amt: int = int(_regen_acc)
			_regen_acc -= float(regen_amt)
			hp = mini(max_hp, hp + regen_amt)
	if role == "sally" and state in [EnemyState.ROAM, EnemyState.CHASE, EnemyState.ALERT]:
		_roam_timer -= delta
		if _roam_timer <= 0.0:
			_finish_sally("timer")
			return
	# LOD 2 (далёкий оффскрин): таймеры и движение продолжаются, но think реже и через бюджет.
	# Важно не замораживать RETURN_HOME/RETREAT/ROAM, иначе дальняя карта «вымирает» неправильно.
	if _lod_level >= 2 and state != EnemyState.CHASE and state != EnemyState.ALERT:
		if _try_hear_noise():
			return
		if state in [EnemyState.HOME_IDLE, EnemyState.SLEEP, EnemyState.GUARD, EnemyState.WANDER_HOME, EnemyState.PATROL, EnemyState.ROAM, EnemyState.RETURN_HOME, EnemyState.RETREAT]:
			_act(delta)
		_think_timer -= delta * 0.25
		if _think_timer <= 0.0:
			_think_timer = randf_range(2.0, 3.0)
			if world != null and world.has_method("request_enemy_think") and not world.request_enemy_think():
				_think_timer = 0.2
			else:
				_think()
		return
	_think_timer -= delta * (1.0 if _lod_level == 0 else 0.5)
	if _think_timer <= 0.0:
		_think_timer = randf_range(0.3, 0.6) if _lod_level == 0 else 1.5
		if world != null and world.has_method("request_enemy_think") and not world.request_enemy_think():
			_think_timer = 0.1
		else:
			_think()
	_act(delta)
	# Перерисовываем только видимые LOD 0/1; далёкий LOD 2 за пределами кадра не тратит кадры.
	if _lod_level <= 1:
		_request_redraw()

func _enter_state(new_state: EnemyState) -> void:
	var prev := state
	# P0: вылазка, возвращающаяся домой/переходящая в мирное состояние, снова становится жителем.
	if role == "sally" and new_state in [EnemyState.RETURN_HOME, EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.GUARD, EnemyState.SLEEP, EnemyState.PATROL]:
		_end_sally_metric("state_" + str(new_state))
		role = "resident"
		_roam_timer = 0.0
	state = new_state
	path = PackedVector2Array()
	path_index = 0
	if neutral and new_state == EnemyState.CHASE:
		_set_provoked(true)
	if new_state == EnemyState.CHASE and role == "raider" and not _counted_engage:
		_counted_engage = true
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("pressure_wave_engaged")
	if new_state != EnemyState.WANDER_HOME:
		_forage_target = null
	if world != null and world.has_method("record_decision"):
		world.record_decision({
			"unit_name": name,
			"unit_type": str(enemy_type),
			"team": "enemy",
			"action": str(EnemyState.keys()[new_state]) if new_state < EnemyState.keys().size() else str(new_state),
			"prev_action": str(EnemyState.keys()[prev]) if prev < EnemyState.keys().size() else str(prev),
			"target": str(_target.name) if _target != null and is_instance_valid(_target) else "",
			"reason": "state_transition",
			"score": 0.0,
			"hp": hp,
			"hp_max": max_hp,
			"motivation": 0.0,
			"danger": 0.0,
			"dist_target": global_position.distance_to(_target.global_position) if _target != null and is_instance_valid(_target) else 0.0,
			"extra": {"pos_x": global_position.x, "pos_y": global_position.y, "state": str(new_state), "life_substate": life_substate},
		})
	match state:
		EnemyState.HOME_IDLE:
			idle_timer = randf_range(1.0, 2.0)
		EnemyState.SLEEP:
			idle_timer = randf_range(2.5, 4.0)
		EnemyState.GUARD:
			idle_timer = randf_range(1.2, 2.2)
		EnemyState.ALERT:
			idle_timer = randf_range(0.5, 1.0)
			search_timer = 10.0 if role == "raider" else 6.0
		EnemyState.WANDER_HOME:
			if life_substate == "hoard" and lair != null and is_instance_valid(lair) and lair.alive:
				_go_to(lair.global_position)
			else:
				_pick_home_wander_target()
		EnemyState.PATROL:
			_pick_patrol_target()
		EnemyState.RETURN_HOME:
			_go_to(home_pos)
		EnemyState.RETREAT:
			if lair != null and is_instance_valid(lair) and lair.alive:
				_go_to(lair.global_position)
			else:
				_go_to(home_pos)

func _think() -> void:
	# Умные монстры реагируют на шум/следы (убийство, стимул, разрушение логова)
	if _try_hear_noise():
		return
	# P1: если нас отвлекли ударом (peel), не даём мгновенно вернуться на короля.
	var locked: bool = _target_lock_timer > 0.0 and _target != null and is_instance_valid(_target) and not (("alive" in _target) and not bool(_target.alive))
	if locked:
		last_seen_pos = _target.global_position
	else:
		# sense targets
		var sensed: Node2D = _sense_target()
		if sensed != null:
			_target = sensed
			last_seen_pos = sensed.global_position
			if state in [EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.SLEEP, EnemyState.PATROL, EnemyState.GUARD, EnemyState.RETURN_HOME, EnemyState.ROAM]:
				if is_smart:
					_enter_state(EnemyState.ALERT)
					if world != null and world.has_method("alert_enemies_near"):
						world.alert_enemies_near(global_position, 220.0, _target)
				else:
					_enter_state(EnemyState.CHASE)
			elif state == EnemyState.ALERT:
				# will transition after alert timer
				pass
		else:
			# P0: внешне назначенная цель/тревога живёт по памяти, а не стирается первым _think().
			var keep_memory: bool = _target_memory_timer > 0.0 and _target != null and is_instance_valid(_target) and (not ("alive" in _target) or bool(_target.alive)) and (not ("hp" in _target) or int(_target.hp) > 0)
			var keep_search: bool = _target_memory_timer > 0.0 and state == EnemyState.ALERT
			if not keep_memory and not keep_search:
				_target = null
				if state == EnemyState.CHASE:
					if is_smart and search_timer > 0.0:
						_enter_state(EnemyState.ALERT)
					else:
						_enter_state(EnemyState.RETURN_HOME)
	# leash (вылазки ограничиваются радиусом скитания вокруг логова, не домашним поводком)
	if state == EnemyState.CHASE:
		var effective_leash := leash_radius
		if role == "sally" and roam_radius > 0.0:
			effective_leash = roam_radius
		if role == "raider":
			effective_leash = maxf(effective_leash, 1200.0)
		if global_position.distance_to(home_pos) > effective_leash:
			var allow_overleash := (prefers_king and role != "guard" and _target != null and is_instance_valid(_target) and _target == king and global_position.distance_to(king.global_position) < 120.0)
			if not allow_overleash:
				_target = null
				if role == "sally" and roam_radius > 0.0:
					_finish_sally("leash")
				else:
					_enter_state(EnemyState.RETURN_HOME)

func _act(delta: float) -> void:
	match state:
		EnemyState.HOME_IDLE, EnemyState.SLEEP, EnemyState.GUARD:
			if idle_timer <= 0.0:
				_next_idle_state()
		EnemyState.ALERT:
			if _target != null and is_instance_valid(_target):
				last_seen_pos = _target.global_position
			if idle_timer <= 0.0:
				if _target != null and is_instance_valid(_target):
					_enter_state(EnemyState.CHASE)
				elif search_timer > 0.0:
					# P0: идём к последней известной точке на полной скорости и не сдаёмся через 2 с.
					if (path.is_empty() or path_index >= path.size()) and global_position.distance_to(last_seen_pos) > 48.0:
						_go_to(last_seen_pos)
					_move_along_path(delta)
					if _arrived_path_end() and global_position.distance_to(last_seen_pos) <= 56.0:
						search_timer = 0.0
						if _target_memory_timer <= 0.0:
							_enter_state(EnemyState.RETURN_HOME)
				elif _target_memory_timer <= 0.0:
					_enter_state(EnemyState.RETURN_HOME)
			else:
				# small face/wait
				pass
		EnemyState.WANDER_HOME, EnemyState.PATROL, EnemyState.RETURN_HOME:
			if state == EnemyState.WANDER_HOME and life_substate == "scavenge" and _forage_target != null:
				if not is_instance_valid(_forage_target) or (("taken" in _forage_target) and bool(_forage_target.taken)):
					_forage_target = null
					_pick_home_wander_target()
				elif global_position.distance_to(_forage_target.global_position) <= 26.0:
					_consume_forage_target()
					return
			_move_along_path(delta * (0.55 if state != EnemyState.RETURN_HOME else 0.85))
			if state == EnemyState.WANDER_HOME and life_substate == "hoard" and lair != null and is_instance_valid(lair) and lair.alive and global_position.distance_to(lair.global_position) < 100.0:
				_enter_state(EnemyState.HOME_IDLE)
				return
			if _arrived_path_end():
				if state == EnemyState.RETURN_HOME:
					if neutral:
						_set_provoked(false)
					_enter_state(_default_idle_state())
				elif state == EnemyState.PATROL:
					_enter_state(EnemyState.GUARD)
				else:
					if neutral:
						_set_provoked(false)
					if life_substate == "hoard" and lair != null and is_instance_valid(lair) and lair.alive and global_position.distance_to(lair.global_position) < 100.0:
						# P0: клад логова растёт только за украденное золото (см. _consume_forage_target).
						pass
					_enter_state(EnemyState.HOME_IDLE)
		EnemyState.CHASE:
			_chase_and_attack(delta)
		EnemyState.ROAM:
			if _arrived_path_end():
				_pick_roam_target()
			_move_along_path(delta)
		EnemyState.RETREAT:
			_move_along_path(delta)
			if lair != null and is_instance_valid(lair) and lair.alive:
				if global_position.distance_to(lair.global_position) < 36.0:
					_arrive_retreat()
			else:
				# H4 stray-retreat: прибытие к home_pos по дистанции (36 px), НЕ по
				# пустому пути — иначе неудача A* даёт мгновенное «прибытие».
				if global_position.distance_to(home_pos) <= 36.0:
					_arrive_retreat()
				elif path.is_empty() and _path_fail_cd <= 0.0:
					_go_to(home_pos)

func _arrive_retreat() -> void:
	_retreat_cd = 15.0
	_target = null
	_roam_timer = 0.0
	_lair_heal_acc = 0.0
	if lair == null:
		# H4 stray-retreat: прибытие к home_pos без логова — роль НЕ меняем
		# (иначе raider/stray станет «резидентом» без логова), лаир-хил не включаем.
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("stray_retreat", {"enemy": name, "hp": hp, "hp_max": max_hp, "age": age_sec, "role": role})
		_enter_state(_default_idle_state())
		return
	role = "resident"
	_lair_heal_timer = 10.0
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("lair_retreat")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("lair_retreat", {"enemy": name, "lair_id": lair_id, "hp": hp, "hp_max": max_hp, "age": age_sec})
	_enter_state(_default_idle_state())

func _begin_sally_metric(mode: String) -> void:
	_sally_metric_active = true
	_sally_mode = mode
	_sally_t = 0.0
	_sally_min_king_dist = -1.0
	_sally_max_king_dist = 0.0
	_sally_chased_king = false

func _end_sally_metric(reason: String) -> void:
	if not _sally_metric_active:
		return
	_sally_metric_active = false
	if world == null or not is_instance_valid(world) or not world.has_method("record_world_event"):
		return
		world.record_world_event("lair_sally_end", {
			"lair_id": lair_id, "enemy": name, "mode": _sally_mode, "reason": reason,
			"duration": snappedf(_sally_t, 0.1),
			"min_king_dist": snappedf(_sally_min_king_dist, 1.0) if _sally_min_king_dist >= 0.0 else -1.0,
			"max_king_dist": snappedf(_sally_max_king_dist, 1.0),
			"chased_king": _sally_chased_king,
		})

func _exit_tree() -> void:
	# Страховка жизненного цикла метрики: despawn/сброс/очистка мира закрывают вылазку.
	_end_sally_metric("despawn")


func _finish_sally(reason: String = "timer") -> void:
	_end_sally_metric(reason)
	_target = null
	role = "resident"
	_roam_timer = 0.0
	if lair != null and is_instance_valid(lair) and lair.alive:
		_enter_state(EnemyState.RETURN_HOME)
	else:
		home_pos = global_position
		leash_radius = 340.0
		_enter_state(EnemyState.HOME_IDLE)

func _pick_roam_target() -> void:
	if map == null:
		return
	var center: Vector2 = lair.global_position if lair != null and is_instance_valid(lair) and lair.alive else home_pos
	var r: float = roam_radius if roam_radius > 0.0 else leash_radius
	var toward_king: Vector2 = Vector2.ZERO
	if king != null and is_instance_valid(king):
		var dir: Vector2 = king.global_position - center
		if dir.length() > 1.0:
			toward_king = dir.normalized()
	for _i in range(16):
		var base: Vector2 = center
		if toward_king != Vector2.ZERO and randf() < 0.65:
			base = center + toward_king * r * randf_range(0.35, 0.9)
		var p: Vector2 = base + Vector2(randf_range(-r * 0.25, r * 0.25), randf_range(-r * 0.25, r * 0.25))
		if center.distance_to(p) > r:
			p = center + (p - center).normalized() * r
		var cell: Vector2i = map.world_to_grid(p)
		if map.is_walkable(cell):
			_go_to(map.grid_to_world(cell) + Vector2(map.tile_size / 2.0, map.tile_size / 2.0))
			return
	_go_to(center)

func _next_idle_state() -> void:
	if role == "guard":
		_start_life_substate("idle_none")
		_enter_state(EnemyState.GUARD)
		return
	_start_life_substate(_pick_life_substate())

func _pick_home_wander_target() -> void:
	if map == null:
		return
	if role == "guard":
		_go_to(home_pos)
		return
	for _i in range(12):
		var r: float = home_radius * (0.35 if enemy_type == EnemyType.BRUTE else 0.8)
		var p: Vector2 = home_pos + Vector2(randf_range(-r, r), randf_range(-r, r))
		var cell: Vector2i = map.world_to_grid(p)
		if map.is_walkable(cell):
			_go_to(map.grid_to_world(cell) + Vector2(map.tile_size/2.0, map.tile_size/2.0))
			return
	_go_to(home_pos)

func _pick_patrol_target() -> void:
	if patrol_points.size() == 0:
		_pick_home_wander_target()
		return
	patrol_idx = (patrol_idx + 1) % patrol_points.size()
	_go_to(patrol_points[patrol_idx])

func _sense_target() -> Node2D:
	if state == EnemyState.RETREAT:
		return null
	# вылазка охотится на полный радиус, домашний сторож — на приглушённый
	var r: float = aggro_range
	if state in [EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.SLEEP, EnemyState.PATROL, EnemyState.GUARD, EnemyState.RETURN_HOME]:
		r = aggro_range * 0.7
	# P1: только охотники (hunts_king) видят короля на дальней дистанции.
	if hunts_king:
		r = maxf(r, 520.0)
	# neutral animals don't aggro unless provoked or very close
	if neutral and not provoked:
		r = minf(r, 45.0)
	var best: Node2D = null
	var best_d: float = r
	# prefer goblins nearby
	if world != null and world.has_method("get_goblins"):
		for g: Variant in world.get_goblins():
			if not is_instance_valid(g): continue
			var d: float = global_position.distance_to(g.global_position)
			if d < best_d:
				best_d = d
				best = g
	# Страж клетки замечает цель с дистанции не меньше 160 px, даже если спит/караулит.
	# Босс-POI — 420 px, чтобы его нельзя было обойти/не заметить в упор.
	if role == "guard" and state in [EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.SLEEP, EnemyState.PATROL, EnemyState.GUARD]:
		r = maxf(r, 420.0 if is_boss else 160.0)
		if best == null and king != null and is_instance_valid(king):
			var dk_g: float = global_position.distance_to(king.global_position)
			if dk_g < r:
				best = king
				best_d = dk_g
	# P0: охотник не бросает гоблина-«приманку» в упор (до 110 px), даже если видит короля дальше.
	if hunts_king and best != null and best_d <= 110.0:
		return best
	if hunts_king and king != null and is_instance_valid(king):
		var dk_r: float = global_position.distance_to(king.global_position)
		if dk_r <= r * 1.25:
			return king
	# brute prefers king (но страж-громила клетки бьёт ближайшего гоблина, а не охотится за королём)
	if king != null and is_instance_valid(king):
		var dk: float = global_position.distance_to(king.global_position)
		if dk < r:
			if (prefers_king and role != "guard") or hunts_king:
				return king
			if best == null and not (neutral and not provoked):
				best = king
	# Страж короны: реальная цель, но с пониженным приоритетом (штраф 1.35 к дистанции).
	if world != null and world.has_method("get_guardian"):
		var guardian: Node2D = world.get_guardian()
		if guardian != null and is_instance_valid(guardian) and bool(guardian.alive) and int(guardian.hp) > 0 and not (neutral and not provoked):
			var dg: float = global_position.distance_to(guardian.global_position)
			var penalty: float = 1.0 if _target == guardian else 1.35
			if dg * penalty <= r and dg * penalty < best_d:
				best = guardian
				best_d = dg * penalty
	return best

func _chase_and_attack(delta: float) -> void:
	if _target == null or not is_instance_valid(_target) or ("alive" in _target and not bool(_target.alive)) or ("hp" in _target and int(_target.hp) <= 0):
		_target = _sense_target()
		if _target == null:
			_enter_state(EnemyState.RETURN_HOME)
			return
	last_seen_pos = _target.global_position
	var d: float = global_position.distance_to(_target.global_position)
	# P0: охотник, оттянутый гоблином (peel), догоняет его до 110 px, не переключаясь на короля.
	if hunts_king and _target_lock_timer > 0.0 and enemy_type != EnemyType.ARCHER and ("goblin_name" in _target) and d > 110.0 and d < 260.0:
		_move_toward(_target.global_position, delta)
		return
	# H1 (кайт из каталога): backoff — отход при d < kite_min_range (или attack_range×0.5),
	# hold — не сближаться ниже attack_range. Заменяет хардкод только для ARCHER:
	# у него kite_min_range=70 = attack_range×0.5, поэтому поведение идентично.
	# Пустой путь отхода держит обычный backoff A* внутри _move_toward.
	var kite_dist: float = -1.0
	if kiting_mode == "backoff":
		kite_dist = kite_min_range if kite_min_range > 0.0 else attack_range * 0.5
	elif kiting_mode == "hold":
		kite_dist = attack_range
	if kite_dist >= 0.0 and d < kite_dist:
		var away: Vector2 = global_position + (global_position - _target.global_position).normalized() * 40.0
		_move_toward(away, delta)
	elif d > attack_range:
		_move_toward(_target.global_position, delta)
	else:
		_try_attack()

func _tick_path_timers(delta: float) -> void:
	_repath_timer = maxf(0.0, _repath_timer - delta)
	_path_fail_cd = maxf(0.0, _path_fail_cd - delta)


## Запрос пути с backoff при неудаче: пустой путь не должен вызывать A* каждый кадр.
func _request_path(pos: Vector2, keep_on_fail: bool = false) -> bool:
	if map == null:
		return false
	_repath_timer = REPATH_INTERVAL
	var p: PackedVector2Array = map.get_path_world(global_position, pos)
	if p.is_empty():
		_path_fail_streak = mini(_path_fail_streak + 1, 4)
		_path_fail_cd = minf(PATH_FAIL_MAX_CD, PATH_FAIL_BASE_CD * pow(2.0, float(_path_fail_streak - 1)))
		if not keep_on_fail:
			path = PackedVector2Array()
			path_index = 0
		return false
	_path_fail_streak = 0
	path = p
	path_index = NavigationScript.start_index(path, global_position, 4.0)
	return true


func _move_toward(pos: Vector2, delta: float) -> void:
	var has_active_path: bool = not path.is_empty() and path_index < path.size()
	if _repath_timer <= 0.0 or not has_active_path:
		if _path_fail_cd <= 0.0:
			_request_path(pos, has_active_path)
	# Кабан: рывок при погоне
	if enemy_type == EnemyType.WILD_BOAR and state == EnemyState.CHASE:
		var old := move_speed
		move_speed = old * 1.35
		_move_along_path(delta)
		move_speed = old
		return
	# Паук: быстрее в тёмном лесу (засада)
	if enemy_type == EnemyType.FOREST_SPIDER and map != null and map.has_method("get_biome_at_world") and map.get_biome_at_world(global_position) == "dark_forest":
		var old2 := move_speed
		move_speed = old2 * 1.15
		_move_along_path(delta)
		move_speed = old2
		return
	# Боссы T7+ с charge_speed_mult > 1 (melee): рывок на сближении, не в радиусе удара
	# (кайтеры-друид/дракон не ускоряются). T1–T6 (кабан/паук) идут прежними ветками
	# и не получают нового дрейфа.
	if is_boss and charge_speed_mult > 1.0 and state == EnemyState.CHASE and attack_range < 100.0 \
			and global_position.distance_to(pos) > attack_range * 1.5:
		var old_boss := move_speed
		move_speed = old_boss * charge_speed_mult
		_move_along_path(delta)
		move_speed = old_boss
		return
	_move_along_path(delta)

func _go_to(pos: Vector2) -> void:
	if map == null or _path_fail_cd > 0.0:
		return
	_request_path(pos, false)

func _move_along_path(delta: float) -> void:
	if path_index >= path.size():
		return
	var biome_mult := 1.0
	if map != null and map.has_method("get_move_mult_at_world"):
		biome_mult = map.get_move_mult_at_world(global_position)
	var step: float = move_speed * biome_mult * delta
	NavigationScript.step_along_path_into(path, path_index, global_position, step, false, _nav_step)
	global_position = _nav_step["position"]
	path_index = int(_nav_step["path_index"])
	var move_dir: Vector2 = _nav_step["dir"]
	if move_dir.length_squared() > 0.0001:
		_facing_vec = move_dir

func _arrived_path_end() -> bool:
	return NavigationScript.is_finished(path, path_index)

func get_attack_participants() -> Array:
	var out: Array = []
	for k: Variant in attack_participants.keys():
		var n: Variant = attack_participants[k]
		if is_instance_valid(n) and (not ("alive" in n) or bool(n.alive)):
			out.append(n)
	return out

func _try_attack() -> void:
	if _attack_cd > 0.0 or _target == null or not is_instance_valid(_target):
		return
	_attack_cd = attack_cooldown
	if _target.has_method("take_damage"):
		_target.take_damage(attack_damage, self)

func _set_provoked(value: bool) -> void:
	if provoked == value:
		return
	provoked = value
	# Нейтральные цели попадают/не попадают в общий hostile-cache: при провокации/успокоении
	# кэш должен пересчитаться сразу, а не ждать периодического тика.
	if world != null and world.has_method("_mark_hostile_cache_dirty"):
		world._mark_hostile_cache_dirty()


func take_damage(amount: int, attacker: Node = null) -> void:
	if not alive:
		return
	if neutral:
		_set_provoked(true)
	var hp_before := hp
	# P0: броня растёт на 5 и 9 уровнях (плоский бонус к броне из типа).
	var eff_armor: int = armor + (1 if level >= 5 else 0) + (1 if level >= 9 else 0)
	if attacker != null and is_instance_valid(attacker) and ("armor_pierce" in attacker):
		eff_armor = maxi(0, eff_armor - int(attacker.armor_pierce))
	var reduced: int = maxi(1, amount - eff_armor)
	hp -= reduced
	_regen_combat_timer = 4.0
	# XP-пул за удары: не более 50% exp_reward на врага и не более 25% на одного гоблина.
	if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) and not is_camp_vermin:
		var hit_pool: int = int(floor(float(exp_reward) * 0.5))
		var per_cap: int = int(ceil(float(exp_reward) * 0.25))
		var att_id: int = attacker.get_instance_id()
		var att_hits: int = int(_hit_xp_by.get(att_id, 0))
		if _hit_xp_total < hit_pool and att_hits < per_cap:
			_hit_xp_total += 1
			_hit_xp_by[att_id] = att_hits + 1
			attacker.gain_exp(1, "hit")
			if world != null and world.has_method("inc_stat"):
				world.inc_stat("hit_xp_earned")
				world.inc_stat("goblin_xp_hit")
		elif _hit_xp_total >= hit_pool and world != null and world.has_method("inc_stat"):
			world.inc_stat("enemy_hit_xp_cap_blocked")
	var main_node := get_parent()
	if main_node != null and main_node.has_method("spawn_damage_number"):
		main_node.spawn_damage_number(global_position + Vector2(0, -18), reduced, Color(1.0,0.8,0.2))
	if world != null and world.has_method("record_decision"):
		world.record_decision({
			"unit_name": name,
			"unit_type": str(enemy_type),
			"unit_id": str(get_instance_id()),
			"team": "enemy",
			"action": "damage_taken",
			"prev_action": str(state),
			"target": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else (str(attacker.name) if attacker != null and is_instance_valid(attacker) else ""),
			"reason": "hit",
			"score": float(reduced),
			"hp": hp,
			"hp_max": max_hp,
			"motivation": 0.0,
			"danger": 0.0,
			"dist_target": 0.0,
			"extra": {"damage": reduced, "hp_before": hp_before, "hp_after": hp}
		})
	if attacker != null and is_instance_valid(attacker):
		last_seen_pos = attacker.global_position
		_target = attacker
		_target_memory_timer = 8.0
		if ("goblin_name" in attacker):
			# P4: peel — удар гоблина оттягивает монстра на себя на 2.5 с (как в базе).
			_target_lock_timer = 2.5
			attack_participants[attacker.get_instance_id()] = attacker
		if state in [EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.SLEEP, EnemyState.PATROL, EnemyState.GUARD, EnemyState.RETURN_HOME, EnemyState.ROAM]:
			if is_smart:
				_enter_state(EnemyState.ALERT)
				search_timer = maxf(search_timer, 6.0)
				if world != null and world.has_method("alert_enemies_near"):
					world.alert_enemies_near(global_position, 220.0, attacker)
			else:
				_enter_state(EnemyState.CHASE)
	# Инстинкт самосохранения: раненый монстр логова/вылазка отступает к логову при критическом HP.
	# H4: retreat_mode="never" (нежить/конструкты) блокирует эту ветку.
	if hp > 0 and _retreat_cd <= 0.0 and retreat_mode_cfg != "never" and lair != null and is_instance_valid(lair) and lair.alive and state != EnemyState.RETREAT and role in ["sally", "resident"]:
		var retreat_threshold: float = 0.30 if role == "resident" else retreat_hp_ratio
		if retreat_threshold > 0.0 and float(hp) <= float(max_hp) * retreat_threshold:
			_enter_state(EnemyState.RETREAT)
			if world != null and world.has_method("record_world_event"):
				var meta: Dictionary = {"enemy": name, "lair_id": lair_id, "hp": hp, "hp_max": max_hp, "age": age_sec, "role": role}
				world.record_world_event("lair_retreat_start", meta)
				world.record_world_event("enemy_retreat_to_lair", meta)
	# H4 stray-retreat: типы с retreat_mode="ratio" (harrier 0.35, mushroom 0.40)
	# без живого логова отступают к home_pos (точка спавна); роль при прибытии
	# не меняется. Типы "default"/"never" сюда не попадают.
	if hp > 0 and _retreat_cd <= 0.0 and (lair == null or not is_instance_valid(lair) or not lair.alive) \
			and state != EnemyState.RETREAT and role not in ["sally", "resident", "guard", "defender"] \
			and retreat_mode_cfg == "ratio" and retreat_ratio_cfg > 0.0 \
			and float(hp) <= float(max_hp) * retreat_ratio_cfg:
		_enter_state(EnemyState.RETREAT)
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("stray_retreat_start", {"enemy": name, "hp": hp, "hp_max": max_hp, "age": age_sec, "role": role})
	if hp <= 0:
		_end_sally_metric("died")
		alive = false
		if lair != null and is_instance_valid(lair) and lair.has_method("on_enemy_unbind"):
			lair.on_enemy_unbind(self)
		if world != null and world.has_method("record_decision"):
			world.record_decision({
				"unit_name": name,
				"unit_type": str(enemy_type),
				"unit_id": str(get_instance_id()),
				"team": "enemy",
				"action": "dead",
				"prev_action": str(state),
				"target": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else (str(attacker.name) if attacker != null and is_instance_valid(attacker) else ""),
				"reason": "killed",
				"score": 0.0,
				"hp": 0,
				"hp_max": max_hp,
				"motivation": 0.0,
				"danger": 0.0,
				"dist_target": 0.0,
				"extra": {"pos_x": global_position.x, "pos_y": global_position.y, "enemy_type": str(enemy_type)}
			})
		# P0: опыт за убийство делится между участниками атаки; убийца получает 50%,
		# остальные 50% — поровну; анти-оверлевел режет долю, если гоблин намного выше врага.
		if not is_camp_vermin:
			_grant_death_exp(attacker)
		if world != null and world.has_method("on_enemy_died"):
			world.on_enemy_died(self, attacker)
		queue_free()

func _grant_death_exp(attacker: Node) -> void:
	if exp_reward <= 0:
		return
	var remaining: int = maxi(0, exp_reward - _hit_xp_total)
	if remaining <= 0:
		return
	var participants: Array = []
	var seen := {}
	for id_v: Variant in attack_participants.keys():
		var p: Variant = attack_participants[id_v]
		if not is_instance_valid(p) or p == null:
			continue
		if ("alive" in p) and not bool(p.alive):
			continue
		if not p.has_method("gain_exp") or not ("goblin_name" in p):
			continue
		if not seen.has(p.get_instance_id()):
			seen[p.get_instance_id()] = true
			participants.append(p)
	var killer: Node = null
	if attacker != null and is_instance_valid(attacker) and attacker.has_method("gain_exp") and ("goblin_name" in attacker) and ("alive" not in attacker or bool(attacker.alive)):
		killer = attacker
		if not seen.has(attacker.get_instance_id()):
			seen[attacker.get_instance_id()] = true
			participants.append(attacker)
	if participants.is_empty():
		return
	var shares := {}
	if killer != null:
		var others: Array = participants.filter(func(p): return p != killer)
		if others.is_empty():
			shares[killer.get_instance_id()] = remaining
		else:
			var killer_share: int = int(ceil(float(remaining) * 0.65))
			shares[killer.get_instance_id()] = killer_share
			var rest: int = remaining - killer_share
			if rest > 0:
				var base: int = rest / others.size()
				var rem: int = rest % others.size()
				for i in range(others.size()):
					shares[others[i].get_instance_id()] = base + (1 if i < rem else 0)
	else:
		var base2: int = remaining / participants.size()
		var rem2: int = remaining % participants.size()
		for i in range(participants.size()):
			shares[participants[i].get_instance_id()] = base2 + (1 if i < rem2 else 0)
	var granted: int = 0
	for p: Variant in participants:
		var share: int = int(shares.get(p.get_instance_id(), 0))
		if share <= 0:
			continue
		var lvl_diff: int = 0
		if "level" in p:
			lvl_diff = maxi(0, int(p.level) - level)
		var decay: float = clampf(1.0 - 0.10 * float(lvl_diff), 0.25, 1.0)
		var amount: int = int(round(float(share) * decay))
		if amount > 0:
			if world != null and world.has_method("inc_stat"):
				world.inc_stat("kill_xp_earned", amount)
				world.inc_stat("kill_xp_participants_total")
			p.gain_exp(amount, "kill")
			granted += amount
	if granted > 0 and world != null and world.has_method("record_world_event"):
		world.record_world_event("enemy_kill_xp_split", {"enemy": name, "enemy_type": int(enemy_type), "level": level, "xp_total": exp_reward, "xp_hit": _hit_xp_total, "xp_remaining": remaining, "xp_granted": granted, "participants": participants.size()})

func gain_exp(amount: int) -> void:
	if amount <= 0:
		return
	if level >= level_cap:
		return
	exp_points += amount
	var leveled := false
	while exp_points >= exp_to_next and level < level_cap:
		exp_points -= exp_to_next
		level += 1
		_recalc_stats()
		hp = mini(max_hp, hp + 3)
		exp_to_next = maxi(10, int(ceil(float(exp_to_next_base) * (1.0 + 0.45 * float(level - 1)))))
		leveled = true
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("enemy_level_up")
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("enemy_level_up", {"enemy": name, "enemy_id": str(get_instance_id()), "level": level, "lair_id": lair_id})
	if level >= level_cap:
		exp_points = mini(exp_points, maxi(0, exp_to_next - 1))
	if leveled:
		if _logs_enabled():
			_log("[ENEMY] level_up %s level=%d cap=%d" % [name, level, level_cap])

func _logs_enabled() -> bool:
	if not RunMetrics.data_only:
		return true
	return world != null and ("verbose_logs" in world) and bool(world.verbose_logs)


func _request_redraw() -> void:
	if not RunMetrics.data_only:
		queue_redraw()


func _log(msg: String) -> void:
	if not _logs_enabled():
		return
	if world != null and world.has_method("_log"):
		world._log(msg)

func _is_debug_draw() -> bool:
	if world != null and "debug_draw" in world:
		return bool(world.debug_draw)
	var main_node := get_parent()
	if main_node != null and "debug_draw" in main_node:
		return bool(main_node.debug_draw)
	return false

func _draw() -> void:
	if RunMetrics.data_only:
		return
	var bob := sin(age_sec * 5.0) * 1.0
	var is_moving := path_index < path.size()
	var is_alert := state in [EnemyState.ALERT, EnemyState.CHASE]
	if _is_debug_draw():
		draw_arc(Vector2.ZERO, aggro_range, 0, TAU, 36, Color(1.0,0.6,0.2,0.15), 1.0)
		draw_arc(Vector2.ZERO, attack_range, 0, TAU, 28, Color(1.0,0.2,0.2,0.28), 1.5)
		draw_arc(Vector2.ZERO, leash_radius, 0, TAU, 40, Color(0.8,0.5,0.5,0.08), 1.0)
		var home_local := to_local(home_pos)
		draw_line(Vector2.ZERO, home_local, Color(0.8,0.5,0.5,0.12), 1.0)
		if role == "sally" and roam_radius > 0.0:
			draw_arc(to_local(home_pos), roam_radius, 0, TAU, 48, Color(1.0,0.3,0.3,0.10), 1.0)
		if lair_id >= 0:
			var f_dbg := ThemeDB.fallback_font
			if f_dbg != null:
				draw_string(f_dbg, Vector2(-14, -20), "L%d:%s lv%d" % [lair_id, role.substr(0, 3), level], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0,0.8,0.5,0.8))
	if _sprite_tex != null:
		draw_circle(Vector2(0, 4), _shadow_radius(), Color(0, 0, 0, 0.16))
		_draw_enemy_sprite(bob)
	else:
		match enemy_type:
			EnemyType.RAT:
				draw_circle(Vector2(0, 4), 6, Color(0,0,0,0.15))
				draw_circle(Vector2(0, 0 + bob), 6, Color(0.45, 0.35, 0.35))
				draw_circle(Vector2(6, -1 + bob), 3, Color(0.5, 0.4, 0.4))
				draw_circle(Vector2(-4, -4 + bob), 2, Color(0.55, 0.4, 0.4))
				draw_circle(Vector2(4, -4 + bob), 2, Color(0.55, 0.4, 0.4))
				draw_circle(Vector2(1, -1 + bob), 1, Color(1,0.2,0.2))
			EnemyType.ARCHER:
				draw_circle(Vector2(0, 5), 6, Color(0,0,0,0.15))
				draw_circle(Vector2(0, 0 + bob), 7, Color(0.5, 0.45, 0.25))
				draw_circle(Vector2(0, -9 + bob), 4, Color(0.75, 0.6, 0.45))
				var aim := 2.0 if is_alert else 0.0
				draw_arc(Vector2(7, -2 + bob), 7, -1.2 + aim*0.05, 1.2 + aim*0.05, 10, Color(0.6, 0.35, 0.15), 2.0)
				draw_line(Vector2(7, -9 + bob), Vector2(7, 5 + bob), Color(0.9,0.9,0.85), 1.0)
			EnemyType.BRUTE:
				draw_circle(Vector2(0, 6), 9, Color(0,0,0,0.18))
				draw_circle(Vector2(0, -1 + bob), 10, Color(0.45, 0.25, 0.25))
				draw_circle(Vector2(0, -13 + bob), 6, Color(0.55, 0.35, 0.3))
				draw_line(Vector2(-4,-17+bob), Vector2(-8,-24+bob), Color(0.9,0.85,0.7), 2.0)
				draw_line(Vector2(4,-17+bob), Vector2(8,-24+bob), Color(0.9,0.85,0.7), 2.0)
				draw_line(Vector2(10, 4+bob), Vector2(14, -14+bob), Color(0.45,0.3,0.15), 3.0)
				draw_circle(Vector2(14, -15+bob), 4, Color(0.4,0.3,0.25))
				if state == EnemyState.SLEEP:
					var fontz := ThemeDB.fallback_font
					if fontz != null:
						draw_string(fontz, Vector2(8, -20), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.9,0.9,1.0,0.8))
			EnemyType.WILD_BOAR:
				draw_circle(Vector2(0, 4+bob), 8, Color(0,0,0,0.15))
				draw_rect(Rect2(-10, -4 + bob, 20, 10), Color(0.35,0.25,0.2))
				draw_circle(Vector2(8, -1 + bob), 4, Color(0.45,0.34,0.28))
				draw_line(Vector2(11, -2+bob), Vector2(15, -4+bob), Color(0.9,0.9,0.85), 1.5)
				draw_line(Vector2(11, 2+bob), Vector2(15, 4+bob), Color(0.9,0.9,0.85), 1.5)
				if not provoked:
					draw_circle(Vector2(0, -14+bob), 2.0, Color(0.5,0.9,0.4,0.7))
			EnemyType.FOREST_SPIDER:
				draw_circle(Vector2(0, 2+bob), 6, Color(0.18,0.16,0.18))
				draw_circle(Vector2(0, -4+bob), 4, Color(0.25,0.2,0.25))
				for i in range(4):
					var sx := -8 + i*5
					draw_line(Vector2(sx, 2+bob), Vector2(sx-3, 8+bob), Color(0.2,0.18,0.2), 1.2)
					draw_line(Vector2(sx, 2+bob), Vector2(sx+3, 8+bob), Color(0.2,0.18,0.2), 1.2)
				draw_circle(Vector2(-2, -5+bob), 1, Color(0.8,0.2,0.2))
				draw_circle(Vector2(2, -5+bob), 1, Color(0.8,0.2,0.2))
			EnemyType.ROAD_RAIDER:
				draw_circle(Vector2(0, 5), 6, Color(0,0,0,0.15))
				draw_circle(Vector2(0, 0 + bob), 7, Color(0.45, 0.4, 0.35))
				draw_circle(Vector2(0, -9 + bob), 4, Color(0.7, 0.55, 0.4))
				draw_line(Vector2(-8,-2+bob), Vector2(-12,-10+bob), Color(0.5,0.35,0.2), 2.0)
				draw_line(Vector2(8,-2+bob), Vector2(12,-10+bob), Color(0.5,0.35,0.2), 2.0)
				draw_arc(Vector2(7, -2 + bob), 7, -1.2, 1.2, 10, Color(0.55, 0.35, 0.18), 2.0)
	if is_alert:
		if is_boss:
			var bdot: Rect2 = boss_bar_rect(bob)
			draw_circle(Vector2(bdot.position.x - 6.0, bdot.position.y + 3.0), 2.5, Color(1.0,0.3,0.2,0.9))
		else:
			draw_circle(Vector2(0, -30 + bob), 2.5, Color(1.0,0.3,0.2,0.9))
	if is_moving:
		draw_line(Vector2(-6, 8), Vector2(-10, 8), Color(0.8,0.8,0.7,0.2), 1.5)
	# hp bar
	var hp_ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var font := ThemeDB.fallback_font
	if is_boss:
		var bar: Rect2 = boss_bar_rect(bob)
		draw_rect(bar.grow(1.0), Color(0.75,0.62,0.30,0.9))
		draw_rect(bar, Color(0.08,0.06,0.10,0.88))
		var inner: Rect2 = bar.grow(-1.0)
		var fill: Color = Color(0.82,0.37,0.98,0.95) if hp_ratio >= 0.30 else Color(0.95,0.25,0.20,0.95)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * hp_ratio, inner.size.y)), fill)
		if font != null:
			draw_string(font, Vector2(bar.position.x, bar.position.y - 4.0), "ур.%d" % level, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 10, Color(1.0,0.88,0.6,0.95))
	else:
		draw_rect(Rect2(-8, -24 + bob, 16, 2), Color(0.1,0.1,0.1,0.6))
		draw_rect(Rect2(-8, -24 + bob, 16 * hp_ratio, 2), Color(0.9,0.3,0.25,0.9))
		if font != null:
			draw_string(font, Vector2(-8, -26 + bob), "lv%d" % level, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0,0.8,0.8,0.9))
