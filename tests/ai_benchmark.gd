extends SceneTree
## Бенчмарк ИИ гоблинов: 20 и 50 гоблинов, стоимость одного кадра симуляции.
## Запуск:
##   godot --headless --fixed-fps 60 --path . -s res://tests/ai_benchmark.gd -- --goblins=20,50 --frames=180
## Вывод: [AI_BENCH] {...}
##   utility_ms_per_frame  — потребности (10 Гц) + скоринг кандидатов (2 Гц) на всю колонию;
##   decision_ms_per_frame — то же + вызов _decide() (2 Гц) на всю колонию;
##   process_ms_per_frame  — полный ручной _process() всех гоблинов каждый кадр (для справки).

var _main: Node = null

func _arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.split("=", true, 1)[1]
	return def

func _parse_counts(spec: String) -> Array:
	var out: Array = []
	for part in spec.split(",", false):
		var n: int = int(part.strip_edges())
		if n > 0:
			out.append(n)
	return out

func _init() -> void:
	_run()

func _run() -> void:
	var counts: Array = _parse_counts(_arg("goblins", "20,50"))
	var frames: int = maxi(30, int(_arg("frames", "180")))
	var thresh: float = float(_arg("max-ms", "1.0"))
	var packed: PackedScene = load("res://scenes/Main.tscn")
	if packed == null:
		print("[AI_BENCH] {\"ok\":false,\"error\":\"Main.tscn missing\"}")
		quit(1)
		return
	_main = packed.instantiate()
	_main.start_seed = 101
	_main.configure_simulation(true)
	root.add_child(_main)
	await process_frame
	await process_frame
	await process_frame
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	var base_goblins: Array = []
	for g: Variant in _main.goblins:
		if is_instance_valid(g):
			base_goblins.append(g)
	var results: Array = []
	for want_v: Variant in counts:
		var want: int = int(want_v)
		var extra: int = maxi(0, want - base_goblins.size())
		var start_pos: Vector2 = _main.king.global_position
		for i in range(extra):
			var ang: float = TAU * float(i) / float(maxi(1, extra))
			var pos: Vector2 = _main._snap_world_pos(start_pos + Vector2(cos(ang), sin(ang)) * float(60 + (i % 5) * 18))
			_main._spawn_goblin(i % 6, pos)
		var gs: Array = []
		for g: Variant in _main.goblins:
			if is_instance_valid(g):
				gs.append(g)
		# 1) Чистый utility-слой: потребности 10 Гц + скоринг кандидатов 2 Гц.
		for g: Variant in gs:
			g._update_drives(0.1)
			var cands0: Dictionary = g.brain.evaluate_needs(g, "")
			g.brain.evaluate_social(g)
		var t0: int = Time.get_ticks_usec()
		for f in range(frames):
			for g: Variant in gs:
				if not is_instance_valid(g) or not bool(g.alive):
					continue
				if f % 6 == 0:
					g._update_drives(1.0 / 10.0)
				if f % 30 == 0:
					var cands: Array = []
					var ev: Dictionary = g.brain.evaluate_needs(g, "")
					for c: Variant in ev.get("candidates", []):
						cands.append(c)
					for c2: Variant in g.brain.evaluate_social(g):
						cands.append(c2)
					g.brain.pick_action_with_hysteresis(cands, "", 0.0)
		var util_us: int = Time.get_ticks_usec() - t0
		# 2) Решения: потребности 10 Гц + _decide() 2 Гц.
		t0 = Time.get_ticks_usec()
		for f in range(frames):
			for g: Variant in gs:
				if not is_instance_valid(g) or not bool(g.alive):
					continue
				if f % 6 == 0:
					g._update_drives(1.0 / 10.0)
				if f % 30 == 0:
					g._decide()
		var decision_us: int = Time.get_ticks_usec() - t0
		# 3) Полный _process() каждого гоблина каждый кадр — справочно.
		t0 = Time.get_ticks_usec()
		for _f in range(frames):
			for g: Variant in gs:
				if is_instance_valid(g) and bool(g.alive):
					g._process(1.0 / 60.0)
		var proc_us: int = Time.get_ticks_usec() - t0
		var util_ms: float = float(util_us) / 1000.0 / float(frames)
		var dec_ms: float = float(decision_us) / 1000.0 / float(frames)
		var proc_ms: float = float(proc_us) / 1000.0 / float(frames)
		results.append({
			"goblins": gs.size(),
			"frames": frames,
			"utility_ms_per_frame": snappedf(util_ms, 0.001),
			"decision_ms_per_frame": snappedf(dec_ms, 0.001),
			"process_ms_per_frame": snappedf(proc_ms, 0.001),
			"utility_budget_ok": util_ms <= thresh,
			"decision_budget_ok": dec_ms <= thresh,
		})
		if extra > 0:
			for i in range(extra):
				var g_rm: Variant = _main.goblins.pop_back()
				if is_instance_valid(g_rm):
					g_rm.queue_free()
			_main._invalidate_world_index()
	var util_ok: bool = true
	for r: Dictionary in results:
		if not bool(r.get("utility_budget_ok", false)):
			util_ok = false
	var payload := {"ok": util_ok, "max_ms": thresh, "results": results}
	print("[AI_BENCH] " + JSON.stringify(payload))
	quit(0)
