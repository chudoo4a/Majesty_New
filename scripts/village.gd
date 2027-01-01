extends Node2D
## Враждебная деревня (P0): жители прогоняют гоблинов, при упорстве собираются
## в ополчение и атакуют, деревню можно разграбить (амбар + грядки), после чего
## она восстанавливается. НЕ Enemy и НЕ Lair; AStarGrid2D не меняет.

class_name Village
const RunMetrics = preload("res://scripts/run_metrics.gd")

enum VillageState { WORKING, ALERT, MUSTER, FIGHTING, ROUT, LOOTED, RECOVERING }

const VillagerScript = preload("res://scripts/villager.gd")
const VILLAGE_ART_SIZE := 320.0
const ART_VILLAGE_SIMPLE := preload("res://assets/textures/villages/village_simple.png")
const ART_VILLAGE_RICH := preload("res://assets/textures/villages/village_rich.png")
const ART_VILLAGE_FOREST := preload("res://assets/textures/villages/village_forest.png")
const ART_VILLAGE_SIMPLE_DESTROYED := preload("res://assets/textures/villages/village_simple_destroyed.png")
const ART_VILLAGE_RICH_DESTROYED := preload("res://assets/textures/villages/village_rich_destroyed.png")
const ART_VILLAGE_FOREST_DESTROYED := preload("res://assets/textures/villages/village_forest_destroyed.png")

const ALERT_RADIUS := 180.0
const STAND_DOWN_RADIUS := 260.0
const FIGHT_RADIUS := 300.0
const MUSTER_DELAY := 5.0
const MUSTER_TIME := 4.0
const ROUT_TIME := 20.0
const LOOT_PAUSE_RADIUS := 200.0
const BARN_PORTIONS := 3
const BARN_PORTION_NORMAL := 8
const BARN_PORTION_RICH := 12
const GARDEN_GOLD_NORMAL := 3
const GARDEN_GOLD_RICH := 4
const GARDEN_READY_TIME := 60.0
const RECOVERY_TIME_NORMAL := 240.0
const RECOVERY_TIME_RICH := 420.0
const RICH_ANGER_MULT := 1.5
const ANGER_BARN_PER_PORTION := 8
const ANGER_GARDEN := 3
const ANGER_PEASANT_KILLED := 10
const ANGER_ELDER_KILLED := 15
const RECOVERY_STAGE2_RATIO := 0.35
const VILLAGE_TYPE_NAMES = preload("res://scripts/world/village_layout.gd").VILLAGE_TYPE_NAMES

var village_id: int = -1
var village_type: String = "meadow"
var display_name_ru: String = "Деревня"
var is_rich: bool = false
var map: Node = null
var world: Node = null

var state: VillageState = VillageState.WORKING
var alert_timer: float = 0.0
# р14 (живой мир): настороженность после слуха о грабеже/налёте соседей — шире радиус тревоги.
var rumor_watch: float = 0.0
var muster_timer: float = 0.0
var rout_timer: float = 0.0
var recovery_timer: float = 0.0
var recovery_total: float = RECOVERY_TIME_NORMAL
var looted_cycles: int = 0
var dead_villager_count: int = 0
# P1: все, кто грабил деревню (делят долю добычи; половина идёт королю).
var loot_participants: Dictionary = {}

const State = preload("res://scripts/world/world_state.gd")
var settlement: State.VillageData
var barn_loot_left: int = BARN_PORTIONS:
	get:
		return int(settlement.grain / 4) if settlement != null else barn_loot_left
var barn_portions_total: int = BARN_PORTIONS
var barn_offset: Vector2 = Vector2.ZERO
var house_offsets: Array[Vector2] = []
var garden_offsets: Array[Vector2] = []
var garden_ready: Array[bool] = []
var garden_timers: Array[float] = []
var well_offset: Vector2 = Vector2.ZERO
var campfire_offset: Vector2 = Vector2.ZERO
var muster_offset: Vector2 = Vector2.ZERO

var villagers: Array = []
var defense_training := 0
var initial_peasant_count: int = 0
var initial_has_elder: bool = true
var initial_villager_count: int = 0
var _last_visual_stage: int = -1

func _ready() -> void:
	# Деревня ниже юнитов (z=0: гоблины, король, враги, солдаты, стимулы, логова),
	# но выше карты (z=-2). Жители — дети деревни с z=0 (relative) и рисуются
	# поверх её арта (родитель рисуется раньше детей на том же z).
	z_index = -1

static func get_config_all() -> Dictionary:
	return {
		"alert_radius": ALERT_RADIUS, "stand_down_radius": STAND_DOWN_RADIUS, "fight_radius": FIGHT_RADIUS,
		"muster_delay": MUSTER_DELAY, "muster_time": MUSTER_TIME, "rout_time": ROUT_TIME,
		"loot_pause_radius": LOOT_PAUSE_RADIUS, "barn_portions": BARN_PORTIONS,
		"barn_gold_normal": BARN_PORTION_NORMAL, "barn_gold_rich": BARN_PORTION_RICH,
		"garden_gold_normal": GARDEN_GOLD_NORMAL, "garden_gold_rich": GARDEN_GOLD_RICH,
		"garden_ready_time": GARDEN_READY_TIME,
		"recovery_normal": RECOVERY_TIME_NORMAL, "recovery_rich": RECOVERY_TIME_RICH,
		"rich_anger_mult": RICH_ANGER_MULT, "anger_barn_per_portion": ANGER_BARN_PER_PORTION,
		"anger_garden": ANGER_GARDEN, "anger_peasant_killed": ANGER_PEASANT_KILLED, "anger_elder_killed": ANGER_ELDER_KILLED,
		"types": VILLAGE_TYPE_NAMES.duplicate(),
	}

# ---------------------------------------------------------------------------
# Планировка и жители
# ---------------------------------------------------------------------------

func apply_layout(center_cell: Vector2i) -> void:
	var houses := 6 if is_rich else (2 if village_type == "dark_forest" else 4)
	var gardens := 4 if is_rich else (2 if village_type == "dark_forest" else 3)
	_apply_art_anchors(center_cell, map, map.tile_size, houses, gardens)
	garden_ready.clear()
	garden_timers.clear()
	for i in range(gardens):
		garden_ready.append(true)
		garden_timers.append(0.0)

func _art_local_from_texture(px: float, py: float) -> Vector2:
	# Текстура 384×384 рисуется в квадрате 320×320 с top_y = -152,
	# поэтому пиксель текстуры переводится в локальные координаты деревни.
	var k: float = VILLAGE_ART_SIZE / 384.0
	return Vector2(-VILLAGE_ART_SIZE * 0.5 + px * k, (-VILLAGE_ART_SIZE * 0.5 + 8.0) + py * k)

func _art_anchor_template() -> Dictionary:
	# Пиксели измерены по сетке 384×384 у текстур из assets/textures/villages/:
	# амбар — северо-восток, грядки — запад/центр, колодец — центр, дома — вокруг двора.
	return {
		"barn": _art_local_from_texture(268.0, 125.0),
		"gardens": [
			_art_local_from_texture(105.0, 175.0),
			_art_local_from_texture(145.0, 150.0),
			_art_local_from_texture(158.0, 183.0),
			_art_local_from_texture(110.0, 202.0),
		],
		"houses": [
			_art_local_from_texture(108.0, 135.0),
			_art_local_from_texture(150.0, 118.0),
			_art_local_from_texture(285.0, 232.0),
			_art_local_from_texture(206.0, 283.0),
			_art_local_from_texture(86.0, 225.0),
			_art_local_from_texture(65.0, 285.0),
		],
		"well": _art_local_from_texture(220.0, 196.0),
		"campfire": _art_local_from_texture(200.0, 235.0),
	}

func _snap_art_offset(center_cell: Vector2i, map_ref: Node, offset: Vector2, ts: float) -> Vector2:
	# Если якорь попал в стену/воду, сдвигаем его на ближайшую проходимую клетку.
	var center_world: Vector2 = map_ref.grid_to_world(center_cell) + Vector2(ts * 0.5, ts * 0.5)
	var target_world: Vector2 = center_world + offset
	if not map_ref.has_method("world_to_grid") or not map_ref.has_method("find_nearest_walkable"):
		return offset
	var cell: Vector2i = map_ref.world_to_grid(target_world)
	var near: Vector2i = map_ref.find_nearest_walkable(cell, 2)
	if near.x < 0 or near.y < 0:
		return offset
	return map_ref.grid_to_world(near) + Vector2(ts * 0.5, ts * 0.5) - center_world

func _apply_art_anchors(center_cell: Vector2i, map_ref: Node, ts: float, req_houses: int, req_gardens: int) -> void:
	var tpl: Dictionary = _art_anchor_template()
	barn_offset = _snap_art_offset(center_cell, map_ref, tpl["barn"], ts)
	var th: Array = tpl["houses"]
	house_offsets.clear()
	for i in range(req_houses):
		house_offsets.append(_snap_art_offset(center_cell, map_ref, th[i % th.size()], ts))
	var tg: Array = tpl["gardens"]
	garden_offsets.clear()
	for i in range(req_gardens):
		garden_offsets.append(_snap_art_offset(center_cell, map_ref, tg[i % tg.size()], ts))
	well_offset = _snap_art_offset(center_cell, map_ref, tpl["well"], ts)
	campfire_offset = _snap_art_offset(center_cell, map_ref, tpl["campfire"], ts)
	muster_offset = campfire_offset

func setup_villagers(peasant_count: int, with_elder: bool = true) -> void:
	initial_peasant_count = maxi(1, peasant_count)
	initial_has_elder = with_elder
	initial_villager_count = initial_peasant_count + (1 if with_elder else 0)
	dead_villager_count = 0
	villagers.clear()
	for i in range(initial_peasant_count):
		_spawn_villager("peasant", i)
	if with_elder:
		_spawn_villager("elder", initial_peasant_count)
	state = VillageState.WORKING
	barn_loot_left = BARN_PORTIONS
	barn_portions_total = BARN_PORTIONS
	looted_cycles = 0
	recovery_timer = 0.0
	recovery_total = RECOVERY_TIME_RICH if is_rich else RECOVERY_TIME_NORMAL
	alert_timer = 0.0; muster_timer = 0.0; rout_timer = 0.0
	rumor_watch = 0.0
	for i in range(garden_ready.size()):
		garden_ready[i] = true
		garden_timers[i] = 0.0
	queue_redraw()

func _work_points() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for goff: Vector2 in garden_offsets:
		pts.append(global_position + goff)
	pts.append(global_position + well_offset)
	pts.append(global_position + campfire_offset)
	if not house_offsets.is_empty():
		pts.append(global_position + house_offsets[0] + Vector2(0, 26))
	return pts

func _spawn_villager(role_key: String, index: int) -> void:
	var v = VillagerScript.new()
	add_child(v)
	var home_off: Vector2 = Vector2.ZERO
	if not house_offsets.is_empty():
		home_off = house_offsets[index % house_offsets.size()] + Vector2(0, 24)
	else:
		home_off = well_offset + Vector2(26, 0)
	var home_world: Vector2 = global_position + home_off
	v.setup(self, role_key, home_world, _work_points(), index)
	_apply_training(v, defense_training)
	villagers.append(v)
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("villagers_spawned")

func _alive_villagers() -> Array:
	var out: Array = []
	for v: Variant in villagers:
		if is_instance_valid(v) and bool(v.alive):
			out.append(v)
	return out

func _alive_count() -> int:
	var count := 0
	for v: Variant in villagers:
		if is_instance_valid(v) and v.alive:
			count += 1
	return count

# ---------------------------------------------------------------------------
# Состояния, тревога, ополчение
# ---------------------------------------------------------------------------

func _set_state(new_state: VillageState) -> void:
	if state == new_state:
		return
	var old_state: VillageState = state
	state = new_state
	if state == VillageState.ALERT:
		village_alert_counter()
	if world != null and world.has_method("notify_village_state"):
		world.notify_village_state(self, int(old_state), int(new_state))
	queue_redraw()

## р14: слух от соседней деревни/каравана — 30 с настороженности (шире радиус тревоги).
func hear_rumor(duration: float = 30.0) -> void:
	rumor_watch = maxf(rumor_watch, duration)

func village_alert_counter() -> void:
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("village_alert_started")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("village_alert", {"village_id": village_id, "name": display_name_ru, "x": global_position.x, "y": global_position.y})

func _set_villagers_state(st: int, target: Vector2 = Vector2.INF) -> void:
	for v: Variant in villagers:
		if is_instance_valid(v) and bool(v.alive):
			v.set_villager_state(st, target)

func _begin_muster() -> void:
	_set_state(VillageState.MUSTER)
	muster_timer = MUSTER_TIME
	_set_villagers_state(Villager.VillagerState.MUSTER, global_position + muster_offset)
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("village_mob_formed")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("village_mob_formed", {"village_id": village_id, "name": display_name_ru, "mob_size": _alive_count(), "x": global_position.x, "y": global_position.y})
	if world != null and world.has_method("_show_note"):
		world._show_note("%s: крестьяне собрались в ополчение!" % display_name_ru)

func _begin_fight() -> void:
	_set_state(VillageState.FIGHTING)
	_set_villagers_state(Villager.VillagerState.FIGHT)
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("village_battle_started")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("village_battle_started", {"village_id": village_id, "name": display_name_ru, "mob_size": _alive_count()})

func _begin_rout() -> void:
	_set_state(VillageState.ROUT)
	rout_timer = ROUT_TIME
	alert_timer = 0.0
	muster_timer = 0.0
	_set_villagers_state(Villager.VillagerState.FLEE)
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("village_routed")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("village_routed", {"village_id": village_id, "name": display_name_ru, "alive": _alive_count()})

func _return_to_work() -> void:
	_set_state(VillageState.WORKING)
	alert_timer = 0.0
	muster_timer = 0.0
	_set_villagers_state(Villager.VillagerState.WORK)

func has_goblin_within(radius: float) -> bool:
	if world == null or not world.has_method("get_goblins"):
		return false
	for g: Variant in (world.goblins if "goblins" in world else world.get_goblins()):
		if not is_instance_valid(g):
			continue
		if "alive" in g and not bool(g.alive):
			continue
		if global_position.distance_to((g as Node2D).global_position) <= radius:
			return true
	return false

func has_goblin_looting_near() -> bool:
	if world == null or not world.has_method("get_goblins"):
		return false
	for g: Variant in (world.goblins if "goblins" in world else world.get_goblins()):
		if not is_instance_valid(g):
			continue
		if "alive" in g and not bool(g.alive):
			continue
		# Goblin.State.LOOTING == 9 (добавлено в конец enum).
		if "state" in g and int(g.state) == 9 and global_position.distance_to((g as Node2D).global_position) <= FIGHT_RADIUS + 20.0:
			return true
	return false

func get_nearest_threat(from_pos: Vector2, radius: float) -> Node:
	if world == null or not world.has_method("get_goblins"):
		return null
	var best: Node = null
	var best_d: float = radius
	for g: Variant in (world.goblins if "goblins" in world else world.get_goblins()):
		if not is_instance_valid(g):
			continue
		if "alive" in g and not bool(g.alive):
			continue
		# Не гоняемся за теми, кто уже убегает или лечится.
		if "state" in g and (int(g.state) == 7 or int(g.state) == 8):
			continue
		var gp: Vector2 = (g as Node2D).global_position
		if gp.distance_to(global_position) > FIGHT_RADIUS + 20.0:
			continue
		var d: float = from_pos.distance_to(gp)
		if d < best_d:
			best_d = d
			best = g
	return best

func _update_state(delta: float) -> void:
	if state == VillageState.LOOTED or state == VillageState.RECOVERING:
		return
	if _alive_count() <= 0:
		# р15: полное истребление жителей — не «WORKING без сопротивления», а разорение/восстановление.
		if state != VillageState.LOOTED and state != VillageState.RECOVERING and initial_villager_count > 0:
			_become_looted()
			_set_state(VillageState.RECOVERING)
			if world != null and world.has_method("inc_stat"):
				world.inc_stat("village_wiped_out")
			if world != null and world.has_method("record_world_event"):
				world.record_world_event("village_wiped_out", {"village_id": village_id, "name": display_name_ru, "x": global_position.x, "y": global_position.y})
			return
		if state != VillageState.WORKING:
			_set_state(VillageState.WORKING)
		return
	if state == VillageState.ROUT:
		rout_timer -= delta
		if rout_timer <= 0.0:
			_return_to_work()
		return
	var watch: bool = settlement != null and "tower" in settlement.buildings
	if rumor_watch > 0.0:
		rumor_watch = maxf(0.0, rumor_watch - delta)
	var rumor_bonus: float = ALERT_RADIUS * 0.3 if rumor_watch > 0.0 else 0.0
	var threat_in: Node = get_nearest_threat(global_position, ALERT_RADIUS + (30.0 if watch else 0.0) + rumor_bonus)
	match state:
		VillageState.WORKING:
			if threat_in != null:
				alert_timer = 0.0
				_set_state(VillageState.ALERT)
				alert_timer = 0.0
				_set_villagers_state(Villager.VillagerState.ALERT)
		VillageState.ALERT:
			if not has_goblin_within(STAND_DOWN_RADIUS) and not has_goblin_looting_near():
				_return_to_work()
				return
			if threat_in != null:
				alert_timer += delta
			if has_goblin_looting_near() or (threat_in != null and alert_timer >= MUSTER_DELAY):
				_begin_muster()
		VillageState.MUSTER:
			if not has_goblin_within(STAND_DOWN_RADIUS) and not has_goblin_looting_near():
				_return_to_work()
				return
			muster_timer -= delta
			if muster_timer <= 0.0:
				_begin_fight()
		VillageState.FIGHTING:
			if not has_goblin_within(STAND_DOWN_RADIUS) and not has_goblin_looting_near():
				_return_to_work()
				return
		_:
			pass

func _update_shout() -> void:
	if world == null or not world.has_method("get_goblins"):
		return
	if state != VillageState.ALERT and state != VillageState.MUSTER and state != VillageState.FIGHTING:
		return
	var alive_v: Array = _alive_villagers()
	if alive_v.is_empty():
		return
	for g: Variant in world.get_goblins():
		if not is_instance_valid(g) or not ("villager_shout_timer" in g):
			continue
		var gp: Vector2 = (g as Node2D).global_position
		var in_zone: bool = gp.distance_to(global_position) <= ALERT_RADIUS + 8.0
		if not in_zone:
			for v: Variant in alive_v:
				if gp.distance_to((v as Node2D).global_position) <= 130.0:
					in_zone = true
					break
		if in_zone:
			g.villager_shout_timer = 0.6

func on_villager_killed(v: Node, attacker: Node) -> void:
	dead_villager_count += 1
	capture_farm()
	villagers = villagers.filter(func(x): return is_instance_valid(x) and bool(x.alive))
	if world != null and world.has_method("notify_villager_killed"):
		world.notify_villager_killed(self, v, attacker)
	if state in [VillageState.ALERT, VillageState.MUSTER, VillageState.FIGHTING]:
		if _alive_count() <= 0:
			_set_state(VillageState.WORKING)
			return
		var is_elder_dead: bool = v != null and ("role" in v) and str(v.role) == Villager.ROLE_ELDER
		if dead_villager_count * 2 >= initial_villager_count or is_elder_dead:
			_begin_rout()

# ---------------------------------------------------------------------------
# Грабёж и восстановление
# ---------------------------------------------------------------------------

func barn_world_pos() -> Vector2:
	return global_position + barn_offset

func garden_world_pos(index: int) -> Vector2:
	return global_position + garden_offsets[index]

func has_loot() -> bool:
	if state == VillageState.LOOTED or state == VillageState.RECOVERING:
		return false
	if barn_loot_left > 0:
		return true
	for r: bool in garden_ready:
		if r:
			return true
	return false

func lootable_targets() -> Array:
	var out: Array = []
	if state == VillageState.LOOTED or state == VillageState.RECOVERING:
		return out
	if barn_loot_left > 0:
		out.append({"kind": "barn", "index": 0, "pos": barn_world_pos(), "village": self})
	for i in range(garden_offsets.size()):
		if i < garden_ready.size() and garden_ready[i]:
			out.append({"kind": "garden", "index": i, "pos": garden_world_pos(i), "village": self})
	return out

func can_loot(kind: String, index: int) -> bool:
	if state == VillageState.LOOTED or state == VillageState.RECOVERING:
		return false
	if kind == "barn":
		return index == 0 and barn_loot_left > 0
	if kind == "garden":
		return index >= 0 and index < garden_ready.size() and garden_ready[index]
	return false

func _anger_mult() -> float:
	return RICH_ANGER_MULT if is_rich else 1.0

func _loot_mult() -> float:
	return 0.5 if looted_cycles >= 3 else 1.0

func apply_loot(kind: String, index: int, goblin: Node = null) -> Dictionary:
	if not can_loot(kind, index):
		return {}
	var mult: float = _anger_mult()
	var loot_mult: float = _loot_mult()
	var total_pool: int = 0
	var treasury: int = 0
	var personal: int = 0
	var motivation: float = 0.0
	var anger: float = 0.0
	if kind == "barn":
		var portion: int = BARN_PORTION_RICH if is_rich else BARN_PORTION_NORMAL
		total_pool = maxi(1, int(round(float(portion) * loot_mult)))
		motivation = 12.0 if is_rich else 10.0
		anger = float(ANGER_BARN_PER_PORTION) * mult
		if settlement != null:
			settlement.grain -= 4
		else:
			barn_loot_left -= 1
	elif kind == "garden":
		var ggold: int = GARDEN_GOLD_RICH if is_rich else GARDEN_GOLD_NORMAL
		total_pool = maxi(1, int(round(float(ggold) * loot_mult)))
		motivation = 12.0 if is_rich else 10.0
		anger = float(ANGER_GARDEN) * mult
		garden_ready[index] = false
		garden_timers[index] = GARDEN_READY_TIME
	else:
		return {}
	# Половина королю, остальное — между всеми, кто грабил.
	treasury = int(ceil(float(total_pool) * 0.5))
	personal = maxi(0, total_pool - treasury)
	var anger_i: int = int(round(anger))
	if goblin != null and is_instance_valid(goblin) and ("goblin_name" in goblin):
		loot_participants[int(goblin.get_instance_id())] = goblin
	var parts: Array = []
	for k: Variant in loot_participants.keys():
		var gp: Variant = loot_participants[k]
		if is_instance_valid(gp) and (not ("alive" in gp) or bool(gp.alive)):
			parts.append(gp)
	if world != null:
		if treasury > 0:
			if world.has_method("add_gold"):
				world.add_gold(treasury)
			elif "gold" in world:
				world.gold += treasury
		if not parts.is_empty() and personal > 0:
			var n: int = parts.size()
			var base: int = personal / n
			var rem: int = personal % n
			for i in range(n):
				var share: int = base + (1 if i < rem else 0)
				if "personal_gold" in parts[i]:
					parts[i].personal_gold += share
				# Мотивацию от грабежа получает каждый участник-гоблин.
				if "carry_motivation" in parts[i]:
					parts[i].carry_motivation = clampf(float(parts[i].carry_motivation) + motivation, 0.0, 100.0)
		if anger_i > 0 and world.has_method("add_human_anger"):
			world.add_human_anger(anger_i, "village_loot_" + kind)
	var result: Dictionary = {
		"kind": kind, "index": index, "village_id": village_id, "name": display_name_ru,
		"treasury": treasury, "personal": personal, "motivation": motivation, "anger": anger_i,
		"looted": false, "goblin": str(goblin.goblin_name) if goblin != null and is_instance_valid(goblin) and ("goblin_name" in goblin) else "",
	}
	var became_looted: bool = kind == "barn" and barn_loot_left <= 0 and state != VillageState.LOOTED
	if kind == "barn" and barn_loot_left <= 0:
		_become_looted()
		result["looted"] = true
	if world != null and world.has_method("notify_village_loot"):
		world.notify_village_loot(self, goblin, result)
	if became_looted and world != null and world.has_method("notify_village_looted"):
		world.notify_village_looted(self)
	queue_redraw()
	return result

func _become_looted() -> void:
	loot_participants.clear()
	looted_cycles += 1
	var base: float = RECOVERY_TIME_RICH if is_rich else RECOVERY_TIME_NORMAL
	recovery_total = base * (1.5 if looted_cycles >= 3 else 1.0)
	recovery_timer = recovery_total
	for i in range(garden_ready.size()):
		garden_ready[i] = false
		garden_timers[i] = 0.0
	alert_timer = 0.0
	muster_timer = 0.0
	_set_state(VillageState.LOOTED)
	_set_villagers_state(Villager.VillagerState.FLEE)
	_last_visual_stage = -1
	queue_redraw()

func _current_visual_stage() -> int:
	if state == VillageState.LOOTED or state == VillageState.RECOVERING:
		if recovery_total <= 0.0:
			return 100
		return int(clampf(1.0 - recovery_timer / recovery_total, 0.0, 1.0) * 100.0)
	return -1

func _update_recovery(delta: float) -> void:
	if state != VillageState.LOOTED and state != VillageState.RECOVERING:
		return
	if has_goblin_within(LOOT_PAUSE_RADIUS):
		return
	recovery_timer = maxf(0.0, recovery_timer - delta)
	if state == VillageState.LOOTED and recovery_timer <= recovery_total * RECOVERY_STAGE2_RATIO:
		_set_state(VillageState.RECOVERING)
		_set_villagers_state(Villager.VillagerState.WORK)
	if recovery_timer <= 0.0:
		_complete_recovery()
		return
	var stage: int = _current_visual_stage()
	if stage != _last_visual_stage:
		_last_visual_stage = stage
		queue_redraw()

func _complete_recovery() -> void:
	recovery_timer = 0.0
	barn_loot_left = barn_portions_total
	if settlement != null:
		settlement.grain = settlement.capacity()
	for i in range(garden_ready.size()):
		garden_ready[i] = true
		garden_timers[i] = 0.0
	_respawn_missing_villagers()
	_set_state(VillageState.WORKING)
	_set_villagers_state(Villager.VillagerState.WORK)
	if world != null and world.has_method("notify_village_recovered"):
		world.notify_village_recovered(self)
	queue_redraw()

func _respawn_missing_villagers() -> void:
	if initial_villager_count <= 0:
		return
	var alive_peasants: int = 0
	var elder_alive: bool = false
	for v: Variant in villagers:
		if not is_instance_valid(v) or not bool(v.alive):
			continue
		if str(v.role) == Villager.ROLE_ELDER:
			elder_alive = true
		else:
			alive_peasants += 1
	var next_index: int = villagers.size()
	for _i in range(maxi(0, initial_peasant_count - alive_peasants)):
		_spawn_villager("peasant", next_index)
		next_index += 1
	if initial_has_elder and not elder_alive:
		_spawn_villager("elder", next_index)
	dead_villager_count = 0
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("villagers_respawned", {"village_id": village_id, "name": display_name_ru, "alive": _alive_count()})

# ---------------------------------------------------------------------------
# Тик
# ---------------------------------------------------------------------------

func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	if state == VillageState.LOOTED or state == VillageState.RECOVERING:
		_update_recovery(delta)
	else:
		_update_state(delta)
	# Грядки растут только в живой деревне.
	if state != VillageState.LOOTED and state != VillageState.RECOVERING:
		var changed: bool = false
		for i in range(garden_ready.size()):
			if not garden_ready[i]:
				garden_timers[i] = maxf(0.0, garden_timers[i] - delta)
				if garden_timers[i] <= 0.0:
					garden_ready[i] = true
					changed = true
		if changed:
			queue_redraw()
	_update_shout()
	var cleanup := false
	for v: Variant in villagers:
		if is_instance_valid(v) and v.alive:
			v.tick(delta)
		if not is_instance_valid(v) or not v.alive:
			cleanup = true
	if cleanup:
		villagers = _alive_villagers()

# ---------------------------------------------------------------------------
# Отрисовка (кодовая заглушка до арта)
# ---------------------------------------------------------------------------

func _draw() -> void:
	if RunMetrics.data_only:
		return
	var ts: float = 32.0
	var x0: float = -5.0 * ts; var x1: float = 5.0 * ts
	var y0: float = -4.0 * ts; var y1: float = 4.0 * ts
	var ruined: bool = state == VillageState.LOOTED or state == VillageState.RECOVERING
	var rec_stage: float = clampf(1.0 - recovery_timer / maxf(1.0, recovery_total), 0.0, 1.0) if ruined else 1.0
	var art_tex: Texture2D = _village_art_tex(ruined)
	if art_tex != null:
		var half: float = VILLAGE_ART_SIZE * 0.5
		var top_y: float = -half + 8.0
		# Лёгкое затемнение для разграбленного состояния.
		var mod: Color = Color(0.82, 0.80, 0.78, 0.97) if ruined else Color(1, 1, 1, 1)
		draw_texture_rect(art_tex, Rect2(-half, top_y, VILLAGE_ART_SIZE, VILLAGE_ART_SIZE), false, mod)
		_draw_village_overlay(top_y)
		return
	# Земляная площадка
	draw_rect(Rect2(x0 + 6, y0 + 6, x1 - x0 - 12, y1 - y0 - 12), Color(0.37, 0.34, 0.24, 0.35))
	# Дорожки к колодцу и от центра к воротам
	var path_col: Color = Color(0.55, 0.45, 0.30, 0.55)
	draw_line(Vector2(0, y1 - 8), Vector2(0, -y1 + 16), path_col, 7.0)
	draw_line(Vector2(0, 0), well_offset, path_col, 5.0)
	# Забор по периметру с разрывами (чисто визуально)
	_draw_fence(x0 + 10, y0 + 10, x1 - 10, y1 - 10, ruined, rec_stage)
	# Грядки
	for i in range(garden_offsets.size()):
		var ready: bool = i < garden_ready.size() and garden_ready[i]
		var trampled: bool = ruined and rec_stage < 0.75
		_draw_garden(garden_offsets[i], ready, trampled)
	# Дома
	for hoff: Vector2 in house_offsets:
		_draw_house(hoff, ruined and rec_stage < 0.6, ruined and rec_stage >= 0.6)
	# Амбар
	_draw_barn(barn_offset, ruined and rec_stage < 0.6, ruined and rec_stage >= 0.6, barn_loot_left > 0 and not ruined)
	# Колодец
	_draw_well(well_offset)
	# Костёр
	_draw_fire(campfire_offset, state in [VillageState.LOOTED] or (ruined and rec_stage < 0.5))
	# Тревожный маркер и подпись состояния.
	_draw_village_overlay(y0)

func _village_art_tex(ruined: bool) -> Texture2D:
	if is_rich:
		return ART_VILLAGE_RICH_DESTROYED if ruined else ART_VILLAGE_RICH
	if village_type == "dark_forest":
		return ART_VILLAGE_FOREST_DESTROYED if ruined else ART_VILLAGE_FOREST
	return ART_VILLAGE_SIMPLE_DESTROYED if ruined else ART_VILLAGE_SIMPLE

func _draw_village_overlay(top_y: float) -> void:
	if settlement != null:
		_draw_farm(top_y)
	var rec_stage: float = clampf(1.0 - recovery_timer / maxf(1.0, recovery_total), 0.0, 1.0) if recovery_total > 0.0 else 1.0
	if state == VillageState.ALERT or state == VillageState.MUSTER or state == VillageState.FIGHTING:
		var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.008)
		var col: Color = Color(1.0, 0.82, 0.25, 0.85) if state != VillageState.FIGHTING else Color(1.0, 0.35, 0.25, 0.9)
		var y_mark: float = top_y - 12.0
		draw_circle(Vector2(0, y_mark), 11.0 + pulse * 2.0, Color(col.r, col.g, col.b, 0.25))
		draw_circle(Vector2(0, y_mark), 8.0, col)
		draw_rect(Rect2(-1.2, y_mark - 5.0, 2.4, 6.0), Color(0.2, 0.1, 0.08))
		draw_circle(Vector2(0, y_mark + 3.6), 1.4, Color(0.2, 0.1, 0.08))
	elif state == VillageState.LOOTED or state == VillageState.RECOVERING:
		var label: String = "РАЗГРАБЛЕНО" if state == VillageState.LOOTED else "ВОССТАНОВЛЕНИЕ %d%%" % int(rec_stage * 100.0)
		var f: Font = ThemeDB.fallback_font
		if f != null:
			draw_string_outline(f, Vector2(-70, top_y - 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, 140, 10, 3, Color(0.08, 0.06, 0.04, 0.9))
			draw_string(f, Vector2(-70, top_y - 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, 140, 10, Color(1.0, 0.80, 0.58, 0.98))

func _draw_fence(x0: float, y0: float, x1: float, y1: float, ruined: bool, stage: float) -> void:
	var col: Color = Color(0.42, 0.30, 0.18, 0.95) if not ruined else Color(0.28, 0.22, 0.17, 0.85)
	var step: float = 22.0
	var i: int = 0
	var x: float = x0
	while x <= x1:
		var broken: bool = ruined and stage < 0.6 and (i % 4 == 1)
		if not broken:
			draw_line(Vector2(x, y0), Vector2(x, y0 + 12), col, 2.0)
			draw_line(Vector2(x, y1), Vector2(x, y1 - 12), col, 2.0)
		x += step; i += 1
	draw_line(Vector2(x0, y0 + 4), Vector2(x1, y0 + 4), col, 2.0)
	draw_line(Vector2(x0, y1 - 4), Vector2(x1, y1 - 4), col, 2.0)
	# Боковые стороны с проёмом у дороги
	draw_line(Vector2(x0, y0 + 12), Vector2(x0, 6), col, 2.0)
	draw_line(Vector2(x0, y1 - 12), Vector2(x0, -6), col, 2.0)
	draw_line(Vector2(x1, y0 + 12), Vector2(x1, 6), col, 2.0)
	draw_line(Vector2(x1, y1 - 12), Vector2(x1, -6), col, 2.0)

func _draw_garden(off: Vector2, ready: bool, trampled: bool) -> void:
	var w: float = 56.0; var h: float = 28.0
	var base: Color = Color(0.34, 0.25, 0.16) if not trampled else Color(0.22, 0.19, 0.16)
	draw_rect(Rect2(off.x - w * 0.5, off.y - h * 0.5, w, h), base)
	draw_rect(Rect2(off.x - w * 0.5, off.y - h * 0.5, w, h), Color(0.16, 0.11, 0.07), false, 1.5)
	if trampled:
		for k in range(4):
			draw_line(Vector2(off.x - w * 0.5 + 6 + k * 13, off.y - 6), Vector2(off.x - w * 0.5 + 11 + k * 13, off.y + 7), Color(0.12, 0.1, 0.08, 0.8), 2.0)
		return
	for row in range(3):
		var yy: float = off.y - 8.0 + row * 8.0
		var c: Color = Color(0.48, 0.68, 0.25) if ready else Color(0.27, 0.42, 0.18)
		if ready:
			draw_line(Vector2(off.x - w * 0.5 + 5, yy), Vector2(off.x + w * 0.5 - 5, yy), c, 3.0)
			for k in range(5):
				draw_circle(Vector2(off.x - 20 + k * 10, yy - 2.5), 2.2, Color(0.88, 0.76, 0.25) if k % 2 == 0 else Color(0.55, 0.72, 0.26))
		else:
			draw_line(Vector2(off.x - w * 0.5 + 5, yy), Vector2(off.x + w * 0.5 - 5, yy), Color(0.28, 0.20, 0.13), 3.0)
			for k in range(5):
				draw_circle(Vector2(off.x - 20 + k * 10, yy), 1.5, c)

func _draw_house(off: Vector2, charred: bool, repairing: bool) -> void:
	var wall: Color = Color(0.58, 0.43, 0.27) if not charred else Color(0.25, 0.22, 0.20)
	var roof: Color = Color(0.45, 0.22, 0.16) if not charred else Color(0.15, 0.13, 0.12)
	var outline: Color = Color(0.18, 0.12, 0.08)
	var r := Rect2(off.x - 22, off.y - 12, 44, 34)
	draw_rect(r, wall)
	draw_rect(r, outline, false, 2.0)
	var roof_pts := PackedVector2Array([Vector2(off.x - 27, off.y - 10), Vector2(off.x, off.y - 32), Vector2(off.x + 27, off.y - 10)])
	draw_colored_polygon(roof_pts, roof)
	draw_polyline(PackedVector2Array([roof_pts[0], roof_pts[1], roof_pts[2]]), outline, 2.0)
	# Дверь и окно
	draw_rect(Rect2(off.x - 6, off.y + 2, 12, 20), Color(0.25, 0.16, 0.10) if not charred else Color(0.1, 0.09, 0.08))
	draw_rect(Rect2(off.x - 6, off.y + 2, 12, 20), outline, false, 1.3)
	if not charred:
		draw_rect(Rect2(off.x + 9, off.y - 2, 8, 8), Color(0.86, 0.72, 0.36))
		draw_rect(Rect2(off.x + 9, off.y - 2, 8, 8), outline, false, 1.0)
	if repairing:
		draw_line(Vector2(off.x - 28, off.y - 6), Vector2(off.x - 28, off.y + 24), Color(0.62, 0.48, 0.28), 2.5)
		draw_line(Vector2(off.x + 28, off.y - 6), Vector2(off.x + 28, off.y + 24), Color(0.62, 0.48, 0.28), 2.5)
		draw_line(Vector2(off.x - 28, off.y + 4), Vector2(off.x + 28, off.y + 4), Color(0.62, 0.48, 0.28), 2.0)
		draw_line(Vector2(off.x - 28, off.y + 16), Vector2(off.x + 28, off.y + 16), Color(0.62, 0.48, 0.28), 2.0)
	elif not charred:
		# Лёгкий дымок из трубы
		draw_line(Vector2(off.x + 14, off.y - 28), Vector2(off.x + 14, off.y - 38), Color(0.75, 0.75, 0.72, 0.5), 2.5)
		draw_circle(Vector2(off.x + 17, off.y - 42), 3.0, Color(0.8, 0.8, 0.78, 0.18))

func _draw_barn(off: Vector2, charred: bool, repairing: bool, has_gold: bool) -> void:
	var wall: Color = Color(0.50, 0.35, 0.22) if not charred else Color(0.22, 0.19, 0.17)
	var roof: Color = Color(0.36, 0.19, 0.14) if not charred else Color(0.13, 0.11, 0.10)
	var outline: Color = Color(0.16, 0.11, 0.07)
	var r := Rect2(off.x - 24, off.y - 14, 48, 38)
	draw_rect(r, wall)
	draw_rect(r, outline, false, 2.0)
	var roof_pts := PackedVector2Array([Vector2(off.x - 29, off.y - 12), Vector2(off.x - 10, off.y - 32), Vector2(off.x + 10, off.y - 32), Vector2(off.x + 29, off.y - 12)])
	draw_colored_polygon(roof_pts, roof)
	draw_polyline(PackedVector2Array([roof_pts[0], roof_pts[1], roof_pts[2], roof_pts[3]]), outline, 2.0)
	# Ворота амбара
	draw_rect(Rect2(off.x - 10, off.y, 20, 24), Color(0.27, 0.18, 0.11) if not charred else Color(0.10, 0.09, 0.08))
	draw_rect(Rect2(off.x - 10, off.y, 20, 24), outline, false, 1.5)
	if has_gold:
		draw_circle(Vector2(off.x + 17, off.y + 2), 4.0, Color(0.95, 0.8, 0.25))
		draw_arc(Vector2(off.x + 17, off.y + 2), 4.0, 0, TAU, 12, Color(0.55, 0.4, 0.08), 1.2)
	if repairing:
		draw_line(Vector2(off.x - 30, off.y - 16), Vector2(off.x - 30, off.y + 26), Color(0.62, 0.48, 0.28), 2.5)
		draw_line(Vector2(off.x + 30, off.y - 16), Vector2(off.x + 30, off.y + 26), Color(0.62, 0.48, 0.28), 2.5)
		draw_line(Vector2(off.x - 30, off.y + 2), Vector2(off.x + 30, off.y + 2), Color(0.62, 0.48, 0.28), 2.0)

func _draw_well(off: Vector2) -> void:
	draw_circle(off, 13.0, Color(0.46, 0.44, 0.40))
	draw_arc(off, 13.0, 0.0, TAU, 20, Color(0.18, 0.15, 0.12), 2.5)
	draw_circle(off, 7.0, Color(0.13, 0.22, 0.28))
	draw_line(off + Vector2(-12, -6), off + Vector2(12, -6), Color(0.38, 0.28, 0.17), 2.5)
	draw_line(off + Vector2(-10, -6), off + Vector2(-10, -22), Color(0.38, 0.28, 0.17), 2.2)
	draw_line(off + Vector2(10, -6), off + Vector2(10, -22), Color(0.38, 0.28, 0.17), 2.2)
	draw_line(off + Vector2(-13, -21), off + Vector2(13, -21), Color(0.42, 0.22, 0.16), 3.0)

func _draw_fire(off: Vector2, embers_only: bool) -> void:
	draw_circle(off, 9.0, Color(0.30, 0.27, 0.24, 0.9))
	for i in range(5):
		var a: float = TAU * float(i) / 5.0
		draw_circle(off + Vector2(cos(a), sin(a)) * 7.5, 2.4, Color(0.46, 0.43, 0.38))
	if embers_only:
		draw_circle(off, 3.5, Color(0.45, 0.18, 0.08, 0.7))
	else:
		draw_line(off + Vector2(-5, 2), off + Vector2(5, -2), Color(0.32, 0.20, 0.12), 3.0)
		draw_line(off + Vector2(-5, -2), off + Vector2(5, 2), Color(0.32, 0.20, 0.12), 3.0)
		draw_circle(off + Vector2(0, -4), 6.0, Color(0.95, 0.48, 0.16, 0.95))
		draw_circle(off + Vector2(0, -6), 3.2, Color(1.0, 0.82, 0.25, 0.95))

func start_campaign(data: State.VillageData) -> void:
	settlement = data
	setup_villagers(data.families, data.elder)
	looted_cycles = data.cycles
	apply_harvest()

func capture_farm() -> void:
	if settlement == null:
		return
	settlement.recovery = recovery_timer
	settlement.cycles = looted_cycles
	settlement.families = 0
	settlement.elder = false
	for person in _alive_villagers():
		if person.role == VillagerScript.ROLE_ELDER:
			settlement.elder = true
		else:
			settlement.families += 1

func _apply_training(defender, steps: int) -> void:
	defender.max_hp += State.RULES.militia_health * steps
	defender.hp += State.RULES.militia_health * steps
	defender.attack_damage += State.RULES.militia_damage * steps

func apply_harvest() -> void:
	if settlement == null or recovery_timer > 0:
		return
	var trained: int = settlement.training - defense_training
	if trained > 0:
		defense_training += trained
		for defender in _alive_villagers():
			_apply_training(defender, trained)
	barn_portions_total = settlement.capacity() / 4
	var peasants := _alive_villagers().filter(func(person): return person.role == VillagerScript.ROLE_PEASANT)
	var change: int = settlement.families - peasants.size()
	for i in range(change):
		_spawn_villager(VillagerScript.ROLE_PEASANT, villagers.size())
	for i in range(-change):
		var person = peasants.pop_back()
		villagers.erase(person)
		person.queue_free()
	initial_peasant_count = mini(settlement.homes(),initial_peasant_count + change)
	initial_villager_count = initial_peasant_count + int(initial_has_elder)
	queue_redraw()

func _draw_farm(top: float) -> void:
	var labels := PackedStringArray()
	if defense_training > 0:
		labels.append("ополчение +%d" % defense_training)
	for kind in settlement.buildings:
		labels.append(State.BUILDINGS[kind])
	if settlement.work > 0:
		labels.append("строится " + State.BUILDINGS[settlement.project])
	if settlement.damage > 0:
		labels.append("ремонт")
	var text := "Зерно %d/%d · Семьи %d" % [settlement.grain, settlement.capacity(), settlement.families]
	var font := ThemeDB.fallback_font
	for line in [text, " · ".join(labels)]:
		var pos := Vector2(-150, top + 12)
		draw_string_outline(font,pos,line,HORIZONTAL_ALIGNMENT_CENTER,300,13,4,Color("241908"))
		draw_string(font,pos,line,HORIZONTAL_ALIGNMENT_CENTER,300,13,Color("ffe3a1"))
		top += 16
	if recovery_timer > 0:
		return
	if "tower" in settlement.buildings:
		var foot := Vector2(92,-48)
		for x in [-8,8]:
			draw_line(foot + Vector2(x,0),foot + Vector2(x,-36),Color("593924"),4)
		draw_rect(Rect2(foot + Vector2(-13,-39),Vector2(26,12)),Color("b97b3c"))
		draw_colored_polygon(PackedVector2Array([foot+Vector2(-17,-39),foot+Vector2(0,-54),foot+Vector2(17,-39)]), Color("873d2c"))
	if "house" in settlement.buildings:
		_draw_house(Vector2(-90,56),false,false)
	if "barn" in settlement.buildings:
		_draw_barn(Vector2(89,63),false,false,barn_loot_left > 0)
