extends SceneTree
## Статистика долей биомов после этапа 2 MapgenSpecReview (веса F1/F2/F3 -> биомы, микрослой).
## Запуск: godot --headless --path <proj> -s res://tools/mapgen_stats.gd -- --seeds=101-112 [--w=320 --h=240]
## Печатает biome_coverage и weight_shares по каждому сиду + mean/min/max.
## Правило автора спецификации: биом <10% или >60% — сигнал править стартовые пороги.

func _arg(name: String, def_val: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return def_val

func _parse_seeds(spec: String) -> Array:
	var out: Array = []
	for part: String in spec.split(","):
		if part.contains("-"):
			var rng: PackedStringArray = part.split("-")
			for s in range(int(rng[0]), int(rng[1]) + 1):
				out.append(s)
		elif part.strip_edges() != "":
			out.append(int(part))
	return out

func _init() -> void:
	var seeds_spec: String = _arg("seeds", "101-112")
	var w: int = int(_arg("w", "320"))
	var h: int = int(_arg("h", "240"))
	var seeds: Array = _parse_seeds(seeds_spec)
	var M = load("res://scripts/map_generator.gd")
	var biomes: Array = ["meadow", "dark_forest", "bog", "rocky_ridge", "old_road"]
	var acc: Dictionary = {}
	var mn: Dictionary = {}
	var mx: Dictionary = {}
	for b: String in biomes:
		acc[b] = 0.0; mn[b] = 9.0; mx[b] = 0.0
	var n: int = 0
	for sd: Variant in seeds:
		var m = M.new()
		m.map_width = w
		m.map_height = h
		m.map_seed = int(sd)
		m.generate()
		var rep: Dictionary = m.get_generation_report()
		var cov: Dictionary = rep.get("biome_coverage", {})
		var ws: Dictionary = rep.get("weight_shares", {})
		var line: String = "seed %s mode=%s biome_mode=%s" % [str(sd), str(rep.get("mode", "")), str(rep.get("biome_mode", ""))]
		for b2: String in biomes:
			if b2 == "old_road":
				line += " | old_road %.3f" % float(cov.get(b2, 0.0))
				continue
			var v: float = float(cov.get(b2, 0.0))
			acc[b2] += v
			mn[b2] = minf(float(mn[b2]), v)
			mx[b2] = maxf(float(mx[b2]), v)
			line += " | %s %.3f(w %.3f)" % [b2, v, float(ws.get(b2, 0.0))]
		print(line)
		n += 1
		# сводка инвариантов
		if not bool(rep.get("profile_valid", true)):
			print("  WARN: profile_valid=false seed=%s" % str(sd))
		m.free()
	print("MEAN over %d seeds (%dx%d):" % [n, w, h])
	for b3: String in biomes:
		if b3 == "old_road":
			print("  old_road mean=%.3f min=%.3f max=%.3f" % [float(acc[b3]) / float(maxi(1, n)), float(mn[b3]), float(mx[b3])])
			continue
		print("  %s mean=%.3f min=%.3f max=%.3f" % [b3, float(acc[b3]) / float(maxi(1, n)), float(mn[b3]), float(mx[b3])])
	quit(0)
