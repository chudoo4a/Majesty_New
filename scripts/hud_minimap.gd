extends Control
## Мини-карта в стиле панели «Карта» из HUD-концепта B:
## текстура биомов, маршрут, логова, деревни, король и гоблины.
## Preload-only модуль (без class_name).

var main = null
var _route := PackedVector2Array()
var _route_size := Vector2.ZERO
var _map_tex: ImageTexture = null
var _cached_map_id: int = 0
var _cached_seed: int = -1
var _cached_w: int = 0
var _cached_h: int = 0

const BIOME_COLORS := {
	"meadow": Color(0.28, 0.39, 0.25),
	"dark_forest": Color(0.18, 0.29, 0.21),
	"bog": Color(0.23, 0.34, 0.33),
	"rocky_ridge": Color(0.39, 0.37, 0.31),
	"old_road": Color(0.49, 0.43, 0.31),
	"rock_cliff": Color(0.15, 0.17, 0.16),
}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			focus_camera_at(mb.position)
			accept_event()

## Перевод локальной точки миникарты (0..size) в мировые координаты.
func world_pos_at_mini(local_pos: Vector2) -> Vector2:
	if main == null or main.map == null or not is_instance_valid(main.map):
		return Vector2.ZERO
	var m = main.map
	var ww: float = float(maxi(1, int(m.map_width) * int(m.tile_size)))
	var wh: float = float(maxi(1, int(m.map_height) * int(m.tile_size)))
	var nx: float = clampf(local_pos.x / maxf(1.0, size.x), 0.0, 1.0)
	var ny: float = clampf(local_pos.y / maxf(1.0, size.y), 0.0, 1.0)
	return Vector2(nx * ww, ny * wh)

## Клик по миникарте: перенести камеру в соответствующую точку карты.
func focus_camera_at(local_pos: Vector2) -> bool:
	if main == null or main.input_controller == null:
		return false
	if not main.input_controller.has_method("focus_camera_on_world"):
		return false
	main.input_controller.focus_camera_on_world(world_pos_at_mini(local_pos))
	queue_redraw()
	return true

func refresh() -> void:
	if main == null or main.map == null or not is_instance_valid(main.map):
		queue_redraw()
		return
	var m = main.map
	var mid: int = int(m.get_instance_id())
	var seed_v: int = int(m.map_seed) if "map_seed" in m else 0
	if _map_tex == null or mid != _cached_map_id or seed_v != _cached_seed or int(m.map_width) != _cached_w or int(m.map_height) != _cached_h:
		_build_map_texture(m)
	queue_redraw()

func _build_map_texture(m) -> void:
	var w: int = int(m.map_width)
	var h: int = int(m.map_height)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	if "biome_grid" in m and "grid" in m:
		for y in range(h):
			for x in range(w):
				var col: Color = Color(0.16, 0.18, 0.15)
				if y < (m.grid as Array).size() and x < (m.grid[y] as Array).size():
					var is_wall: bool = int(m.grid[y][x]) != 0
					if is_wall:
						col = Color(0.12, 0.14, 0.12)
					else:
						var biome: String = "meadow"
						if y < (m.biome_grid as Array).size() and x < (m.biome_grid[y] as Array).size():
							biome = str(m.biome_grid[y][x])
						col = BIOME_COLORS.get(biome, Color(0.24, 0.32, 0.22))
						# р8: визуальный слой воды поверх биома; приоритет как в мире:
						# old_road (дороги/броды/мосты) > вода > мелководье > биом.
						if biome != "old_road":
							if "water_cells" in m and (m.water_cells as Dictionary).has(y * w + x):
								col = Color(0.16, 0.28, 0.33)
							elif "shallow_cells" in m and (m.shallow_cells as Dictionary).has(y * w + x):
								col = Color(0.50, 0.52, 0.42)
				img.set_pixel(x, y, col)
	_map_tex = ImageTexture.create_from_image(img)
	_cached_map_id = int(m.get_instance_id())
	_cached_seed = int(m.map_seed) if "map_seed" in m else 0
	_cached_w = w
	_cached_h = h
	_cache_route(m)

func _cache_route(m) -> void:
	_route_size = size
	_route.clear()
	if m.route_world.size() >= 2:
		for point: Vector2 in m.route_world:
			_route.append(_to_mini(point, m))
	else:
		var offset: Vector2 = Vector2.ONE * m.tile_size * 0.5
		_route.append(_to_mini(m.grid_to_world(m.start_cell) + offset, m))
		_route.append(_to_mini(m.grid_to_world(m.finish_cell) + offset, m))

func _to_mini(world_pos: Vector2, m) -> Vector2:
	var ww: float = float(maxi(1, int(m.map_width) * int(m.tile_size)))
	var wh: float = float(maxi(1, int(m.map_height) * int(m.tile_size)))
	return Vector2(clampf(world_pos.x / ww, 0.0, 1.0) * size.x, clampf(world_pos.y / wh, 0.0, 1.0) * size.y)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.14, 0.12, 1.0))
	if main == null or main.map == null or not is_instance_valid(main.map):
		return
	var m = main.map
	if _map_tex == null:
		_build_map_texture(m)
	if _map_tex != null:
		draw_texture_rect(_map_tex, Rect2(Vector2.ZERO, size), false, Color(1.0, 1.0, 1.0, 0.92))
	# Лёгкое затемнение по краям для читаемости маркеров.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.09, 0.07, 0.12))
	# р14: мосты/броды и пульсирующие событийные маркеры живого мира.
	_draw_world_activity(m)

	if _route_size != size:
		_cache_route(m)
	if _route.size() >= 2:
		draw_polyline(_route, Color(0.16, 0.11, 0.06, 0.8), 4.0, true)
		draw_polyline(_route, Color(0.72, 0.61, 0.41, 0.95), 2.2, true)

	# Деревни — красные треугольники (разграбленные — серые).
	for v: Variant in main.get_villages():
		if not is_instance_valid(v) or not (v is Node2D):
			continue
		var vp: Vector2 = _to_mini((v as Node2D).global_position, m)
		var col := Color(0.80, 0.27, 0.20)
		if "state" in v and int(v.state) >= 5:
			col = Color(0.45, 0.42, 0.36)
		_draw_triangle(vp, 5.0, col)
	# Логова — светло-коричневые квадраты.
	for l: Variant in main.lairs:
		if not is_instance_valid(l) or not ("alive" in l) or not bool(l.alive) or not (l is Node2D):
			continue
		var lp: Vector2 = _to_mini((l as Node2D).global_position, m)
		draw_rect(Rect2(lp.x - 3.0, lp.y - 3.0, 6.0, 6.0), Color(0.12, 0.08, 0.05))
		draw_rect(Rect2(lp.x - 2.2, lp.y - 2.2, 4.4, 4.4), Color(0.74, 0.62, 0.43))
	# Экспедиция: ключи, клетки пленных, портал и место обряда.
	if "expedition" in main and main.expedition != null and is_instance_valid(main.expedition):
		var exp = main.expedition
		if exp.ritual_pos != Vector2.ZERO and str(exp.mode) != "portal":
			var rp: Vector2 = _to_mini(exp.ritual_pos, m)
			draw_arc(rp, 4.5, 0.0, TAU, 16, Color(0.50, 0.91, 1.0, 0.95), 1.6)
		for cg: Variant in exp.cages:
			if bool((cg as Dictionary).get("taken", false)):
				continue
			var cp_m: Vector2 = _to_mini((cg as Dictionary)["pos"], m)
			draw_rect(Rect2(cp_m.x - 2.6, cp_m.y - 2.6, 5.2, 5.2), Color(0.15, 0.08, 0.05))
			draw_rect(Rect2(cp_m.x - 1.8, cp_m.y - 1.8, 3.6, 3.6), Color(1.0, 0.55, 0.38))
		if exp.portal_pos != Vector2.ZERO:
			var pp: Vector2 = _to_mini(exp.portal_pos, m)
			var portal_col := Color(0.50, 0.91, 1.0) if bool(exp.portal_active) else Color(0.60, 0.63, 0.66)
			draw_circle(pp, 3.6, Color(0.07, 0.10, 0.11, 0.9))
			draw_arc(pp, 3.3, 0.0, TAU, 14, portal_col, 1.7)
		for kp_d: Variant in exp.key_points:
			if bool((kp_d as Dictionary).get("taken", false)):
				continue
			var kp_m: Vector2 = _to_mini((kp_d as Dictionary)["pos"], m)
			# Ключ — ярко-золотой ромб с тёмной обводкой (заметен на любом биоме).
			var kp_dark := Color(0.16, 0.10, 0.03)
			var kp_gold := Color(1.0, 0.84, 0.28)
			draw_colored_polygon(PackedVector2Array([kp_m + Vector2(0, -5.6), kp_m + Vector2(5.6, 0), kp_m + Vector2(0, 5.6), kp_m + Vector2(-5.6, 0)]), kp_dark)
			draw_colored_polygon(PackedVector2Array([kp_m + Vector2(0, -4.0), kp_m + Vector2(4.0, 0), kp_m + Vector2(0, 4.0), kp_m + Vector2(-4.0, 0)]), kp_gold)
	# Карательный отряд и его маркер подхода — красные/оранжевые значки.
	if ("_punitive_squad" in main) and main._punitive_squad != null and is_instance_valid(main._punitive_squad):
		var pp_sq: Vector2 = _to_mini(main._punitive_squad.global_position, m)
		draw_circle(pp_sq, 6.0, Color(0.15, 0.03, 0.03, 0.95))
		draw_arc(pp_sq, 5.5, 0.0, TAU, 16, Color(1.0, 0.35, 0.28), 2.0)
		draw_line(pp_sq + Vector2(-3.0, -3.0), pp_sq + Vector2(3.0, 3.0), Color(1.0, 0.9, 0.85), 1.5)
		draw_line(pp_sq + Vector2(3.0, -3.0), pp_sq + Vector2(-3.0, 3.0), Color(1.0, 0.9, 0.85), 1.5)
	if ("_punitive_marker" in main) and main._punitive_marker != null and is_instance_valid(main._punitive_marker):
		var pp_warn: Vector2 = _to_mini(main._punitive_marker.global_position, m)
		draw_colored_polygon(PackedVector2Array([pp_warn + Vector2(0, -7), pp_warn + Vector2(7, 0), pp_warn + Vector2(0, 7), pp_warn + Vector2(-7, 0)]), Color(0.16, 0.08, 0.02, 0.9))
		draw_colored_polygon(PackedVector2Array([pp_warn + Vector2(0, -4.5), pp_warn + Vector2(4.5, 0), pp_warn + Vector2(0, 4.5), pp_warn + Vector2(-4.5, 0)]), Color(1.0, 0.55, 0.15))
	# Боссы-POI — крупные фиолетовые ромбы (видны, пока живы).
	for be: Variant in main.get_enemies():
		if not is_instance_valid(be) or not ("is_boss" in be) or not bool(be.is_boss):
			continue
		if ("alive" in be) and not bool(be.alive):
			continue
		if not (be is Node2D):
			continue
		var bp: Vector2 = _to_mini((be as Node2D).global_position, m)
		var boss_col := Color(0.82, 0.37, 0.98)
		draw_circle(bp, 6.5, Color(0.10, 0.04, 0.13, 0.95))
		draw_arc(bp, 6.0, 0.0, TAU, 18, boss_col, 1.8)
		draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -6.5), bp + Vector2(5.0, 0), bp + Vector2(0, 6.5), bp + Vector2(-5.0, 0)]), boss_col)
		draw_circle(bp, 1.8, Color(0.12, 0.04, 0.16))
	# Мини-POI — голубые ромбы; караваны — жёлтые точки.
	if ("mini_pois" in main):
		for mp: Variant in main.mini_pois:
			if not is_instance_valid(mp) or not (mp is Node2D):
				continue
			if ("used" in mp) and bool(mp.used):
				continue
			var mpp: Vector2 = _to_mini((mp as Node2D).global_position, m)
			draw_colored_polygon(PackedVector2Array([mpp + Vector2(0, -4.5), mpp + Vector2(4.5, 0), mpp + Vector2(0, 4.5), mpp + Vector2(-4.5, 0)]), Color(0.45, 0.88, 0.96, 0.95))
	if ("caravans" in main):
		for cv: Variant in main.caravans:
			if not is_instance_valid(cv) or not (cv is Node2D):
				continue
			var cvp: Vector2 = _to_mini((cv as Node2D).global_position, m)
			draw_circle(cvp, 3.2, Color(0.16, 0.10, 0.03, 0.95))
			draw_circle(cvp, 2.2, Color(1.0, 0.82, 0.30, 0.98))
	# Гоблины — зелёные точки; выбранный обведён золотом.
	var selected = main.selected_goblin if "selected_goblin" in main else null
	for g: Variant in main.get_goblins():
		if not is_instance_valid(g) or not (g is Node2D):
			continue
		var gp: Vector2 = _to_mini((g as Node2D).global_position, m)
		if g == selected:
			draw_circle(gp, 4.6, Color(0.95, 0.82, 0.40))
			draw_circle(gp, 2.8, Color(0.48, 0.73, 0.29))
		else:
			draw_circle(gp, 2.6, Color(0.10, 0.08, 0.04, 0.8))
			draw_circle(gp, 1.8, Color(0.55, 0.81, 0.34))
	if main.camera != null:
		var area: Rect2 = main.input_controller.play_area
		var transform_to_world: Transform2D = main.get_canvas_transform().affine_inverse()
		var corner := _to_mini(transform_to_world * area.position, m)
		var opposite := _to_mini(transform_to_world * area.end, m)
		draw_rect(Rect2(corner, opposite - corner), Color("fff4caad"), false, 1.0)
	if main.mission != null and main.mission.is_inside_tree():
		var target := _to_mini(main.mission.destination, m)
		draw_circle(target, 6, Color("241607"))
		draw_arc(target, 5, 0, TAU, 16, Color("ffcf55"), 2.0)
		draw_circle(target, 2, Color("fff3ce"))
	# Король — тёмный круг с золотой окантовкой и короной-треугольником.
	if main.king != null and is_instance_valid(main.king):
		var kp: Vector2 = _to_mini(main.king.global_position, m)
		draw_circle(kp, 7.5, Color(0.12, 0.08, 0.04))
		draw_arc(kp, 7.5, 0.0, TAU, 20, Color(0.95, 0.78, 0.34), 2.0)
		draw_colored_polygon(PackedVector2Array([kp + Vector2(-4.2, 1.8), kp + Vector2(-3.6, -2.4), kp + Vector2(-1.4, -0.4), kp + Vector2(0.0, -3.6), kp + Vector2(1.4, -0.4), kp + Vector2(3.6, -2.4), kp + Vector2(4.2, 1.8)]), Color(0.96, 0.80, 0.36))

## р14: мосты/броды + краткие маркеры последних событий мира (TTL 12 с).
func _draw_world_activity(m) -> void:
	if "river_crossings" in m:
		for c: Variant in m.river_crossings:
			var cd: Dictionary = c
			var cp: Vector2 = _to_mini(cd.get("center", Vector2.ZERO), m)
			draw_rect(Rect2(cp.x - 2.6, cp.y - 2.6, 5.2, 5.2), Color(0.12, 0.09, 0.04, 0.9))
			draw_rect(Rect2(cp.x - 1.7, cp.y - 1.7, 3.4, 3.4), Color(1.0, 0.84, 0.30, 0.98))
	if "extra_fords" in m:
		for f: Variant in m.extra_fords:
			var fd: Dictionary = f
			var fp: Vector2 = _to_mini(fd.get("pos", Vector2.ZERO), m)
			draw_circle(fp, 2.1, Color(0.50, 0.90, 0.98, 0.95))
	if not ("world_event_log" in main):
		return
	var now: float = float(main._world_time) if ("_world_time" in main) else 0.0
	var log_arr: Array = main.world_event_log
	var scanned: int = 0
	var from_i: int = maxi(0, log_arr.size() - 160)
	for i in range(log_arr.size() - 1, from_i - 1, -1):
		var e: Variant = log_arr[i]
		if not (e is Dictionary):
			continue
		var ed: Dictionary = e
		var et: float = float(ed.get("t", 0.0))
		var age: float = now - et
		if age < 0.0 or age > 12.0:
			continue
		var ev: String = str(ed.get("event", ""))
		var meta: Dictionary = ed.get("meta", {}) if (ed.get("meta", {}) is Dictionary) else {}
		var mx: float = float(meta.get("x", NAN))
		var my: float = float(meta.get("y", NAN))
		if is_nan(mx) or is_nan(my):
			continue
		var col: Color = Color(0.9, 0.9, 0.9, 0.9)
		var rad: float = 4.0
		match ev:
			"village_raid", "village_alert", "village_looted", "village_mob_formed", "village_battle_started":
				col = Color(1.0, 0.36, 0.28, 0.95); rad = 4.2
			"caravan_raided", "caravan_panic":
				col = Color(1.0, 0.84, 0.28, 0.95); rad = 3.6
			"lair_village_raid", "pack_travel", "lair_sally", "lair_scout_sally", "lair_alarm":
				col = Color(0.82, 0.42, 0.98, 0.95); rad = 3.8
			"lair_reinforcement_up", "rumor_spread":
				col = Color(0.45, 0.72, 1.0, 0.95); rad = 3.0
			"punitive_squad_called", "punitive_squad_approaching", "hunter_squad_called":
				col = Color(1.0, 0.55, 0.22, 0.98); rad = 5.2
			"weather_change":
				col = Color(0.88, 0.94, 1.0, 0.9); rad = 5.5
			_:
				continue
		var ep: Vector2 = _to_mini(Vector2(mx, my), m)
		var k: float = 1.0 - age / 12.0
		draw_arc(ep, rad + (1.0 - k) * 6.0, 0.0, TAU, 14, Color(col.r, col.g, col.b, 0.35 + 0.55 * k), 1.6)
		draw_circle(ep, 1.8, Color(col.r, col.g, col.b, 0.9))
		scanned += 1
		if scanned >= 24:
			break

func _draw_triangle(center: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([center + Vector2(0.0, -r), center + Vector2(r, r * 0.85), center + Vector2(-r, r * 0.85)])
	draw_colored_polygon(pts, Color(0.12, 0.08, 0.05))
	var inner := PackedVector2Array([center + Vector2(0.0, -r + 1.5), center + Vector2(r - 1.5, r * 0.85 - 1.2), center + Vector2(-r + 1.5, r * 0.85 - 1.2)])
	draw_colored_polygon(inner, color)
