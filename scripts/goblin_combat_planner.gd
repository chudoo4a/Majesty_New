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
		required = maxf(0.45, required * 0.55)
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

static func bounty_bonus_for_target(g: Variant, target: Node, ctx: RefCounted = null) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var stims: Array = []
	if ctx != null and ctx.active:
		stims = ctx.stimuli(g, "bounty")
	elif g.world != null and g.world.has_method("get_stimuli"):
		stims = g.world.get_stimuli("bounty")
	else:
		return 0.0
	return bounty_bonus_for_target_list(g, target, stims)

static func bounty_bonus_for_target_list(g: Variant, target: Node, bounty_stims: Array) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var target_lair_id: int = -1
	if "lair_id" in target and not ("enemy_type" in target):
		target_lair_id = int(target.lair_id)
	for s: Variant in bounty_stims:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		# P0: бесплатные PackRaid-метки не дают права на штурм логова.
		if s.has_meta("pack_raid") and bool(s.get_meta("pack_raid")):
			continue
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

static func has_lair_bounty(g: Variant, lair_id: int = -1, ctx: RefCounted = null) -> bool:
	if lair_id == -2 or g.world == null:
		return false
	var stims: Array = []
	if ctx != null and ctx.active:
		stims = ctx.stimuli(g, "bounty")
	elif g.world.has_method("get_stimuli"):
		stims = g.world.get_stimuli("bounty")
	else:
		return false
	for s: Variant in stims:
		if not is_instance_valid(s) or ("taken" in s and s.taken):
			continue
		if s.has_meta("pack_raid") and bool(s.get_meta("pack_raid")):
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

static func best_lair_attack_plan(g: Variant, ctx: RefCounted = null) -> Dictionary:
	if g.world == null or not g.world.has_method("get_lairs"):
		return {}
	var g_pos: Vector2 = g.global_position
	var king_pos: Vector2 = g.king.global_position if g.king != null and is_instance_valid(g.king) else g_pos
	var best: Dictionary = {}
	var best_rejected: Dictionary = {}
	var use_ctx: bool = ctx != null and ctx.active
	var bounty_stims: Array = ctx.stimuli(g, "bounty") if use_ctx else (g.world.get_stimuli("bounty") if g.world.has_method("get_stimuli") else [])
	var all_enemies: Array = ctx.enemies(g) if use_ctx else g.world.get_enemies()
	var all_goblins: Array = ctx.goblins(g) if use_ctx else g.world.get_goblins()
	var all_lairs: Array = ctx.lairs(g) if use_ctx else g.world.get_lairs()
	for l: Variant in all_lairs:
		if not is_instance_valid(l) or not l.alive: continue
		if g._unreachable_stimuli.has(int(l.get_instance_id())): continue
		if g.map != null and g.map.has_method("same_component") and not g.map.same_component(g_pos, l.global_position) and not g.map.same_component(king_pos, l.global_position):
			continue
		var bonus: float = bounty_bonus_for_target_list(g, l, bounty_stims)
		if bonus <= 0.0: continue
		var d_me: float = g_pos.distance_to(l.global_position)
		var d_king: float = king_pos.distance_to(l.global_position)
		if d_me > g.AGGRO_SEE_RADIUS * 2.4 and d_king > 600.0:
			continue
		# Сила логова: привязанные/временные защитники вокруг + прочность и укрепление логова.
		var reinforcement_bonus: float = float(int(l.get("reinforcement"))) * 12.0 if ("reinforcement" in l) else 0.0
		var enemy_power: float = maxf(18.0, float(l.hp) * 0.20) + reinforcement_bonus
		for e: Variant in all_enemies:
			if not is_instance_valid(e): continue
			if "alive" in e and not e.alive: continue
			if ("state" in e) and int(e.state) in [7, 9]:
				continue
			if "lair_id" in e and int(e.lair_id) == int(l.lair_id) and l.global_position.distance_to(e.global_position) <= 360.0:
				enemy_power += power(g, e, g)
		var ally_power: float = power(g, g, l)
		var ally_count: int = 0
		for ally: Variant in all_goblins:
			if ally_count >= g.MAX_ALLY_COUNT: break
			if not g._ally_ready(ally): continue
			if ally.global_position.distance_to(g_pos) > g.ALLY_JOIN_RADIUS:
				continue
			ally_power += power(g, ally, l)
			ally_count += 1
		# Горизонт 3/A: порог штурма логова 1.0 -> 0.8 (скидка 20% по метке-награде за логово).
		var required: float = calc_required_attack_ratio(0.8, false)
		var ratio: float = ally_power / maxf(enemy_power, 1.0)
		if ratio < required:
			var rej_score := ratio - required
			if not best_rejected.has("score") or rej_score > float(best_rejected.get("score", -999.0)):
				best_rejected = {"target": l, "ratio": ratio, "required": required, "allies": ally_count, "enemy_power": enemy_power, "score": rej_score, "rejected": true}
			continue
		var proximity: float = 1.0 - clampf((d_me - g.attack_range) / 500.0, 0.0, 1.0)
		var confidence: float = clampf((ratio - required) / 0.8, 0.0, 1.0)
		var ls: float = proximity * (0.30 + 0.90 * confidence) * g._role_aggression() + 0.60 + ally_count * 0.05
		# Горизонт 3/A: лидер штурма — если рядом готовый воин не ниже по уровню, идём дружнее.
		var leader_present: bool = false
		for ally_l: Variant in all_goblins:
			if not is_instance_valid(ally_l) or ally_l == g:
				continue
			if not g._ally_ready(ally_l):
				continue
			if ally_l.global_position.distance_to(g_pos) > g.ALLY_JOIN_RADIUS:
				continue
			if int(ally_l.goblin_type) == int(g.GoblinType.WARRIOR) and int(ally_l.level) >= int(g.level):
				leader_present = true
				break
		if leader_present:
			ls += 0.10
		if ls > float(best.get("score", -999.0)):
			best = {"target": l, "score": ls, "ratio": ratio, "required": required, "allies": ally_count, "enemy_power": enemy_power, "leader": leader_present}
	if best.is_empty() and not best_rejected.is_empty():
		return best_rejected
	return best

static func _enemy_power(g: Node, enemy: Node, cache: Dictionary) -> float:
	if not cache.has(enemy):
		cache[enemy] = power(g, enemy, g)
	return cache[enemy]

static func best_attack_plan(g: Variant, defend_king: bool, ctx: RefCounted = null) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -999.0
	var best_rejected: Dictionary = {}
	if g.world == null:
		return best
	var use_ctx: bool = ctx != null and ctx.active
	var all_targets: Array = ctx.hostile_targets(g) if use_ctx else g._hostile_targets()
	if all_targets.is_empty():
		return best
	var g_pos: Vector2 = g.global_position
	var king_pos: Vector2 = g.king.global_position if g.king != null and is_instance_valid(g.king) else g_pos
	var king_attacker: Variant = null
	if g.king != null and is_instance_valid(g.king) and ("last_attacker" in g.king):
		var la: Variant = g.king.last_attacker
		if la != null and is_instance_valid(la):
			king_attacker = la
	# Даже недоступная цель может усиливать группу рядом с доступной.
	var alive_targets: Array = []
	var candidates: Array = []
	var check_path: bool = g.map != null and g.map.has_method("same_component")
	for e: Variant in all_targets:
		if not is_instance_valid(e) or ("alive" in e and not e.alive):
			continue
		alive_targets.append(e)
		var pos := (e as Node2D).global_position
		if defend_king:
			# P1: защищаем короля только от реальной близкой угрозы (или от того, кто только что его ударил).
			if king_pos.distance_to(pos) > 260.0 and e != king_attacker:
				continue
		else:
			if g_pos.distance_to(pos) > g.AGGRO_SEE_RADIUS:
				continue
			if g._is_enemy_returning(e):
				continue
		if check_path and not g.map.same_component(g_pos, pos):
			continue
		candidates.append(e)
	if candidates.is_empty():
		return best
	var allies: Array = []
	if use_ctx:
		for ally: Variant in ctx.goblins(g):
			if allies.size() >= g.MAX_ALLY_COUNT:
				break
			if g._ally_ready(ally) and ally.global_position.distance_to(g_pos) <= g.ALLY_JOIN_RADIUS:
				allies.append(ally)
	elif g.world.has_method("get_goblins"):
		for ally: Variant in g.world.get_goblins():
			if allies.size() >= g.MAX_ALLY_COUNT:
				break
			if g._ally_ready(ally) and ally.global_position.distance_to(g_pos) <= g.ALLY_JOIN_RADIUS:
				allies.append(ally)
	var ally_count := allies.size()
	var bounty_stims: Array = ctx.stimuli(g, "bounty") if use_ctx else (g.world.get_stimuli("bounty") if g.world.has_method("get_stimuli") else [])
	var pack_r2: float = g.PACK_RADIUS * g.PACK_RADIUS
	var pack_cell: float = maxf(1.0, float(g.PACK_RADIUS))
	# Пространственные корзины для силы пачки: вместо O(T²) проверяем только 3×3 соседних ячеек,
	# но индексы суммируем в исходном порядке alive_targets, чтобы сохранить порядок сложения.
	var pack_buckets: Dictionary = {}
	for ti in range(alive_targets.size()):
		var at: Variant = alive_targets[ti]
		if not is_instance_valid(at):
			continue
		var ap: Vector2 = (at as Node2D).global_position
		var bc := Vector2i(floori(ap.x / pack_cell), floori(ap.y / pack_cell))
		if not pack_buckets.has(bc):
			pack_buckets[bc] = []
		(pack_buckets[bc] as Array).append(ti)
	# Сила зависит от конкретного гоблина и текущих HP. Кэш живёт одно решение.
	var power_cache := {}
	for e: Variant in candidates:
		if not is_instance_valid(e): continue
		if g._unreachable_stimuli.has(int(e.get_instance_id())): continue
		# per-target bounty
		var bounty: float = 0.0
		if not defend_king and bounty_bonus_for_target_list(g, e, bounty_stims) > 0.0:
			bounty = 1.0
		var required: float = calc_required_attack_ratio(bounty, defend_king)
		# enemy pack (count all enemies near target)
		var epos: Vector2 = (e as Node2D).global_position
		var enemy_power := _enemy_power(g, e, power_cache)
		var ecx: int = floori(epos.x / pack_cell)
		var ecy: int = floori(epos.y / pack_cell)
		var near_idx: Array = []
		for dx: int in [-1, 0, 1]:
			for dy: int in [-1, 0, 1]:
				var bucket: Variant = pack_buckets.get(Vector2i(ecx + dx, ecy + dy), null)
				if bucket == null:
					continue
				for oi: Variant in (bucket as Array):
					var other: Variant = alive_targets[int(oi)]
					if other == e or not is_instance_valid(other):
						continue
					if epos.distance_squared_to((other as Node2D).global_position) <= pack_r2:
						near_idx.append(int(oi))
		near_idx.sort()
		for oi: Variant in near_idx:
			enemy_power += _enemy_power(g, alive_targets[int(oi)], power_cache)
		# allies
		var ally_power: float = power(g, g, e)
		for ally: Variant in allies:
			ally_power += power(g, ally, e)
		var ratio: float = ally_power / maxf(enemy_power, 1.0)
		if ratio < required:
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
		# Горизонт 3: фокус-огонь — если союзник уже атакует эту цель, бить её выгоднее.
		var focus_target: bool = false
		for ally: Variant in allies:
			if not is_instance_valid(ally):
				continue
			if ("_attack_target" in ally) and ally._attack_target == e:
				focus_target = true
				break
		if focus_target:
			es += 0.25
		if defend_king:
			# Защита короля: приоритет реальному нападающему и близости к королю.
			var dk: float = king_pos.distance_to(epos)
			es += 0.20 + maxf(0.0, 1.0 - dk / 240.0) * 0.80 - dk * 0.002
			if king_attacker != null and is_instance_valid(king_attacker) and e == king_attacker:
				es += 0.80
			# P0: при защите короля приоритет дальнобойным врагам (лучники/метатели бьют по нему издалека).
			if ("attack_range" in e) and float(e.attack_range) > 60.0:
				es += 0.25
		# commit bias to current target
		if g._attack_target == e and g._attack_commit_cd > 0.0:
			es += 0.10
		if es > best_score:
			best_score = es
			best = {"target": e, "score": es, "ratio": ratio, "required": required, "allies": ally_count, "enemy_power": enemy_power, "focus": focus_target}
	if best.is_empty() and not best_rejected.is_empty():
		best_rejected["rejected"] = true
		return best_rejected
	return best

# --- Шаг 10: скоринг кандидатов «атака»/«штурм логова» из Goblin._decide_impl ---
# Перенесено побитово из _decide_impl: формулы, порядок веток и побочные эффекты
# (кандидаты, _attack_target, NO_ATTACK-телеметрия) сохраняются, RNG не расходится.
# state {"candidates": Array, "best_score": float, "best_action": String} — по ссылке.

## Скоринг кандидата «атака» (plan — из policy-кэша или best_attack_plan).
## Возвращает plan для decision-log/исполнения; при активном engage-lock — пустой словарь.
static func evaluate_attack_candidate(g: Variant, policy_pref: String, state: Dictionary) -> Dictionary:
	var plan: Dictionary = {}
	if g._engage_lock_cd > 0.0:
		return plan
	# P2: при активном policy tree план уже посчитан в _build_context этого же кадра.
	if policy_pref != "" and not g.policy_attack_plan_cache.is_empty():
		plan = g.policy_attack_plan_cache
	else:
		plan = g._best_attack_plan(false)
	var candidates: Array = state["candidates"]
	var best_score: float = state["best_score"]
	if plan.has("target") and plan["target"] != null and not plan.get("rejected", false):
		var es: float = float(plan["score"])
		# р15: баунти уже учтён в planner (0.60*bounty в score) — не удваиваем,
		# оставляем только bravado-бонус за показной бой.
		var bounty_bonus: float = g._bounty_bonus_for_target(plan["target"])
		if bounty_bonus > 0.0:
			es += 0.15 * g._bravado()
		# high-level goblins may pick a bit more dangerous public fights
		if g._bravado() > 0.3 and bounty_bonus > 0.0 and float(g.hp) / float(maxi(1, g.max_hp)) >= 0.7:
			es += 0.08 * g._bravado()
		# Ролевой вес: воины охотнее идут в бой, а не в переноску/сбор
		if g.goblin_type == g.GoblinType.WARRIOR:
			es *= 1.4
		es += float(g.drives.get("bravado", 0.0)) * 0.15 + float(g.drives.get("pack", 0.0)) * 0.10 + float(g.drives.get("loyalty", 0.0)) * 0.10
		es += g._policy_bonus_for("attack", 0.25, g.POLICY_BONUS_MAX)
		if bool(plan.get("focus", false)):
			g._stat("focus_fire_pick")
		candidates.append({"action":"attack","score":es,"reason":"attack_plan","ratio":float(plan.get("ratio",0.0)),"required":float(plan.get("required",0.0)),"target":plan["target"]})
		if es > best_score:
			state["best_score"] = es
			state["best_action"] = "attack"
			g._attack_target = plan["target"]
	elif plan.has("target") and plan.get("rejected", false):
		candidates.append({"action":"attack_rejected","score":float(plan.get("ratio",0.0)),"reason":"too_risky_ratio","ratio":float(plan.get("ratio",0.0)),"required":float(plan.get("required",0.0))})
	else:
		g._no_attack_log_cd = maxf(0.0, g._no_attack_log_cd - 0.3)
		if g._no_attack_log_cd <= 0.0:
			var ne: Node2D = g._find_nearest_enemy()
			if ne != null and g.global_position.distance_to(ne.global_position) < 260.0:
				g._no_attack_log_cd = 3.0
				# Диагностика: плана атаки нет вообще (ratio=0) — это не отказ по силам.
				var reason := "no_candidates"
				var ratio_v := 0.0
				var req_v := 0.0
				var allies_v := 0
				var enemy_power_v := 0.0
				if plan.has("ratio"):
					ratio_v = float(plan.get("ratio", 0.0))
					req_v = float(plan.get("required", 0.0))
					allies_v = int(plan.get("allies", 0))
					enemy_power_v = float(plan.get("enemy_power", 0.0))
					if ratio_v < req_v:
						reason = "too_risky_ratio"
				if g._logs_enabled():
					g._log("NO_ATTACK nearby=%s d=%.0f hp=%d/%d motiv=%.0f ratio=%.2f req=%.2f allies=%d" % [str(ne.name), g.global_position.distance_to(ne.global_position), g.hp, g.max_hp, g.carry_motivation, ratio_v, req_v, allies_v])
				g._stat("no_attack")
				g._stat("no_attack_reason_" + reason)
				g._record_decision("no_attack", reason, ratio_v, ne, {"dist": g.global_position.distance_to(ne.global_position), "hp": g.hp, "hp_max": g.max_hp, "motivation": g.carry_motivation, "ratio": ratio_v, "required": req_v, "allies": allies_v, "enemy_power": enemy_power_v})
	return plan

## Скоринг кандидата «штурм логова» (нужна награда за логово; под атакой — только
## rejected-кандидат). Возвращает best_lair_plan для decision-log/исполнения.
static func evaluate_lair_candidate(g: Variant, policy_pref: String, under_attack: bool, state: Dictionary) -> Dictionary:
	var best_lair_plan: Dictionary = {}
	var world: Variant = g.world
	var candidates: Array = state["candidates"]
	var best_score: float = state["best_score"]
	if world != null and world.has_method("get_lairs") and g._engage_lock_cd <= 0.0 and not under_attack:
		# P1-A: при активном policy tree план логова уже посчитан в _build_context.
		if policy_pref != "" and not g.policy_lair_plan_cache.is_empty():
			best_lair_plan = g.policy_lair_plan_cache
		else:
			best_lair_plan = g._best_lair_attack_plan()
		if best_lair_plan.has("target") and best_lair_plan["target"] != null and not best_lair_plan.get("rejected", false):
			var ls: float = float(best_lair_plan["score"]) + g._bounty_bonus_for_target(best_lair_plan["target"])
			ls += float(g.drives.get("greed", 0.0)) * 0.10 + float(g.drives.get("bravado", 0.0)) * 0.10
			ls += g._policy_bonus_for("attack_lair", 0.25, g.POLICY_BONUS_MAX)
			if bool(best_lair_plan.get("leader", false)):
				g._stat("lair_leader_assault")
			candidates.append({"action":"attack_lair","score":ls,"reason":"lair_bounty","ratio":float(best_lair_plan.get("ratio",0.0)),"required":float(best_lair_plan.get("required",0.0)),"target":best_lair_plan["target"]})
			if ls > best_score:
				state["best_score"] = ls
				state["best_action"] = "attack_lair"
				g._attack_target = best_lair_plan["target"]
		elif best_lair_plan.get("rejected", false):
			candidates.append({"action":"attack_lair_rejected","score":float(best_lair_plan.get("ratio",0.0)),"reason":"too_risky_ratio","ratio":float(best_lair_plan.get("ratio",0.0)),"required":float(best_lair_plan.get("required",0.0))})
	elif under_attack and world != null and world.has_method("get_lairs") and g._has_lair_bounty():
		candidates.append({"action":"attack_lair_rejected","score":0.0,"reason":"under_attack","ratio":0.0,"required":0.0})
	return best_lair_plan
