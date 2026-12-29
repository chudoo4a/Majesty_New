extends RefCounted
## Подготовка отдельного этапа «Биомные объекты»: загрузчик/валидатор каталога
## data/biome_objects/objects.json и загрузка ассетов с мягким fallback.
## В текущей сборке мир объекты пока не расставляет; контракт готов для интеграции.
## Модуль без class_name (preload).
const CATALOG_PATH := "res://data/biome_objects/objects.json"
const BIOMES := ["meadow", "dark_forest", "bog", "rocky_ridge", "old_road"]
const NUMERIC_KEYS := ["detect_mult", "move_mult", "sound_mult", "vision_mult", "ranged_damage_taken_mult"]

static func load_catalog(path: String = CATALOG_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "errors": ["file_missing:" + path], "objects": {}, "order": []}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "errors": ["json_parse:" + path], "objects": {}, "order": []}
	var data: Dictionary = parsed
	return validate_catalog(data)

static func validate_catalog(data: Dictionary) -> Dictionary:
	var errors: Array = []
	var objects: Dictionary = {}
	var order: Array = []
	if int(data.get("schema_version", 0)) < 1:
		errors.append("schema_version")
	var list_v: Variant = data.get("objects", null)
	if typeof(list_v) != TYPE_ARRAY or (list_v as Array).is_empty():
		errors.append("objects_empty")
		return {"ok": false, "errors": errors, "objects": objects, "order": order}
	for item_v: Variant in (list_v as Array):
		if typeof(item_v) != TYPE_DICTIONARY:
			errors.append("object_not_dict")
			continue
		var item: Dictionary = item_v
		var id: String = str(item.get("id", ""))
		if id == "":
			errors.append("object_id_empty")
			continue
		if objects.has(id):
			errors.append("duplicate_id:" + id)
			continue
		if str(item.get("biome", "")) not in BIOMES:
			errors.append("bad_biome:%s:%s" % [id, str(item.get("biome", ""))])
		if str(item.get("name_ru", "")) == "":
			errors.append("missing_name_ru:" + id)
		var asset: String = str(item.get("asset", ""))
		if not asset.begins_with("res://"):
			errors.append("bad_asset_path:" + id)
		var size_v: Variant = item.get("size_px", null)
		if typeof(size_v) != TYPE_ARRAY or (size_v as Array).size() != 2 or int(size_v[0]) <= 0 or int(size_v[1]) <= 0:
			errors.append("bad_size_px:" + id)
		if typeof(item.get("solid", null)) != TYPE_BOOL:
			errors.append("bad_solid:" + id)
		for key: String in NUMERIC_KEYS:
			var v: Variant = item.get(key, null)
			if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
				errors.append("missing_%s:%s" % [key, id])
			elif float(v) <= 0.0:
				errors.append("bad_%s:%s" % [key, id])
		objects[id] = item
		order.append(id)
	return {"ok": errors.is_empty(), "errors": errors, "objects": objects, "order": order}

## Текстура объекта, если ассет уже добавлен в assets/sprites/biome_objects;
## иначе null — вызывающий код рисует процедурный fallback.
static func texture_for_def(def: Dictionary) -> Texture2D:
	var asset: String = str(def.get("asset", ""))
	if asset == "" or not ResourceLoader.exists(asset):
		return null
	var res: Resource = load(asset)
	if res is Texture2D:
		return res as Texture2D
	return null

static func texture_for_id(id: String, catalog: Dictionary = {}) -> Texture2D:
	var cat: Dictionary = catalog if not catalog.is_empty() else load_catalog()
	var objs: Dictionary = cat.get("objects", {})
	if not objs.has(id):
		return null
	return texture_for_def(objs[id])

static func missing_assets(catalog: Dictionary = {}) -> Array:
	var cat: Dictionary = catalog if not catalog.is_empty() else load_catalog()
	var out: Array = []
	for id: String in (cat.get("order", []) as Array):
		var def: Dictionary = (cat.get("objects", {}) as Dictionary).get(id, {})
		if texture_for_def(def) == null:
			out.append(id)
	return out
