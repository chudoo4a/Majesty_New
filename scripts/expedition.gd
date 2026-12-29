extends Node2D
const RunMetrics = preload("res://scripts/run_metrics.gd")
## Цели похода-экспедиции (шаг 3): куски ключа → портал, пленники, обряд.
## Работает и как standalone-цель (Main.objective_mode), и как миссия Goal.PORTAL/Goal.RITUAL.
## Не меняет существующие enum StimulusType (WHIP==3) и инварианты отряда.

const Enemy = preload("res://scripts/enemy.gd")
const GoblinScript = preload("res://scripts/goblin.gd")
const KEY_TEX := preload("res://assets/sprites/items/portal_key/portal_key.png")
const CAGE_TEX := preload("res://assets/sprites/buildings/cage/cage.png")
const PORTAL_CLOSED_TEX := preload("res://assets/sprites/buildings/portal/portal_closed.png")
const PORTAL_OPEN_TEX := preload("res://assets/sprites/buildings/portal/portal_open.png")
const RITUAL_TEX := preload("res://assets/sprites/buildings/ritual_circle/ritual_circle.png")

var world: Node = null
var mode: String = "portal" # "portal" | "ritual"
var required_keys: int = 3
var keys_collected: int = 0
var portal_active: bool = false
var portal_pos: Vector2 = Vector2.ZERO
var key_points: Array = [] # {pos: Vector2, taken: bool}

var required_rescues: int = 2
var rescued: int = 0
var cages: Array = [] # {pos: Vector2, taken: bool, channel: float, by: Node}
var cage_guards: Array = [] # по индексу клетки: Array живых/павших стражей-монстров
var key_guards: Array = [] # по индексу куска ключа: Array стражей-монстров
var _guard_scale_timer: float = 0.0
const GUARD_PACK_SIZE: int = 4
const GUARD_MAX_LEVEL: int = 7
## Этап C: составы стражей экспедиции по биому точки (уровень ceil(avg)+1 не меняется).
const GUARD_PACKS_BY_BIOME := {
	"meadow": {
		"key": [Enemy.EnemyType.RAT, Enemy.EnemyType.FIELD_HARRIER, Enemy.EnemyType.ARCHER],
		"cage": [Enemy.EnemyType.RAT, Enemy.EnemyType.FIELD_HARRIER, Enemy.EnemyType.ARCHER],
	},
	"old_road": {
		"key": [Enemy.EnemyType.RAT, Enemy.EnemyType.ROAD_RAIDER, Enemy.EnemyType.ARCHER],
		"cage": [Enemy.EnemyType.RAT, Enemy.EnemyType.ROAD_RAIDER, Enemy.EnemyType.ARCHER, Enemy.EnemyType.SICKLE_BANDIT],
	},
	"dark_forest": {
		"key": [Enemy.EnemyType.RAT, Enemy.EnemyType.MUSHROOM_SPROUT, Enemy.EnemyType.FOREST_SPIDER, Enemy.EnemyType.ARCHER],
		"cage": [Enemy.EnemyType.RAT, Enemy.EnemyType.FOREST_SPIDER, Enemy.EnemyType.BONE_SLIME, Enemy.EnemyType.ARCHER],
	},
	"bog": {
		"key": [Enemy.EnemyType.RAT, Enemy.EnemyType.DROWNED_ONE, Enemy.EnemyType.MUSHROOM_SPROUT, Enemy.EnemyType.ARCHER],
		"cage": [Enemy.EnemyType.RAT, Enemy.EnemyType.DROWNED_ONE, Enemy.EnemyType.FOREST_SPIDER, Enemy.EnemyType.ARCHER],
	},
	"rocky_ridge": {
		"key": [Enemy.EnemyType.RAT, Enemy.EnemyType.ROAD_RAIDER, Enemy.EnemyType.ARCHER, Enemy.EnemyType.BRUTE],
		"cage": [Enemy.EnemyType.RAT, Enemy.EnemyType.FOREST_SPIDER, Enemy.EnemyType.ARCHER, Enemy.EnemyType.BRUTE],
	},
}
const GUARD_SCALE_FREEZE_RADIUS: float = 350.0
const PRISONER_TYPE_WEIGHTS: Array = [3, 2, 2, 2, 1, 1] # peon, carrier, warrior, gatherer, archer, drummer

var ritual_pos: Vector2 = Vector2.ZERO
var ritual_required: float = 50.0
var ritual_hold: float = 0.0
var ritual_active: bool = false
var ritual_done: bool = false
var ritual_cooldown: float = 0.0
var ritual_contested: float = 0.0
var _rng := RandomNumberGenerator.new()
var _redraw_acc: float = 0.0
var _tick_accum: float = 0.0
const TICK_INTERVAL: float = 0.05

func setup(w: Node, m: String) -> void:
	world = w
	mode = m
	if mode == "portal":
		required_rescues = 0
		required_keys = 3
	else:
		required_rescues = 2
		required_keys = 3
	if world.map != null:
		_rng.seed = int(world.map.map_seed) + 4242
	var half := Vector2(float(world.tile_size) / 2.0, float(world.tile_size) / 2.0)
	portal_pos = world.map.grid_to_world(world.map.finish_cell) + half
	_place_keys()
	_spawn_key_guards()
	if required_rescues > 0:
		_place_cages()
		_spawn_guards()
		ritual_pos = _pick_off_route(0.72, 1.0, 150.0)
	z_as_relative = false
	z_index = 6
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("expedition_started", {
			"mode": mode, "keys_required": required_keys, "rescues_required": required_rescues,
			"ritual_seconds": ritual_required, "portal_x": portal_pos.x, "portal_y": portal_pos.y,
		})
	if world != null and world.has_method("_show_note"):
		if mode == "portal":
			world._show_note("Цель: собрать %d кусков ключа и активировать портал" % required_keys)
		else:
			world._show_note("Цель: %d ключа, спасти %d пленных, провести обряд" % [required_keys, required_rescues])

func _world_pos(cell: Vector2i) -> Vector2:
	return world.map.grid_to_world(cell) + Vector2(float(world.tile_size) / 2.0, float(world.tile_size) / 2.0)

func _start_pos() -> Vector2:
	return _world_pos(world.map.start_cell)

func _finish_pos() -> Vector2:
	return _world_pos(world.map.finish_cell)

func _snap_walkable(pos: Vector2) -> Vector2:
	if world == null or world.map == null:
		return pos
	var cell: Vector2i = world.map.world_to_grid(pos)
	if not world.map.is_walkable(cell):
		cell = world.map.find_nearest_walkable(cell, 18)
	if cell.x < 0:
		return _start_pos()
	return _world_pos(cell)

func _reachable_from_start(pos: Vector2) -> bool:
	if world == null or world.map == null:
		return true
	if world.map.has_method("same_component"):
		return world.map.same_component(_start_pos(), pos)
	return not world.map.get_path_world(_start_pos(), pos).is_empty()

func _reachable_both(pos: Vector2) -> bool:
	if world == null or world.map == null:
		return true
	if world.map.has_method("same_component"):
		return world.map.same_component(_start_pos(), pos) and world.map.same_component(_finish_pos(), pos)
	return not world.map.get_path_world(_start_pos(), pos).is_empty() and not world.map.get_path_world(_finish_pos(), pos).is_empty()

func _pick_off_route(t: float, side: float, dist: float) -> Vector2:
	var a: Vector2 = _start_pos()
	var b: Vector2 = _finish_pos()
	var base: Vector2 = a.lerp(b, t)
	var dir: Vector2 = b - a
	# P1: ключи/клетки/обряд привязаны к фактическому маршруту, а не к прямой старт–финиш.
	if world != null and world.map != null and world.map.has_method("sample_route"):
		var sample: Array = world.map.sample_route(t)
		if sample.size() >= 2:
			base = sample[0]
			dir = sample[1]
	if dir.length() < 1.0:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x) * side
	for mult: float in [1.0, 0.8, 0.6, 1.25]:
		var cand: Vector2 = _snap_walkable(base + perp * dist * mult)
		if _reachable_both(cand):
			return cand
	# fallback: ближайшая достижимая точка рядом с маршрутом
	for i in range(1, 12):
		var tt: float = clampf(t + 0.04 * float(i), 0.1, 0.9)
		var p2: Vector2 = _snap_walkable(a.lerp(b, tt))
		if _reachable_both(p2):
			return p2
	return _snap_walkable(base)

func _place_keys() -> void:
	var ts: Array[float] = [0.24, 0.5, 0.78]
	if required_keys == 4:
		ts = [0.2, 0.42, 0.62, 0.82]
	var map_scale: float = 1.0
	if world != null:
		if world.has_method("_world_scale"):
			map_scale = float(world._world_scale())
		elif "map" in world and world.map != null and "map_width" in world.map:
			map_scale = maxf(float(world.map.map_width) / 64.0, float(world.map.map_height) / 48.0)
	var off_scale: float = pow(clampf(1.75 / maxf(1.0, map_scale), 0.75, 1.0), 0.5)
	# Этап 8 (sc≥4): off_scale зажат клампом 0.75 и на ×2 длинном тракте ключи
	# оказываются почти на маршруте — смещение привязывается к длине маршрута.
	var key_off: float = -1.0
	if map_scale >= 4.0:
		key_off = clampf(_route_length() * 0.035, 280.0, 700.0)
	for i in range(required_keys):
		var t: float = ts[i] if i < ts.size() else 0.5
		var side: float = -1.0 if (i % 2) == 0 else 1.0
		var dist: float = (key_off + float(i) * 30.0) if key_off >= 0.0 else (300.0 + float(i) * 30.0) * off_scale
		var pos: Vector2 = _pick_off_route(t, side, dist)
		key_points.append({"pos": pos, "taken": false})

func _place_cages() -> void:
	var ts: Array[float] = [0.2, 0.48, 0.8]
	var sides: Array[float] = [1.0, -1.0, 1.0]
	# Этап 8 (sc≥4): клетки — та же привязка к длине маршрута, что и ключи.
	var cage_off: float = -1.0
	if world != null and world.has_method("_world_scale") and float(world._world_scale()) >= 4.0:
		cage_off = clampf(_route_length() * 0.035, 280.0, 700.0)
	for i in range(3):
		var d: float = (cage_off + float(i % 2) * 40.0) if cage_off >= 0.0 else (330.0 + float(i % 2) * 40.0)
		var pos: Vector2 = _pick_off_route(ts[i], sides[i], d)
		cages.append({"pos": pos, "taken": false, "channel": 0.0, "by": null})

## Длина фактического маршрута тракта в px (0.0, если карта недоступна).
func _route_length() -> float:
	if world == null or not ("map" in world) or world.map == null or not world.map.has_method("get_route_world"):
		return 0.0
	var pts: PackedVector2Array = world.map.get_route_world()
	var total: float = 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total

func _squad_avg_level() -> float:
	var gs: Array = _alive_goblins()
	if gs.is_empty():
		return 1.0
	var total: float = 0.0
	for g: Variant in gs:
		total += float(int(g.level)) if ("level" in g) else 1.0
	return total / float(gs.size())

func _guard_target_level() -> int:
	# Стражи всегда на уровень выше среднего уровня отряда короля (и не ниже 2), но не выше 5.
	return clampi(int(ceil(_squad_avg_level())) + 1, 2, GUARD_MAX_LEVEL)

func _squad_near(pos: Vector2, radius: float) -> bool:
	for g: Variant in _alive_goblins():
		if g is Node2D and pos.distance_to((g as Node2D).global_position) <= radius:
			return true
	if world != null and world.king != null and is_instance_valid(world.king) and world.king is Node2D:
		return pos.distance_to((world.king as Node2D).global_position) <= radius
	return false

func _scale_guard(e: Variant, lvl: int) -> void:
	if e == null or not is_instance_valid(e) or not ("level" in e):
		return
	if int(e.level) < lvl:
		e.level = lvl
		if "level_cap" in e:
			e.level_cap = maxi(int(e.level_cap), lvl)
		if e.has_method("_recalc_stats"):
			e._recalc_stats()
		if "hp" in e and "max_hp" in e:
			e.hp = e.max_hp

func _spawn_guard_pack(center: Vector2, types: Array, guard_lvl: int) -> Array:
	var pack: Array = []
	if world == null or not world.has_method("_spawn_enemy_home"):
		return pack
	for gi in range(types.size()):
		var ang: float = TAU * (float(gi) / float(maxi(1, types.size()))) + 0.7
		var gp: Vector2 = _snap_walkable(center + Vector2(cos(ang), sin(ang)) * 56.0)
		var no_patrol: Array[Vector2] = []
		var ge: Variant = world._spawn_enemy_home(types[gi], gp, center, no_patrol, false, null, "guard")
		_scale_guard(ge, guard_lvl)
		if ge != null and is_instance_valid(ge):
			pack.append(ge)
	return pack

func _pack_meta(kind: String, index: int, types: Array, guard_lvl: int) -> Dictionary:
	var tnames: Array = []
	for tt: Variant in types:
		tnames.append(str(Enemy.EnemyType.keys()[int(tt)]))
	return {"kind": kind, "index": index, "count": types.size(), "types": tnames, "level": guard_lvl}

func _guard_types_for(kind: String, center: Vector2) -> Array:
	# Этап C: состав стражи зависит от биома точки (мягко: неизвестный биом → луг).
	var biome: String = "meadow"
	if world != null and ("map" in world) and world.map != null and world.map.has_method("get_biome_at_world"):
		biome = str(world.map.get_biome_at_world(center))
	var packs: Dictionary = GUARD_PACKS_BY_BIOME.get(biome, GUARD_PACKS_BY_BIOME["meadow"])
	var types: Array = packs.get(kind, packs.get("key", []))
	return types.duplicate()

func _spawn_key_guards() -> void:
	if world == null or not world.has_method("_spawn_enemy_home"):
		return
	key_guards.clear()
	var guard_lvl: int = _guard_target_level()
	var packs_meta: Array = []
	for ki in range(key_points.size()):
		var center: Vector2 = key_points[ki]["pos"]
		var types: Array = _guard_types_for("key", center)
		key_guards.append(_spawn_guard_pack(center, types, guard_lvl))
		packs_meta.append(_pack_meta("key", ki, types, guard_lvl))
	if world.has_method("record_world_event"):
		world.record_world_event("expedition_key_guards_spawned", {"keys": key_points.size(), "level": guard_lvl, "packs": packs_meta})

func _spawn_guards() -> void:
	if world == null or not world.has_method("_spawn_enemy_home"):
		return
	cage_guards.clear()
	var guard_lvl: int = _guard_target_level()
	var packs_meta: Array = []
	for ci in range(cages.size()):
		var center: Vector2 = cages[ci]["pos"]
		var types: Array = _guard_types_for("cage", center)
		cage_guards.append(_spawn_guard_pack(center, types, guard_lvl))
		packs_meta.append(_pack_meta("cage", ci, types, guard_lvl))
	if world.has_method("record_world_event"):
		world.record_world_event("expedition_guards_spawned", {"cages": cages.size(), "pack": GUARD_PACK_SIZE, "level": guard_lvl, "packs": packs_meta})

func _update_guard_pack(delta: float) -> void:
	# Динамическая подстройка: если отряд прокачался, живые стражи подтягивают уровень под ceil(avg)+1 (кап 5).
	_guard_scale_timer -= delta
	if _guard_scale_timer > 0.0:
		return
	_guard_scale_timer = 1.0
	var target_lvl: int = _guard_target_level()
	# Клетки пленных
	for ci in range(mini(cage_guards.size(), cages.size())):
		if bool(cages[ci]["taken"]):
			continue
		var cpos: Vector2 = cages[ci]["pos"]
		# Не пересчитываем и не лечим стражей, пока отряд/король рядом (бой уже идёт).
		if _squad_near(cpos, GUARD_SCALE_FREEZE_RADIUS):
			continue
		for e: Variant in cage_guards[ci]:
			if e != null and is_instance_valid(e) and (not ("alive" in e) or bool(e.alive)) and int(e.level) < target_lvl:
				_scale_guard(e, target_lvl)
				if world != null and world.has_method("record_world_event"):
					world.record_world_event("expedition_guard_scaled", {"cage_index": ci, "kind": "cage", "level": target_lvl})
	# Куски ключа
	for ki in range(mini(key_guards.size(), key_points.size())):
		if bool(key_points[ki]["taken"]):
			continue
		var kpos: Vector2 = key_points[ki]["pos"]
		if _squad_near(kpos, GUARD_SCALE_FREEZE_RADIUS):
			continue
		for e: Variant in key_guards[ki]:
			if e != null and is_instance_valid(e) and (not ("alive" in e) or bool(e.alive)) and int(e.level) < target_lvl:
				_scale_guard(e, target_lvl)
				if world != null and world.has_method("record_world_event"):
					world.record_world_event("expedition_guard_scaled", {"key_index": ki, "kind": "key", "level": target_lvl})

func _random_prisoner_type() -> int:
	var total: int = 0
	for w: Variant in PRISONER_TYPE_WEIGHTS:
		total += int(w)
	var roll: int = _rng.randi_range(0, maxi(1, total) - 1)
	for ti in range(PRISONER_TYPE_WEIGHTS.size()):
		roll -= int(PRISONER_TYPE_WEIGHTS[ti])
		if roll < 0:
			return ti
	return 0

func _alive_goblins() -> Array:
	if world == null or not world.has_method("get_goblins"):
		return []
	var out: Array = []
	for g: Variant in world.get_goblins():
		if is_instance_valid(g) and (not ("alive" in g) or bool(g.alive)):
			out.append(g)
	return out

func _nearest_goblin(pos: Vector2, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d: float = max_dist
	var list: Array = _alive_goblins()
	if world != null and world.king != null and is_instance_valid(world.king):
		list.append(world.king)
	for g: Variant in list:
		if not is_instance_valid(g) or not (g is Node2D):
			continue
		var d: float = pos.distance_to((g as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = g
	return best

func _enemies_near(pos: Vector2, radius: float) -> int:
	if world == null:
		return 0
	var n: int = 0
	if world.has_method("get_enemies"):
		for e: Variant in world.get_enemies():
			if not is_instance_valid(e):
				continue
			if "alive" in e and not bool(e.alive):
				continue
			if ("neutral" in e) and bool(e.neutral) and not (("provoked" in e) and bool(e.provoked)):
				continue
			# Отступающие/спящие/возвращающиеся домой враги не считаются угрозой каналу,
			# но страж клетки — угроза в любом состоянии, а возвращающийся к точке рядом — тоже.
			if ("state" in e) and int(e.state) in [2, 7, 9]:
				var is_guard_e: bool = ("role" in e) and str(e.role) == "guard"
				var returning_near: bool = int(e.state) == 7 and ("home_pos" in e) and (e as Node2D).home_pos.distance_to(pos) <= 240.0
				if not is_guard_e and not returning_near:
					continue
			if pos.distance_to((e as Node2D).global_position) <= radius:
				n += 1
	if world.has_method("get_human_combatants"):
		for h: Variant in world.get_human_combatants():
			if is_instance_valid(h) and (not ("alive" in h) or bool(h.alive)):
				if pos.distance_to((h as Node2D).global_position) <= radius:
					n += 1
	return n

func _collect_key(i: int, by: Node = null) -> void:
	if i < 0 or i >= key_points.size() or bool(key_points[i]["taken"]):
		return
	key_points[i]["taken"] = true
	keys_collected += 1
	var by_name: String = ""
	var by_id: String = ""
	if by != null and is_instance_valid(by):
		by_name = str(by.goblin_name) if ("goblin_name" in by) else str(by.name)
		by_id = str(by.get_instance_id())
	if world != null:
		if world.has_method("inc_stat"):
			world.inc_stat("key_fragments_collected")
		if world.has_method("_show_note"):
			world._show_note("Кусок ключа собран: %d/%d" % [keys_collected, required_keys])
		if world.has_method("record_world_event"):
			world.record_world_event("key_fragment_collected", {"index": i, "total": keys_collected, "required": required_keys,
				"x": key_points[i]["pos"].x, "y": key_points[i]["pos"].y, "by": by_name, "by_id": by_id})
	if keys_collected >= required_keys and not portal_active:
		portal_active = true
		if world != null:
			if world.has_method("inc_stat"):
				world.inc_stat("portal_activated")
			if world.has_method("_show_note"):
				world._show_note("Портал активирован! Встаньте в портал, чтобы завершить поход." if mode == "portal" else "Портал активирован! Встаньте в портал или завершите обряд (пленные %d/%d)." % [rescued, required_rescues])
			if world.has_method("record_world_event"):
				world.record_world_event("portal_activated", {"mode": mode})

func _rescue_cage(i: int) -> void:
	if i < 0 or i >= cages.size() or bool(cages[i]["taken"]):
		return
	cages[i]["taken"] = true
	rescued += 1
	if world == null:
		return
	if world.has_method("inc_stat"):
		world.inc_stat("goblin_rescued")
	if world.has_method("_show_note"):
		world._show_note("Пленник освобождён: %d/%d" % [rescued, required_rescues])
	var rby: Variant = cages[i].get("by", null)
	var rby_name: String = ""
	var rby_id: String = ""
	if rby != null and is_instance_valid(rby):
		rby_name = str(rby.goblin_name) if ("goblin_name" in rby) else str(rby.name)
		rby_id = str(rby.get_instance_id())
	var rescued_type: int = _random_prisoner_type()
	var reserved: int = int(world.revive_queue.size()) if "revive_queue" in world else 0
	var has_slot: bool = world.has_method("get_goblins") and world.has_method("_spawn_goblin") and world.get_goblins().size() + reserved < int(world.MAX_GOBLINS)
	cages[i]["rescued_type"] = rescued_type
	if world.has_method("record_world_event"):
		var type_keys: Array = GoblinScript.GoblinType.keys()
		world.record_world_event("goblin_rescued", {"cage_index": i, "total": rescued, "required": required_rescues,
			"x": cages[i]["pos"].x, "y": cages[i]["pos"].y, "by": rby_name, "by_id": rby_id,
			"type": str(type_keys[rescued_type]) if rescued_type >= 0 and rescued_type < type_keys.size() else "PEON",
			"spawned": has_slot})
	# Спасённый вступает в отряд случайной профессией при наличии свободного слота; лидером не становится.
	if has_slot:
		var p: Vector2 = _snap_walkable((cages[i]["pos"] as Vector2) + Vector2(26.0, 0.0))
		world._spawn_goblin(int(rescued_type), p)

func _process(delta: float) -> void:
	if world == null or not world.has_method("is_sim_active") or not world.is_sim_active():
		return
	_tick_accum += delta
	if _tick_accum < TICK_INTERVAL:
		_redraw_acc += delta
		if _redraw_acc >= 0.1:
			_redraw_acc = 0.0
			_request_redraw()
		return
	var step: float = _tick_accum
	_tick_accum = 0.0
	_update_guard_pack(step)
	# 1) Куски ключа: подбирает любой живой гоблин или король.
	for i in range(key_points.size()):
		if bool(key_points[i]["taken"]):
			continue
		var kp: Vector2 = key_points[i]["pos"]
		var k_by: Node2D = _nearest_goblin(kp, 44.0)
		if k_by != null:
			_collect_key(i, k_by)
	# 2) Пленные: канал 5 с, только если рядом нет живых врагов.
	for i in range(cages.size()):
		if bool(cages[i]["taken"]):
			continue
		var cp: Vector2 = cages[i]["pos"]
		var rescuer: Node2D = _nearest_goblin(cp, 64.0)
		if rescuer != null and _enemies_near(cp, 150.0) == 0:
			cages[i]["by"] = rescuer
			cages[i]["channel"] = float(cages[i]["channel"]) + step
			if float(cages[i]["channel"]) >= 5.0:
				_rescue_cage(i)
		else:
			cages[i]["by"] = null
			cages[i]["channel"] = maxf(0.0, float(cages[i]["channel"]) - step * 0.5)
	# 3) Обряд (только в режиме ritual/expedition).
	if mode != "portal" and not ritual_done:
		ritual_cooldown = maxf(0.0, ritual_cooldown - step)
		var unlocked: bool = portal_active and rescued >= required_rescues
		var king_in: bool = world.king != null and is_instance_valid(world.king) and world.king.global_position.distance_to(ritual_pos) <= 104.0
		var contested: bool = _enemies_near(ritual_pos, 150.0) > 0
		if unlocked and king_in:
			if contested:
				ritual_contested += step
				if ritual_contested >= 6.0:
					ritual_contested = 0.0
					ritual_hold = 0.0
					ritual_active = false
					ritual_cooldown = 8.0
					if world.has_method("inc_stat"):
						world.inc_stat("ritual_interrupted")
					if world.has_method("_show_note"):
						world._show_note("Обряд сорван! Повторите через %d с" % int(ritual_cooldown))
					if world.has_method("record_world_event"):
						world.record_world_event("ritual_interrupted", {"hold": ritual_hold, "cooldown": ritual_cooldown})
			else:
				ritual_contested = 0.0
				if not ritual_active and ritual_cooldown <= 0.0:
					ritual_active = true
					if world.has_method("inc_stat"):
						world.inc_stat("ritual_started")
					if world.has_method("record_world_event"):
						world.record_world_event("ritual_started", {"required": ritual_required})
				if ritual_active:
					ritual_hold += step
					if ritual_hold >= ritual_required:
						ritual_hold = ritual_required
						ritual_done = true
						ritual_active = false
						if world.has_method("inc_stat"):
							world.inc_stat("ritual_completed")
						if world.has_method("_show_note"):
							world._show_note("Обряд завершён!")
						if world.has_method("record_world_event"):
							world.record_world_event("ritual_completed", {"seconds": ritual_required})
		else:
			ritual_contested = 0.0
			if ritual_active:
				ritual_hold = maxf(0.0, ritual_hold - step * 2.0)
				if ritual_hold <= 0.0:
					ritual_active = false
	_redraw_acc += step
	if _redraw_acc >= 0.1:
		_redraw_acc = 0.0
		_request_redraw()

func _request_redraw() -> void:
	if not RunMetrics.data_only:
		queue_redraw()


func is_won() -> bool:
	if world == null:
		return false
	if world.king == null or not is_instance_valid(world.king):
		return false
	# Открытый портал (3 ключа) — рабочий финиш в любом режиме: король встал в портал → победа.
	# Радиус входа чуть больше визуального кольца портала (42 px), чтобы король не «стоял на кольце» без победы.
	var at_open_portal: bool = portal_active and world.king.global_position.distance_to(portal_pos) < float(world.tile_size) * 1.5
	if mode == "portal":
		return at_open_portal
	if ritual_done:
		return true
	return at_open_portal

func progress_text() -> String:
	if mode == "portal":
		return "Ключи: %d/%d" % [keys_collected, required_keys]
	var parts: Array[String] = []
	parts.append("Ключи: %d/%d" % [keys_collected, required_keys])
	parts.append("Пленные: %d/%d" % [rescued, required_rescues])
	if portal_active and rescued >= required_rescues:
		parts.append("Обряд: %d/%dс" % [int(ritual_hold), int(ritual_required)])
	else:
		parts.append("Обряд: закрыт")
	return " • ".join(parts)

func _draw() -> void:
	if RunMetrics.data_only:
		return
	var gold := Color("ffd174")
	var cyan := Color("7fe7ff")
	var red := Color("ff6b5c")
	var font := ThemeDB.fallback_font
	# Куски ключа
	for i in range(key_points.size()):
		if bool(key_points[i]["taken"]):
			continue
		var kp: Vector2 = key_points[i]["pos"]
		draw_arc(kp, 16.0, 0.0, TAU, 24, Color(gold, 0.55), 2.0, true)
		if KEY_TEX != null:
			draw_texture_rect(KEY_TEX, Rect2(kp.x - 19, kp.y - 19, 38, 38), false)
		else:
			draw_circle(kp, 9.0, gold)
			draw_arc(kp, 14.0, 0.0, TAU, 24, gold, 2.5, true)
		if font != null:
			draw_string(font, kp + Vector2(-30, -28), "Ключ", HORIZONTAL_ALIGNMENT_CENTER, 60, 12, gold)
	# Клетки с пленными
	for i in range(cages.size()):
		if bool(cages[i]["taken"]):
			continue
		var cp2: Vector2 = cages[i]["pos"]
		if CAGE_TEX != null:
			draw_texture_rect(CAGE_TEX, Rect2(cp2.x - 34, cp2.y - 36, 72, 72), false)
		else:
			draw_rect(Rect2(cp2 + Vector2(-12, -12), Vector2(24, 24)), Color("d9b46a"), false, 2.0)
		draw_arc(cp2, 34.0, 0.0, TAU, 28, Color(red, 0.5), 1.5, true)
		var ch: float = float(cages[i]["channel"])
		if ch > 0.0:
			draw_arc(cp2, 28.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(ch / 5.0, 0.0, 1.0), 28, cyan, 3.0, true)
		if font != null:
			draw_string(font, cp2 + Vector2(-40, -42), "Пленник" + (" %.1f" % ch if ch > 0.0 else ""), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, red)
	# Портал
	var pc: Color = cyan if portal_active else Color(0.55, 0.6, 0.65, 0.75)
	var ptex: Texture2D = PORTAL_OPEN_TEX if portal_active else PORTAL_CLOSED_TEX
	if ptex != null:
		draw_texture_rect(ptex, Rect2(portal_pos.x - 56, portal_pos.y - 58, 112, 112), false)
	else:
		draw_arc(portal_pos, 42.0, 0.0, TAU, 36, pc, 4.0, true)
		if portal_active:
			draw_arc(portal_pos, 30.0, 0.0, TAU, 30, Color(cyan, 0.6), 2.0, true)
	if font != null:
		draw_string(font, portal_pos + Vector2(-55, -68), "Портал" + (" ✓" if portal_active else ""), HORIZONTAL_ALIGNMENT_CENTER, 110, 15, pc)
	# Обряд
	if mode != "portal" and ritual_pos != Vector2.ZERO:
		var rc: Color = red if ritual_cooldown > 0.0 else (cyan if (portal_active and rescued >= required_rescues) else Color(0.6, 0.6, 0.6, 0.7))
		if RITUAL_TEX != null:
			draw_texture_rect(RITUAL_TEX, Rect2(ritual_pos.x - 104, ritual_pos.y - 104, 208, 208), false, Color(1, 1, 1, 0.95))
		draw_arc(ritual_pos, 104.0, 0.0, TAU, 48, Color(rc, 0.35), 2.0, true)
		if ritual_hold > 0.0:
			draw_arc(ritual_pos, 104.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(ritual_hold / ritual_required, 0.0, 1.0), 64, cyan, 5.0, true)
		if font != null:
			draw_string(font, ritual_pos + Vector2(-70, -114), "Обряд %d/%dс" % [int(ritual_hold), int(ritual_required)], HORIZONTAL_ALIGNMENT_CENTER, 140, 15, rc)
