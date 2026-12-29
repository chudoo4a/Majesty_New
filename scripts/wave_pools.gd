extends RefCounted
## Этап «Монстры B2»: tier-gated пулы волн давления из data/bestiary/pools.json.
## Модуль без class_name (только preload). Валидирует данные и при любой ошибке
## возвращает ok=false — main откатывается на встроенный fallback и пишет событие
## pool_fallback. Поведение и RNG не трогают правила хуков H1/H4/H6/H7.
const PATH := "res://data/bestiary/pools.json"
const EnemyCatalog := preload("res://scripts/enemy_catalog.gd")

## Прежний хардкод main._spawn_pressure_wave — страховка при битом/отсутствующем JSON.
const FALLBACK_POOLS := {
	"dark_forest": ["FOREST_SPIDER", "ARCHER", "ROAD_RAIDER"],
	"rocky_ridge": ["ROAD_RAIDER", "ARCHER", "FOREST_SPIDER"],
	"old_road": ["ROAD_RAIDER", "ARCHER", "FOREST_SPIDER"],
	"bog": ["FOREST_SPIDER", "ROAD_RAIDER", "RAT"],
	"meadow": ["ROAD_RAIDER", "ARCHER", "RAT"],
}

const DEFAULT_RULES := {
	"ranged_cap_total": 3,
	"ranged_types": ["ARCHER", "ROAD_RAIDER", "MUSHROOM_SPROUT", "SHADOW_ARCHER", "FALLEN_DRUID", "BONE_DRAGONKIN"],
	"heavy_slot_max": 1,
	"controller_slot_max": 1,
	"never_in_waves": [],
}


static func load_pools(path: String = PATH) -> Dictionary:
	var out: Dictionary = {"ok": false, "errors": [], "rules": {}, "by_biome": {}, "schema_version": 0}
	if not FileAccess.file_exists(path):
		out["errors"] = ["file_missing:" + path]
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		out["errors"] = ["json_parse:" + path]
		return out
	var payload: Dictionary = parsed
	return validate_pools(payload)


static func validate_pools(data: Dictionary) -> Dictionary:
	var out: Dictionary = {
		"ok": false,
		"errors": [],
		"rules": data.get("rules", {}),
		"by_biome": data.get("by_biome", {}),
		"schema_version": int(data.get("schema_version", 0)),
	}
	var errors: Array = out["errors"]
	if int(out["schema_version"]) < 1:
		errors.append("schema_version")
	if str(data.get("status", "")) != "active":
		errors.append("status_not_active")
	var rules_v: Variant = data.get("rules", {})
	if typeof(rules_v) != TYPE_DICTIONARY:
		errors.append("rules_not_dict")
		return out
	var rules: Dictionary = rules_v
	for cap_key: String in ["ranged_cap_total", "heavy_slot_max", "controller_slot_max"]:
		var cap_v: Variant = rules.get(cap_key, null)
		if typeof(cap_v) != TYPE_INT and typeof(cap_v) != TYPE_FLOAT:
			errors.append("rules." + cap_key + "_missing")
		elif int(cap_v) < 0:
			errors.append("rules." + cap_key + "_negative")
	var ranged_names: Array = rules.get("ranged_types", [])
	if typeof(ranged_names) != TYPE_ARRAY:
		errors.append("rules.ranged_types_not_array")
		ranged_names = []
	for rn: Variant in ranged_names:
		var ri: int = EnemyCatalog.enum_index(str(rn))
		if ri < 0:
			errors.append("ranged_unknown:" + str(rn))
		elif not EnemyCatalog.is_ranged_type(ri):
			errors.append("ranged_not_far:" + str(rn))
	var never_names: Array = rules.get("never_in_waves", [])
	if typeof(never_names) != TYPE_ARRAY:
		errors.append("rules.never_in_waves_not_array")
		never_names = []
	for nn: Variant in never_names:
		if EnemyCatalog.enum_index(str(nn)) < 0:
			errors.append("never_unknown:" + str(nn))
	var by_biome: Variant = data.get("by_biome", {})
	if typeof(by_biome) != TYPE_DICTIONARY or (by_biome as Dictionary).is_empty():
		errors.append("by_biome_empty")
		return out
	for biome_key: Variant in (by_biome as Dictionary).keys():
		var biome: String = str(biome_key)
		var wins_v: Variant = (by_biome as Dictionary)[biome_key]
		if typeof(wins_v) != TYPE_ARRAY or (wins_v as Array).is_empty():
			errors.append("windows_empty:" + biome)
			continue
		var wins: Array = wins_v
		var expect_min: int = 0
		for wi in range(wins.size()):
			var w_v: Variant = wins[wi]
			if typeof(w_v) != TYPE_DICTIONARY:
				errors.append("window_not_dict:" + biome)
				continue
			var w: Dictionary = w_v
			var pmin_v: Variant = w.get("pressure_min", null)
			if typeof(pmin_v) != TYPE_INT and typeof(pmin_v) != TYPE_FLOAT:
				errors.append("window_pmin:" + biome)
			else:
				var pmin: int = int(pmin_v)
				if pmin != expect_min:
					errors.append("window_gap:%s@%d" % [biome, pmin])
				var pmax_v: Variant = w.get("pressure_max", null)
				if pmax_v == null:
					if wi != wins.size() - 1:
						errors.append("window_open_not_last:%s@%d" % [biome, pmin])
					expect_min = -1
				else:
					var pmax: int = int(pmax_v)
					if pmax <= pmin:
						errors.append("window_bad_range:%s@%d" % [biome, pmin])
					expect_min = pmax
			var types_v: Variant = w.get("types", [])
			if typeof(types_v) != TYPE_ARRAY or (types_v as Array).is_empty():
				errors.append("window_types_empty:" + biome)
				continue
			var types: Array = types_v
			var heavy_v: Variant = w.get("heavy", [])
			var ctrl_v: Variant = w.get("controller", [])
			var heavy: Array = heavy_v if typeof(heavy_v) == TYPE_ARRAY else []
			var ctrl: Array = ctrl_v if typeof(ctrl_v) == TYPE_ARRAY else []
			for hn: Variant in heavy:
				if not types.has(hn):
					errors.append("heavy_not_in_types:%s:%s" % [biome, str(hn)])
			for cn: Variant in ctrl:
				if not types.has(cn):
					errors.append("controller_not_in_types:%s:%s" % [biome, str(cn)])
			for t_v: Variant in types:
				var tn: String = str(t_v)
				var ti: int = EnemyCatalog.enum_index(tn)
				if ti < 0:
					errors.append("type_unknown:%s:%s" % [biome, tn])
					continue
				var def: Dictionary = EnemyCatalog.def_for(ti)
				if never_names.has(tn):
					errors.append("type_never_in_waves:%s:%s" % [biome, tn])
				if bool(def.get("is_boss", false)):
					errors.append("type_boss_in_waves:%s:%s" % [biome, tn])
				if bool(def.get("neutral", false)):
					errors.append("type_neutral_in_waves:%s:%s" % [biome, tn])
				if int(def.get("tier", 0)) >= 8:
					errors.append("type_tier8_in_waves:%s:%s" % [biome, tn])
				if EnemyCatalog.is_ranged_type(ti) and not ranged_names.has(tn):
					errors.append("type_ranged_not_listed:%s:%s" % [biome, tn])
			for t_v: Variant in types:
				if heavy.has(t_v) and ctrl.has(t_v):
					errors.append("type_heavy_and_controller:%s:%s" % [biome, str(t_v)])
	out["ok"] = errors.is_empty()
	return out


## Окно пула для биома и текущего давления. Биом неизвестен → meadow; давление
## ниже первого окна → самое слабое (первое) окно; выше последнего → последнее.
static func pick_window(data: Dictionary, biome: String, pressure: int) -> Dictionary:
	var by_biome: Dictionary = data.get("by_biome", {})
	if by_biome.is_empty():
		return {}
	var wins_v: Variant = by_biome.get(biome, by_biome.get("meadow", []))
	if typeof(wins_v) != TYPE_ARRAY or (wins_v as Array).is_empty():
		return {}
	var wins: Array = wins_v
	for w_v: Variant in wins:
		if typeof(w_v) != TYPE_DICTIONARY:
			continue
		var w: Dictionary = w_v
		var pmin: int = int(w.get("pressure_min", 0))
		var pmax_v: Variant = w.get("pressure_max", null)
		if pressure >= pmin and (pmax_v == null or pressure < int(pmax_v)):
			return w
	if pressure < int((wins[0] as Dictionary).get("pressure_min", 0)):
		return wins[0]
	return wins[wins.size() - 1]


static func fallback_window(biome: String) -> Dictionary:
	var pool: Array = FALLBACK_POOLS.get(biome, FALLBACK_POOLS["meadow"])
	return {"pressure_min": 0, "pressure_max": null, "types": pool, "heavy": [], "controller": []}


## Выбор типа из окна пула с учётом слотов heavy/controller, ranged-капа и
## never_in_waves. Мутирует slots {"ranged", "heavy", "controller"}.
## Возвращает enum_name типа или "" (тогда main ставит RAT).
static func pick_type(pool: Array, window: Dictionary, rules: Dictionary, slots: Dictionary, mode: String = "") -> String:
	var heavy: Array = window.get("heavy", [])
	var ctrl: Array = window.get("controller", [])
	var never: Array = rules.get("never_in_waves", [])
	var heavy_max: int = int(rules.get("heavy_slot_max", 1))
	var ctrl_max: int = int(rules.get("controller_slot_max", 1))
	var ranged_cap: int = int(rules.get("ranged_cap_total", 3))
	var cand: Array = []
	for nm_v: Variant in pool:
		var nm: String = str(nm_v)
		if never.has(nm):
			continue
		var ti: int = EnemyCatalog.enum_index(nm)
		if ti < 0:
			continue
		if heavy.has(nm) and int(slots.get("heavy", 0)) >= heavy_max:
			continue
		if ctrl.has(nm) and int(slots.get("controller", 0)) >= ctrl_max:
			continue
		if EnemyCatalog.is_ranged_type(ti) and int(slots.get("ranged", 0)) >= ranged_cap:
			continue
		if mode == "ranged" and not EnemyCatalog.is_ranged_type(ti):
			continue
		if mode == "heavy" and not heavy.has(nm):
			continue
		cand.append(nm)
	if cand.is_empty():
		if mode != "":
			return ""
		# Все слоты заняты — самый безопасный не-дальник из пула, иначе "".
		for nm_v: Variant in pool:
			var nm: String = str(nm_v)
			if never.has(nm) or heavy.has(nm) or ctrl.has(nm):
				continue
			var ti: int = EnemyCatalog.enum_index(nm)
			if ti >= 0 and not EnemyCatalog.is_ranged_type(ti):
				cand.append(nm)
	if cand.is_empty():
		return ""
	var pick: String = str(cand[randi() % cand.size()])
	if heavy.has(pick):
		slots["heavy"] = int(slots.get("heavy", 0)) + 1
	if ctrl.has(pick):
		slots["controller"] = int(slots.get("controller", 0)) + 1
	if EnemyCatalog.is_ranged_type(EnemyCatalog.enum_index(pick)):
		slots["ranged"] = int(slots.get("ranged", 0)) + 1
	return pick
