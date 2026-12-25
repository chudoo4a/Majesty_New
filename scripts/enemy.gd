extends Node2D

class_name Enemy

const SpriteStorage = preload("res://scripts/sprite_storage.gd")
const NavigationScript = preload("res://scripts/navigation.gd")

enum EnemyType { RAT, ARCHER, BRUTE, WILD_BOAR, FOREST_SPIDER, ROAD_RAIDER }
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
var world: Node = null

var path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var _think_timer: float = 0.0
var _attack_cd: float = 0.0
var _bob_t: float = 0.0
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
	_sprite_tex = _load_sprite_texture()
	if _sprite_tex != null:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_enter_state(_default_idle_state())

func _enemy_sheet_id() -> String:
	match enemy_type:
		EnemyType.RAT: return "enemy_rat"
		EnemyType.ARCHER: return "enemy_archer"
		EnemyType.BRUTE: return "enemy_brute"
		EnemyType.WILD_BOAR: return "enemy_wild_boar"
		EnemyType.FOREST_SPIDER: return "enemy_forest_spider"
		EnemyType.ROAD_RAIDER: return "enemy_road_raider"
	return "enemy_rat"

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
					if (enemy_type == EnemyType.ARCHER or enemy_type == EnemyType.ROAD_RAIDER) and d > 42.0:
						return 4
					return 3
			return 1
		EnemyState.WANDER_HOME, EnemyState.PATROL, EnemyState.RETURN_HOME, EnemyState.ROAM, EnemyState.ALERT:
			return 1
		_:
			return 0

func _shadow_radius() -> float:
	match enemy_type:
		EnemyType.RAT: return 5.0
		EnemyType.BRUTE: return 10.0
		EnemyType.WILD_BOAR: return 8.0
		EnemyType.FOREST_SPIDER: return 7.0
		_: return 6.0

func _sprite_scale() -> float:
	match enemy_type:
		EnemyType.FOREST_SPIDER: return 0.52
		_: return 0.55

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
	var bob_off := Vector2(0.0, -absf(sin(_bob_t * 8.0)) * 1.5) if moving_row else Vector2(0.0, bob * 0.25)
	var dst_pos := feet + bob_off - pivot * s
	draw_texture_rect_region(_sprite_tex, Rect2(dst_pos, Vector2(cw, ch) * s), src, Color(1, 1, 1, 1))
	return true

func _default_idle_state() -> EnemyState:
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
var neutral: bool = false
# Множители, которые сохраняются при пересчёте статов (давление мира / крысы стоянки)
var hp_mult: float = 1.0
var dmg_mult: float = 1.0

func _apply_type_stats() -> void:
	neutral = false
	provoked = false
	match enemy_type:
		EnemyType.RAT:
			_base_move_speed = 58.0; _base_max_hp = 12; _base_attack_damage = 2; attack_range = 16.0; _base_attack_cooldown = 0.7; aggro_range = 180.0
			strength = 2; agility = 5; armor = 0; _base_exp_reward = 8
			home_radius = 90.0; leash_radius = 220.0; is_smart = false
		EnemyType.ARCHER:
			_base_move_speed = 36.0; _base_max_hp = 16; _base_attack_damage = 5; attack_range = 140.0; _base_attack_cooldown = 1.4; aggro_range = 260.0
			strength = 4; agility = 3; armor = 1; _base_exp_reward = 14
			home_radius = 120.0; leash_radius = 320.0; is_smart = true
		EnemyType.BRUTE:
			_base_move_speed = 32.0; _base_max_hp = 40; _base_attack_damage = 8; attack_range = 20.0; _base_attack_cooldown = 1.2; aggro_range = 300.0
			strength = 7; agility = 1; armor = 3; _base_exp_reward = 25
			home_radius = 110.0; leash_radius = 280.0; is_smart = false
		EnemyType.WILD_BOAR:
			_base_move_speed = 72.0; _base_max_hp = 28; _base_attack_damage = 6; attack_range = 14.0; _base_attack_cooldown = 0.9; aggro_range = 90.0
			strength = 5; agility = 4; armor = 1; _base_exp_reward = 18
			home_radius = 120.0; leash_radius = 260.0; is_smart = false
			neutral = true
		EnemyType.FOREST_SPIDER:
			_base_move_speed = 92.0; _base_max_hp = 16; _base_attack_damage = 5; attack_range = 14.0; _base_attack_cooldown = 0.8; aggro_range = 140.0
			strength = 3; agility = 6; armor = 0; _base_exp_reward = 16
			home_radius = 70.0; leash_radius = 220.0; is_smart = false
		EnemyType.ROAD_RAIDER:
			_base_move_speed = 62.0; _base_max_hp = 18; _base_attack_damage = 5; attack_range = 170.0; _base_attack_cooldown = 1.3; aggro_range = 240.0
			strength = 4; agility = 4; armor = 1; _base_exp_reward = 16
			home_radius = 150.0; leash_radius = 340.0; is_smart = true
	_recalc_stats()

func _recalc_stats() -> void:
	var raw_hp: float = float(_base_max_hp + strength * 1 + (level - 1) * 2)
	var raw_dmg: float = float(_base_attack_damage + int(floor(strength * 0.5)) + (level - 1))
	max_hp = maxi(1, int(round(raw_hp * maxf(0.05, hp_mult))))
	attack_damage = maxi(1, int(round(raw_dmg * maxf(0.05, dmg_mult))))
	move_speed = _base_move_speed + agility * 1.0
	attack_cooldown = maxf(0.3, _base_attack_cooldown - agility * 0.02)
	exp_reward = _base_exp_reward + (level - 1) * 5

func passive_xp_rate() -> float:
	var base_interval: float = 45.0
	match enemy_type:
		EnemyType.RAT: base_interval = 30.0
		EnemyType.ARCHER: base_interval = 45.0
		EnemyType.BRUTE: base_interval = 60.0
		EnemyType.WILD_BOAR: base_interval = 40.0
		EnemyType.FOREST_SPIDER: base_interval = 35.0
		EnemyType.ROAD_RAIDER: base_interval = 50.0
	if lair_id >= 0:
		base_interval *= 0.75
	if lair != null and is_instance_valid(lair) and lair.has_method("is_leader") and lair.is_leader(self):
		base_interval *= 0.5
	base_interval *= 1.0 + 0.2 * float(maxi(0, level - 1))
	if world != null and "world_pressure_level" in world:
		base_interval *= maxf(0.5, 1.0 - float(world.world_pressure_level) * 0.02)
	return maxf(5.0, base_interval)


func passive_xp_amount() -> int:
	return 1


func _update_passive_xp(delta: float) -> void:
	if is_camp_vermin:
		return
	_xp_timer += delta
	var interval: float = passive_xp_rate()
	if _xp_timer >= interval:
		_xp_timer = 0.0
		var before: int = level
		gain_exp(passive_xp_amount())
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("enemy_passive_xp_tick")
		if level > before and world != null and world.has_method("record_world_event"):
			world.record_world_event("enemy_level_up_passive", {"enemy": name, "level": level, "lair_id": lair_id})


func _update_lod() -> void:
	var cam_pos: Vector2 = global_position
	if world != null:
		if "camera" in world and world.camera != null and is_instance_valid(world.camera):
			cam_pos = world.camera.global_position
		elif king != null and is_instance_valid(king):
			cam_pos = king.global_position
	var d: float = global_position.distance_to(cam_pos)
	if d > 800.0:
		_lod_level = 2
	elif d > 500.0:
		_lod_level = 1
	else:
		_lod_level = 0
	if state in [EnemyState.CHASE, EnemyState.ALERT]:
		_lod_level = 0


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
	if map == null or lair_id >= 0:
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
		_log("FORAGE food=%s src=%s" % [food_kind, food_source])
	_enter_state(EnemyState.HOME_IDLE)


func _pick_life_substate() -> String:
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
	if sub == "hoard" and (lair_id < 0 or lair == null or not is_instance_valid(lair) or not lair.alive):
		sub = "scavenge"
	life_substate = sub
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("enemy_peaceful_state_total")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("enemy_life_state", {"enemy": name, "substate": sub, "lair_id": lair_id, "age": age_sec})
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
	if world != null and world.has_method("is_sim_active") and not world.is_sim_active():
		return
	age_sec += delta
	_update_lod()
	_bob_t += delta
	# Далёкий оффскрин (LOD 2, кроме CHASE/ALERT): обновляем пачками по 0.1 с,
	# чтобы монстры за пределами экрана не тикали полный _process каждый кадр.
	if _lod_level >= 2 and state not in [EnemyState.CHASE, EnemyState.ALERT]:
		_lod2_accum += delta
		if _lod2_accum < LOD2_TICK_INTERVAL:
			return
		delta = _lod2_accum
		_lod2_accum = 0.0
	else:
		_lod2_accum = 0.0
	_attack_cd = maxf(0.0, _attack_cd - delta)
	idle_timer = maxf(0.0, idle_timer - delta)
	search_timer = maxf(0.0, search_timer - delta)
	_retreat_cd = maxf(0.0, _retreat_cd - delta)
	_update_passive_xp(delta)
	_update_life_systems(delta)
	_update_lair_healing(delta)
	if role == "sally" and state in [EnemyState.ROAM, EnemyState.CHASE, EnemyState.ALERT]:
		_roam_timer -= delta
		if _roam_timer <= 0.0:
			_finish_sally()
			return
	# LOD 2 (далёкий оффскрин): только таймеры/пассивный XP, без _think, pathfinding-перецеливания и отрисовки;
	# но _act продолжает вести уже выбранный маршрут/сон/охрану, иначе PATROL/ROAM замерзают навсегда.
	# Умные монстры всё же слышат громкий шум рядом со своим логовом.
	if _lod_level >= 2 and state not in [EnemyState.CHASE, EnemyState.ALERT, EnemyState.RETURN_HOME]:
		if _try_hear_noise():
			return
		if state in [EnemyState.HOME_IDLE, EnemyState.SLEEP, EnemyState.GUARD, EnemyState.WANDER_HOME, EnemyState.PATROL, EnemyState.ROAM]:
			_act(delta)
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
		queue_redraw()

func _enter_state(new_state: EnemyState) -> void:
	var prev := state
	state = new_state
	path = PackedVector2Array()
	path_index = 0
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
			search_timer = 2.0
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
	# sense targets
	var sensed: Node2D = _sense_target()
	if sensed != null:
		_target = sensed
		last_seen_pos = sensed.global_position
		if state in [EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.SLEEP, EnemyState.PATROL, EnemyState.GUARD, EnemyState.RETURN_HOME, EnemyState.ROAM]:
			if is_smart:
				_enter_state(EnemyState.ALERT)
				if world != null and world.has_method("alert_enemies_near"):
					world.alert_enemies_near(global_position, 160.0, _target)
			else:
				_enter_state(EnemyState.CHASE)
		elif state == EnemyState.ALERT:
			# will transition after alert timer
			pass
	else:
		# no target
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
		if global_position.distance_to(home_pos) > effective_leash:
			var allow_overleash := (enemy_type == EnemyType.BRUTE and _target != null and is_instance_valid(_target) and _target == king and global_position.distance_to(king.global_position) < 120.0)
			if not allow_overleash:
				_target = null
				if role == "sally" and roam_radius > 0.0:
					_finish_sally()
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
					# move to last seen position once, then wait
					if path.is_empty():
						_go_to(last_seen_pos)
					_move_along_path(delta * 0.7)
					if _arrived_path_end():
						search_timer = 0.0
						_enter_state(EnemyState.RETURN_HOME)
				else:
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
				if lair.has_method("add_treasure"):
					lair.add_treasure(1)
				_enter_state(EnemyState.HOME_IDLE)
				return
			if _arrived_path_end():
				if state == EnemyState.RETURN_HOME:
					if neutral:
						provoked = false
					_enter_state(_default_idle_state())
				elif state == EnemyState.PATROL:
					_enter_state(EnemyState.GUARD)
				else:
					if neutral:
						provoked = false
					if life_substate == "hoard" and lair != null and is_instance_valid(lair) and lair.alive and global_position.distance_to(lair.global_position) < 100.0:
						if lair.has_method("add_treasure"):
							lair.add_treasure(1)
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
				if _arrived_path_end():
					_arrive_retreat()

func _arrive_retreat() -> void:
	_retreat_cd = 15.0
	_target = null
	role = "resident"
	_roam_timer = 0.0
	_lair_heal_timer = 10.0
	_lair_heal_acc = 0.0
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("lair_retreat")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("lair_retreat", {"enemy": name, "lair_id": lair_id, "hp": hp, "hp_max": max_hp, "age": age_sec})
	_enter_state(_default_idle_state())

func _finish_sally() -> void:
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
	_start_life_substate(_pick_life_substate())

func _pick_home_wander_target() -> void:
	if map == null:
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
	# brute prefers king
	if king != null and is_instance_valid(king):
		var dk: float = global_position.distance_to(king.global_position)
		if dk < r:
			if enemy_type == EnemyType.BRUTE:
				return king
			if best == null and not (neutral and not provoked):
				best = king
	return best

func _chase_and_attack(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_target = _sense_target()
		if _target == null:
			_enter_state(EnemyState.RETURN_HOME)
			return
	last_seen_pos = _target.global_position
	var d: float = global_position.distance_to(_target.global_position)
	if enemy_type == EnemyType.ARCHER:
		if d > attack_range:
			_move_toward(_target.global_position, delta)
		elif d < attack_range * 0.5:
			var away: Vector2 = global_position + (global_position - _target.global_position).normalized() * 40.0
			_move_toward(away, delta)
		else:
			_try_attack()
	else:
		if d > attack_range:
			_move_toward(_target.global_position, delta)
		else:
			_try_attack()

func _move_toward(pos: Vector2, delta: float) -> void:
	if path.is_empty() or path_index >= path.size() or randf() < 0.02:
		if map != null:
			path = map.get_path_world(global_position, pos)
			path_index = NavigationScript.start_index(path, global_position, 4.0)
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
	_move_along_path(delta)

func _go_to(pos: Vector2) -> void:
	if map == null:
		return
	path = map.get_path_world(global_position, pos)
	path_index = NavigationScript.start_index(path, global_position, 4.0)

func _move_along_path(delta: float) -> void:
	if path_index >= path.size():
		return
	var biome_mult := 1.0
	if map != null and map.has_method("get_move_mult_at_world"):
		biome_mult = map.get_move_mult_at_world(global_position)
	var step: float = move_speed * biome_mult * delta
	var res: Dictionary = NavigationScript.step_along_path(path, path_index, global_position, step, false)
	global_position = res.position
	path_index = int(res.path_index)
	var move_dir: Vector2 = res.dir
	if move_dir.length_squared() > 0.0001:
		_facing_vec = move_dir

func _arrived_path_end() -> bool:
	return NavigationScript.is_finished(path, path_index)

func _try_attack() -> void:
	if _attack_cd > 0.0 or _target == null or not is_instance_valid(_target):
		return
	_attack_cd = attack_cooldown
	if _target.has_method("take_damage"):
		_target.take_damage(attack_damage, self)

func take_damage(amount: int, attacker: Node = null) -> void:
	if not alive:
		return
	if neutral:
		provoked = true
	var hp_before := hp
	var reduced: int = maxi(1, amount - armor)
	hp -= reduced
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
		if state in [EnemyState.HOME_IDLE, EnemyState.WANDER_HOME, EnemyState.SLEEP, EnemyState.PATROL, EnemyState.GUARD, EnemyState.RETURN_HOME, EnemyState.ROAM]:
			state = EnemyState.CHASE
			if is_smart and world != null and world.has_method("alert_enemies_near"):
				world.alert_enemies_near(global_position, 160.0, attacker)
	# Инстинкт самосохранения: раненый монстр логова/вылазка отступает к логову при критическом HP
	if hp > 0 and _retreat_cd <= 0.0 and lair != null and is_instance_valid(lair) and lair.alive and state != EnemyState.RETREAT and role in ["sally", "resident"]:
		var retreat_threshold: float = 0.30 if role == "resident" else retreat_hp_ratio
		if retreat_threshold > 0.0 and float(hp) <= float(max_hp) * retreat_threshold:
			_enter_state(EnemyState.RETREAT)
			if world != null and world.has_method("record_world_event"):
				var meta: Dictionary = {"enemy": name, "lair_id": lair_id, "hp": hp, "hp_max": max_hp, "age": age_sec, "role": role}
				world.record_world_event("lair_retreat_start", meta)
				world.record_world_event("enemy_retreat_to_lair", meta)
	if hp <= 0:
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
		# Exp goes only to killer. Крысы стоянки — анти-AFK: только 1 опыт в main.on_enemy_died.
		if not is_camp_vermin and attacker != null and is_instance_valid(attacker) and attacker.has_method("gain_exp"):
			attacker.gain_exp(exp_reward)
		if world != null and world.has_method("on_enemy_died"):
			world.on_enemy_died(self, attacker)
		queue_free()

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
		_log("[ENEMY] level_up %s level=%d cap=%d" % [name, level, level_cap])

func _log(msg: String) -> void:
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
	var bob := sin(_bob_t * 5.0) * 1.0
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
		draw_circle(Vector2(0, -30 + bob), 2.5, Color(1.0,0.3,0.2,0.9))
	if is_moving:
		draw_line(Vector2(-6, 8), Vector2(-10, 8), Color(0.8,0.8,0.7,0.2), 1.5)
	# hp bar
	var hp_ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(-8, -24 + bob, 16, 2), Color(0.1,0.1,0.1,0.6))
	draw_rect(Rect2(-8, -24 + bob, 16 * hp_ratio, 2), Color(0.9,0.3,0.25,0.9))
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(-8, -26 + bob), "lv%d" % level, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0,0.8,0.8,0.9))
