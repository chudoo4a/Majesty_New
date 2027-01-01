extends Node2D
## Карательный отряд короля людей (P1): входит с края карты, идёт по следам
## разграбленных деревень/коридору/стоянке к гоблинам, ищет и атакует.
## Отдельная структура (не Enemy), чтобы не влиять на cap давления и счётчики монстров.

class_name HumanSquad

const SoldierScript = preload("res://scripts/human_soldier.gd")
const NavigationScript = preload("res://scripts/navigation.gd")

enum SquadState { SEARCHING, CAMPING, WITHDRAWING, FINISHED }

const SQUAD_SPEED := 48.0
const DETECT_RADIUS := 260.0
const UNIT_DETECT_RADIUS := 170.0
const ENGAGE_LEASH_RADIUS := 420.0
const HUNT_TIME_BASE := 180.0
const CAMP_TIME_BASE := 90.0
const WITHDRAW_TIMEOUT := 60.0
const ARRIVE_DIST := 36.0
const REPATH_INTERVAL := 1.0
const CAPTAIN_AURA_RADIUS := 160.0
const CAPTAIN_DMG_MULT := 1.15
const BANNER_ARMOR_BONUS := 1

var world: Node = null
var map: Node = null
var king: Node = null
var wave: int = 1
var light_mode: bool = false   # р14: малый отряд (охотники за головами), без капитана/знамени
var state: SquadState = SquadState.SEARCHING
var auto_process: bool = true

var units: Array = []
var captain: Node = null
var banner: Node = null

var goals: Array = []
var goal_index: int = 0
var current_goal: Vector2 = Vector2.ZERO
var path: PackedVector2Array = PackedVector2Array()
var path_i: int = 0
var _nav_step: Dictionary = {"position": Vector2.ZERO, "path_index": 0, "moved": 0.0, "dir": Vector2.ZERO}
var repath_timer: float = 0.0
var arrived_logged: bool = false
var move_speed: float = 48.0
var _path_unreachable: bool = false
var _king_goal_retries: int = 0
var hunt_time_left: float = 180.0
var camp_duration: float = 90.0
var camp_time_left: float = 0.0
var withdraw_timeout: float = 60.0
var combat_target: Node = null
var ended_notified: bool = false

func setup(world_ref: Node, map_ref: Node, king_ref: Node, wave_index: int, search_goals: Array, entry_pos: Vector2) -> void:
	world = world_ref
	map = map_ref
	king = king_ref
	wave = maxi(1, wave_index)
	global_position = entry_pos
	units.clear()
	captain = null
	banner = null
	_build_units()
	goals.clear()
	for g: Variant in search_goals:
		if g is Vector2:
			goals.append(g)
	if goals.is_empty():
		goals.append(entry_pos)
	var sc: float = 1.0
	if world != null and world.has_method("_world_scale"):
		sc = clampf(float(world._world_scale()), 1.0, 2.0)
	# Скорость от масштаба карты (320×240: 96 px/s), иначе отряд не догоняет носилки.
	move_speed = SQUAD_SPEED * sc
	# Поиск идёт до контакта с гоблинами/королём, а не по короткому таймауту.
	hunt_time_left = 3600.0
	camp_duration = CAMP_TIME_BASE
	camp_time_left = 0.0
	state = SquadState.SEARCHING
	goal_index = 0
	arrived_logged = false
	ended_notified = false
	combat_target = null
	_set_goal(goals[0])

func _build_units() -> void:
	var extra_spearmen: int = mini(2, maxi(0, wave - 1))
	var roles: Array = ["captain"]
	for _i in range(3 + extra_spearmen):
		roles.append("spearman")
	roles.append("crossbowman")
	roles.append("crossbowman")
	roles.append("standard")
	var level: int = 1 + wave
	if world != null and ("world_pressure_level" in world):
		level += int(float(world.world_pressure_level) / 6.0)
	level = clampi(level, 2, 8)
	if light_mode:
		# р14: лёгкий отряд — 3–4 бойца без капитана и знамени (промежуточная месть людей).
		roles = ["spearman", "spearman", "crossbowman", "spearman"]
		level = clampi(1 + int(float(world.world_pressure_level if world != null and "world_pressure_level" in world else 0) / 8.0), 2, 5)
	# Читаемое построение (шаг 44–92 px, без наложений): капитан в центре,
	# копейщики дугой впереди, арбалетчики сзади по флангам, знамя позади капитана.
	# «Фронт» = +Y, как и у походного порядка; строй сохраняется возвратом в
	# formation_offset после боя (см. human_soldier.gd).
	var captain_off: Vector2 = Vector2.ZERO
	var spear_offsets: Array[Vector2] = [
		Vector2(-46, 30), Vector2(0, 48), Vector2(46, 30), # первая дуга
		Vector2(-92, 6), Vector2(92, 6),                  # волна 3+: вторая дуга
	]
	var cross_offsets: Array[Vector2] = [Vector2(-44, -40), Vector2(44, -40)]
	var standard_off: Vector2 = Vector2(0, -58)
	var spear_i: int = 0
	var cross_i: int = 0
	for _i in range(roles.size()):
		var role_name: String = str(roles[_i])
		var off: Vector2 = captain_off
		match role_name:
			"spearman":
				off = spear_offsets[mini(spear_i, spear_offsets.size() - 1)]
				spear_i += 1
			"crossbowman":
				off = cross_offsets[mini(cross_i, cross_offsets.size() - 1)]
				cross_i += 1
			"standard":
				off = standard_off
		var u = SoldierScript.new()
		add_child(u)
		u.setup(self, role_name, level, off)
		units.append(u)
		if role_name == "captain":
			captain = u
		elif role_name == "standard":
			banner = u

func _process(delta: float) -> void:
	if not auto_process:
		return
	tick(delta)

func is_combat_active() -> bool:
	return state == SquadState.SEARCHING or state == SquadState.CAMPING

func tick(delta: float) -> void:
	if state == SquadState.FINISHED or delta <= 0.0:
		return
	# После победы/поражения мир замирает: отряд не двигается, не бьёт и не получает урон.
	if world != null and world.has_method("is_sim_active") and not bool(world.is_sim_active()):
		return
	var pos_before: Vector2 = global_position
	_cleanup_units()
	if state == SquadState.WITHDRAWING:
		withdraw_timeout -= delta
		var arrived: bool = _tick_move(delta)
		if arrived or _path_unreachable or withdraw_timeout <= 0.0:
			_finish_and_free()
			return
		_tick_units(delta, null, global_position.distance_to(pos_before) > 0.05)
		return
	_update_combat_target()
	if state == SquadState.SEARCHING:
		# Отряд ищет гоблинов/короля, пока не найдёт (без таймаута на отход).
		_track_king_goal()
		# Гоблинов отряд останавливает и добивает; к королю продолжает идти, пока не дойдёт до цели.
		if combat_target == null or combat_target == king:
			if _tick_move(delta):
				_reach_current_goal()
			elif _path_unreachable:
				_handle_unreachable_goal()
	elif state == SquadState.CAMPING:
		camp_time_left -= delta
		if camp_time_left <= 0.0:
			_end_expedition("withdrew")
			return
	_tick_units(delta, combat_target, global_position.distance_to(pos_before) > 0.05)

func _handle_unreachable_goal() -> void:
	# Цель недостижима: не засчитываем прибытие, помечаем сигналом и идём к следующей.
	_path_unreachable = false
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("punitive_stuck_detected")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("punitive_goal_unreachable", {"wave": wave, "x": current_goal.x, "y": current_goal.y, "goal_index": goal_index, "units": _alive_count()})
	goal_index += 1
	if goal_index >= goals.size():
		# р15: лимит повторов цели короля (раньше бесконечный цикл при недостижимой цели).
		if _target_alive(king) and _king_goal_retries < 3:
			_king_goal_retries += 1
			goals.append((king as Node2D).global_position)
			goal_index = goals.size() - 1
			_set_goal(goals[goal_index])
			return
		_enter_camp("goals_unreachable")
		return
	_set_goal(goals[goal_index])

func _cleanup_units() -> void:
	units = units.filter(func(u): return is_instance_valid(u) and bool(u.alive))
	if captain != null and (not is_instance_valid(captain) or not bool(captain.alive)):
		captain = null
	if banner != null and (not is_instance_valid(banner) or not bool(banner.alive)):
		banner = null

func _alive_count() -> int:
	var n: int = 0
	for u: Variant in units:
		if is_instance_valid(u) and bool(u.alive):
			n += 1
	return n

func _tick_units(delta: float, target, squad_moving: bool = false) -> void:
	var valid_target: Variant = target if (target != null and is_instance_valid(target)) else null
	for u: Variant in units:
		if is_instance_valid(u) and bool(u.alive):
			if u.has_method("set_squad_moving"):
				u.set_squad_moving(squad_moving)
			u.tick(delta, valid_target)

func _set_goal(pos: Vector2) -> void:
	current_goal = pos
	path = PackedVector2Array()
	path_i = 0
	repath_timer = REPATH_INTERVAL
	_path_unreachable = false
	if map != null and map.has_method("get_path_world") and global_position.distance_to(pos) > 8.0:
		var p: PackedVector2Array = map.get_path_world(global_position, pos)
		if not p.is_empty():
			path = p
			path_i = NavigationScript.start_index(path, global_position, 6.0)

func _tick_move(delta: float) -> bool:
	if global_position.distance_to(current_goal) <= ARRIVE_DIST:
		return true
	repath_timer -= delta
	if path.is_empty() or path_i >= path.size():
		if repath_timer > 0.0:
			return false
		_set_goal(current_goal)
		if path.is_empty() and global_position.distance_to(current_goal) > ARRIVE_DIST:
			# Пустой маршрут — это недоступность цели, а не прибытие.
			_path_unreachable = true
			return false
		return false
	var speed_mult: float = 1.30 if _target_alive(king) and (combat_target == null or combat_target == king) else 1.0
	var step: float = move_speed * speed_mult * delta
	NavigationScript.step_along_path_into(path, path_i, global_position, step, true, _nav_step)
	global_position = _nav_step["position"]
	path_i = int(_nav_step["path_index"])
	return global_position.distance_to(current_goal) <= ARRIVE_DIST

func _track_king_goal() -> void:
	if goals.is_empty() or goal_index < goals.size() - 1 or not _target_alive(king):
		return
	var kp: Vector2 = (king as Node2D).global_position
	if current_goal.distance_to(kp) > 120.0:
		goals[goals.size() - 1] = kp
		_set_goal(kp)

func _reach_current_goal() -> void:
	if not arrived_logged:
		arrived_logged = true
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("punitive_squad_arrived")
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("punitive_squad_arrived", {"wave": wave, "x": global_position.x, "y": global_position.y, "units": _alive_count()})
	goal_index += 1
	if goal_index >= goals.size():
		# После обхода целей отряд продолжает преследовать короля/гоблинов, пока не найдёт.
		if _target_alive(king):
			var kp: Vector2 = (king as Node2D).global_position
			if goals.is_empty():
				goals.append(kp)
				goal_index = 0
			else:
				goal_index = goals.size() - 1
				goals[goal_index] = kp
			if current_goal.distance_to(kp) > ARRIVE_DIST:
				_set_goal(kp)
			return
		_enter_camp("goals_done")
		return
	_set_goal(goals[goal_index])

func _enter_camp(reason: String) -> void:
	if state == SquadState.CAMPING or state == SquadState.WITHDRAWING or state == SquadState.FINISHED:
		return
	state = SquadState.CAMPING
	camp_time_left = camp_duration
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("punitive_squad_camped", {"wave": wave, "reason": reason, "x": global_position.x, "y": global_position.y, "camp_time": camp_duration})

func _target_alive(t: Variant) -> bool:
	if t == null or not is_instance_valid(t):
		return false
	if "alive" in t and not bool(t.alive):
		return false
	if "hp" in t and int(t.hp) <= 0:
		return false
	return true

func _in_detect_range(pos: Vector2) -> bool:
	if global_position.distance_to(pos) <= DETECT_RADIUS:
		return true
	for u: Variant in units:
		if is_instance_valid(u) and bool(u.alive) and (u as Node2D).global_position.distance_to(pos) <= UNIT_DETECT_RADIUS:
			return true
	return false

func _update_combat_target() -> void:
	var nearest_goblin: Node = null
	var best_d: float = 1e12
	if world != null and world.has_method("get_goblins"):
		for g: Variant in world.get_goblins():
			if not _target_alive(g):
				continue
			var gp: Vector2 = (g as Node2D).global_position
			if not _in_detect_range(gp):
				continue
			var dc: float = global_position.distance_to(gp)
			if dc < best_d:
				best_d = dc
				nearest_goblin = g
	# Гоблины в приоритете; король — следующая цель, если рядом нет гоблинов.
	var king_target: Node = null
	if nearest_goblin == null and _target_alive(king) and _in_detect_range((king as Node2D).global_position):
		king_target = king
	var candidate: Node = nearest_goblin if nearest_goblin != null else king_target
	if candidate != null:
		combat_target = candidate
		return
	if combat_target != null:
		if not _target_alive(combat_target) or global_position.distance_to((combat_target as Node2D).global_position) > ENGAGE_LEASH_RADIUS:
			combat_target = null

func compute_damage(unit: Node) -> int:
	var dmg: float = float(unit.attack_damage)
	if captain != null and is_instance_valid(captain) and bool(captain.alive):
		if (captain as Node2D).global_position.distance_to((unit as Node2D).global_position) <= CAPTAIN_AURA_RADIUS:
			dmg *= CAPTAIN_DMG_MULT
	return maxi(1, int(round(dmg)))

func get_bonus_armor(unit: Node) -> int:
	if banner != null and is_instance_valid(banner) and bool(banner.alive):
		if (banner as Node2D).global_position.distance_to((unit as Node2D).global_position) <= CAPTAIN_AURA_RADIUS:
			return BANNER_ARMOR_BONUS
	return 0

func on_unit_killed(unit: Node, attacker: Node) -> void:
	units = units.filter(func(u): return is_instance_valid(u) and u != unit and bool(u.alive))
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("punitive_units_killed")
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("punitive_unit_killed", {
			"wave": wave, "role": str(unit.role_key) if unit != null and ("role_key" in unit) else "unit",
			"by": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else "",
			"alive": _alive_count(),
		})
	# M1: с убитых карателей тоже может выпасть мясо.
	if world != null and world.has_method("on_human_soldier_killed"):
		world.on_human_soldier_killed(unit)
	if ended_notified:
		if state == SquadState.WITHDRAWING and _alive_count() <= 0:
			_finish_and_free()
		return
	if unit == captain or _alive_count() <= 0:
		_end_expedition("defeated")

func _end_expedition(result: String) -> void:
	if ended_notified:
		return
	ended_notified = true
	combat_target = null
	if world != null and world.has_method("notify_punitive_squad_ended"):
		world.notify_punitive_squad_ended(self, result)
	if _alive_count() <= 0:
		_finish_and_free()
		return
	_begin_retreat()

func _begin_retreat() -> void:
	state = SquadState.WITHDRAWING
	combat_target = null
	withdraw_timeout = WITHDRAW_TIMEOUT
	var exit_pos: Vector2 = global_position
	if world != null and world.has_method("pick_punitive_exit_point"):
		exit_pos = world.pick_punitive_exit_point(global_position)
	_set_goal(exit_pos)

func _finish_and_free() -> void:
	if state == SquadState.FINISHED:
		return
	state = SquadState.FINISHED
	if world != null and world.has_method("notify_punitive_squad_finished"):
		world.notify_punitive_squad_finished(self)
	queue_free()
