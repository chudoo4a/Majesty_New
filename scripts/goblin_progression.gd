extends RefCounted
## Прогрессия гоблина: склонности, потенциалы классов, выбор становления и ветки.
## Чистые функции над данными гоблина; Goblin оставляет прежние методы-обёртки.


static func aptitude_ratio(aptitude: Dictionary, kinds: Array, kind: String) -> float:
	var total: float = 0.0
	for k: Variant in kinds:
		total += float(aptitude.get(k, 0.0))
	if total <= 0.0:
		return 0.0
	return float(aptitude.get(kind, 0.0)) / total

static func dominant_aptitude(aptitude: Dictionary, kinds: Array, min_points: float = 2.0, min_share: float = 0.38) -> String:
	var total: float = 0.0
	var best: String = ""
	var best_v: float = 0.0
	for k: Variant in kinds:
		var v: float = float(aptitude.get(k, 0.0))
		total += v
		if v > best_v:
			best_v = v
			best = str(k)
	if total <= 0.0 or best == "":
		return ""
	if best_v < min_points or best_v / total < min_share:
		return ""
	return best

static func secondary_aptitude_kind(aptitude: Dictionary, kinds: Array, profile_kind: String, min_points: float = 3.0, min_share: float = 0.20) -> String:
	var total: float = 0.0
	var best_kind: String = ""
	var best_v: float = 0.0
	for k: Variant in kinds:
		var v: float = float(aptitude.get(k, 0.0))
		total += v
		if str(k) == profile_kind:
			continue
		if v > best_v:
			best_v = v
			best_kind = str(k)
	if total <= 0.0 or best_kind == "":
		return ""
	if best_v < min_points or best_v / total < min_share:
		return ""
	return best_kind

static func dominance_score(aptitude: Dictionary, kinds: Array, kind: String) -> float:
	# Support не должен размывать боевые/рабочие склонности: для warrior/archer/
	# carrier/gatherer считаем долю от суммы без support (у барабанщика своя кривая).
	var total: float = 0.0
	for k: Variant in kinds:
		if str(k) == "support":
			continue
		total += float(aptitude.get(k, 0.0))
	if total <= 0.0:
		return 0.0
	return clampf((float(aptitude.get(kind, 0.0)) / total - 0.20) / 0.60, 0.0, 1.0)

static func class_potential(aptitude: Dictionary, kinds: Array, str_growth: int, agi_growth: int) -> Dictionary:
	var diff: int = str_growth - agi_growth
	var str_align: float = clampf(0.5 + 0.15 * float(diff), 0.0, 1.0)
	var agi_align: float = clampf(0.5 - 0.15 * float(diff), 0.0, 1.0)
	var body_str: float = clampf(0.5 + 0.10 * float(diff), 0.0, 1.0)
	var body_agi: float = clampf(0.5 - 0.10 * float(diff), 0.0, 1.0)
	# Поддержка естественно смешана с переноской/сбором/боем: для барабанщика порог в 50% доли
	# через общий dominance_score был недостижим. Своя мягкая кривая доли поддержки:
	# ~15% -> 0.57, ~20% -> 0.67, ~21.5% -> 0.70, ~25% -> 0.77 (при общем пороге 0.70).
	# Нужна именно заметная доля поддержки (~21.5%+), а не случайная примесь.
	var support_ratio: float = aptitude_ratio(aptitude, kinds, "support")
	return {
		"warrior": clampf(0.35 + 0.50 * dominance_score(aptitude, kinds, "melee") + 0.25 * str_align, 0.0, 1.0),
		"archer": clampf(0.40 + 0.50 * dominance_score(aptitude, kinds, "ranged") + 0.25 * agi_align, 0.0, 1.0),
		"carrier": clampf(0.35 + 0.50 * dominance_score(aptitude, kinds, "carry") + 0.25 * body_str, 0.0, 1.0),
		"gatherer": clampf(0.35 + 0.50 * dominance_score(aptitude, kinds, "gather") + 0.25 * body_agi, 0.0, 1.0),
		"drummer": clampf(0.26 + 2.05 * support_ratio, 0.0, 1.0),
	}

static func evolution_candidate(
		goblin_type: int,
		is_leader: bool,
		level: int,
		aptitude: Dictionary,
		potential: Dictionary,
		peon_type: int,
		level_min: int,
		targets: Array,
		potential_min: float,
		profile_min: float,
		potential_aptitude: Dictionary,
		profile_min_overrides: Dictionary = {}
	) -> String:
	if is_leader or level < level_min or goblin_type != peon_type:
		return ""
	var best: String = ""
	var best_v: float = 0.0
	for k: Variant in targets:
		var v: float = float(potential.get(k, 0.0))
		if v > best_v:
			best_v = v
			best = str(k)
	if best == "" or best_v < potential_min:
		return ""
	var apt_kind: String = str(potential_aptitude.get(best, ""))
	var req_profile: float = float(profile_min_overrides.get(best, profile_min))
	if float(aptitude.get(apt_kind, 0.0)) < req_profile:
		return ""
	return best

static func drummer_aura_bonus(goblin_type: int, drummer_type: int, support_points: float, per_point: float, max_bonus: float) -> float:
	if goblin_type != drummer_type:
		return 0.0
	return clampf(support_points * per_point, 0.0, max_bonus)

static func pick_specialization(base_key: String, secondary: String, personality: String, support_ratio: float) -> String:
	match base_key:
		"warrior":
			# Боец с дальней/сборной жилкой — быстрый Берсерк; надёжный таскальщик/поддержка — Ветеран.
			if secondary in ["ranged", "gather"]:
				return "berserker"
			if secondary in ["carry", "support"]:
				return "veteran"
			return "berserker" if personality == "brave" else "veteran"
		"archer":
			# Чистый стрелок — Снайпер; лучник с заметным вторым ремеслом — мобильный Охотник.
			return "hunter" if secondary != "" else "sniper"
		"carrier":
			# Боевой носильщик — быстрый Старший носильщик; работяга-сборщик — бронированный Грузчик.
			if secondary in ["melee", "ranged"]:
				return "foreman"
			if secondary in ["gather", "support"]:
				return "porter"
			return "foreman" if personality == "brave" else "porter"
		"gatherer":
			# Собиратель-боец — Кладоискатель; мобильный разведчик — Следопыт.
			if secondary in ["melee", "ranged"]:
				return "treasure_hunter"
			if secondary in ["carry", "support"]:
				return "pathfinder"
			return "treasure_hunter" if personality == "greedy" else "pathfinder"
		"drummer":
			# Барабанщик-боец — Вожак; чистая поддержка — Шаман.
			if secondary in ["melee", "ranged"]:
				return "chieftain"
			if secondary in ["carry", "gather"]:
				return "shaman"
			if support_ratio >= 0.60:
				return "shaman"
			return "chieftain" if personality == "brave" else "shaman"
	return ""
