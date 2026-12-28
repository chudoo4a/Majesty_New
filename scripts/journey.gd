extends RefCounted
## Состояние похода между сценами. Сохранение фиксирует начало вылазки, не бой.

const SAVE_PATH := "user://journey_v1.save"
const BELL := "bell"
const FEAST := "feast"
const Definition = preload("res://scripts/campaign_definition.gd")
const Result = preload("res://scripts/mission_result.gd")
const Campaign = preload("res://scripts/campaign.gd")
const STORIES := {
	BELL: preload("res://data/campaigns/bell.tres"),
	FEAST: preload("res://data/campaigns/feast.tres"),
}
var story: Definition:
	get: return STORIES[arc]

const BIOMES := {
	"meadow": ["Луг", "Открытые поля, кабаны и амбары."],
	"rocky_ridge": ["Кряж", "Медленные подъёмы, золотые жилы и громилы."],
	"bog": ["Топь", "В трясине носилки почти вдвое медленнее. Держитесь тракта."],
	"dark_forest": ["Тёмный лес", "Под деревьями носилки замедляются. Остерегайтесь пауков."],
}

const Living = preload("res://scripts/living_world.gd")
const State = preload("res://scripts/world/world_state.gd")
const WorldSave = preload("res://scripts/world/world_save.gd")
const Generator = preload("res://scripts/world/world_generator.gd")
const Inventory = preload("res://scripts/inventory.gd")
var living: State

func ensure_world() -> void:
	if living == null:
		living = Generator.campaign(self)

var world_seed: int
var arc: String
var nodes: Array[Dictionary] = []
var river: String
var history: Array[Dictionary] = []
var active := -1
var leaders: Array[Dictionary] = []
var alarm := 0
var carry_gold := 0
var _rng: int

func _init(seed_value: int, story_id: String) -> void:
	world_seed = seed_value
	arc = story_id
	_generate()

func current() -> int:
	return 0 if history.is_empty() else int(history.back().id)

func choices() -> Array:
	if active >= 0:
		return []
	return nodes[current()].next

func select(id: int) -> bool:
	if not choices().has(id):
		return false
	active = id
	return true

func complete(result: Result) -> void:
	if active < 0 or not result.won:
		return
	if result.living != null:
		living = result.living.fork()
	var anger := result.anger()
	alarm = mini(100, alarm + anger)
	carry_gold = clampi(result.gold, 0, 8) if anger > 0 else 0
	history.append({"id":active, "anger":anger, "raids":result.raided_villages.size()})
	leaders = result.leaders.duplicate(true)
	active = -1

func gift() -> bool:
	return not history.is_empty() and int(history.back().anger) == 0

func ending() -> String:
	var text: String = story.peaceful if alarm == 0 else story.hostile
	if alarm >= 100:
		text += " На обратной дороге уже ждёт королевская стража."
	return text

func encounter(id: int) -> String:
	var previous: String = nodes[current()].title
	match int(nodes[id].stage):
		1:
			if nodes[id].biome == "meadow":
				return story.meadow_event
			return story.ridge_event
		2:
			if not gift():
				return "Гонец из места «%s» опередил двор. Разбойники ждут у переправы." % previous
			return "Плотник из места «%s» оставил провизию у переправы." % previous
		3:
			if not gift():
				return "С переправы пришла лодка с ранеными. В домах закрывают ставни."
			return story.gift_event
	for entry in history:
		if entry.anger > 0:
			return "У ворот вы узнаёте семьи из места «%s»." % nodes[entry.id].title
	return "По обе стороны дороги стоят те, кого двор пощадил в пути."

func goal(id: int) -> int:
	return story.goals[nodes[id].stage - 1]

func objective(id: int) -> String:
	match goal(id):
		Definition.Goal.CROSSING: return "Проведите короля через %s, затем к выходу." % ("брод" if nodes[id].biome == "bog" else "мост")
		Definition.Goal.RING: return "Донесите короля до звонницы и ударьте в колокол."
		Definition.Goal.HOLD: return "Удерживайте короля у печи %d с подряд." % story.hold_seconds
		Definition.Goal.PORTAL: return "Соберите куски ключа, активируйте портал и доведите короля к выходу."
		Definition.Goal.RITUAL: return "Соберите ключи, спасите пленных и проведите обряд."
	return "Донесите короля до выхода. Грабёж усилит погоню."

# Потоки прототипа tools/campaign/world.js. После каждого шага оставляем младшие 32 бита.
func _stream(tag: String) -> void:
	_rng = world_seed
	for byte in tag.to_ascii_buffer():
		_rng = ((_rng ^ byte) * 16777619) & 0xffffffff

func _roll() -> float:
	_rng = (_rng + 0x6d2b79f5) & 0xffffffff
	var z := ((_rng ^ (_rng >> 15)) * (_rng | 1)) & 0xffffffff
	z ^= (z + ((z ^ (z >> 7)) * (z | 61))) & 0xffffffff
	return float(z ^ (z >> 14)) / 4294967296.0

func _pick(values: Array) -> String:
	return values[floori(_roll() * values.size())]

func _generate() -> void:
	_stream("geography")
	var cuts := [0, 144, 352, 558, 765, 920]
	for i in range(1, 5):
		cuts[i] += floori(_roll() * 32 - 15.5)
	var splits := [174 + floori(_roll()*114), 174 + floori(_roll()*114), 174 + floori(_roll()*114)]
	var high := 0 if _roll() < 0.5 else 1
	river = _pick(["Сивая", "Рябина", "Талая", "Веретёнка"])
	var layers := [[0], [1,2], [3,4], [5,6], [7]]
	for stage in range(5):
		var split: int = splits[stage-1] if stage in [1,2,3] else 460
		for row in range(layers[stage].size()):
			var id: int = layers[stage][row]
			var upper := row == high
			var biome := "meadow"
			var title: String = story.origin
			match stage:
				1:
					biome = "rocky_ridge" if upper else "meadow"
					title = _pick(["Клык","Седой уступ"]) if upper else _pick(["Клеверное","Три стога"])
				2:
					biome = "dark_forest" if upper else "bog"
					title = "Лесной мост" if upper else "Камышовый брод"
				3:
					biome = "dark_forest" if upper else "meadow"
					title = _pick(["Волчий бор","Чёрный лес"]) if upper else _pick(["Жернова","Медовый луг"])
				4:
					biome = "dark_forest"
					title = story.destination
			var top := 0 if row == 0 else split
			var bottom := 460 if row == 1 or layers[stage].size() == 1 else split
			var area := Rect2(cuts[stage], top, cuts[stage+1]-cuts[stage], bottom-top)
			nodes.append({"id":id, "stage":stage, "area":area, "title":title, "biome":biome,
				"next":[]})
	for n in nodes:
		_stream("map/" + str(n.id))
		n.map_seed = 1 + floori(_roll() * 2147483646)
		for m in nodes:
			if m.stage != n.stage + 1:
				continue
			var a: Rect2 = n.area
			var b: Rect2 = m.area
			if minf(a.end.y,b.end.y) - maxf(a.position.y,b.position.y) >= 38:
				n.next.append(m.id)

const SAVE_VERSION := 3
const GENERATOR_VERSION := 1

func save(path: String = SAVE_PATH) -> bool:
	var data := {"version":SAVE_VERSION, "generator":GENERATOR_VERSION, "nodes":nodes,
		"river":river, "seed":world_seed, "arc":arc, "history":history,
		"active":active, "leaders":leaders, "gold":carry_gold}
	if living == null:
		data.version = 2
	else:
		data.living = living.snapshot()
	var temp := path + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(data)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	return ok and _read(temp) == data and DirAccess.rename_absolute(temp, path) == OK

func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = f.get_var(false)
	return data if data is Dictionary else {}

func restore(path: String = SAVE_PATH) -> bool:
	var data := _read(path)
	if data.get("version") not in [1,2,SAVE_VERSION] or not STORIES.has(data.get("arc")):
		return false
	if not data.get("seed") is int or data.seed < 1 or data.seed > 2147483647:
		return false
	# Старые сохранения содержат только сид. Проверяем в отдельном походе.
	var candidate = get_script().new(data.seed, data.arc)
	if not candidate._load_state(data):
		return false
	world_seed = candidate.world_seed
	arc = candidate.arc
	nodes = candidate.nodes
	river = candidate.river
	history = candidate.history
	leaders = candidate.leaders
	alarm = candidate.alarm
	carry_gold = candidate.carry_gold
	living = candidate.living
	active = candidate.active
	return true

func _load_state(data: Dictionary) -> bool:
	if data.version >= 2:
		if data.get("generator") != GENERATOR_VERSION or not data.get("river") is String:
			return false
		if not data.get("nodes") is Array or not _valid_graph(data.nodes):
			return false
		nodes.assign(data.nodes)
		river = data.river
	if data.version == SAVE_VERSION:
		if not WorldSave.valid(data.get("living"), nodes):
			return false
		living = State.new()
		living.load_snapshot(data.living)
	if not data.get("history") is Array or not data.get("leaders") is Array:
		return false
	if data.leaders.size() > Campaign.MAX_LEADERS or not data.get("active") is int:
		return false
	if not data.get("gold") is int or data.gold < 0 or data.gold > 8:
		return false
	for step in data.history:
		if not step is Dictionary or not step.get("id") is int or not choices().has(step.id):
			return false
		if not step.get("anger") is int or step.anger not in [0,15,35]:
			return false
		history.append(step)
		alarm = mini(100, alarm + step.anger)
	for snap in data.leaders:
		if not snap is Dictionary or not _valid_leader(snap):
			return false
		leaders.append(snap)
	carry_gold = data.gold
	return data.active == -1 or select(data.active)

func _valid_graph(graph: Array) -> bool:
	if graph.size() != nodes.size():
		return false
	var reached := {0:true}
	for i in range(graph.size()):
		var n: Variant = graph[i]
		if not n is Dictionary or not reached.has(i):
			return false
		if not n.get("id") is int or not n.get("stage") is int or n.id != i or n.stage != nodes[i].stage:
			return false
		if not n.get("title") is String or not BIOMES.has(n.get("biome")):
			return false
		if not n.get("map_seed") is int or n.map_seed <= 0 or n.map_seed > 2147483647:
			return false
		if not n.get("area") is Rect2 or not n.area.has_area() or not Rect2(0,0,920,460).encloses(n.area):
			return false
		if not n.get("next") is Array or n.next.size() > 2 or n.next.is_empty() != (i == 7):
			return false
		for id in n.next:
			if not id is int or id <= i or id >= nodes.size() or nodes[id].stage != n.stage + 1 or n.next.count(id) != 1:
				return false
			reached[id] = true
	return true

func _valid_leader(snap: Dictionary) -> bool:
	if not snap.get("name") is String or snap.name.is_empty() or snap.get("is_leader") != true:
		return false
	if not snap.get("type") is int or snap.type < 0 or snap.type > 5:
		return false
	if not snap.get("level") is int or snap.level < 1:
		return false
	for key in ["exp_points","exp_to_next","strength","agility","armor","base_max_hp","base_damage",
			"base_speed","attack_range","base_attack_range","personal_gold","stones","str_growth","agi_growth"]:
		if snap.has(key) and typeof(snap[key]) not in [TYPE_INT,TYPE_FLOAT]:
			return false
	for key in ["aptitude","action_history"]:
		if not snap.get(key,{}) is Dictionary:
			return false
		for value in snap.get(key,{}).values():
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT]:
				return false
	if snap.has("gear_slots") and not Inventory.valid_slots(snap.get("gear_slots")):
		return false
	for key in ["gear_weapon_tier","gear_armor_tier"]:
		if snap.has(key) and (not snap[key] is int or snap[key] < 0 or snap[key] > Inventory.TIER_MAX):
			return false
	return snap.get("talents",[]) is Array
