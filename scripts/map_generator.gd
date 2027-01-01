extends Node2D
## Procedural top-down map generator (prototype).
## Generates walkable ground + walls using cellular automata, ensures start->finish path.
## Provides grid/world conversion and AStarGrid2D pathfinding.

class_name MapGenerator
const RunMetrics = preload("res://scripts/run_metrics.gd")
const BiomeObjects = preload("res://scripts/biome_objects.gd")
const MapgenWeights = preload("res://scripts/mapgen_weights.gd")

signal map_generated

@export var map_width: int = 320
@export var map_height: int = 240
@export var tile_size: int = 32
@export var wall_chance: float = 0.42
@export var smooth_steps: int = 4
@export var border_thickness: int = 2
@export var map_seed: int = 0
const Profile = preload("res://scripts/map_profile.gd")
var profile: Profile
var crossing := Vector2i(-1, -1)

var grid: Array = [] # 2D: 0 = floor, 1 = wall
var biome_grid: Array = [] # 2D: String biome id
var astar: AStarGrid2D
const PATH_CACHE_MAX := 512
var _path_cache: Dictionary = {}
var _path_cache_order: Array = []
var path_cache_hits: int = 0
var path_cache_misses: int = 0
var start_cell: Vector2i = Vector2i(2, 2)
var finish_cell: Vector2i = Vector2i(317, 237)
var debug_draw: bool = false
# --- «Тракт 2.0»: сплайн-маршрут, зоны и резервы площадок ---
var route_cells: Array[Vector2i] = []
var route_world: PackedVector2Array = PackedVector2Array()
var route_dist: Array = [] # 2D int: расстояние в клетках до маршрута (8-соседство)
var reserved_sites: Array[Dictionary] = [] # {kind, cell, radius}
var generation_report: Dictionary = {}
# Этап1 MapgenSpecReview: поля весов биомов по спеке — ТОЛЬКО диагностика (отчёт/debug),
# генерация (biome_grid/дороги/объекты) их не читает. Веса считаются только на больших картах.
var weight_fields_enabled: bool = false
var weight_grid: Array = []  # 4×PackedFloat32Array [meadow, dark_forest, bog, rocky_ridge] (сглаженные)
var weight_debug: bool = false  # включить отладочный слой весов в debug_draw
# Этап2 MapgenSpecReview: биомы клеток считаются как argmax весов F1/F2/F3 с региональным
# баз-бонусом (регион остаётся якорем). false — прежние пороги height/moisture (откат/сравнение).
var biome_weights_enabled: bool = true
const REGION_ANCHOR_BONUS := 0.30
var weight_debug_cost: bool = false  # вместо весов рисовать стоимость дорожного A*
# P1 (30.12.2026): мягкие границы биомов — warp-шум в argmax, переходная маска для скаттера.
var _warp_nx: FastNoiseLite = null
var _warp_ny: FastNoiseLite = null
var edge_mask: PackedByteArray = PackedByteArray()
const WARP_SIGMA := 1.5
# Этап4б (схема C): декор-хуторы — 16–24 малых поселения как якоря дорог (визуальный слой).
var decoration_hutors: Array = []  # [{cell: Vector2i, kind: int}]
var _hutor_images: Array = []
const HUTOR_PATHS := ["res://assets/textures/villages/hutor_a.png", "res://assets/textures/villages/hutor_b.png", "res://assets/textures/villages/hutor_c.png"]
var _ridge_anchors: Array[Vector2i] = []
# --- Этап B: биомные регионы (Вороной), граф дорог ---
var region_grid: Array = [] # 2D int: индекс региона
var regions: Array[Dictionary] = [] # {id, center, biome}
var region_edges: Array = [] # [[a,b], ...]
var region_adjacency: Dictionary = {} # int -> Array[int]
var road_edges: Array = [] # [[a,b], ...]
var route_regions: Array[int] = []
var road_cells: Array[Vector2i] = []
var road_dist: Array = []
# --- Этап C: рельеф, влажность, псевдорека и броды ---
var height_grid: Array = [] # 2D float 0..1
var moisture_grid: Array = [] # 2D float 0..1
var river_cells: Array[Vector2i] = []
var river_set: Dictionary = {}   # ключ y*W+x — клетка русла (для гардов стен/хребтов)
var lake_cells: Dictionary = {}  # р13: клетки озёр (ядро воды; текстура как у реки)
var lake_info: Array = []        # р13: [{shape, center, radius, cells}] для отчёта
var ford_cells: Array[Vector2i] = []
var river_dist: Array = []
# р8: визуальный слой воды — ядро реки (deep) и кольцо-переход (shallow).
# Ключ — y*map_width+x. Биом клеток НЕ меняется (контракт bog/old_road цел).
var water_cells: Dictionary = {}
var shallow_cells: Dictionary = {}
# р11: пересечения дороги с рекой (мосты) и декоративные броды — данные для оверлея.
var river_crossings: Array = []   # {center: Vector2, angle: float, deck_px: float}
var extra_fords: Array = []       # {cell: Vector2i, pos: Vector2, angle: float}
# --- Биомные объекты (этап 1: сетка/визуал/API, без влияния на ИИ и AStar) ---
var object_grid: PackedByteArray = PackedByteArray() # 0 = пусто, 1..N = индекс в _object_ids
var _object_ids: PackedStringArray = PackedStringArray()
var small_grid: PackedByteArray = PackedByteArray()
var decal_grid: PackedByteArray = PackedByteArray()
var _biome_class_indices: Dictionary = {}
var _object_defs: Array[Dictionary] = []
var _biome_object_indices: Dictionary = {} # biome -> Array[int] (1-based)
var _object_images: Dictionary = {} # int index -> Image (ленивая загрузка для чанков)
var _object_catalog_loaded: bool = false
var _object_images_ready: bool = false
# --- Чанковая отрисовка карты ---
# Карта режется на чанки CHUNK_CELLS×CHUNK_CELLS клеток (16×16 = 512×512 px при tile_size=32).
# Текстуры чанков собираются лениво при попадании в камеру и хранятся в LRU-кэше,
# поэтому нет одной огромной текстуры и лимита GPU на её размер.
const CHUNK_CELLS: int = 16
var chunk_cache_limit: int = 128
var _chunks: Dictionary = {} # Vector2i(ccx, ccy) -> ImageTexture
var _chunk_order: Array[Vector2i] = []
var _chunk_build_count: int = 0
var _chunk_evict_count: int = 0
var _surface_cache_ready: bool = false
var _surf_keys: PackedStringArray = PackedStringArray()
var _surf_imgs: Array = []
var _tile_pairs: Dictionary = {}
var _rock_pair: Array = []
var _last_visible_chunks: Rect2i = Rect2i(-99999, -99999, 0, 0)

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
# р8: визуальный слой воды (логика/проходимость не меняются — биом реки остаётся bog).
const WATER_TEX := preload("res://assets/textures/biomes/water_v1.png")
const WATER_SHALLOW_TEX := preload("res://assets/textures/biomes/water_shallow_v1.png")
# р11: мосты (3 части) и броды — визуальный слой поверх реки (см. scripts/world/river_crossings.gd).
const BRIDGE_START_TEX := preload("res://assets/textures/props/bridge_start.png")
const BRIDGE_DECK_TEX := preload("res://assets/textures/props/bridge_deck.png")
const BRIDGE_END_TEX := preload("res://assets/textures/props/bridge_end.png")
const FORD_TEX := preload("res://assets/textures/props/ford.png")
# Альфа-смешивание соседних тайлов поверхностей (P1-ассеты mixed v1/v2 + биомы).
const SURFACE_EDGE_LEFT := 0
const SURFACE_EDGE_RIGHT := 1
const SURFACE_EDGE_TOP := 2
const SURFACE_EDGE_BOTTOM := 3
const TILE_BLEND_FADE_RATIO := 0.45
const TILE_BLEND_STRENGTH := 0.5
static var _masked_edge_cache: Dictionary = {}
var _biome_tex_set: Dictionary = {}
var _rock_tex: Texture2D = null

func _ready() -> void:
	# Карта — самый нижний слой (z=-2): деревни (z=-1) и все юниты (z=0) рисуются
	# поверх тайлов, старт/финиш-маркеры остаются на карте под артом деревень.
	z_index = -2

func _pick_biome_texture_set() -> void:
	# Базовый набор для совместимости; при сборке карты используются оба mixed-варианта.
	var use_v2: bool = int(map_seed) % 2 == 1
	_biome_tex_set = BIOME_TEX_V2 if use_v2 else BIOME_TEX_V1
	_rock_tex = ROCK_TEX_V2 if use_v2 else ROCK_TEX_V1
	_invalidate_chunks()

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
	var fall := PackedFloat32Array()
	fall.resize(ts)
	for d in range(ts):
		fall[d] = _tile_edge_alpha(d, fade, TILE_BLEND_STRENGTH)
	# Сначала накладываем горизонтального соседа, затем вертикального и диагональ.
	# Для весов x и y диагональ получает xy, вертикаль — (1-x)y.
	# Последний слой ослабит предыдущий в (1-xy) раз, учитываем это заранее.
	for y in range(h):
		var dy := y % ts
		var top := fall[dy]
		var bottom := fall[ts - 1 - dy]
		for x in range(w):
			var dx := x % ts
			var left := fall[dx]
			var right := fall[ts - 1 - dx]
			var horizontal := left + right
			var idx := (y * w + x) * 4 + 3
			data_l[idx] = roundi(255 * left)
			data_r[idx] = roundi(255 * right)
			data_t[idx] = roundi(255 * top * (1 - horizontal) / (1 - horizontal * top))
			data_b[idx] = roundi(255 * bottom * (1 - horizontal) / (1 - horizontal * bottom))
			data_tl[idx] = roundi(255 * left * top)
			data_tr[idx] = roundi(255 * right * top)
			data_bl[idx] = roundi(255 * left * bottom)
			data_br[idx] = roundi(255 * right * bottom)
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
	"water": [Color(0.20, 0.33, 0.36), Color(0.18, 0.30, 0.33)],
	"water_shallow": [Color(0.55, 0.55, 0.44), Color(0.52, 0.52, 0.42)],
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
	var t_gen0: int = Time.get_ticks_usec()
	generate_data()
	_pick_biome_texture_set()
	queue_redraw()
	map_generated.emit()
	if generation_report is Dictionary:
		generation_report["gen_ms"] = snappedf(float(Time.get_ticks_usec() - t_gen0) / 1000.0, 0.1)

# Генерация атласа не требует текстур, сигналов или доступа к дереву сцены.
func generate_data() -> void:
	# Этап 8: на 320×240 (area>30000) чанков становится 300 (20×15) — старый
	# кэш 128 дал бы LRU-тряску при отдалённой камере; малые карты без изменений.
	chunk_cache_limit = 256 if map_width * map_height > 30000 else 128
	if map_seed == 0:
		map_seed = randi()
	crossing = Vector2i(-1,-1)
	_invalidate_chunks()
	route_cells.clear()
	route_world = PackedVector2Array()
	water_cells.clear()
	shallow_cells.clear()
	river_crossings.clear()
	extra_fords.clear()
	river_set.clear()
	lake_cells.clear()
	lake_info.clear()
	reserved_sites.clear()
	_ridge_anchors.clear()
	_walk_comp = []
	generation_report = {"seed": map_seed, "repairs": 0, "mode": "small" if _is_small_map() else "biome_regions"}
	object_grid.resize(maxi(0, map_width) * maxi(0, map_height))
	if object_grid.size() > 0:
		object_grid.fill(0)
	_init_grid()
	_apply_borders()
	if _is_small_map():
		_generate_small_map()
	else:
		_generate_main_map()
	_update_object_report()
	_build_astar()
	var path := astar.get_id_path(start_cell, finish_cell)
	if path.is_empty():
		# Ремонт связности: прорубаем сам маршрут и пересобираем AStar.
		for c: Vector2i in route_cells:
			_clear_around(c, 3)
		_clear_around(start_cell, 4)
		_clear_around(finish_cell, 4)
		_build_astar()
		path = astar.get_id_path(start_cell, finish_cell)
		generation_report["repairs"] = int(generation_report.get("repairs", 0)) + 1
	_finalize_generation_report(not path.is_empty())
	if profile != null:
		var valid := profile.accepts(start_cell, finish_cell, map_width, route_regions, crossing)
		if profile.require_crossing:
			valid = valid and crossing in ford_cells and not astar.get_id_path(start_cell, crossing).is_empty()
		generation_report["profile_valid"] = valid and not path.is_empty()

func _is_small_map() -> bool:
	return map_width < 32 or map_height < 24

func _generate_small_map() -> void:
	# Компактные тестовые карты: прежний простой контур, без тяжёлых слоёв.
	_pick_start_finish()
	_carve_corridor(start_cell, finish_cell, 2)
	_clear_around(start_cell, 2)
	_clear_around(finish_cell, 2)
	_build_astar()
	var path := astar.get_id_path(start_cell, finish_cell)
	if path.is_empty():
		_carve_corridor(start_cell, finish_cell, 4)
		_clear_around(start_cell, 3)
		_clear_around(finish_cell, 3)
		_build_astar()
		path = astar.get_id_path(start_cell, finish_cell)
		generation_report["repairs"] = int(generation_report.get("repairs", 0)) + 1
	route_cells.clear()
	for c: Vector2i in path:
		route_cells.append(c)
	_rebuild_route_world()
	route_dist = _distance_field(route_cells)
	_paint_road_cells(route_cells, 1)
	_paint_circle_biome(start_cell, 2, "meadow")
	_paint_circle_biome(finish_cell, 2, "old_road")
	_reserve_initial_sites()

func _generate_main_map() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = map_seed + 101
	_build_biome_regions(rng)
	_choose_route_regions(rng)
	_assign_region_biomes(rng)
	_build_heightmap(rng)
	_plan_route_via_regions(rng)
	# Калибровка р3 (A1): веса биомов должны быть готовы ДО _build_road_graph (иначе
	# skip_mst_paint видел пустой weight_grid и MST-дороги строились поверх сети).
	if biome_weights_enabled:
		_prepare_biome_weights()
	_build_road_graph(rng)
	route_dist = _distance_field(route_cells)
	road_dist = _distance_field(road_cells)
	_generate_river(rng)
	_mark_fords()
	_clear_road_corridors()
	_clear_around(start_cell, 5)
	_clear_around(finish_cell, 4)
	_generate_ridges(rng)

	_clear_around(start_cell, 5)
	_clear_around(finish_cell, 4)
	_apply_region_biomes()
	_generate_lakes(rng)
	_reserve_initial_sites()
	if crossing.x >= 0:
		reserve_site("crossing", crossing, 3)

func _choose_campaign_route(rng: RandomNumberGenerator, margin: int) -> void:
	# Зоны сложности: три зоны по удалённости от спавна (ближняя/средняя/дальняя треть карты).
	# Спавн — у левого края; портал — в третьей (дальней) зоне, в противоположной от спавна
	# части карты, не в углу (решение заказчика 30.12.2026).
	var left_y := rng.randi_range(margin, map_height - margin - 1)
	# Вызов сохранён ради прежнего потока RNG (раньше задавал высоту финиша на правом краю).
	var right_y := rng.randi_range(margin, map_height - margin - 1)
	start_cell = Vector2i(margin, left_y)
	var origin := get_region_at_cell(start_cell)
	var edge_pad: int = 8  # «не в углу»: отступ от периметра
	var x_lo: int = mini(map_width - margin - edge_pad - 1, int(ceil(float(map_width) * 2.0 / 3.0)))
	var x_hi: int = map_width - margin - edge_pad
	var top_half: bool = left_y < map_height / 2
	var y_lo: int = margin + edge_pad if top_half else int(map_height / 2)
	var y_hi: int = int(map_height / 2) if top_half else map_height - margin - edge_pad
	var cands: Array = []
	for y in range(y_lo, y_hi):
		for x in range(x_lo, x_hi):
			if grid[y][x] == 1:
				continue
			if get_region_at_cell(Vector2i(x, y)) == origin:
				continue
			cands.append(Vector2i(x, y))
	if not cands.is_empty():
		# Случайный кандидат в дальней зоне (не в углу — отступ edge_pad уже применён).
		finish_cell = cands[rng.randi_range(0, cands.size() - 1)]
	else:
		# Фолбэк: прежний скан правого края (другой регион).
		var best := -INF
		for x in range(map_width - margin - 1, margin + ceili(map_width * 0.5) - 1, -1):
			for y in range(margin, map_height - margin):
				if get_region_at_cell(Vector2i(x, y)) == origin:
					continue
				var score := -float(absi(y - left_y))
				if score > best:
					best = score
					finish_cell = Vector2i(x, y)
			if best > -INF:
				break
	route_regions = _region_path(origin, get_region_at_cell(finish_cell))

func _build_biome_regions(rng: RandomNumberGenerator) -> void:
	var area: int = map_width * map_height
	var count: int = clampi(7 + int(round(float(area) / 30000.0)), 8, 10)
	if area > 15000:
		count = clampi(8 + int(round(float(area) / 20000.0)), 10, 12)
	# Этап 8 (320×240, area 76800): целевая плотность ~4800 клеток на регион → 16.
	# Кап 12 старой ветки достигается только на больших картах; все размеры
	# ≤160×120 идут по прежним веткам и генерируются без изменений.
	if area > 30000:
		count = clampi(int(round(float(area) / 4800.0)), 14, 18)
	regions.clear()
	region_grid.clear()
	region_edges.clear()
	region_adjacency.clear()
	var min_margin: int = border_thickness + 4
	var min_dist: float = sqrt(float(area) / float(maxi(1, count))) * 0.62
	var seeds: Array[Vector2i] = []
	var attempts: int = 0
	while seeds.size() < count and attempts < count * 160:
		attempts += 1
		var c := Vector2i(rng.randi_range(min_margin, map_width - min_margin - 1), rng.randi_range(min_margin, map_height - min_margin - 1))
		var ok: bool = true
		for sd: Vector2i in seeds:
			if sd.distance_to(c) < min_dist:
				ok = false
				break
		if not ok and attempts < count * 80:
			continue
		seeds.append(c)
	for i in range(seeds.size()):
		regions.append({"id": i, "center": seeds[i], "biome": "meadow"})
	var n_reg: int = regions.size()
	# Таблицы по x, y и x+y сохраняют точность и порядок сложения исходного шума.
	var noise_x := PackedFloat64Array()
	var noise_y := PackedFloat64Array()
	var noise_diag := PackedFloat64Array()
	for x in range(map_width):
		for i in range(n_reg):
			noise_x.append(sin(x * 0.11 + i * 1.7))
	for y in range(map_height):
		for i in range(n_reg):
			noise_y.append(cos(y * 0.13 + i * 2.3))
	for diagonal in range(map_width + map_height - 1):
		for i in range(n_reg):
			noise_diag.append(sin(diagonal * 0.07 + i * 0.9))
	# Вороной с шумной границей + лёгкое сглаживание, чтобы регионы были крупными и связными.
	for y in range(map_height):
		var row: Array = []
		row.resize(map_width)
		for x in range(map_width):
			var best: int = 0
			var best_d: float = 1e18
			for i in range(n_reg):
				var sc: Vector2i = seeds[i]
				var dx: float = float(x - sc.x)
				var dy: float = float(y - sc.y)
				var base: float = sqrt(dx * dx + dy * dy)
				var wobble := (noise_x[x * n_reg + i] + noise_y[y * n_reg + i] + noise_diag[(x + y) * n_reg + i]) * 0.8
				var d: float = base + wobble
				if d < best_d:
					best_d = d
					best = i
			row[x] = best
		region_grid.append(row)
	for _pass in range(2):
		_smooth_region_grid()
	for i in range(n_reg):
		var sc2: Vector2i = regions[i]["center"]
		region_grid[sc2.y][sc2.x] = i
	region_adjacency.clear()
	for i in range(n_reg):
		region_adjacency[i] = []
	var seen: Dictionary = {}
	for y in range(border_thickness, map_height - border_thickness):
		for x in range(border_thickness, map_width - border_thickness):
			var a: int = int(region_grid[y][x])
			for off: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= map_width or ny >= map_height:
					continue
				var b: int = int(region_grid[ny][nx])
				if a == b:
					continue
				var lo: int = mini(a, b)
				var hi: int = maxi(a, b)
				var key: String = "%d-%d" % [lo, hi]
				if seen.has(key):
					continue
				seen[key] = true
				region_edges.append([lo, hi])
				(region_adjacency[lo] as Array).append(hi)
				(region_adjacency[hi] as Array).append(lo)

func _smooth_region_grid() -> void:
	if region_grid.is_empty():
		return
	var counts := PackedInt32Array()
	counts.resize(regions.size())
	var copy: Array = []
	for row: Array in region_grid:
		copy.append(row.duplicate())
	for y in range(border_thickness + 1, map_height - border_thickness - 1):
		var above: Array = region_grid[y - 1]
		var middle: Array = region_grid[y]
		var below: Array = region_grid[y + 1]
		for x in range(border_thickness + 1, map_width - border_thickness - 1):
			# Пять одинаковых клеток уже дают большинство в окне 3×3.
			var center: int = middle[x]
			if middle[x-1] == center and middle[x+1] == center and above[x] == center and below[x] == center:
				continue
			counts.fill(0)
			for dy in range(-1, 2):
				var row: Array = region_grid[y + dy]
				for dx in range(-1, 2):
					var id: int = row[x + dx]
					counts[id] += 1
					if counts[id] == 5:
						copy[y][x] = id
						break
	region_grid = copy

func _choose_route_regions(rng: RandomNumberGenerator) -> void:
	# Старт/финиш: разные квадранты/стороны; регионы — ближайшие к углам, маршрут — по графу регионов.
	var m: int = border_thickness + 2
	var ix0: int = m + 1; var iy0: int = m + 1
	var ix1: int = map_width - m - 2; var iy1: int = map_height - m - 2
	var band_x: int = maxi(2, int(float(map_width) * 0.16))
	var band_y: int = maxi(2, int(float(map_height) * 0.18))
	var p_start: Vector2 = Vector2(ix0, iy0)
	var p_finish: Vector2 = Vector2(ix1, iy1)
	if profile != null:
		_choose_campaign_route(rng, ix0)
		return
	if rng.randf() < 0.35:
		# Верх → низ, x в центральной части.
		var mid_x0: int = maxi(ix0, int(float(map_width) * 0.26))
		var mid_x1: int = mini(ix1, int(float(map_width) * 0.74))
		var x_band: int = maxi(2, int(float(map_width) * 0.10))
		var top_left: bool = rng.randf() < 0.5
		p_start = Vector2(rng.randi_range(mid_x0, mini(mid_x1, mid_x0 + x_band)) if top_left else rng.randi_range(maxi(mid_x0, mid_x1 - x_band), mid_x1), rng.randi_range(iy0, iy0 + band_y))
		p_finish = Vector2(rng.randi_range(maxi(mid_x0, mid_x1 - x_band), mid_x1) if top_left else rng.randi_range(mid_x0, mini(mid_x1, mid_x0 + x_band)), rng.randi_range(iy1 - band_y, iy1))
	else:
		# Лево → право, y сверху/снизу.
		var left_top: bool = rng.randf() < 0.5
		p_start = Vector2(rng.randi_range(ix0, ix0 + band_x), rng.randi_range(iy0, iy0 + band_y) if left_top else rng.randi_range(iy1 - band_y, iy1))
		p_finish = Vector2(rng.randi_range(ix1 - band_x, ix1), rng.randi_range(iy1 - band_y, iy1) if left_top else rng.randi_range(iy0, iy0 + band_y))
	var start_region: int = 0
	var best_sd: float = 1e18
	for i in range(regions.size()):
		var c: Vector2i = regions[i]["center"]
		var d: float = Vector2(c).distance_to(p_start)
		if d < best_sd:
			best_sd = d
			start_region = i
	var finish_region: int = start_region
	var best_fd: float = -1.0
	var sc: Vector2i = regions[start_region]["center"]
	for i in range(regions.size()):
		if i == start_region:
			continue
		var c2: Vector2i = regions[i]["center"]
		var d2: float = Vector2(c2).distance_to(Vector2(sc))
		# Предпочитаем регион рядом с целевым финишем и не соседний со стартом.
		var target_d: float = Vector2(c2).distance_to(p_finish)
		var score: float = d2 - target_d * 0.35
		if (region_adjacency.get(start_region, []) as Array).has(i):
			score -= 30.0
		if score > best_fd:
			best_fd = score
			finish_region = i
	# Путь по графу регионов (BFS).
	route_regions = _region_path(start_region, finish_region)
	if route_regions.size() < 3:
		# Если попали в соседний регион — берём самый дальний.
		var alt: int = start_region
		var alt_d: float = -1.0
		for i in range(regions.size()):
			if i == start_region:
				continue
			var c3: Vector2i = regions[i]["center"]
			var dd: float = Vector2(c3).distance_to(Vector2(sc))
			if dd > alt_d:
				alt_d = dd
				alt = i
		finish_region = alt
		route_regions = _region_path(start_region, finish_region)
	# Стартовая и финишная клетки внутри своих регионов, ближе к выбранным сторонам.
	start_cell = _pick_region_cell_near(start_region, p_start, ix0, iy0, ix1, iy1)
	finish_cell = _pick_region_cell_near(finish_region, p_finish, ix0, iy0, ix1, iy1)
	if start_cell == finish_cell:
		finish_cell = _pick_region_cell_near(finish_region, Vector2(ix1, iy1), ix0, iy0, ix1, iy1)

func _region_path(from_r: int, to_r: int) -> Array[int]:
	var out: Array[int] = []
	var prev: Dictionary = {from_r: -1}
	var queue: Array[int] = [from_r]
	var head: int = 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		if cur == to_r:
			break
		for nb: Variant in region_adjacency.get(cur, []):
			var n: int = int(nb)
			if not prev.has(n):
				prev[n] = cur
				queue.append(n)
	if not prev.has(to_r):
		return [from_r, to_r]
	var rev: Array[int] = []
	var at: int = to_r
	while at != -1:
		rev.append(at)
		at = int(prev.get(at, -1))
	rev.reverse()
	return rev

func _pick_region_cell_near(region_id: int, target: Vector2, ix0: int, iy0: int, ix1: int, iy1: int) -> Vector2i:
	var best := Vector2i(int(target.x), int(target.y))
	var best_d: float = 1e18
	for y in range(iy0, iy1 + 1):
		for x in range(ix0, ix1 + 1):
			if int(region_grid[y][x]) != region_id:
				continue
			var d: float = Vector2(x, y).distance_to(target)
			if d < best_d:
				best_d = d
				best = Vector2i(x, y)
	best.x = clampi(best.x, ix0, ix1)
	best.y = clampi(best.y, iy0, iy1)
	return best

func _assign_region_biomes(rng: RandomNumberGenerator) -> void:
	var n_reg: int = regions.size()
	if profile != null:
		# Сохраняем по одному региону остальных биомов для ресурсов и поселений.
		var spare: Array[int] = []
		for i in range(n_reg):
			regions[i]["biome"] = profile.biome
			if not route_regions.has(i):
				spare.append(i)
		spare.append_array(route_regions)
		for other in ["meadow", "dark_forest", "rocky_ridge", "bog"]:
			if other != profile.biome and not spare.is_empty():
				regions[spare.pop_front()]["biome"] = other
		return
	var assigned: Array = []
	assigned.resize(n_reg)
	for i in range(n_reg):
		assigned[i] = ""
	if route_regions.size() >= 2:
		assigned[route_regions[0]] = "meadow"
		var last_idx: int = route_regions.size() - 1
		assigned[route_regions[last_idx]] = "dark_forest"
		if route_regions.size() >= 4:
			assigned[route_regions[last_idx - 1]] = "dark_forest"
		for k in range(1, route_regions.size() - 1):
			if str(assigned[route_regions[k]]) == "":
				assigned[route_regions[k]] = "meadow"
	var remaining: Array[int] = []
	for i in range(n_reg):
		if str(assigned[i]) == "":
			remaining.append(i)
	var need: Array[String] = ["bog", "rocky_ridge"]
	for r_i in range(remaining.size()):
		var rid: int = remaining[r_i]
		if r_i < need.size():
			assigned[rid] = need[r_i]
		else:
			assigned[rid] = ["meadow", "dark_forest", "bog", "rocky_ridge"][rng.randi_range(0, 3)]
	if not assigned.has("bog"):
		assigned[remaining[0] if remaining.size() > 0 else 0] = "bog"
	if not assigned.has("rocky_ridge"):
		var fallback_id: int = remaining[mini(1, remaining.size() - 1)] if remaining.size() > 0 else 0
		assigned[fallback_id] = "rocky_ridge"
	if not assigned.has("meadow"):
		assigned[route_regions[0] if route_regions.size() > 0 else 0] = "meadow"
	for i in range(n_reg):
		regions[i]["biome"] = str(assigned[i])

func _build_heightmap(rng: RandomNumberGenerator) -> void:
	height_grid.clear()
	moisture_grid.clear()
	var n_height := FastNoiseLite.new()
	n_height.seed = map_seed + 202
	n_height.frequency = 0.032
	n_height.fractal_octaves = 2
	var n_moist := FastNoiseLite.new()
	n_moist.seed = map_seed + 303
	n_moist.frequency = 0.026
	n_moist.fractal_octaves = 2
	for y in range(map_height):
		var hrow: Array = []
		var mrow: Array = []
		hrow.resize(map_width)
		mrow.resize(map_width)
		for x in range(map_width):
			var rid: int = int(region_grid[y][x]) if region_grid.size() > y and region_grid[y].size() > x else -1
			var rb: String = str(regions[rid].get("biome", "meadow")) if rid >= 0 and rid < regions.size() else "meadow"
			var h: float = n_height.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var m: float = n_moist.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			match rb:
				"rocky_ridge":
					h += 0.28
					m -= 0.12
				"bog":
					h -= 0.25
					m += 0.27
				"dark_forest":
					h += 0.04
					m += 0.10
				_:
					h -= 0.03
					m -= 0.02
			hrow[x] = clampf(h, 0.0, 1.0)
			mrow[x] = clampf(m, 0.0, 1.0)
		height_grid.append(hrow)
		moisture_grid.append(mrow)

func _generate_river(rng: RandomNumberGenerator) -> void:
	river_cells.clear()
	ford_cells.clear()
	river_dist.clear()
	if route_world.size() < 2:
		return
	# Река пересекает тракт в одной точке (будущий брод) и уходит к двум краям карты.
	var t: float = rng.randf_range(0.35, 0.65)
	var river_center: Vector2 = _route_point_at(t)
	if profile != null and profile.require_crossing:
		var mid_x := (start_cell.x + finish_cell.x) / 2
		for cell in route_cells:
			if cell.x == mid_x:
				crossing = cell
				river_center = grid_to_world(cell) + Vector2.ONE * tile_size * 0.5
				break
	var tangent: Vector2 = _route_tangent_at(t)
	var across: Vector2 = Vector2(-tangent.y, tangent.x)
	var edge_a_cell: Vector2i = _ray_to_border_cell(river_center, across)
	var edge_b_cell: Vector2i = _ray_to_border_cell(river_center, -across)
	if edge_a_cell == edge_b_cell:
		return
	var wa: Vector2 = grid_to_world(edge_a_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	var wb: Vector2 = grid_to_world(edge_b_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	# Изгиб русла пропорционален ширине карты (этап 8): на 160×120 и меньше —
	# прежние ±110 px, на 320×240 — ±220 px, чтобы длинный луч не был прямым.
	var bend: float = 110.0 if map_width <= 160 else 110.0 * float(map_width) / 160.0
	var mid1: Vector2 = wa.lerp(river_center, 0.5) + tangent * rng.randf_range(-bend, bend)
	var mid2: Vector2 = river_center.lerp(wb, 0.5) + tangent * rng.randf_range(-bend, bend)
	var mid1_c: Vector2i = _clamp_map_cell(world_to_grid(mid1), 4)
	var mid2_c: Vector2i = _clamp_map_cell(world_to_grid(mid2), 4)
	var pts: Array[Vector2] = [Vector2(edge_a_cell), Vector2(mid1_c), Vector2(world_to_grid(river_center)), Vector2(mid2_c), Vector2(edge_b_cell)]
	var smooth: Array[Vector2] = pts.duplicate()
	for _it in range(2):
		var nxt: Array[Vector2] = []
		nxt.append(smooth[0])
		for i in range(smooth.size() - 1):
			var a: Vector2 = smooth[i]
			var b: Vector2 = smooth[i + 1]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		nxt.append(smooth[smooth.size() - 1])
		smooth = nxt
	if crossing.x >= 0:
		# Сглаживание русла не должно сдвинуть его с обязательного брода.
		smooth[smooth.size() / 2] = Vector2(crossing)
	var line_cells: Array[Vector2i] = []
	var prev_c: Vector2i = Vector2i(roundi(smooth[0].x), roundi(smooth[0].y))
	for i in range(1, smooth.size()):
		var next_c: Vector2i = Vector2i(roundi(smooth[i].x), roundi(smooth[i].y))
		_tmp_line_cells(prev_c, next_c, line_cells)
		prev_c = next_c
	var seen: Dictionary = {}
	for c: Vector2i in line_cells:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nc := Vector2i(c.x + dx, c.y + dy)
				if nc.x < 0 or nc.y < 0 or nc.x >= map_width or nc.y >= map_height:
					continue
				if nc.distance_to(start_cell) < 5 or nc.distance_to(finish_cell) < 5:
					continue
				var key: int = nc.y * map_width + nc.x
				if seen.has(key):
					continue
				seen[key] = true
				river_cells.append(nc)
	# р12: река уходит за карту — доводим оба конца до самого края (через рамку).
	for ei in range(2):
		var ext_dir_v: Vector2 = across if ei == 0 else -across
		# Шаг строго по доминирующей оси: диагональный марш рвёт полосу на4-связности.
		var dcell: Vector2i
		if absf(ext_dir_v.x) >= absf(ext_dir_v.y):
			dcell = Vector2i(1 if ext_dir_v.x > 0.0 else -1, 0)
		else:
			dcell = Vector2i(0, 1 if ext_dir_v.y > 0.0 else -1)
		var cur: Vector2i = edge_a_cell if ei == 0 else edge_b_cell
		for _j in range(map_width + map_height):
			cur += dcell
			if cur.x < 0 or cur.y < 0 or cur.x >= map_width or cur.y >= map_height:
				break
			var ekey: int = cur.y * map_width + cur.x
			if seen.has(ekey):
				continue
			seen[ekey] = true
			river_cells.append(cur)
	for rc: Vector2i in river_cells:
		river_set[rc.y * map_width + rc.x] = true
	river_dist = _distance_field(river_cells)

func _ray_to_border_cell(origin_world: Vector2, dir: Vector2) -> Vector2i:
	var ts: float = float(tile_size)
	var start_c: Vector2i = world_to_grid(origin_world)
	var last: Vector2i = start_c
	var step: Vector2 = dir.normalized() * 8.0
	var p: Vector2 = origin_world
	# р12: лимит был400 шагов (3200 px) — на320×240 луч не доходил до рамки и река
	# обрывалась посреди карты; хватает худшего случая (две диагонали карты).
	for _i in range((map_width + map_height) * 2):
		p += step
		var c: Vector2i = world_to_grid(p)
		if c.x < border_thickness or c.y < border_thickness or c.x >= map_width - border_thickness or c.y >= map_height - border_thickness:
			return last
		last = c
	return last

func _clamp_map_cell(c: Vector2i, margin: int) -> Vector2i:
	return Vector2i(clampi(c.x, margin, map_width - margin - 1), clampi(c.y, margin, map_height - margin - 1))

# На сетке без препятствий шаг по диагонали стоит столько же, сколько по прямой.
# Два прохода дают точное расстояние до ближайшего источника в 8-соседстве.
func _distance_field(sources: Array[Vector2i]) -> Array:
	const FAR := 9999
	# Рамка позволяет читать соседей без проверки границ в цикле.
	var stride := map_width + 2
	var dist := PackedInt32Array()
	dist.resize(stride * (map_height + 2))
	dist.fill(FAR)
	for c in sources:
		if c.x >= 0 and c.y >= 0 and c.x < map_width and c.y < map_height:
			dist[(c.y + 1) * stride + c.x + 1] = 0
	for y in range(1, map_height + 1):
		var start := y * stride + 1
		for i in range(start, start + map_width):
			var above := i - stride
			var nearest := mini(dist[i - 1], dist[above])
			nearest = mini(nearest, mini(dist[above - 1], dist[above + 1]))
			dist[i] = mini(dist[i], nearest + 1)
	var rows := []
	rows.resize(map_height)
	for y in range(map_height, 0, -1):
		var start := y * stride + 1
		for i in range(start + map_width - 1, start - 1, -1):
			var below := i + stride
			var nearest := mini(dist[i + 1], dist[below])
			nearest = mini(nearest, mini(dist[below - 1], dist[below + 1]))
			dist[i] = mini(dist[i], nearest + 1)
		rows[y - 1] = Array(dist.slice(start, start + map_width))
	return rows

func _mark_fords() -> void:
	ford_cells.clear()
	if river_cells.is_empty():
		return
	var seen_f: Dictionary = {}
	for c: Vector2i in road_cells:
		var k: int = c.y * map_width + c.x
		if river_set.has(k) and not seen_f.has(k):
			seen_f[k] = true
			ford_cells.append(c)
	# Если дорога прошла только по краю русла — добавляем ближайшую клетку русла как брод.
	if ford_cells.is_empty() and not route_cells.is_empty():
		var mid: Vector2i = route_cells[route_cells.size() / 2]
		var best_c: Vector2i = river_cells[0]
		var best_d: float = 1e18
		for rc: Vector2i in river_cells:
			var dd: float = Vector2(rc).distance_to(Vector2(mid))
			if dd < best_d:
				best_d = dd
				best_c = rc
		ford_cells.append(best_c)

func _plan_route_via_regions(rng: RandomNumberGenerator) -> void:
	var points: Array[Vector2] = [Vector2(start_cell)]
	for k in range(1, route_regions.size() - 1):
		var c: Vector2i = regions[route_regions[k]]["center"]
		var jitter_x: int = rng.randi_range(-2, 2)
		var jitter_y: int = rng.randi_range(-2, 2)
		var pt := Vector2(c.x + jitter_x, c.y + jitter_y)
		pt.x = clampf(pt.x, float(border_thickness + 4), float(map_width - border_thickness - 5))
		pt.y = clampf(pt.y, float(border_thickness + 4), float(map_height - border_thickness - 5))
		points.append(pt)
	points.append(Vector2(finish_cell))
	var smooth: Array[Vector2] = points.duplicate()
	for _it in range(2):
		var nxt: Array[Vector2] = []
		nxt.append(smooth[0])
		for i in range(smooth.size() - 1):
			var a: Vector2 = smooth[i]
			var b: Vector2 = smooth[i + 1]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		nxt.append(smooth[smooth.size() - 1])
		smooth = nxt
	route_cells.clear()
	var prev_cell: Vector2i = Vector2i(roundi(smooth[0].x), roundi(smooth[0].y))
	for i in range(1, smooth.size()):
		var next_cell: Vector2i = Vector2i(roundi(smooth[i].x), roundi(smooth[i].y))
		_append_line_cells(prev_cell, next_cell)
		prev_cell = next_cell
	if route_cells.is_empty():
		_append_line_cells(start_cell, finish_cell)
	_rebuild_route_world()

func _build_road_graph(rng: RandomNumberGenerator) -> void:
	road_edges.clear()
	road_cells.clear()
	for c: Vector2i in route_cells:
		road_cells.append(c)
	var n_reg: int = regions.size()
	# Kruskal MST по рёбрам соседства регионов (вес — расстояние между центрами).
	var edges_sorted: Array = region_edges.duplicate()
	edges_sorted.sort_custom(func(a, b):
		var da: float = Vector2(regions[int(a[0])]["center"]).distance_to(Vector2(regions[int(a[1])]["center"]))
		var db: float = Vector2(regions[int(b[0])]["center"]).distance_to(Vector2(regions[int(b[1])]["center"]))
		return da < db)
	var parent: Array[int] = []
	for i in range(n_reg):
		parent.append(i)
	var selected: Dictionary = {}
	for e: Variant in edges_sorted:
		var a: int = int(e[0]); var b: int = int(e[1])
		if _uf_find(parent, a) != _uf_find(parent, b):
			_uf_union(parent, a, b)
			selected["%d-%d" % [a, b]] = [a, b]
	# Рёбра основного маршрута обязательны.
	for k in range(route_regions.size() - 1):
		var ra: int = route_regions[k]
		var rb: int = route_regions[k + 1]
		var lo: int = mini(ra, rb); var hi: int = maxi(ra, rb)
		selected["%d-%d" % [lo, hi]] = [lo, hi]
	# 1–2 дополнительных ребра для циклов/альтернативных путей.
	var extras: Array = []
	for e2: Variant in edges_sorted:
		var key2: String = "%d-%d" % [mini(int(e2[0]), int(e2[1])), maxi(int(e2[0]), int(e2[1]))]
		if not selected.has(key2):
			extras.append([int(e2[0]), int(e2[1])])
	var extra_n: int = mini(2, extras.size())
	for i in range(extra_n):
		var pick_i: int = rng.randi_range(0, mini(extras.size() - 1, 5))
		var ex: Array = extras[pick_i]
		selected["%d-%d" % [mini(int(ex[0]), int(ex[1])), maxi(int(ex[0]), int(ex[1]))]] = ex
		extras.remove_at(pick_i)
	# Калибровка р2: на картах с весами дороги строит A*-сеть (build_weighted_roads) —
	# MST-прямые больше не красятся (убираем параллельные полосы/пересечения); road_edges
	# остаются как граф соединений (тест road graph connects regions).
	var skip_mst_paint: bool = weight_grid.size() == 4
	for k2: Variant in selected.keys():
		var pair: Array = selected[k2]
		road_edges.append(pair)
		if not skip_mst_paint:
			_add_curved_road(int(pair[0]), int(pair[1]), rng)

func _uf_find(parent: Array[int], x: int) -> int:
	var r: int = x
	while parent[r] != r:
		r = parent[r]
	while parent[x] != r:
		var nxt: int = parent[x]
		parent[x] = r
		x = nxt
	return r

func _uf_union(parent: Array[int], a: int, b: int) -> void:
	var ra: int = _uf_find(parent, a)
	var rb: int = _uf_find(parent, b)
	if ra != rb:
		parent[ra] = rb

func _add_curved_road(a: int, b: int, rng: RandomNumberGenerator) -> void:
	var ca: Vector2i = regions[a]["center"]
	var cb: Vector2i = regions[b]["center"]
	var va: Vector2 = Vector2(ca)
	var vb: Vector2 = Vector2(cb)
	var mid: Vector2 = (va + vb) * 0.5
	var dir: Vector2 = vb - va
	var dist: float = dir.length()
	if dist < 1.0:
		return
	var perp: Vector2 = Vector2(-dir.y, dir.x) / dist
	mid += perp * dist * rng.randf_range(-0.18, 0.18)
	var pts: Array[Vector2] = [va, mid, vb]
	var smooth: Array[Vector2] = [pts[0], pts[0].lerp(pts[1], 0.5), pts[1], pts[1].lerp(pts[2], 0.5), pts[2]]
	var cells: Array[Vector2i] = []
	var prev_c: Vector2i = Vector2i(roundi(smooth[0].x), roundi(smooth[0].y))
	for i in range(1, smooth.size()):
		var nxt_c: Vector2i = Vector2i(roundi(smooth[i].x), roundi(smooth[i].y))
		_tmp_line_cells(prev_c, nxt_c, cells)
		prev_c = nxt_c
	for c: Vector2i in cells:
		if c.x >= border_thickness + 2 and c.y >= border_thickness + 2 and c.x < map_width - border_thickness - 2 and c.y < map_height - border_thickness - 2:
			road_cells.append(c)

func _clear_road_corridors() -> void:
	# Калибровка р3 (A2): на картах с весами тракт-сплайн/MST — временные (их заменит A*-сеть),
	# просеки вдоль них не чистим; сеть чистится после build_weighted_roads.
	if weight_grid.size() != 4:
		for c: Vector2i in route_cells:
			_clear_around(c, 2)
		for c2: Vector2i in road_cells:
			_clear_around(c2, 1)
	_clear_around(start_cell, 4)
	_clear_around(finish_cell, 4)

func _prepare_biome_weights() -> void:
	weight_grid = []
	weight_diag_islands = 0
	edge_mask = PackedByteArray()
	if map_width * map_height <= 160 * 120:
		return  # фикстуры/малые карты не трогаем
	var res: Dictionary = MapgenWeights.compute(map_width, map_height, map_seed)
	weight_grid = res.get("weights", [])
	# P1: warp-шум (границы биомов волнистые) + маска переходных зон (для скаттера-опушек).
	_warp_nx = FastNoiseLite.new()
	_warp_nx.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_nx.seed = map_seed * 7919 + 404
	_warp_nx.frequency = 0.08
	_warp_nx.fractal_octaves = 2
	_warp_ny = FastNoiseLite.new()
	_warp_ny.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_ny.seed = map_seed * 7919 + 405
	_warp_ny.frequency = 0.08
	_warp_ny.fractal_octaves = 2
	if weight_grid.size() == 4:
		var n_cells: int = map_width * map_height
		edge_mask.resize(n_cells)
		for i in range(n_cells):
			var w1: float = 0.0
			var w2: float = 0.0
			for k in range(4):
				var v: float = float(weight_grid[k][i])
				if v >= w1:
					w2 = w1
					w1 = v
				elif v > w2:
					w2 = v
			edge_mask[i] = 1 if (w1 > 0.0 and (w1 - w2) / w1 < 0.15) else 0

## Этап2: биом клетки по весам F1/F2/F3 (микрослой) с баз-бонусом биома региона-якоря.
func _weighted_biome_at(x: int, y: int, base: String) -> String:
	var names: Array = ["meadow", "dark_forest", "bog", "rocky_ridge"]
	# P1: warp границы — семплируем веса в смещённой точке (fBm, σ=1.5 клетки).
	var sx: int = x
	var sy: int = y
	if _warp_nx != null and _warp_ny != null:
		sx = clampi(x + int(round(_warp_nx.get_noise_2d(float(x), float(y)) * WARP_SIGMA)), 0, map_width - 1)
		sy = clampi(y + int(round(_warp_ny.get_noise_2d(float(x), float(y)) * WARP_SIGMA)), 0, map_height - 1)
	var idx: int = sy * map_width + sx
	var best_i: int = 0
	var best_w: float = -1.0
	for k in range(4):
		var w: float = float(weight_grid[k][idx])
		if names[k] == base:
			w += REGION_ANCHOR_BONUS
		if w > best_w:
			best_w = w
			best_i = k
	return str(names[best_i])

func _remove_tiny_biome_patches(min_size: int = 6) -> void:
	if biome_grid.is_empty():
		return
	var W: int = map_width
	var H: int = map_height
	var seen: Dictionary = {}
	for y in range(H):
		for x in range(W):
			var key: int = y * W + x
			if seen.has(key):
				continue
			var b: String = str(biome_grid[y][x])
			seen[key] = true
			if b == "old_road":
				continue
			var stack: Array = [key]
			var comp: Array = []
			while not stack.is_empty():
				var k2: int = int(stack.pop_back())
				comp.append(k2)
				var cx: int = k2 % W
				var cy: int = k2 / W
				for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + dd.x
					var ny: int = cy + dd.y
					if nx < 0 or ny < 0 or nx >= W or ny >= H:
						continue
					var nk: int = ny * W + nx
					if seen.has(nk):
						continue
					if str(biome_grid[ny][nx]) != b:
						continue
					seen[nk] = true
					stack.append(nk)
			if comp.size() >= min_size:
				continue
			# соседний доминирующий биом
			var cnt: Dictionary = {}
			for k3: Variant in comp:
				var kk: int = int(k3)
				var x3: int = kk % W
				var y3: int = kk / W
				for dd2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx2: int = x3 + dd2.x
					var ny2: int = y3 + dd2.y
					if nx2 < 0 or ny2 < 0 or nx2 >= W or ny2 >= H:
						continue
					var nb: String = str(biome_grid[ny2][nx2])
					if nb == b or nb == "old_road":
						continue
					cnt[nb] = int(cnt.get(nb, 0)) + 1
			var best_b: String = ""
			var best_c: int = 0
			for kb: Variant in cnt.keys():
				if int(cnt[kb]) > best_c:
					best_c = int(cnt[kb])
					best_b = str(kb)
			if best_b == "":
				continue
			for k4: Variant in comp:
				var kk2: int = int(k4)
				# р10: окрестность старта/финиша не трогаем (контракт биома порога).
				var px: int = kk2 % W
				var py: int = kk2 / W
				if Vector2i(px, py).distance_to(start_cell) < 4.0 or Vector2i(px, py).distance_to(finish_cell) < 4.0:
					continue
				biome_grid[py][px] = best_b

func _smooth_biome_majority(passes: int = 2) -> void:
	if weight_grid.size() != 4 or biome_grid.is_empty():
		return
	for _p in range(passes):
		var next: Array = []
		for y in range(map_height):
			next.append((biome_grid[y] as Array).duplicate())
		for y in range(1, map_height - 1):
			for x in range(1, map_width - 1):
				if int(grid[y][x]) == 1:
					continue
				var b: String = str(biome_grid[y][x])
				var cnt: Dictionary = {}
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if dx == 0 and dy == 0:
							continue
						var nb: String = str(biome_grid[y + dy][x + dx])
						cnt[nb] = int(cnt.get(nb, 0)) + 1
				var best_b: String = b
				var best_c: int = 0
				for kb: Variant in cnt.keys():
					if int(cnt[kb]) > best_c:
						best_c = int(cnt[kb])
						best_b = str(kb)
				var own_c: int = int(cnt.get(b, 0))
				if best_b != b and (8 - own_c) >= 4:
					next[y][x] = best_b
		biome_grid = next

func _apply_region_biomes() -> void:
	# Биом = базовый биом региона + высота/влажность (старый режим) ИЛИ веса F1/F2/F3
	# с региональным якорем (этап2, микрослой); псевдорека; дороги и броды — old_road.
	var use_weights: bool = biome_weights_enabled and weight_grid.size() == 4
	for y in range(map_height):
		for x in range(map_width):
			var rid: int = int(region_grid[y][x])
			var base: String = str(regions[rid]["biome"]) if rid >= 0 and rid < regions.size() else "meadow"
			var h: float = float(height_grid[y][x]) if height_grid.size() > y else 0.5
			var m: float = float(moisture_grid[y][x]) if moisture_grid.size() > y else 0.5
			if river_dist.size() > y and int(river_dist[y][x]) < 9999:
				var rd: float = float(river_dist[y][x])
				m = clampf(m + maxf(0.0, 1.0 - rd / 7.0) * 0.42, 0.0, 1.0)
			var biome: String = base
			if use_weights:
				biome = _weighted_biome_at(x, y, base)
			else:
				if base == "meadow" or base == "dark_forest":
					if h >= 0.78 and m < 0.60:
						biome = "rocky_ridge"
					elif h <= 0.30 and m >= 0.62:
						biome = "bog"
				elif base == "bog" and h >= 0.86 and m < 0.50:
					biome = "rocky_ridge"
			biome_grid[y][x] = biome
	# P1: majority-сглаживание (2 итерации, окно 3×3) — убирает рваные одиночки чужого биома
	# (до покраски рек/дорог/бродов/старт-финиш).
	_smooth_biome_majority(2)
	# р5: мелкие островки биома (<6 клеток) — в окружающий биом (резкие «дырки» убираем).
	_remove_tiny_biome_patches(6)
	var bt_w: int = border_thickness
	for rc: Vector2i in river_cells:
		var on_frame: bool = rc.x < bt_w or rc.y < bt_w or rc.x >= map_width - bt_w or rc.y >= map_height - bt_w
		# Стены не трогаем, кроме рамки карты: там вода рисуется поверх (река уходит за край),
		# проходимость рамки не меняется (grid остаётся1).
		if int(grid[rc.y][rc.x]) == 1 and not on_frame:
			continue
		if rc.distance_to(start_cell) < 4 or rc.distance_to(finish_cell) < 4:
			continue
		if not on_frame:
			biome_grid[rc.y][rc.x] = "bog"
		water_cells[rc.y * map_width + rc.x] = true
	# р8: кольцо мелководья (1 клетка вокруг ядра) — переход вода→суше.
	# Стены/река/старт-финиш исключены; старые дороги и броды перекрываются позже
	# (в _prepare_surface_cache приоритет old_road над водой).
	for rc2: Vector2i in river_cells:
		for dy2 in range(-1, 2):
			for dx2 in range(-1, 2):
				if dx2 == 0 and dy2 == 0:
					continue
				var nc2 := Vector2i(rc2.x + dx2, rc2.y + dy2)
				if nc2.x < 0 or nc2.y < 0 or nc2.x >= map_width or nc2.y >= map_height:
					continue
				if grid[nc2.y][nc2.x] == 1:
					continue
				var nk2: int = nc2.y * map_width + nc2.x
				if water_cells.has(nk2) or shallow_cells.has(nk2):
					continue
				if nc2.distance_to(start_cell) < 4 or nc2.distance_to(finish_cell) < 4:
					continue
				shallow_cells[nk2] = true
	for c: Vector2i in road_cells:
		for y in range(c.y - 1, c.y + 2):
			for x in range(c.x - 1, c.x + 2):
				if x < 0 or y < 0 or x >= map_width or y >= map_height:
					continue
				if grid[y][x] == 1:
					continue
				if (x - c.x) * (x - c.x) + (y - c.y) * (y - c.y) <= 1:
					biome_grid[y][x] = "old_road"
	# Броды выделяем как старую дорогу/переправу, чтобы читались на реке.
	for fc: Vector2i in ford_cells:
		biome_grid[fc.y][fc.x] = "old_road"
	_paint_circle_biome(start_cell, 3, "meadow")
	_paint_circle_biome(finish_cell, 3, "old_road")

func _pick_start_finish_v2(rng: RandomNumberGenerator) -> void:
	var m: int = border_thickness + 2
	var ix0: int = m + 1
	var iy0: int = m + 1
	var ix1: int = map_width - m - 2
	var iy1: int = map_height - m - 2
	var band_x: int = maxi(2, int(float(map_width) * 0.16))
	var band_y: int = maxi(2, int(float(map_height) * 0.18))
	var vertical: bool = rng.randf() < 0.35
	if vertical:
		# Верх → низ; x в центральной части, чтобы маршрут был действительно вертикальным.
		var mid_x0: int = maxi(ix0, int(float(map_width) * 0.26))
		var mid_x1: int = mini(ix1, int(float(map_width) * 0.74))
		var x_band: int = maxi(2, int(float(map_width) * 0.10))
		var top_left: bool = rng.randf() < 0.5
		var sx: int = rng.randi_range(mid_x0, mini(mid_x1, mid_x0 + x_band)) if top_left else rng.randi_range(maxi(mid_x0, mid_x1 - x_band), mid_x1)
		var fx: int = rng.randi_range(maxi(mid_x0, mid_x1 - x_band), mid_x1) if top_left else rng.randi_range(mid_x0, mini(mid_x1, mid_x0 + x_band))
		start_cell = Vector2i(sx, rng.randi_range(iy0, iy0 + band_y))
		finish_cell = Vector2i(fx, rng.randi_range(iy1 - band_y, iy1))
	else:
		# Лево → право; старт сверху/снизу, финиш — на противоположной стороне.
		var left_top: bool = rng.randf() < 0.5
		var sx2: int = rng.randi_range(ix0, ix0 + band_x)
		var fx2: int = rng.randi_range(ix1 - band_x, ix1)
		var sy2: int = rng.randi_range(iy0, iy0 + band_y) if left_top else rng.randi_range(iy1 - band_y, iy1)
		var fy2: int = rng.randi_range(iy1 - band_y, iy1) if left_top else rng.randi_range(iy0, iy0 + band_y)
		start_cell = Vector2i(sx2, sy2)
		finish_cell = Vector2i(fx2, fy2)
	start_cell = Vector2i(clampi(start_cell.x, ix0, ix1), clampi(start_cell.y, iy0, iy1))
	finish_cell = Vector2i(clampi(finish_cell.x, ix0, ix1), clampi(finish_cell.y, iy0, iy1))
	if start_cell == finish_cell:
		finish_cell = Vector2i(mini(ix1, start_cell.x + maxi(4, map_width / 2)), mini(iy1, start_cell.y + maxi(4, map_height / 2)))

func _plan_route(rng: RandomNumberGenerator) -> void:
	# Сплайн через 2–3 опорные точки, сглаженный Chaikin: тракт с изгибами, а не L-коридор.
	var start_f: Vector2 = Vector2(start_cell)
	var finish_f: Vector2 = Vector2(finish_cell)
	var main_dir: Vector2 = finish_f - start_f
	var main_len: float = main_dir.length()
	if main_len < 1.0:
		main_dir = Vector2(1, 0)
		main_len = 1.0
	var dir_n: Vector2 = main_dir / main_len
	var perp: Vector2 = Vector2(-dir_n.y, dir_n.x)
	var mid_count: int = 3 if main_len > 70.0 else 2
	var points: Array[Vector2] = [start_f]
	var side: float = 1.0 if rng.randf() < 0.5 else -1.0
	for i in range(mid_count):
		var t: float = float(i + 1) / float(mid_count + 1)
		var base: Vector2 = start_f.lerp(finish_f, t)
		var amp: float = minf(float(map_height), float(map_width)) * rng.randf_range(0.10, 0.17)
		var wobble: float = sin(t * PI)
		var along: float = rng.randf_range(-0.06, 0.06) * main_len
		var pt: Vector2 = base + perp * side * amp * wobble + dir_n * along
		side = -side
		pt.x = clampf(pt.x, float(border_thickness + 4), float(map_width - border_thickness - 5))
		pt.y = clampf(pt.y, float(border_thickness + 4), float(map_height - border_thickness - 5))
		points.append(pt)
	points.append(finish_f)
	var smooth: Array[Vector2] = points.duplicate()
	for _it in range(2):
		var nxt: Array[Vector2] = []
		nxt.append(smooth[0])
		for i in range(smooth.size() - 1):
			var a: Vector2 = smooth[i]
			var b: Vector2 = smooth[i + 1]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		nxt.append(smooth[smooth.size() - 1])
		smooth = nxt
	route_cells.clear()
	var prev_cell: Vector2i = Vector2i(roundi(smooth[0].x), roundi(smooth[0].y))
	for i in range(1, smooth.size()):
		var next_cell: Vector2i = Vector2i(roundi(smooth[i].x), roundi(smooth[i].y))
		_append_line_cells(prev_cell, next_cell)
		prev_cell = next_cell
	if route_cells.is_empty():
		_append_line_cells(start_cell, finish_cell)
	_rebuild_route_world()

func _append_line_cells(a: Vector2i, b: Vector2i) -> void:
	var x0: int = a.x; var y0: int = a.y
	var x1: int = b.x; var y1: int = b.y
	var dx: int = absi(x1 - x0); var sx: int = 1 if x0 < x1 else -1
	var dy: int = -absi(y1 - y0); var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	while true:
		var c := Vector2i(x0, y0)
		if route_cells.is_empty() or route_cells[route_cells.size() - 1] != c:
			route_cells.append(c)
		if x0 == x1 and y0 == y1:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy

func _rebuild_route_world() -> void:
	route_world = PackedVector2Array()
	for c: Vector2i in route_cells:
		route_world.append(grid_to_world(c) + Vector2(tile_size / 2.0, tile_size / 2.0))

func _clear_route_corridor(radius: int) -> void:
	for c: Vector2i in route_cells:
		_clear_around(c, radius)

func _generate_ridges(rng: RandomNumberGenerator) -> void:
	# Вытянутые каменные гряды в стороне от тракта + редкие скальные выходы.
	var ridge_count: int = clampi(4 + int(round(float(map_width) * float(map_height) / 18000.0)), 4, 7)
	var attempts: int = 0
	var made: int = 0
	while made < ridge_count and attempts < ridge_count * 30:
		attempts += 1
		var angle: float = rng.randf() * TAU
		var cx: int = rng.randi_range(border_thickness + 3, map_width - border_thickness - 4)
		var cy: int = rng.randi_range(border_thickness + 3, map_height - border_thickness - 4)
		if int(route_dist[cy][cx]) < 11 or int(road_dist[cy][cx]) < 4:
			continue
		if get_height_at_cell(Vector2i(cx, cy)) < 0.52:
			continue
		if Vector2i(cx, cy).distance_to(start_cell) < 12 or Vector2i(cx, cy).distance_to(finish_cell) < 12:
			continue
		var too_close_ridge: bool = false
		for ra: Vector2i in _ridge_anchors:
			if Vector2i(cx, cy).distance_to(ra) < 18:
				too_close_ridge = true
				break
		if too_close_ridge:
			continue
		var length: int = rng.randi_range(12, 26)
		var dir: Vector2 = Vector2(cos(angle), sin(angle))
		var steps: int = maxi(6, int(round(float(length) / 1.5)))
		for s in range(steps + 1):
			var f: float = float(s - steps / 2) / float(maxi(1, steps))
			var p: Vector2 = Vector2(cx, cy) + dir * (float(length) * f)
			var w: float = 1.6 + 1.6 * (1.0 - absf(f) * 2.0)
			_paint_wall_disc(roundi(p.x), roundi(p.y), w, 8)
		_ridge_anchors.append(Vector2i(cx, cy))
		made += 1
	# Мелкие скальные выходы — только в каменистом регионе или рядом с грядами.
	var cluster_count: int = clampi(10 + int(round(float(map_width) * float(map_height) / 5000.0)), 10, 26)
	for _i in range(cluster_count):
		for _try in range(14):
			var cx2: int = rng.randi_range(border_thickness + 3, map_width - border_thickness - 4)
			var cy2: int = rng.randi_range(border_thickness + 3, map_height - border_thickness - 4)
			var d: int = int(route_dist[cy2][cx2])
			if d < 6 or d > 34 or int(road_dist[cy2][cx2]) < 3:
				continue
			if Vector2i(cx2, cy2).distance_to(start_cell) < 9 or Vector2i(cx2, cy2).distance_to(finish_cell) < 9:
				continue
			var region_ok: bool = false
			if region_grid.size() > cy2 and region_grid[cy2].size() > cx2:
				var rid: int = int(region_grid[cy2][cx2])
				if rid >= 0 and rid < regions.size() and str(regions[rid].get("biome", "")) == "rocky_ridge":
					region_ok = true
			if not region_ok:
				for ra: Vector2i in _ridge_anchors:
					if Vector2i(cx2, cy2).distance_to(ra) <= 11:
						region_ok = true
						break
			if not region_ok:
				continue
			_paint_wall_disc(cx2, cy2, rng.randf_range(1.4, 2.6), 4)
			break

func _paint_wall_disc(cx: int, cy: int, radius: float, min_route_dist: int) -> void:
	var r: int = int(ceil(radius)) + 1
	for y in range(cy - r, cy + r + 1):
		if y < border_thickness or y >= map_height - border_thickness:
			continue
		for x in range(cx - r, cx + r + 1):
			if x < border_thickness or x >= map_width - border_thickness:
				continue
			var dx: float = float(x - cx)
			var dy: float = float(y - cy)
			if dx * dx + dy * dy > radius * radius:
				continue
			if int(route_dist[y][x]) < min_route_dist:
				continue
			if road_dist.size() > y and int(road_dist[y][x]) < 3:
				continue
			# р12: стены/хребты не заходят на русло реки (иначе река обрывается).
			if river_set.has(y * map_width + x):
				continue
			if Vector2i(x, y).distance_to(start_cell) < 8 or Vector2i(x, y).distance_to(finish_cell) < 7:
				continue
			grid[y][x] = 1

func _generate_coherent_biomes(rng: RandomNumberGenerator) -> void:
	# Крупные связные области: лес/топь/кряж пятнами с шумной границей; дорога — вдоль тракта.
	_paint_road_cells(route_cells, 1)
	# Гарантированные лесные массивы у второй половины тракта (для лесной заимки).
	for sgn: float in [-1.0, 1.0]:
		var ft: float = rng.randf_range(0.72, 0.84)
		var anchor: Vector2 = _route_point_at(ft)
		var tangent: Vector2 = _route_tangent_at(ft)
		var perp: Vector2 = Vector2(-tangent.y, tangent.x) * sgn
		var c: Vector2i = world_to_grid(anchor + perp * rng.randf_range(300.0, 420.0))
		if _in_interior(c):
			_paint_biome_blob(c, rng.randf_range(6.0, 8.5), "dark_forest", rng.randi())
	# Дополнительные лесные/болотные/каменистые области в стороне от тракта.
	_paint_remote_biome(rng, "dark_forest", 2, 5.0, 8.5)
	_paint_remote_biome(rng, "bog", 3, 5.0, 8.0)
	_paint_remote_biome(rng, "rocky_ridge", 2, 4.5, 7.5)
	for ra: Vector2i in _ridge_anchors:
		if _in_interior(ra):
			_paint_biome_blob(ra, rng.randf_range(4.0, 6.5), "rocky_ridge", rng.randi())
	# Боковая ветка тракта.
	var bt: float = rng.randf_range(0.48, 0.66)
	var bbase: Vector2 = _route_point_at(bt)
	var btan: Vector2 = _route_tangent_at(bt)
	var bperp: Vector2 = Vector2(-btan.y, btan.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var bdest_cell: Vector2i = world_to_grid(bbase + bperp * rng.randf_range(320.0, 500.0) + btan * rng.randf_range(-160.0, 160.0))
	if _in_interior(bdest_cell):
		var bcells: Array[Vector2i] = []
		var from_cell: Vector2i = world_to_grid(bbase)
		var tmp: Array[Vector2i] = []
		_tmp_line_cells(from_cell, bdest_cell, tmp)
		for c2: Vector2i in tmp:
			if c2.x >= border_thickness + 2 and c2.y >= border_thickness + 2 and c2.x < map_width - border_thickness - 2 and c2.y < map_height - border_thickness - 2:
				_clear_around(c2, 1)
				bcells.append(c2)
		_paint_road_cells(bcells, 1)
	# Чистые площадки старта/финиша и узнаваемые биомы.
	_paint_circle_biome(start_cell, 3, "meadow")
	_paint_circle_biome(finish_cell, 3, "old_road")
	# Страховка: если какого-то биома слишком мало — добавляем ещё пятно.
	_ensure_biome_share("dark_forest", 0.025, rng)
	_ensure_biome_share("bog", 0.025, rng)
	_ensure_biome_share("rocky_ridge", 0.025, rng)

func _paint_road_cells(cells: Array[Vector2i], radius: int) -> void:
	for c: Vector2i in cells:
		for y in range(c.y - radius, c.y + radius + 1):
			for x in range(c.x - radius, c.x + radius + 1):
				if x < 0 or y < 0 or x >= map_width or y >= map_height:
					continue
				if grid[y][x] == 1:
					continue
				if dx2(c.x, c.y, x, y) <= radius * radius:
					biome_grid[y][x] = "old_road"

func dx2(a: int, b: int, c: int, d: int) -> int:
	return (a - c) * (a - c) + (b - d) * (b - d)

func _in_interior(c: Vector2i) -> bool:
	return c.x >= border_thickness + 3 and c.y >= border_thickness + 3 and c.x < map_width - border_thickness - 3 and c.y < map_height - border_thickness - 3

func _paint_remote_biome(rng: RandomNumberGenerator, biome: String, count: int, rmin: float, rmax: float) -> void:
	for _i in range(count):
		for _try in range(40):
			var c := Vector2i(rng.randi_range(border_thickness + 4, map_width - border_thickness - 5), rng.randi_range(border_thickness + 4, map_height - border_thickness - 5))
			if not is_walkable(c) or int(route_dist[c.y][c.x]) < 7 or not _in_interior(c):
				continue
			if c.distance_to(start_cell) < 8 or c.distance_to(finish_cell) < 7:
				continue
			_paint_biome_blob(c, rng.randf_range(rmin, rmax), biome, rng.randi())
			break

func _paint_biome_blob(center: Vector2i, radius: float, biome: String, noise_seed: int) -> void:
	var r: int = int(ceil(radius + 2.5))
	for y in range(center.y - r, center.y + r + 1):
		if y < 0 or y >= map_height:
			continue
		for x in range(center.x - r, center.x + r + 1):
			if x < 0 or x >= map_width:
				continue
			if grid[y][x] == 1:
				continue
			var dx: float = float(x - center.x)
			var dy: float = float(y - center.y)
			var dist: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var n: float = sin(ang * 3.0 + float(noise_seed % 97)) * 1.3 + sin(ang * 5.0 + float(noise_seed % 53)) * 0.8
			if dist <= radius + n:
				biome_grid[y][x] = biome

func _ensure_biome_share(biome: String, min_share: float, rng: RandomNumberGenerator) -> void:
	var total: int = 0
	var own: int = 0
	for y in range(map_height):
		for x in range(map_width):
			if grid[y][x] == 1:
				continue
			total += 1
			if str(biome_grid[y][x]) == biome:
				own += 1
	if total <= 0 or float(own) / float(total) >= min_share:
		return
	for _try in range(24):
		var c := Vector2i(rng.randi_range(border_thickness + 4, map_width - border_thickness - 5), rng.randi_range(border_thickness + 4, map_height - border_thickness - 5))
		if not is_walkable(c) or not _in_interior(c):
			continue
		if int(route_dist[c.y][c.x]) < 7 or c.distance_to(start_cell) < 8 or c.distance_to(finish_cell) < 7:
			continue
		_paint_biome_blob(c, 6.5, biome, rng.randi())
		return

func _tmp_line_cells(a: Vector2i, b: Vector2i, out: Array[Vector2i]) -> void:
	var x0: int = a.x; var y0: int = a.y
	var x1: int = b.x; var y1: int = b.y
	var dx: int = absi(x1 - x0); var sx: int = 1 if x0 < x1 else -1
	var dy: int = -absi(y1 - y0); var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	while true:
		var c := Vector2i(x0, y0)
		if out.is_empty() or out[out.size() - 1] != c:
			out.append(c)
		if x0 == x1 and y0 == y1:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy; x0 += sx
		if e2 <= dx:
			err += dx; y0 += sy

func _route_point_at(t: float) -> Vector2:
	if route_world.is_empty():
		return grid_to_world(start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	var total: float = 0.0
	for i in range(1, route_world.size()):
		total += route_world[i - 1].distance_to(route_world[i])
	if total <= 0.001:
		return route_world[0]
	var want: float = total * clampf(t, 0.0, 1.0)
	var acc: float = 0.0
	for i in range(1, route_world.size()):
		var seg: float = route_world[i - 1].distance_to(route_world[i])
		if acc + seg >= want:
			return route_world[i - 1].lerp(route_world[i], (want - acc) / maxf(seg, 0.001))
		acc += seg
	return route_world[route_world.size() - 1]

func _route_tangent_at(t: float) -> Vector2:
	if route_world.size() < 2:
		return Vector2(1, 0)
	var total: float = 0.0
	for i in range(1, route_world.size()):
		total += route_world[i - 1].distance_to(route_world[i])
	if total <= 0.001:
		return Vector2(1, 0)
	var want: float = total * clampf(t, 0.0, 1.0)
	var acc: float = 0.0
	for i in range(1, route_world.size()):
		var seg: float = route_world[i - 1].distance_to(route_world[i])
		if acc + seg >= want:
			return (route_world[i] - route_world[i - 1]).normalized()
		acc += seg
	return (route_world[route_world.size() - 1] - route_world[route_world.size() - 2]).normalized()

func sample_route(t: float) -> Array:
	return [_route_point_at(t), _route_tangent_at(t)]

func get_region_at_cell(cell: Vector2i) -> int:
	if region_grid.size() <= cell.y or region_grid[cell.y].size() <= cell.x:
		return -1
	if cell.x < 0 or cell.y < 0:
		return -1
	return int(region_grid[cell.y][cell.x])

func get_region_biome(region_id: int) -> String:
	if region_id < 0 or region_id >= regions.size():
		return ""
	return str(regions[region_id].get("biome", ""))

func get_height_at_cell(cell: Vector2i) -> float:
	if height_grid.size() <= cell.y or height_grid[cell.y].size() <= cell.x or cell.x < 0 or cell.y < 0:
		return 0.0
	return float(height_grid[cell.y][cell.x])

func get_moisture_at_cell(cell: Vector2i) -> float:
	if moisture_grid.size() <= cell.y or moisture_grid[cell.y].size() <= cell.x or cell.x < 0 or cell.y < 0:
		return 0.0
	return float(moisture_grid[cell.y][cell.x])

func get_route_world() -> PackedVector2Array:
	return route_world

func get_route_distance_cell(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return 999
	if route_dist.size() <= cell.y or route_dist[cell.y].size() <= cell.x:
		return 999
	return int(route_dist[cell.y][cell.x])

func get_zone_at_cell(cell: Vector2i) -> String:
	var d: int = get_route_distance_cell(cell)
	if d <= 3: return "core"
	if d <= 8: return "near"
	if d <= 16: return "flank"
	return "far"

func reserve_site(kind: String, cell: Vector2i, radius: int = 4) -> void:
	reserved_sites.append({"kind": kind, "cell": cell, "radius": maxi(0, radius)})

func is_site_reserved(cell: Vector2i, extra: int = 0) -> bool:
	for site: Variant in reserved_sites:
		var sd: Dictionary = site
		var sc: Vector2i = sd.get("cell", Vector2i(-999, -999))
		var sr: int = int(sd.get("radius", 0)) + extra
		if cell.x >= sc.x - sr and cell.x <= sc.x + sr and cell.y >= sc.y - sr and cell.y <= sc.y + sr:
			return true
	return false

func _reserve_initial_sites() -> void:
	reserved_sites.clear()
	reserve_site("start", start_cell, 6)
	reserve_site("finish", finish_cell, 5)

## Расставляет биомные объекты детерминированно от map_seed отдельным RNG.
## Вызывается после генерации рельефа/биомов и повторно из world_generator.generate()
## после резерваций деревень/логов/боссов, чтобы объекты не попадали на площадки POI.
## Сетка не меняет grid/AStar/маршрут — это визуальный слой этапа 1.
## Этап4б (схема C): размещение 16–24 декор-хуторов (meadow/dark_forest, вне резервов/тракта/дорог,
## не ближе 10 клеток к деревням и 9 друг к другу). Резервируют площадку radius 2.
func place_decoration_hutors(count_min: int = 16, count_max: int = 24, avoid_cells: Array = []) -> int:
	decoration_hutors = []
	generation_report["hutors"] = 0
	if map_width * map_height <= 160 * 120 or weight_grid.size() != 4:
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(map_seed) * 2654435761 + 9911) & 0x7FFFFFFF
	var want: int = rng.randi_range(count_min, count_max)
	var placed: Array = []
	var pad: int = border_thickness + 8
	for _attempt in range(want * 60):
		if placed.size() >= want:
			break
		var c := Vector2i(rng.randi_range(pad, map_width - pad - 1), rng.randi_range(pad, map_height - pad - 1))
		if not is_walkable(c) or is_site_reserved(c, 2):
			continue
		# р10: хутор не на русле/кольце мелководья (в т.ч. соседние клетки).
		var on_water: bool = false
		for wy in range(c.y - 1, c.y + 2):
			for wx in range(c.x - 1, c.x + 2):
				if wx >= 0 and wy >= 0 and wx < map_width and wy < map_height:
					var wk: int = wy * map_width + wx
					if water_cells.has(wk) or shallow_cells.has(wk):
						on_water = true
						break
			if on_water:
				break
		if on_water:
			continue
		var b: String = str(biome_grid[c.y][c.x])
		if b != "meadow" and b != "dark_forest":
			continue
		if route_dist.size() > c.y and route_dist[c.y].size() > c.x and int(route_dist[c.y][c.x]) <= 2:
			continue
		if road_dist.size() > c.y and road_dist[c.y].size() > c.x and int(road_dist[c.y][c.x]) <= 2:
			continue
		var too_close: bool = false
		for a: Variant in avoid_cells:
			if c.distance_to(a) < 10:
				too_close = true
				break
		if not too_close:
			for p: Variant in placed:
				if c.distance_to(p) < 9:
					too_close = true
					break
		if too_close:
			continue
		placed.append(c)
		reserve_site("hutor", c, 2)
		decoration_hutors.append({"cell": c, "kind": placed.size() % 3})
	generation_report["hutors"] = decoration_hutors.size()
	return decoration_hutors.size()

func _class_ids(cls: String, biome: String) -> Array:
	var by_class: Dictionary = _biome_class_indices.get(cls, {})
	return by_class.get(biome, [])

func _dom_weight_at(x: int, y: int, dom: String) -> float:
	if weight_grid.size() != 4:
		return 1.0
	var bi: int = ["meadow", "dark_forest", "bog", "rocky_ridge"].find(dom)
	if bi < 0:
		return 0.7
	return clampf(float(weight_grid[bi][y * map_width + x]), 0.0, 1.0)

func _has_edge_bonus(x: int, y: int, dom: String) -> bool:
	var r: int = 4
	for yy in range(maxi(0, y - r), mini(map_height - 1, y + r) + 1):
		for xx in range(maxi(0, x - r), mini(map_width - 1, x + r) + 1):
			if str(biome_grid[yy][xx]) != dom:
				return true
	return false

func _is_shade_source(def: Dictionary) -> bool:
	var id: String = str(def.get("id", ""))
	return id.find("spruce") >= 0 or id.find("tree") >= 0 or id.find("stump") >= 0

func _shade_near(x: int, y: int) -> bool:
	for yy in range(maxi(0, y - 3), mini(map_height - 1, y + 3) + 1):
		for xx in range(maxi(0, x - 3), mini(map_width - 1, x + 3) + 1):
			var oi: int = int(object_grid[yy * map_width + xx])
			if oi > 0 and oi <= _object_defs.size() and _is_shade_source(_object_defs[oi - 1]):
				return true
	return false

func is_water_cell(c: Vector2i) -> bool:
	return water_cells.has(c.y * map_width + c.x)

func is_shallow_cell(c: Vector2i) -> bool:
	return shallow_cells.has(c.y * map_width + c.x)

func _object_cell_ok(x: int, y: int) -> bool:
	if int(grid[y][x]) == 1:
		return false
	var cell := Vector2i(x, y)
	if is_site_reserved(cell, 2):
		return false
	if route_dist.size() > y and route_dist[y].size() > x and int(route_dist[y][x]) <= 2:
		return false
	if road_dist.size() > y and road_dist[y].size() > x and int(road_dist[y][x]) <= 0:
		return false
	if river_dist.size() > y and river_dist[y].size() > x and int(river_dist[y][x]) <= 0:
		return false
	if water_cells.has(y * map_width + x) or shallow_cells.has(y * map_width + x):
		return false
	if ford_cells.has(cell):
		return false
	return true

## Этап5 MapgenSpecReview: скаттер 4 прохода (спека §4):
## 1) крупные — сетка 6 (±2), prob = вес*шум(0.05), занятость r3 (не ближе 6);
## 2) средние — сетка 3 (±1), prob = вес*0.5 + опушка 0.2, не ближе 2 к крупным, занятость r2;
## 3) мелкие — шаг 1, prob = вес*0.6, без занятости; грибы (needs_shade) только в радиусе 5 от дерева/пня;
## 4) декали — prob 0.05 (плоские пятна поверх).
## Объекты не ставятся на дорогу/деревню/резерв/тракт/реку/брод.
func place_biome_objects() -> void:
	var total_cells: int = maxi(0, map_width) * maxi(0, map_height)
	if object_grid.size() != total_cells:
		object_grid.resize(total_cells)
	if total_cells > 0:
		object_grid.fill(0)
	if small_grid.size() != total_cells:
		small_grid.resize(total_cells)
	if total_cells > 0:
		small_grid.fill(0)
	if decal_grid.size() != total_cells:
		decal_grid.resize(total_cells)
	if total_cells > 0:
		decal_grid.fill(0)
	_ensure_object_catalog()
	# Фикстуры и малые карты (≤160×120) не получают объектов — их поведение не меняется.
	if _is_small_map() or map_width * map_height <= 160 * 120 or _object_defs.is_empty():
		_update_object_report()
		_invalidate_object_chunk_textures()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(map_seed) * 2654435761 + 7717) & 0x7FFFFFFF
	var mod := FastNoiseLite.new()
	mod.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mod.seed = (int(map_seed) * 2654435761 + 4242) & 0x7FFFFFFF
	mod.frequency = 0.05
	# P2: рощи (grove) — крупные кластеры деревьев/осыпей; вне рощ — редкие одиночки.
	var grove := FastNoiseLite.new()
	grove.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grove.seed = (int(map_seed) * 2654435761 + 4243) & 0x7FFFFFFF
	grove.frequency = 0.035
	var occupied := PackedByteArray()
	occupied.resize(total_cells)
	occupied.fill(0)
	var occ_mid := PackedByteArray()
	occ_mid.resize(total_cells)
	occ_mid.fill(0)
	# --- Проход 1: крупные (сетка 4 ±1, рощи по grove-шуму, занятость r2, не в переходной зоне) ---
	var has_edge: bool = edge_mask.size() == total_cells
	for gy in range(2, map_height - 2, 3):
		for gx in range(2, map_width - 2, 3):
			var x: int = clampi(gx + rng.randi_range(-1, 1), 0, map_width - 1)
			var y: int = clampi(gy + rng.randi_range(-1, 1), 0, map_height - 1)
			if not _object_cell_ok(x, y):
				continue
			var cidx: int = y * map_width + x
			var in_edge_b: bool = has_edge and int(edge_mask[cidx]) != 0
			# Обочины: крупные (деревья/валуны) не ближе 2 клеток от края дорожной полосы.
			if road_dist.size() > y and road_dist[y].size() > x and int(road_dist[y][x]) <= 2:
				continue
			var dom: String = str(biome_grid[y][x])
			var ids: Array = _class_ids("large", dom)
			if ids.is_empty():
				continue
			var w: float = _dom_weight_at(x, y, dom)
			var gn: float = grove.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			# Калибровка р3 (ai-tuner): мягкая роща (0.25..0.75), w_eff=sqrt(w) — без двойного
			# штрафа у границ биома, база 0.30 + 0.45*grove, переходная зона ×0.75.
			var grove_k: float = smoothstep(0.25, 0.75, gn)
			var w_l: float = sqrt(clampf(w, 0.0, 1.0))
			# р4 (C): зональность леса — в чаще (grove_k→1) деревья густо, на поляне (grove_k→0) почти нет.
			var prob_l: float = w_l * (0.05 + 0.60 * grove_k)
			if in_edge_b:
				prob_l *= 0.75
			if rng.randf() > prob_l:
				continue
			if int(occupied[cidx]) != 0:
				continue
			# Лимит «≤2 крупных в радиусе 4» (вместо жёсткой занятости r2).
			var near_large: int = 0
			for yy4 in range(maxi(0, y - 4), mini(map_height, y + 5)):
				for xx4 in range(maxi(0, x - 4), mini(map_width, x + 5)):
					var oi4: int = int(object_grid[yy4 * map_width + xx4])
					if oi4 > 0 and oi4 <= _object_defs.size() and str(_object_defs[oi4 - 1].get("size_class", "")) == "large":
						near_large += 1
			if near_large >= 2:
				continue
			var pick_i: int = int(ids[rng.randi_range(0, ids.size() - 1)])
			var def: Dictionary = _object_defs[pick_i - 1]
			if bool(def.get("solid", false)):
				if road_dist.size() > y and road_dist[y].size() > x and int(road_dist[y][x]) <= 1:
					continue
				var open_n: int = 0
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and ny >= 0 and nx < map_width and ny < map_height and int(grid[ny][nx]) == 0:
						open_n += 1
				if open_n < 3:
					continue
			for my in range(maxi(0, y - 2), mini(map_height, y + 3)):
				for mx in range(maxi(0, x - 2), mini(map_width, x + 3)):
					occupied[my * map_width + mx] = 1
			object_grid[cidx] = pick_i
			# Свита (сообщество): mid 1–3 (папоротники/кусты/пни) + small 2–5 (грибы/трава) вокруг дерева.
			var n_mid: int = rng.randi_range(1, 3)
			for _mj in range(n_mid):
				var mx2: int = clampi(x + rng.randi_range(-3, 3), 1, map_width - 2)
				var my2: int = clampi(y + rng.randi_range(-3, 3), 1, map_height - 2)
				if (mx2 == x and my2 == y) or int(object_grid[my2 * map_width + mx2]) != 0:
					continue
				if not _object_cell_ok(mx2, my2):
					continue
				if road_dist.size() > my2 and road_dist[my2].size() > mx2 and int(road_dist[my2][mx2]) <= 1:
					continue
				var dom_m: String = str(biome_grid[my2][mx2])
				var ids_m: Array = _class_ids("mid", dom_m)
				if ids_m.is_empty():
					continue
				object_grid[my2 * map_width + mx2] = int(ids_m[rng.randi_range(0, ids_m.size() - 1)])
				occ_mid[my2 * map_width + mx2] = 1
			var n_sm: int = rng.randi_range(2, 5)
			for _sj in range(n_sm):
				var sx2: int = clampi(x + rng.randi_range(-3, 3), 1, map_width - 2)
				var sy2: int = clampi(y + rng.randi_range(-3, 3), 1, map_height - 2)
				if int(small_grid[sy2 * map_width + sx2]) != 0 or int(object_grid[sy2 * map_width + sx2]) != 0 or not _object_cell_ok(sx2, sy2):
					continue
				var dom_s: String = str(biome_grid[sy2][sx2])
				var ids_s: Array = _class_ids("small", dom_s)
				if ids_s.is_empty():
					continue
				var spick: int = int(ids_s[rng.randi_range(0, ids_s.size() - 1)])
				var sdef2: Dictionary = _object_defs[spick - 1]
				if bool(sdef2.get("needs_shade", false)) and not _is_shade_source(def):
					continue
				small_grid[sy2 * map_width + sx2] = spick
	# --- Проход 2: средние (сетка 3 ±1, опушка +0.2, не ближе 2 к крупным, занятость r2) ---
	for gy in range(2, map_height - 2, 3):
		for gx in range(2, map_width - 2, 3):
			var x2: int = clampi(gx + rng.randi_range(-1, 1), 0, map_width - 1)
			var y2: int = clampi(gy + rng.randi_range(-1, 1), 0, map_height - 1)
			if not _object_cell_ok(x2, y2):
				continue
			# р4 (B): mid (64 px) не вплотную к дороге (спрайт выступает за клетку).
			if road_dist.size() > y2 and road_dist[y2].size() > x2 and int(road_dist[y2][x2]) <= 1:
				continue
			var dom2: String = str(biome_grid[y2][x2])
			var ids2: Array = _class_ids("mid", dom2)
			if ids2.is_empty():
				continue
			var w2: float = _dom_weight_at(x2, y2, dom2)
			var in_edge: bool = has_edge and int(edge_mask[y2 * map_width + x2]) != 0
			var gn2: float = grove.get_noise_2d(float(x2), float(y2)) * 0.5 + 0.5
			var shrub_k: float = smoothstep(0.15, 0.40, gn2) * (1.0 - smoothstep(0.65, 0.85, gn2))
			var prob: float = sqrt(clampf(w2, 0.0, 1.0)) * (0.12 + 0.20 * shrub_k) + (0.08 if in_edge else 0.0)
			if rng.randf() > prob:
				continue
			if int(occupied[y2 * map_width + x2]) != 0 or int(occ_mid[y2 * map_width + x2]) != 0:
				continue
			var pick2: int = int(ids2[rng.randi_range(0, ids2.size() - 1)])
			for my2 in range(maxi(0, y2 - 2), mini(map_height, y2 + 3)):
				for mx2 in range(maxi(0, x2 - 2), mini(map_width, x2 + 3)):
					occ_mid[my2 * map_width + mx2] = 1
			object_grid[y2 * map_width + x2] = pick2
	# --- Проход 3: мелкие (шаг 1, prob = вес*0.6; грибы в тени) ---
	for y3 in range(map_height):
		for x3 in range(map_width):
			if not _object_cell_ok(x3, y3):
				continue
			var dom3: String = str(biome_grid[y3][x3])
			var ids3: Array = _class_ids("small", dom3)
			if ids3.is_empty():
				continue
			if int(object_grid[y3 * map_width + x3]) != 0:
				continue  # small не на клетках large/mid
			var w3: float = _dom_weight_at(x3, y3, dom3)
			var gn3: float = grove.get_noise_2d(float(x3), float(y3)) * 0.5 + 0.5
			var clear_k: float = smoothstep(0.45, 0.20, gn3)
			var prob3: float = sqrt(clampf(w3, 0.0, 1.0)) * 0.18 * (1.0 + 0.8 * clear_k)
			# Обочина: у дороги повышенный вес травы/камней (мелкие +25%).
			if road_dist.size() > y3 and road_dist[y3].size() > x3 and int(road_dist[y3][x3]) <= 2:
				prob3 *= 1.25
			if rng.randf() > prob3:
				continue
			var pick3: int = int(ids3[rng.randi_range(0, ids3.size() - 1)])
			var def3: Dictionary = _object_defs[pick3 - 1]
			# Калибровка р3: грибы (needs_shade) — вероятность 0.3 при дереве/пне в радиусе 3.
			if bool(def3.get("needs_shade", false)):
				if not _shade_near(x3, y3) or rng.randf() > 0.3:
					continue
			small_grid[y3 * map_width + x3] = pick3
	# --- Проход 4: декали (prob 0.05) ---
	for y4 in range(map_height):
		for x4 in range(map_width):
			if not _object_cell_ok(x4, y4):
				continue
			if road_dist.size() > y4 and road_dist[y4].size() > x4 and int(road_dist[y4][x4]) <= 1:
				continue
			var dom4: String = str(biome_grid[y4][x4])
			var ids4: Array = _class_ids("decal", dom4)
			if ids4.is_empty():
				continue
			if rng.randf() > 0.02:
				continue
			decal_grid[y4 * map_width + x4] = int(ids4[rng.randi_range(0, ids4.size() - 1)])
	_update_object_report()
	_compute_mapgen_report_metrics()
	_invalidate_object_chunk_textures()

func _ensure_object_catalog() -> void:
	if _object_catalog_loaded:
		return
	_object_catalog_loaded = true
	_object_ids = PackedStringArray()
	_object_defs.clear()
	_biome_object_indices.clear()
	var cat: Dictionary = BiomeObjects.load_catalog()
	if not bool(cat.get("ok", false)):
		return
	var objs: Dictionary = cat.get("objects", {})
	var idx: int = 0
	for id_v: Variant in (cat.get("order", []) as Array):
		var id: String = str(id_v)
		var def: Dictionary = objs.get(id, {})
		if def.is_empty():
			continue
		idx += 1
		_object_ids.append(id)
		_object_defs.append(def)
		var biome: String = str(def.get("biome", ""))
		if not _biome_object_indices.has(biome):
			_biome_object_indices[biome] = []
		(_biome_object_indices[biome] as Array).append(idx)
		var cls: String = str(def.get("size_class", "mid"))
		if not _biome_class_indices.has(cls):
			_biome_class_indices[cls] = {}
		var by_b: Dictionary = _biome_class_indices[cls]
		if not by_b.has(biome):
			by_b[biome] = []
		(by_b[biome] as Array).append(idx)

## Калибровка р2: метрики-детекторы (наблюдение, не гейт).
func _compute_mapgen_report_metrics() -> void:
	var old_set: Dictionary = {}
	for y in range(map_height):
		for x in range(map_width):
			if str(biome_grid[y][x]) == "old_road":
				old_set[y * map_width + x] = true
	var old_cnt: int = old_set.size()
	var junc: int = 0
	for k: Variant in old_set.keys():
		var kk: int = int(k)
		var x: int = kk % map_width
		var y: int = kk / map_width
		var deg: int = 0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx >= 0 and ny >= 0 and nx < map_width and ny < map_height and old_set.has(ny * map_width + nx):
				deg += 1
		if deg >= 3:
			junc += 1
	var dups: int = 0
	for k2: Variant in old_set.keys():
		var kk2: int = int(k2)
		var x2: int = kk2 % map_width
		var y2: int = kk2 / map_width
		if x2 + 2 < map_width and old_set.has(y2 * map_width + x2 + 2) and not old_set.has(y2 * map_width + x2 + 1):
			dups += 1
		if y2 + 2 < map_height and old_set.has((y2 + 2) * map_width + x2) and not old_set.has((y2 + 1) * map_width + x2):
			dups += 1
	var wig: float = 0.0
	var wcnt: int = 0
	for i in range(1, route_cells.size() - 1):
		var a: Vector2 = Vector2(route_cells[i] - route_cells[i - 1])
		var b: Vector2 = Vector2(route_cells[i + 1] - route_cells[i])
		if a.length_squared() > 0.001 and b.length_squared() > 0.001:
			wig += absf(a.angle_to(b))
			wcnt += 1
	var phantom: int = 0
	for rcx: Vector2i in road_cells:
		if rcx.x >= 0 and rcx.y >= 0 and rcx.x < map_width and rcx.y < map_height and str(biome_grid[rcx.y][rcx.x]) != "old_road":
			phantom += 1
	var unpainted: int = 0
	for rcy: Vector2i in route_cells:
		if rcy.x >= 0 and rcy.y >= 0 and rcy.x < map_width and rcy.y < map_height and str(biome_grid[rcy.y][rcy.x]) != "old_road":
			unpainted += 1
	generation_report["road_phantom_cells"] = phantom
	generation_report["thread_unpainted_cells"] = unpainted
	generation_report["road_junctions"] = junc
	generation_report["road_duplicates"] = dups
	generation_report["road_trunk_share"] = snappedf(float(route_cells.size()) / float(maxi(1, old_cnt)), 0.001)
	generation_report["road_wiggle"] = snappedf(wig / float(maxi(1, wcnt)), 0.001)
	# Объекты: mismatched биом + доля large+mid в «ядре» (клетка в глубине своего биома: радиус 4 без чужих).
	var mism: int = 0
	var center_n: int = 0
	var total_obj: int = 0
	for y3 in range(map_height):
		for x3 in range(map_width):
			var oi: int = int(object_grid[y3 * map_width + x3])
			var sid: int = int(small_grid[y3 * map_width + x3]) if y3 * map_width + x3 < small_grid.size() else 0
			var did: int = int(decal_grid[y3 * map_width + x3]) if y3 * map_width + x3 < decal_grid.size() else 0
			for oidx: int in [oi, sid, did]:
				if oidx > 0 and oidx <= _object_defs.size():
					if str(_object_defs[oidx - 1].get("biome", "")) != str(biome_grid[y3][x3]):
						mism += 1
			if oi > 0 and oi <= _object_defs.size():
				total_obj += 1
				var dom3: String = str(biome_grid[y3][x3])
				var deep: bool = true
				for dy3 in range(-4, 5):
					for dx3 in range(-4, 5):
						var ny3: int = y3 + dy3
						var nx3: int = x3 + dx3
						if nx3 < 0 or ny3 < 0 or nx3 >= map_width or ny3 >= map_height:
							continue
						if str(biome_grid[ny3][nx3]) != dom3:
							deep = false
							break
					if not deep:
						break
				if deep:
					center_n += 1
	generation_report["biome_object_mismatch"] = mism
	generation_report["object_center_ratio"] = snappedf(float(center_n) / float(maxi(1, total_obj)), 0.001)

func _update_object_report() -> void:
	var total: int = 0
	var solid_count: int = 0
	var by_id: Dictionary = {}
	for i in range(object_grid.size()):
		var oi: int = int(object_grid[i])
		if oi <= 0 or oi > _object_ids.size():
			continue
		total += 1
		var id: String = _object_ids[oi - 1]
		by_id[id] = int(by_id.get(id, 0)) + 1
		if oi <= _object_defs.size() and bool(_object_defs[oi - 1].get("solid", false)):
			solid_count += 1
	var cells: int = maxi(1, map_width * map_height)
	var small_cnt: int = 0
	for si in range(small_grid.size()):
		if int(small_grid[si]) > 0 and int(small_grid[si]) <= _object_ids.size():
			small_cnt += 1
	var decal_cnt: int = 0
	for di in range(decal_grid.size()):
		if int(decal_grid[di]) > 0 and int(decal_grid[di]) <= _object_ids.size():
			decal_cnt += 1
	generation_report["biome_object_small"] = small_cnt
	generation_report["biome_object_decals"] = decal_cnt
	generation_report["biome_object_count"] = total
	generation_report["biome_objects_by_id"] = by_id
	generation_report["biome_object_solid"] = solid_count
	generation_report["biome_object_density"] = snappedf(float(total) / float(cells), 0.0001)

func _invalidate_object_chunk_textures() -> void:
	_chunks.clear()
	_chunk_order.clear()
	_chunk_build_count = 0
	_chunk_evict_count = 0
	_last_visible_chunks = Rect2i(-99999, -99999, 0, 0)

func _ensure_object_images() -> void:
	if _object_images_ready:
		return
	_object_images_ready = true
	_object_images.clear()
	for i in range(_object_defs.size()):
		var tex: Texture2D = BiomeObjects.texture_for_def(_object_defs[i])
		if tex == null:
			continue
		var img: Image = _tex_as_image(tex)
		if img != null:
			_object_images[i + 1] = img

func _finalize_generation_report(route_connected: bool) -> void:
	var footprints: int = 0
	var biome_counts: Dictionary = {}
	var walkable: int = 0
	for y in range(map_height):
		for x in range(map_width):
			footprints += 1
			if grid[y][x] == 0:
				walkable += 1
				var b: String = str(biome_grid[y][x]) if biome_grid.size() > y else "meadow"
				biome_counts[b] = int(biome_counts.get(b, 0)) + 1
	var biome_cov: Dictionary = {}
	for k: Variant in biome_counts.keys():
		biome_cov[str(k)] = snappedf(float(int(biome_counts[k])) / float(maxi(1, walkable)), 0.001)
	generation_report["start"] = [start_cell.x, start_cell.y]
	generation_report["finish"] = [finish_cell.x, finish_cell.y]
	generation_report["route_cells"] = route_cells.size()
	generation_report["wall_ratio"] = snappedf(float(footprints - walkable) / float(maxi(1, footprints)), 0.001)
	generation_report["biome_coverage"] = biome_cov
	generation_report["reserved_sites"] = reserved_sites.size()
	generation_report["validation"] = {"route_connected": route_connected}
	generation_report["village_min_biomes_ok"] = bool(float(biome_cov.get("dark_forest", 0.0)) >= 0.02 and float(biome_cov.get("meadow", 0.0)) >= 0.05)
	generation_report["regions"] = regions.size()
	generation_report["region_biomes"] = _region_biome_summary()
	generation_report["route_regions"] = route_regions.duplicate()
	generation_report["road_edges"] = road_edges.size()
	generation_report["river_cells"] = river_cells.size()
	generation_report["water_cells"] = water_cells.size()
	generation_report["shallow_cells"] = shallow_cells.size()
	generation_report["lakes"] = lake_info.size()
	generation_report["lake_cells"] = lake_cells.size()
	generation_report["fords"] = ford_cells.size()
	_compute_weight_diagnostics()
	if weight_debug and not weight_grid.is_empty():
		generation_report["weight_shares"] = _weight_diag_shares()
		generation_report["weight_single_islands"] = int(weight_diag_islands)
	if not height_grid.is_empty():
		var hmin: float = 1.0; var hmax: float = 0.0
		for hy in range(height_grid.size()):
			for hx in range(height_grid[hy].size()):
				var hv: float = float(height_grid[hy][hx])
				hmin = minf(hmin, hv); hmax = maxf(hmax, hv)
		generation_report["height_range"] = [snappedf(hmin, 0.01), snappedf(hmax, 0.01)]

var weight_diag_islands: int = 0

## Этап1: диагностические веса (микрослой, §1-2). Не влияют на генерацию.
func _compute_weight_diagnostics() -> void:
	if weight_grid.is_empty():
		weight_diag_islands = 0
		# Малые карты/фикстуры (≤160×120) отчёт не трогает — как и объекты.
		if not weight_fields_enabled or map_width * map_height <= 160 * 120:
			generation_report.erase("weight_shares")
			generation_report.erase("weight_single_islands")
			return
		var res: Dictionary = MapgenWeights.compute(map_width, map_height, map_seed)
		weight_grid = res.get("weights", [])
	if weight_grid.size() == 4:
		var dom: Dictionary = MapgenWeights.dominance_and_shares(weight_grid, map_width * map_height)
		weight_diag_islands = MapgenWeights.count_single_islands(dom.get("dominant", PackedInt32Array()), map_width, map_height)
		generation_report["weight_shares"] = dom.get("shares", {})
		generation_report["weight_single_islands"] = weight_diag_islands
		generation_report["biome_mode"] = "weights_v1" if biome_weights_enabled else "biome_regions"

func _weight_diag_shares() -> Dictionary:
	if weight_grid.size() != 4:
		return {}
	return MapgenWeights.dominance_and_shares(weight_grid, map_width * map_height).get("shares", {})

## Отладочный цвет весов клетки (полупрозрачный слой): биом с максимальным весом.
func weight_debug_color(cell: Vector2i) -> Color:
	if weight_grid.size() != 4 or cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return Color(0, 0, 0, 0)
	var idx: int = cell.y * map_width + cell.x
	var best: int = 0
	var bw: float = float(weight_grid[0][idx])
	for k in range(1, 4):
		if float(weight_grid[k][idx]) > bw:
			bw = float(weight_grid[k][idx])
			best = k
	var cols: Array = [Color(0.55, 0.75, 0.35), Color(0.12, 0.35, 0.15), Color(0.45, 0.40, 0.20), Color(0.55, 0.55, 0.55)]
	var c: Color = cols[best]
	c.a = 0.35
	return c

## Этап3 MapgenSpecReview: стоимость клетки для дорожного A* (§5.2, стартовые коэффициенты:
## 1 + 3·bog + 5·rocky_ridge + 0.5·dark_forest). Без весов возвращает 1.0 (нейтрально).
func road_cell_cost(cell: Vector2i) -> float:
	if weight_grid.size() != 4 or cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return 1.0
	var idx: int = cell.y * map_width + cell.x
	return 1.0 + 3.0 * float(weight_grid[2][idx]) + 5.0 * float(weight_grid[3][idx]) + 0.5 * float(weight_grid[1][idx])

## Отладочный цвет стоимости дорожного A*: 1.0 (дёшево) → 9.5 (дорого), синий→красный.
func weight_debug_cost_color(cell: Vector2i) -> Color:
	var t: float = clampf((road_cell_cost(cell) - 1.0) / 8.5, 0.0, 1.0)
	var c: Color = Color(0.15, 0.35, 0.85).lerp(Color(0.9, 0.2, 0.15), t)
	c.a = 0.35
	return c

var _road_wiggle_noise: FastNoiseLite = null

func _road_chaikin(points: Array, iters: int = 2) -> Array:
	var cur: Array = points
	for _i in range(iters):
		if cur.size() < 2:
			break
		var nxt: Array = [cur[0]]
		for k in range(cur.size() - 1):
			var a: Vector2 = cur[k]
			var b: Vector2 = cur[k + 1]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		nxt.append(cur[cur.size() - 1])
		cur = nxt
	return cur

func _road_rasterize(points: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in range(points.size() - 1):
		var a: Vector2 = points[k]
		var b: Vector2 = points[k + 1]
		var ax: int = roundi(a.x)
		var ay: int = roundi(a.y)
		var bx: int = roundi(b.x)
		var by: int = roundi(b.y)
		var dx: int = absi(bx - ax)
		var dy: int = -absi(by - ay)
		var sx: int = 1 if ax < bx else -1
		var sy: int = 1 if ay < by else -1
		var err: int = dx + dy
		var cx: int = ax
		var cy: int = ay
		var guard: int = 0
		while guard < 4096:
			guard += 1
			if cx < 0 or cy < 0 or cx >= map_width or cy >= map_height:
				break
			var cc := Vector2i(cx, cy)
			if out.is_empty() or out[out.size() - 1] != cc:
				out.append(cc)
			if cx == bx and cy == by:
				break
			var e2: int = 2 * err
			if e2 >= dy:
				err += dy
				cx += sx
			if e2 <= dx:
				err += dx
				cy += sy
	return out

## P3: дорога-путь A* → извилистость (поперечный fBm ±wiggle клеток) → Чайкин → растеризация.
func _road_smooth_cells(pth: Array, wiggle: float, iters: int) -> Array[Vector2i]:
	if pth.size() < 2:
		return []
	if _road_wiggle_noise == null:
		_road_wiggle_noise = FastNoiseLite.new()
		_road_wiggle_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_road_wiggle_noise.seed = (int(map_seed) * 7919 + 9001) & 0x7FFFFFFF
		_road_wiggle_noise.frequency = 0.12
	var pts: Array = []
	for ci in range(pth.size()):
		var c: Vector2i = pth[ci]
		var off := Vector2.ZERO
		if ci > 0 and ci < pth.size() - 1 and wiggle > 0.0:
			var prev: Vector2i = pth[ci - 1]
			var nxtc: Vector2i = pth[ci + 1]
			var dirv := Vector2(nxtc.x - prev.x, nxtc.y - prev.y)
			if dirv.length_squared() > 0.001:
				var perp := Vector2(-dirv.y, dirv.x).normalized()
				var n1: float = _road_wiggle_noise.get_noise_2d(float(c.x) * 1.7, float(c.y) * 1.7)
				off = perp * (n1 * wiggle)
		pts.append(Vector2(c.x, c.y) + off)
	var res: Array[Vector2i] = _road_rasterize(_road_chaikin(pts, iters))
	if grid.is_empty():
		return res
	# р7: сглаживание/вигл может задеть стену — заменяем на ближайшую проходимую
	# (иначе нить/дорога пересекает скалу, а покраска клетку-стену пропускает).
	var safe: Array[Vector2i] = []
	for cc: Vector2i in res:
		if cc.x >= 1 and cc.y >= 1 and cc.x < map_width - 1 and cc.y < map_height - 1 and int(grid[cc.y][cc.x]) == 0:
			safe.append(cc)
			continue
		var prev_c: Vector2i = safe[safe.size() - 1] if not safe.is_empty() else cc
		var best_c: Vector2i = cc
		var best_d: int = 1 << 30
		for rad in range(1, 4):
			var found: bool = false
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					if absi(dx) != rad and absi(dy) != rad:
						continue
					var nx: int = cc.x + dx
					var ny: int = cc.y + dy
					if nx < 1 or ny < 1 or nx >= map_width - 1 or ny >= map_height - 1:
						continue
					if int(grid[ny][nx]) != 0:
						continue
					var d2: int = (nx - prev_c.x) * (nx - prev_c.x) + (ny - prev_c.y) * (ny - prev_c.y)
					if d2 < best_d:
						best_d = d2
						best_c = Vector2i(nx, ny)
						found = true
			if found:
				break
		if best_c == cc:
			continue
		if safe.is_empty() or safe[safe.size() - 1] != best_c:
			safe.append(best_c)
	# р7: если сглаживание перепрыгнуло стену — обходим её по проходимым клеткам.
	var bridged: Array[Vector2i] = []
	for i_s in range(safe.size()):
		if not bridged.is_empty():
			var pa: Vector2i = bridged[bridged.size() - 1]
			var pb: Vector2i = safe[i_s]
			if maxi(absi(pa.x - pb.x), absi(pa.y - pb.y)) > 1:
				var mids: Array[Vector2i] = _walk_bridge_cells(pa, pb)
				if mids.is_empty() and astar != null:
					# р10 (fix по ревью): окно ±6 не хватило (толстая стена/край карты) —
					# обход через общий A*, чтобы разрыв в сглаженной дороге не остался.
					var ap: Array = astar.get_id_path(pa, pb)
					for ai2 in range(1, ap.size()):
						var ac: Vector2i = ap[ai2]
						if mids.is_empty() or mids[mids.size() - 1] != ac:
							mids.append(ac)
				for mid_c: Vector2i in mids:
					if bridged.is_empty() or bridged[bridged.size() - 1] != mid_c:
						bridged.append(mid_c)
		if bridged.is_empty() or bridged[bridged.size() - 1] != safe[i_s]:
			bridged.append(safe[i_s])
	return bridged

func _walk_bridge_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	# Короткий обход стен 4-связностью в окне ±6 клеток (для сглаженной дороги).
	var out: Array[Vector2i] = []
	if a == b:
		return out
	var bx0: int = maxi(1, mini(a.x, b.x) - 6)
	var bx1: int = mini(map_width - 2, maxi(a.x, b.x) + 6)
	var by0: int = maxi(1, mini(a.y, b.y) - 6)
	var by1: int = mini(map_height - 2, maxi(a.y, b.y) + 6)
	var prev: Dictionary = {a: a}
	var q: Array[Vector2i] = [a]
	var head: int = 0
	var found: bool = false
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		if cur == b:
			found = true
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cur.x + d.x
			var ny: int = cur.y + d.y
			if nx < bx0 or nx > bx1 or ny < by0 or ny > by1:
				continue
			if int(grid[ny][nx]) != 0:
				continue
			var nc := Vector2i(nx, ny)
			if prev.has(nc):
				continue
			prev[nc] = cur
			q.append(nc)
	if not found:
		return out
	var rev: Array[Vector2i] = []
	var cur2: Vector2i = b
	while cur2 != a:
		rev.append(cur2)
		cur2 = prev[cur2] as Vector2i
	rev.reverse()
	for i_r in range(maxi(0, rev.size() - 1)):
		out.append(rev[i_r])
	return out

func _dfs_euler(adj: Dictionary, u: int, parent: int, tour: Array) -> void:
	tour.append(u)
	for v: Variant in (adj[u] as Array):
		var vv: int = int(v)
		if vv == parent:
			continue
		_dfs_euler(adj, vv, u, tour)
		tour.append(u)

func _chain_order_cost(order: Array, node_idx: Dictionary, best_cost: Array) -> float:
	var tot: float = 0.0
	for k in range(order.size() - 1):
		var a: int = int(node_idx.get(order[k], -1))
		var b: int = int(node_idx.get(order[k + 1], -1))
		if a >= 0 and b >= 0:
			tot += float(best_cost[a][b])
	return tot

## Этап3 MapgenSpecReview (решения Р3+Б): дорожная сеть по стоимости биомов.
## Якоря (клетки деревень) соединяются MST по A*-стоимости (`road_cell_cost`), плюс 1–2
## выхода к краям карты. Пути сглаживаются (2 итерации усреднения) и расширяются до полосы
## 3 клетки (ось ±1) с покраской в old_road. Малые карты/без весов — no-op.
func build_weighted_roads(anchors: Array, edge_exits: int = 2, radius: int = 1, hutors: Array = []) -> Dictionary:
	var out: Dictionary = {"ok": false, "paths": 0, "cells": 0, "exits": 0, "anchors": 0}
	if map_width * map_height <= 160 * 120 or weight_grid.size() != 4 or grid.is_empty():
		return out
	var nodes: Array = []
	for a: Variant in anchors:
		if not (a is Vector2i):
			continue
		var c: Vector2i = a
		if c.x < 1 or c.y < 1 or c.x >= map_width - 1 or c.y >= map_height - 1:
			continue
		if not is_walkable(c):
			# р5 (C): якорь на стене — берём ближайшую проходимую клетку (радиус 3).
			var fixed: bool = false
			for rad in range(1, 4):
				for dy in range(-rad, rad + 1):
					for dx in range(-rad, rad + 1):
						if absi(dx) != rad and absi(dy) != rad:
							continue
						var nc := Vector2i(c.x + dx, c.y + dy)
						if nc.x < 1 or nc.y < 1 or nc.x >= map_width - 1 or nc.y >= map_height - 1:
							continue
						if is_walkable(nc) and not nodes.has(nc):
							c = nc
							fixed = true
							break
					if fixed:
						break
				if fixed:
					break
			if not fixed:
				continue
		if nodes.has(c):
			continue
		nodes.append(c)
	if nodes.size() < 2:
		return out
	# Калибровка р2: запомнить legacy old_road (сплайн-тракт) — после постройки A*-сети
	# клетки вне сети вернуть доминирующему биому (без дублей дорог).
	var legacy_old: Array[Vector2i] = []
	for yy0 in range(map_height):
		for xx0 in range(map_width):
			if str(biome_grid[yy0][xx0]) == "old_road":
				legacy_old.append(Vector2i(xx0, yy0))
	# A* по стоимости биомов (диагонали запрещены — дорога 4-связная).
	var ra := AStarGrid2D.new()
	ra.region = Rect2i(0, 0, map_width, map_height)
	ra.cell_size = Vector2(1, 1)
	ra.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	ra.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	ra.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	ra.update()
	for y in range(map_height):
		for x in range(map_width):
			var cc := Vector2i(x, y)
			if grid[y][x] == 1 or lake_cells.has(y * map_width + x):
				ra.set_point_solid(cc, true)
			else:
				ra.set_point_weight_scale(cc, road_cell_cost(cc))
	# Полный граф путей между якорями (n ≤ ~12, A* быстрый).
	var n: int = nodes.size()
	var best_cost: Array = []
	var paths: Array = []
	for i in range(n):
		best_cost.append([])
		paths.append([])
		for j in range(n):
			best_cost[i].append(0.0 if i == j else INF)
			paths[i].append([])
	for i in range(n):
		for j in range(i + 1, n):
			var pth: Array = ra.get_id_path(nodes[i], nodes[j])
			if pth.is_empty():
				continue
			var cst: float = 0.0
			for cell: Vector2i in pth:
				cst += road_cell_cost(cell)
			best_cost[i][j] = cst
			best_cost[j][i] = cst
			paths[i][j] = pth
			var rpth: Array = pth.duplicate()
			rpth.reverse()
			paths[j][i] = rpth
	# MST (Prim) по стоимости пути.
	var in_tree: Array = [false]
	in_tree.resize(n)
	in_tree.fill(false)
	in_tree[0] = true
	var selected: Array = []
	var mst_edges: Array = []
	for _step in range(n - 1):
		var bi: int = -1
		var bj: int = -1
		var bc: float = INF
		for i in range(n):
			if not bool(in_tree[i]):
				continue
			for j in range(n):
				if bool(in_tree[j]):
					continue
				if float(best_cost[i][j]) < bc and not (paths[i][j] as Array).is_empty():
					bc = float(best_cost[i][j])
					bi = i
					bj = j
		if bj < 0:
			break
		in_tree[bj] = true
		selected.append(paths[bi][bj])
		mst_edges.append([bi, bj])
	# Выходы к краям: западный якорь → левый край, восточный → правый (или один на edge_exits).
	var west_i: int = 0
	var east_i: int = 0
	for i in range(n):
		if nodes[i].x < nodes[west_i].x:
			west_i = i
		if nodes[i].x > nodes[east_i].x:
			east_i = i
	var exits: Array = []
	if edge_exits >= 1:
		var target_e := _nearest_edge_walkable(map_width - 1, nodes[east_i].y)
		if target_e.x >= 0:
			exits.append(ra.get_id_path(nodes[east_i], target_e))
	if edge_exits >= 2:
		var target_w := _nearest_edge_walkable(0, nodes[west_i].y)
		if target_w.x >= 0:
			exits.append(ra.get_id_path(nodes[west_i], target_w))
	for e: Array in exits:
		if not e.is_empty():
			selected.append(e)
			out["exits"] = int(out["exits"]) + 1
	# 4б: ответвления к декор-хуторам — A* к ближайшей клетке основной сети (тропа radius 0).
	var branch_paths: Array = []
	if not hutors.is_empty():
		var net_cells: Array = []
		for pth_n: Variant in selected:
			for cn: Vector2i in pth_n:
				net_cells.append(cn)
		for hc_v: Variant in hutors:
			if not (hc_v is Vector2i):
				continue
			var hc: Vector2i = hc_v
			if not is_walkable(hc):
				continue
			var near_c := Vector2i(-1, -1)
			var best_d2: int = 1 << 30
			for cn2: Vector2i in net_cells:
				var dd: int = (cn2.x - hc.x) * (cn2.x - hc.x) + (cn2.y - hc.y) * (cn2.y - hc.y)
				if dd < best_d2:
					best_d2 = dd
					near_c = cn2
			if near_c.x < 0:
				continue
			if branch_paths.size() >= 8:
				break  # P3: не больше 8 ответвлений к хуторам (именьше «мешанины» дорог)
			var bp: Array = ra.get_id_path(hc, near_c)
			if bp.size() >= 2:
				branch_paths.append(bp)
				out["hutors"] = int(out.get("hutors", 0)) + 1
	# Сглаживание (2 итерации усреднения) + расширение полосой и покраска в old_road.
	var painted: Dictionary = {}
	var road_added: Array = []
	var sm_mst: Array = []
	for si_sel in range(selected.size()):
		var pth: Array = selected[si_sel]
		if pth.size() < 2:
			if si_sel < mst_edges.size():
				sm_mst.append([])
			continue
		var sm: Array[Vector2i] = _road_smooth_cells(pth, 2.5, 2)
		if si_sel < mst_edges.size():
			sm_mst.append(sm)
		out["paths"] = int(out["paths"]) + 1
		for cell: Vector2i in sm:
			for dy in range(-radius, radius + 1):
				for dx in range(-radius, radius + 1):
					if dx * dx + dy * dy > radius * radius:
						continue
					var q := Vector2i(cell.x + dx, cell.y + dy)
					if q.x < 0 or q.y < 0 or q.x >= map_width or q.y >= map_height:
						continue
					if grid[q.y][q.x] == 1:
						continue
					var key: int = q.y * map_width + q.x
					if painted.has(key):
						continue
					painted[key] = true
					if str(biome_grid[q.y][q.x]) != "old_road":
						biome_grid[q.y][q.x] = "old_road"
					road_added.append(q)
	# Ответвления к хуторам: узкая тропа (radius 0), 1 итерация сглаживания.
	for bp_v: Variant in branch_paths:
		var bpath: Array = bp_v
		var smb: Array[Vector2i] = _road_smooth_cells(bpath, 1.2, 1)
		for cellb: Vector2i in smb:
			if cellb.x < 0 or cellb.y < 0 or cellb.x >= map_width or cellb.y >= map_height:
				continue
			if grid[cellb.y][cellb.x] == 1:
				continue
			var keyb: int = cellb.y * map_width + cellb.x
			if painted.has(keyb):
				continue
			painted[keyb] = true
			if str(biome_grid[cellb.y][cellb.x]) != "old_road":
				biome_grid[cellb.y][cellb.x] = "old_road"
			road_added.append(cellb)
	out["cells"] = painted.size()
	out["anchors"] = n
	out["ok"] = int(out["paths"]) > 0
	if out["ok"]:
		# 3.2b (решение Б) + калибровка р3 (B): «нить тракта» = западный край → деревни
		# (жадный ближайший обход + 2-opt по стоимости A*) → восточный край.
		var chain: Array[Vector2i] = []
		var w_node: Vector2i = _nearest_edge_walkable(0, nodes[west_i].y)
		var e_node: Vector2i = _nearest_edge_walkable(map_width - 1, nodes[east_i].y)
		# р4 (A): нить тракта = Euler-обход MST-дерева — все переходы идут по рёбрам сети
		# (уже в selected/painted), отдельных A*-путей нет → параллельных «нить vs MST» дорог нет.
		var adj: Dictionary = {}
		for i_e in range(nodes.size()):
			adj[i_e] = []
		for e_m: Variant in mst_edges:
			var em: Array = e_m
			(adj[int(em[0])] as Array).append(int(em[1]))
			(adj[int(em[1])] as Array).append(int(em[0]))
		var start_idx: int = 0
		var best_dw: int = 1 << 30
		var w_ref: Vector2i = w_node if w_node.x >= 0 else nodes[west_i]
		for i_s in range(nodes.size()):
			var dw: int = (nodes[i_s].x - w_ref.x) * (nodes[i_s].x - w_ref.x) + (nodes[i_s].y - w_ref.y) * (nodes[i_s].y - w_ref.y)
			if dw < best_dw:
				best_dw = dw
				start_idx = i_s
		var tour: Array = []
		_dfs_euler(adj, start_idx, -1, tour)
		# р6: ориентация сглаженных клеток MST-ребра для пары (a,b).
		var sm_edge_map: Dictionary = {}
		for ei in range(mst_edges.size()):
			if ei >= sm_mst.size():
				break
			var em0: Array = mst_edges[ei]
			var s_arr: Array = sm_mst[ei]
			if (s_arr as Array).is_empty():
				continue
			sm_edge_map["%d_%d" % [int(em0[0]), int(em0[1])]] = s_arr
			var s_rev: Array = s_arr.duplicate()
			s_rev.reverse()
			sm_edge_map["%d_%d" % [int(em0[1]), int(em0[0])]] = s_rev
		for ti in range(tour.size() - 1):
			var a_i: int = int(tour[ti])
			var b_i: int = int(tour[ti + 1])
			if a_i == b_i:
				continue
			var seg_e: Array = sm_edge_map.get("%d_%d" % [a_i, b_i], paths[a_i][b_i])
			for sc0: Variant in seg_e:
				var scv: Vector2i = sc0
				chain.append(scv)
		if chain.size() >= 2:
			route_cells = chain
			# Брод: если crossing не попал в нить — пришить A*-спурт к ближайшей клетке нити.
			if crossing.x >= 0 and not route_cells.has(crossing):
				var near_n := Vector2i(-1, -1)
				var best_dn: int = 1 << 30
				for cn3: Vector2i in route_cells:
					var d3: int = (cn3.x - crossing.x) * (cn3.x - crossing.x) + (cn3.y - crossing.y) * (cn3.y - crossing.y)
					if d3 < best_dn:
						best_dn = d3
						near_n = cn3
				if near_n.x >= 0:
					var spur: Array = ra.get_id_path(crossing, near_n)
					if spur.size() >= 2:
						# р10 (fix по ревью): спурт вставляется в точке near_n «туда и
						# обратно» — иначе полилиния миникарты прыгает от конца нити
						# к броду (фантомный отрезок, тот же класс, что чинил р7).
						var ins_idx: int = -1
						for ri_sp in range(route_cells.size()):
							if route_cells[ri_sp] == near_n:
								ins_idx = ri_sp
								break
						if ins_idx >= 0:
							var spur_fwd: Array = []
							for sc3: Variant in spur:
								var scv3: Vector2i = sc3
								if spur_fwd.is_empty() or spur_fwd[spur_fwd.size() - 1] != scv3:
									spur_fwd.append(scv3)
							var insert_seq: Array = []
							for ri2 in range(spur_fwd.size() - 1, -1, -1):
								var rc3: Vector2i = spur_fwd[ri2]
								if insert_seq.is_empty() or insert_seq[insert_seq.size() - 1] != rc3:
									insert_seq.append(rc3)
							for ri3 in range(1, spur_fwd.size()):
								var fc3: Vector2i = spur_fwd[ri3]
								if insert_seq.is_empty() or insert_seq[insert_seq.size() - 1] != fc3:
									insert_seq.append(fc3)
							for k_ins in range(insert_seq.size() - 1, -1, -1):
								route_cells.insert(ins_idx + 1, insert_seq[k_ins])
						else:
							for sc4: Variant in spur:
								var scv4: Vector2i = sc4
								if not route_cells.has(scv4):
									route_cells.append(scv4)
			# A4: нить — видимая дорога; после р6 идёт по сглаженным клеткам сети,
			# поэтому новых клеток не добавляет (chain_extra=0; сырых A*-дублей нет).
			var chain_extra: int = 0
			for chc: Vector2i in route_cells:
				if chc.x < 0 or chc.y < 0 or chc.x >= map_width or chc.y >= map_height:
					continue
				if grid[chc.y][chc.x] == 1:
					continue
				var chk: int = chc.y * map_width + chc.x
				if painted.has(chk):
					continue
				painted[chk] = true
				chain_extra += 1
				if str(biome_grid[chc.y][chc.x]) != "old_road":
					biome_grid[chc.y][chc.x] = "old_road"
				road_added.append(chc)
			out["chain_extra_cells"] = chain_extra
			_rebuild_route_world()
			route_dist = _distance_field(route_cells)
			out["route_cells"] = route_cells.size()
		# A3: road_cells = только сеть (painted+нить), без фантомов legacy; чистка обочин сети.
		road_cells.clear()
		for rcx: Vector2i in road_added:
			road_cells.append(rcx)
		road_dist = _distance_field(road_cells)
		# р11: мосты на пересечениях дороги и реки + декоративные броды (для оверлея).
		_compute_river_crossings()
		_compute_extra_fords()
		out["bridges"] = river_crossings.size()
		out["extra_fords"] = extra_fords.size()
		for rcy: Vector2i in road_added:
			_clear_around(rcy, 1)
		# Вернуть биом legacy old_road вне новой сети (перекрёстки: сеть painted приоритетна).
		for lc: Vector2i in legacy_old:
			var lk: int = lc.y * map_width + lc.x
			if painted.has(lk):
				continue
			if ford_cells.has(lc):
				continue
			if lc.distance_to(finish_cell) <= 3:
				continue
			var ridg: int = int(region_grid[lc.y][lc.x]) if region_grid.size() > lc.y else -1
			var base_b: String = str(regions[ridg]["biome"]) if ridg >= 0 and ridg < regions.size() else "meadow"
			biome_grid[lc.y][lc.x] = _weighted_biome_at(lc.x, lc.y, base_b)
		# р5: реставрация могла вернуть одиночные клетки (argmax без majority) — чистим мелкие пятна.
		_remove_tiny_biome_patches(6)
		_invalidate_chunks()
	generation_report["weighted_roads"] = out.duplicate()
	return out

## Этап4 (схема C): средний вес биома (meadow/dark_forest/bog/rocky_ridge) в радиусе клеток.
## Без весов (малые карты/legacy) возвращает -1.0 — вызывающий код пропускает условие.
## р13: озёра (0–3 на карту, суммарная площадь ≤5% карты). Формы: круг, залив с мысом,
## серп, лодочка, восьмёрка, капля. Вода рисуется текстурой реки (water_cells), по краю —
## мелководье (shallow_cells). Непроходимость — отдельным этапом (сейчас только визуал).
func _generate_lakes(rng: RandomNumberGenerator) -> void:
	lake_cells.clear()
	lake_info.clear()
	if map_width * map_height <= 160 * 120 or grid.is_empty():
		return
	var total_cap: int = int(floor(float(map_width * map_height) * 0.05))
	# 0–3 озера: обычно 1–3, пустая карта (~15%) — тоже допустимый вариант.
	var want: int = 0 if rng.randf() < 0.15 else rng.randi_range(1, 3)
	var shapes: Array = ["round", "bay", "crescent", "boat", "figure8", "drop"]
	var used_area: int = 0
	var made: int = 0
	for _attempt in range(want * 40):
		if made >= want or used_area >= total_cap:
			break
		var shape: String = str(shapes[rng.randi_range(0, shapes.size() - 1)])
		var radius: int = rng.randi_range(5, 13)
		# предельная площадь фигуры (круг/дуга ~πR²; серп/восьмёрка — меньше)
		var max_area: int = int(float(total_cap - used_area))
		var spot := Vector2i(rng.randi_range(12, map_width - 13), rng.randi_range(12, map_height - 13))
		if int(grid[spot.y][spot.x]) == 1 or is_site_reserved(spot, 2):
			continue
		if int(route_dist[spot.y][spot.x]) < 10 or int(road_dist[spot.y][spot.x]) < 6:
			continue
		if river_dist.size() > spot.y and int(river_dist[spot.y][spot.x]) < 8:
			continue
		if spot.distance_to(start_cell) < 16 or spot.distance_to(finish_cell) < 16:
			continue
		if crossing.x >= 0 and spot.distance_to(crossing) < 12:
			continue
		var cells := _lake_shape_cells(shape, spot, radius, rng)
		if cells.size() < 12 or cells.size() > max_area:
			continue
		# проверка: все клетки свободны от стен/тракта/реки/старт-финиша, и не касаются других озёр
		var ok: bool = true
		for lc: Vector2i in cells:
			if lc.x < 6 or lc.y < 6 or lc.x >= map_width - 6 or lc.y >= map_height - 6:
				ok = false
				break
			if int(grid[lc.y][lc.x]) == 1:
				ok = false
				break
			if int(route_dist[lc.y][lc.x]) < 6 or int(road_dist[lc.y][lc.x]) < 3:
				ok = false
				break
			if river_dist.size() > lc.y and int(river_dist[lc.y][lc.x]) < 4:
				ok = false
				break
			if lake_cells.has(lc.y * map_width + lc.x):
				ok = false
				break
			if lc.distance_to(start_cell) < 12 or lc.distance_to(finish_cell) < 12:
				ok = false
				break
		if not ok:
			continue
		# применяем: ядро + кольцо мелководья
		for lc2: Vector2i in cells:
			var k: int = lc2.y * map_width + lc2.x
			lake_cells[k] = true
			water_cells[k] = true
			if int(grid[lc2.y][lc2.x]) == 0:
				biome_grid[lc2.y][lc2.x] = "bog"
		for lc3: Vector2i in cells:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx: int = lc3.x + dx
					var ny: int = lc3.y + dy
					if nx < 0 or ny < 0 or nx >= map_width or ny >= map_height:
						continue
					if int(grid[ny][nx]) == 1:
						continue
					var nk: int = ny * map_width + nx
					if water_cells.has(nk) or shallow_cells.has(nk):
						continue
					if Vector2i(nx, ny).distance_to(start_cell) < 4 or Vector2i(nx, ny).distance_to(finish_cell) < 4:
						continue
					shallow_cells[nk] = true
		lake_info.append({"shape": shape, "center": spot, "radius": radius, "cells": cells.size()})
		used_area += cells.size()
		made += 1

func _lake_shape_cells(shape: String, center: Vector2i, radius: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r: float = float(radius)
	var ang0: float = rng.randf_range(0.0, TAU)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = (int(map_seed) * 104729 + center.x * 131 + center.y * 977) & 0x7FFFFFFF
	noise.frequency = 0.22
	var ca: float = cos(ang0)
	var sa: float = sin(ang0)
	var half: int = radius + 3
	for dy in range(-half, half + 1):
		for dx in range(-half, half + 1):
			# локальные координаты вдоль оси озера (поворот на ang0)
			var lx: float = float(dx) * ca + float(dy) * sa
			var ly: float = -float(dx) * sa + float(dy) * ca
			var dist: float = sqrt(float(dx * dx + dy * dy))
			var inside: bool = false
			match shape:
				"round":
					var edge: float = r * (1.0 + 0.30 * noise.get_noise_2d(float(dx + center.x), float(dy + center.y)))
					inside = dist <= edge
				"bay":
					# круг с мысом суши, вдающимся внутрь с одной стороны
					var edge2: float = r * (1.0 + 0.22 * noise.get_noise_2d(float(dx + center.x), float(dy + center.y)))
					inside = dist <= edge2
					if inside and lx > r * 0.1 and absf(ly) < r * 0.36:
						inside = false
				"crescent":
					var ring: float = sqrt(lx * lx + (ly + r * 0.55) * (ly + r * 0.55))
					inside = ring >= r * 0.45 and ring <= r * 1.25 and ly <= r * 0.35
				"boat":
					var ell: float = (lx * lx) / (r * r * 1.9) + (ly * ly) / (r * r * 0.55)
					inside = ell <= 1.0 + 0.25 * noise.get_noise_2d(float(dx + center.x), float(dy + center.y))
				"figure8":
					var d1: float = Vector2(lx - r * 0.45, ly).length()
					var d2: float = Vector2(lx + r * 0.45, ly).length()
					var r1: float = r * (0.62 + 0.15 * noise.get_noise_2d(float(dx + center.x), float(dy + center.y)))
					inside = (d1 <= r1 or d2 <= r1) and not (absf(ly) > r1 * 1.05)
				"drop":
					var w: float = r * (0.45 + 0.65 * clampf((lx + r) / (2.0 * r), 0.0, 1.0))
					inside = absf(ly) <= w * 0.62 and lx >= -r and lx <= r * 1.15 and (lx * lx + ly * ly) <= (r * 1.15) * (r * 1.15) + 2.0 * r * r
			if inside:
				out.append(Vector2i(center.x + dx, center.y + dy))
	return out

## р11: кластеры «дорога ∩ река» → данные моста (центр, угол дороги, длина полотна).
func _compute_river_crossings() -> void:
	river_crossings.clear()
	if water_cells.is_empty() or road_cells.is_empty():
		return
	var road_set: Dictionary = {}
	for rc: Vector2i in road_cells:
		road_set[rc.y * map_width + rc.x] = true
	var inter: Dictionary = {}
	for rk: Variant in road_set.keys():
		if water_cells.has(rk):
			inter[rk] = true
	if inter.is_empty():
		return
	var ts: float = float(tile_size)
	var seen: Dictionary = {}
	for k0: Variant in inter.keys():
		if seen.has(k0):
			continue
		var comp: Array = []
		var st: Array = [int(k0)]
		seen[int(k0)] = true
		while not st.is_empty():
			var kk: int = int(st.pop_back())
			comp.append(kk)
			var cx: int = kk % map_width
			var cy: int = kk / map_width
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nk: int = (cy + d.y) * map_width + (cx + d.x)
				if inter.has(nk) and not seen.has(nk):
					seen[nk] = true
					st.append(nk)
		if comp.is_empty():
			continue
		# Подходы: road-клетки вне воды вокруг кластера (берега).
		var appr: Array = []
		for ck: Variant in comp:
			var ax: int = int(ck) % map_width
			var ay: int = int(ck) / map_width
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx: int = ax + dx
					var ny: int = ay + dy
					if nx < 0 or ny < 0 or nx >= map_width or ny >= map_height:
						continue
					var nk2: int = ny * map_width + nx
					if road_set.has(nk2) and not inter.has(nk2) and not appr.has(nk2):
						appr.append(nk2)
		if appr.size() < 2:
			continue
		# Направление дороги: пара наиболее удалённых подходов.
		var best_a: int = int(appr[0])
		var best_b: int = int(appr[1])
		var best_d: float = -1.0
		for i1 in range(appr.size()):
			for i2 in range(i1 + 1, appr.size()):
				var p1 := Vector2(int(appr[i1]) % map_width, int(appr[i1]) / map_width)
				var p2 := Vector2(int(appr[i2]) % map_width, int(appr[i2]) / map_width)
				var dd: float = p1.distance_squared_to(p2)
				if dd > best_d:
					best_d = dd
					best_a = int(appr[i1])
					best_b = int(appr[i2])
		var pa := Vector2(best_a % map_width, best_a / map_width)
		var pb := Vector2(best_b % map_width, best_b / map_width)
		var dirv: Vector2 = pb - pa
		if dirv.length_squared() < 0.001:
			dirv = Vector2(1, 0)
		var ang: float = atan2(dirv.y, dirv.x)
		var u := dirv.normalized()
		# Продольный размер кластера (в клетках) + заход на берега.
		var proj_min: float = 1e9
		var proj_max: float = -1e9
		var csum := Vector2.ZERO
		for ck2: Variant in comp:
			var cc := Vector2(int(ck2) % map_width, int(ck2) / map_width) + Vector2(0.5, 0.5)
			csum += cc
			var pr: float = cc.dot(u)
			proj_min = minf(proj_min, pr)
			proj_max = maxf(proj_max, pr)
		var center_cell: Vector2 = csum / float(comp.size())
		var center_w: Vector2 = grid_to_world(Vector2i(int(center_cell.x), int(center_cell.y))) + Vector2(ts, ts) * 0.5
		var deck_px: float = maxf(2.0, (proj_max - proj_min) + 1.5) * ts
		river_crossings.append({"center": center_w, "angle": ang, "deck_px": deck_px})

## р11: два декоративных брода вне тракта (детерминированно по индексам русла).
func _compute_extra_fords() -> void:
	extra_fords.clear()
	if river_cells.size() < 24:
		return
	var ts: float = float(tile_size)
	var used: Array = []
	for frac: float in [0.2, 0.8]:
		var idx: int = clampi(int(float(river_cells.size()) * frac), 6, river_cells.size() - 7)
		var fc: Vector2i = river_cells[idx]
		if fc.x < 1 or fc.y < 1 or fc.x >= map_width - 1 or fc.y >= map_height - 1:
			continue
		if int(grid[fc.y][fc.x]) == 1:
			continue
		if fc.distance_to(start_cell) < 8 or fc.distance_to(finish_cell) < 8:
			continue
		if route_dist.size() > fc.y and route_dist[fc.y].size() > fc.x and int(route_dist[fc.y][fc.x]) <= 6:
			continue
		var too_close: bool = false
		for uc: Variant in used:
			if fc.distance_to(uc) < 24:
				too_close = true
				break
		if too_close:
			continue
		used.append(fc)
		var p0: Vector2i = river_cells[maxi(0, idx - 4)]
		var p1: Vector2i = river_cells[mini(river_cells.size() - 1, idx + 4)]
		var tang := Vector2(float(p1.x - p0.x), float(p1.y - p0.y))
		if tang.length_squared() < 1.0:
			tang = Vector2(1, 0)
		# Широкая ось тайла брода поперёк течения → поворот = угол течения + 90°.
		var flow_ang: float = atan2(tang.y, tang.x)
		var pos_w: Vector2 = grid_to_world(fc) + Vector2(ts, ts) * 0.5
		extra_fords.append({"cell": fc, "pos": pos_w, "angle": flow_ang + PI * 0.5})

func get_biome_weight_avg(cell: Vector2i, biome: String, radius: int) -> float:
	if weight_grid.size() != 4 or radius < 0:
		return -1.0
	var names: Array = ["meadow", "dark_forest", "bog", "rocky_ridge"]
	var bi: int = names.find(biome)
	if bi < 0:
		return -1.0
	var x0: int = maxi(0, cell.x - radius)
	var x1: int = mini(map_width - 1, cell.x + radius)
	var y0: int = maxi(0, cell.y - radius)
	var y1: int = mini(map_height - 1, cell.y + radius)
	var acc: float = 0.0
	var cnt: int = 0
	for yy in range(y0, y1 + 1):
		for xx in range(x0, x1 + 1):
			if (xx - cell.x) * (xx - cell.x) + (yy - cell.y) * (yy - cell.y) > radius * radius:
				continue
			acc += float(weight_grid[bi][yy * map_width + xx])
			cnt += 1
	if cnt <= 0:
		return -1.0
	return acc / float(cnt)

func _nearest_edge_walkable(edge_x: int, y_hint: int) -> Vector2i:
	# Ближайшая проходимая клетка у края (внутри стены-периметра border_thickness).
	var x: int = border_thickness if edge_x <= 0 else map_width - 1 - border_thickness
	for dy in range(0, map_height):
		for sgn: int in [1, -1]:
			var y: int = y_hint + dy * sgn
			if y < border_thickness or y >= map_height - border_thickness:
				continue
			if grid[y][x] == 0:
				return Vector2i(x, y)
			if dy == 0:
				break
	return Vector2i(-1, -1)

func _region_biome_summary() -> Dictionary:
	var out: Dictionary = {}
	for r: Variant in regions:
		var rd: Dictionary = r
		var b: String = str(rd.get("biome", ""))
		out[b] = int(out.get(b, 0)) + 1
	return out

func get_generation_report() -> Dictionary:
	return generation_report.duplicate(true)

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
	_path_cache.clear()
	_path_cache_order.clear()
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

func _path_cache_key(from_cell: Vector2i, to_cell: Vector2i) -> int:
	return (from_cell.y * map_width + from_cell.x) * (map_width * map_height) + (to_cell.y * map_width + to_cell.x)


func get_path_world(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var from_cell := world_to_grid(from_world)
	var to_cell := world_to_grid(to_world)
	if not is_walkable(to_cell):
		to_cell = find_nearest_walkable(to_cell)
	# P0: если юнит чуть вошёл в стену/край клетки, стартуем с ближайшей проходимой клетки.
	if not is_walkable(from_cell):
		from_cell = find_nearest_walkable(from_cell, 4)
	if to_cell == Vector2i(-1, -1) or from_cell == Vector2i(-1, -1) or not is_walkable(from_cell):
		return PackedVector2Array()
	var key: int = _path_cache_key(from_cell, to_cell)
	if _path_cache.has(key):
		path_cache_hits += 1
		return _path_cache[key]
	path_cache_misses += 1
	var id_path := astar.get_id_path(from_cell, to_cell)
	var world_path := PackedVector2Array()
	for c: Vector2i in id_path:
		world_path.append(grid_to_world(c) + Vector2(tile_size / 2.0, tile_size / 2.0))
	if _path_cache_order.size() >= PATH_CACHE_MAX:
		var old_key: Variant = _path_cache_order.pop_front()
		_path_cache.erase(old_key)
	_path_cache[key] = world_path
	_path_cache_order.append(key)
	return world_path

# P0: компоненты связности проходимых клеток (BFS один раз, дёшево для 112x84).
var _walk_comp: Array = []

func _ensure_walk_components() -> void:
	if _walk_comp.size() == map_height and map_height > 0 and _walk_comp[0].size() == map_width:
		return
	_walk_comp = []
	for y in range(map_height):
		var row: Array = []
		row.resize(map_width)
		row.fill(-1)
		_walk_comp.append(row)
	var cid: int = 0
	for sy in range(map_height):
		for sx in range(map_width):
			if grid[sy][sx] != 0 or int(_walk_comp[sy][sx]) != -1:
				continue
			var q: Array = [Vector2i(sx, sy)]
			_walk_comp[sy][sx] = cid
			var qi: int = 0
			while qi < q.size():
				var c: Vector2i = q[qi]
				qi += 1
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: Vector2i = c + d
					if nc.x < 0 or nc.y < 0 or nc.x >= map_width or nc.y >= map_height:
						continue
					if grid[nc.y][nc.x] != 0 or int(_walk_comp[nc.y][nc.x]) != -1:
						continue
					_walk_comp[nc.y][nc.x] = cid
					q.append(nc)
			cid += 1

func same_component(a_world: Vector2, b_world: Vector2) -> bool:
	if map_width <= 0 or map_height <= 0:
		return true
	_ensure_walk_components()
	var ca: Vector2i = world_to_grid(a_world)
	var cb: Vector2i = world_to_grid(b_world)
	if not is_walkable(ca):
		ca = find_nearest_walkable(ca, 4)
	if not is_walkable(cb):
		cb = find_nearest_walkable(cb, 4)
	if ca == Vector2i(-1, -1) or cb == Vector2i(-1, -1):
		return false
	return int(_walk_comp[ca.y][ca.x]) == int(_walk_comp[cb.y][cb.x])

func is_component_reachable(a_world: Vector2, b_world: Vector2) -> bool:
	return same_component(a_world, b_world)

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

func get_object_at_cell(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return ""
	var idx: int = cell.y * map_width + cell.x
	if idx < 0 or idx >= object_grid.size():
		return ""
	var oi: int = int(object_grid[idx])
	if oi <= 0 or oi > _object_ids.size():
		return ""
	return _object_ids[oi - 1]

func get_object_at_world(pos: Vector2) -> String:
	return get_object_at_cell(world_to_grid(pos))

func get_object_def_at_cell(cell: Vector2i) -> Dictionary:
	if cell.x < 0 or cell.y < 0 or cell.x >= map_width or cell.y >= map_height:
		return {}
	var idx: int = cell.y * map_width + cell.x
	if idx < 0 or idx >= object_grid.size():
		return {}
	var oi: int = int(object_grid[idx])
	if oi <= 0 or oi > _object_defs.size():
		return {}
	return _object_defs[oi - 1]

func get_object_mult_at_cell(cell: Vector2i, key: String, default_value: float = 1.0) -> float:
	var def: Dictionary = get_object_def_at_cell(cell)
	if def.is_empty():
		return default_value
	var v: Variant = def.get(key, null)
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v)
	return default_value

func get_object_mult_at_world(pos: Vector2, key: String, default_value: float = 1.0) -> float:
	return get_object_mult_at_cell(world_to_grid(pos), key, default_value)

func is_cover_at_cell(cell: Vector2i) -> bool:
	return bool(get_object_def_at_cell(cell).get("cover", false))

func is_cover_at_world(pos: Vector2) -> bool:
	return is_cover_at_cell(world_to_grid(pos))

func get_object_move_mult_at_world(pos: Vector2) -> float:
	return get_object_mult_at_world(pos, "move_mult", 1.0)

func get_cover_mult_world(pos: Vector2) -> float:
	return get_object_mult_at_world(pos, "detect_mult", 1.0)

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

func get_chunk_count() -> Vector2i:
	return Vector2i(
		int(ceil(float(map_width) / float(CHUNK_CELLS))),
		int(ceil(float(map_height) / float(CHUNK_CELLS)))
	)

func get_cached_chunk_count() -> int:
	return _chunks.size()

func get_chunk_stats() -> Dictionary:
	return {
		"chunk_cells": CHUNK_CELLS,
		"chunk_px": CHUNK_CELLS * maxi(1, int(tile_size)),
		"cache_limit": chunk_cache_limit,
		"cached": _chunks.size(),
		"built": _chunk_build_count,
		"evicted": _chunk_evict_count,
		"visible": _last_visible_chunks,
	}

func _invalidate_chunks() -> void:
	_chunks.clear()
	_chunk_order.clear()
	_chunk_build_count = 0
	_chunk_evict_count = 0
	_surface_cache_ready = false
	_surf_keys = PackedStringArray()
	_surf_imgs.clear()
	_tile_pairs.clear()
	_rock_pair.clear()
	_last_visible_chunks = Rect2i(-99999, -99999, 0, 0)

func _prepare_surface_cache() -> void:
	if _surface_cache_ready:
		return
	_surface_cache_ready = true
	_tile_pairs.clear()
	_rock_pair = [_tex_as_image(ROCK_TEX_V1), _tex_as_image(ROCK_TEX_V2)]
	for biome_k: Variant in BIOME_TEX_V1.keys():
		var b1: Image = _tex_as_image(BIOME_TEX_V1[biome_k])
		var b2: Image = _tex_as_image(BIOME_TEX_V2[biome_k])
		_tile_pairs[str(biome_k)] = [b1, b2]
	# р8: вода (1 вариант на текстуру — v1/v2 не чередуем).
	_tile_pairs["water"] = [_tex_as_image(WATER_TEX), _tex_as_image(WATER_TEX)]
	_tile_pairs["water_shallow"] = [_tex_as_image(WATER_SHALLOW_TEX), _tex_as_image(WATER_SHALLOW_TEX)]
	var cell_count: int = map_width * map_height
	_surf_keys = PackedStringArray()
	_surf_keys.resize(cell_count)
	_surf_imgs = []
	_surf_imgs.resize(cell_count)
	for y in range(map_height):
		for x in range(map_width):
			var ci: int = y * map_width + x
			var is_wall: bool = y < grid.size() and x < (grid[y] as Array).size() and int(grid[y][x]) == 1
			# р12: вода (в т.ч. клетки рамки карты) рисуется поверх стены — река уходит за край.
			if water_cells.has(ci):
				_surf_keys[ci] = "water:1"
				_surf_imgs[ci] = _tile_pairs.get("water", [])[0] as Image
			elif is_wall:
				var rv: int = _surface_variant(x, y, "rock_cliff")
				var rimg: Image = _rock_pair[rv - 1] as Image
				if rimg != null:
					_surf_keys[ci] = "rock:%d" % rv
					_surf_imgs[ci] = rimg
				else:
					_surf_keys[ci] = "flat_rock"
					_surf_imgs[ci] = null
			else:
				var biome: String = "meadow"
				if y < biome_grid.size() and x < (biome_grid[y] as Array).size():
					biome = str(biome_grid[y][x])
				# р8: приоритет поверхности — old_road (дороги/броды) > вода > мелководье > биом.
				if biome != "old_road":
					if water_cells.has(ci):
						biome = "water"
					elif shallow_cells.has(ci):
						biome = "water_shallow"
				var bv: int = _surface_variant(x, y, biome)
				var pair: Array = _tile_pairs.get(biome, [])
				var src_img: Image = (pair[bv - 1] as Image) if pair.size() >= 2 else null
				if src_img != null:
					_surf_keys[ci] = "%s:%d" % [biome, bv]
					_surf_imgs[ci] = src_img
				else:
					_surf_keys[ci] = "flat:%s" % biome
					_surf_imgs[ci] = null

func _build_chunk_texture(cc: Vector2i) -> ImageTexture:
	var total: Vector2i = get_chunk_count()
	if cc.x < 0 or cc.y < 0 or cc.x >= total.x or cc.y >= total.y:
		return null
	_prepare_surface_cache()
	var ts: int = maxi(1, tile_size)
	var fade: int = _tile_blend_fade(ts)
	var x0: int = cc.x * CHUNK_CELLS
	var y0: int = cc.y * CHUNK_CELLS
	var x1: int = mini(map_width, x0 + CHUNK_CELLS)
	var y1: int = mini(map_height, y0 + CHUNK_CELLS)
	var cw: int = (x1 - x0) * ts
	var ch: int = (y1 - y0) * ts
	if cw <= 0 or ch <= 0:
		return null
	var img := Image.create_empty(cw, ch, false, Image.FORMAT_RGBA8)
	# 1) Базовая укладка тайлов чанка.
	for y in range(y0, y1):
		var gy: int = y * ts
		var ly: int = (y - y0) * ts
		for x in range(x0, x1):
			var gx: int = x * ts
			var lx: int = (x - x0) * ts
			var ci: int = y * map_width + x
			var src_img: Image = _surf_imgs[ci] as Image
			if src_img != null:
				var tw: int = src_img.get_width()
				var th: int = src_img.get_height()
				img.blit_rect(src_img, Rect2i(gx % tw, gy % th, ts, ts), Vector2i(lx, ly))
			else:
				var key: String = _surf_keys[ci]
				if key == "flat_rock":
					img.fill_rect(Rect2i(lx, ly, ts, ts), WALL_COLOR)
					img.fill_rect(Rect2i(lx, ly, ts, 4), WALL_TOP_COLOR)
				else:
					var biome_key: String = key.substr(5) if key.begins_with("flat:") else "meadow"
					var col_pair: Array = BIOME_COLORS.get(biome_key, BIOME_COLORS["meadow"])
					var c: Color = col_pair[0] if ((x + y) % 2 == 0) else col_pair[1]
					img.fill_rect(Rect2i(lx, ly, ts, ts), c)
	# 2) Альфа-смешивание с соседями (в том числе из соседних чанков — швы бесшовны).
	if fade > 0:
		for y in range(y0, y1):
			for x in range(x0, x1):
				var ci := y * map_width + x
				if _surf_imgs[ci] == null:
					continue
				var left := maxi(0, x - 1) - x
				var right := mini(map_width - 1, x + 1) - x
				var world := Vector2i(x, y) * ts
				var dst := Vector2i(x - x0, y - y0) * ts
				if _surf_keys[ci + left] != _surf_keys[ci]:
					_blend_surface(img, ci + left, SURFACE_EDGE_LEFT, world, dst, ts, fade)
				if _surf_keys[ci + right] != _surf_keys[ci]:
					_blend_surface(img, ci + right, SURFACE_EDGE_RIGHT, world, dst, ts, fade)
				for side in range(2):
					var ny := y - 1 if side == 0 else y + 1
					if ny < 0 or ny >= map_height:
						continue
					var ni := ny * map_width + x
					# Если строки одинаковы, горизонтальная смесь уже готова.
					# Иначе нужны все три слоя, даже если один совпадает с центром.
					if _surf_keys[ni] == _surf_keys[ci] and _surf_keys[ni + left] == _surf_keys[ci + left] and _surf_keys[ni + right] == _surf_keys[ci + right]:
						continue
					var edge := SURFACE_EDGE_TOP if side == 0 else SURFACE_EDGE_BOTTOM
					_blend_surface(img, ni, edge, world, dst, ts, fade)
					_blend_surface(img, ni + left, 4 + side * 2, world, dst, ts, fade)
					_blend_surface(img, ni + right, 5 + side * 2, world, dst, ts, fade)
	# 3) Биомные объекты: запекаем спрайты 64×64 (якорь bottom-center клетки),
	# включая объекты соседних клеток, чьи спрайты заходят на границу чанка.
	_overlay_biome_objects(img, x0, y0, x1, y1, ts)
	_overlay_hutors(img, x0, y0, x1, y1, ts)
	return ImageTexture.create_from_image(img)

func _overlay_hutors(img: Image, x0: int, y0: int, x1: int, y1: int, ts: int) -> void:
	if decoration_hutors.is_empty():
		return
	if _hutor_images.is_empty():
		for p: String in HUTOR_PATHS:
			if ResourceLoader.exists(p):
				var tex: Resource = load(p)
				_hutor_images.append((tex as Texture2D).get_image() if tex is Texture2D else null)
			else:
				_hutor_images.append(null)
	var cw: int = img.get_width()
	var ch: int = img.get_height()
	if cw <= 0 or ch <= 0:
		return
	var size_px: int = ts * 2
	for h: Variant in decoration_hutors:
		var hd: Dictionary = h
		var c: Vector2i = hd.get("cell", Vector2i(-1, -1))
		if c.x < x0 - 2 or c.y < y0 - 2 or c.x >= x1 + 2 or c.y >= y1 + 2:
			continue
		var src: Image = _hutor_images[int(hd.get("kind", 0)) % 3] as Image
		if src == null:
			continue
		var scaled: Image = src.duplicate()
		scaled.resize(size_px, size_px, Image.INTERPOLATE_BILINEAR)
		var dst_x: int = (c.x - x0) * ts + ts / 2 - size_px / 2
		var dst_y: int = (c.y - y0) * ts + ts - size_px
		var sx0: int = maxi(0, -dst_x)
		var sy0: int = maxi(0, -dst_y)
		var sx1: int = mini(size_px, cw - dst_x)
		var sy1: int = mini(size_px, ch - dst_y)
		if sx1 <= sx0 or sy1 <= sy0:
			continue
		img.blend_rect(scaled, Rect2i(sx0, sy0, sx1 - sx0, sy1 - sy0), Vector2i(dst_x + sx0, dst_y + sy0))

func _overlay_biome_objects(img: Image, x0: int, y0: int, x1: int, y1: int, ts: int) -> void:
	_overlay_object_layer(img, x0, y0, x1, y1, ts, object_grid)
	_overlay_object_layer(img, x0, y0, x1, y1, ts, small_grid)
	_overlay_object_layer(img, x0, y0, x1, y1, ts, decal_grid)

func _overlay_object_layer(img: Image, x0: int, y0: int, x1: int, y1: int, ts: int, layer: PackedByteArray) -> void:
	if layer.size() != map_width * map_height or _object_defs.is_empty():
		return
	_ensure_object_images()
	if _object_images.is_empty():
		return
	var cw: int = img.get_width()
	var ch: int = img.get_height()
	if cw <= 0 or ch <= 0:
		return
	# margin по максимальному размеру спрайта (деревья 96×128/112×144 шире 64 px).
	var max_px: float = 64.0
	for img_v: Variant in _object_images.values():
		var ii: Image = img_v as Image
		if ii != null:
			max_px = maxf(max_px, float(maxi(ii.get_width(), ii.get_height())))
	var margin_cells: int = maxi(1, int(ceil(max_px / float(maxi(1, ts)))) + 1)
	var gx0: int = maxi(0, x0 - margin_cells)
	var gy0: int = maxi(0, y0 - margin_cells)
	var gx1: int = mini(map_width, x1 + margin_cells)
	var gy1: int = mini(map_height, y1 + margin_cells)
	for y in range(gy0, gy1):
		var base: int = y * map_width
		for x in range(gx0, gx1):
			var oi: int = int(layer[base + x])
			if oi <= 0:
				continue
			var src: Image = _object_images.get(oi, null) as Image
			if src == null:
				continue
			var sw: int = src.get_width()
			var sh: int = src.get_height()
			var dst_x: int = (x - x0) * ts + ts / 2 - sw / 2
			var dst_y: int = (y - y0) * ts + ts - sh
			var sx0: int = maxi(0, -dst_x)
			var sy0: int = maxi(0, -dst_y)
			var sx1: int = mini(sw, cw - dst_x)
			var sy1: int = mini(sh, ch - dst_y)
			if sx1 <= sx0 or sy1 <= sy0:
				continue
			img.blend_rect(src, Rect2i(sx0, sy0, sx1 - sx0, sy1 - sy0), Vector2i(dst_x + sx0, dst_y + sy0))

func _blend_surface(img: Image, index: int, mask: int, world: Vector2i, dst: Vector2i, ts: int, fade: int) -> void:
	var source: Image = _surf_imgs[index]
	if source == null:
		return
	var masks := _masked_edges_for(_surf_keys[index], source, ts, fade)
	var origin := Vector2i(world.x % source.get_width(), world.y % source.get_height())
	img.blend_rect(masks[mask], Rect2i(origin, Vector2i(ts, ts)), dst)

func _evict_chunks_if_needed(visible_rect: Rect2i = Rect2i()) -> void:
	while _chunks.size() > chunk_cache_limit and not _chunk_order.is_empty():
		var dropped: bool = false
		for i in range(_chunk_order.size()):
			var c: Vector2i = _chunk_order[i]
			if visible_rect.size.x > 0 and visible_rect.size.y > 0 and visible_rect.has_point(c):
				continue
			_chunk_order.remove_at(i)
			_chunks.erase(c)
			_chunk_evict_count += 1
			dropped = true
			break
		if not dropped:
			break

func _ensure_chunk_texture(cc: Vector2i, visible_rect: Rect2i = Rect2i()) -> ImageTexture:
	if _chunks.has(cc):
		return _chunks[cc] as ImageTexture
	var tex: ImageTexture = _build_chunk_texture(cc)
	if tex == null:
		return null
	_chunks[cc] = tex
	_chunk_order.append(cc)
	_chunk_build_count += 1
	_evict_chunks_if_needed(visible_rect)
	return tex

func _visible_world_rect() -> Rect2:
	if not is_inside_tree():
		return Rect2(0.0, 0.0, float(map_width * maxi(1, tile_size)), float(map_height * maxi(1, tile_size)))
	var vp: Viewport = get_viewport()
	if vp == null:
		return Rect2(0.0, 0.0, float(map_width * maxi(1, tile_size)), float(map_height * maxi(1, tile_size)))
	var xf: Transform2D = get_global_transform_with_canvas()
	return xf.affine_inverse() * Rect2(Vector2.ZERO, vp.get_visible_rect().size)

func _visible_chunk_rect() -> Rect2i:
	var total: Vector2i = get_chunk_count()
	if total.x <= 0 or total.y <= 0:
		return Rect2i(0, 0, 0, 0)
	var ts: int = maxi(1, tile_size)
	var map_w: float = float(map_width * ts)
	var map_h: float = float(map_height * ts)
	var vis: Rect2 = _visible_world_rect()
	if vis.end.x <= 0.0 or vis.end.y <= 0.0 or vis.position.x >= map_w or vis.position.y >= map_h:
		return Rect2i(0, 0, 0, 0)
	var cs: float = float(CHUNK_CELLS * ts)
	var cx0: int = clampi(int(floor(vis.position.x / cs)), 0, total.x - 1)
	var cy0: int = clampi(int(floor(vis.position.y / cs)), 0, total.y - 1)
	var cx1: int = clampi(int(floor((minf(vis.end.x, map_w) - 0.001) / cs)), 0, total.x - 1)
	var cy1: int = clampi(int(floor((minf(vis.end.y, map_h) - 0.001) / cs)), 0, total.y - 1)
	return Rect2i(cx0, cy0, cx1 - cx0 + 1, cy1 - cy0 + 1)

func _process(_delta: float) -> void:
	if RunMetrics.data_only:
		return
	# При движении камеры перерисовываем карту только при смене набора видимых чанков.
	var vr: Rect2i = _visible_chunk_rect()
	if vr != _last_visible_chunks:
		_last_visible_chunks = vr
		queue_redraw()

func _draw() -> void:
	if RunMetrics.data_only:
		return
	# Карта статична: рисуем только видимые чанки из LRU-кэша (ленивая сборка 512×512).
	var vis_rc: Rect2i = _visible_chunk_rect()
	_last_visible_chunks = vis_rc
	var ts: int = maxi(1, tile_size)
	for cy in range(vis_rc.position.y, vis_rc.position.y + vis_rc.size.y):
		for cx in range(vis_rc.position.x, vis_rc.position.x + vis_rc.size.x):
			var cc := Vector2i(cx, cy)
			var tex: ImageTexture = _ensure_chunk_texture(cc, vis_rc)
			if tex != null:
				draw_texture(tex, Vector2(cx * CHUNK_CELLS * ts, cy * CHUNK_CELLS * ts))
	# В debug-режиме поверх текстуры рисуем всю сетку (196 линий, перерисовка только при переключении).
	if debug_draw:
		for x in range(0, map_width + 1):
			var px := float(x * tile_size)
			draw_line(Vector2(px, 0.0), Vector2(px, float(map_height * tile_size)), GRID_LINE_COLOR, 1.0)
		for y in range(0, map_height + 1):
			var py := float(y * tile_size)
			draw_line(Vector2(0.0, py), Vector2(float(map_width * tile_size), py), GRID_LINE_COLOR, 1.0)
		if route_world.size() >= 2:
			draw_polyline(route_world, Color(0.95, 0.82, 0.35, 0.75), 3.0)
		for rc: Vector2i in river_cells:
			var rcp := grid_to_world(rc) + Vector2(tile_size / 2.0, tile_size / 2.0)
			draw_circle(rcp, tile_size * 0.42, Color(0.2, 0.55, 0.95, 0.28))
		for fc: Vector2i in ford_cells:
			var fcp := grid_to_world(fc) + Vector2(tile_size / 2.0, tile_size / 2.0)
			draw_circle(fcp, tile_size * 0.5, Color(0.95, 0.8, 0.3, 0.65))
		for site: Variant in reserved_sites:
			var sd: Dictionary = site
			var sc: Vector2i = sd.get("cell", Vector2i.ZERO)
			var sr: float = float(int(sd.get("radius", 0)) + 1) * float(tile_size)
			var center := grid_to_world(sc) + Vector2(tile_size / 2.0, tile_size / 2.0)
			draw_arc(center, sr, 0.0, TAU, 24, Color(0.45, 0.85, 1.0, 0.55), 1.5)
	if weight_debug and weight_grid.size() == 4:
		# §9: отладочный слой весов биомов (цвет доминирующего биома) / стоимости дорожного A*.
		var vc0: int = maxi(0, vis_rc.position.x * CHUNK_CELLS)
		var vc1: int = mini(map_width, (vis_rc.position.x + vis_rc.size.x) * CHUNK_CELLS)
		var vr0: int = maxi(0, vis_rc.position.y * CHUNK_CELLS)
		var vr1: int = mini(map_height, (vis_rc.position.y + vis_rc.size.y) * CHUNK_CELLS)
		for wy in range(vr0, vr1):
			for wx in range(vc0, vc1):
				var wcell := Vector2i(wx, wy)
				var wcol: Color = weight_debug_cost_color(wcell) if weight_debug_cost else weight_debug_color(wcell)
				draw_rect(Rect2(Vector2(wx * ts, wy * ts), Vector2(ts, ts)), wcol)
	# Start / Finish markers
	_draw_marker(start_cell, START_COLOR, "СТАРТ")
	_draw_marker(finish_cell, FINISH_COLOR, "ФИНИШ")

func _draw_marker(cell: Vector2i, color: Color, label: String) -> void:
	var center := grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	draw_circle(center, tile_size * 0.8, Color(color.r, color.g, color.b, 0.25))
	draw_arc(center, tile_size * 0.8, 0, TAU, 24, color, 2.0)
	draw_circle(center, tile_size * 0.25, color)
	# Label via draw_string requires a font; skip in minimal prototype (HUD shows coords).
