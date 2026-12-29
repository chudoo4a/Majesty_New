extends RefCounted
const BUILDINGS = preload("res://scripts/world/world_state.gd").BUILDINGS

static func _integer(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high

static func _valid_village(v: Variant, key: Variant) -> bool:
	# Этап 8: границы ослаблены обратно-совместимо под320×240 (6–7 деревень,
	# 16–18 логов); старые сейвы 160×120 проходят валидацию по-прежнему.
	if not v is Dictionary or not _integer(key,1,7) or not _integer(v.get("id"),key,key):
		return false
	if not v.get("pos") is Vector2 or not v.pos.is_finite() or not v.get("name") is String:
		return false
	if not v.get("buildings") is Array or not v.get("elder") is bool:
		return false
	for kind in v.buildings:
		if not BUILDINGS.has(kind) or v.buildings.count(kind) != 1:
			return false
	if not _integer(v.get("work"),0,2) or not v.get("project") is String:
		return false
	if v.work == 0 and v.project != "":
		return false
	if v.work > 0 and (not BUILDINGS.has(v.project) or v.project in v.buildings):
		return false
	if not v.get("recovery") is float or not is_finite(v.recovery) or v.recovery < 0 or v.recovery > 630:
		return false
	return _integer(v.get("training",0),0,3) and _integer(v.get("base"),3,5) and _integer(v.get("families"),0,(v.base + (2 if "house" in v.buildings else 0))) \
		and _integer(v.get("grain"),0,(16 if "barn" in v.buildings else 12)) and _integer(v.get("hunger"),0,2) \
		and _integer(v.get("damage"),0,2) and _integer(v.get("cooldown"),0,4) and _integer(v.get("cycles"),0,1000000)

static func valid(state: Variant, nodes: Array) -> bool:
	if not state is Dictionary or not _integer(state.get("turn"),0,2147483647):
		return false
	if not state.get("elapsed") is float or not is_finite(state.elapsed) or state.elapsed < 0 or state.elapsed >= preload("res://scripts/world/world_state.gd").PERIOD:
		return false
	if not state.get("regions") is Dictionary or state.regions.size() != nodes.size()-1:
		return false
	for id in range(1,nodes.size()):
		var r: Variant = state.regions.get(id)
		if not r is Dictionary or not r.get("villages") is Dictionary or not r.get("lairs") is Dictionary:
			return false
		if not r.get("news") is Array or r.news.size() > 6 or r.lairs.size() > 24:
			return false
		for item in r.news:
			if not item is String:
				return false
		for key in r.villages:
			if not _valid_village(r.villages[key],key):
				return false
		var ids := {}
		for pos in r.lairs:
			var camp: Variant = r.lairs[pos]
			if not pos is Vector2 or not pos.is_finite() or not camp is Dictionary or not camp.get("alive") is bool:
				return false
			var number: Variant = camp.get("id",ids.size()+1)
			if not _integer(number,1,24) or ids.has(number):
				return false
			ids[number] = true
			if not _integer(camp.get("training",0),0,3):
				return false
			if camp.get("kind") not in ["rat_nest","brute_den","bandit_camp","rot_hollow","bog_hollow","ogre_cave","rot_grove","troll_ravine"] or not _integer(camp.get("treasure"),0,50):
				return false
	if not state.get("trips") is Array:
		return false
	var used := {}
	var busy := {}
	for t in state.trips:
		if not t is Dictionary or not t.get("family") is bool:
			return false
		if not _integer(t.get("a"),1,7) or not _integer(t.get("b"),1,7):
			return false
		if t.b not in nodes[t.a].next and t.a not in nodes[t.b].next:
			return false
		var road := Vector2i(mini(t.a,t.b),maxi(t.a,t.b))
		if used.has(road) or not _integer(t.get("from"),1,7) or not _integer(t.get("to"),1,7):
			return false
		used[road] = true
		for endpoint in [Vector2i(t.a,t.from),Vector2i(t.b,t.to)]:
			if busy.has(endpoint) or not state.regions[endpoint.x].villages.has(endpoint.y):
				return false
			busy[endpoint] = true
		var recipient: Dictionary = state.regions[t.b].villages[t.to]
		if t.family and recipient.families >= recipient.base + (2 if "house" in recipient.buildings else 0):
			return false
	return true
