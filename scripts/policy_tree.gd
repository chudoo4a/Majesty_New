extends RefCounted
class_name PolicyTree

## Дерево решений v2 (Scored Decision Tree) — гибрид с Utility AI.
## Фазы: SAFETY → LOYALTY → SOCIAL → NEEDS (взвешенный выбор по потребностям).
## Каждый лист возвращает action, path, weight, confidence, reason, alternatives и trace
## (посещённые узлы с ветками — для «живого» дерева на дашборде).

static func _leaf(action: String, path: String, node_id: String, node_type: String, reason: String,
		weight: float = 1.0, confidence: float = 1.0, alternatives: Array = [], trace: Array = []) -> Dictionary:
	if alternatives.is_empty():
		alternatives = [{"action": "wander", "weight": 0.20}]
	return {
		"action": action,
		"path": path,
		"node_id": node_id,
		"node_type": node_type,
		"reason": reason,
		"weight": weight,
		"confidence": confidence,
		"alternatives": alternatives,
		"trace": trace,
	}

static func _tr(node_id: String, node_type: String, branch: String) -> Dictionary:
	return {"node": node_id, "type": node_type, "branch": branch}

static func _stim_dist(g: Node, kind: String) -> float:
	if not g.has_method("_find_nearest_stimulus"):
		return 9999.0
	var s: Variant = g._find_nearest_stimulus(kind)
	if s == null or not is_instance_valid(s):
		return 9999.0
	return (g as Node2D).global_position.distance_to((s as Node2D).global_position)

static func _build_context(g: Node) -> Dictionary:
	var hp_ratio: float = float(g.hp) / float(maxi(1, int(g.max_hp)))
	var motivation: float = clampf(float(g.carry_motivation) / 100.0, 0.0, 1.0)
	var king: Variant = g.king if "king" in g else null
	var king_under_attack: bool = false
	if g.has_method("_king_in_danger"):
		king_under_attack = bool(g._king_in_danger())
	elif king != null and is_instance_valid(king) and ("under_attack_timer" in king) and float(king.under_attack_timer) > 0.0:
		king_under_attack = true
	var nearest_enemy_dist: float = 9999.0
	var enemy_power_ratio: float = 0.0
	if g.has_method("_find_nearest_enemy"):
		var e: Variant = g._find_nearest_enemy()
		if e != null and is_instance_valid(e):
			nearest_enemy_dist = (g as Node2D).global_position.distance_to((e as Node2D).global_position)
			if nearest_enemy_dist <= 300.0 and g.has_method("_best_attack_plan"):
				var plan: Dictionary = g._best_attack_plan(false)
				enemy_power_ratio = float(plan.get("ratio", 0.0))
	var allies_nearby: int = 0
	var world: Variant = g.world if "world" in g else null
	if world != null and world.has_method("get_goblins"):
		for other: Variant in world.get_goblins():
			if other == g or not is_instance_valid(other):
				continue
			if (g as Node2D).global_position.distance_to((other as Node2D).global_position) <= float(g.ALLY_JOIN_RADIUS):
				allies_nearby += 1
	var carry_need: float = 0.0
	if g.has_method("_carry_need_factor"):
		carry_need = float(g._carry_need_factor())
	var has_lair_bounty: bool = false
	if g.has_method("_has_lair_bounty"):
		has_lair_bounty = bool(g._has_lair_bounty())
	var village_hint: Dictionary = {}
	if g.has_method("_village_raid_hint"):
		village_hint = g._village_raid_hint()
	var escort_active: bool = false
	if g.has_method("_should_escort_king"):
		escort_active = bool(g._should_escort_king())
	var dr: Dictionary = {}
	if "drives" in g and g.drives is Dictionary:
		dr = (g.drives as Dictionary).duplicate()
	var free_self: bool = bool(g._free_for_self()) if g.has_method("_free_for_self") else false
	var archer_seek_ally: bool = false
	var archer_can_seek: bool = false
	if "goblin_type" in g and int(g.goblin_type) == 4:
		archer_can_seek = not (("state" in g) and int(g.state) in [3, 7, 8])
	if archer_can_seek and nearest_enemy_dist < 80.0 and g.has_method("_find_nearest_ally"):
		archer_seek_ally = g._find_nearest_ally(320.0) != null
	var drummer_follow: bool = false
	if "goblin_type" in g and int(g.goblin_type) == 5:
		if g.has_method("_drummer_follow_needed"):
			drummer_follow = bool(g._drummer_follow_needed())
		elif free_self and ("_assigned_warrior" in g) and g._assigned_warrior != null and is_instance_valid(g._assigned_warrior):
			drummer_follow = (g as Node2D).global_position.distance_to((g._assigned_warrior as Node2D).global_position) > 80.0
	var pack_follow: bool = false
	if "goblin_type" in g and int(g.goblin_type) != 4 and int(g.goblin_type) != 5:
		if g.has_method("_pack_follow_needed"):
			pack_follow = bool(g._pack_follow_needed())
		elif free_self and ("_pack_leader" in g) and g._pack_leader != null and is_instance_valid(g._pack_leader):
			pack_follow = float(dr.get("pack", 0.0)) > 0.3 and (g as Node2D).global_position.distance_to((g._pack_leader as Node2D).global_position) > 60.0
	var current_action: String = str(g._current_choice) if "_current_choice" in g else ""
	return {
		"hp_ratio": hp_ratio,
		"current_action": current_action,
		"goblin_type": int(g.goblin_type) if "goblin_type" in g else -1,
		"motivation": motivation,
		"king_under_attack": king_under_attack,
		"nearest_enemy_dist": nearest_enemy_dist,
		"enemy_power_ratio": enemy_power_ratio,
		"allies_nearby": allies_nearby,
		"carry_need": carry_need,
		"has_lair_bounty": has_lair_bounty,
		"village_raid_marked": bool(village_hint.get("marked", false)),
		"village_raid_dist": float(village_hint.get("dist", 9999.0)),
		"escort_active": escort_active,
		"archer_seek_ally": archer_seek_ally,
		"drummer_follow": drummer_follow,
		"pack_follow": pack_follow,
		"drives": dr,
		"food_dist": _stim_dist(g, "food"),
		"gold_dist": _stim_dist(g, "gold"),
		"explore_dist": _stim_dist(g, "explore"),
		"explore_eligible": float(g._explore_eligible()) if g.has_method("_explore_eligible") else 1.0,
		"stone_dist": _stim_dist(g, "stone"),
		"stones": int(g.stones) if "stones" in g else 0,
		"collect_flag_dist": _stim_dist(g, "collection_flag"),
	}

static func evaluate_ctx(ctx: Dictionary) -> Dictionary:
	var hp_ratio: float = float(ctx.get("hp_ratio", 1.0))
	var motivation: float = float(ctx.get("motivation", 1.0))
	var nearest_enemy_dist: float = float(ctx.get("nearest_enemy_dist", 9999.0))
	var enemy_power_ratio: float = float(ctx.get("enemy_power_ratio", 0.0))
	var allies_nearby: int = int(ctx.get("allies_nearby", 0))
	var carry_need: float = float(ctx.get("carry_need", 0.0))
	var king_under_attack: bool = bool(ctx.get("king_under_attack", false))
	var has_lair_bounty: bool = bool(ctx.get("has_lair_bounty", false))
	var escort_active: bool = bool(ctx.get("escort_active", false))
	var food_dist: float = float(ctx.get("food_dist", 9999.0))
	var gold_dist: float = float(ctx.get("gold_dist", 9999.0))
	var explore_dist: float = float(ctx.get("explore_dist", 9999.0))
	var explore_eligible: float = float(ctx.get("explore_eligible", 1.0))
	var stone_dist: float = float(ctx.get("stone_dist", 9999.0))
	var stones: int = int(ctx.get("stones", 0))
	var trace: Array = []

	# --- SAFETY ---
	if hp_ratio < 0.30:
		trace.append(_tr("safety_hp30", "safety", "yes"))
		return _leaf("flee", "hp<0.30 → flee", "safety_hp30", "safety",
			"HP ниже 30% — бежать", 1.0, 1.0, [], trace)
	trace.append(_tr("safety_hp30", "safety", "no"))
	if hp_ratio < 0.50 and nearest_enemy_dist < 120.0:
		trace.append(_tr("safety_hp50", "safety", "yes"))
		if allies_nearby >= 2 and enemy_power_ratio >= 0.8:
			trace.append(_tr("safety_hp50_support", "safety", "yes"))
			return _leaf("attack", "hp<0.50 & enemy<120 & allies>=2 & ratio>=0.8 → attack",
				"safety_hp50_support", "safety", "Ранен, но есть поддержка и перевес — атаковать", 0.9, 0.85, [], trace)
		trace.append(_tr("safety_hp50_support", "safety", "no"))
		return _leaf("flee", "hp<0.50 & enemy<120 & no support → flee",
			"safety_hp50", "safety", "Ранен, враг рядом, поддержки нет — бежать", 0.9, 0.9, [], trace)
	trace.append(_tr("safety_hp50", "safety", "no"))

	# --- LOYALTY ---
	if king_under_attack:
		trace.append(_tr("loyalty_king", "loyalty", "yes"))
		if hp_ratio < 0.35 and allies_nearby == 0:
			trace.append(_tr("loyalty_king_alone", "loyalty", "yes"))
			return _leaf("flee", "king_under_attack & hp<0.35 & alone → flee",
				"loyalty_king_alone", "loyalty", "Король в опасности, но я слишком слаб и один — бежать", 0.7, 0.8, [], trace)
		trace.append(_tr("loyalty_king_alone", "loyalty", "no"))
		return _leaf("defend_king", "king_under_attack → defend_king",
			"loyalty_king", "loyalty", "Король в опасности — защищать", 1.0, 0.95, [], trace)
	trace.append(_tr("loyalty_king", "loyalty", "no"))

	# --- SOCIAL ---
	if escort_active:
		trace.append(_tr("social_escort", "social", "yes"))
		return _leaf("escort", "king carried & moving → escort",
			"social_escort", "social", "Король движется на носилках — сопровождать", 0.8, 0.9, [], trace)
	trace.append(_tr("social_escort", "social", "no"))
	if bool(ctx.get("drummer_follow", false)):
		trace.append(_tr("social_drummer", "social", "yes"))
		return _leaf("follow_warrior", "drummer far from assigned warrior → follow_warrior",
			"social_drummer", "social", "Барабанщик идёт к своему воину, чтобы подбадривать его", 0.7, 0.85, [], trace)
	trace.append(_tr("social_drummer", "social", "no"))
	if bool(ctx.get("archer_seek_ally", false)):
		trace.append(_tr("social_archer", "social", "yes"))
		return _leaf("seek_ally", "archer alone & enemy<80 → seek_ally",
			"social_archer", "social", "Лучник в опасности — идёт к ближайшему союзнику", 0.7, 0.85, [], trace)
	trace.append(_tr("social_archer", "social", "no"))
	if bool(ctx.get("pack_follow", false)):
		trace.append(_tr("social_pack", "social", "yes"))
		return _leaf("follow_pack", "pack drive>0.3 & leader far → follow_pack",
			"social_pack", "social", "Тянется к стае и идёт за лидером", 0.5, 0.75, [], trace)
	trace.append(_tr("social_pack", "social", "no"))

	# --- NEEDS (scored layer) ---
	var dr: Dictionary = ctx.get("drives", {}) if ctx.get("drives", {}) is Dictionary else {}
	var d_hunger: float = float(dr.get("hunger", 0.0))
	var d_safety: float = float(dr.get("safety", 0.0))
	var d_greed: float = float(dr.get("greed", 0.0))
	var d_loyalty: float = float(dr.get("loyalty", 0.0))
	var d_pack: float = float(dr.get("pack", 0.0))
	var d_bravado: float = float(dr.get("bravado", 0.0))
	var d_fatigue: float = float(dr.get("fatigue", 0.0))
	var d_fear: float = float(dr.get("fear", 0.0))
	# Базовый wander усилен и зависит от drives; если рядом нет ни одного стимула,
	# wander получает небольшой бонус, чтобы дерево точнее отражало «нечего срочного».
	var no_stimulus_near: bool = food_dist >= 300.0 and gold_dist >= 260.0 and stone_dist >= 260.0 \
		and explore_dist >= 500.0 and not bool(ctx.get("village_raid_marked", false)) and not has_lair_bounty
	var wander_base: float = 0.18 + d_bravado * 0.04 + d_greed * 0.04 + (0.135 if no_stimulus_near else 0.0)
	var idle_base: float = 0.07 + d_fatigue * 0.04
	var scores: Dictionary = {"wander": wander_base, "idle": idle_base}
	var reasons: Dictionary = {
		"carry": "Нужно нести носилки и есть мотивация",
		"attack_lair": "Есть награда за логово и достаточно сил",
		"raid_village": "Есть метка грабежа деревни — идти грабить",
		"attack": "Выгодная цель рядом",
		"eat_food": "Низкая мотивация и рядом еда",
		"gold": "Рядом золото",
		"explore": "Рядом флаг разведки",
		"stone": "Нужны камни для бросков",
		"collect_flag": "Флаг сбора — безопасная точка сбора",
		"wander": "Нет срочных потребностей — бродить",
		"idle": "Устал и ждёт удобного момента",
	}
	if carry_need > 0.3 and motivation > 0.4:
		scores["carry"] = 0.35 + 0.25 * carry_need + 0.25 * motivation + d_loyalty * 0.05 + d_pack * 0.05
	if has_lair_bounty and enemy_power_ratio >= 0.9:
		scores["attack_lair"] = 0.65 + 0.15 * minf(enemy_power_ratio, 2.0) + d_greed * 0.10 + d_bravado * 0.10
	if bool(ctx.get("village_raid_marked", false)):
		scores["raid_village"] = 0.80 + d_greed * 0.15 + d_bravado * 0.05 + d_pack * 0.05
	var goblin_type_ctx: int = int(ctx.get("goblin_type", -1))
	var is_warrior_ctx: bool = goblin_type_ctx == 2
	var attack_threshold: float = 0.7 if is_warrior_ctx else 0.9
	if enemy_power_ratio >= attack_threshold and nearest_enemy_dist < 300.0:
		var attack_sc: float = 0.35 + 0.15 * minf(enemy_power_ratio, 2.0) + 0.10 * (1.0 - nearest_enemy_dist / 300.0) + d_bravado * 0.20 + d_pack * 0.05
		if is_warrior_ctx:
			attack_sc *= 1.6
		scores["attack"] = attack_sc
	if motivation < 0.25 and food_dist < 250.0:
		scores["eat_food"] = (1.0 - motivation) * 0.5 + (1.0 - food_dist / 250.0) * 0.4 + 0.1 + d_hunger * 0.15 + d_fatigue * 0.10
	if gold_dist < 180.0:
		scores["gold"] = 0.14 + (1.0 - gold_dist / 180.0) * 0.62 + d_greed * 0.15
	if explore_dist < 400.0 and explore_eligible > 0.0:
		scores["explore"] = (0.18 + (1.0 - explore_dist / 400.0) * 0.50 + d_greed * 0.10 + d_bravado * 0.05 + (1.0 - d_fear) * 0.03) * explore_eligible
	if stone_dist < 220.0 and stones < 5 and (stones <= 2 or stone_dist < 130.0):
		scores["stone"] = 0.22 + (1.0 - stone_dist / 220.0) * 0.35 + (1.0 - float(stones) / 5.0) * 0.15 + d_safety * 0.05
	var collect_flag_dist: float = float(ctx.get("collect_flag_dist", 9999.0))
	if collect_flag_dist < 500.0 and hp_ratio >= 0.45 and nearest_enemy_dist >= 180.0 and not (carry_need > 0.3 and motivation > 0.4):
		scores["collect_flag"] = 0.42 + (1.0 - collect_flag_dist / 500.0) * 0.30 + d_loyalty * 0.05

	var best_action: String = "wander"
	var best_score: float = wander_base
	var current_action: String = str(ctx.get("current_action", ""))
	var ordered: Array = scores.keys()
	ordered.sort()
	for key: Variant in ordered:
		var sc: float = float(scores[key])
		# Микро-инерция: при близких весах дерево не дёргает текущее действие.
		if current_action != "" and str(key) == current_action:
			sc += 0.04
		if sc > best_score:
			best_score = sc
			best_action = str(key)
	var alts: Array = []
	for key: Variant in ordered:
		if str(key) == best_action:
			continue
		alts.append({"action": str(key), "weight": float(scores[key])})
	alts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("weight", 0.0)) > float(b.get("weight", 0.0)))
	if alts.size() > 3:
		alts = alts.slice(0, 3)
	var second: float = float(alts[0].get("weight", idle_base)) if alts.size() > 0 else idle_base
	var confidence: float = clampf(best_score / maxf(best_score + second, 0.001), 0.0, 1.0)
	trace.append(_tr("needs", "needs", best_action))
	return _leaf(best_action, "needs → %s" % best_action,
		"needs", "needs", str(reasons.get(best_action, best_action)), best_score, confidence, alts, trace)

static func evaluate(g: Node) -> Dictionary:
	return evaluate_ctx(_build_context(g))
