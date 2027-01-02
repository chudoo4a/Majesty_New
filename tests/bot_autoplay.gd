extends SceneTree

# Автономный бот для прогонов «Короля гоблинов» (headless).
# Управляет только тем, что доступно игроку: ставит цель носилкам, нанимает гоблинов,
# покупает улучшения, оживляет павших, ставит еду/барабан/флаг сбора/награды/флаги/метки грабежа.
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
const TalentTreesScript = preload("res://scripts/talent_trees.gd")

const MODES := ["aggressive", "stealth", "balanced"]
const TICK_INTERVAL := 0.25
const SAMPLE_INTERVAL := 1.0

var seed_val: int = 101
var mode: String = "balanced"
var sim_seconds: float = 240.0
var policy_tree: bool = false
var curves_arg: String = ""
var verbose: bool = false
var data_only: bool = true
var out_path: String = ""
var scenario: String = "bot_balanced"
var fixed_fps: bool = false
var full_chain: bool = false

var main: Node = null
var elapsed: float = 0.0
var active_seconds: float = 0.0
var requested_seconds: float = 0.0
var ended_reason: String = "time_limit"
var _samples: int = 0
var _sample_acc: float = 0.0
var _king_hp_min: int = 999999
var _max_pressure_level: int = 0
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
var objective_mode: String = "legacy"
var long_run: bool = false
var _long_goal_until: float = 0.0
var _long_rng: RandomNumberGenerator = null
var _long_anchor: Vector2 = Vector2.ZERO
var _long_phase: String = ""
var _long_phase_until: float = 0.0
var _long_camp_cd_until: float = 0.0
var _long_goblin_peak: int = 0
var _long_defends_counted: bool = false
var _goal_kind: String = "finish" # finish / lair / exp_key / exp_cage / exp_portal / exp_ritual / long
var _goal_lair: Node = null
var _goal_pos: Vector2 = Vector2.ZERO
var _goal_started_at: float = 0.0
var _balanced_lair: Node = null
var _balanced_lair_until: float = 0.0
var _balanced_lair_standoff: Vector2 = Vector2.ZERO
var _aggro_lair_standoff: Vector2 = Vector2.ZERO
var _last_explore_time: float = -999.0
var _skipped_lairs: Dictionary = {}
var _hold_until: float = 0.0
var _loot_pause_until: float = 0.0
var _loot_pause_cd: float = 0.0
var _last_rally_at: float = -999.0
var _last_camp_at: float = -999.0
var _camp_cd_until: float = 0.0
var _camp_until: float = 0.0
var _camp_walk_until: float = 0.0
var _camp_active: bool = false
var _retreat_until: float = 0.0
var _retreat_pos: Vector2 = Vector2.ZERO
var _defend_until: float = 0.0
var _march_until: float = 0.0
var _lair_attempts: int = 0
# Горизонт 3/B: живые боссы-POI (T7+, 88+ dmg) — long-бот их избегает (обновляется в _choose_long_goal).
var _long_bosses: Array[Vector2] = []
var _last_raid_at: float = -999.0
var _was_defending: bool = false
var _bot_counters: Dictionary = {
	"bot_food": 0, "bot_drum": 0, "bot_whip": 0, "bot_gold_lure": 0,
	"bot_hire": 0, "bot_hire_warrior": 0, "bot_hire_archer": 0, "bot_hire_drummer": 0,
	"bot_hire_carrier": 0, "bot_hire_peon": 0, "bot_hire_gatherer": 0,
	"bot_revive": 0, "bot_upgrade": 0,
	"bot_camps": 0, "bot_camp_ticks": 0, "bot_retreats": 0, "bot_defends": 0,
	"bot_bounty_enemy": 0, "bot_bounty_lair": 0, "bot_village_raid": 0,
	"bot_explore": 0, "bot_rally": 0, "bot_target_changes": 0, "bot_goal_changes": 0,
	"bot_loot_pauses": 0, "bot_collect_flag": 0,
	"bot_long_build_ticks": 0, "bot_long_hold_ticks": 0, "bot_long_camps": 0,
	"bot_long_lair_skips": 0, "bot_long_defends": 0, "bot_long_patrols": 0,
	"bot_long_lair_attempts": 0, "bot_stim_gold_spent": 0, "bot_stim_food_gold": 0,
	"bot_stim_drum_gold": 0, "bot_stim_explore_gold": 0, "bot_stim_bounty_gold": 0,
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
	_run_bot()

func _run_bot() -> void:
	seed_val = int(_get_arg("seed", "101"))
	mode = _get_arg("mode", "balanced").to_lower()
	if not MODES.has(mode):
		mode = "balanced"
	sim_seconds = float(_get_arg("sim-seconds", "240"))
	policy_tree = _get_arg("policy-tree", "0") in ["1", "true", "yes"]
	curves_arg = _get_arg("curves", "")
	verbose = _get_arg("verbose", "0") in ["1", "true", "yes"]
	data_only = _get_arg("data-only", "1") in ["1", "true", "yes"]
	out_path = _get_arg("out", "")
	objective_mode = _get_arg("objective", "legacy").to_lower()
	long_run = objective_mode == "long"
	if long_run:
		objective_mode = "legacy"
	full_chain = _get_arg("full-chain", "0").to_lower() in ["1", "true", "yes"]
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
	main.configure_simulation(data_only)
	main.objective_mode = objective_mode
	main.verbose_logs = verbose
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame
	main.policy_tree_enabled = policy_tree
	# Этап3 CurvesRollout.md: переключаемый список драйвов кривых ("hunger"|""|"hunger,fear").
	# Пустой аргумент — дефолт goblin.gd; "none" — выключить все.
	if curves_arg != "":
		var gscript = load("res://scripts/goblin.gd")
		gscript.curves_enabled_for = [] if curves_arg == "none" else Array(curves_arg.split(","))

	fixed_fps = _get_arg("fixed-fps", "0") not in ["0", "false", "no", ""]
	if not fixed_fps:
		for a in OS.get_cmdline_user_args():
			if a == "--fixed-fps" or a.begins_with("--fixed-fps="):
				fixed_fps = true
				break
	if not fixed_fps:
		for a in OS.get_cmdline_args():
			if a == "--fixed-fps" or a.begins_with("--fixed-fps="):
				fixed_fps = true
				break
	# Детерминированный сим: фиксированный шаг кадра, без wall-clock калибровки поверх движка.
	Engine.time_scale = 1.0
	var dt: float = 1.0 / 60.0

	_setup_map_refs()
	if long_run:
		_long_rng = RandomNumberGenerator.new()
		_long_rng.seed = int(seed_val) * 104729 + 13
		if main.king != null:
			_long_anchor = main.king.global_position
	_update_planner(main, true)
	if main.has_method("record_world_event"):
		main.record_world_event("sim_start", {"scenario": scenario, "seed": seed_val, "seconds": sim_seconds, "mode": mode, "bot": true, "fixed_fps": fixed_fps})
		main.record_world_event("bot_mode", {"mode": mode, "seed": seed_val, "seconds": sim_seconds})

	var tick_acc: float = 0.0
	while elapsed < sim_seconds and int(main.phase) == 0:
		await process_frame
		if int(main.phase) != 0:
			break
		var frame_dt: float = dt
		elapsed += frame_dt
		active_seconds = elapsed
		tick_acc += frame_dt
		_sample_acc += frame_dt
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
	var ids: Array = []
	for l: Variant in main_node.get_lairs():
		if is_instance_valid(l) and bool(l.alive):
			ids.append(str(int(l.lair_id)))
	ids.sort()
	var b_ids: Array = []
	for e: Variant in main_node.get_enemies():
		if is_instance_valid(e) and ("alive" in e and not bool(e.alive)):
			continue
		if is_instance_valid(e) and ("is_boss" in e and bool(e.is_boss)):
			b_ids.append(str(e.name))
	b_ids.sort()
	return "%s|%s|%s" % [mode, ",".join(ids), ",".join(b_ids)]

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
	var lairs: Array = []
	for l: Variant in main_node.get_lairs():
		if is_instance_valid(l) and bool(l.alive):
			lairs.append({"pos": (l as Node2D).global_position, "r": _lair_avoid_radius(l)})
	var bosses: Array = []
	if not long_run:
		for e: Variant in main_node.get_enemies():
			if not is_instance_valid(e) or ("is_boss" in e and not bool(e.is_boss)):
				continue
			if "alive" in e and not bool(e.alive):
				continue
			bosses.append((e as Node2D).global_position)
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
			if long_run and wpos.distance_to(_finish_world) < 280.0:
				w += 5.0
			if not long_run and not bosses.is_empty():
				var boss_w: float = 10.0 if mode == "stealth" else (7.0 if mode == "balanced" else 4.0)
				for bp: Vector2 in bosses:
					var bd: float = wpos.distance_to(bp)
					if bd < 520.0:
						w += boss_w * (1.2 - bd / 520.0)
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
	if long_run:
		for c3: Variant in _route:
			var wp3: Vector2 = _cell_world(c3)
			if wp3.distance_to(_finish_world) < 160.0:
				_route = []
				return
	if mode == "aggressive" and not long_run:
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
	if main_node.input_controller != null and main_node.input_controller.has_method("center_on_king"):
		main_node.input_controller.center_on_king()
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

func _enemies_within_count(main_node: Node, pos: Vector2, radius: float) -> int:
	var n: int = 0
	for e: Variant in main_node.get_enemies():
		if not is_instance_valid(e) or ("alive" in e and not bool(e.alive)):
			continue
		if pos.distance_to((e as Node2D).global_position) <= radius:
			n += 1
	return n

func _long_lair_skipped(lair: Node) -> bool:
	var lid: int = int(lair.lair_id)
	if not _skipped_lairs.has(lid):
		return false
	var v: Variant = _skipped_lairs[lid]
	if v is bool:
		return bool(v)
	return elapsed < float(v)

func _long_path_safe(main_node: Node, kpos: Vector2, pos: Vector2, lairs: Array) -> bool:
	if pos.distance_to(_finish_world) < 720.0:
		return false
	if main_node.map == null or not main_node.map.has_method("get_path_world"):
		return true
	var ep: PackedVector2Array = main_node.map.get_path_world(kpos, pos)
	if ep.is_empty() or ep[ep.size() - 1].distance_to(pos) > float(main_node.map.tile_size) + 12.0:
		return false
	if main_node.map.has_method("same_component") and not main_node.map.same_component(kpos, pos):
		return false
	for i in range(ep.size()):
		var pt: Vector2 = ep[i]
		if pt.distance_to(_finish_world) < 160.0:
			return false
		for bp: Vector2 in _long_bosses:
			if pt.distance_to(bp) < 700.0:
				return false
		if mode == "stealth":
			for l: Variant in lairs:
				if not is_instance_valid(l) or not bool(l.alive):
					continue
				var rr_s: float = float(l.roam_radius) if "roam_radius" in l else 600.0
				if pt.distance_to((l as Node2D).global_position) < minf(rr_s + 120.0, 900.0) * 0.8:
					return false
	return true

func _choose_long_goal(main_node: Node, kpos: Vector2, lairs: Array) -> void:
	# Длинный прогон: бот живёт на карте заданное время, не заходя в финиш/портал.
	# Все решения long-режима используют отдельный _long_rng, чтобы не влиять на expedition-сиды.
	if _long_rng == null:
		_long_rng = RandomNumberGenerator.new()
		_long_rng.seed = int(seed_val) * 104729 + 13
	if _long_anchor == Vector2.ZERO:
		_long_anchor = kpos
	var king = main_node.king
	var goblins: Array = _alive_goblins(main_node)
	var gn: int = goblins.size()
	if gn > _long_goblin_peak:
		_long_goblin_peak = gn
	var hp_ratio: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	# Горизонт 3/B: список живых боссов-POI для избегания (сканируем раз в тик).
	_long_bosses.clear()
	for be: Variant in main_node.get_enemies():
		if is_instance_valid(be) and ("is_boss" in be) and bool(be.is_boss) and (not ("alive" in be) or bool(be.alive)) and (be is Node2D):
			_long_bosses.append((be as Node2D).global_position)
	var enemies300: int = _enemies_within_count(main_node, kpos, 300.0)
	var enemies420: int = _enemies_within_count(main_node, kpos, 420.0)
	var under: bool = bool(king.under_attack_timer > 0.0)
	var combat: int = 0
	var warriors: int = 0
	var archers: int = 0
	for g: Variant in goblins:
		if not is_instance_valid(g):
			continue
		var t: int = int(g.goblin_type)
		if t == int(Goblin.GoblinType.WARRIOR):
			warriors += 1
		elif t == int(Goblin.GoblinType.ARCHER):
			archers += 1
		if t in [int(Goblin.GoblinType.WARRIOR), int(Goblin.GoblinType.ARCHER), int(Goblin.GoblinType.DRUMMER)]:
			combat += 1
	# 1) Бой/оборона: стоим, отряд сражается (не бежим в случайную точку).
	if under or enemies300 > 0 or enemies420 >= 3:
		if not _long_defends_counted:
			_long_defends_counted = true
			_bot_counters["bot_long_defends"] = int(_bot_counters.get("bot_long_defends", 0)) + 1
		if _goal_kind != "lair":
			_long_phase = "hold"
			_set_goal(main_node, "hold", kpos)
		_long_phase_until = elapsed + 2.0
		return
	_long_defends_counted = false
	# 2) Сбор отряда у старта.
	if elapsed < 40.0 or (gn < 11 and elapsed < 70.0):
		_long_phase = "build"
		_bot_counters["bot_long_build_ticks"] = int(_bot_counters.get("bot_long_build_ticks", 0)) + 1
		_set_goal(main_node, "hold", kpos)
		return
	# 3) Лечение на стоянке, если король/отряд потрёпаны и рядом никого нет.
	var low_army: bool = _long_goblin_peak >= 6 and gn < int(float(_long_goblin_peak) * 0.7)
	var want_shop: bool = false
	for g: Variant in goblins:
		if is_instance_valid(g) and ("personal_gold" in g) and int(g.personal_gold) >= 80:
			want_shop = true
			break
	if elapsed >= _long_camp_cd_until and enemies420 == 0 and (hp_ratio < 0.65 or low_army or want_shop):
		_long_phase = "camp"
		_long_camp_cd_until = elapsed + 180.0
		_long_phase_until = elapsed + 80.0
		_bot_counters["bot_long_camps"] = int(_bot_counters.get("bot_long_camps", 0)) + 1
		_set_goal(main_node, "hold", kpos)
		return
	if _long_phase == "camp":
		_set_goal(main_node, "hold", kpos)
		if elapsed < _long_phase_until and enemies420 == 0:
			return
		_long_phase = ""
	# 3.5) Сбор добычи после разрушения логова (7 с).
	if _goal_kind == "collect":
		if elapsed < _hold_until and _has_loot_gold_near(main_node, kpos, 520.0):
			return
		_goal_kind = ""
	# 4) Текущая цель-логово.
	if _goal_kind == "lair":
		if _goal_lair == null or not is_instance_valid(_goal_lair) or not bool(_goal_lair.alive):
			_begin_collect(main_node, _goal_lair)
			_long_phase = "patrol"
			return
		if elapsed < _long_goal_until:
			return
		_skipped_lairs[int(_goal_lair.lair_id)] = elapsed + 90.0
		_bot_counters["bot_long_lair_skips"] = int(_bot_counters.get("bot_long_lair_skips", 0)) + 1
		_goal_lair = null
		_long_phase = ""
	# 5) Выбор логова по гейтам армии/HP.
	if not lairs.is_empty():
		var can_lair: bool = false
		if mode == "aggressive":
			can_lair = gn >= 10 and (warriors + archers) >= 4 and hp_ratio >= 0.60 and elapsed >= 50.0
		elif mode == "balanced":
			can_lair = gn >= 12 and (warriors + archers) >= 5 and hp_ratio >= 0.65 and int(main_node.gold) >= 20 and elapsed >= 70.0
		else:
			can_lair = false
		var best: Node = null
		var best_d: float = 1e12
		if can_lair:
			for l: Variant in lairs:
				if not is_instance_valid(l) or not bool(l.alive):
					continue
				if _long_lair_skipped(l):
					continue
				if (l as Node2D).global_position.distance_to(_finish_world) < 500.0:
					continue
				var ld: float = kpos.distance_to((l as Node2D).global_position)
				if mode == "balanced" and ld > 2000.0:
					continue
				if ld < best_d:
					best_d = ld
					best = l
		if best != null:
			var take_lair: bool = true
			if mode == "balanced":
				take_lair = _long_rng.randf() < 0.55
			if take_lair:
				var stand_dist: float = 350.0
				if mode == "aggressive":
					stand_dist = 240.0 if (bool(main_node.has_king_upgrade("watchtower")) and gn >= 12) else 320.0
				elif mode == "balanced":
					stand_dist = 300.0 if (bool(main_node.has_king_upgrade("watchtower")) and gn >= 12) else 350.0
				var standoff: Vector2 = _standoff_point(main_node, best, kpos, stand_dist)
				if standoff.distance_to(_finish_world) > 500.0:
					_long_phase = "lair"
					_long_goal_until = elapsed + 45.0
					_bot_counters["bot_long_lair_attempts"] = int(_bot_counters.get("bot_long_lair_attempts", 0)) + 1
					_set_goal(main_node, "lair", standoff, best)
					return
	# 6) Текущий патруль/остановка.
	if _goal_kind == "long":
		if elapsed < _long_goal_until and kpos.distance_to(_goal_pos) > 110.0:
			return
		_long_phase = "hold"
		_long_goal_until = elapsed + _long_rng.randf_range(8.0, 12.0)
		_long_phase_until = _long_goal_until
		_set_goal(main_node, "hold", kpos)
		return
	if _goal_kind == "hold":
		if elapsed < _long_phase_until:
			_bot_counters["bot_long_hold_ticks"] = int(_bot_counters.get("bot_long_hold_ticks", 0)) + 1
			return
	# 7) Новый патрульный пункт рядом (350–900 px), вне лагерей/деревень/финиша.
	var map_node = main_node.map
	if map_node != null:
		for _try in range(30):
			var ang: float = _long_rng.randf() * TAU
			var dist: float = _long_rng.randf_range(400.0, 1100.0)
			var cand: Vector2 = kpos + Vector2(cos(ang), sin(ang)) * dist
			var cell: Vector2i = _world_cell(cand)
			if cell == Vector2i(-1, -1):
				continue
			var pos: Vector2 = _cell_world(cell)
			if pos.distance_to(kpos) < 360.0:
				continue
			if pos.distance_to(_finish_world) < 720.0:
				continue
			var danger: bool = false
			for l: Variant in lairs:
				if not is_instance_valid(l) or not bool(l.alive):
					continue
				var rr: float = float(l.roam_radius) if "roam_radius" in l else 600.0
				var min_r: float = maxf(450.0, rr * 0.85 + 100.0) if mode != "stealth" else minf(rr + 120.0, 900.0)
				if pos.distance_to((l as Node2D).global_position) < min_r:
					danger = true
					break
			if danger:
				continue
			if not danger:
				for bp2: Vector2 in _long_bosses:
					if pos.distance_to(bp2) < 900.0:
						danger = true
						break
			for v: Variant in main_node.get_villages():
				if is_instance_valid(v) and v is Node2D and int(v.state) < 5:
					if pos.distance_to((v as Node2D).global_position) < (350.0 if mode != "stealth" else 420.0):
						danger = true
						break
			if danger:
				continue
			if not _long_path_safe(main_node, kpos, pos, lairs):
				continue
			_long_phase = "patrol"
			_long_goal_until = elapsed + 38.0
			_bot_counters["bot_long_patrols"] = int(_bot_counters.get("bot_long_patrols", 0)) + 1
			_set_goal(main_node, "long", pos)
			return
	_long_phase = "hold"
	_long_phase_until = elapsed + 10.0
	_set_goal(main_node, "hold", kpos)

func _wounded_count(goblins: Array) -> int:
	var n: int = 0
	for g: Variant in goblins:
		if is_instance_valid(g) and ("hp" in g) and ("max_hp" in g):
			if float(g.hp) < 0.60 * float(maxi(1, int(g.max_hp))):
				n += 1
	return n

func _max_personal_gold(goblins: Array) -> int:
	var m: int = 0
	for g: Variant in goblins:
		if is_instance_valid(g) and ("personal_gold" in g):
			m = maxi(m, int(g.personal_gold))
	return m

func _combat_counts(goblins: Array) -> Dictionary:
	var warriors: int = 0
	var archers: int = 0
	var drummers: int = 0
	for g: Variant in goblins:
		if not is_instance_valid(g):
			continue
		var t: int = int(g.goblin_type)
		if t == int(Goblin.GoblinType.WARRIOR):
			warriors += 1
		elif t == int(Goblin.GoblinType.ARCHER):
			archers += 1
		elif t == int(Goblin.GoblinType.DRUMMER):
			drummers += 1
	return {"warriors": warriors, "archers": archers, "drummers": drummers, "combat": warriors + archers}

func _min_push_time() -> float:
	# Не спидран: минимальное время на подготовку; дальше решают армия/HP/сила отряда.
	return clampf(sim_seconds * 0.35, 180.0, 280.0)

func _is_ready_to_push(main_node: Node, goblins: Array, kpos: Vector2) -> bool:
	var king = main_node.king
	if king == null:
		return false
	var hpr: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	var cc: Dictionary = _combat_counts(goblins)
	var min_n: int = 12 if mode == "stealth" else 13
	var min_combat: int = 4 if mode == "stealth" else 5
	if goblins.size() < min_n or int(cc.get("combat", 0)) < min_combat or hpr < 0.70:
		return false
	return true

func _point_safe_for_camp(main_node: Node, pos: Vector2, lairs: Array) -> bool:
	if pos.distance_to(_finish_world) < 200.0:
		return false
	for l: Variant in lairs:
		if not is_instance_valid(l) or not bool(l.alive):
			continue
		var rr: float = float(l.roam_radius) if "roam_radius" in l else 600.0
		if pos.distance_to((l as Node2D).global_position) < minf(maxf(240.0, rr * 0.38), 440.0):
			return false
	if main_node.has_method("get_villages"):
		for v: Variant in main_node.get_villages():
			if is_instance_valid(v) and v is Node2D and (not ("state" in v) or int(v.state) < 5):
				if pos.distance_to((v as Node2D).global_position) < 260.0:
					return false
	if _enemies_within_count(main_node, pos, 220.0) > 0:
		return false
	if not long_run:
		for e: Variant in main_node.get_enemies():
			if is_instance_valid(e) and ("is_boss" in e and bool(e.is_boss)) and (not ("alive" in e) or bool(e.alive)):
				if pos.distance_to((e as Node2D).global_position) < 520.0:
					return false
	return true

func _find_safe_point(main_node: Node, kpos: Vector2, lairs: Array, avoid_pos: Vector2, min_avoid: float, max_radius: float) -> Vector2:
	var map_node = main_node.map
	if map_node == null:
		return Vector2.ZERO
	var best: Vector2 = Vector2.ZERO
	var best_score: float = 1e12
	var radii: Array = [240.0, 380.0, 500.0] if max_radius >= 500.0 else [230.0, 360.0]
	for dist_v: Variant in radii:
		var dist: float = float(dist_v)
		if dist > max_radius + 30.0:
			continue
		for i in range(12):
			var ang: float = TAU * float(i) / 12.0
			if avoid_pos != Vector2.ZERO:
				var away: Vector2 = kpos - avoid_pos
				if away.length() > 1.0:
					var a0: float = away.angle()
					if i % 2 == 0:
						ang = a0 + (float(i / 2) - 1.5) * 0.5
			var cand_raw: Vector2 = kpos + Vector2(cos(ang), sin(ang)) * dist
			if cand_raw.distance_to(_finish_world) < 300.0:
				continue
			if avoid_pos != Vector2.ZERO and cand_raw.distance_to(avoid_pos) < min_avoid:
				continue
			var cell: Vector2i = _world_cell(cand_raw)
			if cell == Vector2i(-1, -1):
				continue
			var cand: Vector2 = _cell_world(cell)
			if cand.distance_to(kpos) > max_radius + 40.0:
				continue
			if not _point_safe_for_camp(main_node, cand, lairs):
				continue
			if map_node.has_method("same_component") and not map_node.same_component(kpos, cand):
				continue
			if map_node.has_method("get_path_world"):
				var ep: PackedVector2Array = map_node.get_path_world(kpos, cand)
				if ep.is_empty() or ep[ep.size() - 1].distance_to(cand) > float(map_node.tile_size) + 12.0:
					continue
			var score: float = cand.distance_to(kpos)
			if avoid_pos != Vector2.ZERO:
				score += maxf(0.0, min_avoid - cand.distance_to(avoid_pos)) * 2.0
			if score < best_score:
				best_score = score
				best = cand
	return best

func _point_ok_for_retreat(main_node: Node, pos: Vector2, lairs: Array) -> bool:
	if _enemies_within_count(main_node, pos, 240.0) > 0:
		return false
	for l: Variant in lairs:
		if not is_instance_valid(l) or not bool(l.alive):
			continue
		var rr: float = float(l.roam_radius) if "roam_radius" in l else 600.0
		if pos.distance_to((l as Node2D).global_position) < minf(maxf(360.0, rr * 0.65), 760.0):
			return false
	if main_node.has_method("get_villages"):
		for v: Variant in main_node.get_villages():
			if is_instance_valid(v) and v is Node2D and (not ("state" in v) or int(v.state) < 5):
				if pos.distance_to((v as Node2D).global_position) < 360.0:
					return false
	return true

func _find_retreat_point(main_node: Node, kpos: Vector2, _lairs: Array, enemy_pos: Vector2) -> Vector2:
	var map_node = main_node.map
	if map_node == null:
		return Vector2.ZERO
	var away: Vector2 = kpos - enemy_pos
	var base_ang: float = away.angle() if away.length() > 1.0 else 0.0
	var best: Vector2 = Vector2.ZERO
	var best_score: float = -1e12
	for dist_v: Variant in [280.0, 380.0, 480.0, 560.0]:
		var dist: float = float(dist_v)
		for i in range(11):
			var ang: float = base_ang + (float(i) - 5.0) * 0.42
			var raw: Vector2 = kpos + Vector2(cos(ang), sin(ang)) * dist
			if raw.distance_to(_finish_world) < 90.0:
				continue
			var cell: Vector2i = _world_cell(raw)
			if cell == Vector2i(-1, -1):
				continue
			var cand: Vector2 = _cell_world(cell)
			if cand.distance_to(kpos) > 620.0 or cand.distance_to(kpos) < 80.0:
				continue
			if map_node.has_method("same_component") and not map_node.same_component(kpos, cand):
				continue
			if map_node.has_method("get_path_world"):
				var ep: PackedVector2Array = map_node.get_path_world(kpos, cand)
				if ep.is_empty() or ep[ep.size() - 1].distance_to(cand) > float(map_node.tile_size) + 12.0:
					continue
			# Дистанция до БЛИЖАЙШЕГО врага (не только до текущего) — уходим из-под волны.
			var nearest_d: float = 9999.0
			for e: Variant in main_node.get_enemies():
				if not is_instance_valid(e) or ("alive" in e and not bool(e.alive)):
					continue
				nearest_d = minf(nearest_d, cand.distance_to((e as Node2D).global_position))
			if nearest_d < kpos.distance_to(enemy_pos) + 40.0:
				continue
			var score: float = nearest_d - cand.distance_to(kpos) * 0.2
			if score > best_score:
				best_score = score
				best = cand
	return best

func _try_survival_overlay(main_node: Node, kpos: Vector2, goblins: Array) -> bool:
	var king = main_node.king
	if king == null:
		return false
	var hpr: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	var under: bool = bool(king.under_attack_timer > 0.0)
	var e260: int = _enemies_within_count(main_node, kpos, 260.0)
	var nearest: Node = _nearest_enemy(main_node, kpos, 560.0)
	if _retreat_until > elapsed and _retreat_pos != Vector2.ZERO:
		_camp_active = false
		_camp_walk_until = 0.0
		_set_goal(main_node, "retreat", _retreat_pos)
		return true
	# Атака по королю или критический HP — сразу отходим, поднимая эскорт (гоблины идут за королём).
	var army_small: bool = goblins.size() <= 3
	if nearest != null and (under or (e260 >= 1 and hpr < 0.62) or (under and army_small)):
		var lairs: Array = _alive_lairs(main_node)
		var away: Vector2 = _find_retreat_point(main_node, kpos, lairs, (nearest as Node2D).global_position)
		if away != Vector2.ZERO:
			if not _was_defending:
				_was_defending = true
				_bot_counters["bot_defends"] = int(_bot_counters.get("bot_defends", 0)) + 1
			_retreat_pos = away
			_retreat_until = elapsed + 3.5
			_camp_active = false
			_camp_walk_until = 0.0
			_camp_cd_until = maxf(_camp_cd_until, elapsed + 25.0)
			_bot_counters["bot_retreats"] = int(_bot_counters.get("bot_retreats", 0)) + 1
			_set_goal(main_node, "retreat", away)
			return true
	if under and nearest != null:
		# Нет безопасной точки отхода — стоим и даём отряду бой (но не дольше 3 с подряд).
		if not _was_defending:
			_was_defending = true
			_bot_counters["bot_defends"] = int(_bot_counters.get("bot_defends", 0)) + 1
			_defend_until = elapsed + 3.0
		if elapsed < _defend_until:
			_set_goal(main_node, "hold", kpos)
			return true
		_defend_until = elapsed + 2.0
		_set_goal(main_node, "hold", kpos)
		return true
	_was_defending = false
	return false

func _try_camp_goal(main_node: Node, kpos: Vector2, goblins: Array, lairs: Array) -> bool:
	var king = main_node.king
	if king == null:
		return false
	var under: bool = bool(king.under_attack_timer > 0.0)
	if _camp_active:
		if elapsed >= _camp_until and not under:
			_camp_active = false
			return false
		# Стоим на стоянке, пока короля не атаковали: волну встречает отряд у флага/палаток;
		# при атаке выше сработает отход с эскортом (и стоянка разберётся по break_dist).
		if under:
			_camp_active = false
			_camp_cd_until = maxf(_camp_cd_until, elapsed + 15.0)
			return false
		_bot_counters["bot_camp_ticks"] = int(_bot_counters.get("bot_camp_ticks", 0)) + 1
		_set_goal(main_node, "hold", kpos)
		return true
	if elapsed < 55.0 or elapsed > sim_seconds * 0.90:
		return false
	# Начинаем стоянку только когда поблизости нет врагов (волна/стаи/вылазки перебиты).
	if under or _enemies_within_count(main_node, kpos, 620.0) > 0:
		return false
	if elapsed < _camp_cd_until:
		return false
	var hpr: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	var wounded: int = _wounded_count(goblins)
	var rich: int = _max_personal_gold(goblins)
	var need_heal: bool = hpr < 0.72 or wounded >= maxi(2, int(ceil(float(goblins.size()) * 0.30)))
	var need_shop: bool = rich >= 35 and elapsed - _last_camp_at > 75.0
	if not (need_heal or need_shop):
		return false
	# Если текущая точка небезопасна — сначала дойти до безопасной площадки, затем встать.
	if not _point_safe_for_camp(main_node, kpos, lairs):
		if _goal_kind == "camp_walk" and kpos.distance_to(_goal_pos) > 56.0 and elapsed < _camp_walk_until:
			return true
		var spot: Vector2 = _find_safe_point(main_node, kpos, lairs, Vector2.ZERO, 0.0, 480.0)
		if spot == Vector2.ZERO or spot.distance_to(kpos) < 60.0:
			return false
		_camp_walk_until = elapsed + 22.0
		_set_goal(main_node, "camp_walk", spot)
		return true
	_camp_active = true
	var hold: float = 48.0 if rich >= 110 else 42.0
	_camp_until = minf(elapsed + hold, sim_seconds * 0.93)
	_last_camp_at = elapsed
	_camp_cd_until = elapsed + 150.0
	_bot_counters["bot_camps"] = int(_bot_counters.get("bot_camps", 0)) + 1
	if bool(king.has_target):
		king.clear_target()
	_set_goal(main_node, "hold", kpos)
	return true

func _pick_lair_goal(main_node: Node, kpos: Vector2, lairs: Array, max_dist: float, min_finish_dist: float) -> Node:
	var best: Node = null
	var best_d: float = 1e12
	for l: Variant in lairs:
		if not is_instance_valid(l) or not bool(l.alive):
			continue
		if _long_lair_skipped(l):
			continue
		var lp: Vector2 = (l as Node2D).global_position
		if lp.distance_to(_finish_world) < min_finish_dist:
			continue
		var d: float = kpos.distance_to(lp)
		if d > max_dist or d < 120.0:
			continue
		if d < best_d:
			best_d = d
			best = l
	return best

func _next_march_point(main_node: Node, kpos: Vector2) -> Vector2:
	var map_node = main_node.map
	if map_node == null:
		return kpos
	var pts: Array = []
	if _planner != null:
		var start_cell: Vector2i = _world_cell(kpos)
		if start_cell != Vector2i(-1, -1):
			var cells: Array = _planner.get_id_path(start_cell, _finish_cell)
			for c: Variant in cells:
				pts.append(_cell_world(c))
	if pts.is_empty():
		if map_node.has_method("get_path_world"):
			var path: PackedVector2Array = map_node.get_path_world(kpos, _finish_world)
			for pp: Vector2 in path:
				pts.append(pp)
		else:
			return _finish_world
	if pts.size() < 2:
		return kpos
	var total: float = kpos.distance_to(pts[0])
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	if total < 360.0:
		return kpos
	var want: float = clampf(total * 0.35, 280.0, 560.0)
	var acc: float = 0.0
	var pt: Vector2 = pts[pts.size() - 1]
	for i in range(pts.size()):
		var prev: Vector2 = kpos if i == 0 else pts[i - 1]
		acc += (pts[i] as Vector2).distance_to(prev)
		if acc >= want:
			pt = pts[i]
			break
	# Не подходить к порталу/финишу до готовности (не заканчиваем матч раньше времени).
	if pt.distance_to(_finish_world) < 380.0:
		pt = kpos
		for i in range(pts.size() - 1, -1, -1):
			if (pts[i] as Vector2).distance_to(_finish_world) >= 380.0:
				pt = pts[i]
				break
	if pt.distance_to(kpos) < 80.0:
		# взять более дальнюю точку маршрута
		for i in range(pts.size()):
			if (pts[i] as Vector2).distance_to(kpos) >= 180.0 and (pts[i] as Vector2).distance_to(_finish_world) >= 380.0:
				pt = pts[i]
				break
	return _snap_pos(pt)

func _march_toward_portal(main_node: Node, kpos: Vector2) -> void:
	if _goal_kind == "hold" and elapsed < _march_until:
		return
	if _goal_kind == "march" and elapsed < _march_until:
		if kpos.distance_to(_goal_pos) > 70.0:
			return
		_march_until = 0.0
	var wp: Vector2 = _next_march_point(main_node, kpos)
	if wp.distance_to(kpos) < 40.0:
		_set_goal(main_node, "hold", kpos)
		_march_until = elapsed + 3.0
		return
	_march_until = elapsed + 32.0
	_set_goal(main_node, "march", wp)

func _update_goal(main_node: Node) -> void:
	_update_planner(main_node)
	var king = main_node.king
	var kpos: Vector2 = king.global_position
	var lairs: Array = _alive_lairs(main_node)
	if long_run:
		_choose_long_goal(main_node, kpos, lairs)
		return
	var goblins: Array = _alive_goblins(main_node)
	if _try_survival_overlay(main_node, kpos, goblins):
		return
	if objective_mode != "legacy" and ("expedition" in main_node) and main_node.expedition != null:
		if _try_camp_goal(main_node, kpos, goblins, lairs):
			return
		# Горизонт 3/A: детур к логовам (как у человека: сначала сила, потом штурм по пути).
		if _try_expedition_lair_detour(main_node, kpos, goblins, lairs):
			return
		_choose_expedition_goal(main_node, kpos)
		return
	# Почти у портала — входим, не стоим рядом под волнами.
	if kpos.distance_to(_finish_world) < 460.0:
		_camp_active = false
		_set_goal(main_node, "finish", _finish_world)
		return
	if _try_camp_goal(main_node, kpos, goblins, lairs):
		return
	if mode == "stealth":
		_choose_stealth_goal(main_node, kpos, lairs)
		return
	if mode == "aggressive":
		_choose_aggressive_goal(main_node, kpos, lairs)
		return
	_choose_balanced_goal(main_node, kpos, lairs)

## Горизонт 3/A: в expedition-режиме бот может сделать 1–3 детура к логовам (ставит метку-награду).
func _try_expedition_lair_detour(main_node: Node, kpos: Vector2, goblins: Array, lairs: Array) -> bool:
	var king = main_node.king
	var hpr: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	var cc: Dictionary = _combat_counts(goblins)
	var fallback: bool = elapsed >= sim_seconds * 0.70
	if _balanced_lair != null and is_instance_valid(_balanced_lair):
		if not bool(_balanced_lair.alive):
			_begin_collect(main_node, _balanced_lair)
			_balanced_lair = null
			return false
		if elapsed < _balanced_lair_until and not fallback and goblins.size() >= 10 and hpr >= 0.55:
			_set_goal(main_node, "lair", _balanced_lair_standoff, _balanced_lair)
			return true
		if bool(_balanced_lair.alive):
			_skipped_lairs[int(_balanced_lair.lair_id)] = elapsed + 90.0
		_balanced_lair = null
	if not fallback and _lair_attempts < 3 and elapsed >= 85.0 and goblins.size() >= 11 			and int(cc.get("combat", 0)) >= 4 and hpr >= 0.65:
		var best: Node = _pick_lair_goal(main_node, kpos, lairs, 1300.0, 500.0)
		if best != null:
			_lair_attempts += 1
			_balanced_lair = best
			_balanced_lair_until = elapsed + 34.0
			_balanced_lair_standoff = _standoff_point(main_node, best, kpos, 350.0)
			_set_goal(main_node, "lair", _balanced_lair_standoff, best)
			return true
	return false

func _choose_expedition_goal(main_node: Node, kpos: Vector2) -> void:
	var exp = main_node.expedition
	if exp == null:
		return
	# Основной путь экспедиции: 3 ключа -> открытый портал (король в портале = победа).
	# С --full-chain=1 бот дополнительно идёт по полной цепочке (клетки -> обряд).
	var best_kind: String = ""
	var best_pos: Vector2 = Vector2.ZERO
	var best_d: float = 1.0e12
	if not exp.portal_active:
		for kp: Variant in exp.key_points:
			if bool(kp.get("taken", false)):
				continue
			var p: Vector2 = kp["pos"]
			var d: float = kpos.distance_to(p)
			if d < best_d:
				best_d = d
				best_kind = "exp_key"
				best_pos = p
	if not full_chain and best_kind == "" and exp.portal_pos != Vector2.ZERO:
		_set_goal(main_node, "exp_portal", exp.portal_pos)
		return
	if exp.mode != "portal" and exp.rescued < exp.required_rescues:
		for cg: Variant in exp.cages:
			if bool(cg.get("taken", false)):
				continue
			var cp: Vector2 = cg["pos"]
			var cd: float = kpos.distance_to(cp)
			if cd < best_d:
				best_d = cd
				best_kind = "exp_cage"
				best_pos = cp
	if best_kind != "":
		_set_goal(main_node, best_kind, best_pos)
		return
	if exp.mode == "portal":
		_set_goal(main_node, "exp_portal", exp.portal_pos)
		return
	if exp.ritual_pos != Vector2.ZERO:
		_set_goal(main_node, "exp_ritual", exp.ritual_pos)
		return
	_set_goal(main_node, "exp_portal", exp.portal_pos)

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
	var king = main_node.king
	var hpr: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	var cc: Dictionary = _combat_counts(goblins)
	var fallback: bool = elapsed >= sim_seconds * 0.70
	# текущая цель-логово
	if _goal_kind == "lair" and _goal_lair != null and is_instance_valid(_goal_lair):
		if not bool(_goal_lair.alive):
			_begin_collect(main_node, _goal_lair)
			_goal_lair = null
			return
		if elapsed - _goal_started_at > 45.0 or goblins.size() < 10 or hpr < 0.60:
			_skipped_lairs[int(_goal_lair.lair_id)] = elapsed + 60.0
			_goal_lair = null
			_goal_pos = kpos
		else:
			_goal_pos = _aggro_lair_standoff
			return
	# Ранний набор отряда: только короткая стартовая пауза, дальше идём/качаемся, не стоим до таймаута.
	if not fallback and elapsed < 35.0:
		_set_goal(main_node, "hold", kpos)
		return
	# Штурм логова только подготовленным отрядом.
	if not fallback and _lair_attempts < 5 and elapsed >= 50.0 and goblins.size() >= 10 			and int(cc.get("combat", 0)) >= 4 and hpr >= 0.70:
		var best: Node = _pick_lair_goal(main_node, kpos, lairs, 1700.0, 500.0)
		if best != null:
			_lair_attempts += 1
			_goal_started_at = elapsed
			_aggro_lair_standoff = _standoff_point(main_node, best, kpos, 350.0)
			_set_goal(main_node, "lair", _aggro_lair_standoff, best)
			return
	if fallback or (elapsed >= _min_push_time() and _is_ready_to_push(main_node, goblins, kpos)):
		_set_goal(main_node, "finish", _finish_world)
		return
	_march_toward_portal(main_node, kpos)

func _choose_balanced_goal(main_node: Node, kpos: Vector2, lairs: Array) -> void:
	var goblins: Array = _alive_goblins(main_node)
	if _hold_collect_active(main_node):
		return
	var king = main_node.king
	var hpr: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	var cc: Dictionary = _combat_counts(goblins)
	var fallback: bool = elapsed >= sim_seconds * 0.70
	# активный Detour к логову
	if _balanced_lair != null and is_instance_valid(_balanced_lair):
		if not bool(_balanced_lair.alive):
			_begin_collect(main_node, _balanced_lair)
			_balanced_lair = null
			return
		if elapsed < _balanced_lair_until and elapsed < sim_seconds * 0.72 and goblins.size() >= 9 and hpr >= 0.55:
			_set_goal(main_node, "lair", _balanced_lair_standoff, _balanced_lair)
			return
		if bool(_balanced_lair.alive):
			_skipped_lairs[int(_balanced_lair.lair_id)] = elapsed + 90.0
		_balanced_lair = null
	# 2–3 логова по пути, если отряд готов (как человек: сначала сила, потом штурм).
	if not fallback and _lair_attempts < 3 and elapsed >= 85.0 and goblins.size() >= 11 			and int(cc.get("combat", 0)) >= 4 and hpr >= 0.65:
		var best: Node = _pick_lair_goal(main_node, kpos, lairs, 1300.0, 500.0)
		if best != null:
			_lair_attempts += 1
			_balanced_lair = best
			_balanced_lair_until = elapsed + 34.0
			_balanced_lair_standoff = _standoff_point(main_node, best, kpos, 350.0)
			_set_goal(main_node, "lair", _balanced_lair_standoff, best)
			return
	if fallback or (elapsed >= _min_push_time() and _is_ready_to_push(main_node, goblins, kpos)):
		_balanced_lair = null
		_set_goal(main_node, "finish", _finish_world)
		return
	_march_toward_portal(main_node, kpos)

func _choose_stealth_goal(main_node: Node, kpos: Vector2, lairs: Array) -> void:
	var goblins: Array = _alive_goblins(main_node)
	if _hold_collect_active(main_node):
		return
	var king = main_node.king
	var hpr: float = float(king.hp) / float(maxi(1, int(king.max_hp)))
	var cc: Dictionary = _combat_counts(goblins)
	var fallback: bool = elapsed >= sim_seconds * 0.70
	if _balanced_lair != null and is_instance_valid(_balanced_lair):
		if not bool(_balanced_lair.alive):
			_begin_collect(main_node, _balanced_lair)
			_balanced_lair = null
			return
		if elapsed < _balanced_lair_until and elapsed < sim_seconds * 0.72 and goblins.size() >= 11 and hpr >= 0.60:
			_set_goal(main_node, "lair", _balanced_lair_standoff, _balanced_lair)
			return
		if bool(_balanced_lair.alive):
			_skipped_lairs[int(_balanced_lair.lair_id)] = elapsed + 120.0
		_balanced_lair = null
	if not fallback and _lair_attempts < 2 and elapsed >= 170.0 and goblins.size() >= 12 			and int(cc.get("combat", 0)) >= 5 and hpr >= 0.70:
		var best: Node = _pick_lair_goal(main_node, kpos, lairs, 1000.0, 450.0)
		if best != null:
			_lair_attempts += 1
			_balanced_lair = best
			_balanced_lair_until = elapsed + 32.0
			_balanced_lair_standoff = _standoff_point(main_node, best, kpos, 380.0)
			_set_goal(main_node, "lair", _balanced_lair_standoff, best)
			return
	if fallback or (elapsed >= _min_push_time() and _is_ready_to_push(main_node, goblins, kpos)):
		_balanced_lair = null
		_set_goal(main_node, "finish", _finish_world)
		return
	_march_toward_portal(main_node, kpos)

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
	if _goal_kind == "hold":
		if bool(king.has_target):
			king.clear_target()
		return
	if long_run:
		if bool(king.under_attack_timer > 0.0) or _enemy_within(main_node, kpos, 300.0) or _enemies_within_count(main_node, kpos, 420.0) >= 3:
			if bool(king.has_target):
				king.clear_target()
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
		if long_run and _goal_pos.distance_to(_finish_world) <= 160.0:
			if bool(king.has_target):
				king.clear_target()
			return
		if not bool(king.has_target) and kpos.distance_to(_goal_pos) > 32.0:
			_set_king_target(main_node, _goal_pos)
		return
	if mode != "aggressive" or long_run:
		# Без пауз между waypoint'ами: как только король почти у текущей цели — сразу следующая точка.
		if bool(king.has_target) and kpos.distance_to(king.target_position) > 56.0:
			return
		while _route_idx < _route.size() - 1 and kpos.distance_to(_cell_world(_route[_route_idx])) <= 56.0:
			_route_idx += 1
		var wp_idx: int = _pick_stealth_waypoint(main_node, kpos, _route_idx)
		if wp_idx < _route_idx:
			wp_idx = _route_idx
		if wp_idx >= _route.size():
			wp_idx = _route.size() - 1
		_route_idx = wp_idx
		var wp_world: Vector2 = _cell_world(_route[_route_idx])
		if kpos.distance_to(wp_world) <= 44.0 and _route_idx >= _route.size() - 1:
			if _goal_kind == "finish" and kpos.distance_to(_finish_world) > 24.0 and not long_run:
				_set_king_target(main_node, _finish_world)
			elif _goal_kind.begins_with("exp_") and kpos.distance_to(_goal_pos) > 12.0:
				_set_king_target(main_node, _goal_pos)
			return
		if long_run and wp_world.distance_to(_finish_world) < 160.0:
			if bool(king.has_target):
				king.clear_target()
			return
		if kpos.distance_to(wp_world) > 4.0 and not _set_king_target(main_node, wp_world):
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
# Поддержка: еда, барабан, флаг сбора, найм, улучшения, награды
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
	if not long_run:
		need_food = (low_count >= 2 and elapsed > 2.0) or (low_count > 0 and avg_mot < 45.0) or (attached > 0 and carrier_min < 50.0) or avg_mot < 35.0
	var need_drum: bool = (moving and carrier_min < 90.0) or (not moving and low_count >= 2 and avg_mot < 75.0 and elapsed > 1.0)
	var hire_guard: int = 0
	if long_run:
		var cap_n: int = 20 if mode == "aggressive" else (18 if mode == "balanced" else 15)
		if goblins.size() < cap_n:
			hire_guard = 14
		if mode != "aggressive":
			var rich: bool = elapsed > 180.0 and goblins.size() >= 12 and gold >= 120
			need_food = (attached > 0 and carrier_min < 45.0) or avg_mot < 30.0
			need_drum = (moving and carrier_min < (75.0 if rich else 55.0)) or (not moving and low_count >= 3 and avg_mot < (70.0 if rich else 55.0) and elapsed > 1.0)

	# --- 1) Еда / барабан ---
	var cd_food: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.FOOD, 0.0))
	var active_food: int = _count_active(main_node, Stimulus.StimulusType.FOOD)
	if need_food and cd_food <= 0.0 and active_food < 2 and gold >= 4 + hire_guard:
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
			if long_run:
				var fspent: int = before - int(main_node.gold)
				_bot_counters["bot_stim_gold_spent"] = int(_bot_counters.get("bot_stim_gold_spent", 0)) + fspent
				_bot_counters["bot_stim_food_gold"] = int(_bot_counters.get("bot_stim_food_gold", 0)) + fspent
			gold = int(main_node.gold)
		cd_food = float(main_node.stim_cd_left.get(Stimulus.StimulusType.FOOD, 0.0))
		active_food = _count_active(main_node, Stimulus.StimulusType.FOOD)

	var cd_drum: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.DRUM, 0.0))
	var active_drum: int = _count_active(main_node, Stimulus.StimulusType.DRUM)
	var drum_gold_min: int = 6 if carrier_min < 60.0 else 10
	if need_drum and cd_drum <= 0.0 and active_drum < 2 and gold >= drum_gold_min + hire_guard:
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
			if long_run:
				var dspent: int = before2 - int(main_node.gold)
				_bot_counters["bot_stim_gold_spent"] = int(_bot_counters.get("bot_stim_gold_spent", 0)) + dspent
				_bot_counters["bot_stim_drum_gold"] = int(_bot_counters.get("bot_stim_drum_gold", 0)) + dspent
			gold = int(main_node.gold)
		active_drum = _count_active(main_node, Stimulus.StimulusType.DRUM)

	# --- 1.5) Флаг сбора у короля на стоянке/в обороне: собирает отряд под волной ---
	if not long_run and (bool(king.under_attack_timer > 0.0) or _camp_active or _goal_kind == "hold"):
		var cd_flag: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.WHIP, 0.0))
		if cd_flag <= 0.0 and goblins.size() >= 5 and gold >= 3:
			var active_flag: Node2D = null
			for s: Variant in main_node.stimuli:
				if is_instance_valid(s) and not ("taken" in s and bool(s.taken)) \
						and "stimulus_type" in s and int(s.stimulus_type) == int(Stimulus.StimulusType.WHIP):
					active_flag = s as Node2D
					break
			var need_flag: bool = active_flag == null or active_flag.global_position.distance_to(kpos) > 90.0
			if need_flag:
				var before_f: int = gold
				main_node._place_stimulus_at(kpos, Stimulus.StimulusType.WHIP)
				if int(main_node.gold) < before_f:
					_bot_counters["bot_collect_flag"] = int(_bot_counters.get("bot_collect_flag", 0)) + 1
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
	if long_run:
		gold = int(main_node.gold)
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
	var qn: int = int(main_node.revive_queue_size()) if main_node.has_method("revive_queue_size") else 0
	# Очередь оживления последовательная: бот не ставит нового, пока идёт текущий.
	if qn > 0:
		return
	var target_cap: int = 20 if mode != "stealth" else 14
	if not long_run:
		target_cap = 20 if mode == "aggressive" else (18 if mode == "balanced" else 16)
	if _alive_goblins(main_node).size() + qn >= target_cap:
		return
	# выбираем самого сильного/дешёвого из доступных с запасом на еду
	var idx: int = -1
	var best_level: int = -1
	var reserve: int = 4
	if not long_run:
		reserve = 2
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
	if mode == "stealth" and gold < 10 and long_run:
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
	if long_run:
		if mode == "aggressive":
			if warriors < 2 and gold >= cost_w + reserve:
				return int(Goblin.GoblinType.WARRIOR)
			if drummers < 1 and size >= 10 and gold >= cost_d + reserve:
				return int(Goblin.GoblinType.DRUMMER)
		elif mode in ["balanced", "stealth"]:
			var cap_l: int = 18 if mode == "balanced" else 15
			if size >= cap_l:
				return -1
			if warriors < 2 and gold >= cost_w + reserve:
				return int(Goblin.GoblinType.WARRIOR)
			if drummers < 1 and size >= 10 and gold >= cost_d + reserve:
				return int(Goblin.GoblinType.DRUMMER)
			if archers < 1 and warriors >= 1 and gold >= cost_a + reserve:
				return int(Goblin.GoblinType.ARCHER)
			if carriers < 2 and size >= 9 and gold >= cost_c + reserve:
				return int(Goblin.GoblinType.CARRIER)
			if warriors < 3 and gold >= cost_w + reserve:
				return int(Goblin.GoblinType.WARRIOR)
			if drummers < 2 and size >= 14 and gold >= cost_d + reserve and (warriors + archers) >= 6:
				return int(Goblin.GoblinType.DRUMMER)
			var lo: Array[int] = []
			if warriors <= archers:
				lo = [int(Goblin.GoblinType.WARRIOR), int(Goblin.GoblinType.ARCHER), int(Goblin.GoblinType.PEON)]
			else:
				lo = [int(Goblin.GoblinType.ARCHER), int(Goblin.GoblinType.WARRIOR), int(Goblin.GoblinType.PEON)]
			for lt: int in lo:
				if gold >= int(main_node.goblin_spawn_costs.get(lt, 99)) + reserve:
					return lt
			return -1
	if carriers < 2 and size >= 7 and gold >= cost_c + reserve:
		return int(Goblin.GoblinType.CARRIER)
	if mode == "stealth":
		if warriors < 2 and gold >= cost_w + reserve:
			return int(Goblin.GoblinType.WARRIOR)
		if drummers == 0 and size >= 9 and gold >= cost_d + reserve:
			return int(Goblin.GoblinType.DRUMMER)
		if archers < 2 and warriors >= 2 and gold >= cost_a + reserve:
			return int(Goblin.GoblinType.ARCHER)
		if carriers < 2 and size >= 8 and gold >= cost_c + reserve:
			return int(Goblin.GoblinType.CARRIER)
		if (warriors + archers) < int(ceil(float(size) * 0.45)) or warriors <= archers:
			if gold >= cost_w + reserve:
				return int(Goblin.GoblinType.WARRIOR)
			if gold >= cost_a + reserve:
				return int(Goblin.GoblinType.ARCHER)
		if peons < 1 and gold >= cost_p + reserve:
			return int(Goblin.GoblinType.PEON)
		for t: int in [int(Goblin.GoblinType.WARRIOR), int(Goblin.GoblinType.ARCHER), int(Goblin.GoblinType.PEON)]:
			if gold >= int(main_node.goblin_spawn_costs.get(t, 99)) + reserve:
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
	var max_n: int = 20 if mode == "aggressive" else (18 if mode == "balanced" else 16)
	if long_run:
		max_n = 20 if mode == "aggressive" else (18 if mode == "balanced" else 15)
	if goblins.size() >= max_n:
		return
	var reserve: int = 6 if mode == "aggressive" else (6 if mode == "balanced" else 8)
	if not long_run:
		reserve = 6 if mode == "aggressive" else 5
	if long_run:
		reserve = 6 if mode == "aggressive" else 4
	var t: int = _pick_hire_type(main_node, goblins, gold, reserve)
	if t < 0:
		return
	var king = main_node.king
	if long_run and bool(king.under_attack_timer > 0.0):
		var c_chk: int = int(main_node.goblin_spawn_costs.get(t, 12))
		if gold < c_chk + 12:
			return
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
	# P6 (согласовано с gamedev-analyst и ai-tuner): все режимы сначала берут выживаемость (padded_litter).
	var order: Array[String] = ["padded_litter", "royal_coin_purse", "hearty_stew_pot", "reinforced_straps", "war_drum_skin", "royal_banner", "iron_frame", "watchtower", "trade_charter", "apothecary_patent", "forge_patent", "royal_warrant"]
	var reserve: int = 8 if mode == "aggressive" else 12
	if long_run:
		order = ["padded_litter", "royal_coin_purse", "iron_frame", "watchtower", "hearty_stew_pot", "royal_banner", "guardian_plate", "guardian_arrows", "repair_kit", "reinforced_straps", "war_drum_skin", "trade_charter", "apothecary_patent", "forge_patent", "royal_warrant"]
		reserve = 4
	for id: String in order:
		if not bool(main_node._can_buy_king_upgrade(id)):
			continue
		var cost: int = int(main_node.king_upgrade_cost(id))
		if int(main_node.gold) < cost + reserve:
			return
		main_node._buy_king_upgrade(id)
		_bot_counters["bot_upgrade"] = int(_bot_counters.get("bot_upgrade", 0)) + 1
		_bot_counters["bot_upgrade_" + id] = int(_bot_counters.get("bot_upgrade_" + id, 0)) + 1
		return

func _mode_extras(main_node: Node, gold: int, goblins: Array, kpos: Vector2, moving: bool, carrier_min: float, attached: int, needed: int) -> void:
	var exp_mode: bool = ("objective_mode" in main_node) and str(main_node.objective_mode) == "expedition"
	var cd_b: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.BOUNTY, 0.0))
	var active_b: int = _count_active(main_node, Stimulus.StimulusType.BOUNTY)
	# --- награда за врага ---
	var enemy_target: Node = null
	var bounty_ok_long: bool = (not long_run) or (elapsed >= 120.0 and gold >= 8 + 18)
	if mode == "aggressive":
		enemy_target = _nearest_enemy(main_node, kpos, 480.0)
		if enemy_target != null and gold >= 8 + 10 and cd_b <= 0.0 and active_b < 4 and not _has_bounty_on_enemy(main_node, enemy_target) and bounty_ok_long:
			var before: int = gold
			main_node._place_attack_bounty_at(enemy_target.global_position)
			if before - int(main_node.gold) >= 8:
				_bot_counters["bot_bounty_enemy"] = int(_bot_counters.get("bot_bounty_enemy", 0)) + 1
				if long_run:
					var bsp: int = before - int(main_node.gold)
					_bot_counters["bot_stim_gold_spent"] = int(_bot_counters.get("bot_stim_gold_spent", 0)) + bsp
					_bot_counters["bot_stim_bounty_gold"] = int(_bot_counters.get("bot_stim_bounty_gold", 0)) + bsp
			gold = int(main_node.gold)
	elif mode == "balanced":
		var under: bool = bool(main_node.king.under_attack_timer > 0.0)
		enemy_target = _nearest_enemy(main_node, kpos, 260.0 if under else 360.0)
		var need_gold: int = 18 if under else 30
		if goblins.size() < 11 and not under:
			enemy_target = null
		if enemy_target != null and gold >= need_gold and cd_b <= 0.0 and active_b < 4 and not _has_bounty_on_enemy(main_node, enemy_target) and bounty_ok_long:
			var before2: int = gold
			main_node._place_attack_bounty_at(enemy_target.global_position)
			if before2 - int(main_node.gold) >= 8:
				_bot_counters["bot_bounty_enemy"] = int(_bot_counters.get("bot_bounty_enemy", 0)) + 1
				if long_run:
					var bsp2: int = before2 - int(main_node.gold)
					_bot_counters["bot_stim_gold_spent"] = int(_bot_counters.get("bot_stim_gold_spent", 0)) + bsp2
					_bot_counters["bot_stim_bounty_gold"] = int(_bot_counters.get("bot_stim_bounty_gold", 0)) + bsp2
			gold = int(main_node.gold)
	else:
		if bool(main_node.king.under_attack_timer > 0.0):
			enemy_target = _nearest_enemy(main_node, kpos, 240.0)
			if enemy_target != null and gold >= 16 and cd_b <= 0.0 and active_b < 2 and not _has_bounty_on_enemy(main_node, enemy_target) and bounty_ok_long:
				var before3: int = gold
				main_node._place_attack_bounty_at(enemy_target.global_position)
				if before3 - int(main_node.gold) >= 8:
					_bot_counters["bot_bounty_enemy"] = int(_bot_counters.get("bot_bounty_enemy", 0)) + 1
					if long_run:
						var bsp3: int = before3 - int(main_node.gold)
						_bot_counters["bot_stim_gold_spent"] = int(_bot_counters.get("bot_stim_gold_spent", 0)) + bsp3
						_bot_counters["bot_stim_bounty_gold"] = int(_bot_counters.get("bot_stim_bounty_gold", 0)) + bsp3
				gold = int(main_node.gold)

	# --- флаги разведки (честные: впереди на маршруте, далеко от короля, достижимые) ---
	var explore_limit: int = (1 if mode in ["aggressive", "balanced"] else 0) if not exp_mode else 0
	if long_run and mode == "stealth":
		explore_limit = 0
	if explore_limit > 0:
		var cd_e: float = float(main_node.stim_cd_left.get(Stimulus.StimulusType.EXPLORE, 0.0))
		var active_e: int = _count_active(main_node, Stimulus.StimulusType.EXPLORE)
		var need_gold_e: int = 20 if mode == "aggressive" else 30
		var moving_far: bool = bool(main_node.king.has_target) and kpos.distance_to(main_node.king.target_position) > 500.0
		var explore_long_ok: bool = (not long_run) or (elapsed >= 180.0 and gold >= 44 and active_e == 0 and not _enemy_within(main_node, kpos, 400.0))
		if gold >= need_gold_e and cd_e <= 0.0 and active_e < explore_limit and moving_far and (elapsed - _last_explore_time) >= 30.0 and explore_long_ok:
			var to_t: Vector2 = main_node.king.target_position - kpos
			var ahead: Vector2 = kpos + to_t.normalized() * 300.0
			if ahead.distance_to(kpos) >= 260.0:
				ahead = _snap_pos(ahead)
				var path_ok: bool = true
				if main_node.map.has_method("get_path_world"):
					var ep: PackedVector2Array = main_node.map.get_path_world(kpos, ahead)
					path_ok = not ep.is_empty() and ep[ep.size() - 1].distance_to(ahead) <= float(main_node.map.tile_size) + 4.0
				if path_ok and main_node.map.has_method("same_component"):
					path_ok = main_node.map.same_component(kpos, ahead)
				if path_ok:
					var before_e: int = gold
					main_node._place_explore_reward_at(ahead)
					if before_e - int(main_node.gold) >= 5:
						_bot_counters["bot_explore"] = int(_bot_counters.get("bot_explore", 0)) + 1
						if long_run:
							var esp: int = before_e - int(main_node.gold)
							_bot_counters["bot_stim_gold_spent"] = int(_bot_counters.get("bot_stim_gold_spent", 0)) + esp
							_bot_counters["bot_stim_explore_gold"] = int(_bot_counters.get("bot_stim_explore_gold", 0)) + esp
						_last_explore_time = elapsed
					gold = int(main_node.gold)

	# --- оппортунистический грабёж деревни (все режимы, с кулдауном и капом злости) ---
	var raid_min_n: int = 10 if mode == "aggressive" else 11
	var raid_min_gold: int = 12 if mode == "aggressive" else 15
	var raid_anger_cap: int = 75 if mode == "aggressive" else 60
	var raid_radius: float = 450.0 if mode == "aggressive" else 500.0
	var raid_ready: bool = not exp_mode and elapsed < sim_seconds * 0.75 and goblins.size() >= raid_min_n \
		and gold >= raid_min_gold and int(main_node.human_anger) <= raid_anger_cap and elapsed - _last_raid_at >= 90.0
	if raid_ready:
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
				if kpos.distance_to((v as Node2D).global_position) <= raid_radius:
					var before_r: int = gold
					if main_node.has_method("command_village_raid_at"):
						main_node.command_village_raid_at((v as Node2D).global_position)
					else:
						main_node._place_attack_bounty_at((v as Node2D).global_position)
					if int(main_node.gold) < before_r:
						_bot_counters["bot_village_raid"] = int(_bot_counters.get("bot_village_raid", 0)) + 1
						_last_raid_at = elapsed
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
	var kx: float = 0.0
	var ky: float = 0.0
	var tx: float = 0.0
	var ty: float = 0.0
	var thp: int = 0
	if main_node.king != null and is_instance_valid(main_node.king):
		kx = snappedf(main_node.king.global_position.x, 0.1)
		ky = snappedf(main_node.king.global_position.y, 0.1)
		if "has_target" in main_node.king and bool(main_node.king.has_target) and "target_position" in main_node.king:
			tx = snappedf(main_node.king.target_position.x, 0.1)
			ty = snappedf(main_node.king.target_position.y, 0.1)
		if "hp" in main_node.king:
			thp = int(main_node.king.hp)
	var pressure_now: int = int(main_node.world_pressure_level) if ("world_pressure_level" in main_node) else 0
	if pressure_now > _max_pressure_level:
		_max_pressure_level = pressure_now
	if thp > 0 and thp < _king_hp_min:
		_king_hp_min = thp
	var kt: bool = false
	var ca: int = 0
	var cn: int = 0
	if main_node.king != null and is_instance_valid(main_node.king):
		if "has_target" in main_node.king:
			kt = bool(main_node.king.has_target)
		if "attached_carriers" in main_node.king:
			ca = int(main_node.king.attached_carriers)
		if "carriers_needed" in main_node.king:
			cn = int(main_node.king.carriers_needed)
	var keys_now: int = 0
	if "expedition" in main_node and main_node.expedition != null and is_instance_valid(main_node.expedition) and "keys_collected" in main_node.expedition:
		keys_now = int(main_node.expedition.keys_collected)
	elif "sim_stats" in main_node:
		keys_now = int(main_node.sim_stats.get("key_fragments_collected", 0))
	var sample_entry: Dictionary = {"t": snappedf(elapsed, 0.1), "g": g_states, "e": e_states, "g_alive": goblins.size(), "e_alive": enemies.size(), "kx": kx, "ky": ky, "kt": kt, "tx": tx, "ty": ty, "khp": thp, "p": pressure_now, "ca": ca, "cn": cn, "keys": keys_now}
	if long_run:
		var lairs_alive: int = 0
		for l: Variant in main_node.lairs:
			if is_instance_valid(l) and bool(l.alive):
				lairs_alive += 1
		sample_entry["la"] = lairs_alive
		sample_entry["lp"] = _long_phase
	_timeline.append(sample_entry)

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
		var tree_learned: int = int(g.tree_learned_count()) if g.has_method("tree_learned_count") else 0
		var tree_total: int = int(TalentTreesScript.total_nodes(int(g.goblin_type))) if "goblin_type" in g else 0
		var tree_maxed: bool = bool(g.tree_maxed()) if g.has_method("tree_maxed") else false
		goblin_rows.append({
			"name": str(g.goblin_name),
			"level": int(g.level),
			"tree_learned": tree_learned if long_run else null,
			"tree_total": tree_total if long_run else null,
			"tree_maxed": tree_maxed if long_run else null,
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
	var src_decisions: Array = main_node.decision_log if "decision_log" in main_node else []
	# Экспортируем не более 1500 последних решений; osc считаем по полному журналу без копирования.
	var decisions: Array = src_decisions if src_decisions.size() <= 1500 else src_decisions.slice(src_decisions.size() - 1500, src_decisions.size())
	var osc_metrics: Dictionary = RunMetrics.compute_osc_metrics(src_decisions)
	var world_events: Array = main_node.world_event_log if "world_event_log" in main_node else []
	var dec_total: int = int(main_node.total_decisions_recorded) if "total_decisions_recorded" in main_node else src_decisions.size()
	var we_total: int = int(main_node.total_world_events_recorded) if "total_world_events_recorded" in main_node else world_events.size()
	var counters: Dictionary = {}
	if "sim_stats" in main_node:
		for k: Variant in main_node.sim_stats.keys():
			counters[k] = main_node.sim_stats[k]
	for bk: Variant in _bot_counters.keys():
		counters[bk] = _bot_counters[bk]
	counters["bot_lairs_destroyed"] = destroyed
	counters["bot_lair_progress"] = float(destroyed) / float(maxi(1, lairs_total))
	var world_time_end: float = float(main_node._world_time) if main_node != null and ("_world_time" in main_node) else elapsed
	var config := {
		"sim_seconds": sim_seconds,
		"seconds_requested": requested_seconds,
		"seconds_active": active_seconds,
		"ended_reason": ended_reason,
		"scenario": scenario,
		"seed": seed_val,
		"sim_hz": 60.0,
		"fixed_fps": fixed_fps,
		"world_time_end": world_time_end,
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
		"world_time_end": world_time_end,
		"seconds_requested": requested_seconds,
		"ended_reason": ended_reason,
		"goblins_alive": goblins_alive,
		"enemies_alive": enemies_alive,
		"gold": int(main_node.gold),
		"king_hp_min": _king_hp_min if _king_hp_min < 999999 else (int(main_node.king.hp) if main_node.king != null else 0),
		"pressure_level_end": int(main_node.world_pressure_level) if ("world_pressure_level" in main_node) else 0,
		"max_pressure_level": _max_pressure_level,
		"win_reason": str(main_node.last_win_reason) if ("last_win_reason" in main_node) else "",
		"lose_reason": str(main_node.last_lose_reason) if ("last_lose_reason" in main_node) else "",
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
