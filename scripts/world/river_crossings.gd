extends Node2D
## р11: мосты на пересечениях дороги и реки (3 части: начало/полотно/спуск) +
## декоративные броды. Данные считает map_generator (`river_crossings`, `extra_fords`);
## спавнит main.gd после генерации мира. Визуальный слой — логика/проходимость не меняются.
## Модуль без class_name (preload).
const RunMetrics = preload("res://scripts/run_metrics.gd")

const BRIDGE_START_TEX := preload("res://assets/textures/props/bridge_start.png")
const BRIDGE_DECK_TEX := preload("res://assets/textures/props/bridge_deck.png")
const BRIDGE_END_TEX := preload("res://assets/textures/props/bridge_end.png")
const FORD_TEX := preload("res://assets/textures/props/ford.png")

var crossings: Array = []
var fords: Array = []
var tile: float = 32.0

func setup(p_map) -> void:
	crossings = (p_map.river_crossings as Array) if ("river_crossings" in p_map) else []
	fords = (p_map.extra_fords as Array) if ("extra_fords" in p_map) else []
	tile = float(p_map.tile_size) if "tile_size" in p_map else 32.0
	z_index = -1
	queue_redraw()

func _draw() -> void:
	if RunMetrics.data_only:
		return
	# Ширина моста ≈ ширина дорожной полосы (радиус 1 → 3 клетки, чуть уже).
	var perp: float = tile * 2.6
	for c: Variant in crossings:
		var cd: Dictionary = c
		var center: Vector2 = cd.get("center", Vector2.ZERO)
		var ang: float = float(cd.get("angle", 0.0))
		var deck_px: float = float(cd.get("deck_px", tile * 3.0))
		_draw_piece(BRIDGE_DECK_TEX, center, Vector2(deck_px, perp), ang)
		var dirv := Vector2(cos(ang), sin(ang))
		var start_along: float = perp * float(BRIDGE_START_TEX.get_width()) / float(maxi(1, BRIDGE_START_TEX.get_height()))
		_draw_piece(BRIDGE_START_TEX, center - dirv * (deck_px * 0.5 + start_along * 0.5), Vector2(start_along, perp), ang)
		var end_along: float = perp * float(BRIDGE_END_TEX.get_width()) / float(maxi(1, BRIDGE_END_TEX.get_height()))
		_draw_piece(BRIDGE_END_TEX, center + dirv * (deck_px * 0.5 + end_along * 0.5), Vector2(end_along, perp), ang)
	for f: Variant in fords:
		var fd: Dictionary = f
		var fpos: Vector2 = fd.get("pos", Vector2.ZERO)
		var fang: float = float(fd.get("angle", 0.0))
		# Широкая ось тайла поперёк течения: ширина ≈ русло (3 клетки) + запас.
		var f_w: float = tile * 3.4
		var f_h: float = f_w * float(FORD_TEX.get_height()) / float(maxi(1, FORD_TEX.get_width()))
		_draw_piece(FORD_TEX, fpos, Vector2(f_w, f_h), fang)

func _draw_piece(tex: Texture2D, pos: Vector2, size: Vector2, ang: float) -> void:
	if tex == null or size.x <= 0.0 or size.y <= 0.0:
		return
	draw_set_transform(pos, ang, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-size.x * 0.5, -size.y * 0.5, size.x, size.y), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
