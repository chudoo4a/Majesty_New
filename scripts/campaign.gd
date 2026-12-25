extends RefCounted
## Правила кампании: цена оживления, перенос лидеров и лимит лидеров.
## Чистые функции без зависимости от сцены — main.gd только оркестрирует.


const MAX_LEADERS := 2
const LEADER_NONE := ""
const LEADER_ACTIVE := "leader"
const LEADER_DEMOTED := "demoted"

static func revive_cost(snapshot: Dictionary, base_cost: int, level_cost: int, talent_cost: int) -> int:
	var lvl: int = maxi(1, int(snapshot.get("level", 1)))
	var tal_n: int = 0
	var tal_src: Variant = snapshot.get("talents", [])
	if tal_src is Array:
		tal_n = (tal_src as Array).size()
	return maxi(1, base_cost + (lvl - 1) * level_cost + tal_n * talent_cost)

static func live_leaders_count(goblins: Array) -> int:
	var n: int = 0
	for g: Variant in goblins:
		if is_instance_valid(g) and ("is_leader" in g) and bool(g.is_leader):
			n += 1
	return n

## Всегда возвращает актуальный список (включая пустой): снятый лидер не переносится.
static func capture_leader_snapshots(goblins: Array, max_leaders: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Variant in goblins:
		if not is_instance_valid(g):
			continue
		if ("is_leader" in g) and bool(g.is_leader) and g.has_method("make_snapshot"):
			out.append(g.make_snapshot())
	if max_leaders >= 0 and out.size() > max_leaders:
		out = out.slice(0, max_leaders)
	return out

## Павший лидер не резервирует слот: при занятом лимите оживает обычным гоблином.
static func revive_leader_status(snapshot: Dictionary, live_leaders: int, max_leaders: int) -> String:
	if not bool(snapshot.get("is_leader", false)):
		return LEADER_NONE
	if live_leaders >= max_leaders:
		return LEADER_DEMOTED
	return LEADER_ACTIVE
