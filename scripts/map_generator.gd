extends Node2D
## Procedural top-down map generator (prototype).
## Generates walkable ground + walls using cellular automata, ensures start->finish path.
## Provides grid/world conversion and AStarGrid2D pathfinding.

class_name MapGenerator

signal map_generated

@export var map_width: int = 112
@export var map_height: int = 84
@export var tile_size: int = 32
@export var wall_chance: float = 0.42
@export var smooth_steps: int = 4
@export var border_thickness: int = 2
@export var map_seed: int = 0

var grid: Array = [] # 2D: 0 = floor, 1 = wall
var biome_grid: Array = [] # 2D: String biome id
var astar: AStarGrid2D
var start_cell: Vector2i = Vector2i(2, 2)
var finish_cell: Vector2i = Vector2i(109, 81)
var debug_draw: bool = false
var _map_tex: ImageTexture = null # заранее отрисованная текстура всей карты (1 draw call вместо ~1000)

const FLOOR_COLOR := Color(0.36, 0.45, 0.28)
const FLOOR_ALT_COLOR := Color(0.33, 0.42, 0.26)
const WALL_COLOR := Color(0.28, 0.24, 0.22)
const WALL_TOP_COLOR := Color(0.35, 0.30, 0.27)
const START_COLOR := Color(0.2, 0.8, 0.3, 0.8)
const FINISH_COLOR := Color(0.9, 0.75, 0.2, 0.9)
const GRID_LINE_COLOR := Color(0, 0, 0, 0.08)

const BIOME_TEX_V1 := {
	"meadow": preload("res://assets/textures/biomes/meadow_v1.png"),
	"dark_forest": preload("res://assets/textures/biomes/dark_forest_v1.png"),
	"bog": preload("res://assets/textures/biomes/bog_v1.png"),
	"rocky_ridge": preload("res://assets/textures/biomes/rocky_ridge_v1.png"),
	"old_road": preload("res://assets/textures/biomes/old_road_v1.png"),
}
const BIOME_TEX_V2 := {
	"meadow": preload("res://assets/textures/biomes/meadow_v2.png"),
	"dark_forest": preload("res://assets/textures/biomes/dark_forest_v2.png"),
	"bog": preload("res://assets/textures/biomes/bog_v2.png"),
	"rocky_ridge": preload("res://assets/textures/biomes/rocky_ridge_v2.png"),
	"old_road": preload("res://assets/textures/biomes/old_road_v2.png"),
}
const ROCK_TEX_V1 := preload("res://assets/textures/biomes/rock_cliff_v1.png")
const ROCK_TEX_V2 := preload("res://assets/textures/biomes/rock_cliff_v2.png")
# Альфа-смешивание соседних тайлов поверхностей (P1-ассеты mixed v1/v2 + биомы).
const SURFACE_EDGE_LEFT := 0
const SURFACE_EDGE_RIGHT := 1
const SURFACE_EDGE_TOP := 2
const SURFACE_EDGE_BOTTOM := 3
const TILE_BLEND_FADE_RATIO := 0.45
const TILE_BLEND_STRENGTH := 0.80
static var _masked_edge_cache: Dictionary = {}
var _biome_tex_set: Dictionary = {}
var _rock_tex: Texture2D = null

func _pick_biome_texture_set() -> void:
	# Базовый набор для совместимости; при сборке карты используются оба mixed-варианта.
	var use_v2: bool = int(map_seed) % 2 == 1
	_biome_tex_set = BIOME_TEX_V2 if use_v2 else BIOME_TEX_V1
	_rock_tex = ROCK_TEX_V2 if use_v2 else ROCK_TEX_V1
	_map_tex = null

func _get_biome_texture(biome: String) -> Texture2D:
	if _biome_tex_set.is_empty():
		_pick_biome_texture_set()
	return _biome_tex_set.get(biome, null) as Texture2D

static func _tile_blend_fade(ts: int) -> int:
	if ts < 4:
		return 0
	return clampi(int(round(float(ts) * TILE_BLEND_FADE_RATIO)), 2, ts - 1)

static func _tile_edge_alpha(dist: int, fade: int, strength: float) -> float:
	if fade <= 0 or dist <= 0:
		return strength if fade > 0 else 0.0
	if dist >= fade:
		return 0.0
	var t: float = float(dist) / float(fade)
	return strength * (1.0 - t * t * (3.0 - 2.0 * t))

func _surface_variant(x: int, y: int, biome: String) -> int:
	# Чередуем v1/v2 из mixed-набора по блокам 256×256 (8×8 клеток при ts=32).
	var ts: int = maxi(1, tile_size)
	var bx: int = (x * ts) / 256
	var by: int = (y * ts) / 256
	var h: int = (int(map_seed) * 73856093) ^ (bx * 19349663) ^ (by * 83492791) ^ (biome.hash() * 2654435761)
	return 1 + (abs(h) & 1)

func _masked_edges_for(cache_key: String, src_img: Image, ts: int, fade: int) -> Array:
	var ck: String = "%s|%d|%d|%d" % [cache_key, ts, fade, int(round(TILE_BLEND_STRENGTH * 100.0))]
	if _masked_edge_cache.has(ck):
		return _masked_edge_cache[ck] as Array
	var w: int = src_img.get_width()
	var h: int = src_img.get_height()
	var base: PackedByteArray = src_img.get_data()
	var data_l: PackedByteArray = base.duplicate()
	var data_r: PackedByteArray = base.duplicate()
	var data_t: PackedByteArray = base.duplicate()
	var data_b: PackedByteArray = base.duplicate()
	var data_tl: PackedByteArray = base.duplicate()
	var data_tr: PackedByteArray = base.duplicate()
	var data_bl: PackedByteArray = base.duplicate()
	var data_br: PackedByteArray = base.duplicate()
	var lut_l: PackedInt32Array = PackedInt32Array()
	var lut_r: PackedInt32Array = PackedInt32Array()
	var lut_t: PackedInt32Array = PackedInt32Array()
	var lut_b: PackedInt32Array = PackedInt32Array()
	var fall_l: PackedFloat32Array = PackedFloat32Array()
	var fall_r: PackedFloat32Array = PackedFloat32Array()
	var fall_t: PackedFloat32Array = PackedFloat32Array()
	var fall_b: PackedFloat32Array = PackedFloat32Array()
	lut_l.resize(ts)
	lut_r.resize(ts)
	lut_t.resize(ts)
	lut_b.resize(ts)
	fall_l.resize(ts)
	fall_r.resize(ts)
	fall_t.resize(ts)
	fall_b.resize(ts)
	for d in range(ts):
		var fall: float = _tile_edge_alpha(d, fade, 1.0)
		var a: int = int(round(255.0 * _tile_edge_alpha(d, fade, TILE_BLEND_STRENGTH)))
		fall_l[d] = fall
		fall_r[ts - 1 - d] = fall
		fall_t[d] = fall
		fall_b[ts - 1 - d] = fall
		lut_l[d] = a
		lut_r[ts - 1 - d] = a
		lut_t[d] = a
		lut_b[ts - 1 - d] = a
	for y in range(h):
		var dy: int = y % ts
		var row_base: int = y * w * 4
		var at: int = lut_t[dy]
		var ab: int = lut_b[dy]
		var ft: float = fall_t[dy]
		var fb: float = fall_b[dy]
		for x in range(w):
			var dx: int = x % ts
			var idx: int = row_base + x * 4 + 3
			data_l[idx] = lut_l[dx]
			data_r[idx] = lut_r[dx]
			data_t[idx] = at
			data_b[idx] = ab
			var fl: float = fall_l[dx]
			var fr: float = fall_r[dx]
			data_tl[idx] = int(round(255.0 * TILE_BLEND_STRENGTH * fl * ft))
			data_tr[idx] = int(round(255.0 * TILE_BLEND_STRENGTH * fr * ft))
			data_bl[idx] = int(round(255.0 * TILE_BLEND_STRENGTH * fl * fb))
			data_br[idx] = int(round(255.0 * TILE_BLEND_STRENGTH * fr * fb))
	var out: Array = [
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_l),
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_r),
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_t),
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_b),
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_tl),
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_tr),
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_bl),
		Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data_br),
	]
	_masked_edge_cache[ck] = out
	return out

const BIOME_COLORS := {
	"meadow": [Color(0.36, 0.45, 0.28), Color(0.33, 0.42, 0.26)],
	"dark_forest": [Color(0.20, 0.32, 0.18), Color(0.17, 0.28, 0.16)],
	"bog": [Color(0.32, 0.36, 0.22), Color(0.29, 0.33, 0.20)],
	"rocky_ridge": [Color(0.42, 0.40, 0.36), Color(0.38, 0.36, 0.33)],
	"old_road": [Color(0.46, 0.40, 0.30), Color(0.43, 0.37, 0.28)],
}
const BIOME_NAMES_RU := {
	"meadow": "Луг",
	"dark_forest": "Темный лес",
	"bog": "Топь",
	"rocky_ridge": "Каменистый кряж",
	"old_road": "Старая дорога",
}
const BIOME_MOVE_MULT := {
	"meadow": 1.0,
	"dark_forest": 0.80,
	"bog": 0.60,
	"rocky_ridge": 0.75,
	"old_road": 1.25,
}
const BIOME_CARRY_MULT := {
	"meadow": 1.0,
	"dark_forest": 0.90,
	"bog": 0.70,
	"rocky_ridge": 0.80,
	"old_road": 1.20,
}

func generate() -> void:
	if map_seed == 0:
		map_seed = randi()
	_map_tex = null
	_init_grid()
	_random_fill()
	for i in range(smooth_steps):
		_smooth()
	_apply_borders()
	_pick_start_finish()
	_carve_corridor(start_cell, finish_cell, 2)
	_clear_around(start_cell, 3)
	_clear_around(finish_cell, 3)
	_build_astar()
	# Ensure connectivity; if not, carve a wider corridor.
	var path := astar.get_id_path(start_cell, finish_cell)
	if path.is_empty():
		_carve_corridor(start_cell, finish_cell, 4)
		_build_astar()
	_generate_biomes()
	_pick_biome_texture_set()
	queue_redraw()
	map_generated.emit()

func _init_grid() -> void:
	grid.clear()
	biome_grid.clear()
	for y in range(map_height):
		var row: Array = []
		row.resize(map_width)
		var brow: Array = []
		brow.resize(map_width)
		for x in range(map_width):
			row[x] = 0
			brow[x] = "meadow"
		grid.append(row)
		biome_grid.append(brow)

func _random_fill() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	for y in range(map_height):
		for x in range(map_width):
			grid[y][x] = 1 if rng.randf() < wall_chance else 0

func _smooth() -> void:
	var new_grid: Array = []
	for y in range(map_height):
		var row: Array = []
		row.resize(map_width)
		for x in range(map_width):
			var walls := _count_wall_neighbors(x, y)
			if walls > 4:
				row[x] = 1
			elif walls < 4:
				row[x] = 0
			else:
				row[x] = grid[y][x]
		new_grid.append(row)
	grid = new_grid

func _count_wall_neighbors(cx: int, cy: int) -> int:
	var count := 0
	for y in range(cy - 1, cy + 2):
		for x in range(cx - 1, cx + 2):
			if x == cx and y == cy:
				continue
			if x < 0 or y < 0 or x >= map_width or y >= map_height:
				count += 1 # out of bounds counts as wall
			elif grid[y][x] == 1:
				count += 1
	return count

func _apply_borders() -> void:
	for y in range(map_height):
		for x in range(map_width):
			if x < border_thickness or y < border_thickness \
				or x >= map_width - border_thickness or y >= map_height - border_thickness:
				grid[y][x] = 1

func _pick_start_finish() -> void:
	start_cell = Vector2i(border_thickness + 2, border_thickness + 2)
	finish_cell = Vector2i(map_width - border_thickness - 3, map_height - border_thickness - 3)
	# Nudge to nearest floor-ish spot if needed (we'll carve anyway).
	start_cell = _clamp_cell(start_cell)
	finish_cell = _clamp_cell(finish_cell)

func _clamp_cell(c: Vector2i) -> Vector2i:
	return Vector2i(clampi(c.x, border_thickness, map_width - border_thickness - 1),
		clampi(c.y, border_thickness, map_height - border_thickness - 1))

func _clear_around(cell: Vector2i, radius: int) -> void:
	for y in range(cell.y - radius, cell.y + radius + 1):
		for x in range(cell.x - radius, cell.x + radius + 1):
			if x >= 0 and y >= 0 and x < map_width and y < map_height:
				grid[y][x] = 0

func _carve_corridor(a: Vector2i, b: Vector2i, radius: int) -> void:
	# Carve an L-shaped corridor with some noise to feel organic.
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + 1337
	var cur := a
	var horizontal_first := rng.randf() > 0.5
	if horizontal_first:
		cur = _carve_line_x(cur, b.x, cur.y, radius)
		_carve_line_y(cur, b.y, cur.x, radius)
	else:
		cur = _carve_line_y(cur, b.y, cur.x, radius)
		_carve_line_x(cur, b.x, cur.y, radius)

func _carve_line_x(cur: Vector2i, target_x: int, y: int, radius: int) -> Vector2i:
	var step := 1 if target_x > cur.x else -1
	var x := cur.x
	while x != target_x:
		_clear_around(Vector2i(x, y), radius)
		x += step
	_clear_around(Vector2i(target_x, y), radius)
	return Vector2i(target_x, y)

func _carve_line_y(cur: Vector2i, target_y: int, x: int, radius: int) -> Vector2i:
	var step := 1 if target_y > cur.y else -1
	var y := cur.y
	while y != target_y:
		_clear_around(Vector2i(x, y), radius)
		y += step
	_clear_around(Vector2i(x, target_y), radius)
	return Vector2i(x, target_y)

func _build_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, map_width, map_height)
	astar.cell_size = Vector2(tile_size, tile_size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in range(map_height):
		for x in range(map_width):
			if grid[y][x] == 1:
				astar.set_point_solid(Vector2i(x, y), true)

func is_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return false
	return grid[cell.y][cell.x] == 0

func world_to_grid(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / tile_size), floori(pos.y / tile_size))

func grid_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * tile_size, cell.y * tile_size)

func get_path_world(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var from_cell := world_to_grid(from_world)
	var to_cell := world_to_grid(to_world)
	if not is_walkable(to_cell):
		to_cell = find_nearest_walkable(to_cell)
	if to_cell == Vector2i(-1, -1) or not is_walkable(from_cell):
		return PackedVector2Array()
	var id_path := astar.get_id_path(from_cell, to_cell)
	var world_path := PackedVector2Array()
	for c: Vector2i in id_path:
		world_path.append(grid_to_world(c) + Vector2(tile_size / 2.0, tile_size / 2.0))
	return world_path

func find_nearest_walkable(cell: Vector2i, max_radius: int = 20) -> Vector2i:
	if is_walkable(cell):
		return cell
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var c := Vector2i(cell.x + dx, cell.y + dy)
				if is_walkable(c):
					return c
	return Vector2i(-1, -1)

func _generate_biomes() -> void:
	# default meadow
	for y in range(map_height):
		for x in range(map_width):
			biome_grid[y][x] = "meadow"
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + 9001
	# road along a main route (start->finish) and one side branch
	_paint_road_corridor(start_cell, finish_cell, 1, rng)
	var mid := Vector2i(int((start_cell.x+finish_cell.x)/2), int((start_cell.y+finish_cell.y)/2))
	var side := Vector2i(clampi(mid.x + rng.randi_range(-10,10), border_thickness+2, map_width-border_thickness-3), clampi(border_thickness+4, border_thickness+2, map_height-border_thickness-3))
	side = find_nearest_walkable(side)
	if side.x >= 0:
		_paint_road_corridor(mid, side, 1, rng)
	# Больше площади — пропорционально больше биомных пятен.
	var biome_scale: float = maxf(1.0, float(map_width) / 64.0)
	# dark forest blobs
	_paint_blob_biome(rng, "dark_forest", maxi(1, int(round(rng.randi_range(4, 7) * biome_scale))), 3, 6)
	# rocky ridge blobs
	_paint_blob_biome(rng, "rocky_ridge", maxi(1, int(round(rng.randi_range(3, 5) * biome_scale))), 2, 5)
	# bog patches
	_paint_blob_biome(rng, "bog", maxi(1, int(round(rng.randi_range(3, 6) * biome_scale))), 2, 4)
	# keep start/finish clear and readable
	_paint_circle_biome(start_cell, 4, "meadow")
	_paint_circle_biome(finish_cell, 3, "old_road")

func _paint_road_corridor(a: Vector2i, b: Vector2i, radius: int, rng: RandomNumberGenerator) -> void:
	var cur := a
	var horizontal_first := rng.randf() > 0.5
	if horizontal_first:
		cur = _paint_road_line_x(cur, b.x, cur.y, radius)
		_paint_road_line_y(cur, b.y, cur.x, radius)
	else:
		cur = _paint_road_line_y(cur, b.y, cur.x, radius)
		_paint_road_line_x(cur, b.x, cur.y, radius)

func _paint_road_line_x(cur: Vector2i, target_x: int, y: int, radius: int) -> Vector2i:
	var step := 1 if target_x > cur.x else -1
	var x := cur.x
	while x != target_x:
		_paint_circle_biome(Vector2i(x,y), radius, "old_road")
		x += step
	_paint_circle_biome(Vector2i(target_x,y), radius, "old_road")
	return Vector2i(target_x, y)

func _paint_road_line_y(cur: Vector2i, target_y: int, x: int, radius: int) -> Vector2i:
	var step := 1 if target_y > cur.y else -1
	var y := cur.y
	while y != target_y:
		_paint_circle_biome(Vector2i(x,y), radius, "old_road")
		y += step
	_paint_circle_biome(Vector2i(x,target_y), radius, "old_road")
	return Vector2i(x, target_y)

func _paint_blob_biome(rng: RandomNumberGenerator, biome: String, count: int, rmin: int, rmax: int) -> void:
	for _i in range(count):
		for _try in range(30):
			var c := Vector2i(rng.randi_range(border_thickness+2, map_width-border_thickness-3), rng.randi_range(border_thickness+2, map_height-border_thickness-3))
			if not is_walkable(c): continue
			if c.distance_to(start_cell) < 8 or c.distance_to(finish_cell) < 6: continue
			_paint_circle_biome(c, rng.randi_range(rmin, rmax), biome)
			break

func _paint_circle_biome(cell: Vector2i, radius: int, biome: String) -> void:
	for y in range(cell.y - radius, cell.y + radius + 1):
		for x in range(cell.x - radius, cell.x + radius + 1):
			if x < 0 or y < 0 or x >= map_width or y >= map_height: continue
			if grid[y][x] == 1: continue
			var dx := x - cell.x
			var dy := y - cell.y
			if dx*dx + dy*dy <= radius*radius:
				biome_grid[y][x] = biome

func get_biome_at_cell(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return "rocky_ridge"
	if grid[cell.y][cell.x] == 1:
		return "rocky_ridge"
	return str(biome_grid[cell.y][cell.x])

func get_biome_at_world(pos: Vector2) -> String:
	return get_biome_at_cell(world_to_grid(pos))

func get_biome_name_ru(biome: String) -> String:
	return str(BIOME_NAMES_RU.get(biome, biome))

func get_move_mult_at_world(pos: Vector2) -> float:
	return float(BIOME_MOVE_MULT.get(get_biome_at_world(pos), 1.0))

func get_carry_mult_at_world(pos: Vector2) -> float:
	return float(BIOME_CARRY_MULT.get(get_biome_at_world(pos), 1.0))

func get_random_walkable_in_biome(rng: RandomNumberGenerator, biome: String, attempts: int = 80) -> Vector2:
	for _i in range(attempts):
		var c := Vector2i(rng.randi_range(border_thickness+1, map_width-border_thickness-2), rng.randi_range(border_thickness+1, map_height-border_thickness-2))
		if is_walkable(c) and str(biome_grid[c.y][c.x]) == biome:
			return grid_to_world(c) + Vector2(tile_size/2.0, tile_size/2.0)
	return Vector2.ZERO

func _tex_as_image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img

func _build_map_texture() -> void:
	var ts: int = maxi(1, tile_size)
	var fade: int = _tile_blend_fade(ts)
	var w: int = map_width * ts
	var h: int = map_height * ts
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	# Kэшируем оба mixed-варианта (v1/v2) каждого биома и скал.
	var pairs: Dictionary = {}
	var rock_pair: Array = [_tex_as_image(ROCK_TEX_V1), _tex_as_image(ROCK_TEX_V2)]
	for biome_k: Variant in BIOME_TEX_V1.keys():
		var b1: Image = _tex_as_image(BIOME_TEX_V1[biome_k])
		var b2: Image = _tex_as_image(BIOME_TEX_V2[biome_k])
		pairs[str(biome_k)] = [b1, b2]
	var cell_count: int = map_width * map_height
	var surf_keys: PackedStringArray = PackedStringArray()
	surf_keys.resize(cell_count)
	var surf_imgs: Array = []
	surf_imgs.resize(cell_count)
	for y in range(map_height):
		var gy: int = y * ts
		for x in range(map_width):
			var gx: int = x * ts
			var dst := Vector2i(gx, gy)
			var ci: int = y * map_width + x
			if int(grid[y][x]) == 1:
				var rv: int = _surface_variant(x, y, "rock_cliff")
				var rimg: Image = rock_pair[rv - 1] as Image
				if rimg != null:
					var rtw: int = rimg.get_width()
					var rth: int = rimg.get_height()
					img.blit_rect(rimg, Rect2i(gx % rtw, gy % rth, ts, ts), dst)
					surf_keys[ci] = "rock:%d" % rv
					surf_imgs[ci] = rimg
				else:
					img.fill_rect(Rect2i(gx, gy, ts, ts), WALL_COLOR)
					img.fill_rect(Rect2i(gx, gy, ts, 4), WALL_TOP_COLOR)
					surf_keys[ci] = "flat_rock"
					surf_imgs[ci] = null
			else:
				var biome := str(biome_grid[y][x]) if biome_grid.size() > y else "meadow"
				var bv: int = _surface_variant(x, y, biome)
				var pair: Array = pairs.get(biome, [])
				var src_img: Image = (pair[bv - 1] as Image) if pair.size() >= 2 else null
				if src_img != null:
					var tw: int = src_img.get_width()
					var th: int = src_img.get_height()
					img.blit_rect(src_img, Rect2i(gx % tw, gy % th, ts, ts), dst)
					surf_keys[ci] = "%s:%d" % [biome, bv]
					surf_imgs[ci] = src_img
				else:
					var col_pair: Array = BIOME_COLORS.get(biome, BIOME_COLORS["meadow"])
					var c: Color = col_pair[0] if ((x + y) % 2 == 0) else col_pair[1]
					img.fill_rect(Rect2i(gx, gy, ts, ts), c)
					surf_keys[ci] = "flat:%s" % biome
					surf_imgs[ci] = null
	# Второй проход: альфа-смешивание соседних НАЗЕМНЫХ тайлов (биомы/варианты).
	# Скалы и стены не смешиваются с землёй: их текстура не заходит на проходимые
	# клетки и наоборот, поэтому граница гор остаётся чёткой.
	if fade > 0:
		var nbr_dx: Array[int] = [-1, 1, 0, 0]
		var nbr_dy: Array[int] = [0, 0, -1, 1]
		var corner_dx: Array[int] = [-1, 1, -1, 1]
		var corner_dy: Array[int] = [-1, -1, 1, 1]
		for y in range(map_height):
			for x in range(map_width):
				var ci: int = y * map_width + x
				var own_key: String = surf_keys[ci]
				if surf_imgs[ci] == null or own_key.begins_with("rock") or own_key.begins_with("flat"):
					continue
				var gx: int = x * ts
				var gy: int = y * ts
				var dst := Vector2i(gx, gy)
				for d in range(4):
					var nx: int = x + nbr_dx[d]
					var ny: int = y + nbr_dy[d]
					if nx < 0 or ny < 0 or nx >= map_width or ny >= map_height:
						continue
					var ni: int = ny * map_width + nx
					var nkey: String = surf_keys[ni]
					if nkey == own_key or nkey.begins_with("rock") or nkey.begins_with("flat"):
						continue
					var nimg: Image = surf_imgs[ni] as Image
					if nimg == null:
						continue
					var masked_all: Array = _masked_edges_for(nkey, nimg, ts, fade)
					var masked: Image = masked_all[d] as Image
					var ntw: int = nimg.get_width()
					var nth: int = nimg.get_height()
					img.blend_rect(masked, Rect2i(gx % ntw, gy % nth, ts, ts), dst)
				# Диагональные соседи — мягкие углы переходов (маски 4..7).
				for d in range(4):
					var nx: int = x + corner_dx[d]
					var ny: int = y + corner_dy[d]
					if nx < 0 or ny < 0 or nx >= map_width or ny >= map_height:
						continue
					var ni: int = ny * map_width + nx
					var nkey: String = surf_keys[ni]
					if nkey == own_key or nkey.begins_with("rock") or nkey.begins_with("flat"):
						continue
					var nimg: Image = surf_imgs[ni] as Image
					if nimg == null:
						continue
					var masked_all: Array = _masked_edges_for(nkey, nimg, ts, fade)
					var masked: Image = masked_all[4 + d] as Image
					var ntw: int = nimg.get_width()
					var nth: int = nimg.get_height()
					img.blend_rect(masked, Rect2i(gx % ntw, gy % nth, ts, ts), dst)
	_map_tex = ImageTexture.create_from_image(img)

func _draw() -> void:
	# Карта статична: рисуем её одной заранее собранной текстурой (1 draw call).
	if _map_tex == null:
		_build_map_texture()
	if _map_tex != null:
		draw_texture(_map_tex, Vector2.ZERO)
	# В debug-режиме поверх текстуры рисуем всю сетку (196 линий, перерисовка только при переключении).
	if debug_draw:
		for x in range(0, map_width + 1):
			var px := float(x * tile_size)
			draw_line(Vector2(px, 0.0), Vector2(px, float(map_height * tile_size)), GRID_LINE_COLOR, 1.0)
		for y in range(0, map_height + 1):
			var py := float(y * tile_size)
			draw_line(Vector2(0.0, py), Vector2(float(map_width * tile_size), py), GRID_LINE_COLOR, 1.0)
	# Start / Finish markers
	_draw_marker(start_cell, START_COLOR, "СТАРТ")
	_draw_marker(finish_cell, FINISH_COLOR, "ФИНИШ")

func _draw_marker(cell: Vector2i, color: Color, label: String) -> void:
	var center := grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	draw_circle(center, tile_size * 0.8, Color(color.r, color.g, color.b, 0.25))
	draw_arc(center, tile_size * 0.8, 0, TAU, 24, color, 2.0)
	draw_circle(center, tile_size * 0.25, color)
	# Label via draw_string requires a font; skip in minimal prototype (HUD shows coords).
