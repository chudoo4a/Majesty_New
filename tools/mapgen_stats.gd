extends SceneTree
## Быстрый чекер генерации карты (без ботов/регрессии): N сидов → доли биомов,
## распределение биом-объектов по классам/биомам, дорожные метрики, сводка mean/min/max.
## Запуск: godot --headless --path <proj> -s res://tools/mapgen_stats.gd -- --seeds=101-112 [--world=1] [--w=320 --h=240]
## Без --world (по умолчанию 0) — только map.generate(); с --world=1 — плюс world_generator
## (деревни/хуторы/дороги сети/POI) и place_biome_objects.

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
	var seeds: Array = _parse_seeds(_arg("seeds", "101-112"))
	var w: int = int(_arg("w", "320"))
	var h: int = int(_arg("h", "240"))
	var with_world: bool = _arg("world", "0") in ["1", "true", "yes"]
	var M = load("res://scripts/map_generator.gd")
	var G = load("res://scripts/world/world_generator.gd")
	var biomes: Array = ["meadow", "dark_forest", "bog", "rocky_ridge", "old_road"]
	var acc_cov: Dictionary = {}
	var mn_cov: Dictionary = {}
	var mx_cov: Dictionary = {}
	for b: String in biomes:
		acc_cov[b] = 0.0; mn_cov[b] = 9.0; mx_cov[b] = 0.0
	var n: int = 0
	for sd: Variant in seeds:
		var m = M.new()
		m.map_width = w
		m.map_height = h
		m.map_seed = int(sd)
		m.generate()
		if with_world:
			var gen = G.new(m, "")
			gen.generate()
		else:
			m.place_biome_objects()
		var rep: Dictionary = m.get_generation_report()
		var cov: Dictionary = rep.get("biome_coverage", {})
		for b2: String in biomes:
			var v: float = float(cov.get(b2, 0.0))
			acc_cov[b2] += v
			mn_cov[b2] = minf(float(mn_cov[b2]), v)
			mx_cov[b2] = maxf(float(mx_cov[b2]), v)
		var line: String = "seed %s mode=%s gen=%sms" % [str(sd), str(rep.get("biome_mode", "")), str(rep.get("gen_ms", "?"))]
		for b3: String in biomes:
			line += " | %s %.3f" % [b3, float(cov.get(b3, 0.0))]
		print(line, " | L+M=%s small=%s decals=%s center=%s mismatch=%s phantom=%s unpainted=%s" % [
			str(rep.get("biome_object_count", "?")), str(rep.get("biome_object_small", "?")),
			str(rep.get("biome_object_decals", "?")), str(rep.get("object_center_ratio", "?")),
			str(rep.get("biome_object_mismatch", "?")), str(rep.get("road_phantom_cells", "?")),
			str(rep.get("thread_unpainted_cells", "?"))])
		n += 1
		m.free()
	print("MEAN over %d seeds (%dx%d, world=%s):" % [n, w, h, str(with_world)])
	for b4: String in biomes:
		print("  %s mean=%.3f min=%.3f max=%.3f" % [b4, float(acc_cov[b4]) / float(maxi(1, n)), float(mn_cov[b4]), float(mx_cov[b4])])
	quit(0)
