extends RefCounted
## Выбор намерения гоблина: гистерезис, commit-окно needs-действий и бонус policy tree.
## Хранит только состояние выбора; оценка кандидатов частично вынесена в
## GoblinCombatPlanner (шаг 10), исполнение — в GoblinActions (шаг 11), остальное в Goblin.


const NEEDS_COMMIT_TIME := 2.5
const NEEDS_SWITCH_MARGIN := 0.08
const WANDER_BASE_SCORE := 0.16
const POLICY_CONFIDENCE_MIN := 0.65
const POLICY_BONUS_MAX := 0.40
const NEEDS_COMMIT_ACTIONS := ["carry", "gold", "eat_food", "stone", "explore", "raid_village", "collect_flag"]
const NEEDS_COMMIT_OVERRIDES := ["attack", "attack_lair", "seek_ally", "carry"]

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
	# 1. Инерция/маржа: не дёргаться, если текущее полезное действие почти не уступает лучшему.
	# Но блуждание — фоновый fallback, а атака/защита/flee — override (они важнее маржи инерции).
	var override_chosen: bool = NEEDS_COMMIT_OVERRIDES.has(chosen) or chosen in ["flee", "defend_king"]
	if not override_chosen and current_choice != "" and current_choice != chosen and by_action.has(current_choice):
		var cur_sc: float = float((by_action[current_choice] as Dictionary).get("score", 0.0))
		var leave_wander: bool = current_choice == "wander" and chosen != "wander"
		if not leave_wander and cur_sc > 0.0 and raw_best_score < cur_sc + NEEDS_SWITCH_MARGIN:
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
## Сырой вес переноски без policy-бонуса: общий для evaluate_needs и контекста PolicyTree.
static func carry_score_raw(g: Variant) -> float:
	if g.king == null or not is_instance_valid(g.king) or not bool(g.king.has_target):
		return 0.0
	# P0: гоблин с мотивацией <=5 не должен участвовать в переноске/эстафете —
	# иначе loyalty/pack-вклад дают кандидата carry и он зацикливает attach/detach на 0.
	if float(g.carry_motivation) <= 5.0:
		return 0.0
	if "_relay_cd" in g and float(g._relay_cd) > 0.0:
		return 0.0
	var motiv: float = clampf(float(g.carry_motivation) / 100.0, 0.0, 1.0)
	var drum_inf: float = g._stimulus_influence("drum")
	var carry_drive: float = motiv * 1.0 + drum_inf * 0.6
	var carry_score: float = carry_drive * g._carry_need_factor()
	if g.king.has_free_slot() and float(g.carry_motivation) > 5.0:
		carry_score = maxf(carry_score, 0.38 + motiv * 0.40)
	if g.goblin_type == g.GoblinType.WARRIOR:
		carry_score *= 0.75
	elif g.goblin_type == g.GoblinType.CARRIER:
		carry_score *= 1.3
	if g.goblin_type == g.GoblinType.ARCHER or g.goblin_type == g.GoblinType.DRUMMER:
		carry_score *= 0.85
	carry_score += float(g.drives.get("loyalty", 0.0)) * 0.10 + float(g.drives.get("pack", 0.0)) * 0.05
	if g._escort_commit_cd > 0.0:
		carry_score *= 0.5
	return carry_score

## Возвращает кандидатов в порядке приоритета; выбор best_action делает вызывающий код.
func evaluate_needs(g: Variant, policy_pref: String) -> Dictionary:
	var out: Array = []
	var motiv: float = clampf(float(g.carry_motivation) / 100.0, 0.0, 1.0)
	var drum_inf: float = g._stimulus_influence("drum")
	# Кнут (id WHIP) больше не даёт мотивации страхом — это теперь сборный флаг.
	var carry_drive_now: float = motiv * 1.0 + drum_inf * 0.6
	var path_locked: bool = float(g._path_fail_cd) > 0.0

	# --- WANDER: явный fallback-кандидат (для телеметрии, гистерезиса и восстановления после path_fail) ---
	var wander_score: float = WANDER_BASE_SCORE
	if path_locked or int(g._path_fail_streak) >= 2:
		wander_score += minf(0.24, 0.06 * float(maxi(2, int(g._path_fail_streak))))
	out.append({"action":"wander","score":wander_score,"reason":"path_fail_recovery" if wander_score > WANDER_BASE_SCORE else "default"})

	# --- CARRY (only when destination/target is designated) ---
	var carry_score: float = 0.0
	if g.king != null and is_instance_valid(g.king) and g.king.has_target:
		carry_score = carry_score_raw(g)
		carry_score += g._policy_bonus_for("carry", 0.25, g.POLICY_BONUS_MAX)
		out.append({"action":"carry","score":carry_score,"reason":"carry_target"})

	# --- Камни для метания: на старте и после трат пеон пополняет запас в безопасной обстановке ---
	var stone_node: Node2D = g._find_nearest_stimulus("stone") if not path_locked and int(g.stones) < 5 else null
	if stone_node != null:
		var near_enemy: Node2D = g._find_nearest_enemy()
		var scared: bool = false
		if near_enemy != null and is_instance_valid(near_enemy):
			var de: float = g.global_position.distance_to(near_enemy.global_position)
			# Не бежим за камнем прямо на врага/под огонь; камень у самого врага тоже опасен.
			if de < 150.0 or (g.global_position.distance_to(stone_node.global_position) < de and de < 210.0):
				scared = true
		if g._king_in_danger() or g._under_attack_now():
			scared = true
		var stone_leash: float = g._personal_leash()
		var stone_home_d: float = stone_node.global_position.distance_to(g._home_pos())
		if stone_home_d <= stone_leash * 2.4:
			var stone_score: float = g._stone_motivation(stone_node, carry_drive_now)
			if stone_home_d > stone_leash * 1.2:
				var t_far: float = clampf((stone_home_d - stone_leash * 1.2) / maxf(stone_leash * 1.2, 1.0), 0.0, 1.0)
				stone_score *= lerpf(1.0, 0.40, t_far)
			if scared:
				stone_score = minf(stone_score, 0.06)
			# Переноска короля важнее пополнения камней, если есть свободный слот и мотивация.
			var king_needs_c: bool = g.king.has_target and g.king.has_free_slot() and float(g.carry_motivation) > 5.0
			if king_needs_c and not scared:
				stone_score = minf(stone_score, carry_score * 0.80)
			stone_score += g._policy_bonus_for("stone", 0.25, g.POLICY_BONUS_MAX)
			if scared:
				stone_score = minf(stone_score, 0.06)
			out.append({"action":"stone","score":stone_score,"reason":"gather_stone","target":stone_node})

	# --- Go eat food (to get carry motivation buff / self care) ---
	# Плавная потребность до 65 мотивации вместо обрыва на 20 и почти нулевого бонуса для не-носильщиков.
	var food_node: Node2D = null if path_locked else g._find_nearest_stimulus("food")
	if food_node != null:
		var dfood: float = g.global_position.distance_to(food_node.global_position)
		var food_reach: float = minf(600.0, maxf(220.0, g._personal_leash() * 1.5))
		var prox_food: float = 1.0 - clampf(dfood / 600.0, 0.0, 1.0)
		var motiv_pct: float = float(g.carry_motivation)
		var food_need: float = clampf((65.0 - motiv_pct) / 65.0, 0.0, 1.0)
		var food_seek: float = 0.0
		if dfood <= food_reach:
			if food_need > 0.0 and prox_food > 0.0:
				var role_food: float = 1.15
				if g.goblin_type == g.GoblinType.GATHERER:
					role_food = 0.85
				elif g.goblin_type != g.GoblinType.CARRIER:
					role_food = 0.95
				food_seek = (0.22 + 0.50 * food_need) * prox_food * role_food
				if not g._free_for_self():
					food_seek *= 0.35
			elif g._free_for_self() and motiv_pct < 85.0 and prox_food > 0.0:
				food_seek = prox_food * 0.22
			food_seek += float(g.drives.get("fatigue", 0.0)) * 0.06
			food_seek += g._policy_bonus_for("eat_food", 0.25, g.POLICY_BONUS_MAX)
		if food_seek > 0.10:
			out.append({"action":"eat_food","score":food_seek,"reason":"food_or_motivation","target":food_node})

	# --- GOLD activities ---
	# Выбираем не «ближайшее» золото, а лучшую цель по всем видимым кучам/приманкам:
	# учитываем дистанцию, поводок (плавное затухание вместо резкого обрыва),
	# роль/характер, занятость других гоблинов и приоритеты безопасности/переноски.
	if not path_locked and g.world != null and g.world.has_method("get_stimuli"):
		var gold_free_self: bool = g._free_for_self()
		var gold_best: Dictionary = evaluate_gold(g, gold_free_self)
		if not gold_best.is_empty():
			out.append(gold_best)

	# --- RALLY to drum position (non-carriers may gather there) ---
	if drum_inf > 0.1 and g.goblin_type == g.GoblinType.WARRIOR and not path_locked:
		var drum_node: Node2D = g._find_nearest_stimulus("drum")
		if drum_node != null:
			var score_rally: float = drum_inf * 0.6 + g._policy_bonus_for("rally", 0.15, 0.30)
			out.append({"action":"rally","score":score_rally,"reason":"drum_rally","target":drum_node})

	# --- Explore reward flag (open to all, first who reaches gets it) ---
	var explore_node: Node2D = null if path_locked else g._find_nearest_stimulus("explore")
	var explore_elig: float = g._explore_eligible() if explore_node != null else 0.0
	if explore_elig > 0.0:
		var dexp: float = g.global_position.distance_to(explore_node.global_position)
		var exp_leash: float = g._personal_leash()
		var effective_range: float = clampf(exp_leash * 2.5, 200.0, 700.0)
		if dexp <= effective_range:
			var reward_mult := 1.0
			if "power" in explore_node: reward_mult += float(explore_node.power) * 0.25
			if "reward_gold" in explore_node: reward_mult += clampf(float(explore_node.reward_gold) / 20.0, 0.0, 0.6)
			# Близость + награда дают самостоятельный вес; допуск eligibility не зануляет его повторно.
			var prox_exp: float = 1.0 - clampf(dexp / effective_range, 0.0, 1.0)
			var elig_factor: float = 0.65 + 0.35 * clampf(explore_elig, 0.0, 1.0)
			var brav_eff: float = g._bravado_effective() if g.has_method("_bravado_effective") else g._bravado()
			var explore_score: float = (0.30 + 0.35 * prox_exp + 0.12 * brav_eff) * reward_mult * elig_factor
			# less tempting when carrying motivation is high and king needs carriers
			if carry_score > 0.4:
				explore_score *= 0.55
			# don't wander into exploration when unsafe
			if not g._free_for_self() and dexp > 120.0:
				explore_score *= 0.15
			var loot_w_ex: float = float(g._profile_weight("loot_weight")) if g.has_method("_profile_weight") else 1.0
			explore_score += float(g.drives.get("greed", 0.0)) * 0.12 * loot_w_ex + float(g.drives.get("bravado", 0.0)) * 0.10 + (1.0 - float(g.drives.get("fear", 0.0))) * 0.04
			if g.has_method("_skill_gold_desire_bonus"):
				explore_score += float(g._skill_gold_desire_bonus()) * 0.8
			if float(g._roam_timer) > 0.0 and dexp < 400.0:
				explore_score *= 1.5
			explore_score += g._policy_bonus_for("explore", 0.25, g.POLICY_BONUS_MAX)
			out.append({"action":"explore","score":explore_score,"reason":"explore_reward","target":explore_node})

	# --- Флаг сбора (StimulusType.WHIP id=3): тактический сбор в безопасной обстановке ---
	var flag_cand: Dictionary = evaluate_collection_flag(g, carry_score, path_locked)
	if not flag_cand.is_empty():
		out.append(flag_cand)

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

## Притяжение к «Флагу сбора»: явный сигнал игрока, но только для здорового и не занятого гоблина.
## Носильщики на носилках сюда не попадают (CARRYING обрабатывается раньше в _decide); если королю
## нужны носильщики — вес флага жёстко ниже carry. Опасный флаг/путь не привлекает.
func evaluate_collection_flag(g: Variant, carry_score: float = 0.0, path_locked: bool = false) -> Dictionary:
	if path_locked:
		return {}
	if ("_flag_revisit_cd" in g) and float(g._flag_revisit_cd) > 0.0:
		return {}
	var flag_node: Node2D = g._find_nearest_stimulus("collection_flag")
	if flag_node == null or not is_instance_valid(flag_node):
		return {}
	if ("taken" in flag_node) and bool(flag_node.taken):
		return {}
	var reason: String = "collection_flag"
	var hp_r: float = float(g.hp) / float(maxi(1, int(g.max_hp)))
	var ne: Node2D = g._find_nearest_enemy()
	var enemy_d: float = 9999.0
	if ne != null and is_instance_valid(ne):
		enemy_d = g.global_position.distance_to(ne.global_position)
	var flag_unsafe: bool = bool(g._flag_node_unsafe(flag_node.global_position)) if g.has_method("_flag_node_unsafe") else false
	var low_score: bool = flag_unsafe or hp_r < 0.45 or enemy_d < 170.0 or g._king_in_danger() or g._under_attack_now()
	if flag_unsafe:
		reason = "flag_dangerous"
	elif low_score:
		reason = "flag_unsafe_self"
	var d: float = g.global_position.distance_to(flag_node.global_position)
	if d > 900.0:
		return {}
	var sc: float = 0.05
	if not low_score:
		var prox: float = 1.0 - clampf(d / 900.0, 0.0, 1.0)
		var brav_cf: float = g._bravado_effective() if g.has_method("_bravado_effective") else g._bravado()
		sc = (0.48 + 0.30 * prox) * (0.92 + 0.16 * brav_cf) \
			+ float(g.drives.get("loyalty", 0.0)) * 0.06 + float(g.drives.get("pack", 0.0)) * 0.04
		if g.personality == "coward":
			sc *= 0.90
		elif g.personality == "brave":
			sc *= 1.05
		if not g._free_for_self():
			# Королю нужны носильщики или гоблин занят — флаг не отрывает от более важного дела.
			sc = minf(sc * 0.30, minf(0.24, maxf(0.05, carry_score * 0.55)))
		sc += g._policy_bonus_for("collect_flag", 0.25, g.POLICY_BONUS_MAX)
	if low_score:
		sc = minf(sc, 0.05)
	return {"action":"collect_flag","score":sc,"reason":reason,"target":flag_node}

## Безопасность для сбора золота: под боем/ранен/враг рядом/король в опасности
## гоблин не отвлекается на золото. Это не «запрет» действия, а сильное подавление:
## кандидат остаётся в телеметрии с низким весом, но никогда не перебивает wander.
func _gold_safety_blocked(g: Variant) -> bool:
	if g.king == null or not is_instance_valid(g.king):
		return true
	if g.state in [g.State.CARRYING, g.State.FLEEING, g.State.HEALING, g.State.ATTACKING, g.State.LOOTING]:
		return true
	# GUARDING блокирует золото только пока гоблин реально сопровождает идущего короля.
	if g.state == g.State.GUARDING and g._should_escort_king():
		return true
	if g._king_in_danger():
		return true
	if float(g.hp) / float(maxi(1, int(g.max_hp))) < 0.40:
		return true
	var e: Variant = g._find_nearest_enemy()
	if e != null and is_instance_valid(e) and g.global_position.distance_to(e.global_position) < 150.0:
		return true
	return false

## Кучу уже забрал более близкий союзник? Тогда не дублируем забег (экономия ног),
## но если куча одна — штраф мягкий и она всё равно может быть выбрана.
func _gold_claimed_by_other(g: Variant, s: Variant) -> bool:
	if g.world == null or not g.world.has_method("get_goblins"):
		return false
	if not (s is Node2D):
		return false
	var pos_s: Vector2 = (s as Node2D).global_position
	var my_d: float = g.global_position.distance_to(pos_s)
	var my_id: int = _stable_uid(g)
	for other: Variant in g.world.get_goblins():
		if other == g or not is_instance_valid(other):
			continue
		if not ("_gather_target" in other) or other._gather_target != s:
			continue
		if not ("_current_choice" in other) or str(other._current_choice) != "gold":
			continue
		if "alive" in other and not bool(other.alive):
			continue
		var od: float = (other as Node2D).global_position.distance_to(pos_s)
		if od < my_d - 8.0 or (absf(od - my_d) <= 8.0 and _stable_uid(other) < my_id):
			return true
	return false

## Стабильный id гоблина (не зависит от instance_id/порядка узлов); fallback — instance_id.
static func _stable_uid(n: Variant) -> int:
	if "stable_id" in n and int(n.stable_id) >= 0:
		return int(n.stable_id)
	return int(n.get_instance_id())

## Оценка всех видимых куч золота/приманок. Возвращает лучшего кандидата action="gold"
## или пустой словарь, если золота в пределах досягаемости нет.
func evaluate_gold(g: Variant, free_self: bool) -> Dictionary:
	var raw: Array = g.world.get_stimuli("gold")
	if raw.is_empty():
		return {}
	var leash: float = g._personal_leash()
	var home_pos: Vector2 = g._home_pos()
	# Золото можно собрать чуть дальше обычного поводка (до 2.2×), с плавным
	# затуханием к краю: drop из-под убитого врага не теряется, но за 2.2×
	# гоблин не уходит (инвариант «жизнь у короля/стоянки» сохраняется).
	var reach: float = maxf(leash * 2.2, 220.0)
	var blocked: bool = _gold_safety_blocked(g)
	var king: Variant = g.king
	var king_needs_carrier: bool = king != null and is_instance_valid(king) \
		and ("has_target" in king) and bool(king.has_target) \
		and king.has_free_slot() and float(g.carry_motivation) > 5.0
	var best: Dictionary = {}
	var best_score: float = -1.0
	for s: Variant in raw:
		if not is_instance_valid(s) or not (s is Node2D):
			continue
		if "taken" in s and bool(s.taken):
			continue
		# StubWorld в тестах может отдавать весь список стимулов без фильтра по типу.
		if "stimulus_type" in s and int(s.stimulus_type) != 0: # StimulusType.GOLD == 0
			continue
		var gold_pos: Vector2 = (s as Node2D).global_position
		var d: float = g.global_position.distance_to(gold_pos)
		var prox: float = 1.0 - clampf(d / 600.0, 0.0, 1.0)
		if prox <= 0.0:
			continue
		var home_d: float = gold_pos.distance_to(home_pos)
		if home_d > reach:
			continue
		var home_factor: float = 1.0
		if home_d > leash * 1.2:
			var t_home: float = clampf((home_d - leash * 1.2) / maxf(reach - leash * 1.2, 1.0), 0.0, 1.0)
			home_factor = lerpf(0.85, 0.55, t_home)
		# Золото — заметный приоритет для свободного гоблина (мотивация собирать в казну).
		var sc: float = prox * 1.25 * home_factor
		var is_lure: bool = ("is_lure" in s) and bool(s.is_lure)
		if is_lure:
			# Приманка игрока (G) — явный сигнал «иди сюда»: выше обычной кучи.
			sc *= 1.22
		# Роли: собиратель — лучший добытчик, воин/барабанщик/носильщик менее склонны.
		match int(g.goblin_type):
			3: # GATHERER
				sc *= 1.35
			2: # WARRIOR
				sc *= 0.55
			1: # CARRIER
				sc *= 0.90
			4: # ARCHER
				sc *= 0.95
			5: # DRUMMER
				sc *= 0.80
			_:
				sc *= 1.0
		# Характер: жадный любит золото, трусливый менее склонен отходить за ним.
		if g.personality == "greedy":
			sc *= 1.35
		elif g.personality == "coward":
			sc *= 0.85
		# Приоритеты: при опасности золото ниже wander; при нужде короля в носильщиках —
		# заметно ниже carry, но не исчезает из телеметрии.
		if blocked:
			sc *= 0.08
		elif not free_self:
			if king_needs_carrier:
				sc *= 0.35
			else:
				sc *= 0.55
		var loot_w_g: float = float(g._profile_weight("loot_weight")) if g.has_method("_profile_weight") else 1.0
		sc += float(g.drives.get("greed", 0.0)) * 0.22 * loot_w_g
		if not is_lure and g.has_method("_skill_gold_desire_bonus"):
			sc += float(g._skill_gold_desire_bonus())
		sc += g._policy_bonus_for("gold", 0.25, g.POLICY_BONUS_MAX)
		# Уже идёт к этой куче — небольшой бонус удержания цели.
		if ("_gather_target" in g) and g._gather_target == s:
			sc += 0.06
		# Конкуренция за одну кучу: более близкий союзник уже идёт — уступаем.
		if _gold_claimed_by_other(g, s):
			sc *= 0.65
		if blocked:
			sc = minf(sc, 0.05)
		elif not free_self:
			sc = minf(sc, 0.30 if king_needs_carrier else 0.42)
		if sc > best_score:
			best_score = sc
			best = {
				"action": "gold", "score": sc, "reason": "gold_nearby",
				"target": s, "dist": d, "home_dist": home_d, "lure": is_lure,
			}
	return best

## Экспедиция (консервативно): ключ/клетка рядом с королём, в личном поводке, без угрозы.
func evaluate_expedition(g: Variant, path_locked: bool = false) -> Dictionary:
	if path_locked or float(g._path_fail_cd) > 0.0:
		return {}
	if g.world == null or not ("expedition" in g.world):
		return {}
	var exp: Variant = g.world.expedition
	if exp == null or not is_instance_valid(exp):
		return {}
	if not ("key_points" in exp) or not ("cages" in exp):
		return {}
	if g.king == null or not is_instance_valid(g.king):
		return {}
	if not g._free_for_self():
		return {}
	if g._king_in_danger():
		return {}
	if float(g.hp) / float(maxi(1, int(g.max_hp))) < 0.60:
		return {}
	var ne: Node2D = g._find_nearest_enemy()
	if ne != null and is_instance_valid(ne) and g.global_position.distance_to(ne.global_position) < 180.0:
		return {}
	var king_pos: Vector2 = g.king.global_position
	var king_moving: bool = ("has_target" in g.king) and bool(g.king.has_target) and g.king.has_method("can_move") and g.king.can_move()
	if king_moving and g.global_position.distance_to(king_pos) > 160.0:
		return {}
	var leash: float = g._personal_leash()
	var best: Dictionary = {}
	var best_score: float = 0.0
	for i in range(exp.key_points.size()):
		var kp_d: Dictionary = exp.key_points[i]
		if bool(kp_d.get("taken", false)):
			continue
		var kp: Vector2 = kp_d["pos"]
		var d_k: float = g.global_position.distance_to(kp)
		if d_k > leash * (1.2 if king_moving else 1.4) or kp.distance_to(king_pos) > 620.0:
			continue
		if _exp_enemy_near(g, kp, 160.0):
			continue
		var sc_k: float = 0.42 + 0.26 * (1.0 - clampf(d_k / maxf(leash, 1.0), 0.0, 1.0))
		sc_k += g._policy_bonus_for("collect_key", 0.25, g.POLICY_BONUS_MAX)
		if sc_k > best_score:
			best_score = sc_k
			best = {"action": "collect_key", "score": sc_k, "reason": "expedition_key", "pos": kp, "index": i}
	for i in range(exp.cages.size()):
		var cg: Dictionary = exp.cages[i]
		if bool(cg.get("taken", false)):
			continue
		var cp: Vector2 = cg["pos"]
		var d_c: float = g.global_position.distance_to(cp)
		if d_c > leash * (1.2 if king_moving else 1.4) or cp.distance_to(king_pos) > 620.0:
			continue
		if _exp_enemy_near(g, cp, 170.0):
			continue
		var sc_c: float = 0.36 + 0.24 * (1.0 - clampf(d_c / maxf(leash, 1.0), 0.0, 1.0))
		sc_c += g._policy_bonus_for("rescue_cage", 0.25, g.POLICY_BONUS_MAX)
		if sc_c > best_score:
			best_score = sc_c
			best = {"action": "rescue_cage", "score": sc_c, "reason": "expedition_cage", "pos": cp, "index": i}
	return best

func _exp_enemy_near(g: Variant, pos: Vector2, radius: float) -> bool:
	if g.world == null or not g.world.has_method("get_enemies"):
		return false
	for e: Variant in g.world.get_enemies():
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if "alive" in e and not bool(e.alive):
			continue
		if ("neutral" in e) and bool(e.neutral) and not (("provoked" in e) and bool(e.provoked)):
			continue
		if ("state" in e) and int(e.state) in [2, 7, 9]: # SLEEP, RETURN_HOME, RETREAT
			continue
		if pos.distance_to((e as Node2D).global_position) <= radius:
			return true
	return false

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
		var pack_score: float = 0.08 + float(g.drives.get("pack", 0.0)) * 0.14
		# Не раздуваем цепочку «бежать за блуждающим лидером» выше реальных ресурсов рядом.
		if "_current_choice" in g._pack_leader and str(g._pack_leader._current_choice) in ["wander", "follow_pack", "idle"]:
			pack_score *= 0.65
		if ld > 200.0:
			pack_score *= 0.6
		pack_score += g._policy_bonus_for("follow_pack", 0.15, 0.30)
		out.append({"action":"follow_pack","score":pack_score,"reason":"pack_follow","target":g._pack_leader})
	return out
