extends Node2D
const RunMetrics = preload("res://scripts/run_metrics.gd")
## Страж короны (бывшая сторожевая башня): всегда следует за королём и стреляет по угрозам.
## Не входит в отряд, лимит 20 и лазарет; после гибели возрождается рядом с королём.

const NavigationScript = preload("res://scripts/navigation.gd")
const WATCHTOWER_TEX := preload("res://assets/sprites/buildings/watchtower/watchtower.png")
const MAX_HP_DEFAULT := 80
const ATTACK_DAMAGE_DEFAULT := 5
const ATTACK_RANGE_DEFAULT := 220.0
const ATTACK_COOLDOWN_DEFAULT := 1.10
const MOVE_SPEED := 110.0
const LEASH := 300.0
const FOLLOW_START := 96.0
const FOLLOW_STOP := 32.0
const TELEPORT_DIST := 360.0
const RESPAWN_DEFAULT := 22.0

var world: Node = null
var map: Node = null
var camp: Node = null
var is_watchtower: bool = true
var is_guardian: bool = true
var alive: bool = true
var hp: int = MAX_HP_DEFAULT
var max_hp: int = MAX_HP_DEFAULT
var armor: int = 0
var attack_damage: int = ATTACK_DAMAGE_DEFAULT
var attack_range: float = ATTACK_RANGE_DEFAULT
var attack_cooldown: float = ATTACK_COOLDOWN_DEFAULT
var respawn_time: float = RESPAWN_DEFAULT
var _attack_cd: float = 0.0
var _respawn_timer: float = 0.0
var _target: Node2D = null
var _scan_cd: float = 0.0
var _repath_cd: float = 0.0
var _path: PackedVector2Array = PackedVector2Array()
var _path_idx: int = 0
var _nav_step: Dictionary = {"position": Vector2.ZERO, "path_index": 0, "moved": 0.0, "dir": Vector2.ZERO}
var _stuck_t: float = 0.0
var _shot_flash: float = 0.0
var _hit_flash: float = 0.0
var _aim_dir: Vector2 = Vector2.RIGHT
var _bob_t: float = 0.0


func setup(_world: Node, _map: Node, _camp: Node, pos: Vector2) -> void:
	world = _world
	map = _map
	camp = _camp
	hp = max_hp
	global_position = pos
	alive = true
	visible = true


func _is_sim_active() -> bool:
	if world == null or not is_instance_valid(world):
		return false
	if world.has_method("is_sim_active"):
		return bool(world.is_sim_active())
	return true


func _king_node() -> Node2D:
	if world != null and ("king" in world) and world.king != null and is_instance_valid(world.king):
		return world.king as Node2D
	return null


func _snap_near(pos: Vector2) -> Vector2:
	if map != null and map.has_method("world_to_grid") and map.has_method("is_walkable"):
		var cell: Vector2i = map.world_to_grid(pos)
		if not map.is_walkable(cell):
			cell = map.find_nearest_walkable(cell)
		if cell.x != -1:
			return map.grid_to_world(cell) + Vector2(float(map.tile_size) / 2.0, float(map.tile_size) / 2.0)
	return pos


func _anchor_near_king() -> Vector2:
	var k: Node2D = _king_node()
	if k == null:
		return global_position
	return _snap_near(k.global_position + Vector2(-64, 24))


func _teleport_near_king(reason: String = "leash") -> void:
	var k: Node2D = _king_node()
	if k == null:
		return
	var origin: Vector2 = global_position
	var offsets: Array[Vector2] = [Vector2(-64, 24), Vector2(64, 24), Vector2(-64, -24), Vector2(64, -24), Vector2(0, 64), Vector2(0, -64), Vector2(-96, 0), Vector2(96, 0)]
	var chosen: Vector2 = k.global_position + offsets[0]
	var found: bool = false
	for off: Vector2 in offsets:
		var cand: Vector2 = k.global_position + off
		if map == null or map.is_walkable(map.world_to_grid(cand)):
			chosen = cand
			found = true
			break
	if not found:
		chosen = _snap_near(k.global_position)
	global_position = chosen
	_path = PackedVector2Array()
	_path_idx = 0
	_stuck_t = 0.0
	if world != null:
		if world.has_method("inc_stat"):
			world.inc_stat("guardian_teleported")
		if world.has_method("record_world_event"):
			world.record_world_event("guardian_teleported", {"from_x": origin.x, "from_y": origin.y, "to_x": chosen.x, "to_y": chosen.y, "reason": reason})


func _is_valid_target(e: Variant) -> bool:
	if e == null or not is_instance_valid(e):
		return false
	if not ("global_position" in e):
		return false
	if "alive" in e and not bool(e.alive):
		return false
	if "hp" in e and int(e.hp) <= 0:
		return false
	if "is_camp_vermin" in e and bool(e.is_camp_vermin):
		return false
	if "is_villager" in e and bool(e.is_villager):
		return false
	if "is_human_soldier" in e and bool(e.is_human_soldier):
		return false
	if "is_punitive" in e and bool(e.is_punitive):
		return false
	if "neutral" in e and bool(e.neutral) and not ("provoked" in e and bool(e.provoked)):
		return false
	var dist: float = global_position.distance_to((e as Node2D).global_position)
	if dist > attack_range:
		return false
	var k: Node2D = _king_node()
	if k != null and (e as Node2D).global_position.distance_to(k.global_position) > attack_range + 150.0:
		return false
	return true


func _is_priority_target(e: Variant) -> bool:
	if "hunts_king" in e and bool(e.hunts_king):
		return true
	if "role" in e and str(e.role) == "raider":
		return true
	return false


func _pick_target() -> Node2D:
	if world == null or not world.has_method("get_enemies"):
		return null
	var best: Node2D = null
	var best_prio: bool = false
	var best_d: float = INF
	for e: Variant in world.get_enemies():
		if not _is_valid_target(e):
			continue
		var d: float = global_position.distance_to((e as Node2D).global_position)
		var prio: bool = _is_priority_target(e)
		if best == null or (prio and not best_prio) or (prio == best_prio and d < best_d):
			best = e as Node2D
			best_prio = prio
			best_d = d
	return best


func _fire_at(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		return
	_attack_cd = attack_cooldown
	_shot_flash = 0.14
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("guardian_shots")
		world.inc_stat("watchtower_shots_fired")
	var hp_before: int = int(target.hp) if "hp" in target else 0
	if target.has_method("take_damage"):
		target.take_damage(attack_damage, self)
	var hp_after: int = 0
	if is_instance_valid(target) and ("hp" in target):
		hp_after = int(target.hp)
	var dealt: int = maxi(0, hp_before - hp_after)
	if dealt > 0 and world != null and world.has_method("inc_stat"):
		world.inc_stat("guardian_damage_dealt", dealt)
		world.inc_stat("watchtower_damage_dealt", dealt)
	queue_redraw()


func _follow_king(delta: float) -> void:
	var k: Node2D = _king_node()
	if k == null:
		return
	var kpos: Vector2 = k.global_position
	if global_position.distance_to(kpos) > TELEPORT_DIST:
		_teleport_near_king("leash")
		return
	var anchor: Vector2 = _anchor_near_king()
	var dist: float = global_position.distance_to(anchor)
	if _path.is_empty() or _path_idx >= _path.size():
		if dist > FOLLOW_START:
			_stuck_t += delta
			_repath_cd -= delta
			if _repath_cd <= 0.0 and map != null and map.has_method("get_path_world"):
				_repath_cd = 0.4
				_path = map.get_path_world(global_position, anchor)
				_path_idx = NavigationScript.start_index(_path, global_position, 4.0)
				if _path.is_empty():
					if _stuck_t >= 1.5:
						_teleport_near_king("path_fail")
				else:
					_stuck_t = 0.0
				return
		else:
			_stuck_t = 0.0
			return
	if dist <= FOLLOW_STOP:
		_path = PackedVector2Array()
		_path_idx = 0
		return
	var step: float = MOVE_SPEED * delta
	if not _path.is_empty() and _path_idx < _path.size():
		NavigationScript.step_along_path_into(_path, _path_idx, global_position, step, false, _nav_step)
		global_position = _nav_step["position"]
		_path_idx = int(_nav_step["path_index"])
	else:
		global_position = global_position.move_toward(anchor, step)
	if global_position.distance_to(kpos) > LEASH:
		_teleport_near_king("leash")


func _process(delta: float) -> void:
	_bob_t += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_shot_flash = maxf(0.0, _shot_flash - delta)
	if not _is_sim_active():
		queue_redraw()
		return
	if not alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn()
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_follow_king(delta)
	_scan_cd -= delta
	if _target != null and not _is_valid_target(_target):
		_target = null
	if _target == null and _scan_cd <= 0.0:
		_scan_cd = 0.2
		_target = _pick_target()
	if _target != null:
		var to_target: Vector2 = _target.global_position - global_position
		if to_target.length_squared() > 0.0001:
			_aim_dir = to_target.normalized()
		if _attack_cd <= 0.0:
			_fire_at(_target)
	queue_redraw()


func take_damage(amount: int, _attacker: Node = null) -> void:
	if not alive or hp <= 0:
		return
	var eff: int = maxi(1, amount - armor)
	hp = maxi(0, hp - eff)
	_hit_flash = 0.3
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("guardian_damage_taken", eff)
	if hp <= 0:
		_destroy()
	queue_redraw()


func _destroy() -> void:
	if not alive:
		return
	alive = false
	visible = false
	_target = null
	_path = PackedVector2Array()
	_respawn_timer = respawn_time
	if world != null:
		if world.has_method("inc_stat"):
			world.inc_stat("guardian_destroyed")
			world.inc_stat("watchtower_destroyed")
		if world.has_method("record_world_event"):
			world.record_world_event("guardian_destroyed", {"x": global_position.x, "y": global_position.y})


func _respawn() -> void:
	alive = true
	visible = true
	hp = max_hp
	_target = null
	_attack_cd = 0.5
	var k: Node2D = _king_node()
	if k != null:
		global_position = _snap_near(k.global_position + Vector2(-64, 24))
	if world != null:
		if world.has_method("inc_stat"):
			world.inc_stat("guardian_respawned")
		if world.has_method("record_world_event"):
			world.record_world_event("guardian_respawned", {"x": global_position.x, "y": global_position.y, "down_sec": respawn_time})


func _draw() -> void:
	if RunMetrics.data_only:
		return
	var bob: float = sin(_bob_t * 2.0) * 1.0
	var alpha: float = 1.0 if alive else 0.0
	if alpha <= 0.0:
		return
	var flash_mix: float = clampf(_hit_flash / 0.3, 0.0, 1.0)
	if WATCHTOWER_TEX != null:
		draw_circle(Vector2(0, 10), 14.0, Color(0, 0, 0, 0.18))
		var mod: Color = Color(1, 1, 1, alpha).lerp(Color(1.0, 0.5, 0.4, alpha), flash_mix * 0.7)
		draw_texture_rect(WATCHTOWER_TEX, Rect2(-27, -46 + bob * 0.5, 54, 54), false, mod)
		if _shot_flash > 0.0:
			var dir2: Vector2 = _aim_dir
			draw_line(dir2 * 10.0, dir2 * 26.0, Color(1.0, 0.92, 0.55, 0.85), 1.8)
		var ratio2: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		draw_rect(Rect2(Vector2(-16, -54), Vector2(32, 4)), Color(0.1, 0.1, 0.1, 0.65))
		draw_rect(Rect2(Vector2(-16, -54), Vector2(32.0 * ratio2, 4)), Color(0.35, 0.8, 0.4, 0.95))
		var f2 := ThemeDB.fallback_font
		if f2 != null:
			draw_string(f2, Vector2(-34, -58), "Страж %d/%d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_CENTER, 68, 9, Color(0.85, 0.95, 0.85, 0.9))
		return
	draw_circle(Vector2(0, 10), 14.0, Color(0, 0, 0, 0.18))
	var skin := Color(0.45, 0.68, 0.28, alpha)
	var body_col: Color = skin.lerp(Color(1.0, 0.45, 0.35), flash_mix * 0.7)
	draw_circle(Vector2(0, -12 + bob), 8.0, body_col)
	draw_circle(Vector2(-3, -15 + bob), 1.5, Color(1, 1, 0.9))
	draw_circle(Vector2(3, -15 + bob), 1.5, Color(1, 1, 0.9))
	# Корона стража
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -21 + bob), Vector2(-4, -27 + bob), Vector2(0, -23 + bob), Vector2(4, -27 + bob), Vector2(6, -21 + bob)]), Color(0.95, 0.8, 0.3))
	var dir: Vector2 = _aim_dir
	var perp := Vector2(-dir.y, dir.x)
	var hand: Vector2 = Vector2(0, -12 + bob) + dir * 6.0
	draw_line(hand + perp * 5.0, hand + dir * 3.0, Color(0.55, 0.38, 0.2), 1.5)
	draw_line(hand - perp * 5.0, hand + dir * 3.0, Color(0.55, 0.38, 0.2), 1.5)
	draw_line(hand + perp * 5.0, hand - perp * 5.0, Color(0.85, 0.85, 0.8, 0.8), 0.8)
	if _shot_flash > 0.0:
		draw_line(hand, hand + dir * 16.0, Color(1.0, 0.92, 0.55, 0.85), 1.8)
	var ratio: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-16, -34 + bob), Vector2(32, 4)), Color(0.1, 0.1, 0.1, 0.65))
	draw_rect(Rect2(Vector2(-16, -34 + bob), Vector2(32.0 * ratio, 4)), Color(0.35, 0.8, 0.4, 0.95))
	var f := ThemeDB.fallback_font
	if f != null:
		draw_string(f, Vector2(-34, -38 + bob), "Страж %d/%d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_CENTER, 68, 9, Color(0.85, 0.95, 0.85, 0.9))
