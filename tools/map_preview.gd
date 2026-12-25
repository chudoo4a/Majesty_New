extends SceneTree
## Сохраняет превью карты в art/generated/map_previews/map_<seed>.png для визуальной проверки.
## Запуск:
##   godot --headless --path . -s res://tools/map_preview.gd -- --seed=101
##   godot --headless --path . -s res://tools/map_preview.gd -- --seeds=101,102,103

const MapGenerator = preload("res://scripts/map_generator.gd")

func _init() -> void:
	var seeds: Array[int] = []
	var seed_arg: String = "101"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			for part in a.split("=", true, 1)[1].split(","):
				seeds.append(int(part))
		elif a.begins_with("--seed="):
			seed_arg = a.split("=", true, 1)[1]
	if seeds.is_empty():
		seeds.append(int(seed_arg))
	var dir_abs: String = ProjectSettings.globalize_path("res://art/generated/map_previews")
	DirAccess.make_dir_recursive_absolute(dir_abs)
	for s: int in seeds:
		var m = MapGenerator.new()
		m.map_seed = s
		m.generate()
		m._build_map_texture()
		if m._map_tex != null:
			var img: Image = m._map_tex.get_image()
			if img != null:
				var path: String = "%s/map_%d.png" % [dir_abs, s]
				img.save_png(path)
				print("[MAP_PREVIEW] %s %s" % [path, JSON.stringify(m.get_generation_report())])
		m.free()
	quit(0)
