extends Node2D
## King on stretcher (payload). Player sets target (RMB), but the stretcher
## moves ONLY when enough goblin carriers are attached.
## Carriers are real goblins that occupy handle slots.

class_name KingStretcher
const RunMetrics = preload("res://scripts/run_metrics.gd")

const SpriteStorage = preload("res://scripts/sprite_storage.gd")
const NavigationScript = preload("res://scripts/navigation.gd")

signal arrived
signal carrier_count_changed(count: int, needed: int)

@export var tile_size: int = 32
@export var carriers_needed: int = 4 # need 4 goblins to carry
@export var max_carriers: int = 4
@export var speed: float = 68.0 # pixels/sec when fully carried (scaled by carrier ratio)
@export var max_hp: int = 100

var hp: int = 100
var attached_carriers: int = 0
var relay_lock: float = 0.0
var under_attack_timer: float = 0.0
var last_attacker: Node = null
var last_attacker_timer: float = 0.0
var speed_boost_timer: float = 0.0
var _regen_timer: float = 0.0
var camp_heal_acc: float = 0.0
var has_target: bool = false
var target_position: Vector2 = Vector2.ZERO
var path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var _nav_step: Dictionary = {"position": Vector2.ZERO, "path_index": 0, "moved": 0.0, "dir": Vector2.ZERO}
var _carry_progress_dist: float = 0.0
var _carry_progress_last: Vector2 = Vector2.ZERO
var map: Node = null # MapGenerator
var debug_draw: bool = false

# Slot system: 4 handles (2 left, 2 right)
var slots: Array = [null, null, null, null] # each is Node or null

var _bob_t: float = 0.0
var _sprite_tex: Texture2D = null
var _facing_vec: Vector2 = Vector2(0, 1)
const KING_SPRITE_COLS := 4
const KING_SPRITE_ROWS := 4

func _load_king_sprite() -> void:
	var path := SpriteStorage.sheet_path("king")
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			_sprite_tex = res as Texture2D
	if _sprite_tex == null:
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(path)) == OK:
			_sprite_tex = ImageTexture.create_from_image(img)
	if _sprite_tex != null:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _king_dir_col(dirv: Vector2) -> int:
	if dirv.length_squared() < 0.0001:
		return 0
	if absf(dirv.x) >= absf(dirv.y):
		return 1 if dirv.x < 0.0 else 2
	return 0 if dirv.y >= 0.0 else 3

func _king_action_row() -> int:
	if under_attack_timer > 0.0:
		return 2 # hurt
	if has_target and attached_carriers >= carriers_needed:
		return 1 # move
	return 0 # idle

func _draw_king_sprite(bob: float) -> bool:
	if _sprite_tex == null:
		return false
	var dirv: Vector2 = _facing_vec
	if has_target:
		if path_index < path.size():
			dirv = path[path_index] - global_position
		elif global_position.distance_to(target_position) > 1.0:
			dirv = target_position - global_position
	var col: int = _king_dir_col(dirv)
	var row: int = _king_action_row()
	var cw: float = float(_sprite_tex.get_width()) / float(KING_SPRITE_COLS)
	var ch: float = float(_sprite_tex.get_height()) / float(KING_SPRITE_ROWS)
	var src := Rect2(cw * float(col), ch * float(row), cw, ch)
	var pivot := Vector2(cw * 0.5, ch * 0.89)
	var anchor := Vector2(0.0, 12.0 + bob * 0.3)
	var dst_pos := anchor - pivot
	draw_texture_rect_region(_sprite_tex, Rect2(dst_pos, Vector2(cw, ch)), src, Color(1, 1, 1, 1))
	return true

func _draw_king_handles() -> void:
	var handles := get_handle_local_positions()
	for i in range(handles.size()):
		var hpos: Vector2 = handles[i]
		var occupied := slots[i] != null
		var hcol := Color(0.3, 0.9, 0.4, 0.9) if occupied else Color(0.8, 0.8, 0.8, 0.5)
		draw_circle(hpos, 3.5, hcol)
		draw_arc(hpos, 3.5, 0, TAU, 12, Color(0.1, 0.1, 0.1, 0.6), 1.0)

func _log(msg: String) -> void:
	var main_node := get_parent()
	if main_node != null and main_node.has_method("log_event"):
		main_node.log_event("[King] " + msg)
	else:
		print("[King] " + msg)

func set_map(m: Node) -> void:
	map = m

func _has_king_upgrade(id: String) -> bool:
	var main_node := get_parent()
	return main_node != null and main_node.has_method("has_king_upgrade") and bool(main_node.has_king_upgrade(id))

func take_damage(amount: int, _attacker: Node = null) -> void:
	if hp <= 0:
		return
	var eff_amount: int = maxi(1, amount)
	if _has_king_upgrade("iron_frame"):
		eff_amount = maxi(1, int(floor(float(amount) * 0.75)))
	var blocked: int = maxi(0, amount - eff_amount)
	var hp_before: int = hp
	hp = max(0, hp - eff_amount)
	var actual_dmg: int = hp_before - hp
	if _attacker != null and is_instance_valid(_attacker):
		last_attacker = _attacker
		last_attacker_timer = 8.0
	under_attack_timer = 6.0
	var main_node := get_parent()
	if main_node != null and main_node.has_method("inc_stat"):
		main_node.inc_stat("king_damage_taken", actual_dmg)
		main_node.inc_stat("king_hit_count")
		if blocked > 0:
			main_node.inc_stat("iron_frame_blocked", blocked)
	if main_node != null and main_node.has_method("on_king_attacked"):
		main_node.on_king_attacked(_attacker)
	if main_node != null and main_node.has_method("spawn_damage_number"):
		main_node.spawn_damage_number(global_position + Vector2(0, -40), eff_amount, Color(1.0,0.3,0.3))
	queue_redraw()

func set_target(world_pos: Vector2) -> void:
	var snapped: Vector2 = world_pos
	if map != null and map.has_method("world_to_grid") and map.has_method("grid_to_world"):
		var cell: Vector2i = map.world_to_grid(world_pos)
		if not map.is_walkable(cell):
			cell = map.find_nearest_walkable(cell)
		if cell != Vector2i(-1,-1):
			snapped = map.grid_to_world(cell) + Vector2(map.tile_size / 2.0, map.tile_size / 2.0)
	target_position = snapped
	has_target = true
	_recalc_path()
	if path.is_empty() and global_position.distance_to(target_position) > 8.0:
		has_target = false
		_log("King target unreachable")
		var main_node := get_parent()
		if main_node != null and main_node.has_method("record_world_event"):
			main_node.record_world_event("king_target_unreachable", {"x": target_position.x, "y": target_position.y})
	queue_redraw()

func clear_target() -> void:
	has_target = false
	path = PackedVector2Array()
	path_index = 0
	var mn := get_parent()
	if mn != null and mn.has_method("record_world_event"):
		mn.record_world_event("king_target_cleared", {"x": global_position.x, "y": global_position.y})
	queue_redraw()

func get_handle_local_positions() -> Array[Vector2]:
	var bob := _bob_offset()
	# 2 per side (4 total)
	return [
		Vector2(-36, -6 + bob), Vector2(-36, 10 + bob),
		Vector2(36, -6 + bob), Vector2(36, 10 + bob),
	]

func get_handle_world_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Vector2 in get_handle_local_positions():
		out.append(global_position + p)
	return out

func get_free_slot() -> int:
	for i in range(slots.size()):
		if slots[i] == null:
			return i
	return -1

func has_free_slot() -> bool:
	return get_free_slot() != -1

func request_attach(goblin: Node) -> int:
	# Already attached?
	for i in range(slots.size()):
		if slots[i] == goblin:
			return i
	var idx := get_free_slot()
	if idx == -1:
		return -1
	slots[idx] = goblin
	_sync_carrier_count()
	return idx

func detach(goblin: Node) -> void:
	for i in range(slots.size()):
		if slots[i] == goblin:
			slots[i] = null
	_sync_carrier_count()

func detach_all() -> void:
	for i in range(slots.size()):
		slots[i] = null
	_sync_carrier_count()

func _sync_carrier_count() -> void:
	# cleanup invalid refs
	for i in range(slots.size()):
		var s: Variant = slots[i]
		if s != null and s != self and not is_instance_valid(s):
			slots[i] = null
	var c := 0
	for s: Variant in slots:
		if s != null:
			c += 1
	if c != attached_carriers:
		attached_carriers = c
		carrier_count_changed.emit(attached_carriers, carriers_needed)
	queue_redraw()

func attach_carrier() -> void:
	# Debug/manual attach (no goblin node) - use a dummy marker
	for i in range(slots.size()):
		if slots[i] == null:
			slots[i] = self # sentinel meaning "dummy"
			_sync_carrier_count()
			return

func detach_carrier() -> void:
	# Remove last dummy first
	for i in range(slots.size() - 1, -1, -1):
		if slots[i] == self:
			slots[i] = null
			_sync_carrier_count()
			return
	# else remove last any
	for i in range(slots.size() - 1, -1, -1):
		if slots[i] != null:
			slots[i] = null
			_sync_carrier_count()
			return

func carrier_ratio() -> float:
	if max_carriers <= 0:
		return 1.0
	return clampf(float(attached_carriers) / float(max_carriers), 0.0, 1.0)

func can_move() -> bool:
	return attached_carriers >= carriers_needed and has_target

func _bob_offset() -> float:
	return sin(_bob_t * (4.0 if can_move() else 1.5)) * (1.5 if attached_carriers > 0 else 0.5)

func _recalc_path() -> void:
	if map == null or not has_target:
		path = PackedVector2Array()
		path_index = 0
		return
	path = map.get_path_world(global_position, target_position)
	path_index = NavigationScript.start_index(path, global_position, 4.0)
	queue_redraw()

func _process(delta: float) -> void:
	_bob_t += delta
	var main_node := get_parent()
	if main_node != null and main_node.has_method("is_sim_active") and not main_node.is_sim_active():
		queue_redraw()
		return
	under_attack_timer = maxf(0.0, under_attack_timer - delta)
	relay_lock = maxf(0.0, relay_lock - delta)
	last_attacker_timer = maxf(0.0, last_attacker_timer - delta)
	if last_attacker_timer <= 0.0:
		last_attacker = null
	speed_boost_timer = maxf(0.0, speed_boost_timer - delta)
	# passive regen (+ P0 «Походный ремкомплект»: половинная скорость регена под атакой)
	var regen_scale: float = 0.0
	var regen_under_fire: bool = false
	if under_attack_timer <= 0.0:
		regen_scale = 1.0
	elif _has_king_upgrade("repair_kit"):
		regen_scale = 0.5
		regen_under_fire = true
	if hp > 0 and hp < max_hp and regen_scale > 0.0:
		_regen_timer -= delta * regen_scale
		if _regen_timer <= 0.0:
			_regen_timer = 2.0
			# Горизонт 3/B: при >=4 союзниках рядом (6 клеток) реген 3% за тик вместо 2%.
			var healed_pct: float = 0.02
			var mn_al: Node = get_parent()
			if mn_al != null and mn_al.has_method("get_goblins"):
				var close_allies: int = 0
				for ga: Variant in mn_al.get_goblins():
					if not is_instance_valid(ga) or not (ga is Node2D):
						continue
					if ("alive" in ga) and not bool(ga.alive):
						continue
					if global_position.distance_squared_to((ga as Node2D).global_position) <= 192.0 * 192.0:
						close_allies += 1
						if close_allies >= 4:
							break
				if close_allies >= 4:
					healed_pct = 0.03
			var healed: int = mini(max_hp - hp, maxi(1, int(ceil(max_hp * healed_pct))))
			hp += healed
			if regen_under_fire and healed > 0:
				var mn_regen := get_parent()
				if mn_regen != null and mn_regen.has_method("inc_stat"):
					mn_regen.inc_stat("repair_kit_regen_under_fire", healed)
	if not can_move():
		# If we have a target but path may be stale (map regen etc.)
		if has_target and path.is_empty() and global_position.distance_to(target_position) > 8.0:
			# try replan once in a while
			_recalc_path()
			if path.is_empty():
				_log("King path empty, target blocked")
				has_target = false
		queue_redraw()
		return
	if path_index >= path.size():
		if global_position.distance_to(target_position) < 8.0:
			global_position = target_position
			has_target = false
			path = PackedVector2Array()
			var mn := get_parent()
			if mn != null and mn.has_method("record_world_event"):
				mn.record_world_event("king_arrived", {"x": global_position.x, "y": global_position.y})
			arrived.emit()
		else:
			# reached end of path but not target - replan
			_recalc_path()
			if path.is_empty():
				_log("King cannot reach target")
				var mn2 := get_parent()
				if mn2 != null and mn2.has_method("record_world_event"):
					mn2.record_world_event("king_path_fail", {"x": global_position.x, "y": global_position.y})
				has_target = false
		queue_redraw()
		return

	var next := path[path_index]
	var to_next := next - global_position
	if to_next.length_squared() > 0.0001:
		_facing_vec = to_next.normalized()
	var boost: float = 1.35 if speed_boost_timer > 0.0 else 1.0
	var biome_mult := 1.0
	if map != null and map.has_method("get_carry_mult_at_world"):
		biome_mult = map.get_carry_mult_at_world(global_position)
	var move_dist := speed * maxf(carrier_ratio(), 0.2) * boost * biome_mult * delta
	var before_pos := global_position
	NavigationScript.step_along_path_into(path, path_index, global_position, move_dist, false, _nav_step)
	global_position = _nav_step["position"]
	path_index = int(_nav_step["path_index"])
	_carry_progress_dist += global_position.distance_to(before_pos)
	if _carry_progress_dist >= 96.0:
		_carry_progress_dist = 0.0
		var mn := get_parent()
		if mn != null and mn.has_method("record_world_event"):
			mn.record_world_event("carry_progress", {"x": global_position.x, "y": global_position.y, "carriers": attached_carriers, "target_x": target_position.x, "target_y": target_position.y, "remaining": global_position.distance_to(target_position)})
	queue_redraw()

func _draw() -> void:
	if RunMetrics.data_only:
		return
	# Draw target marker and path
	if has_target:
		var local_target := to_local(target_position)
		draw_line(Vector2.ZERO, local_target, Color(1, 0.9, 0.2, 0.25), 2.0)
		draw_circle(local_target, 10.0, Color(0.9, 0.75, 0.2, 0.2))
		draw_arc(local_target, 10.0, 0, TAU, 20, Color(1.0, 0.85, 0.2, 0.9), 2.0)
		draw_line(local_target + Vector2(-6, 0), local_target + Vector2(6, 0), Color(1, 0.85, 0.2, 0.9), 2.0)
		draw_line(local_target + Vector2(0, -6), local_target + Vector2(0, 6), Color(1, 0.85, 0.2, 0.9), 2.0)

	if debug_draw and path.size() > 1:
		for i in range(path_index, path.size() - 1):
			var a := to_local(path[i])
			var b := to_local(path[i + 1])
			draw_line(a, b, Color(0.4, 1.0, 0.5, 0.5), 2.0)
		for i in range(path_index, path.size()):
			draw_circle(to_local(path[i]), 3.0, Color(0.4, 1.0, 0.5, 0.6))

	var bob := _bob_offset()

	# Shadow
	draw_circle(Vector2(0, 10 + bob * 0.2), 26, Color(0, 0, 0, 0.18))

	if _sprite_tex == null:
		_load_king_sprite()
	if _sprite_tex != null:
		_draw_king_sprite(bob)
		_draw_king_handles()
	else:

		# Stretcher poles
		var pole_color := Color(0.55, 0.38, 0.2)
		var pole_dark := Color(0.4, 0.26, 0.14)
		draw_rect(Rect2(-34, -10 + bob, 68, 4), pole_color)
		draw_rect(Rect2(-34, 10 + bob, 68, 4), pole_color)
		draw_rect(Rect2(-34, -10 + bob, 68, 1), pole_dark)
		draw_rect(Rect2(-34, 10 + bob, 68, 1), pole_dark)
		for x_off: int in [-20, 0, 20]:
			draw_rect(Rect2(x_off - 6, -10 + bob, 12, 24), Color(0.62, 0.44, 0.24))
			draw_rect(Rect2(x_off - 6, -10 + bob, 12, 24), Color(0.35, 0.22, 0.12), false, 1.0)

		# Handles (6 positions)
		var handles := get_handle_local_positions()
		for i in range(handles.size()):
			var hpos: Vector2 = handles[i]
			var occupied := slots[i] != null
			var hcol := Color(0.3, 0.9, 0.4, 0.9) if occupied else Color(0.8, 0.8, 0.8, 0.5)
			draw_circle(hpos, 3.5, hcol)
			draw_arc(hpos, 3.5, 0, TAU, 12, Color(0.1, 0.1, 0.1, 0.6), 1.0)

		# Pillows pile
		draw_circle(Vector2(-6, 2 + bob), 12, Color(0.65, 0.2, 0.25))
		draw_circle(Vector2(7, 3 + bob), 11, Color(0.5, 0.2, 0.55))
		draw_circle(Vector2(0, -4 + bob), 12, Color(0.75, 0.25, 0.3))
		draw_circle(Vector2(4, -8 + bob), 9, Color(0.6, 0.18, 0.45))
		draw_circle(Vector2(-8, -6 + bob), 8, Color(0.7, 0.3, 0.3))

		# Fat goblin king body
		var skin := Color(0.45, 0.68, 0.28)
		var skin_dark := Color(0.32, 0.5, 0.2)
		draw_circle(Vector2(0, -6 + bob), 14, skin)
		draw_circle(Vector2(0, -2 + bob), 13, skin)
		draw_circle(Vector2(0, -22 + bob), 9, skin)
		draw_circle(Vector2(-10, -22 + bob), 4, skin_dark)
		draw_circle(Vector2(10, -22 + bob), 4, skin_dark)
		draw_circle(Vector2(-10, -22 + bob), 2.2, Color(0.55, 0.45, 0.25))
		draw_circle(Vector2(10, -22 + bob), 2.2, Color(0.55, 0.45, 0.25))
		var crown_col := Color(0.95, 0.78, 0.2)
		var crown_pts := PackedVector2Array([
			Vector2(-8, -28 + bob), Vector2(-8, -36 + bob), Vector2(-4, -31 + bob),
			Vector2(0, -38 + bob), Vector2(4, -31 + bob), Vector2(8, -36 + bob), Vector2(8, -28 + bob),
		])
		draw_colored_polygon(crown_pts, crown_col)
		draw_polyline(crown_pts, Color(0.7, 0.5, 0.1), 1.5)
		draw_circle(Vector2(0, -33 + bob), 1.8, Color(0.9, 0.2, 0.2))
		draw_circle(Vector2(-5, -32 + bob), 1.2, Color(0.2, 0.5, 0.9))
		draw_circle(Vector2(5, -32 + bob), 1.2, Color(0.2, 0.8, 0.3))
		draw_circle(Vector2(-3, -23 + bob), 1.8, Color(1, 1, 0.9))
		draw_circle(Vector2(3, -23 + bob), 1.8, Color(1, 1, 0.9))
		draw_circle(Vector2(-2.5, -22.7 + bob), 0.9, Color(0.1, 0.1, 0.1))
		draw_circle(Vector2(3.5, -22.7 + bob), 0.9, Color(0.1, 0.1, 0.1))
		draw_arc(Vector2(0, -18 + bob), 3.5, 0.1, PI - 0.1, 8, Color(0.25, 0.15, 0.1), 1.5)

	# Carrier count bar
	var ratio := carrier_ratio()
	var bar_w := 44.0
	var bar_h := 5.0
	var bar_pos := Vector2(-bar_w / 2.0, -48 + bob)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.1, 0.1, 0.1, 0.6))
	var fill_col := Color(0.3, 0.9, 0.35) if attached_carriers >= carriers_needed else Color(0.9, 0.6, 0.2)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(1, 1, 1, 0.5), false, 1.0)
	# HP bar
	var hp_ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var hp_pos := Vector2(-bar_w / 2.0, -56 + bob)
	draw_rect(Rect2(hp_pos, Vector2(bar_w, 4)), Color(0.1,0.1,0.1,0.6))
	draw_rect(Rect2(hp_pos, Vector2(bar_w * hp_ratio, 4)), Color(0.9,0.3,0.25,0.9))
	draw_rect(Rect2(hp_pos, Vector2(bar_w, 4)), Color(1,1,1,0.4), false, 1.0)
