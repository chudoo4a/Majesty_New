extends RefCounted
## Одинаковая расстановка в атласе и бою. Генератор не добавляет узлы в дерево.
const Terrain = preload("res://scripts/map_generator.gd")
const Layout = preload("res://scripts/world/village_layout.gd")
const State = preload("res://scripts/world/world_state.gd")
const Profile = preload("res://scripts/map_profile.gd")
const Goal = preload("res://scripts/campaign_definition.gd").Goal

## Этап C (Монстры): типы логов с t-окнами вдоль маршрута (≈ pressure_min/50)
## и весами для взвешенной ротации; базовые 3 типа доступны на всём маршруте.
const LAIR_DEFS := [
	{"type": "rat_nest", "biomes": ["meadow", "old_road"], "t_min": 0.0, "t_max": 1.0, "weight": 2.0},
	{"type": "bandit_camp", "biomes": ["dark_forest", "old_road"], "t_min": 0.0, "t_max": 1.0, "weight": 2.0},
	{"type": "brute_den", "biomes": ["rocky_ridge"], "t_min": 0.0, "t_max": 1.0, "weight": 1.5},
	{"type": "rot_hollow", "biomes": ["dark_forest"], "t_min": 0.20, "t_max": 0.45, "weight": 2.0},
	{"type": "bog_hollow", "biomes": ["bog"], "t_min": 0.25, "t_max": 0.55, "weight": 2.0},
	{"type": "ogre_cave", "biomes": ["rocky_ridge"], "t_min": 0.35, "t_max": 0.70, "weight": 2.0},
	{"type": "rot_grove", "biomes": ["dark_forest"], "t_min": 0.55, "t_max": 0.88, "weight": 2.0},
	{"type": "troll_ravine", "biomes": ["meadow"], "t_min": 0.55, "t_max": 0.88, "weight": 2.0},
]
const BOSS_SPOTS := [
	{"t": 0.45, "type": 18, "biomes": ["dark_forest", "old_road"]},
	{"t": 0.62, "type": 22, "biomes": ["dark_forest", "rocky_ridge"]},
	{"t": 0.88, "type": 23, "biomes": ["bog", "old_road"]},
]

var map: Terrain
var tile_size: int
var title: String
var villages: Array[Dictionary] = []
var lairs: Array[State.LairData] = []
# Этап 8: боссы-POI (T7+, уникальные) на большой карте — {type, pos}; тактический
# спавн идёт из main._spawn_sites, в living-world не входят.
var bosses: Array[Dictionary] = []
var mini_pois: Array[Dictionary] = []
var skipped: Array[Dictionary] = []

func _init(terrain: Terrain, region_title := "") -> void:
	map = terrain
	tile_size = map.tile_size
	title = region_title

static func campaign(run) -> State:
	var state := State.new()
	for id in range(1, run.nodes.size()):
		var node: Dictionary = run.nodes[id]
		state.regions[id] = generate_region(node.map_seed, node.biome, run.goal(id) == Goal.CROSSING, node.title)
	return state

static func generate_region(map_seed: int, biome: String, crossing: bool, region_title: String) -> State.Region:
	var terrain := Terrain.new()
	terrain.map_seed = map_seed
	terrain.profile = Profile.new()
	terrain.profile.biome = biome
	terrain.profile.require_crossing = crossing
	terrain.generate_data()
	var plan = new(terrain, region_title)
	plan.generate(false)
	var region: State.Region = plan.initial_state()
	terrain.free()
	return region

func initial_state() -> State.Region:
	var region := State.Region.new()
	for site in villages:
		var v := State.VillageData.new()
		v.id = site.id
		v.name = site.name
		v.pos = site.pos
		v.base = site.peasants
		v.families = v.base
		v.grain = 12 if site.rich else (4 if v.base == 3 else 8)
		region.villages[v.id] = v
	for camp in lairs:
		region.lairs[camp.id] = camp
	return region

func generate(place_objects: bool = true) -> void:
	_spawn_villages()
	# Этап3 (3.2b): дорожная сеть по стоимости биомов между деревнями и к краям +
	# перестройка нити тракта (route_world/route_dist) ДО логов/POI — они идут вдоль неё.
	if map != null and map.has_method("build_weighted_roads") and not villages.is_empty():
		var road_anchors: Array = []
		for vv_r: Variant in villages:
			var vr: Dictionary = vv_r
			road_anchors.append(map.world_to_grid(vr.get("pos", Vector2.ZERO)))
		# р3 (B): брод — тоже якорь сети (связность переправ).
		if map.crossing.x >= 0 and not road_anchors.has(map.crossing):
			road_anchors.append(map.crossing)
		elif map.ford_cells.size() > 0 and not road_anchors.has(map.ford_cells[0]):
			# р11: если явный crossing не задан — якорем становится первый брод тракта,
			# чтобы сеть гарантированно пересекала реку там, где нужен мост.
			road_anchors.append(map.ford_cells[0])
		# 4б: 16–24 декор-хутора (якоря-ответвления) — после деревень, до сети дорог.
		var hutor_cells: Array = []
		if map.has_method("place_decoration_hutors"):
			map.place_decoration_hutors(16, 24, road_anchors)
			for hh: Variant in map.decoration_hutors:
				var hd: Dictionary = hh
				hutor_cells.append(hd.get("cell", Vector2i.ZERO))
		map.build_weighted_roads(road_anchors, 2, 1, hutor_cells)
	var count: int = mini(11, 5 + int(round((_world_scale() - 1.0) * 5.0)))
	# Этап 8 (320×240, sc≥4): инвариант 16–18 логов (кап 11 старой формулы на
	# малых картах не достигается — поведение ≤160×120 не меняется).
	if _world_scale() >= 4.0:
		count = clampi(int(round(float(map.map_width * map.map_height) / 3500.0)), 20, 22)
	# Этап C: взвешенная ротация типов логов по t-окнам и биомам. Для каждой
	# позиции пробуем все подходящие типы (их биом-фильтр — в _find_poi_spot),
	# затем взвешенно выбираем один с штрафом за уже поставленные.
	var used_counts: Dictionary = {}
	for i in range(count):
		var t: float = 0.20 + 0.68 * (float(i) / float(maxi(1, count - 1)))
		var eligible: Array = _eligible_lair_defs(t)
		var choices: Array = []
		for def: Dictionary in eligible:
			var cand_p: Vector2 = _find_poi_spot(t, i, def["biomes"])
			if cand_p != Vector2.ZERO:
				choices.append({"def": def, "pos": cand_p})
		var chosen_def: Dictionary = {}
		var p: Vector2 = Vector2.ZERO
		if not choices.is_empty():
			var pick_rng := RandomNumberGenerator.new()
			pick_rng.seed = map.map_seed * 131 + i * 7919 + int(t * 10000.0)
			var chosen: Dictionary = _weighted_lair_choice(choices, used_counts, pick_rng)
			chosen_def = chosen["def"]
			p = chosen["pos"]
		else:
			# Фолбэк: любой биом, как в прежней генерации.
			chosen_def = eligible[0]
			p = _find_poi_spot(t, i, [])
		if p != Vector2.ZERO:
			var camp := State.LairData.new(lairs.size()+1, _snap_world_pos(p), str(chosen_def["type"]))
			lairs.append(camp)
			used_counts[camp.kind] = int(used_counts.get(camp.kind, 0)) + 1
			map.reserve_site("lair:" + camp.kind, map.world_to_grid(camp.pos), 4)
	# Этап 8: 2–3 босса-POI (T7+) у тракта, дальше логов (400–700×sc px).
	# Уникальные POI: не в волнах и не в логовах (инвариант). Расстановка идёт
	# последней и на ≤160×120 (sc<4) не выполняется — старые карты не меняются.
	# Этап C: мягкая биом-привязка (предпочтительные биомы; при неудаче — любой).
	# Типы по возрастанию силы к порталу; enum EnemyType: 18=FALLEN_DRUID,
	# 22=CROWNED_SPIDER, 23=BOG_KRAKEN (статы каталога, без правок).
	if _world_scale() >= 4.0:
		for spot: Dictionary in BOSS_SPOTS:
			var biomes: Array = spot.get("biomes", [])
			# Горизонт 3/B: боссы T7+ — дальняя опциональная угроза (≥1600 от старта, route≥15).
			var bp: Vector2 = _find_poi_spot(float(spot["t"]), 500 + bosses.size(), biomes, 400.0, 700.0, 1600.0, 15)
			if bp == Vector2.ZERO and not biomes.is_empty():
				bp = _find_poi_spot(float(spot["t"]), 500 + bosses.size(), [], 400.0, 700.0, 1600.0, 15)
			if bp == Vector2.ZERO:
				continue
			bosses.append({"type": int(spot["type"]), "pos": bp})
			map.reserve_site("boss_poi", map.world_to_grid(bp), 5)
		# Мини-POI у тракта (3–4 шт., не считаются логовами): схрон/святилище/путевой камень.
		if _world_scale() >= 4.0:
			var mini_defs: Array = [
				{"t": 0.28, "kind": "cache"},
				{"t": 0.36, "kind": "well"},
				{"t": 0.47, "kind": "shrine"},
				{"t": 0.58, "kind": "mill"},
				{"t": 0.68, "kind": "waystone"},
				{"t": 0.79, "kind": "cache"},
				{"t": 0.87, "kind": "tavern"},
			]
			for md: Dictionary in mini_defs:
				var mp: Vector2 = _find_poi_spot(float(md["t"]), 700 + mini_pois.size(), [], 130.0, 260.0)
				if mp == Vector2.ZERO:
					continue
				mini_pois.append({"kind": str(md["kind"]), "pos": mp})
				map.reserve_site("mini_poi", map.world_to_grid(mp), 3)
	# Биомные объекты — после всех резерваций POI (визуальный слой этапа 1).
	if place_objects and map.has_method("place_biome_objects"):
		map.place_biome_objects()

func _eligible_lair_defs(t: float) -> Array:
	var out: Array = []
	for def: Dictionary in LAIR_DEFS:
		if t >= float(def.get("t_min", 0.0)) and t <= float(def.get("t_max", 1.0)):
			out.append(def)
	if out.is_empty():
		out.append(LAIR_DEFS[0])
	return out

func _weighted_lair_choice(choices: Array, used_counts: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var weights: Array = []
	var total: float = 0.0
	for ch: Dictionary in choices:
		var def: Dictionary = ch["def"]
		var base_w: float = float(def.get("weight", 1.0))
		var used: int = int(used_counts.get(str(def["type"]), 0))
		var w: float = base_w / (1.0 + float(used) * 0.75)
		weights.append(w)
		total += w
	if total <= 0.0:
		return choices[0]
	var roll: float = rng.randf() * total
	for ci in range(choices.size()):
		roll -= float(weights[ci])
		if roll <= 0.0:
			return choices[ci]
	return choices[choices.size() - 1]

func footprint_clear(pos: Vector2) -> bool:
	# Текстура логова — 88×88 (Rect2(-44,-56,88,88)): центр и соседние клетки
	# под спрайтом должны быть проходимыми, чтобы логово не «наезжало» на горы.
	if map == null:
		return true
	var c: Vector2i = map.world_to_grid(pos)
	for dy in range(-2, 2):
		for dx in range(-1, 2):
			if not map.is_walkable(Vector2i(c.x + dx, c.y + dy)):
				return false
	return true

func _find_poi_spot(t: float, index: int = 0, preferred_biomes: Array = [], off_min: float = 280.0, off_max: float = 520.0, min_start_dist: float = 0.0, min_route_cells: int = 8) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.map_seed + int(t * 1000) + index * 131
	var sc := _world_scale()
	var start_w: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size/2.0,tile_size/2.0)
	var finish_w: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(tile_size/2.0,tile_size/2.0)
	var route_pts: PackedVector2Array = map.get_route_world() if map != null and map.has_method("get_route_world") else PackedVector2Array()
	if route_pts.is_empty():
		route_pts = PackedVector2Array([start_w, finish_w])
	var lengths := _route_lengths(route_pts)
	var side: float = 1.0 if (index % 2 == 0) else -1.0
	for attempt in range(260):
		var tt: float = clampf(t + rng.randf_range(-0.06, 0.06), 0.08, 0.92)
		var sample: Array = _route_sample(tt, route_pts, lengths)
		var base: Vector2 = sample[0]
		var route_dir: Vector2 = sample[1]
		var perp: Vector2 = Vector2(-route_dir.y, route_dir.x)
		var off: Vector2
		if attempt < 180:
			if attempt > 0 and attempt % 45 == 0:
				side = -side
			# Вбок от тракта: логова стоят на флангах в своих биомах, а не на линии движения короля.
			off = perp * side * rng.randf_range(off_min * sc, off_max * sc) + route_dir * rng.randf_range(-140.0 * sc, 140.0 * sc)
		else:
			off = Vector2(rng.randf_range(-360.0 * sc, 360.0 * sc), rng.randf_range(-360.0 * sc, 360.0 * sc))
		# Ближайшая к стене свободная клетка граничит с непроходимой
		# на предыдущем кольце и всё равно не пройдёт footprint_clear.
		var cell := map.world_to_grid(base + off)
		if not map.is_walkable(cell):
			continue
		# р8: логова не на русле реки/мелководье (окрестность radius2 — ревью р10).
		if map.has_method("is_water_cell"):
			var l_water: bool = false
			for wy in range(cell.y - 2, cell.y + 3):
				for wx in range(cell.x - 2, cell.x + 3):
					if wx >= 0 and wy >= 0 and wx < map.map_width and wy < map.map_height:
						if map.is_water_cell(Vector2i(wx, wy)) or map.is_shallow_cell(Vector2i(wx, wy)):
							l_water = true
							break
				if l_water:
					break
			if l_water:
				continue
		if not preferred_biomes.is_empty() and not preferred_biomes.has(map.get_biome_at_cell(cell)):
			continue
		if map.get_route_distance_cell(cell) < min_route_cells or map.is_site_reserved(cell, 2):
			continue
		var pos := map.grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
		if not footprint_clear(pos):
			continue
		if pos.distance_to(start_w) < maxf(170.0 * sc, min_start_dist) or pos.distance_to(finish_w) < 170 * sc:
			continue
		# Не ставим логова слишком близко друг к другу и к деревням.
		var min_sep: float = (230.0 if attempt < 180 else 150.0) * sc
		var too_close: bool = false
		for l: Variant in lairs:
			if pos.distance_to(l.pos) < min_sep:
				too_close = true
				break
		if not too_close:
			for vv: Variant in villages:
				if pos.distance_to(vv.pos) < 200.0 * sc:
					too_close = true
					break
		if not too_close:
			for b: Dictionary in bosses:
				if pos.distance_to(b["pos"]) < min_sep:
					too_close = true
					break
		if too_close:
			continue
		return pos
	# Фолбэк для регионов в стороне от тракта (например, кряж): ищем клетку в нужном биоме,
	# достижимую от маршрута по сети дорог AStar.
	if not preferred_biomes.is_empty():
		var route_mid: Vector2 = map.sample_route(0.5)[0] if map.has_method("sample_route") else (start_w + finish_w) * 0.5
		for _try in range(320):
			var cell2 := Vector2i(rng.randi_range(5, map.map_width - 6), rng.randi_range(5, map.map_height - 6))
			if not map.is_walkable(cell2):
				continue
			if not preferred_biomes.has(map.get_biome_at_cell(cell2)):
				continue
			if map.has_method("get_route_distance_cell") and map.get_route_distance_cell(cell2) < min_route_cells:
				continue
			if map.has_method("is_site_reserved") and map.is_site_reserved(cell2, 3):
				continue
			var pos2: Vector2 = map.grid_to_world(cell2) + Vector2(tile_size / 2.0, tile_size / 2.0)
			if not footprint_clear(pos2):
				continue
			if pos2.distance_to(start_w) < maxf(170.0 * sc, min_start_dist) or pos2.distance_to(finish_w) < 170 * sc:
				continue
			var close2: bool = false
			for l2: Variant in lairs:
				if pos2.distance_to(l2.pos) < 200.0 * sc:
					close2 = true
					break
			if not close2:
				for vv2: Variant in villages:
					if pos2.distance_to(vv2.pos) < 180.0 * sc:
						close2 = true
						break
			if close2:
				continue
			if map.has_method("get_path_world") and not map.get_path_world(pos2, route_mid).is_empty():
				return pos2
	return Vector2.ZERO

func clear_pos_near(pos: Vector2, radius_cells: int = 10) -> Vector2:
	var base: Vector2i = map.world_to_grid(pos)
	var best := Vector2.ZERO
	var best_d: float = 1e18
	for dy in range(-radius_cells, radius_cells + 1):
		for dx in range(-radius_cells, radius_cells + 1):
			if absi(dx) + absi(dy) > radius_cells:
				continue
			var cell: Vector2i = base + Vector2i(dx, dy)
			if not map.is_walkable(cell):
				continue
			var p: Vector2 = map.grid_to_world(cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
			if not footprint_clear(p):
				continue
			var d: float = pos.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = p
	if best_d < 1e17:
		return best
	return _snap_world_pos(pos)

func _spawn_villages() -> void:
	# 4 деревни на 112×84: 2 луговых, 1 богатый придорожный хутор, 1 лесная заимка.
	var defs: Array = [
		{"type": "meadow", "rich": false, "peasants": 4, "t": 0.25},
		{"type": "meadow", "rich": false, "peasants": 4, "t": 0.44},
		{"type": "old_road", "rich": true, "peasants": 5, "t": 0.62},
		{"type": "dark_forest", "rich": false, "peasants": 3, "t": 0.80},
	]
	# P0: на большой карте (160×120+) добавляем пятую деревню в топь.
	if _world_scale() >= 2.0:
		defs.append({"type": "bog", "rich": false, "peasants": 3, "t": 0.70})
	# Этап 8 (320×240, sc≥4): 7 деревень с растянутыми t-окнами вдоль дважды
	# более длинного маршрута и кряжем посреди; на ≤160×120 остаются прежние 5.
	# Разнос по бокам (side_base по индексу) и min_sep 260*sc держат пары с
	# близкими t на противоположных сторонах тракта.
	if _world_scale() >= 4.0:
		defs = [
			{"type": "meadow", "rich": false, "peasants": 4, "t": 0.12},
			{"type": "meadow", "rich": false, "peasants": 4, "t": 0.24},
			{"type": "old_road", "rich": true, "peasants": 5, "t": 0.37},
			{"type": "rocky_ridge", "rich": false, "peasants": 3, "t": 0.49},
			{"type": "bog", "rich": false, "peasants": 3, "t": 0.60},
			{"type": "dark_forest", "rich": false, "peasants": 3, "t": 0.71},
			{"type": "meadow", "rich": false, "peasants": 4, "t": 0.81},
			{"type": "old_road", "rich": true, "peasants": 5, "t": 0.90},
		]
	for i in range(defs.size()):
		var d: Dictionary = defs[i]
		var placed: bool = _try_place_village(i, str(d["type"]), bool(d["rich"]), int(d["peasants"]), float(d["t"]))
		if not placed and str(d["type"]) != "meadow":
			# Если нужного биома рядом с маршрутом нет — пробуем обычный луговой хутор.
			placed = _try_place_village(i, "meadow", false, int(d["peasants"]), float(d["t"]))
		if not placed:
			# 8 деревень на 320×240: добираем место альтернативной RNG-последовательностью
			# (id/имя остаются за index, seed/сторона меняются), чтобы не терять деревню из-за тесноты.
			var retry_ts: Array = [float(d["t"]), 0.66, 0.58, 0.73, 0.92, 0.44, 0.36, 0.30, 0.52, 0.84, 0.22]
			var retry_types: Array = ["meadow", "old_road"]
			var retry_n: int = 0
			for rt: float in retry_ts:
				for rtype: String in retry_types:
					retry_n += 1
					if _try_place_village(i, rtype, false, int(d["peasants"]), rt, i + 100 + retry_n * 37):
						placed = true
						break
				if placed:
					break
		if not placed:
			skipped.append({"index":i,"type":d.type})

# Длина маршрута не меняется между попытками разместить один объект.
func _route_lengths(pts: PackedVector2Array) -> PackedFloat64Array:
	var lengths := PackedFloat64Array([0.0])
	for i in range(1, pts.size()):
		lengths.append(lengths[i-1] + pts[i-1].distance_to(pts[i]))
	return lengths

func _route_sample(t: float, pts: PackedVector2Array, lengths: PackedFloat64Array) -> Array:
	if lengths[-1] <= 0.001:
		return [pts[0], Vector2.RIGHT]
	var want := lengths[-1] * clampf(t, 0.0, 1.0)
	var i := maxi(1, lengths.bsearch(want))
	var seg := pts[i-1].distance_to(pts[i])
	var frac := (want - lengths[i-1]) / maxf(seg, 0.001)
	return [pts[i-1].lerp(pts[i], frac), (pts[i] - pts[i-1]).normalized()]

func _try_place_village(index: int, vtype: String, rich: bool, peasants: int, t_base: float, rng_index: int = -1) -> bool:
	if map == null:
		return false
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var rng_i: int = rng_index if rng_index >= 0 else index
	rng.seed = int(map.map_seed) + 5555 + rng_i * 131
	var sc: float = _world_scale()
	var start_w: Vector2 = map.grid_to_world(map.start_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	var finish_w: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
	var route_pts: PackedVector2Array = map.get_route_world() if map.has_method("get_route_world") else PackedVector2Array()
	if route_pts.is_empty():
		route_pts = PackedVector2Array([start_w, finish_w])
	var lengths := _route_lengths(route_pts)
	var side_base: float = 1.0 if rng_i % 2 == 0 else -1.0
	for attempt in range(420):
		var t_window: float = 0.07 if attempt < 170 else (0.16 if attempt < 300 else 0.28)
		var t: float = clampf(t_base + rng.randf_range(-t_window, t_window), 0.05, 0.95)
		# Этап 8: боковой отраст от тракта масштабируется вместе с min_sep (sc/2.5),
		# иначе на 320×240 соседние деревни (разнос по бокам прежний) не проходят
		# separation 260*sc. На ≤160×120 множитель ровно 1.0 — без изменений.
		var lat_scale: float = maxf(1.0, sc / 2.5)
		var lat: float = rng.randf_range(9.0, 14.0 if attempt < 300 else 20.0) * float(tile_size) * lat_scale
		var side: float = side_base if attempt < 210 else (-side_base)
		var along: float = rng.randf_range(-2.5, 2.5) * float(tile_size)
		var sample: Array = _route_sample(t, route_pts, lengths)
		var base: Vector2 = sample[0]
		var dir: Vector2 = sample[1]
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var center_cell: Vector2i = map.world_to_grid(base + perp * side * lat + dir * along)
		# Не ставим вплотную к периметру стен.
		if center_cell.x < 7 or center_cell.y < 6 or center_cell.x > map.map_width - 8 or center_cell.y > map.map_height - 7:
			continue
		var center_world: Vector2 = map.grid_to_world(center_cell) + Vector2(tile_size / 2.0, tile_size / 2.0)
		if center_world.distance_to(start_w) < 240.0 * sc or center_world.distance_to(finish_w) < 110.0 * sc:
			continue
		if map.has_method("is_site_reserved") and map.is_site_reserved(center_cell, 2):
			continue
		var biome_here: String = map.get_biome_at_cell(center_cell)
		if vtype == "old_road":
			# Придорожный богатый хутор: подходит луг или старая дорога рядом с трактом.
			if biome_here != "meadow" and biome_here != "old_road":
				continue
		elif biome_here != vtype:
			continue
		# Поздние попытки (attempt >= 300) — мягче min_sep (180*sc), иначе тесные сиды теряют деревни.
		var sep_req: float = (260.0 if attempt < 300 else 180.0) * sc
		var too_close: bool = false
		for vv: Variant in villages:
			if center_world.distance_to(vv.pos) < sep_req:
				too_close = true
				break
		if too_close:
			continue
		if not Layout.fits(center_cell, map, vtype, rich):
			continue
		# р5: центр деревни — проходим и не вплотную к скалам/стенам (видимый переход к горам).
		if not map.is_walkable(center_cell):
			continue
		# р8: деревня не на русле реки и не на кольце мелководья (окрестность radius2 —
		# footprint заходит за центральную клетку; ревью р10).
		if map.has_method("is_water_cell"):
			var v_water: bool = false
			for wy in range(center_cell.y - 2, center_cell.y + 3):
				for wx in range(center_cell.x - 2, center_cell.x + 3):
					if wx >= 0 and wy >= 0 and wx < map.map_width and wy < map.map_height:
						if map.is_water_cell(Vector2i(wx, wy)) or map.is_shallow_cell(Vector2i(wx, wy)):
							v_water = true
							break
				if v_water:
					break
			if v_water:
				continue
		# Радиус отступа: 4 для кряжевых деревень (не на скалах), 3 для остальных;
		# строго — в первых 300 попытках, дальше без запрета (чтобы не терять деревни на тесных сидах).
		if attempt < 300:
			var wall_r: int = 4 if vtype == "rocky_ridge" else 3
			var wall_near: bool = false
			for wy in range(center_cell.y - wall_r, center_cell.y + wall_r + 1):
				for wx in range(center_cell.x - wall_r, center_cell.x + wall_r + 1):
					if wx >= 0 and wy >= 0 and wx < map.map_width and wy < map.map_height and int(map.grid[wy][wx]) == 1:
						wall_near = true
						break
				if wall_near:
					break
			if wall_near:
				continue
		villages.append({"id":index+1, "type":vtype, "rich":rich, "peasants":peasants,
			"name":_village_name_ru(index,vtype), "pos":center_world})
		map.reserve_site("village", center_cell, 6)
		return true
	return false

func _village_name_ru(index: int, vtype: String) -> String:
	if index == 0 and not title.is_empty():
		return "Поселение «%s»" % title
	var names: Array[String] = ["Зелёные Холмы", "Тихий Брод", "Старый Тракт", "Тёмная Чаща", "Светлый Лог", "Медвежий Угол"]
	var base: String = str(Layout.VILLAGE_TYPE_NAMES.get(vtype, "Деревня"))
	return "%s «%s»" % [base, names[index % names.size()]]

func _world_scale() -> float:
	if map == null:
		return 1.0
	return maxf(maxf(1.0, float(map.map_width) / 64.0), float(map.map_height) / 48.0)

func _snap_world_pos(world_pos: Vector2) -> Vector2:
	var cell: Vector2i = map.world_to_grid(world_pos)
	var tc: Vector2i = cell if map.is_walkable(cell) else map.find_nearest_walkable(cell)
	if tc == Vector2i(-1,-1):
		return world_pos
	return map.grid_to_world(tc) + Vector2(tile_size/2.0, tile_size/2.0)
