extends RefCounted
## В памяти логово определяется номером в регионе. Координаты нужны для карты и старых сохранений.
const PERIOD := 30.0
const RULES = preload("res://data/balance/world_balance.tres")
const CAMP_NAMES := {
	"rat_nest":"Гнездо крыс",
	"bandit_camp":"Лагерь лучников",
	"brute_den":"Логово громилы",
	"rot_hollow":"Гнилая лощина",
	"bog_hollow":"Топяная низина",
	"ogre_cave":"Пещера огров",
	"rot_grove":"Гнилая роща",
	"troll_ravine":"Ущелье троллей",
}
const BUILDINGS := {"tower":"дозор", "house":"жилой двор", "barn":"амбар"}

class VillageData:
	var id: int
	var name: String
	var pos: Vector2
	var base: int
	var families: int
	var elder := true
	var grain: int
	var buildings: Array = []
	var project := ""
	var work := 0
	var damage := 0
	var cooldown := 0
	var hunger := 0
	var recovery := 0.0
	var cycles := 0
	var training := 0

	func capacity() -> int:
		return 16 if "barn" in buildings else 12

	func homes() -> int:
		return base + (2 if "house" in buildings else 0)

	func snapshot() -> Dictionary:
		return {"id":id, "name":name, "pos":pos, "base":base, "families":families,
			"elder":elder, "grain":grain, "buildings":buildings.duplicate(), "project":project,
			"work":work, "damage":damage, "cooldown":cooldown, "hunger":hunger,
			"recovery":recovery, "cycles":cycles, "training":training}

class LairData:
	var id: int
	var pos: Vector2
	var kind: String
	var alive := true
	var treasure := 0
	var training := 0

	func _init(number: int, position: Vector2, type: String) -> void:
		id = number
		pos = position
		kind = type

	func snapshot() -> Dictionary:
		return {"id":id, "kind":kind, "alive":alive, "treasure":treasure, "training":training}

class Region:
	var villages: Dictionary[int, VillageData] = {}
	var lairs: Dictionary[int, LairData] = {}
	var news: Array = []
	# События текущего хода не входят в контрольную точку.
	var events: Array[Dictionary] = []

	func record(turn: int, kind: String, text: String, subject := 0) -> void:
		events.append({"turn":turn,"kind":kind,"subject":subject,"text":text})
		if text.is_empty():
			return
		news.push_front("Ход %d · %s" % [turn, text])
		news.resize(mini(6, news.size()))

	func bandits() -> LairData:
		for camp in lairs.values():
			if camp.kind == "bandit_camp" and camp.alive:
				return camp
		return null

	func dangerous() -> bool:
		if bandits() == null:
			return false
		for v in villages.values():
			if v.recovery <= 0 and "tower" in v.buildings:
				return false
		return true

	func snapshot() -> Dictionary:
		var data := {"villages":{}, "lairs":{}, "news":news.duplicate()}
		for v in villages.values():
			data.villages[v.id] = v.snapshot()
		for camp in lairs.values():
			data.lairs[camp.pos] = camp.snapshot()
		return data

var turn := 0
var elapsed := 0.0
var regions: Dictionary[int, Region] = {}
var trips: Array = []

func snapshot() -> Dictionary:
	var data := {"turn":turn,"elapsed":elapsed,"regions":{},"trips":trips.duplicate(true)}
	for id in regions:
		data.regions[id] = regions[id].snapshot()
	return data

# Загружаем только поля модели из проверенного снимка. В версии 3 номер логова мог отсутствовать.
func load_snapshot(data: Dictionary) -> void:
	turn = data.turn
	elapsed = data.elapsed
	trips = data.trips.duplicate(true)
	regions.clear()
	for id in data.regions:
		var saved: Dictionary = data.regions[id]
		var region := Region.new()
		regions[id] = region
		region.news = saved.news.duplicate()
		for farm in saved.villages.values():
			var v := VillageData.new()
			for key in v.snapshot():
				if farm.has(key):
					v.set(key, farm[key])
			v.buildings = farm.buildings.duplicate()
			region.villages[v.id] = v
		for pos in saved.lairs:
			var old: Dictionary = saved.lairs[pos]
			var camp := LairData.new(old.get("id",region.lairs.size()+1),pos,old.kind)
			camp.alive = old.alive
			camp.treasure = old.treasure
			camp.training = old.get("training",0)
			region.lairs[camp.id] = camp

func fork():
	var copy = get_script().new()
	copy.load_snapshot(snapshot())
	return copy

static func roll(seed_value: int, turn: int, tag: String) -> int:
	return ("%d/%d/%s" % [seed_value, turn, tag]).hash() % 100
