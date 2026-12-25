extends SceneTree

# Серия автоматических слепых прогонов по N сидам.
# Контроллер видит только наблюдаемые данные (король, золото, гоблины, ближайшие враги/логова)
# и не читает внутренности карты (стены, биомы, позиции дальних логов).
# Запуск:
#   godot --headless --path . -s res://tests/blind_batch.gd -- \
#       --count=10 --start-seed=101 --sim-seconds=240 --policy-tree=1
# Вывод: строки [BLIND_BATCH] по сидам и итоговая [BLIND_BATCH_JSON].

const Goblin = preload("res://scripts/goblin.gd")
const Stimulus = preload("res://scripts/stimulus.gd")

var count: int = 10
var start_seed: int = 101
var sim_seconds: float = 240.0
var policy_tree: bool = true
var fog_radius: float = 420.0
var verbose: bool = false

func _get_arg(name: String, default_val: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.split("=", true, 1)[1]
	var env := OS.get_environment(name.to_upper())
	if env != "":
		return env
	return default_val

func _init() -> void:
	count = int(_get_arg("count", "10"))
	start_seed = int(_get_arg("start-seed", "101"))
	sim_seconds = float(_get_arg("sim-seconds", "240"))
	policy_tree = _get_arg("policy-tree", "1") in ["1", "true", "yes"]
	fog_radius = float(_get_arg("fog-radius", "420"))
	verbose = _get_arg("verbose", "0") in ["1", "true", "yes"]
	print("[BLIND_BATCH] start count=%d start_seed=%d sim_seconds=%.0f policy_tree=%s" % [count, start_seed, sim_seconds, str(policy_tree)])
	var results: Array = []
	for i in range(count):
		var res: Dictionary = await _run_seed(start_seed + i)
		results.append(res)
	var wins: int = 0
	var score_sum: float = 0.0
	var time_sum: float = 0.0
	var hp_sum: float = 0.0
	var alive_sum: float = 0.0
	for r: Dictionary in results:
		if str(r.get("phase", "")) == "WON":
			wins += 1
		score_sum += float(r.get("campaign_score", 0.0))
		time_sum += float(r.get("time", 0.0))
		hp_sum += float(r.get("king_hp", 0.0))
		alive_sum += float(r.get("goblins_alive", 0.0))
	var n: float = float(maxi(1, results.size()))
	var summary := {
		"count": results.size(),
		"start_seed": start_seed,
		"sim_seconds": sim_seconds,
		"policy_tree": policy_tree,
		"wins": wins,
		"win_rate": float(wins) / n,
		"avg_time": time_sum / n,
		"avg_king_hp": hp_sum / n,
		"avg_goblins_alive": alive_sum / n,
		"avg_campaign_score": score_sum / n,
		"results": results,
	}
	print("[BLIND_BATCH_JSON] " + JSON.stringify(summary))
	quit(0)

func _run_seed(seed_val: int) -> Dictionary:
	seed(seed_val)
	var packed = load("res://scenes/Main.tscn")
	var main = packed.instantiate()
	main.start_seed = seed_val
	main.run_source = "sim"
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame
	main.policy_tree_enabled = policy_tree
	# При --fixed-fps 60 шаг фиксирован (детерминированно); иначе калибруем time_scale.
	var fixed_fps: bool = false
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

	var ctrl := {
		"dir_idx": 0,
		"last_pos": main.king.global_position,
		"stuck_t": 0.0,
		"acc": 0.0,
		"hires": 0,
		"foods": 0,
		"tick": 0,
	}
	var elapsed: float = 0.0
	var dt: float = 1.0 / 60.0
	var next_dbg: float = 20.0
	while elapsed < sim_seconds and int(main.phase) == 0:
		await process_frame
		elapsed += dt
		if verbose and elapsed >= next_dbg:
			next_dbg += 20.0
			var st: Dictionary = {}
			for g: Variant in main.get_goblins():
				if is_instance_valid(g):
					var k: String = str(int(g.state))
					st[k] = int(st.get(k, 0)) + 1
			print("[BLIND_DBG] t=%.0f king=(%.0f,%.0f) hp=%d carriers=%d/%d has_target=%s gold=%d goblins=%d states=%s" % [
				elapsed, main.king.global_position.x, main.king.global_position.y,
				int(main.king.hp), int(main.king.attached_carriers), int(main.king.carriers_needed),
				str(main.king.has_target), int(main.gold), main.get_goblins().size(), str(st)
			])
		ctrl["acc"] = float(ctrl["acc"]) + dt
		if float(ctrl["acc"]) >= 0.2:
			ctrl["acc"] = 0.0
			_controller_step(main, ctrl)

	var goblins_alive: int = main.get_goblins().size()
	var spawned_total: int = int(main.sim_stats.get("goblin_spawned", goblins_alive))
	var destroyed: int = 0
	var lairs_total: int = 0
	for l: Variant in main.lairs:
		lairs_total += 1
		if not is_instance_valid(l) or not l.alive:
			destroyed += 1
	var phase_name: String = ["PLAYING", "WON", "LOST"][clampi(int(main.phase), 0, 2)]
	var survival: float = float(goblins_alive) / float(maxi(1, spawned_total))
	var lair_ratio: float = float(destroyed) / float(maxi(1, lairs_total))
	var res := {
		"seed": seed_val,
		"phase": phase_name,
		"time": elapsed,
		"king_hp": int(main.king.hp) if main.king != null else 0,
		"king_x": float(main.king.global_position.x) if main.king != null else 0.0,
		"king_y": float(main.king.global_position.y) if main.king != null else 0.0,
		"gold": int(main.gold),
		"goblins_alive": goblins_alive,
		"goblins_total_spawned": spawned_total,
		"lairs_destroyed": destroyed,
		"lairs_initial": lairs_total,
		"pressure_level": int(main.world_pressure_level),
		"hires": int(ctrl["hires"]),
		"foods_placed": int(ctrl["foods"]),
		"campaign_score": (1.0 if phase_name == "WON" else 0.0) * 0.5 + survival * 0.3 + lair_ratio * 0.2,
	}
	print("[BLIND_BATCH] seed=%d phase=%s t=%.0f king_hp=%d alive=%d/%d lairs=%d/%d score=%.3f" % [
		seed_val, phase_name, elapsed, int(res["king_hp"]), goblins_alive, spawned_total,
		destroyed, lairs_total, float(res["campaign_score"])
	])
	main.queue_free()
	await process_frame
	return res

func _controller_step(main: Node, ctrl: Dictionary) -> void:
	var king: Node = main.king
	if king == null or not is_instance_valid(king):
		return
	ctrl["tick"] = int(ctrl["tick"]) + 1
	var slow_step: bool = (int(ctrl["tick"]) % 5) == 0
	var kpos: Vector2 = king.global_position
	var gold: int = int(main.gold)
	var goblins: Array = main.get_goblins()
	if slow_step:
		_controller_economy(main, ctrl, kpos, gold, goblins)
	# 4) Движение к финишу: цель в юго-восточном углу карты; при застревании меняем направление.
	if not king.has_target:
		_set_next_waypoint(main, ctrl, kpos)
	else:
		if kpos.distance_to(ctrl["last_pos"]) > 25.0:
			ctrl["last_pos"] = kpos
			ctrl["stuck_t"] = 0.0
		else:
			ctrl["stuck_t"] = float(ctrl["stuck_t"]) + 0.2
		if float(ctrl["stuck_t"]) >= 5.0:
			_set_next_waypoint(main, ctrl, kpos)

func _controller_economy(main: Node, ctrl: Dictionary, kpos: Vector2, gold: int, goblins: Array) -> void:
	var king: Node = main.king
	if king == null or not is_instance_valid(king):
		return
	# 1) Найм: расширяем отряд, пока есть золото на воинов (оставляем запас на еду).
	if goblins.size() < 10 and gold >= 18:
		if main._try_spawn_goblin_paid(Goblin.GoblinType.WARRIOR, kpos + Vector2(randf_range(-18, 18), randf_range(-18, 18))):
			ctrl["hires"] = int(ctrl["hires"]) + 1
	# 2) Еда и барабан, если гоблины теряют мотивацию / не хватает носильщиков.
	var low_motiv: bool = false
	for g: Variant in goblins:
		if not is_instance_valid(g):
			continue
		if float(g.carry_motivation) < 40.0:
			low_motiv = true
			break
	var food_near: int = 0
	var drum_near: int = 0
	for s: Variant in main.get_stimuli("food"):
		if is_instance_valid(s) and s.global_position.distance_to(kpos) < 220.0:
			food_near += 1
	for s: Variant in main.get_stimuli("drum"):
		if is_instance_valid(s) and s.global_position.distance_to(kpos) < 260.0:
			drum_near += 1
	if low_motiv and gold >= 4 and food_near < 2:
		var handles: Array = main.king.get_handle_world_positions()
		if handles.size() > 0:
			var hpos: Vector2 = handles[int(ctrl["foods"]) % handles.size()]
			main._place_stimulus_at(hpos, Stimulus.StimulusType.FOOD)
			ctrl["foods"] = int(ctrl["foods"]) + 1
	if (low_motiv or int(king.attached_carriers) < int(king.carriers_needed)) and gold >= 12 and drum_near == 0:
		main._place_stimulus_at(kpos, Stimulus.StimulusType.DRUM)
	# 3) Награда за ближайшего видимого врага, если король под атакой.
	if bool(king.under_attack_timer > 0.0) and gold >= 14:
		var best_e: Node2D = null
		var best_d: float = fog_radius
		for e: Variant in main.get_enemies():
			if not is_instance_valid(e) or not e.alive:
				continue
			var de: float = kpos.distance_to(e.global_position)
			if de < best_d:
				best_d = de
				best_e = e
		if best_e != null:
			main._place_attack_bounty_at(best_e.global_position)

func _set_next_waypoint(main: Node, ctrl: Dictionary, kpos: Vector2) -> void:
	# Цель — финишный угол карты (как видимый маркер ФИНИШ у игрока).
	# При недоступности перебираем компасные направления; карта не читается.
	var dirs: Array[Vector2] = [
		Vector2(520, 360), Vector2(0, 520), Vector2(520, 0), Vector2(520, 360),
		Vector2(360, -280), Vector2(-280, 420), Vector2(520, 0), Vector2(0, 520),
	]
	var max_x: float = float(main.map_width * main.tile_size - 32)
	var max_y: float = float(main.map_height * main.tile_size - 32)
	main._set_target_at(Vector2(max_x - 112.0, max_y - 112.0))
	if main.king.has_target:
		ctrl["stuck_t"] = 0.0
		ctrl["last_pos"] = kpos
		return
	for _try in range(dirs.size()):
		var idx: int = int(ctrl["dir_idx"]) % dirs.size()
		ctrl["dir_idx"] = int(ctrl["dir_idx"]) + 1
		var target: Vector2 = kpos + dirs[idx]
		target.x = clampf(target.x, 32.0, max_x)
		target.y = clampf(target.y, 32.0, max_y)
		main._set_target_at(target)
		if main.king.has_target:
			break
	ctrl["stuck_t"] = 0.0
	ctrl["last_pos"] = kpos
