extends RefCounted
## Вынесено из main.gd: карательный отряд короля людей (тревога, вход, отряд, статус).
## Состояние (_punitive_*) остаётся в полях main; модуль без class_name (preload).
const PunitiveMarkerScript = preload("res://scripts/punitive_marker.gd")
const HumanSquadScript = preload("res://scripts/human_squad.gd")


static func clear_punitive_marker(host) -> void:
	if host._punitive_marker != null and is_instance_valid(host._punitive_marker):
		host._punitive_marker.queue_free()
	host._punitive_marker = null


static func update_punitive(host, delta: float) -> void:
	host._punitive_cooldown = maxf(0.0, host._punitive_cooldown - delta)
	if host._punitive_squad != null and not is_instance_valid(host._punitive_squad):
		host._punitive_squad = null
	# р14 (живой мир): промежуточный отряд охотников за головами — при злости60..99,
	# только с P>=6 (не ломает раннюю игру) и не одновременно с карательным отрядом.
	update_hunter_squad(host, delta)
	if host._punitive_squad != null:
		return
	if host._punitive_warning_timer > 0.0:
		host._punitive_warning_timer -= delta
		if host._punitive_marker != null and is_instance_valid(host._punitive_marker) and host._punitive_marker.has_method("update_timer"):
			host._punitive_marker.update_timer(delta, maxf(0.0, host._punitive_warning_timer))
		if host._punitive_warning_timer <= 0.0:
			spawn_punitive_expedition(host)
		return
	if host._punitive_cooldown <= 0.0 and host.human_anger >= host.PUNITIVE_ANGER_THRESHOLD:
		begin_punitive_alert(host)


static func update_hunter_squad(host, delta: float) -> void:
	if host._hunter_squad != null and not is_instance_valid(host._hunter_squad):
		host._hunter_squad = null
	host._hunter_cooldown = maxf(0.0, host._hunter_cooldown - delta)
	if host._hunter_squad != null or host._hunter_cooldown > 0.0:
		return
	if host.human_anger < host.HUNTER_ANGER_THRESHOLD or host.human_anger >= host.PUNITIVE_ANGER_THRESHOLD:
		return
	if int(host.world_pressure_level) < host.HUNTER_MIN_PRESSURE:
		return
	if host._punitive_squad != null or host._punitive_warning_timer > 0.0:
		return
	spawn_hunter_squad(host)


static func spawn_hunter_squad(host) -> void:
	if host.map == null or host.king == null or not is_instance_valid(host.king):
		return
	var king_pos: Vector2 = host.king.global_position
	var entry: Dictionary = pick_punitive_entry(host, king_pos)
	if entry.is_empty():
		host._hunter_cooldown = 10.0
		return
	var squad = HumanSquadScript.new()
	squad.name = "HunterSquad"
	squad.light_mode = true
	host.add_child(squad)
	squad.setup(host, host.map, host.king, 1, [king_pos], entry.get("pos", Vector2.ZERO))
	host._hunter_squad = squad
	host._hunter_cooldown = host.HUNTER_COOLDOWN
	host._mark_hostile_cache_dirty()
	host.inc_stat("hunter_squad_called")
	host.record_world_event("hunter_squad_called", {
		"units": squad.units.size(), "x": squad.global_position.x, "y": squad.global_position.y,
		"anger": host.human_anger, "pressure": int(host.world_pressure_level),
	})
	host._show_note("Люди выслали охотников за головами! (злость %d)" % host.human_anger)


static func edge_name_ru(edge: String) -> String:
	match edge:
		"W": return "запад"
		"E": return "восток"
		"N": return "север"
		"S": return "юг"
	return edge


static func pick_punitive_entry(host, target_pos: Vector2) -> Dictionary:
	var map = host.map
	if map == null:
		return {}
	var w: int = map.map_width
	var h: int = map.map_height
	var c: Vector2i = map.world_to_grid(target_pos)
	var min_x: int = 3
	var max_x: int = w - 4
	var min_y: int = 3
	var max_y: int = h - 4
	var cx: int = clampi(c.x, min_x, max_x)
	var cy: int = clampi(c.y, min_y, max_y)
	var candidates: Array = [
		{"edge": "W", "cell": Vector2i(min_x, cy)},
		{"edge": "E", "cell": Vector2i(max_x, cy)},
		{"edge": "N", "cell": Vector2i(cx, min_y)},
		{"edge": "S", "cell": Vector2i(cx, max_y)},
	]
	var sc: Vector2i = map.start_cell
	var start_edges: Array = []
	if float(sc.x) < float(w) * 0.3:
		start_edges.append("W")
	elif float(sc.x) > float(w) * 0.7:
		start_edges.append("E")
	if float(sc.y) < float(h) * 0.3:
		start_edges.append("N")
	elif float(sc.y) > float(h) * 0.7:
		start_edges.append("S")
	var best: Dictionary = {}
	var best_score: float = 1e12
	var best_connected: Dictionary = {}
	var best_connected_score: float = 1e12
	var best_target_connected: Dictionary = {}
	var best_target_connected_score: float = 1e12
	var king_pos: Vector2 = Vector2.ZERO
	var have_king: bool = host.king != null and is_instance_valid(host.king)
	if have_king:
		king_pos = (host.king as Node2D).global_position
	var can_path: bool = map.has_method("get_path_world")
	for cand: Variant in candidates:
		var cd: Dictionary = cand
		var cell: Vector2i = map.find_nearest_walkable(cd["cell"], 28)
		if cell.x < 0:
			continue
		var pos: Vector2 = map.grid_to_world(cell) + Vector2(host.tile_size / 2.0, host.tile_size / 2.0)
		var score: float = target_pos.distance_to(pos)
		if start_edges.has(str(cd["edge"])):
			score *= 1.8
		var to_target_ok: bool = true
		var to_main_ok: bool = true
		if can_path:
			to_target_ok = not map.get_path_world(pos, target_pos).is_empty()
			if have_king:
				to_main_ok = not map.get_path_world(pos, king_pos).is_empty()
			else:
				to_main_ok = to_target_ok
		if score < best_score:
			best_score = score
			best = {"edge": str(cd["edge"]), "pos": pos}
		if to_main_ok:
			if score < best_connected_score:
				best_connected_score = score
				best_connected = {"edge": str(cd["edge"]), "pos": pos}
			if to_target_ok and score < best_target_connected_score:
				best_target_connected_score = score
				best_target_connected = {"edge": str(cd["edge"]), "pos": pos}
	# Вход должен быть связан с основной частью карты (где король/маршрут),
	# чтобы отряд не появлялся в изолированной области. Если цель недостижима,
	# всё равно выбираем связанный с королём вход — цель обработается как недоступная.
	if not best_target_connected.is_empty():
		return best_target_connected
	if not best_connected.is_empty():
		return best_connected
	return best


static func nearest_edge_point(host, pos: Vector2) -> Vector2:
	var map = host.map
	if map == null:
		return pos
	var w: int = map.map_width
	var h: int = map.map_height
	var c: Vector2i = map.world_to_grid(pos)
	var min_x: int = 3
	var max_x: int = w - 4
	var min_y: int = 3
	var max_y: int = h - 4
	var cx: int = clampi(c.x, min_x, max_x)
	var cy: int = clampi(c.y, min_y, max_y)
	var cells: Array = [Vector2i(min_x, cy), Vector2i(max_x, cy), Vector2i(cx, min_y), Vector2i(cx, max_y)]
	var best: Vector2 = pos
	var best_d: float = 1e12
	for cell0: Variant in cells:
		var cell: Vector2i = map.find_nearest_walkable(cell0, 28)
		if cell.x < 0:
			continue
		var ep: Vector2 = map.grid_to_world(cell) + Vector2(host.tile_size / 2.0, host.tile_size / 2.0)
		var d: float = pos.distance_to(ep)
		if d < best_d:
			best_d = d
			best = ep
	return best


static func pick_punitive_exit_point(host, pos: Vector2) -> Vector2:
	return nearest_edge_point(host, pos)


static func begin_punitive_alert(host) -> void:
	if host._punitive_warning_timer > 0.0 or host._punitive_marker != null:
		return
	var target_pos: Vector2 = host._last_looted_village_pos
	if target_pos == Vector2.ZERO and host.king != null and is_instance_valid(host.king):
		target_pos = host.king.global_position
	# Вход выбираем с учётом и разорённой деревни, и текущей позиции короля.
	if target_pos != Vector2.ZERO and host.king != null and is_instance_valid(host.king):
		target_pos = target_pos.lerp(host.king.global_position, 0.35)
	var entry: Dictionary = pick_punitive_entry(host, target_pos)
	if entry.is_empty():
		host._punitive_cooldown = 5.0
		return
	host._punitive_entry_pos = entry.get("pos", Vector2.ZERO)
	host._punitive_entry_edge = str(entry.get("edge", ""))
	host._punitive_warning_timer = host.PUNITIVE_WARNING_TIME
	clear_punitive_marker(host)
	host._punitive_marker = PunitiveMarkerScript.new()
	host._punitive_marker.name = "PunitiveWarningMarker"
	host.add_child(host._punitive_marker)
	host._punitive_marker.setup(host._punitive_entry_pos, host._punitive_entry_edge, host.PUNITIVE_WARNING_TIME)
	host.inc_stat("punitive_squad_approaching")
	host.record_world_event("punitive_squad_approaching", {
		"wave": host._punitive_wave + 1, "edge": host._punitive_entry_edge,
		"x": host._punitive_entry_pos.x, "y": host._punitive_entry_pos.y,
		"delay": host.PUNITIVE_WARNING_TIME, "anger": host.human_anger,
	})
	host._show_note("Король людей шлёт карательный отряд! Край: %s, через %d с." % [edge_name_ru(host._punitive_entry_edge), int(host.PUNITIVE_WARNING_TIME)])


static func get_punitive_search_goals(host) -> Array:
	var goals: Array = []
	if host._last_looted_village_pos != Vector2.ZERO:
		goals.append(host._last_looted_village_pos)
	for v: Variant in host.get_villages():
		if not is_instance_valid(v):
			continue
		if int(v.looted_cycles) > 0 and (v as Node2D).global_position.distance_to(host._last_looted_village_pos) > 40.0:
			goals.append((v as Node2D).global_position)
	var camp = host.camp
	if camp != null and is_instance_valid(camp) and ("active" in camp) and bool(camp.active):
		goals.append((camp as Node2D).global_position)
	if host.king != null and is_instance_valid(host.king):
		goals.append(host.king.global_position)
	if goals.is_empty() and host.king != null and is_instance_valid(host.king):
		goals.append(host.king.global_position)
	return goals


static func spawn_punitive_expedition(host) -> void:
	clear_punitive_marker(host)
	if host.map == null or host._punitive_entry_pos == Vector2.ZERO:
		host._punitive_cooldown = 5.0
		return
	var next_wave: int = host._punitive_wave + 1
	var squad = HumanSquadScript.new()
	squad.name = "PunitiveSquad_%d" % next_wave
	host.add_child(squad)
	squad.setup(host, host.map, host.king, next_wave, get_punitive_search_goals(host), host._punitive_entry_pos)
	host._punitive_squad = squad
	host._punitive_wave = next_wave
	host._punitive_warning_timer = 0.0
	host._punitive_entry_pos = Vector2.ZERO
	host._punitive_entry_edge = ""
	host._mark_hostile_cache_dirty()
	host.inc_stat("punitive_squad_called")
	host.record_world_event("punitive_squad_called", {
		"wave": next_wave, "units": squad.units.size(), "x": squad.global_position.x, "y": squad.global_position.y,
		"anger": host.human_anger, "leadership_level": int(squad.units[0].level) if not squad.units.is_empty() else 0,
	})
	host._show_note("Карательный отряд короля людей вошёл на карту! (волна %d)" % next_wave)


static func notify_punitive_squad_ended(host, squad: Node, result: String) -> void:
	if squad == null:
		return
	if host._hunter_squad != null and squad == host._hunter_squad:
		# р14: охотники за головами — малая награда/штраф злости.
		host._mark_hostile_cache_dirty()
		host._hunter_squad = null
		host._hunter_cooldown = host.HUNTER_COOLDOWN
		if result == "defeated":
			host.inc_stat("hunter_squad_defeated")
			host.add_gold(30)
			for g: Variant in host.get_goblins():
				if is_instance_valid(g) and g.has_method("gain_exp") and g.global_position.distance_to(squad.global_position) <= 520.0:
					g.gain_exp(15)
			host.add_human_anger(-10, "hunter_squad_defeated")
			host._show_note("Охотники за головами разбиты! +30 зол. в казну.")
		else:
			host.inc_stat("hunter_squad_withdrew")
			host.add_human_anger(-5, "hunter_squad_withdrew")
		host.record_world_event("hunter_squad_ended", {"result": result, "anger": host.human_anger})
		return
	if not is_instance_valid(squad):
		return
	host._mark_hostile_cache_dirty()
	var wave_n: int = int(squad.wave) if "wave" in squad else host._punitive_wave
	if result == "defeated":
		host.inc_stat("punitive_squad_defeated")
		host.add_gold(host.PUNITIVE_REWARD_GOLD)
		for g: Variant in host.get_goblins():
			if is_instance_valid(g) and g.has_method("gain_exp") and g.global_position.distance_to(squad.global_position) <= 520.0:
				g.gain_exp(host.PUNITIVE_XP_REWARD)
		host.add_human_anger(-50, "punitive_squad_defeated")
		host._show_note("Карательный отряд разбит! +%d зол. в казну, злость людей снижена." % host.PUNITIVE_REWARD_GOLD)
	else:
		host.inc_stat("punitive_squad_withdrew")
		host.add_human_anger(-25, "punitive_squad_withdrew")
		host._show_note("Карательный отряд ушёл ни с чем. Люди остывают.")
	host._punitive_cooldown = host.PUNITIVE_COOLDOWN
	# Ссылку не обнуляем: отряд ещё отступает и должен быть очищен миром или
	# уведомить через notify_punitive_squad_finished после фактического удаления.
	host.record_world_event("punitive_squad_ended", {"wave": wave_n, "result": result, "anger": host.human_anger, "cooldown": host.PUNITIVE_COOLDOWN})


static func notify_punitive_squad_finished(host, squad: Node) -> void:
	if host._punitive_squad == squad:
		host._punitive_squad = null
	if host._hunter_squad == squad:
		host._hunter_squad = null
	host._mark_hostile_cache_dirty()


static func punitive_status_text(host) -> String:
	if host._punitive_squad != null and is_instance_valid(host._punitive_squad):
		if host._punitive_squad.has_method("is_combat_active") and not bool(host._punitive_squad.is_combat_active()):
			return "отряд отступает"
		return "отряд на карте"
	if host._punitive_warning_timer > 0.0:
		return "подход через %d с (край: %s)" % [int(ceil(host._punitive_warning_timer)), edge_name_ru(host._punitive_entry_edge)]
	if host._punitive_cooldown > 0.0 and host.human_anger >= host.PUNITIVE_ANGER_THRESHOLD:
		return "люди остывают (%d с)" % int(ceil(host._punitive_cooldown))
	return "—"
