extends SceneTree

# Интерактивный слепой прогон карты для агента/игрока.
# Запуск:
#   godot --headless --path . -s res://tests/blind_playthrough.gd -- \
#       --seed=12345 --session=blind_session --fog-radius=420 --step=5
#
# Протокол (файлы в <project>/<session>/):
#   1) Скрипт пишет obs.json / obs.txt и ждёт cmd.json.
#   2) Агент читает obs.json, пишет cmd.json:
#      {"actions":[{"type":"set_target","x":1000,"y":800},
#                  {"type":"place","kind":"food","x":...,"y":...},
#                  {"type":"hire","goblin":"warrior"}],
#       "step": 5.0}
#   3) Скрипт применяет действия, прокручивает step секунд, снова пишет obs.
#   Действия: set_target, clear_target, place (food/gold/drum/collection_flag/explore/bounty),
#   hire (peon/carrier/warrior/gatherer/archer/drummer), rally, wait, quit.
# В наблюдении только то, что видит игрок: HUD/король/гоблины/враги и логова
# в радиусе тумана от короля. Внутренние поля карты и дальние враги не выдаются.

var seed_val: int = 12345
var session_name: String = "blind_session"
var fog_radius: float = 420.0
var default_step: float = 5.0
var session_dir: String = ""
var obs_path: String = ""
var cmd_path: String = ""
var result_path: String = ""
var main: Node = null
var elapsed: float = 0.0
var turn: int = 0
var goblins_spawned_total: int = 0
var lairs_initial: int = 0

const GOBLIN_TYPES := ["PEON", "CARRIER", "WARRIOR", "GATHERER", "ARCHER", "DRUMMER"]
const GOBLIN_STATES := ["IDLE", "WANDER", "MOVE_TO_TARGET", "CARRYING", "GATHERING", "GUARDING", "ATTACKING", "FLEEING", "HEALING"]
const ENEMY_TYPES := ["RAT", "ARCHER", "BRUTE", "WILD_BOAR", "FOREST_SPIDER", "ROAD_RAIDER"]
const ENEMY_STATES := ["HOME_IDLE", "WANDER_HOME", "SLEEP", "PATROL", "GUARD", "ALERT", "CHASE", "RETURN_HOME", "ROAM", "RETREAT"]
const STIM_NAMES := {"0": "GOLD", "1": "FOOD", "2": "DRUM", "3": "COLLECTION_FLAG", "4": "FLAG", "5": "BOUNTY", "6": "STONE", "7": "EXPLORE"}
const GOBLIN_HIRE := {
	"peon": 0, "carrier": 1, "warrior": 2, "gatherer": 3, "archer": 4, "drummer": 5,
}
const STIM_KIND := {
	"gold": 0, "food": 1, "drum": 2, "collection_flag": 3, "whip": 3,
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
	seed_val = int(_get_arg("seed", "12345"))
	session_name = _get_arg("session", "blind_session")
	fog_radius = float(_get_arg("fog-radius", "420"))
	default_step = float(_get_arg("step", "5"))
	seed(seed_val)
	session_dir = ProjectSettings.globalize_path("res://" + session_name)
	DirAccess.make_dir_recursive_absolute(session_dir)
	obs_path = session_dir + "/obs.json"
	cmd_path = session_dir + "/cmd.json"
	result_path = session_dir + "/result.json"
	if FileAccess.file_exists(cmd_path):
		DirAccess.remove_absolute(cmd_path)
	if FileAccess.file_exists(obs_path):
		DirAccess.remove_absolute(obs_path)
	print("[BLIND] start seed=%d session=%s fog=%.0f step=%.1f" % [seed_val, session_name, fog_radius, default_step])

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
	if _get_arg("policy-tree", "0") in ["1", "true", "yes"]:
		main.policy_tree_enabled = true

	# При --fixed-fps 60 шаг фиксирован; иначе калибруем time_scale.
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

	goblins_spawned_total = main.get_goblins().size()
	lairs_initial = main.get_lairs().size()
	# Мир замирает между командами: наблюдение и ожидание cmd.json не меняют игру.
	paused = true
	_write_obs()
	await _loop()

func _write_json(path: String, data: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()

func _write_obs() -> void:
	var obs := _collect_obs()
	_write_json(obs_path, obs)
	# Короткая текстовая версия для быстрого чтения.
	var lines: Array[String] = []
	lines.append("turn=%d time=%.1f phase=%s gold=%d pressure=%d" % [turn, elapsed, str(obs["phase"]), int(obs["gold"]), int(obs["pressure_level"])])
	var k: Dictionary = obs["king"]
	lines.append("king hp=%d/%d pos=(%.0f,%.0f) target=%s carriers=%d/%d under_attack=%s" % [
		int(k["hp"]), int(k["max_hp"]), float(k["x"]), float(k["y"]),
		("(%.0f,%.0f)" % [float(k["target_x"]), float(k["target_y"])]) if bool(k["has_target"]) else "none",
		int(k["attached_carriers"]), int(k["carriers_needed"]), str(k["under_attack"])
	])
	lines.append("goblins: %d" % obs["goblins"].size())
	for g: Dictionary in obs["goblins"]:
		lines.append("  %s %s lv%d hp=%d/%d state=%s motiv=%d pos=(%.0f,%.0f) dist=%.0f" % [
			str(g["name"]), str(g["type"]), int(g["level"]), int(g["hp"]), int(g["max_hp"]),
			str(g["state"]), int(g["motivation"]), float(g["x"]), float(g["y"]), float(g["dist_king"])
		])
	lines.append("visible_enemies: %d" % obs["visible_enemies"].size())
	for e: Dictionary in obs["visible_enemies"]:
		lines.append("  %s hp=%d/%d dist=%.0f angle=%.0f" % [str(e["type"]), int(e["hp"]), int(e["max_hp"]), float(e["dist"]), float(e["angle_deg"])])
	lines.append("visible_lairs: %d" % obs["visible_lairs"].size())
	for l: Dictionary in obs["visible_lairs"]:
		lines.append("  #%d %s (%s) hp=%d/%d bound=%d/%d dist=%.0f angle=%.0f" % [
			int(l["id"]), str(l["name"]), str(l["type"]), int(l["hp"]), int(l["max_hp"]),
			int(l["bound"]), int(l["cap"]), float(l["dist"]), float(l["angle_deg"])
		])
	lines.append("visible_stimuli: %d" % obs["visible_stimuli"].size())
	for s: Dictionary in obs["visible_stimuli"]:
		lines.append("  %s pos=(%.0f,%.0f) dist=%.0f" % [str(s["type"]), float(s["x"]), float(s["y"]), float(s["dist"])])
	var tf := FileAccess.open(session_dir + "/obs.txt", FileAccess.WRITE)
	if tf != null:
		tf.store_string("\n".join(lines) + "\n")
		tf.close()

func _collect_obs() -> Dictionary:
	var king: Node = main.king
	var kpos: Vector2 = king.global_position if king != null and is_instance_valid(king) else Vector2.ZERO
	var king_obs := {
		"x": kpos.x, "y": kpos.y,
		"hp": int(king.hp) if king != null else 0,
		"max_hp": int(king.max_hp) if king != null else 0,
		"has_target": bool(king.has_target) if king != null else false,
		"target_x": float(king.target_position.x) if king != null and king.has_target else 0.0,
		"target_y": float(king.target_position.y) if king != null and king.has_target else 0.0,
		"attached_carriers": int(king.attached_carriers) if king != null else 0,
		"carriers_needed": int(king.carriers_needed) if king != null else 4,
		"under_attack": bool(king.under_attack_timer > 0.0) if king != null else false,
	}
	var goblins_obs: Array = []
	for g: Variant in main.get_goblins():
		if not is_instance_valid(g):
			continue
		var gpos: Vector2 = g.global_position
		goblins_obs.append({
			"name": str(g.goblin_name),
			"type": GOBLIN_TYPES[clampi(int(g.goblin_type), 0, GOBLIN_TYPES.size() - 1)],
			"level": int(g.level),
			"exp": int(g.exp_points),
			"exp_next": int(g.exp_to_next),
			"hp": int(g.hp), "max_hp": int(g.max_hp),
			"state": GOBLIN_STATES[clampi(int(g.state), 0, GOBLIN_STATES.size() - 1)],
			"motivation": int(round(g.carry_motivation)),
			"x": gpos.x, "y": gpos.y,
			"dist_king": gpos.distance_to(kpos),
		})
	var enemies_obs: Array = []
	for e: Variant in main.get_enemies():
		if not is_instance_valid(e) or not e.alive:
			continue
		var epos: Vector2 = e.global_position
		var d: float = epos.distance_to(kpos)
		if d > fog_radius:
			continue
		var rel: Vector2 = epos - kpos
		enemies_obs.append({
			"type": ENEMY_TYPES[clampi(int(e.enemy_type), 0, ENEMY_TYPES.size() - 1)],
			"level": int(e.level),
			"hp": int(e.hp), "max_hp": int(e.max_hp),
			"x": epos.x, "y": epos.y,
			"dist": d,
			"angle_deg": rad_to_deg(rel.angle()),
		})
	var lairs_obs: Array = []
	for l: Variant in main.get_lairs():
		if not is_instance_valid(l) or not l.alive:
			continue
		var lpos: Vector2 = l.global_position
		var ld: float = lpos.distance_to(kpos)
		if ld > fog_radius:
			continue
		var lrel: Vector2 = lpos - kpos
		lairs_obs.append({
			"id": int(l.lair_id),
			"type": str(l.poi_type),
			"name": str(l.lair_name_ru),
			"hp": int(l.hp), "max_hp": int(l.max_hp),
			"bound": int(l.get_bound_count()),
			"cap": int(l.effective_bound_cap()),
			"x": lpos.x, "y": lpos.y,
			"dist": ld,
			"angle_deg": rad_to_deg(lrel.angle()),
		})
	var stim_obs: Array = []
	for s: Variant in main.stimuli:
		if not is_instance_valid(s):
			continue
		if "taken" in s and s.taken:
			continue
		var spos: Vector2 = s.global_position
		var sd: float = spos.distance_to(kpos)
		if sd > fog_radius:
			continue
		stim_obs.append({
			"type": STIM_NAMES.get(str(int(s.stimulus_type)), "?"),
			"x": spos.x, "y": spos.y,
			"dist": sd,
		})
	return {
		"turn": turn,
		"time": elapsed,
		"phase": ["PLAYING", "WON", "LOST"][clampi(int(main.phase), 0, 2)],
		"gold": int(main.gold),
		"pressure_level": int(main.world_pressure_level),
		"king": king_obs,
		"goblins": goblins_obs,
		"visible_enemies": enemies_obs,
		"visible_lairs": lairs_obs,
		"visible_stimuli": stim_obs,
		"goblins_total_spawned": goblins_spawned_total,
		"lairs_initial": lairs_initial,
	}

func _apply_actions(actions: Array) -> void:
	for a: Variant in actions:
		if not (a is Dictionary):
			continue
		var act: Dictionary = a
		var t: String = str(act.get("type", ""))
		var pos := Vector2(float(act.get("x", 0.0)), float(act.get("y", 0.0)))
		match t:
			"set_target":
				main._set_target_at(pos)
			"clear_target":
				main.king.clear_target()
			"place":
				var kind: String = str(act.get("kind", ""))
				if kind == "explore":
					main._place_explore_reward_at(pos)
				elif kind == "bounty":
					main._place_attack_bounty_at(pos)
				elif STIM_KIND.has(kind):
					main._place_stimulus_at(pos, int(STIM_KIND[kind]))
			"hire":
				var gname: String = str(act.get("goblin", "peon")).to_lower()
				if GOBLIN_HIRE.has(gname):
					var before: int = main.get_goblins().size()
					main._try_spawn_goblin_paid(int(GOBLIN_HIRE[gname]), pos if act.has("x") else main.king.global_position)
					if main.get_goblins().size() > before:
						goblins_spawned_total += 1
			"rally":
				main._king_rally_boost()
			"wait":
				pass
			"quit":
				pass
			_:
				print("[BLIND] unknown action: %s" % t)

func _advance(seconds: float) -> void:
	var frames: int = int(round(seconds * 60.0))
	for _i in range(maxi(1, frames)):
		if int(main.phase) != 0:
			break
		await process_frame
		elapsed += 1.0 / 60.0

func _write_result() -> void:
	var goblins_alive: int = main.get_goblins().size()
	var destroyed: int = 0
	for l: Variant in main.lairs:
		if not is_instance_valid(l) or not l.alive:
			destroyed += 1
	var phase_name: String = ["PLAYING", "WON", "LOST"][clampi(int(main.phase), 0, 2)]
	var survival: float = float(goblins_alive) / float(maxi(1, goblins_spawned_total))
	var lair_ratio: float = float(destroyed) / float(maxi(1, lairs_initial))
	var result := {
		"seed": seed_val,
		"phase": phase_name,
		"ended_reason": "won" if phase_name == "WON" else ("lost" if phase_name == "LOST" else "quit_or_limit"),
		"turns": turn,
		"time": elapsed,
		"gold": int(main.gold),
		"king_hp": int(main.king.hp) if main.king != null else 0,
		"goblins_alive": goblins_alive,
		"goblins_total_spawned": goblins_spawned_total,
		"lairs_destroyed": destroyed,
		"lairs_initial": lairs_initial,
		"pressure_level": int(main.world_pressure_level),
		"survival_ratio": survival,
		"lair_ratio": lair_ratio,
		"campaign_score": (1.0 if phase_name == "WON" else 0.0) * 0.5 + survival * 0.3 + lair_ratio * 0.2,
	}
	_write_json(result_path, result)
	print("[BLIND] result " + JSON.stringify(result))

func _loop() -> void:
	while true:
		paused = true
		while not FileAccess.file_exists(cmd_path):
			await create_timer(0.1, true, false, true).timeout
		var text: String = FileAccess.get_file_as_string(cmd_path)
		DirAccess.remove_absolute(cmd_path)
		var parsed: Variant = JSON.parse_string(text)
		if not (parsed is Dictionary):
			print("[BLIND] bad cmd.json")
			continue
		var cmd: Dictionary = parsed
		var actions: Array = cmd.get("actions", [])
		_apply_actions(actions)
		var step: float = float(cmd.get("step", default_step))
		paused = false
		await _advance(step)
		paused = true
		turn += 1
		_write_obs()
		if bool(cmd.get("quit", false)) or int(main.phase) != 0:
			_write_result()
			break
	quit(0)
