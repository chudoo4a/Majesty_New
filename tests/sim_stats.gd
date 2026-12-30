extends SceneTree

const RunMetrics = preload("res://scripts/run_metrics.gd")

# Headless behavior simulation / stats collector.
# Run:
#   godot4 --headless --path . -s tests/sim_stats.gd
# Optional env vars:
#   SIM_SECONDS=60 SIM_SEED=123 SIM_SCENARIO=escort

var sim_seconds: float = 60.0
var sim_seed: int = 12345
var scenario: String = "escort"

const CHOICE_ACTIONS := [
	"carry", "gold", "stone", "eat_food", "explore", "raid_village", "attack",
	"attack_lair", "escort", "follow_pack", "follow_warrior", "seek_ally", "rally",
	"wander", "idle", "collect_flag",
]

var _action_counts := {}
var _choice_action_counts := {}
var _peon_choice_action_counts := {}
var _intent_state_counts := {}
var _last_decision_total_seen: int = 0
var _throw_hits: int = 0
var _melee_hits: int = 0
var _path_fail_decisions: int = 0
var _anim_attack_range_violations: int = 0
var _attacking_anim_walk: int = 0
var _attacking_anim_strike: int = 0
var _peon_stones_sum: float = 0.0
var _peon_stone_samples: int = 0
var _state_counts := {}
var _enemy_state_counts := {}
var _samples := 0
var _timeline: Array = []
var _next_stim_at: float = 5.0
var _next_combat_at: float = 15.0
var _next_peace_stim_at: float = 5.0
var _next_lure_at: float = 2.0
var gold_lure_dist: float = 300.0
var assert_metrics: bool = false
var sim_hz: float = 60.0
var requested_seconds: float = 0.0
var active_seconds: float = 0.0
var ended_reason: String = "time_limit"
var fixed_fps_mode: bool = false
var world_time_start: float = 0.0
var world_time_total: float = 0.0
var elapsed_source: String = "world_clock"

func _get_arg(name: String, default_val: String) -> String:
	var env := OS.get_environment(name.to_upper())
	if env != "":
		return env
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.split("=", true, 1)[1]
	return default_val

var json_out := false

func _init() -> void:
	sim_seconds = float(_get_arg("sim-seconds", _get_arg("SIM_SECONDS", "30")))
	sim_seed = int(_get_arg("sim-seed", _get_arg("SIM_SEED", "12345")))
	scenario = _get_arg("sim-scenario", _get_arg("SIM_SCENARIO", "escort"))
	json_out = _get_arg("json", "0") in ["1","true","yes"]
	assert_metrics = _get_arg("assert-metrics", "0") in ["1","true","yes"]
	sim_hz = clampf(float(_get_arg("sim-hz", "60")), 10.0, 240.0)
	gold_lure_dist = float(_get_arg("sim-gold-dist", "300"))
	seed(sim_seed)
	print("[SIM] start seed=%d seconds=%.1f scenario=%s hz=%.0f" % [sim_seed, sim_seconds, scenario, sim_hz])

	var packed = load("res://scenes/Main.tscn")
	if packed == null:
		push_error("Cannot load Main.tscn")
		quit(1)
		return
	var main = packed.instantiate()
	main.start_seed = sim_seed
	main.configure_simulation(_get_arg("data-only", "1") in ["1", "true", "yes"])
	main.verbose_logs = _get_arg("verbose-logs", "0") in ["1", "true", "yes"]
	root.add_child(main)
	await process_frame
	await process_frame

	#Headless can run far faster than 60 FPS; calibrate time_scale so game delta tracks sim elapsed 1:1.
	# При --fixed-fps 60 шаг уже фиксирован — калибровка не нужна.
	# ВАЖНО: движковые флаги (--fixed-fps) не попадают в OS.get_cmdline_args(),
	# поэтому в headless-прогонах передавайте пользовательский --fixed-fps=60 после "--".
	var fixed_fps: bool = _get_arg("fixed-fps", "0") not in ["0", "false", "no", ""]
	if not fixed_fps:
		for a in OS.get_cmdline_args():
			if a == "--fixed-fps" or a.begins_with("--fixed-fps="):
				fixed_fps = true
				break
	fixed_fps_mode = fixed_fps
	if fixed_fps:
		# Быстрый режим: при --sim-hz=30 движковый шаг 1/60 масштабируется в 1/30,
		# а sim elapsed идёт тем же шагом 1/30 — кадров в 2 раза меньше.
		Engine.time_scale = 60.0 / sim_hz
	else:
		var t0 := Time.get_ticks_usec()
		await process_frame
		await process_frame
		var real_frame_s := float(Time.get_ticks_usec() - t0) / 2.0 / 1000000.0
		if real_frame_s > 0.00001:
			Engine.time_scale = clampf((1.0 / 60.0) / real_frame_s, 1.0, 120.0)

	# setup scenario
	if _get_arg("policy-tree", "0") in ["1", "true", "yes"]:
		main.policy_tree_enabled = true
	_apply_scenario(main)
	if main.has_method("record_world_event"):
		main.record_world_event("sim_start", {"scenario": scenario, "seed": sim_seed, "seconds": sim_seconds})

	requested_seconds = sim_seconds
	var elapsed := 0.0
	var last_elapsed := 0.0
	var sample_acc := 0.0
	var next_event := 5.0
	var dt: float = 1.0 / sim_hz
	var has_world_clock: bool = "_world_time" in main
	world_time_start = float(main._world_time) if has_world_clock else 0.0
	elapsed_source = "world_clock" if has_world_clock else "frame_dt"
	while elapsed < requested_seconds:
		# Не собираем состояния после завершения партии (победа/поражение).
		if not _sim_playing(main):
			ended_reason = "won" if int(main.phase) == 1 else "lost"
			break
		await process_frame
		# Время отчёта берём из мировых часов main, а не из счётчика кадров:
		# при любой калибровке time_scale длительность совпадает с игровым временем.
		if has_world_clock:
			elapsed = maxf(0.0, float(main._world_time) - world_time_start)
		else:
			elapsed += dt
		var step: float = maxf(0.0, elapsed - last_elapsed)
		last_elapsed = elapsed
		if not _sim_playing(main):
			ended_reason = "won" if int(main.phase) == 1 else "lost"
			break
		_collect_new_decisions(main)
		sample_acc += step
		if elapsed >= next_event:
			_scenario_events(main, elapsed)
			next_event += 10.0
		if sample_acc >= 1.0:
			sample_acc = 0.0
			_sample(main, elapsed)
	active_seconds = elapsed
	world_time_total = maxf(0.0, float(main._world_time) - world_time_start) if has_world_clock else elapsed

	_print_report(main, elapsed)
	var metrics_ok: bool = _assert_metrics(main, elapsed)
	quit(0 if metrics_ok else 1)


func _sim_playing(main: Node) -> bool:
	if main == null or not is_instance_valid(main):
		return false
	if main.has_method("is_sim_active"):
		return bool(main.is_sim_active())
	return int(main.phase) == 0


func _assert_metrics(main: Node, _elapsed: float) -> bool:
	if not assert_metrics:
		return true
	var st: Dictionary = main.sim_stats if "sim_stats" in main else {}
	var ok: bool = true
	if scenario == "mixed" and sim_seconds >= 60.0:
		var pax: int = int(st.get("enemy_passive_xp_tick", 0))
		var peace: int = int(st.get("enemy_peaceful_state_total", 0))
		var stuck: int = int(st.get("enemy_stuck_detected", 0))
		print("[SIM_ASSERT] passive_xp=%d (need>50) peaceful=%d (need>50) stuck=%d (need<5)" % [pax, peace, stuck])
		if pax <= 50:
			push_error("[SIM_ASSERT] enemy_passive_xp_tick <= 50")
			ok = false
		if peace <= 50:
			push_error("[SIM_ASSERT] enemy_peaceful_state_total <= 50")
			ok = false
		if stuck >= 5:
			push_error("[SIM_ASSERT] enemy_stuck_detected >= 5")
			ok = false
	if scenario == "village_raid" and sim_seconds >= 120.0:
		var v_spawned: int = int(st.get("villages_spawned", 0))
		var v_mob: int = int(st.get("village_mob_formed", 0))
		var v_loot: int = int(st.get("village_building_looted", 0))
		var v_looted: int = int(st.get("village_looted", 0))
		var anger: int = int(st.get("human_anger_added", 0))
		print("[SIM_ASSERT] villages=%d mob_formed=%d looted_parts=%d villages_looted=%d anger_added=%d" % [v_spawned, v_mob, v_loot, v_looted, anger])
		if v_spawned < 2:
			push_error("[SIM_ASSERT] villages_spawned < 2")
			ok = false
		if v_mob < 1:
			push_error("[SIM_ASSERT] village_mob_formed < 1")
			ok = false
		if v_loot < 1 or v_looted < 1:
			push_error("[SIM_ASSERT] village was not looted (parts=%d looted=%d)" % [v_loot, v_looted])
			ok = false
		if anger < 20:
			push_error("[SIM_ASSERT] human_anger_added < 20")
			ok = false
	if scenario == "punitive_expedition" and sim_seconds >= 120.0:
		var assumed: int = int(st.get("punitive_squad_approaching", 0))
		var called: int = int(st.get("punitive_squad_called", 0))
		var arrived: int = int(st.get("punitive_squad_arrived", 0))
		print("[SIM_ASSERT] punitive approaching=%d called=%d arrived=%d units_killed=%d" % [assumed, called, arrived, int(st.get("punitive_units_killed", 0))])
		if assumed < 1:
			push_error("[SIM_ASSERT] punitive_squad_approaching < 1")
			ok = false
		if called != 1:
			push_error("[SIM_ASSERT] punitive_squad_called != 1")
			ok = false
		if arrived < 1:
			push_error("[SIM_ASSERT] punitive_squad_arrived < 1")
			ok = false
	if scenario == "collection_flag" and sim_seconds >= 60.0:
		var cf_arr: int = int(st.get("collect_flag_arrived", 0))
		print("[SIM_ASSERT] collect_flag_arrived=%d (need>=5)" % cf_arr)
		if cf_arr < 5:
			push_error("[SIM_ASSERT] collect_flag_arrived < 5")
			ok = false
	print("[SIM_ASSERT] %s" % ("PASS" if ok else "FAIL"))
	return ok

func _apply_scenario(main: Node) -> void:
	# place king target to finish by default
	if main.king == null: return
	var start: Vector2 = main.king.global_position
	var target: Vector2 = main.map.grid_to_world(main.map.finish_cell) + Vector2(main.tile_size/2.0, main.tile_size/2.0)
	match scenario:
		"escort":
			main.king.set_target(target)
			if main.has_method("record_world_event"):
				main.record_world_event("set_target", {"x": target.x, "y": target.y, "source": "sim"})
		"idle":
			main.king.clear_target()
			if main.has_method("record_world_event"):
				main.record_world_event("clear_target", {"source": "sim"})
		"combat":
			main.king.clear_target()
			if main.has_method("record_world_event"):
				main.record_world_event("clear_target", {"source": "sim"})
			# spawn some rats near king
			for i in range(4):
				main._spawn_enemy(0, start + Vector2(120 + i*20, 20*i))
		"mixed":
			main.king.set_target(target)
			if main.has_method("record_world_event"):
				main.record_world_event("set_target", {"x": target.x, "y": target.y, "source": "sim"})
			for i in range(3):
				main._spawn_enemy(0, start + Vector2(160 + i*30, -40 + 30*i))
		"lair":
			main.king.clear_target()
			main.gold += 60
			for i in range(4):
				main._spawn_goblin(0, start + Vector2(randf_range(-40, 40), randf_range(-40, 40)))
			var lair: Node = _nearest_lair(main, start)
			if lair != null:
				main._place_attack_bounty_at(lair.global_position)
				if main.has_method("record_world_event"):
					main.record_world_event("sim_lair_target", {"lair_id": lair.lair_id, "type": lair.poi_type, "hp": lair.hp})
		"long_run":
			# Поздняя фаза часового прогона: проверяем капы, прокачку и стабильность
			main.world_pressure_level = 24
			main.king.set_target(target)
			if main.has_method("record_world_event"):
				main.record_world_event("sim_long_run", {"pressure": main.world_pressure_level, "cap": main.global_auto_enemy_cap(), "set_target": [target.x, target.y], "source": "sim"})
		"camp":
			# Стоянка: король стоит на месте, должны появиться палатки и крысы.
			main.king.clear_target()
			# Подранить пару гоблинов, чтобы палатки лечили.
			var gs: Array = main.get_goblins()
			for i in range(mini(2, gs.size())):
				if is_instance_valid(gs[i]):
					gs[i].hp = maxi(5, int(gs[i].max_hp * 0.35))
			if main.has_method("record_world_event"):
				main.record_world_event("sim_camp", {"source": "sim"})
		"village_raid":
			# P0: король стоит, ближайшая деревня помечается меткой грабежа.
			main.king.clear_target()
			if main.has_method("record_world_event"):
				main.record_world_event("sim_village_raid", {"source": "sim"})
			if main.has_method("get_villages"):
				var vs: Array = main.get_villages()
				var best_v: Node = null
				var best_d: float = 1e12
				for v: Variant in vs:
					if not is_instance_valid(v):
						continue
					var dv: float = start.distance_to((v as Node2D).global_position)
					if dv < best_d:
						best_d = dv
						best_v = v
				if best_v != null:
					main.gold = maxi(main.gold, 8)
					main._place_village_raid_marker(best_v)
		"punitive_expedition":
			# P1: король стоит, злость людей на пороге, цель — первая деревня (как будто её разграбили).
			main.king.clear_target()
			if main.has_method("get_villages"):
				var pvs: Array = main.get_villages()
				if not pvs.is_empty() and is_instance_valid(pvs[0]):
					main._last_looted_village_pos = (pvs[0] as Node2D).global_position
			main.human_anger = 100
			if main.has_method("record_world_event"):
				main.record_world_event("sim_punitive", {"source": "sim", "anger": 100})
		"peaceful_300":
			# Долгая мирная жизнь: король стоит, стимулы у логова будят умных монстров.
			main.king.clear_target()
			main.gold += 60
			if main.has_method("record_world_event"):
				main.record_world_event("sim_peaceful", {"source": "sim", "seconds": sim_seconds})
		"gold_lure":
			# Проверка приманки: король стоит, на 2-й секунде ставится G-приманка на заданном удалении.
			main.king.clear_target()
			if main.has_method("record_world_event"):
				main.record_world_event("sim_gold_lure", {"source": "sim", "dist": gold_lure_dist})
		"collection_flag":
			# Проверка «Флага сбора» (WHIP id=3): король стоит, флаг ставится рядом и затем переносится.
			main.king.clear_target()
			main.gold += 20
			main._place_stimulus_at(start + Vector2(280, -90), Stimulus.StimulusType.WHIP)
			if main.has_method("record_world_event"):
				main.record_world_event("sim_collection_flag", {"source": "sim"})
		"explore_reward":
			# Проверка разведки: король стоит, игрок ставит наградные флаги разведки рядом с лагерем.
			main.king.clear_target()
			main.gold += 30
			if main.has_method("record_world_event"):
				main.record_world_event("sim_explore_reward", {"source": "sim"})
		_:
			main.king.set_target(target)
			if main.has_method("record_world_event"):
				main.record_world_event("set_target", {"x": target.x, "y": target.y, "source": "sim"})

func _nearest_lair(main: Node, pos: Vector2) -> Node:
	if not main.has_method("get_lairs"):
		return null
	var best: Node = null
	var best_d: float = 999999.0
	for l: Variant in main.get_lairs():
		if not is_instance_valid(l) or not l.alive: continue
		var d: float = pos.distance_to(l.global_position)
		if d < best_d:
			best_d = d
			best = l
	return best

func _nearest_lair_of_type(main: Node, pos: Vector2, poi_type: String) -> Node:
	if not main.has_method("get_lairs"):
		return null
	var best: Node = null
	var best_d: float = 999999.0
	for l: Variant in main.get_lairs():
		if not is_instance_valid(l) or not l.alive: continue
		if "poi_type" in l and str(l.poi_type) != poi_type: continue
		var d: float = pos.distance_to(l.global_position)
		if d < best_d:
			best_d = d
			best = l
	return best


func _scenario_events(main: Node, elapsed: float) -> void:
	if not is_instance_valid(main): return
	# periodic stimuli to observe reactions
	if scenario in ["escort", "mixed"] and elapsed >= _next_stim_at:
		_next_stim_at += 20.0
		var p: Vector2 = main.king.global_position + Vector2(40, 0)
		main._place_stimulus_at(p, Stimulus.StimulusType.FOOD)
	if scenario == "combat" and elapsed >= _next_combat_at:
		_next_combat_at += 15.0
		for i in range(2):
			main._spawn_enemy(0, main.king.global_position + Vector2(180, -30 + i*60))
	if scenario == "peaceful_300" and elapsed >= _next_peace_stim_at:
		_next_peace_stim_at += 25.0
		var camp_lair: Node = _nearest_lair_of_type(main, main.king.global_position, "bandit_camp")
		if camp_lair != null:
			main._place_stimulus_at(camp_lair.global_position + Vector2(70, 0), Stimulus.StimulusType.FOOD)
	if scenario == "explore_reward" and elapsed >= 5.0 and int(get_meta("exp_placed_n", 0)) < 3 and elapsed >= 5.0 * float(int(get_meta("exp_placed_n", 0)) + 1):
		var ep_n: int = int(get_meta("exp_placed_n", 0))
		set_meta("exp_placed_n", ep_n + 1)
		var offsets: Array = [Vector2(230, 120), Vector2(-230, 130), Vector2(110, -230)]
		main._place_explore_reward_at(main.king.global_position + (offsets[ep_n] as Vector2))
	if scenario == "collection_flag" and elapsed >= 25.0 and not has_meta("flag_repositioned"):
		set_meta("flag_repositioned", true)
		main._place_stimulus_at(main.king.global_position + Vector2(-250, 110), Stimulus.StimulusType.WHIP)
	if scenario == "gold_lure" and elapsed >= _next_lure_at and _next_lure_at < 1.0e8:
		_next_lure_at = 1.0e9
		var lure_target: Vector2 = main.king.global_position + Vector2(gold_lure_dist, 0)
		main._place_stimulus_at(lure_target, Stimulus.StimulusType.GOLD)

func _collect_new_decisions(main: Node) -> void:
	if not ("decision_log" in main):
		return
	var arr: Array = main.decision_log
	var total_now: int = int(main.total_decisions_recorded) if "total_decisions_recorded" in main else arr.size()
	if total_now <= _last_decision_total_seen:
		return
	# Индексация без потерь при кольцевой обрезке telemetry_log (1-based global index).
	var global_first: int = total_now - arr.size() + 1
	var start_i: int = maxi(0, _last_decision_total_seen + 1 - global_first)
	for i in range(start_i, arr.size()):
		var d: Variant = arr[i]
		if not (d is Dictionary):
			continue
		var dd: Dictionary = d
		if str(dd.get("team", "")) != "goblin":
			continue
		var a: String = str(dd.get("action", ""))
		if CHOICE_ACTIONS.has(a):
			_choice_action_counts[a] = int(_choice_action_counts.get(a, 0)) + 1
			if str(dd.get("unit_type", "")) == "0":
				_peon_choice_action_counts[a] = int(_peon_choice_action_counts.get(a, 0)) + 1
		elif a == "attack_hit":
			if str(dd.get("reason", "")) == "throw_hit":
				_throw_hits += 1
			elif str(dd.get("reason", "")) == "melee_hit":
				_melee_hits += 1
		elif a == "path_fail":
			_path_fail_decisions += 1
	_last_decision_total_seen = total_now

func _sample(main: Node, elapsed: float) -> void:
	_samples += 1
	var goblins: Array = main.get_goblins() if main.has_method("get_goblins") else []
	var g_states := {}
	for g in goblins:
		if not is_instance_valid(g): continue
		if "_current_choice" in g and str(g._current_choice) != "":
			var ch: String = str(g._current_choice)
			_intent_state_counts[ch] = int(_intent_state_counts.get(ch, 0)) + 1
		if int(g.goblin_type) == 0 and "stones" in g:
			_peon_stones_sum += float(g.stones)
			_peon_stone_samples += 1
		if int(g.state) == 6 and "_warrior_anim" in g:
			var an: String = str(g._warrior_anim)
			if an in ["attack", "shoot"]:
				_attacking_anim_strike += 1
				if "_attack_target" in g and g._attack_target != null and is_instance_valid(g._attack_target):
					var is_throw: bool = bool(g._last_attack_was_throw) if "_last_attack_was_throw" in g else false
					var reach: float = (float(g.throw_range) + 8.0) if is_throw else (float(g.attack_range) + 6.0)
					if (g as Node2D).global_position.distance_to((g._attack_target as Node2D).global_position) > reach:
						_anim_attack_range_violations += 1
			elif an in ["walk", "march"]:
				_attacking_anim_walk += 1
		var st_name := "?"
		if "state" in g:
			st_name = str(g.state)
		_state_counts[st_name] = int(_state_counts.get(st_name, 0)) + 1
		g_states[st_name] = int(g_states.get(st_name, 0)) + 1
		var a := st_name
		_action_counts[a] = int(_action_counts.get(a, 0)) + 1
	var enemies: Array = main.get_enemies() if main.has_method("get_enemies") else []
	var e_states := {}
	for e in enemies:
		if not is_instance_valid(e): continue
		var es := str(e.state) if "state" in e else "?"
		_enemy_state_counts[es] = int(_enemy_state_counts.get(es, 0)) + 1
		e_states[es] = int(e_states.get(es, 0)) + 1
	var kx: float = 0.0
	var ky: float = 0.0
	var tx: float = 0.0
	var ty: float = 0.0
	var thp: int = 0
	var kt: bool = false
	var ca: int = 0
	var cn: int = 0
	if main.king != null and is_instance_valid(main.king):
		kx = snappedf(main.king.global_position.x, 0.1)
		ky = snappedf(main.king.global_position.y, 0.1)
		if "has_target" in main.king and "target_position" in main.king:
			kt = bool(main.king.has_target)
			if kt:
				tx = snappedf(main.king.target_position.x, 0.1)
				ty = snappedf(main.king.target_position.y, 0.1)
		if "hp" in main.king:
			thp = int(main.king.hp)
		if "attached_carriers" in main.king:
			ca = int(main.king.attached_carriers)
		if "carriers_needed" in main.king:
			cn = int(main.king.carriers_needed)
	var pressure_now: int = int(main.world_pressure_level) if ("world_pressure_level" in main) else 0
	var keys_now: int = 0
	if "expedition" in main and main.expedition != null and is_instance_valid(main.expedition) and "keys_collected" in main.expedition:
		keys_now = int(main.expedition.keys_collected)
	elif "sim_stats" in main:
		keys_now = int(main.sim_stats.get("key_fragments_collected", 0))
	_timeline.append({"t": snappedf(elapsed, 0.1), "g": g_states, "e": e_states, "g_alive": goblins.size(), "e_alive": enemies.size(),
		"kx": kx, "ky": ky, "kt": kt, "tx": tx, "ty": ty, "khp": thp, "p": pressure_now, "ca": ca, "cn": cn, "keys": keys_now})

func _compute_osc_metrics(decisions_in: Array) -> Dictionary:
	return RunMetrics.compute_osc_metrics(decisions_in)

func _print_report(main: Node, elapsed: float) -> void:
	print("[SIM] done elapsed=%.1f active=%.1f requested=%.1f reason=%s samples=%d" % [elapsed, active_seconds, requested_seconds, ended_reason, _samples])
	print("[SIM] goblins_alive=%d enemies_alive=%d gold=%d phase=%s" % [
		main.get_goblins().size(), main.get_enemies().size(), main.gold, str(main.phase)
	])
	print("[SIM] choice_actions=" + JSON.stringify(_choice_action_counts))
	print("[SIM] peon_choice_actions=" + JSON.stringify(_peon_choice_action_counts))
	print("[SIM] intent_samples=" + JSON.stringify(_intent_state_counts))
	print("[SIM] combat_hits throw=%d melee=%d path_fail=%d peon_avg_stones=%.2f anim_violations=%d anim_attack=%d anim_walk=%d" % [_throw_hits, _melee_hits, _path_fail_decisions, _peon_stones_sum / maxf(1.0, float(_peon_stone_samples)), _anim_attack_range_violations, _attacking_anim_strike, _attacking_anim_walk])
	print("[SIM] goblin_state_samples:")
	for k in _state_counts.keys():
		print("  %s: %d" % [str(k), int(_state_counts[k])])
	print("[SIM] enemy_state_samples:")
	for k in _enemy_state_counts.keys():
		print("  %s: %d" % [str(k), int(_enemy_state_counts[k])])
	print("[SIM] counters:")
	if "sim_stats" in main:
		for k in main.sim_stats.keys():
			print("  %s: %s" % [str(k), str(main.sim_stats[k])])
	print("[SIM] goblin_snapshot:")
	var goblin_rows: Array = []
	for g in main.get_goblins():
		if not is_instance_valid(g): continue
		var g_type: String = str(g.type_name_ru()) if g.has_method("type_name_ru") else ""
		var g_spec: String = str(g.specialization) if "specialization" in g else ""
		print("  %s [%s%s] lvl=%d hp=%d/%d СИЛ=%d ЛОВ=%d рост=%d/%d apt=melee%.0f/rng%.0f/car%.0f/gat%.0f/sup%.0f motiv=%.0f gold=%d state=%s talents=%d(%s)" % [
			str(g.goblin_name), g_type, ("/" + g_spec) if g_spec != "" else "", int(g.level), int(g.hp), int(g.max_hp),
			int(g.strength), int(g.agility), int(g.str_growth) if "str_growth" in g else 0, int(g.agi_growth) if "agi_growth" in g else 0,
			float(g.aptitude.get("melee", 0.0)) if "aptitude" in g else 0.0, float(g.aptitude.get("ranged", 0.0)) if "aptitude" in g else 0.0,
			float(g.aptitude.get("carry", 0.0)) if "aptitude" in g else 0.0, float(g.aptitude.get("gather", 0.0)) if "aptitude" in g else 0.0,
			float(g.aptitude.get("support", 0.0)) if "aptitude" in g else 0.0,
			float(g.carry_motivation), int(g.personal_gold), str(g.state),
			g.talents.size() if "talents" in g else 0, str(g.talent_branch) if "talent_branch" in g else ""
		])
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
			"tree_learned": int(g.tree_learned_count()) if g.has_method("tree_learned_count") else 0,
			"tree_learned_total": int(g.tree_total_learned_count()) if g.has_method("tree_total_learned_count") else 0,
			"tree_maxed": bool(g.tree_maxed()) if g.has_method("tree_maxed") else false,
			"talent_tree": (g.talent_tree as Dictionary).keys() if "talent_tree" in g else [],
			"exp_points": int(g.exp_points) if "exp_points" in g else 0,
			"exp_to_next": int(g.exp_to_next) if "exp_to_next" in g else 0,
		})
	var src_decisions: Array = main.decision_log if "decision_log" in main else []
	# Экспортируем не более 1500 последних решений; osc считаем по полному журналу без копирования.
	var decisions: Array = src_decisions if src_decisions.size() <= 1500 else src_decisions.slice(src_decisions.size()-1500, src_decisions.size())
	var osc_metrics: Dictionary = _compute_osc_metrics(src_decisions)
	print("[SIM] osc: " + JSON.stringify(osc_metrics))
	var world_events: Array = main.world_event_log if "world_event_log" in main else []
	var dec_total: int = int(main.total_decisions_recorded) if "total_decisions_recorded" in main else src_decisions.size()
	var we_total: int = int(main.total_world_events_recorded) if "total_world_events_recorded" in main else world_events.size()
	var config := {
		"sim_seconds": sim_seconds,
		"seconds_requested": requested_seconds,
		"seconds_active": active_seconds,
		"seconds_world": world_time_total,
		"elapsed_source": elapsed_source,
		"ended_reason": ended_reason,
		"scenario": scenario,
		"seed": sim_seed,
		"sim_hz": sim_hz,
		"fixed_fps": fixed_fps_mode,
		"policy_tree": bool(main.policy_tree_enabled) if "policy_tree_enabled" in main else false,
		"engine": "godot4",
		"godot_version": RunMetrics.godot_version_string(),
		"git_sha": RunMetrics.read_git_short_sha(),
		"telemetry_schema": RunMetrics.TELEMETRY_SCHEMA_VERSION,
		"build": "mvp",
		"decisions_total": dec_total,
		"decisions_exported": decisions.size(),
		"decisions_truncated": dec_total > decisions.size(),
		"world_events_total": we_total,
		"world_events_exported": world_events.size(),
		"world_events_truncated": we_total > world_events.size(),
	}
	if main.has_method("get_ai_config"):
		config["world"] = main.get_ai_config()
	var payload := {
		"scenario": scenario,
		"source": "sim",
		"tags": ["sim", scenario],
		"seed": sim_seed,
		"seconds": elapsed,
		"seconds_requested": requested_seconds,
		"ended_reason": ended_reason,
		"goblins_alive": main.get_goblins().size(),
		"enemies_alive": main.get_enemies().size(),
		"gold": int(main.gold),
		"phase": str(main.phase),
		"counters": main.sim_stats if "sim_stats" in main else {},
		"choice_action_counts": _choice_action_counts.duplicate(true),
		"peon_choice_action_counts": _peon_choice_action_counts.duplicate(true),
		"intent_state_samples": _intent_state_counts.duplicate(true),
		"combat_hit_counts": {"throw": _throw_hits, "melee": _melee_hits},
		"path_fail_decisions": _path_fail_decisions,
		"combat_anim": {"out_of_range_attack": _anim_attack_range_violations, "attack_samples": _attacking_anim_strike, "walk_samples": _attacking_anim_walk},
		"peon_avg_stones": _peon_stones_sum / maxf(1.0, float(_peon_stone_samples)),
		"state_samples": {"goblin": _state_counts, "enemy": _enemy_state_counts},
		"goblins": goblin_rows,
		"decisions": decisions,
		"osc_metrics": osc_metrics,
		"timeline": _timeline,
		"world_events": world_events,
		"config": config,
	}
	print("[SIM_JSON] " + JSON.stringify(payload))
