extends SceneTree

# Автономный бот для прогонов «Короля гоблинов» (headless).
# Управляет только тем, что доступно игроку: ставит цель носилкам, нанимает гоблинов,
# покупает улучшения, оживляет павших, ставит еду/барабан/кнут/награды/флаги/метки грабежа.
# Три модели поведения: aggressive, stealth, balanced.
#
# Запуск:
#   godot --headless --fixed-fps 60 --path . -s res://tests/bot_autoplay.gd -- \
#       --seed=101 --mode=balanced --sim-seconds=240
# Вывод: [BOT] ... и [SIM_JSON] {...} (совместим с дашбордом tools/sim_dashboard).

const Goblin = preload("res://scripts/goblin.gd")
const Stimulus = preload("res://scripts/stimulus.gd")
const Enemy = preload("res://scripts/enemy.gd")
const RunMetrics = preload("res://scripts/run_metrics.gd")

const MODES := ["aggressive", "stealth", "balanced"]
const TICK_INTERVAL := 0.25
const SAMPLE_INTERVAL := 1.0

var seed_val: int = 101
var mode: String = "balanced"
var sim_seconds: float = 240.0
var policy_tree: bool = false
var verbose: bool = false
var out_path: String = ""
var scenario: String = "bot_balanced"

var main: Node = null
var elapsed: float = 0.0
var active_seconds: float = 0.0
var requested_seconds: float = 0.0
var ended_reason: String = "time_limit"
var _samples: int = 0
var _sample_acc: float = 0.0
var _state_counts: Dictionary = {}
var _enemy_state_counts: Dictionary = {}
var _timeline: Array = []

# --- Планировщик маршрута ---
var _planner: AStarGrid2D = null
var _planner_sig: String = ""
var _map_w: int = 0
var _map_h: int = 0
var _tile_size: int = 32
var _finish_world: Vector2 = Vector2.ZERO
var _finish_cell: Vector2i = Vector2i.ZERO
var _route: Array = []
var _route_idx: int = 0
var _route_goal_cell: Vector2i = Vector2i(-1, -1)
var _force_replan: bool = true

# --- Состояние бота ---
var _goal_kind: String = "finish" # finish / lair
var _goal_lair: Node = null
var _goal_pos: Vector2 = Vector2.ZERO
var _goal_started_at: float = 0.0
var _balanced_lair: Node = null
var _balanced_lair_until: float = 0.0
var _balanced_lair_standoff: Vector2 = Vector2.ZERO
var _aggro_lair_standoff: Vector2 = Vector2.ZERO
var _skipped_lairs: Dictionary = {}
var _hold_until: float = 0.0
var _loot_pause_until: float = 0.0
var _loot_pause_cd: float = 0.0
var _last_rally_at: float = -999.0
var _bot_counters: Dictionary = {
	"bot_food": 0, "bot_drum": 0, "bot_whip": 0, "bot_gold_lure": 0,
	"bot_hire": 0, "bot_hire_warrior": 0, "bot_hire_archer": 0, "bot_hire_drummer": 0,
	"bot_hire_carrier": 0, "bot_hire_peon": 0, "bot_hire_gatherer": 0,
	"bot_revive": 0, "bot_upgrade": 0,
	"bot_bounty_enemy": 0, "bot_bounty_lair": 0, "bot_village_raid": 0,
	"bot_explore": 0, "bot_rally": 0, "bot_target_changes": 0, "bot_goal_changes": 0,
	"bot_loot_pauses": 0,
}

func _get_arg(name: String, default_val: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.split("=", true, 1)[1]
	var env := OS.get_environment(name.to_upper())
	if env != "":
		return env
	return default_val

func _init() -> void:
	seed_val = int(_get_arg("seed", "101"))
	mode = _get_arg("mode", "balanced").to_lower()
	if not MODES.has(mode):
		mode = "balanced"
	sim_seconds = float(_get_arg("sim-seconds", "240"))
	policy_tree = _get_arg("policy-tree", "0") in ["1", "true", "yes"]
	verbose = _get_arg("verbose", "0") in ["1", "true", "yes"]
	out_path = _get_arg("out", "")
	scenario = "bot_" + mode
	requested_seconds = sim_seconds
	seed(seed_val)
	print("[BOT] start mode=%s seed=%d seconds=%.1f policy_tree=%s" % [mode, seed_val, sim_seconds, str(policy_tree)])

	var packed = load("res://scenes/Main.tscn")
	if packed == null:
		push_error("Cannot load Main.tscn")
		quit(1)
		return
	main = packed.instantiate()
	main.start_seed = seed_val
	main.run_source = "sim"
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame
	main.policy_tree_enabled = policy_tree

	var fixed_fps: bool = _get_arg("fixed-fps", "0") not in ["0", "false", "no", ""]
	if not fixed_fps:
		for a in OS.get_cmdline_args():
			if a == "--fixed-fps" or a.begins_with("--fixed-fps="):
				fixed_fps = true
				break
	if fixed_fps:
		Engine.time_scale = 1.0
	else:
		var t0 := Time.get_ticks_usec()
		await process_frame
		await process_frame
		var real_frame_s := float(Time.get_ticks_usec() - t0) / 2.0 / 1000000.0
		if real_frame_s > 0.00001:
			Engine.time_scale = clampf((1.0 / 60.0) / real_frame_s, 1.0, 120.0)

	_setup_map_refs()
	_update_planner(main, true)
	if main.has_method("record_world_event"):
		main.record_world_event("sim_start", {"scenario": scenario, "seed": seed_val, "seconds": sim_seconds, "mode": mode, "bot": true})
		main.record_world_event("bot_mode", {"mode": mode, "seed": seed_val, "seconds": sim_seconds})

	var dt: float = 1.0 / 60.0
	var tick_acc: float = 0.0
	while elapsed < sim_seconds and int(main.phase) == 0:
		await process_frame
		if int(main.phase) != 0:
			break
		elapsed += dt
		active_seconds = elapsed
		tick_acc += dt
		_sample_acc += dt
		if _sample_acc >= SAMPLE_INTERVAL:
			_sample_acc -= SAMPLE_INTERVAL
			_sample(main)
		if tick_acc >= TICK_INTERVAL:
			tick_acc = 0.0
			_bot_tick(main)
	# финальный сэмпл, если игра завершилась между сэмплами
	if _samples == 0 or float(_timeline.back().get("t", 0.0)) < elapsed - 0.05:
		_sample(main)
	ended_reason = "won" if int(main.phase) == 1 else ("lost" if int(main.phase) == 2 else "time_limit")
	_print_report(main)
	quit(0)

func _setup_map_refs() -> void:
	var m = main.map
	_map_w = int(m.map_width)
	_map_h = int(m.map_height)
	_tile_size = int(m.tile_size)
	_finish_cell = m.finish_cell
	_finish_world = m.grid_to_world(_finish_cell) + Vector2(_tile_size * 0.5, _tile_size * 0.5)
	_goal_kind = "finish"
	_goal_lair = null
	_goal_pos = _finish_world

func _cell_world(cell: Vector2i) -> Vector2:
	return main.map.grid_to_world(cell) + Vector2(_tile_size * 0.5, _tile_size * 0.5)

func _world_cell(pos: Vector2) -> Vector2i:
	var c: Vector2i = main.map.world_to_grid(pos)
	if main.map.is_walkable(c):
		return c
	return main.map.find_nearest_walkable(c)

func _snap_pos(pos: Vector2) -> Vector2:
	var c: Vector2i = _world_cell(pos)
	if c == Vector2i(-1, -1):
		return main.king.global_position if main.king != null else pos
	return _cell_world(c)

func _alive_lairs(main_node: Node) -> Array:
	var out: Array = []
	for l: Variant in main_node.get_lairs():
		if is_instance_valid(l) and bool(l.alive):
			out.append(l)
	return out

func _alive_goblins(main_node: Node) -> Array:
	return main_node.get_goblins()

func _carrier_min_motivation(goblins: Array) -> float:
	var mn: float = 100.0
	var found: bool = false
	for g: Variant in goblins:
		if is_instance_valid(g) and int(g.state) == int(Goblin.State.CARRYING):
			found = true
			mn = minf(mn, float(g.carry_motivation))
	return mn if found else 100.0

func _avg_motivation(goblins: Array) -> float:
	if goblins.is_empty():
		return 0.0
	var total: float = 0.0
	for g: Variant in goblins:
		if is_instance_valid(g):
			total += float(g.carry_motivation)
	return total / float(maxi(1, goblins.size()))

func _low_motivation_goblin(goblins: Array, max_mot: float) -> Node:
	var best: Node = null
	var worst: float = max_mot
	for g: Variant in goblins:
		if is_instance_valid(g):
			var v: float = float(g.carry_motivation)
			if int(g.state) == int(Goblin.State.CARRYING):
				v -= 5.0
			if v < worst:
				worst = v
				best = g
	return best

func _count_active(main_node: Node, type: int) -> int:
	if main_node.has_method("_count_active_stimuli"):
		return int(main_node._count_active_stimuli(type))
	return 0

# =====================================================================
# Планировщик маршрута (AStarGrid2D с весами опасности)
# =====================================================================

func _planner_signature(main_node: Node) -> String:
	if mode == "aggressive":
		return "aggressive"
	var ids: Array = []
	for l: Variant in main_node.get_lairs():
		if is_instance_valid(l) and bool(l.alive):
			ids.append(str(int(l.lair_id)))
	ids.sort()
	return "%s|%s" % [mode, ",".join(ids)]

func _lair_avoid_radius(lair: Node) -> float:
	var rr: float = float(lair.roam_radius) if "roam_radius" in lair else 600.0
	if mode == "stealth":
		return clampf(rr * 0.62, 320.0, 470.0)
	return clampf(rr * 0.45, 240.0, 360.0)

func _update_planner(main_node: Node, force: bool = false) -> void:
	var sig: String = _planner_signature(main_node)
	if not force and sig == _planner_sig and _planner != null:
		return
	_planner_sig = sig
	_force_replan = true
	if _planner == null:
		_planner = AStarGrid2D.new()
		_planner.region = Rect2i(0, 0, _map_w, _map_h)
		_planner.cell_size = Vector2(float(_tile_size), float(_tile_size))
		_planner.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_planner.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_planner.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_planner.update()
		for y in range(_map_h):
			for x in range(_map_w):
				var c := Vector2i(x, y)
				if not main_node.map.is_walkable(c):
					_planner.set_point_solid(c, true)
	if mode == "aggressive":
		_planner.update()
		return
	var lairs: Array = []
	for l: Variant in main_node.get_lairs():
		if is_instance_valid(l) and bool(l.alive):
			lairs.append({"pos": (l as Node2D).global_position, "r": _lair_avoid_radius(l)})
	var villages: Array = []
	if mode == "stealth":
		for v: Variant in main_node.get_villages():
			if is_instance_valid(v) and v is Node2D and int(v.state) < 5:
				villages.append((v as Node2D).global_position)
	for y in range(_map_h):
		for x in range(_map_w):
			var c2 := Vector2i(x, y)
			if not main_node.map.is_walkable(c2):
				continue
			var wpos: Vector2 = main_node.map.grid_to_world(c2) + Vector2(_tile_size * 0.5, _tile_size * 0.5)
			var w: float = 1.0
			for ld: Dictionary in lairs:
				var d: float = wpos.distance_to(ld["pos"])
				var av: float = float(ld["r"])
				if mode == "stealth":
					if d < av:
						w += 18.0 + 8.0 * (1.0 - d / maxf(av, 1.0))
					elif d < av + 200.0:
						w += 3.0 * (1.0 - (d - av) / 200.0)
				else:
					if d < av * 0.85:
						w += 1.2
			if mode == "stealth":
				for vp: Vector2 in villages:
					if wpos.distance_to(vp) < 280.0:
						w += 3.0
			if w > 1.0:
				_planner.set_point_weight_scale(c2, w)
	_planner.update()

func _compute_route(main_node: Node, kpos: Vector2, goal_cell: Vector2i) -> void:
	_route = []
	_route_goal_cell = goal_cell
	_route_idx = 0
	if _planner == null:
		return
	var start_cell: Vector2i = _world_cell(kpos)
	if start_cell == Vector2i(-1, -1):
		return
	var gcell: Vector2i = goal_cell
	if not main_node.map.is_walkable(gcell):
		gcell = main_node.map.find_nearest_walkable(gcell)
		if gcell == Vector2i(-1, -1):
			return
	var cells: Array = _planner.get_id_path(start_cell, gcell)
	if cells.is_empty():
		_route = [gcell]
	else:
		for c: Variant in cells:
			_route.append(c)
	if mode == "aggressive":
		_route_idx = maxi(0, _route.size() - 1)
	else:
		_route_idx = 0

func _set_king_target(main_node: Node, pos: Vector2) -> bool:
	main_node._set_target_at(pos)
	var ok: bool = main_node.king != null and bool(main_node.king.has_target)
	if ok:
		_bot_counters["bot_target_changes"] = int(_bot_counters.get("bot_target_changes", 0)) + 1
	return ok

# =====================================================================
# Такт бота: цель, движение, поддержка
# =====================================================================

func _bot_tick(main_node: Node) -> void:
	if main_node == null or not is_instance_valid(main_node):
		return
	var king = main_node.king
	if king == null or not is_instance_valid(king):
		return
	if not main_node.is_sim_active():
		return
	_update_goal(main_node)
	_update_movement(main_node)
	_support(main_node)

func _standoff_point(main_node: Node, lair: Node, kpos: Vector2, dist: float) -> Vector2:
	var dir: Vector2 = kpos - lair.global_position
	if dir.length() < 1.0:
		dir = Vector2(1, 0)
	return _snap_pos(lair.global_position + dir.normalized() * dist)

func _set_goal(main_node: Node, kind: String, pos: Vector2, lair: Node = null) -> void:
	if kind != _goal_kind or lair != _goal_lair or _goal_pos.distance_to(pos) > 4.0:
		_bot_counters["bot_goal_changes"] = int(_bot_counters.get("bot_goal_changes", 0)) + 1
		_force_replan = true
	_goal_kind = kind
	_goal_lair = lair
	_goal_pos = pos

func _update_goal(main_node: Node) -> void:
	_update_planner(main_node)
	var king = main_node.king
	var kpos: Vector2 = king.global_position
	var lairs: Array = _alive_lairs(main_node)
	if mode == "stealth":
		_set_goal(main_node, "finish", _finish_world)
		return
	if mode == "aggressive":
		_choose_aggressive_goal(main_node, kpos, lairs)
		return
	_choose_balanced_goal(main_node, kpos, lairs)

func _has_loot_gold_near(main_node: Node, pos: Vector2, radius: float) -> bool:
	for s: Variant in main_node.stimuli:
		if not is_instance_valid(s) or ("taken" in s and bool(s.taken)):
			continue
		if "stimulus_type" in s and int(s.stimulus_type) == int(Stimulus.StimulusType.GOLD):
			if ("is_lure" in s and bool(s.is_lure)) or not ("is_loot" in s and bool(s.is_loot)):
				continue
			if pos.distance_to((s as Node2D).global_position) <= radius:
				return true
	return false

func _begin_collect(main_node: Node, lair: Node) -> void:
	# После разрушения логова повисаем рядом: гоблинам нужно время подобрать клад/добычу.
	_goal_kind = "collect"
	_goal_lair = null
	_goal_pos = main_node.king.global_position
	_hold_until = elapsed + 7.0
	_goal_started_at = elapsed
	_force_replan = true
	if main_node.king.has_target:
		main_node.king.clear_target()

func _hold_collect_active(main_node: Node) -> bool:
	if _goal_kind != "collect":
		return false
	if elapsed < _hold_until and _has_loot_gold_near(main_node, main_node.king.global_position, 520.0):
		return true
	_goal_kind = "finish"
	_goal_lair = null
	return false

func _choose_aggressive_goal(main_node: Node, kpos: Vector2, lairs: Array) -> void:
	var goblins: Array = _alive_goblins(main_node)
	if _hold_collect_active(main_node):
		return
	var finish_push: bool = elapsed >= sim_seconds * 0.58 or goblins.size() < 4
	# текущая цель-логово
	if _goal_kind == "lair" and _goal_lair != null and is_instance_valid(_goal_lair):
		if not bool(_goal_lair.alive):
			if finish_push:
				_set_goal(main_node, "finish", _finish_world)
			else:
				_begin_collect(main_node, _goal_lair)
			return
		if finish_push or elapsed - _goal_started_at > 42.0:
			_skipped_lairs[int(_goal_lair.lair_id)] = true
			_set_goal(main_node, "finish", _finish_world)
			return
		_goal_pos = _aggro_lair_standoff
		return
	if finish_push:
		_set_goal(main_node, "finish", _finish_world)
		return
	var best: Node = null
	var best_d: float = 1e12
	for l: Variant in lairs:
		if _skipped_lairs.has(int(l.lair_id)):
			continue
		var d: float = kpos.distance_to((l as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = l
	if best == null:
		_set_goal(main_node, "finish", _finish_world)
		return
	_goal_started_at = elapsed
	_aggro_lair_standoff = _standoff_point(main_node, best, kpos, 230.0)
	_set_goal(main_node, "lair", _aggro_lair_standoff, best)

func _choose_balanced_goal(main_node: Node, kpos: Vector2, lairs: Array) -> void:
	var goblins: Array = _alive_goblins(main_node)
	if _hold_collect_active(main_node):
		return
	# активный Detour к логову
	if _balanced_lair != null and is_instance_valid(_balanced_lair):
		if not bool(_balanced_lair.alive):
			_begin_collect(main_node, _balanced_lair)
			_balanced_lair = null
			return
		if elapsed < _balanced_lair_until and elapsed < sim_seconds * 0.58 and goblins.size() >= 7:
			_set_goal(main_node, "lair", _balanced_lair_standoff, _balanced_lair)
			return
		if elapsed >= _balanced_lair_until and bool(_balanced_lair.alive):
			_skipped_lairs[int(_balanced_lair.lair_id)] = true
		_balanced_lair = null
	if elapsed < sim_seconds * 0.58 and goblins.size() >= 10 and int(main_node.gold) >= 14:
		var best: Node = null
		var best_d: float = 1e12
		var k_finish_d: float = kpos.distance_to(_finish_world)
		for l: Variant in lairs:
			if _skipped_lairs.has(int(l.lair_id)):
				continue
			var ld: float = kpos.distance_to((l as Node2D).global_position)
			if ld > 760.0 or ld < 120.0:
				continue
			# логово не должно уводить далеко назад от финиша
			if (l as Node2D).global_position.distance_to(_finish_world) > k_finish_d + 140.0:
				continue
			if ld < best_d:
				best_d = ld
				best = l
		if best != null:
			# логово уже с наградой игрока — тоже подходит
			_balanced_lair = best
			_balanced_lair_until = elapsed + 22.0
			_balanced_lair_standoff = _standoff_point(main_node, best, kpos, 220.0)
			_set_goal(main_node, "lair", _balanced_lair_standoff, best)
			return
	_balanced_lair = null
	_set_goal(main_node, "finish", _finish_world)

func _lair_chord_safe(pos_a: Vector2, pos_b: Vector2, lairs: Array) -> bool:
	for i in range(1, 9):
		var t: float = float(i) / 8.0
		var p: Vector2 = pos_a.lerp(pos_b, t)
		for l: Variant in lairs:
			if not is_instance_valid(l) or not bool(l.alive):
				continue
			if _goal_kind == "lair" and l == _goal_lair:
				continue
			var r: float = _lair_avoid_radius(l) * 0.80
			if p.distance_to((l as Node2D).global_position) < r:
				return false
		if mode == "stealth":
			for v: Variant in main.get_villages():
				if is_instance_valid(v) and v is Node2D and int(v.state) < 5:
					if p.distance_to((v as Node2D).global_position) < 230.0:
						return false
	return true

func _pick_stealth_waypoint(main_node: Node, kpos: Vector2, start_idx: int) -> int:
	if _route.is_empty():
		return 0
	var size: int = _route.size()
	var start: int = clampi(start_idx, 0, size - 1)
	var horizon: int = 16 if mode == "stealth" else 20
	var max_i: int = mini(size - 1, start + horizon)
	var lairs: Array = _alive_lairs(main_node)
	for cand in range(max_i, start - 1, -1):
		var c: Vector2i = _route[cand]
		var w: Vector2 = _cell_world(c)
		if _lair_chord_safe(kpos, w, lairs):
			return cand
	return start

func _enemy_within(main_node: Node, pos: Vector2, radius: float) -> bool:
	for e: Variant in main_node.get_enemies():
		if not is_instance_valid(e) or ("alive" in e and not bool(e.alive)):
			continue
		if pos.distance_to((e as Node2D).global_position) <= radius:
			return true
	return false

func _update_movement(main_node: Node) -> void:
	var king = main_node.king
	var kpos: Vector2 = king.global_position
	if _goal_kind == "collect":
		return
	# Короткая пауза ради подбора золота, выпавшего с врагов/сундуков рядом с королём.
	if _loot_pause_until > 0.0:
		var loot_r: float = 260.0 if mode == "stealth" else 320.0
		if elapsed < _loot_pause_until and _has_loot_gold_near(main_node, kpos, loot_r) and not _enemy_within(main_node, kpos, 340.0):
			return
		_loot_pause_until = 0.0
		_loot_pause_cd = elapsed + 4.0
	var allow_loot_pause: bool = not (mode == "aggressive" and elapsed >= sim_seconds * 0.58)
	if allow_loot_pause and elapsed >= _loot_pause_cd and _goal_kind in ["finish", "lair"]:
		var loot_r2: float = 240.0 if mode == "stealth" else 300.0
		var safe_enemy_r: float = 420.0 if mode == "stealth" else (560.0 if mode == "aggressive" else 460.0)
		if _has_loot_gold_near(main_node, kpos, loot_r2) and not _enemy_within(main_node, kpos, safe_enemy_r):
			_loot_pause_until = elapsed + 3.5
			_bot_counters["bot_loot_pauses"] = int(_bot_counters.get("bot_loot_pauses", 0)) + 1
			if bool(king.has_target):
				king.clear_target()
			return
	var goal_cell: Vector2i = _world_cell(_goal_pos)
	if goal_cell == Vector2i(-1, -1):
		goal_cell = _finish_cell
	if _force_replan or _route.is_empty() or goal_cell != _route_goal_cell:
		_compute_route(main_node, kpos, goal_cell)
		_force_replan = false
	if _route.is_empty():
		if not bool(king.has_target) and kpos.distance_to(_goal_pos) > 32.0:
			_set_king_target(main_node, _goal_pos)
		return
	if mode != "aggressive":
		if bool(king.has_target):
			return
		var next_start: int = mini(_route_idx + 1, _route.size() - 1)
		var wp_idx: int = _pick_stealth_waypoint(main_node, kpos, next_start)
		if wp_idx < _route_idx:
			wp_idx = _route_idx
		_route_idx = wp_idx
		var wp_world: Vector2 = _cell_world(_route[_route_idx])
		if kpos.distance_to(wp_world) <= 44.0 and _route_idx >= _route.size() - 1:
			if kpos.distance_to(_finish_world) > 24.0 and _goal_kind == "finish":
				_set_king_target(main_node, _finish_world)
			return
		if not _set_king_target(main_node, wp_world):
			if _route_idx < _route.size() - 1:
				_route_idx = mini(_route_idx + 1, _route.size() - 1)
			else:
				_force_replan = true
		return
	# aggressive: один прямой поход к цели без промежуточных остановок
	if not bool(king.has_target):
		var goal_world: Vector2 = _cell_world(_route[_route.size() - 1])
		if kpos.distance_to(goal_world) > 40.0:
			if not _set_king_target(main_node, goal_world):
				_force_replan = true

# =====================================================================
# Поддержка: еда, барабан, кнут, найм, улучшения, награды
# =====================================================================

func _support(main_node: Node) -> void:
	var king = main_node.king
	var goblins: Array = _alive_goblins(main_node)
	var kpos: Vector2 = king.global_position
	var gold: int = int(main_node.gold)
	var carrier_min: float = _carrier_min_motivation(goblins)
	var avg_mot: float = _avg_motivation(goblins)
	var attached: int = int(king.attached_carriers)
	var needed: int = int(king.carriers_needed)
	var low_gob: Node = _low_motivation_goblin(goblins, 55.0)
	var low_count: int = 0
	for g: Variant in goblins:
		if is_instance_valid(g) and float(g.carry_motivation) < 50.0:
			low_count += 1
	var moving: bool = bool(king.has_target) and bool(king.can_move())
	var need_food: bool = (low_count > 0 and elapsed > 2.0) or (attached > 0 and carrier_min < 55.0) or avg_mot < 35.0
	var need_drum: bool = (moving and carrier_min < 90.0) or (not moving and low_count >= 2 and avg_mot < 75.0 and elapsed > 1.0)
	var need_whip: bool = attached > 0 and carrier_min < 30.0 and low_count >= 1

	# --- 1) Еда / барабан / кнут ---
	var cd_food: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.FOOD, 0.0))
	var active_food: int = _count_active(main_node, Stimulus.StimulusType.FOOD)
	if need_food and cd_food <= 0.0 and active_food < 2 and gold >= 4:
		var fpos: Vector2 = kpos
		if low_gob != null and is_instance_valid(low_gob) and kpos.distance_to(low_gob.global_position) < 520.0:
			fpos = low_gob.global_position
		elif attached > 0:
			var handles: Array = king.get_handle_world_positions()
			if not handles.is_empty():
				fpos = handles[0]
		var before: int = gold
		main_node._place_stimulus_at(fpos, Stimulus.StimulusType.FOOD)
		if int(main_node.gold) < before:
			_bot_counters["bot_food"] = int(_bot_counters.get("bot_food", 0)) + 1
			gold = int(main_node.gold)
		cd_food = float(main_node.stim_cd_left.get(Stimulus.StimulusType.FOOD, 0.0))
		active_food = _count_active(main_node, Stimulus.StimulusType.FOOD)

	var cd_drum: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.DRUM, 0.0))
	var active_drum: int = _count_active(main_node, Stimulus.StimulusType.DRUM)
	var drum_gold_min: int = 6 if carrier_min < 60.0 else 10
	if need_drum and cd_drum <= 0.0 and active_drum < 2 and gold >= drum_gold_min:
		var dpos: Vector2 = kpos
		if moving:
			var tpos: Vector2 = king.target_position
			var dir: Vector2 = tpos - kpos
			if dir.length() > 80.0:
				dpos = kpos + dir.normalized() * clampf(dir.length() * 0.35, 80.0, 180.0)
		dpos = _snap_pos(dpos)
		var before2: int = gold
		main_node._place_stimulus_at(dpos, Stimulus.StimulusType.DRUM)
		if int(main_node.gold) < before2:
			_bot_counters["bot_drum"] = int(_bot_counters.get("bot_drum", 0)) + 1
			gold = int(main_node.gold)
		active_drum = _count_active(main_node, Stimulus.StimulusType.DRUM)

	var cd_whip: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.WHIP, 0.0))
	var active_whip: int = _count_active(main_node, Stimulus.StimulusType.WHIP)
	if need_whip and cd_whip <= 0.0 and active_whip < 1 and gold >= 8:
		var before3: int = gold
		main_node._place_stimulus_at(kpos, Stimulus.StimulusType.WHIP)
		if int(main_node.gold) < before3:
			_bot_counters["bot_whip"] = int(_bot_counters.get("bot_whip", 0)) + 1
			gold = int(main_node.gold)

	# --- 2) Критичная награда за логово (агрессия/баланс) ---
	var obj_lair: Node = null
	if _goal_kind == "lair" and _goal_lair != null and is_instance_valid(_goal_lair) and bool(_goal_lair.alive):
		obj_lair = _goal_lair
	if obj_lair != null and not _has_bounty_on_lair(main_node, obj_lair):
		var cd_b: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.BOUNTY, 0.0))
		if cd_b <= 0.0 and _count_active(main_node, Stimulus.StimulusType.BOUNTY) < 4 and gold >= 8:
			var reserve: int = 4 if need_food else 0
			if gold >= 8 + reserve:
				var before4: int = gold
				main_node._place_attack_bounty_at(obj_lair.global_position)
				if before4 - int(main_node.gold) >= 8:
					_bot_counters["bot_bounty_lair"] = int(_bot_counters.get("bot_bounty_lair", 0)) + 1
				gold = int(main_node.gold)

	# --- 3) Оживление ---
	_revive_if_needed(main_node, gold)

	# --- 4) Найм ---
	_hire_if_needed(main_node, gold)

	# --- 5) Улучшения ---
	_buy_upgrade_if_needed(main_node, gold)

	# --- 6) Награды за врагов / разведка / грабёж ---
	_mode_extras(main_node, gold, goblins, kpos, moving, carrier_min, attached, needed)

	# --- 7) Ускорение рывком под атакой ---
	if bool(king.under_attack_timer > 0.0) and attached >= needed and moving and avg_mot > 55.0 \
			and elapsed - _last_rally_at >= 8.0 and kpos.distance_to(_goal_pos) > 140.0:
		_last_rally_at = elapsed
		main_node._king_rally_boost()
		_bot_counters["bot_rally"] = int(_bot_counters.get("bot_rally", 0)) + 1

func _has_bounty_on_enemy(main_node: Node, enemy: Node) -> bool:
	for s: Variant in main_node.stimuli:
		if not is_instance_valid(s) or ("taken" in s and bool(s.taken)):
			continue
		if "stimulus_type" in s and int(s.stimulus_type) == int(Stimulus.StimulusType.BOUNTY) \
				and ("target_enemy" in s) and s.target_enemy == enemy:
			return true
	return false

func _has_bounty_on_lair(main_node: Node, lair: Node) -> bool:
	for s: Variant in main_node.stimuli:
		if not is_instance_valid(s) or ("taken" in s and bool(s.taken)):
			continue
		if "stimulus_type" in s and int(s.stimulus_type) == int(Stimulus.StimulusType.BOUNTY) \
				and ("target_lair" in s) and int(s.target_lair) == int(lair.lair_id):
			return true
	return false

func _nearest_enemy(main_node: Node, pos: Vector2, max_dist: float) -> Node:
	var best: Node = null
	var best_d: float = max_dist
	for e: Variant in main_node.get_enemies():
		if not is_instance_valid(e) or ("alive" in e and not bool(e.alive)):
			continue
		var d: float = pos.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

func _revive_if_needed(main_node: Node, gold: int) -> void:
	if main_node.fallen_goblins.is_empty():
		return
	var target_cap: int = 20 if mode != "stealth" else 12
	if _alive_goblins(main_node).size() >= target_cap:
		return
	# выбираем самого сильного/дешёвого из доступных с запасом на еду
	var idx: int = -1
	var best_level: int = -1
	var reserve: int = 4
	for i in range(main_node.fallen_goblins.size()):
		var snap: Dictionary = main_node.fallen_goblins[i]
		var cost: int = int(main_node.revive_cost_for(snap))
		if gold < cost + reserve:
			continue
		var lvl: int = int(snap.get("level", 1))
		if lvl > best_level:
			best_level = lvl
			idx = i
	if idx < 0:
		return
	if mode == "stealth" and gold < 20:
		return
	if bool(main_node.revive_goblin(idx)):
		_bot_counters["bot_revive"] = int(_bot_counters.get("bot_revive", 0)) + 1
		gold = int(main_node.gold)

func _type_counts(goblins: Array) -> Dictionary:
	var c: Dictionary = {}
	for g: Variant in goblins:
		if is_instance_valid(g):
			var t: int = int(g.goblin_type)
			c[t] = int(c.get(t, 0)) + 1
	return c

func _pick_hire_type(main_node: Node, goblins: Array, gold: int, reserve: int) -> int:
	var c: Dictionary = _type_counts(goblins)
	var size: int = goblins.size()
	var cost_w: int = int(main_node.goblin_spawn_costs.get(Goblin.GoblinType.WARRIOR, 12))
	var cost_a: int = int(main_node.goblin_spawn_costs.get(Goblin.GoblinType.ARCHER, 14))
	var cost_d: int = int(main_node.goblin_spawn_costs.get(Goblin.GoblinType.DRUMMER, 10))
	var cost_p: int = int(main_node.goblin_spawn_costs.get(Goblin.GoblinType.PEON, 6))
	var cost_c: int = int(main_node.goblin_spawn_costs.get(Goblin.GoblinType.CARRIER, 8))
	var cost_g: int = int(main_node.goblin_spawn_costs.get(Goblin.GoblinType.GATHERER, 7))
	var drummers: int = int(c.get(int(Goblin.GoblinType.DRUMMER), 0))
	var warriors: int = int(c.get(int(Goblin.GoblinType.WARRIOR), 0))
	var archers: int = int(c.get(int(Goblin.GoblinType.ARCHER), 0))
	var carriers: int = int(c.get(int(Goblin.GoblinType.CARRIER), 0))
	var peons: int = int(c.get(int(Goblin.GoblinType.PEON), 0))
	if mode == "stealth":
		var order: Array[int] = []
		if drummers == 0 and size >= 9:
			order.append(int(Goblin.GoblinType.DRUMMER))
		if carriers < 2 and size >= 9:
			order.append(int(Goblin.GoblinType.CARRIER))
		if peons < 2:
			order.append(int(Goblin.GoblinType.PEON))
		order.append(int(Goblin.GoblinType.CARRIER))
		order.append(int(Goblin.GoblinType.PEON))
		for t: int in order:
			var cost: int = int(main_node.goblin_spawn_costs.get(t, 99))
			if gold >= cost + reserve:
				return t
		return -1
	if mode == "aggressive":
		if warriors < 1 and gold >= cost_w + reserve:
			return int(Goblin.GoblinType.WARRIOR)
		if drummers < 1 and size >= 8 and gold >= cost_d + reserve:
			return int(Goblin.GoblinType.DRUMMER)
		if drummers < 2 and size >= 14 and gold >= cost_d + reserve and (warriors + archers) >= 6:
			return int(Goblin.GoblinType.DRUMMER)
		if warriors < 4 and gold >= cost_w + reserve:
			return int(Goblin.GoblinType.WARRIOR)
		if archers < 3 and gold >= cost_a + reserve and warriors >= 2:
			return int(Goblin.GoblinType.ARCHER)
		# после базы — балансируем воинов и лучников
		var order2: Array[int] = []
		if warriors <= archers:
			order2 = [int(Goblin.GoblinType.WARRIOR), int(Goblin.GoblinType.ARCHER), int(Goblin.GoblinType.PEON)]
		else:
			order2 = [int(Goblin.GoblinType.ARCHER), int(Goblin.GoblinType.WARRIOR), int(Goblin.GoblinType.PEON)]
		for t2: int in order2:
			if gold >= int(main_node.goblin_spawn_costs.get(t2, 99)) + reserve:
				return t2
		return -1
	# balanced
	if warriors < 1 and gold >= cost_w + reserve:
		return int(Goblin.GoblinType.WARRIOR)
	if drummers < 1 and size >= 9 and gold >= cost_d + reserve:
		return int(Goblin.GoblinType.DRUMMER)
	if drummers < 2 and size >= 14 and gold >= cost_d + reserve and (warriors + archers) >= 5:
		return int(Goblin.GoblinType.DRUMMER)
	if warriors < 3 and gold >= cost_w + reserve:
		return int(Goblin.GoblinType.WARRIOR)
	if archers < 2 and gold >= cost_a + reserve and warriors >= 2:
		return int(Goblin.GoblinType.ARCHER)
	if peons < 1 and gold >= cost_p + reserve:
		return int(Goblin.GoblinType.PEON)
	var order3: Array[int] = []
	if warriors <= archers:
		order3 = [int(Goblin.GoblinType.WARRIOR), int(Goblin.GoblinType.ARCHER)]
	else:
		order3 = [int(Goblin.GoblinType.ARCHER), int(Goblin.GoblinType.WARRIOR)]
	for t3: int in order3:
		if gold >= int(main_node.goblin_spawn_costs.get(t3, 99)) + reserve:
			return t3
	return -1

func _hire_if_needed(main_node: Node, gold: int) -> void:
	var goblins: Array = _alive_goblins(main_node)
	var max_n: int = 20 if mode == "aggressive" else (16 if mode == "balanced" else 12)
	if goblins.size() >= max_n:
		return
	var reserve: int = 10 if mode == "aggressive" else (14 if mode == "balanced" else 24)
	var t: int = _pick_hire_type(main_node, goblins, gold, reserve)
	if t < 0:
		return
	var king = main_node.king
	var kpos: Vector2 = king.global_position
	var pos: Vector2 = _snap_pos(kpos + Vector2(randf_range(-24, 24), randf_range(-24, 24)))
	if bool(main_node._try_spawn_goblin_paid(t, pos)):
		_bot_counters["bot_hire"] = int(_bot_counters.get("bot_hire", 0)) + 1
		if t == int(Goblin.GoblinType.WARRIOR):
			_bot_counters["bot_hire_warrior"] = int(_bot_counters.get("bot_hire_warrior", 0)) + 1
		elif t == int(Goblin.GoblinType.ARCHER):
			_bot_counters["bot_hire_archer"] = int(_bot_counters.get("bot_hire_archer", 0)) + 1
		elif t == int(Goblin.GoblinType.DRUMMER):
			_bot_counters["bot_hire_drummer"] = int(_bot_counters.get("bot_hire_drummer", 0)) + 1
		elif t == int(Goblin.GoblinType.CARRIER):
			_bot_counters["bot_hire_carrier"] = int(_bot_counters.get("bot_hire_carrier", 0)) + 1
		elif t == int(Goblin.GoblinType.PEON):
			_bot_counters["bot_hire_peon"] = int(_bot_counters.get("bot_hire_peon", 0)) + 1
		elif t == int(Goblin.GoblinType.GATHERER):
			_bot_counters["bot_hire_gatherer"] = int(_bot_counters.get("bot_hire_gatherer", 0)) + 1

func _buy_upgrade_if_needed(main_node: Node, _gold: int) -> void:
	var order: Array[String] = []
	if mode == "stealth":
		order = ["royal_coin_purse", "hearty_stew_pot", "padded_litter", "reinforced_straps", "war_drum_skin", "royal_banner"]
	else:
		order = ["padded_litter", "royal_coin_purse", "hearty_stew_pot", "reinforced_straps", "war_drum_skin", "royal_banner"]
	var reserve: int = 8 if mode == "aggressive" else 12
	for id: String in order:
		if not bool(main_node._can_buy_king_upgrade(id)):
			continue
		var cost: int = int(main_node.king_upgrades[id]["cost"])
		if int(main_node.gold) < cost + reserve:
			return
		main_node._buy_king_upgrade(id)
		_bot_counters["bot_upgrade"] = int(_bot_counters.get("bot_upgrade", 0)) + 1
		return

func _mode_extras(main_node: Node, gold: int, goblins: Array, kpos: Vector2, moving: bool, carrier_min: float, attached: int, needed: int) -> void:
	var cd_b: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.BOUNTY, 0.0))
	var active_b: int = _count_active(main_node, Stimulus.StimulusType.BOUNTY)
	# --- награда за врага ---
	var enemy_target: Node = null
	if mode == "aggressive":
		enemy_target = _nearest_enemy(main_node, kpos, 480.0)
		if enemy_target != null and gold >= 8 + 10 and cd_b <= 0.0 and active_b < 4 and not _has_bounty_on_enemy(main_node, enemy_target):
			var before: int = gold
			main_node._place_attack_bounty_at(enemy_target.global_position)
			if before - int(main_node.gold) >= 8:
				_bot_counters["bot_bounty_enemy"] = int(_bot_counters.get("bot_bounty_enemy", 0)) + 1
			gold = int(main_node.gold)
	elif mode == "balanced":
		var under: bool = bool(main_node.king.under_attack_timer > 0.0)
		enemy_target = _nearest_enemy(main_node, kpos, 260.0 if under else 360.0)
		var need_gold: int = 18 if under else 30
		if goblins.size() < 11 and not under:
			enemy_target = null
		if enemy_target != null and gold >= need_gold and cd_b <= 0.0 and active_b < 4 and not _has_bounty_on_enemy(main_node, enemy_target):
			var before2: int = gold
			main_node._place_attack_bounty_at(enemy_target.global_position)
			if before2 - int(main_node.gold) >= 8:
				_bot_counters["bot_bounty_enemy"] = int(_bot_counters.get("bot_bounty_enemy", 0)) + 1
			gold = int(main_node.gold)
	else:
		if bool(main_node.king.under_attack_timer > 0.0):
			enemy_target = _nearest_enemy(main_node, kpos, 240.0)
			if enemy_target != null and gold >= 16 and cd_b <= 0.0 and active_b < 2 and not _has_bounty_on_enemy(main_node, enemy_target):
				var before3: int = gold
				main_node._place_attack_bounty_at(enemy_target.global_position)
				if before3 - int(main_node.gold) >= 8:
					_bot_counters["bot_bounty_enemy"] = int(_bot_counters.get("bot_bounty_enemy", 0)) + 1
				gold = int(main_node.gold)

	# --- флаги разведки (прокачка/золото гоблинам) ---
	var explore_limit: int = 2 if mode == "aggressive" else (1 if mode == "balanced" else 0)
	if explore_limit > 0:
		var cd_e: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.EXPLORE, 0.0))
		var active_e: int = _count_active(main_node, Stimulus.StimulusType.EXPLORE)
		var need_gold_e: int = 20 if mode == "aggressive" else 30
		if gold >= need_gold_e and cd_e <= 0.0 and active_e < explore_limit:
			var ahead: Vector2 = kpos
			if bool(main_node.king.has_target):
				var to_t: Vector2 = main_node.king.target_position - kpos
				if to_t.length() > 40.0:
					ahead = kpos + to_t.normalized() * minf(220.0, to_t.length())
			ahead = _snap_pos(ahead)
			var before_e: int = gold
			main_node._place_explore_reward_at(ahead)
			if before_e - int(main_node.gold) >= 5:
				_bot_counters["bot_explore"] = int(_bot_counters.get("bot_explore", 0)) + 1
			gold = int(main_node.gold)

	# --- оппортунистический грабёж деревни (только агрессия) ---
	if mode == "aggressive" and elapsed < sim_seconds * 0.65 and goblins.size() >= 10 and gold >= 12 and int(main_node.human_anger) <= 75:
		var raid_active: bool = false
		for s: Variant in main_node.stimuli:
			if is_instance_valid(s) and not ("taken" in s and bool(s.taken)) \
					and "stimulus_type" in s and int(s.stimulus_type) == int(Stimulus.StimulusType.VILLAGE_RAID):
				raid_active = true
				break
		if not raid_active:
			for v: Variant in main_node.get_villages():
				if not is_instance_valid(v) or not (v is Node2D):
					continue
				if "state" in v and int(v.state) >= 5:
					continue
				if kpos.distance_to((v as Node2D).global_position) <= 450.0:
					var before_r: int = gold
					main_node._place_village_raid_marker(v)
					if int(main_node.gold) < before_r:
						_bot_counters["bot_village_raid"] = int(_bot_counters.get("bot_village_raid", 0)) + 1
					break

# =====================================================================
# Сэмплирование и отчёт
# =====================================================================

func _sample(main_node: Node) -> void:
	_samples += 1
	var goblins: Array = main_node.get_goblins() if main_node.has_method("get_goblins") else []
	var g_states: Dictionary = {}
	for g: Variant in goblins:
		if not is_instance_valid(g):
			continue
		var st_name: String = str(g.state) if "state" in g else "?"
		_state_counts[st_name] = int(_state_counts.get(st_name, 0)) + 1
		g_states[st_name] = int(g_states.get(st_name, 0)) + 1
	var enemies: Array = main_node.get_enemies() if main_node.has_method("get_enemies") else []
	var e_states: Dictionary = {}
	for e: Variant in enemies:
		if not is_instance_valid(e):
			continue
		var es: String = str(e.state) if "state" in e else "?"
		_enemy_state_counts[es] = int(_enemy_state_counts.get(es, 0)) + 1
		e_states[es] = int(e_states.get(es, 0)) + 1
	_timeline.append({"t": snappedf(elapsed, 0.1), "g": g_states, "e": e_states, "g_alive": goblins.size(), "e_alive": enemies.size()})

func _print_report(main_node: Node) -> void:
	var goblins_alive: int = main_node.get_goblins().size()
	var enemies_alive: int = main_node.get_enemies().size()
	var destroyed: int = 0
	var lairs_total: int = 0
	for l: Variant in main_node.lairs:
		lairs_total += 1
		if not is_instance_valid(l) or not bool(l.alive):
			destroyed += 1
	print("[BOT] result mode=%s seed=%d reason=%s t=%.1f phase=%s goblins=%d enemies=%d gold=%d lairs=%d/%d king_hp=%d" % [
		mode, seed_val, ended_reason, elapsed, str(main_node.phase), goblins_alive, enemies_alive,
		int(main_node.gold), destroyed, lairs_total, int(main_node.king.hp) if main_node.king != null else 0
	])
	var goblin_rows: Array = []
	for g: Variant in main_node.get_goblins():
		if not is_instance_valid(g):
			continue
		var g_type: String = str(g.type_name_ru()) if g.has_method("type_name_ru") else ""
		var g_spec: String = str(g.specialization) if "specialization" in g else ""
		goblin_rows.append({
			"name": str(g.goblin_name),
			"level": int(g.level),
			"hp": int(g.hp),
			"max_hp": int(g.max_hp),
			"motivation": float(g.carry_motivation),
			"personal_gold": int(g.personal_gold),
			"state": str(g.state),
			"talents": g.talents.size() if "talents" in g else 0,
			"talent_branch": str(g.talent_branch) if "talent_branch" in g else "",
			"type": g_type,
			"specialization": g_spec,
			"strength": int(g.strength) if "strength" in g else 0,
			"agility": int(g.agility) if "agility" in g else 0,
			"str_growth": int(g.str_growth) if "str_growth" in g else 0,
			"agi_growth": int(g.agi_growth) if "agi_growth" in g else 0,
			"aptitude": (g.aptitude as Dictionary).duplicate(true) if "aptitude" in g else {},
		})
	var decisions: Array = []
	var all_decisions: Array = []
	if "decision_log" in main_node:
		for d: Variant in main_node.decision_log:
			all_decisions.append(d)
			decisions.append(d)
		if decisions.size() > 1500:
			decisions = decisions.slice(decisions.size() - 1500, decisions.size())
	var osc_metrics: Dictionary = RunMetrics.compute_osc_metrics(all_decisions)
	var world_events: Array = []
	if "world_event_log" in main_node:
		for we: Variant in main_node.world_event_log:
			world_events.append(we)
	var dec_total: int = int(main_node.total_decisions_recorded) if "total_decisions_recorded" in main_node else all_decisions.size()
	var we_total: int = int(main_node.total_world_events_recorded) if "total_world_events_recorded" in main_node else world_events.size()
	var counters: Dictionary = {}
	if "sim_stats" in main_node:
		for k: Variant in main_node.sim_stats.keys():
			counters[k] = main_node.sim_stats[k]
	for bk: Variant in _bot_counters.keys():
		counters[bk] = _bot_counters[bk]
	counters["bot_lairs_destroyed"] = destroyed
	counters["bot_lair_progress"] = float(destroyed) / float(maxi(1, lairs_total))
	var config := {
		"sim_seconds": sim_seconds,
		"seconds_requested": requested_seconds,
		"seconds_active": active_seconds,
		"ended_reason": ended_reason,
		"scenario": scenario,
		"seed": seed_val,
		"sim_hz": 60.0,
		"fixed_fps": true,
		"policy_tree": bool(main_node.policy_tree_enabled) if "policy_tree_enabled" in main_node else false,
		"engine": "godot4",
		"godot_version": RunMetrics.godot_version_string(),
		"git_sha": RunMetrics.read_git_short_sha(),
		"telemetry_schema": RunMetrics.TELEMETRY_SCHEMA_VERSION,
		"build": "mvp",
		"bot": {"mode": mode, "controller": "tests/bot_autoplay.gd", "tick_interval": TICK_INTERVAL},
		"decisions_total": dec_total,
		"decisions_exported": decisions.size(),
		"decisions_truncated": dec_total > decisions.size(),
		"world_events_total": we_total,
		"world_events_exported": world_events.size(),
		"world_events_truncated": we_total > world_events.size(),
	}
	if main_node.has_method("get_ai_config"):
		config["world"] = main_node.get_ai_config()
	var payload := {
		"scenario": scenario,
		"source": "sim",
		"tags": ["sim", "bot", mode],
		"seed": seed_val,
		"seconds": elapsed,
		"seconds_requested": requested_seconds,
		"ended_reason": ended_reason,
		"goblins_alive": goblins_alive,
		"enemies_alive": enemies_alive,
		"gold": int(main_node.gold),
		"phase": str(main_node.phase),
		"counters": counters,
		"state_samples": {"goblin": _state_counts, "enemy": _enemy_state_counts},
		"goblins": goblin_rows,
		"decisions": decisions,
		"osc_metrics": osc_metrics,
		"timeline": _timeline,
		"world_events": world_events,
		"config": config,
	}
	var payload_json: String = JSON.stringify(payload)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(payload_json)
			f.close()
	print("[SIM_JSON] " + payload_json)
