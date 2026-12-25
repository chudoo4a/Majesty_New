extends RefCounted
## Планирование боя гоблина: оценка силы, выбор цели атаки и штурма логова.
## Функции принимают ссылку на гоблина (g) и читают его состояние/мир без изменения логики.


static func calc_power_from_stats(att_dmg: int, att_cd: float, att_hp: int, att_armor: int, att_range: float, def_armor: int, target_dist: float) -> float:
	var dmg: float = float(maxi(1, att_dmg - def_armor))
	var dps: float = dmg / maxf(att_cd, 0.3)
	var ehp: float = float(maxi(1, att_hp)) * (1.0 + float(att_armor) * 0.12)
	var pwr: float = sqrt(dps * ehp) * 3.5
	if att_range > 60.0 and target_dist > 70.0:
		pwr *= 1.30
	return pwr

static func calc_attack_ratio(my_power: float, enemy_power: float) -> float:
	return my_power / maxf(enemy_power, 1.0)

static func calc_required_attack_ratio(bounty: float, defend_king: bool) -> float:
	var required: float = 1.00 - 0.25 * bounty
	if defend_king:
		required = maxf(0.45, required * 0.60)
	return required

static func power(_g: Variant, att: Node, def: Node) -> float:
	var att_dmg: int = 3
	var att_cd: float = 1.0
	var att_hp: int = 10
	var att_armor: int = 0
	var att_range: float = 20.0
	if "attack_damage" in att: att_dmg = int(att.attack_damage)
	if "attack_cooldown" in att: att_cd = float(att.attack_cooldown)
	if "hp" in att: att_hp = int(att.hp)
	if "armor" in att: att_armor = int(att.armor)
	if "armor_bonus" in att: att_armor += int(att.armor_bonus)
	if "attack_range" in att: att_range = float(att.attack_range)
	var def_armor: int = 0
	if def != null and "armor" in def: def_armor = int(def.armor)
	if def != null and "armor_bonus" in def: def_armor += int(def.armor_bonus)
	var target_dist: float = 0.0
	if def != null and is_instance_valid(def):
		target_dist = att.global_position.distance_to(def.global_position)
	return calc_power_from_stats(att_dmg, att_cd, att_hp, att_armor, att_range, def_armor, target_dist)

static func bounty_bonus_for_target(g: Variant, target: Node) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	if g.world == null or not g.world.has_method("get_stimuli"):
		return 0.0
	return bounty_bonus_for_target_list(g, target, g.world.get_stimuli("bounty"))

static func bounty_bonus_for_target_list(g: Variant, target: Node, bounty_stims: Array) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var target_lair_id: int = -1
	if "lair_id" in target and not ("enemy_type" in target):
		target_lair_id = int(target.lair_id)
	for s: Variant in bounty_stims:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		if target_lair_id >= 0:
			if "target_lair" in s and int(s.target_lair) == target_lair_id:
				var bl := 0.50
				if "reward_gold" in s: bl += clampf(float(s.reward_gold) / 40.0, 0.0, 0.35)
				if "power" in s: bl += float(s.power) * 0.05
				if g.personality == "greedy": bl += 0.12
				if g.personality == "brave": bl += 0.06
				return bl
		elif "target_enemy" in s and s.target_enemy == target:
			var b := 0.45
			if "reward_gold" in s: b += clampf(float(s.reward_gold) / 40.0, 0.0, 0.35)
			if "power" in s: b += float(s.power) * 0.05
			if g.personality == "greedy": b += 0.12
			if g.personality == "brave": b += 0.06
			return b
	return 0.0

static func has_lair_bounty(g: Variant, lair_id: int = -1) -> bool:
	if lair_id == -2 or g.world == null or not g.world.has_method("get_stimuli"):
		return false
	for s: Variant in g.world.get_stimuli("bounty"):
		if not is_instance_valid(s) or ("taken" in s and s.taken):
			continue
		if not ("target_lair" in s):
			continue
		var tid: int = int(s.target_lair)
		if lair_id < 0:
			if tid >= 0:
				return true
		elif tid == lair_id:
			return true
	return false

static func best_lair_attack_plan(g: Variant) -> Dictionary:
	if g.world == null or not g.world.has_method("get_lairs"):
		return {}
	var g_pos: Vector2 = g.global_position
	var king_pos: Vector2 = g.king.global_position if g.king != null and is_instance_valid(g.king) else g_pos
	var best: Dictionary = {}
	var best_rejected: Dictionary = {}
	var bounty_stims: Array = g.world.get_stimuli("bounty") if g.world.has_method("get_stimuli") else []
	for l: Variant in g.world.get_lairs():
		if not is_instance_valid(l) or not l.alive: continue
		if g._unreachable_stimuli.has(int(l.get_instance_id())): continue
		var bonus: float = bounty_bonus_for_target_list(g, l, bounty_stims)
		if bonus <= 0.0: continue
		var d_me: float = g_pos.distance_to(l.global_position)
		var d_king: float = king_pos.distance_to(l.global_position)
		if d_me > g.AGGRO_SEE_RADIUS * 2.4 and d_king > 600.0:
			continue
		# Сила логова: привязанные защитники вокруг + прочность самого логова
		var enemy_power: float = maxf(12.0, float(l.hp) * 0.28)
		for e: Variant in g.world.get_enemies():
			if not is_instance_valid(e): continue
			if "alive" in e and not e.alive: continue
			if "lair_id" in e and int(e.lair_id) == int(l.lair_id) and l.global_position.distance_to(e.global_position) <= 240.0:
				enemy_power += power(g, e, g)
		var ally_power: float = power(g, g, l)
		var ally_count: int = 0
		for ally: Variant in g.world.get_goblins():
			if ally_count >= g.MAX_ALLY_COUNT: break
			if not g._ally_ready(ally): continue
			if ally.global_position.distance_to(g_pos) > g.ALLY_JOIN_RADIUS:
				continue
			ally_power += power(g, ally, l)
			ally_count += 1
		var required: float = calc_required_attack_ratio(1.0, false)
		var ratio: float = ally_power / maxf(enemy_power, 1.0)
		if ratio < required:
			var rej_score := ratio - required
			if not best_rejected.has("score") or rej_score > float(best_rejected.get("score", -999.0)):
				best_rejected = {"target": l, "ratio": ratio, "required": required, "allies": ally_count, "enemy_power": enemy_power, "score": rej_score, "rejected": true}
			continue
		var proximity: float = 1.0 - clampf((d_me - g.attack_range) / 500.0, 0.0, 1.0)
		var confidence: float = clampf((ratio - required) / 0.8, 0.0, 1.0)
		var ls: float = proximity * (0.30 + 0.90 * confidence) * g._role_aggression() + 0.60 + ally_count * 0.05
		if ls > float(best.get("score", -999.0)):
			best = {"target": l, "score": ls, "ratio": ratio, "required": required, "allies": ally_count, "enemy_power": enemy_power}
	if best.is_empty() and not best_rejected.is_empty():
		return best_rejected
	return best

static func best_attack_plan(g: Variant, defend_king: bool) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -999.0
	var best_rejected: Dictionary = {}
	if g.world == null:
		return best
	var all_targets: Array = g._hostile_targets()
	if all_targets.is_empty():
		return best
	var g_pos: Vector2 = g.global_position
	var king_pos: Vector2 = g.king.global_position if g.king != null and is_instance_valid(g.king) else g_pos
	# Кэшируем силу каждого противника против g один раз: раньше power() пересчитывался
	# в квадратичном цикле «кандидат × все враги в PACK_RADIUS».
	var alive_targets: Array = []
	var power_cache: Dictionary = {}
	for t: Variant in all_targets:
		if not is_instance_valid(t): continue
		if "alive" in t and not t.alive: continue
		alive_targets.append(t)
		power_cache[t.get_instance_id()] = power(g, t, g)
	if alive_targets.is_empty():
		return best
	var candidates: Array = []
	for e: Variant in alive_targets:
		var d_me: float = g_pos.distance_to((e as Node2D).global_position)
		var d_king: float = king_pos.distance_to((e as Node2D).global_position)
		if defend_king:
			if d_king > 350.0 and d_me > 220.0:
				continue
		else:
			if d_me > g.AGGRO_SEE_RADIUS:
				continue
			if g._is_enemy_returning(e):
				continue
		candidates.append(e)
	if candidates.is_empty():
		return best
	var allies: Array = []
	if g.world.has_method("get_goblins"):
		for ally: Variant in g.world.get_goblins():
			if allies.size() >= g.MAX_ALLY_COUNT:
				break
			if g._ally_ready(ally) and ally.global_position.distance_to(g_pos) <= g.ALLY_JOIN_RADIUS:
				allies.append(ally)
	var ally_count := allies.size()
	var bounty_stims: Array = g.world.get_stimuli("bounty") if g.world.has_method("get_stimuli") else []
	var pack_r2: float = g.PACK_RADIUS * g.PACK_RADIUS
	for e: Variant in candidates:
		if not is_instance_valid(e): continue
		if g._unreachable_stimuli.has(int(e.get_instance_id())): continue
		# per-target bounty
		var bounty: float = 0.0
		if bounty_bonus_for_target_list(g, e, bounty_stims) > 0.0:
			bounty = 1.0
		var required: float = calc_required_attack_ratio(bounty, defend_king)
		# enemy pack (count all enemies near target)
		var epos: Vector2 = (e as Node2D).global_position
		var enemy_power: float = float(power_cache.get(e.get_instance_id(), power(g, e, g)))
		for other: Variant in alive_targets:
			if other == e: continue
			if epos.distance_squared_to((other as Node2D).global_position) <= pack_r2:
				enemy_power += float(power_cache.get(other.get_instance_id(), 0.0))
		# allies
		var ally_power: float = power(g, g, e)
		for ally: Variant in allies:
			ally_power += power(g, ally, e)
		var ratio: float = ally_power / maxf(enemy_power, 1.0)
		if ratio < required and not defend_king:
			# remember closest rejected candidate for diagnostics
			var rej_score := ratio - required
			if not best_rejected.has("score") or rej_score > float(best_rejected.get("score", -999.0)):
				best_rejected = {"target": e, "ratio": ratio, "required": required, "allies": ally_count, "enemy_power": enemy_power, "score": rej_score}
			continue
		var d: float = g_pos.distance_to(epos)
		var proximity: float = 1.0 - clampf((d - g.attack_range) / 240.0, 0.0, 1.0)
		var confidence: float = clampf((ratio - required) / 0.8, 0.0, 1.0)
		var es: float = proximity * (0.30 + 0.90 * confidence) * g._role_aggression() + 0.60 * bounty
		# easy-target bonus: clearly stronger than enemy
		if ratio >= required + 0.4:
			es += 0.15
		if ratio >= required + 1.0:
			es += 0.15
		if ally_count > 0:
			es += 0.05 * float(ally_count)
		if defend_king:
			es = maxf(es, 0.9)
		# commit bias to current target
		if g._attack_target == e and g._attack_commit_cd > 0.0:
			es += 0.10
		if es > best_score:
			best_score = es
			best = {"target": e, "score": es, "ratio": ratio, "required": required, "allies": ally_count, "enemy_power": enemy_power}
	if best.is_empty() and not best_rejected.is_empty():
		best_rejected["rejected"] = true
		return best_rejected
	return best
