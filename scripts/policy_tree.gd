extends RefCounted
class_name PolicyTree

## Гибридное дерево решений (policy tree) в стиле Witch Policy Tree.
## Дерево выбирает приоритетное действие по наблюдаемым признакам,
## а Utility AI гоблина получает бонус к соответствующему кандидату.
## Листья: flee, defend_king, carry, attack_lair, attack, eat_food, gold, explore, stone, wander.
## Расширение листьев (deliver_safe/deliver_danger/deposit/revive_safe/snipe) — в DesignProposals.md.

static func _leaf(action: String, path: String) -> Dictionary:
	return {"action": action, "path": path}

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
			if g.has_method("_best_attack_plan"):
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
	return {
		"hp_ratio": hp_ratio,
		"motivation": motivation,
		"king_under_attack": king_under_attack,
		"nearest_enemy_dist": nearest_enemy_dist,
		"enemy_power_ratio": enemy_power_ratio,
		"allies_nearby": allies_nearby,
		"carry_need": carry_need,
		"has_lair_bounty": has_lair_bounty,
		"food_dist": _stim_dist(g, "food"),
		"gold_dist": _stim_dist(g, "gold"),
		"explore_dist": _stim_dist(g, "explore"),
		"stone_dist": _stim_dist(g, "stone"),
		"stones": int(g.stones) if "stones" in g else 0,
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
	var food_dist: float = float(ctx.get("food_dist", 9999.0))
	var gold_dist: float = float(ctx.get("gold_dist", 9999.0))
	var explore_dist: float = float(ctx.get("explore_dist", 9999.0))
	var stone_dist: float = float(ctx.get("stone_dist", 9999.0))
	var stones: int = int(ctx.get("stones", 0))

	if hp_ratio < 0.30:
		return _leaf("flee", "hp<0.30 → flee")
	if hp_ratio < 0.50 and nearest_enemy_dist < 120.0:
		if allies_nearby >= 2 and enemy_power_ratio >= 0.8:
			return _leaf("attack", "hp<0.50 & enemy<120 & allies>=2 & ratio>=0.8 → attack")
		return _leaf("flee", "hp<0.50 & enemy<120 & no support → flee")
	if king_under_attack:
		if hp_ratio < 0.35 and allies_nearby == 0:
			return _leaf("flee", "king_under_attack & hp<0.35 & alone → flee")
		return _leaf("defend_king", "king_under_attack → defend_king")
	if carry_need > 0.3 and motivation > 0.4:
		return _leaf("carry", "carry_need>0.3 & motivation>0.4 → carry")
	if has_lair_bounty and enemy_power_ratio >= 0.9:
		return _leaf("attack_lair", "lair bounty & ratio>=0.9 → attack_lair")
	if motivation < 0.25 and food_dist < 250.0:
		return _leaf("eat_food", "motivation<0.25 & food<250 → eat_food")
	if gold_dist < 180.0:
		return _leaf("gold", "gold<180 → gold")
	if explore_dist < 400.0:
		return _leaf("explore", "explore<400 → explore")
	if stone_dist < 200.0 and stones < 3 and (nearest_enemy_dist < 250.0 or stones <= 2):
		return _leaf("stone", "stones<3 & (enemy<250 or need>0.6) & stone<200 → stone")
	return _leaf("wander", "default → wander")

static func evaluate(g: Node) -> Dictionary:
	return evaluate_ctx(_build_context(g))
