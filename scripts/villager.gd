extends Node2D
## Житель враждебной деревни (P0): работает, прогоняет гоблинов, по тревоге
## собирается в ополчение и атакует. НЕ Enemy: в награды/счётчики монстров не входит.

class_name Villager
const RunMetrics = preload("res://scripts/run_metrics.gd")

enum VillagerState { WORK, ALERT, MUSTER, FIGHT, FLEE, RETURN }

const ROLE_PEASANT := "peasant"
const ROLE_ELDER := "elder"

const ART_CELL := 128.0
const ART_FARMER := preload("res://assets/sprites/humans/villager_farmer/villager_farmer_sheet.png")
const ART_WOMAN := preload("res://assets/sprites/humans/villager_woman/villager_woman_sheet.png")
const ART_ELDER := preload("res://assets/sprites/humans/villager_elder/villager_elder_sheet.png")

const ALERT_STANDOFF_DIST := 44.0
const REPATH_INTERVAL := 0.4
const FLEE_HP_RATIO := 0.25
# Дублируем радиусы деревенской территории, чтобы не было циклической ссылки Village <-> Villager.
const ALERT_RADIUS := 180.0
const FIGHT_RADIUS := 300.0

var village: Node = null
var role: String = ROLE_PEASANT
var villager_name_ru: String = "Крестьянин"
var alive: bool = true
var is_villager: bool = true
# р15: детектор застревания (WORK) и точка бегства.
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector2 = Vector2.ZERO

var max_hp: int = 20
var hp: int = 20
var attack_damage: int = 4
var attack_range: float = 20.0
var attack_cooldown: float = 1.0
var armor: int = 0
var move_speed: float = 52.0

var state: VillagerState = VillagerState.WORK

var home_pos: Vector2 = Vector2.ZERO
var home_offset: Vector2 = Vector2.ZERO
var work_points: Array[Vector2] = []
var muster_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO

var _work_index: int = 0
var _wait_timer: float = 0.0
var _attack_cd: float = 0.0
var _repath_timer: float = 0.0
var _retarget_timer: float = 0.0
var _attack_target: Node = null
var _path: PackedVector2Array = PackedVector2Array()
var _path_i: int = 0
var _path_failed: bool = false
var _path_fail_cd: float = 0.0
var _path_fail_streak: int = 0
const PATH_FAIL_BASE_CD := 0.5
const PATH_FAIL_MAX_CD := 4.0
var _bob_t: float = 0.0
var _facing: Vector2 = Vector2(0, 1)
var _index: int = 0
var _art_tex: Texture2D = null
var _art_key: String = "farmer"
var _anim_t: float = 0.0
var _moving: bool = false
var _attack_anim_t: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO

func setup(village_ref: Node, role_key: String, home_world: Vector2, points: Array[Vector2], index: int = 0) -> void:
	village = village_ref
	role = role_key
	_index = index
	if role == ROLE_ELDER:
		_art_key = "elder"
		_art_tex = ART_ELDER
	else:
		_art_key = "woman" if (index % 2 == 1) else "farmer"
		_art_tex = ART_WOMAN if _art_key == "woman" else ART_FARMER
	_anim_t = float(index) * 0.37
	home_pos = home_world
	home_offset = home_pos - (village.global_position if village != null else Vector2.ZERO)
	work_points = points.duplicate()
	_work_index = index % maxi(1, work_points.size())
	if role == ROLE_ELDER:
		villager_name_ru = "Староста"
		max_hp = 24
		hp = 24
		attack_damage = 3
		attack_cooldown = 1.1
		armor = 1
		move_speed = 48.0
	else:
		villager_name_ru = "Крестьянин"
		max_hp = 20
		hp = 20
		attack_damage = 4
		attack_cooldown = 1.0
		armor = 0
		move_speed = 52.0
	global_position = home_world
	target_pos = home_world
	_go_target(home_world)

func is_combatant() -> bool:
	return alive and state == VillagerState.FIGHT

func set_villager_state(new_state: VillagerState, target: Vector2 = Vector2.INF, goblin: Node = null) -> void:
	if not alive:
		return
	state = new_state
	_attack_target = goblin
	_retarget_timer = 0.0
	_repath_timer = 0.0
	match new_state:
		VillagerState.WORK:
			_attack_target = null
			_work_index = _index % maxi(1, work_points.size())
			_wait_timer = 0.0
			_ensure_work_target()
		VillagerState.ALERT:
			_attack_target = null
		VillagerState.MUSTER:
			_attack_target = null
			muster_pos = target if target != Vector2.INF else (village.global_position + village.muster_offset if village != null else global_position)
			_go_target(muster_pos)
		VillagerState.FIGHT:
			if target != Vector2.INF:
				_go_target(target)
		VillagerState.FLEE:
			_attack_target = null
			var flee_target: Vector2 = home_pos
			if target != Vector2.INF:
				var away: Vector2 = global_position - target
				if away.length_squared() > 1.0:
					var cand: Vector2 = global_position + away.normalized() * 140.0
					var map_ref = village.map if (village != null and "map" in village) else null
					if map_ref != null and map_ref.has_method("find_nearest_walkable"):
						var wc: Vector2i = map_ref.find_nearest_walkable(map_ref.world_to_grid(cand), 8)
						if wc.x >= 0:
							cand = map_ref.grid_to_world(wc) + Vector2(16.0, 16.0)
					flee_target = cand
			_go_target(flee_target)
		VillagerState.RETURN:
			_attack_target = null
			_go_target(home_pos)
	_request_redraw()

## р15: сдвинуть точку работы (после застревания).
func work_points_advance() -> void:
	_work_index += 1
	_go_target(work_points[_work_index % maxi(1, work_points.size())] if not work_points.is_empty() else home_pos)

func _ensure_work_target() -> void:
	if work_points.is_empty():
		target_pos = home_pos
		_path = PackedVector2Array()
		return
	_go_target(work_points[_work_index % work_points.size()])

func _go_target(pos: Vector2) -> void:
	target_pos = pos
	_path = PackedVector2Array()
	_path_i = 0
	_repath_timer = REPATH_INTERVAL
	_path_failed = false
	if village == null:
		return
	var map_ref: Variant = village.map if "map" in village else null
	if map_ref != null and map_ref.has_method("get_path_world") and global_position.distance_to(pos) > 12.0:
		var p: PackedVector2Array = map_ref.get_path_world(global_position, pos)
		if not p.is_empty():
			_path = p
			_path_i = 1 if global_position.distance_to(p[0]) < 6.0 else 0
			_path_fail_streak = 0
			_path_fail_cd = 0.0
		else:
			# Пустой путь: не идти напрямую сквозь стены, ждать backoff и повторить запрос.
			_path_failed = true
			_path_fail_streak = mini(_path_fail_streak + 1, 4)
			_path_fail_cd = minf(PATH_FAIL_MAX_CD, PATH_FAIL_BASE_CD * pow(2.0, float(_path_fail_streak - 1)))
			_repath_timer = maxf(REPATH_INTERVAL, _path_fail_cd)

func _follow_path(delta: float, stop_dist: float = 6.0) -> bool:
	if _path.is_empty():
		# При пустом пути вариантов движения нет: либо перестроить маршрут после backoff,
		# либо ждать/оставаться на месте (раньше житель шёл к цели по прямой сквозь стены).
		if _path_failed and _path_fail_cd <= 0.0 and global_position.distance_to(target_pos) > stop_dist:
			_go_target(target_pos)
		if _path.is_empty():
			var dist_t: float = global_position.distance_to(target_pos)
			if dist_t <= stop_dist:
				return true
			# Короткий финальный шаг к близкой точке (<12 px, для неё путь не запрашивался).
			if not _path_failed and dist_t <= 12.0 and dist_t > 0.001:
				_facing = (target_pos - global_position) / dist_t
				global_position += _facing * minf(dist_t - stop_dist, move_speed * delta)
				return global_position.distance_to(target_pos) <= stop_dist + 2.0
			return false
	var step: float = move_speed * delta
	while step > 0.0 and _path_i < _path.size():
		var next: Vector2 = _path[_path_i]
		var d: float = global_position.distance_to(next)
		if d <= step:
			global_position = next
			step -= d
			_path_i += 1
		else:
			if d > 0.001:
				_facing = (next - global_position).normalized()
				global_position += _facing * step
			step = 0.0
	if _path_i < _path.size():
		return false
	var to_target: Vector2 = target_pos - global_position
	var dist: float = to_target.length()
	if dist <= stop_dist:
		return true
	if dist > 0.001:
		_facing = to_target / dist
		global_position += _facing * minf(dist - stop_dist, move_speed * delta)
	return global_position.distance_to(target_pos) <= stop_dist + 2.0

func _request_redraw() -> void:
	if not RunMetrics.data_only:
		queue_redraw()


func tick(delta: float) -> void:
	if not alive or delta <= 0.0:
		return
	_bob_t += delta
	_anim_t += delta
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)
	var pos_before: Vector2 = global_position
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_repath_timer = maxf(0.0, _repath_timer - delta)
	_path_fail_cd = maxf(0.0, _path_fail_cd - delta)
	_retarget_timer = maxf(0.0, _retarget_timer - delta)
	if village == null or not is_instance_valid(village):
		return
	match state:
		VillagerState.WORK:
			_tick_work(delta)
		VillagerState.ALERT:
			_tick_alert(delta)
		VillagerState.MUSTER:
			_follow_path(delta, 10.0)
		VillagerState.FIGHT:
			_tick_fight(delta)
		VillagerState.FLEE, VillagerState.RETURN:
			_follow_path(delta, 10.0)
	# р15: детектор застревания в WORK — если стоит на месте >1.5с, берём следующую точку.
	if state == VillagerState.WORK and target_pos != Vector2.INF and global_position.distance_to(target_pos) > 24.0:
		if _stuck_anchor == Vector2.ZERO:
			_stuck_anchor = global_position
			_stuck_timer = 0.0
		elif global_position.distance_to(_stuck_anchor) < 4.0:
			_stuck_timer += delta
			if _stuck_timer >= 1.5:
				_stuck_timer = 0.0
				_stuck_anchor = global_position
				work_points_advance()
		else:
			_stuck_anchor = global_position
			_stuck_timer = 0.0
	else:
		_stuck_timer = 0.0
		_stuck_anchor = Vector2.ZERO
	_moving = global_position.distance_to(pos_before) > 0.05
	_request_redraw()

func _tick_work(delta: float) -> void:
	if _wait_timer > 0.0:
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			if not work_points.is_empty():
				_work_index = (_work_index + 1) % work_points.size()
				_ensure_work_target()
		return
	if _path_i >= _path.size() and global_position.distance_to(target_pos) <= 12.0:
		_wait_timer = 2.0 + float(_index % 3)
		return
	_follow_path(delta, 8.0)

func _tick_alert(delta: float) -> void:
	var threat: Node = village.get_nearest_threat(global_position, ALERT_RADIUS)
	if threat == null or not is_instance_valid(threat):
		return
	var d: float = global_position.distance_to(threat.global_position)
	if d > ALERT_STANDOFF_DIST + 6.0:
		if _repath_timer <= 0.0 or target_pos.distance_to(threat.global_position) > 28.0:
			_go_target(threat.global_position)
		_follow_path(delta, ALERT_STANDOFF_DIST)

func _tick_fight(delta: float) -> void:
	if _attack_target == null or not is_instance_valid(_attack_target) or not _target_alive(_attack_target):
		_attack_target = null
	if _attack_target == null and _retarget_timer <= 0.0:
		_retarget_timer = 0.35
		_attack_target = village.get_nearest_threat(global_position, FIGHT_RADIUS)
	if _attack_target == null:
		# Нет цели — держимся у точки сбора.
		if global_position.distance_to(village.global_position + village.muster_offset) > 24.0:
			if target_pos.distance_to(village.global_position + village.muster_offset) > 20.0 or _path.is_empty():
				_go_target(village.global_position + village.muster_offset)
			_follow_path(delta, 16.0)
		return
	var target_pos_now: Vector2 = (_attack_target as Node2D).global_position
	var d: float = global_position.distance_to(target_pos_now)
	if d <= attack_range + 2.0:
		if _attack_cd <= 0.0:
			_attack_cd = attack_cooldown
			_attack_anim_t = 0.26
			if _attack_target.has_method("take_damage"):
				_attack_target.take_damage(attack_damage, self)
		return
	if _repath_timer <= 0.0 or target_pos.distance_to(target_pos_now) > 24.0:
		_go_target(target_pos_now)
	_follow_path(delta, attack_range - 2.0)

func _target_alive(t: Variant) -> bool:
	if t == null or not is_instance_valid(t):
		return false
	if "alive" in t and not bool(t.alive):
		return false
	return true

func take_damage(amount: int, attacker: Node = null) -> void:
	if not alive:
		return
	var reduced: int = maxi(1, amount - armor)
	hp -= reduced
	var world_ref: Variant = village.world if village != null and "world" in village else null
	if world_ref != null and world_ref.has_method("spawn_damage_number"):
		world_ref.spawn_damage_number(global_position + Vector2(0, -20), reduced, Color(1.0, 0.35, 0.3))
	if hp <= 0:
		_die(attacker)
		return
	if state == VillagerState.FIGHT and float(hp) / float(maxi(1, max_hp)) < FLEE_HP_RATIO:
		set_villager_state(VillagerState.FLEE, attacker.global_position if (attacker != null and is_instance_valid(attacker) and attacker is Node2D) else Vector2.INF)
	_request_redraw()

func _die(attacker: Node = null) -> void:
	if not alive:
		return
	alive = false
	hp = 0
	if village != null and is_instance_valid(village) and village.has_method("on_villager_killed"):
		village.on_villager_killed(self, attacker)
	queue_free()

func _draw() -> void:
	if RunMetrics.data_only:
		return
	if not alive:
		return
	if _draw_art():
		return
	var bob: float = sin(_bob_t * 5.0) * 0.8
	draw_ellipse_shadow(Vector2(0, 3), 9.0, 4.0)
	var body_col: Color = Color(0.72, 0.56, 0.36) if role == ROLE_PEASANT else Color(0.42, 0.50, 0.72)
	var trim_col: Color = Color(0.36, 0.28, 0.18) if role == ROLE_PEASANT else Color(0.86, 0.74, 0.32)
	# Тело
	draw_circle(Vector2(0, -11 + bob * 0.4), 8.0, body_col)
	draw_arc(Vector2(0, -11 + bob * 0.4), 8.0, 0.0, TAU, 18, Color(0.20, 0.16, 0.11, 0.95), 1.6)
	# Голова
	draw_circle(Vector2(0, -24 + bob), 6.5, Color(0.88, 0.72, 0.54))
	draw_arc(Vector2(0, -24 + bob), 6.5, 0.0, TAU, 16, Color(0.20, 0.16, 0.11, 0.95), 1.5)
	# Шляпа/повязка
	draw_rect(Rect2(-7.5, -30.5 + bob, 15.0, 3.2), trim_col)
	if role == ROLE_ELDER:
		draw_line(Vector2(8, -8), Vector2(8, 8), Color(0.42, 0.30, 0.18), 2.0)
		draw_circle(Vector2(8, -9), 2.5, Color(0.86, 0.74, 0.32))
	else:
		# Вилы/палка
		draw_line(_facing * 2.0 + Vector2(8, -14), _facing * 2.0 + Vector2(11, 5), Color(0.46, 0.32, 0.18), 2.0)
		draw_line(Vector2(8, -14), Vector2(8, -20), Color(0.62, 0.62, 0.66), 1.5)
	# Тревожный маркер
	if state == VillagerState.ALERT or state == VillagerState.MUSTER or state == VillagerState.FIGHT:
		var col: Color = Color(1.0, 0.86, 0.25) if state != VillagerState.FIGHT else Color(1.0, 0.35, 0.25)
		draw_circle(Vector2(0, -38), 5.0, col)
		draw_rect(Rect2(-0.9, -41, 1.8, 4.2), Color(0.2, 0.12, 0.1))
		draw_circle(Vector2(0, -35.8), 1.0, Color(0.2, 0.12, 0.1))
	# Полоска здоровья
	if hp < max_hp:
		var w: float = 20.0
		var r: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		draw_rect(Rect2(-w * 0.5, -46.0, w, 3.0), Color(0.1, 0.08, 0.07, 0.8))
		draw_rect(Rect2(-w * 0.5, -46.0, w * r, 3.0), Color(0.35, 0.85, 0.35, 0.95))

func draw_ellipse_shadow(center: Vector2, rx: float, ry: float) -> void:
	var pts := PackedVector2Array()
	for i in range(14):
		var a: float = TAU * float(i) / 14.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.22))

func _draw_art() -> bool:
	if _art_tex == null:
		return false
	var row: int = 0
	var col: int = 0
	var bob_y: float = 0.0
	var phase: float = float(_index) * 0.37
	if _attack_anim_t > 0.0:
		# Удар по цели: 2 быстрых кадра замаха/удара, синхронно с уроном.
		row = 2
		col = 0 if _attack_anim_t > 0.13 else 1
	elif _moving:
		row = 1
		var speed_fps: float = 11.0 if state == VillagerState.FLEE else 9.0
		col = int(_anim_t * speed_fps + phase) % 4
	elif state == VillagerState.WORK and _wait_timer > 0.0 and _art_key != "elder":
		row = 2
		if _art_key == "woman":
			var seq: Array[int] = [0, 1, 3, 1]
			col = seq[int(_anim_t * 4.0 + phase) % 4]
		else:
			col = int(_anim_t * 4.0 + phase) % 4
	else:
		row = 0
		col = 0
		bob_y = sin(_anim_t * 2.8 + phase) * 0.6
	var sz: float = 52.0 if _art_key == "elder" else 46.0
	var top_y: float = 6.0 - sz
	draw_ellipse_shadow(Vector2(0, 4), 11.0, 4.5)
	var src := Rect2(col * ART_CELL, row * ART_CELL, ART_CELL, ART_CELL)
	var flip: bool = _facing.x < -0.15
	if flip:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect_region(_art_tex, Rect2(-sz * 0.5, top_y + bob_y, sz, sz), src)
	if flip:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Тревожный маркер.
	if state == VillagerState.ALERT or state == VillagerState.MUSTER or state == VillagerState.FIGHT:
		var col_m: Color = Color(1.0, 0.86, 0.25) if state != VillagerState.FIGHT else Color(1.0, 0.35, 0.25)
		var my: float = top_y - 3.0
		draw_circle(Vector2(0, my), 5.0, col_m)
		draw_rect(Rect2(-0.9, my - 3.0, 1.8, 4.2), Color(0.2, 0.12, 0.1))
		draw_circle(Vector2(0, my + 2.2), 1.0, Color(0.2, 0.12, 0.1))
	# Полоска здоровья.
	if hp < max_hp:
		var w: float = 22.0
		var r: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		var by: float = top_y - 12.0
		draw_rect(Rect2(-w * 0.5, by, w, 3.0), Color(0.1, 0.08, 0.07, 0.8))
		draw_rect(Rect2(-w * 0.5, by, w * r, 3.0), Color(0.35, 0.85, 0.35, 0.95))
	return true
