extends RefCounted
## Выбор намерения гоблина: гистерезис, commit-окно needs-действий и бонус policy tree.
## Хранит только состояние выбора; оценка кандидатов и исполнение остаются в Goblin.


const NEEDS_COMMIT_TIME := 2.5
const NEEDS_SWITCH_MARGIN := 0.05
const POLICY_CONFIDENCE_MIN := 0.65
const POLICY_BONUS_MAX := 0.40
const NEEDS_COMMIT_ACTIONS := ["carry", "gold", "eat_food", "stone", "explore", "raid_village"]
const NEEDS_COMMIT_OVERRIDES := ["attack", "attack_lair", "seek_ally"]

var current_choice: String = ""
var needs_commit_action: String = ""
var needs_commit_cd: float = 0.0
var decide_policy_action: String = ""
var decide_policy_confidence: float = 0.0

func tick(delta: float) -> void:
	needs_commit_cd = maxf(0.0, needs_commit_cd - delta)
	if needs_commit_cd <= 0.0 and needs_commit_action != "":
		needs_commit_action = ""

func is_needs_commit_action(action: String) -> bool:
	return NEEDS_COMMIT_ACTIONS.has(action)

func policy_bonus_for(action: String, base: float = 0.25, max_bonus: float = POLICY_BONUS_MAX) -> float:
	if decide_policy_action == "" or decide_policy_action != action:
		return 0.0
	if decide_policy_confidence < POLICY_CONFIDENCE_MIN:
		return 0.0
	var t: float = clampf((decide_policy_confidence - POLICY_CONFIDENCE_MIN) / maxf(0.001, 1.0 - POLICY_CONFIDENCE_MIN), 0.0, 1.0)
	return clampf(base + (max_bonus - base) * t, 0.0, POLICY_BONUS_MAX)

func pick_action_with_hysteresis(candidates: Array, raw_best_action: String, raw_best_score: float) -> Dictionary:
	var by_action: Dictionary = {}
	for c: Variant in candidates:
		if not (c is Dictionary):
			continue
		var cd: Dictionary = c
		var a: String = str(cd.get("action", ""))
		if a == "" or a.ends_with("_rejected"):
			continue
		var sc: float = float(cd.get("score", 0.0))
		if not by_action.has(a) or sc > float((by_action[a] as Dictionary).get("score", 0.0)):
			by_action[a] = cd
	var chosen: String = raw_best_action
	var chosen_score: float = raw_best_score
	if by_action.has(chosen):
		chosen_score = float((by_action[chosen] as Dictionary).get("score", chosen_score))
	# 1. Инерция/маржа: не дёргаться, если текущее действие почти не уступает лучшему.
	if current_choice != "" and current_choice != chosen and by_action.has(current_choice):
		var cur_sc: float = float((by_action[current_choice] as Dictionary).get("score", 0.0))
		if cur_sc > 0.0 and raw_best_score < cur_sc + NEEDS_SWITCH_MARGIN:
			chosen = current_choice
			chosen_score = cur_sc
	# 2. Commit-окно needs-действий: не переключаться, кроме override (атака/защита/помощь).
	if needs_commit_cd > 0.0 and needs_commit_action != "" and chosen != needs_commit_action and by_action.has(needs_commit_action):
		var commit_sc: float = float((by_action[needs_commit_action] as Dictionary).get("score", 0.0))
		var override_now: bool = NEEDS_COMMIT_OVERRIDES.has(chosen) or chosen == "flee" or chosen == "defend_king"
		if commit_sc > 0.0 and not override_now:
			chosen = needs_commit_action
			chosen_score = commit_sc
	var res: Dictionary = {"action": chosen, "score": chosen_score}
	if by_action.has(chosen):
		res["candidate"] = by_action[chosen]
	return res

## Оценка потребностей/ресурсов: переноска, камни, еда, золото, барабан, разведка, грабёж.
## Возвращает кандидатов в порядке приоритета; выбор best_action делает вызывающий код.
func evaluate_needs(g: Variant, policy_pref: String) -> Dictionary:
	var out: Array = []
	var motiv: float = clampf(float(g.carry_motivation) / 100.0, 0.0, 1.0)
	var drum_inf: float = g._stimulus_influence("drum")
	var whip_inf: float = g._stimulus_influence("whip")
	var carry_drive_now: float = motiv * 1.0 + drum_inf * 0.6 + whip_inf * 0.8
	var gold_node: Node2D = g._find_nearest_stimulus("gold")
	var gold_inf: float = 0.0
	if gold_node != null:
		var d: float = g.global_position.distance_to(gold_node.global_position)
		gold_inf = (1.0 - clampf(d / 500.0, 0.0, 1.0))
	var path_locked: bool = float(g._path_fail_cd) > 0.0

	# --- CARRY (only when destination/target is designated) ---
	var carry_score: float = 0.0
	if g.king.has_target:
		var carry_drive: float = motiv * 1.0 + drum_inf * 0.6 + whip_inf * 0.8
		carry_score = carry_drive * g._carry_need_factor()
		if g.king.has_free_slot() and float(g.carry_motivation) > 5.0:
			carry_score = maxf(carry_score, 0.35 + motiv * 0.4)
		if g.goblin_type == g.GoblinType.WARRIOR:
			carry_score *= 0.75
		elif g.goblin_type == g.GoblinType.CARRIER:
			carry_score *= 1.3
		if g.goblin_type == g.GoblinType.ARCHER or g.goblin_type == g.GoblinType.DRUMMER:
			carry_score *= 0.85
		carry_score += float(g.drives.get("loyalty", 0.0)) * 0.10 + float(g.drives.get("pack", 0.0)) * 0.05
		if g._escort_commit_cd > 0.0:
			carry_score *= 0.5
		carry_score += g._policy_bonus_for("carry", 0.25, g.POLICY_BONUS_MAX)
		out.append({"action":"carry","score":carry_score,"reason":"carry_target"})

	# --- Pick up stone if not scared by enemies (обычный ресурс, не главная цель) ---
	var stone_node: Node2D = g._find_nearest_stimulus("stone")
	if stone_node != null and int(g.stones) < 5 and not path_locked:
		var near_enemy: Node2D = g._find_nearest_enemy()
		var scared: bool = false
		if near_enemy != null and is_instance_valid(near_enemy):
			var de: float = g.global_position.distance_to(near_enemy.global_position)
			scared = de < 90.0 and float(g.hp) / float(maxi(1, int(g.max_hp))) < 0.5
		if not scared:
			var stone_leash: float = g._personal_leash()
			var stone_home_d: float = stone_node.global_position.distance_to(g._home_pos())
			if stone_home_d <= stone_leash * 2.2:
				var stone_score: float = g._stone_motivation(stone_node, carry_drive_now)
				stone_score += g._policy_bonus_for("stone", 0.25, g.POLICY_BONUS_MAX)
				if stone_home_d > stone_leash * 1.2:
					stone_score *= 0.15
				out.append({"action":"stone","score":stone_score,"reason":"gather_stone","target":stone_node})

	# --- Go eat food (to get carry motivation buff / self care) ---
	var food_node: Node2D = g._find_nearest_stimulus("food")
	if food_node != null and not path_locked:
		var dfood: float = g.global_position.distance_to(food_node.global_position)
		var food_seek: float = 0.0
		if float(g.carry_motivation) < 20.0:
			food_seek = (1.0 - clampf(dfood / 450.0, 0.0, 1.0))
			if g.goblin_type == g.GoblinType.CARRIER:
				food_seek *= 0.9
			elif g.goblin_type == g.GoblinType.GATHERER:
				food_seek *= 0.3
			else:
				food_seek *= 0.2
		# idle goblins may also grab food to be ready
		if g._free_for_self() and float(g.carry_motivation) < 60.0:
			food_seek = maxf(food_seek, (1.0 - clampf(dfood / 600.0, 0.0, 1.0)) * 0.35)
		food_seek += float(g.drives.get("hunger", 0.0)) * 0.25 + float(g.drives.get("fatigue", 0.0)) * 0.15
		food_seek += g._policy_bonus_for("eat_food", 0.25, g.POLICY_BONUS_MAX)
		out.append({"action":"eat_food","score":food_seek,"reason":"food_or_motivation","target":food_node})

	# --- GOLD activities ---
	if gold_node != null and not path_locked:
		var gold_leash: float = g._personal_leash()
		var gold_home_d: float = gold_node.global_position.distance_to(g._home_pos())
		if gold_home_d <= gold_leash * 2.2:
			var score_gold2: float = gold_inf * (0.9 if carry_drive_now < 0.2 else 0.15)
			if g.goblin_type == g.GoblinType.WARRIOR:
				score_gold2 = gold_inf * 0.45
			if g._free_for_self():
				score_gold2 = maxf(score_gold2, gold_inf * 0.75)
			if not g._free_for_self() and gold_node != null and g.global_position.distance_to(gold_node.global_position) > 120.0:
				score_gold2 *= 0.2
			if g.personality == "greedy": score_gold2 *= 1.35
			score_gold2 += float(g.drives.get("greed", 0.0)) * 0.20
			score_gold2 += g._policy_bonus_for("gold", 0.25, g.POLICY_BONUS_MAX)
			if gold_home_d > gold_leash * 1.2:
				score_gold2 *= 0.15
			out.append({"action":"gold","score":score_gold2,"reason":"gold_nearby","target":gold_node})

	# --- RALLY to drum position (non-carriers may gather there) ---
	if drum_inf > 0.1 and g.goblin_type == g.GoblinType.WARRIOR and not path_locked:
		var drum_node: Node2D = g._find_nearest_stimulus("drum")
		if drum_node != null:
			var score_rally: float = drum_inf * 0.6
			out.append({"action":"rally","score":score_rally,"reason":"drum_rally","target":drum_node})

	# --- Explore reward flag (open to all, first who reaches gets it) ---
	var explore_node: Node2D = g._find_nearest_stimulus("explore")
	var explore_elig: float = g._explore_eligible()
	if explore_node != null and not path_locked and explore_elig > 0.0:
		var dexp: float = g.global_position.distance_to(explore_node.global_position)
		var exp_leash: float = g._personal_leash()
		var effective_range: float = clampf(exp_leash * 2.5, 200.0, 700.0)
		var reward_mult := 1.0
		if "power" in explore_node: reward_mult += float(explore_node.power) * 0.25
		if "reward_gold" in explore_node: reward_mult += clampf(float(explore_node.reward_gold) / 20.0, 0.0, 0.6)
		var explore_score: float = (1.0 - clampf(dexp / effective_range, 0.0, 1.0)) * (0.35 + 0.20 * g._bravado()) * reward_mult
		# less tempting when carrying motivation is high and king needs carriers
		if carry_score > 0.4:
			explore_score *= 0.5
		# don't wander into exploration when unsafe
		if not g._free_for_self() and dexp > 120.0:
			explore_score *= 0.1
		explore_score += float(g.drives.get("greed", 0.0)) * 0.15 + float(g.drives.get("bravado", 0.0)) * 0.10 + (1.0 - float(g.drives.get("fear", 0.0))) * 0.05
		explore_score *= explore_elig
		if float(g._roam_timer) > 0.0 and dexp < 400.0:
			explore_score *= 1.5
		explore_score += g._policy_bonus_for("explore", 0.25, g.POLICY_BONUS_MAX)
		out.append({"action":"explore","score":explore_score,"reason":"explore_reward","target":explore_node})

	# --- Грабёж деревни (P0): по метке «награда за грабёж» или по жадности ---
	var raid_cand_reason: String = ""
	if not g._under_attack_now():
		var raid_cand: Dictionary = g._find_raid_candidate()
		if not raid_cand.is_empty():
			var raid_score: float = float(raid_cand.get("score", 0.0))
			raid_cand_reason = str(raid_cand.get("reason", ""))
			var raid_policy_bonus: float = g._policy_bonus_for("raid_village", 0.25, g.POLICY_BONUS_MAX)
			if raid_policy_bonus > 0.0:
				raid_score += raid_policy_bonus
			if policy_pref == "flee" or policy_pref == "carry" or policy_pref == "attack_lair" or policy_pref == "attack":
				raid_score *= 0.45
			out.append({"action":"raid_village","score":raid_score,"reason":str(raid_cand.get("reason","village_loot")),"ratio":float(raid_cand.get("ratio",0.0)),"required":float(raid_cand.get("required",0.6)),"village":raid_cand.get("village", null),"loot_target":raid_cand.get("target", {})})
	return {"candidates": out, "raid_reason": raid_cand_reason}

## Социальные действия: лучник-одиночка, барабанщик у воина, стая.
func evaluate_social(g: Variant) -> Array:
	var out: Array = []
	if g.goblin_type == g.GoblinType.ARCHER and g.state not in [g.State.CARRYING, g.State.FLEEING, g.State.HEALING]:
		var ne_arc: Node2D = g._find_nearest_enemy()
		if ne_arc != null and is_instance_valid(ne_arc) and g.global_position.distance_to(ne_arc.global_position) < g.ARCHER_SOLO_DANGER_DIST:
			var ally: Node2D = g._find_nearest_ally(320.0)
			if ally != null:
				var ad: float = g.global_position.distance_to(ally.global_position)
				var seek_score: float = 0.55 + 0.25 * (1.0 - clampf(ad / 320.0, 0.0, 1.0))
				seek_score += g._policy_bonus_for("seek_ally", 0.15, 0.30)
				out.append({"action":"seek_ally","score":seek_score,"reason":"archer_seek_shield","target":ally})
	if g._drummer_follow_needed():
		var wd: float = g.global_position.distance_to((g._assigned_warrior as Node2D).global_position)
		var follow_score: float = 0.30 + 0.25 * (1.0 - clampf(wd / 300.0, 0.0, 1.0))
		if "state" in g._assigned_warrior and int(g._assigned_warrior.state) == int(g.State.ATTACKING):
			follow_score += 0.15
		follow_score += g._policy_bonus_for("follow_warrior", 0.15, 0.30)
		out.append({"action":"follow_warrior","score":follow_score,"reason":"drum_support","target":g._assigned_warrior})
	if g.goblin_type != g.GoblinType.ARCHER and g.goblin_type != g.GoblinType.DRUMMER and g._pack_follow_needed():
		var ld: float = g.global_position.distance_to((g._pack_leader as Node2D).global_position)
		var pack_score: float = 0.12 + float(g.drives.get("pack", 0.0)) * 0.22
		if ld > 200.0:
			pack_score *= 0.6
		pack_score += g._policy_bonus_for("follow_pack", 0.15, 0.30)
		out.append({"action":"follow_pack","score":pack_score,"reason":"pack_follow","target":g._pack_leader})
	return out
