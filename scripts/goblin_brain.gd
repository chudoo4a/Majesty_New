extends RefCounted
## Выбор намерения гоблина: гистерезис, commit-окно needs-действий и бонус policy tree.
## Хранит только состояние выбора; оценка кандидатов и исполнение остаются в Goblin.

class_name GoblinBrain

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
