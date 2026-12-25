extends RefCounted
## Единая схема хранения спрайтов персонажей.
##
## Раскладка:
##   res://assets/sprites/manifest.json                      — реестр всех персонажей
##   res://assets/sprites/<category>/<id>/<id>_sheet.png     — спрайт-лист (RGBA)
##   res://assets/sprites/<category>/<id>/<id>_sheet.json    — сетка, ряды, pivot
##   res://assets/sprites/<category>/<id>/<id>_preview.png   — подписанное превью
##
## Категории: goblins (goblin_*), enemies (enemy_*), king, humans (royal_guard_*/villager_*).

const ROOT := "res://assets/sprites"
const MANIFEST_PATH := ROOT + "/manifest.json"
const CATEGORY_GOBLINS := "goblins"
const CATEGORY_ENEMIES := "enemies"
const CATEGORY_KING := "king"
const CATEGORY_HUMANS := "humans"
const CATEGORY_MISC := "misc"


static func category_for(char_id: String) -> String:
	if char_id.begins_with("goblin_"):
		return CATEGORY_GOBLINS
	if char_id.begins_with("enemy_"):
		return CATEGORY_ENEMIES
	if char_id == "king":
		return CATEGORY_KING
	if char_id.begins_with("royal_guard_") or char_id.begins_with("villager_"):
		return CATEGORY_HUMANS
	return CATEGORY_MISC


static func character_dir(char_id: String) -> String:
	return "%s/%s/%s" % [ROOT, category_for(char_id), char_id]


static func sheet_path(char_id: String) -> String:
	return "%s/%s_sheet.png" % [character_dir(char_id), char_id]


static func meta_path(char_id: String) -> String:
	return "%s/%s_sheet.json" % [character_dir(char_id), char_id]


static func preview_path(char_id: String) -> String:
	return "%s/%s_preview.png" % [character_dir(char_id), char_id]


static func load_manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return {}
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}
