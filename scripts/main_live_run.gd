extends RefCounted
## Вынесено из main.gd: запись ручных live-прогонов (gzip-чекпоинты, финализация).
## Состояние (_live_*) остаётся в полях main; модуль без class_name (preload).
const RunMetrics = preload("res://scripts/run_metrics.gd")
const TalentTreesScript = preload("res://scripts/talent_trees.gd")


static func init_live_session(host) -> void:
	host._live_elapsed = 0.0
	host._live_sample_acc = 0.0
	host._live_checkpoint_acc = 0.0
	host._live_state_counts = {"goblin": {}, "enemy": {}}
	host._live_timeline.clear()
	host._live_finalized = false
	host._live_reason = ""
	host._live_git_sha = ""
	host._live_godot_version = ""
	host._live_started_at = Time.get_datetime_string_from_system(true)
	var stamp: String = str(host._live_started_at).replace(":", "").replace("-", "").replace("T", "_").replace(" ", "_")
	var map_ok: bool = host.map != null and is_instance_valid(host.map)
	var seed_val: int = int(host.map.map_seed) if map_ok else int(host.start_seed)
	host._live_session_id = "live_%s_seed%d_%d" % [stamp, seed_val, int(Time.get_ticks_msec()) % 1000]


static func resolve_live_runs_dir(host) -> String:
	var dir_abs: String = ProjectSettings.globalize_path(str(host.live_runs_dir))
	DirAccess.make_dir_recursive_absolute(dir_abs)
	if DirAccess.dir_exists_absolute(dir_abs):
		return dir_abs
	var user_abs: String = ProjectSettings.globalize_path("user://live_runs")
	DirAccess.make_dir_recursive_absolute(user_abs)
	return user_abs


static func sample_live_state(host) -> void:
	var g_states: Dictionary = {}
	var e_states: Dictionary = {}
	var gs: Array = host.get_goblins()
	for g: Variant in gs:
		if not is_instance_valid(g):
			continue
		var gk: String = str(g.state) if "state" in g else "?"
		g_states[gk] = int(g_states.get(gk, 0)) + 1
		host._live_state_counts["goblin"][gk] = int(host._live_state_counts["goblin"].get(gk, 0)) + 1
	var es: Array = host.get_enemies()
	for e: Variant in es:
		if not is_instance_valid(e):
			continue
		var ek: String = str(e.state) if "state" in e else "?"
		e_states[ek] = int(e_states.get(ek, 0)) + 1
		host._live_state_counts["enemy"][ek] = int(host._live_state_counts["enemy"].get(ek, 0)) + 1
	var king_ok: bool = host.king != null and is_instance_valid(host.king)
	var khp: int = 0
	var kx: float = 0.0
	var ky: float = 0.0
	var kt: bool = false
	var ca: int = 0
	var cn: int = 0
	var tx: float = 0.0
	var ty: float = 0.0
	if king_ok:
		khp = int(host.king.hp) if "hp" in host.king else 0
		kx = snappedf(host.king.global_position.x, 0.1)
		ky = snappedf(host.king.global_position.y, 0.1)
		kt = bool(host.king.has_target) if "has_target" in host.king else false
		ca = int(host.king.attached_carriers) if "attached_carriers" in host.king else 0
		cn = int(host.king.carriers_needed) if "carriers_needed" in host.king else 0
		if kt and "target_position" in host.king:
			tx = snappedf(host.king.target_position.x, 0.1)
			ty = snappedf(host.king.target_position.y, 0.1)
	var keys_now: int = 0
	if "expedition" in host and host.expedition != null and is_instance_valid(host.expedition) and "keys_collected" in host.expedition:
		keys_now = int(host.expedition.keys_collected)
	elif "sim_stats" in host:
		keys_now = int(host.sim_stats.get("key_fragments_collected", 0))
	host._live_timeline.append({
		"t": snappedf(host._live_elapsed, 0.1),
		"g": g_states,
		"e": e_states,
		"g_alive": gs.size(),
		"e_alive": es.size(),
		"khp": khp,
		"p": int(host.world_pressure_level) if "world_pressure_level" in host else 0,
		"kx": kx, "ky": ky, "kt": kt, "tx": tx, "ty": ty,
		"ca": ca, "cn": cn, "keys": keys_now,
	})
	if host._live_timeline.size() > 7200:
		host._live_timeline = host._live_timeline.slice(host._live_timeline.size() - 7200, host._live_timeline.size())


static func build_live_payload(host, is_final: bool, reason: String) -> Dictionary:
	var goblin_rows: Array = []
	for g: Variant in host.get_goblins():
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
			"tree_learned": int(g.tree_learned_count()) if g.has_method("tree_learned_count") else 0,
			"tree_learned_total": int(g.tree_total_learned_count()) if g.has_method("tree_total_learned_count") else 0,
			"tree_total_nodes": int(TalentTreesScript.total_nodes(int(g.goblin_type))) if "goblin_type" in g else 0,
			"tree_maxed": bool(g.tree_maxed()) if g.has_method("tree_maxed") else false,
			"talent_tree": (g.talent_tree as Dictionary).keys() if "talent_tree" in g else [],
			"exp_points": int(g.exp_points) if "exp_points" in g else 0,
			"exp_to_next": int(g.exp_to_next) if "exp_to_next" in g else 0,
		})
	var map_ok: bool = host.map != null and is_instance_valid(host.map)
	var seed_val: int = int(host.map.map_seed) if map_ok else int(host.start_seed)
	if host._live_git_sha == "":
		host._live_git_sha = RunMetrics.read_git_short_sha()
	if host._live_godot_version == "":
		host._live_godot_version = RunMetrics.godot_version_string()
	var telemetry_log = host.telemetry_log
	# Osc-метрики считаем по goblin-only кольцу: общий decision_log обрезан
	# и на 97% состоит из enemy state_transition (live-аналитика была смещена).
	var osc_metrics: Dictionary = RunMetrics.compute_osc_metrics(telemetry_log.goblin_decisions)
	var config: Dictionary = {
		"sim_seconds": snappedf(host._live_elapsed, 0.1),
		"scenario": "live_play",
		"seed": seed_val,
		"engine": "godot4",
		"godot_version": host._live_godot_version,
		"git_sha": host._live_git_sha,
		"telemetry_schema": RunMetrics.TELEMETRY_SCHEMA_VERSION,
		"build": "live_gameplay",
		"run_source": "manual",
		"is_live": true,
		"is_final": is_final,
		"session_id": host._live_session_id,
		"started_at": host._live_started_at,
		"saved_at": Time.get_datetime_string_from_system(true),
		"map_width": int(host.map.map_width) if map_ok else 0,
		"map_height": int(host.map.map_height) if map_ok else 0,
		"decisions_total": telemetry_log.decisions_total,
		"decisions_exported": telemetry_log.decisions_exported(),
		"decisions_truncated": telemetry_log.decisions_truncated(),
		"goblin_decisions_total": telemetry_log.goblin_decisions_total,
		"goblin_decisions_exported": telemetry_log.goblin_decisions_exported(),
		"goblin_decisions_truncated": telemetry_log.goblin_decisions_truncated(),
		"world_events_total": telemetry_log.events_total,
		"world_events_exported": telemetry_log.world_events_exported(),
		"world_events_truncated": telemetry_log.world_events_truncated(),
	}
	if host.has_method("get_ai_config"):
		config["world"] = host.get_ai_config()
	return {
		"scenario": "live_play",
		"source": "live_gameplay",
		"tags": ["live", "manual", "gameplay"],
		"is_live": true,
		"is_final": is_final,
		"session_id": host._live_session_id,
		"seed": seed_val,
		"seconds": snappedf(host._live_elapsed, 0.1),
		"goblins_alive": host.get_goblins().size(),
		"enemies_alive": host.get_enemies().size(),
		"gold": int(host.gold),
		"king_hp": int(host.king.hp) if host.king != null and is_instance_valid(host.king) else 0,
		"king_max_hp": int(host.king.max_hp) if host.king != null and is_instance_valid(host.king) and "max_hp" in host.king else 0,
		"world_pressure_level": int(host.world_pressure_level),
		"phase": str(host.phase),
		"final_reason": reason,
		"counters": host.sim_stats.duplicate(true),
		"state_samples": {
			"goblin": (host._live_state_counts["goblin"] as Dictionary).duplicate(true),
			"enemy": (host._live_state_counts["enemy"] as Dictionary).duplicate(true),
		},
		"goblins": goblin_rows,
		"decisions": host.decision_log.duplicate(true),
		"goblin_decisions": telemetry_log.goblin_decisions.duplicate(true),
		"osc_metrics": osc_metrics,
		"timeline": host._live_timeline.duplicate(true),
		"world_events": host.world_event_log.duplicate(true),
		"config": config,
	}


static func write_live_run(host, is_final: bool, reason: String) -> bool:
	if host.run_source != "manual" or host._live_session_id == "":
		return false
	var dir_abs: String = resolve_live_runs_dir(host)
	var prefix: String = "" if is_final else "_partial_"
	var path: String = "%s/%s%s%s" % [dir_abs, prefix, host._live_session_id, host.LIVE_RUN_SUFFIX]
	var payload: Dictionary = build_live_payload(host, is_final, reason)
	# Финализация обязана дождаться записи до выхода; чекпоинт уходит в фон,
	# чтобы JSON+gzip+диск не давали кадровый хик каждые 15 с.
	var ok: bool = host._live_writer.write_sync(payload, path) if is_final else host._live_writer.write_async(payload, path)
	if not ok:
		if is_final:
			push_warning("LIVE run save failed: %s (dir %s)" % [path, dir_abs])
		return false
	if is_final:
		var partial_path: String = "%s/_partial_%s%s" % [dir_abs, host._live_session_id, host.LIVE_RUN_SUFFIX]
		if FileAccess.file_exists(partial_path):
			DirAccess.remove_absolute(partial_path)
		print("[LIVE] saved manual run %s (%s, %.1fs, seed %d) -> %s" % [host._live_session_id, reason, host._live_elapsed, int(host.map.map_seed) if (host.map != null and is_instance_valid(host.map)) else int(host.start_seed), path])
		host.record_world_event("live_run_saved", {"session_id": host._live_session_id, "reason": reason, "seconds": snappedf(host._live_elapsed, 0.1), "file": path})
	return true


static func finalize_live_run(host, reason: String) -> void:
	if host.run_source != "manual" or host._live_finalized:
		# Даже без финальной записи нужно дождаться уже поставленного чекпоинта.
		host._live_writer.wait_idle()
		return
	var keep: bool = host._live_elapsed >= host.LIVE_MIN_SECONDS or reason in ["win", "loss"]
	if keep:
		if not write_live_run(host, true, reason):
			host._live_writer.wait_idle()
			return
	else:
		var dir_abs: String = resolve_live_runs_dir(host)
		var partial_path: String = "%s/_partial_%s%s" % [dir_abs, host._live_session_id, host.LIVE_RUN_SUFFIX]
		if FileAccess.file_exists(partial_path):
			DirAccess.remove_absolute(partial_path)
	host._live_finalized = true
	host._live_reason = reason
	host._live_writer.wait_idle()
