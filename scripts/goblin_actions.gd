extends RefCounted
## Шаг 11: исполнение выбранного действия в Goblin._decide_impl (прежний match best_action).
## Перенесено побитово: порядок вызовов, обращения к состоянию g и записи телеметрии
## сохраняются, поэтому RNG и поведение не меняются. Новых class_name нет — только g.*.
##
## ctx: best_action (String), plan / best_lair_plan (Dictionary для логов ratio/req),
## raid_village (Node), raid_target (Dictionary), chosen_cand (Dictionary).

static func execute(g: Variant, ctx: Dictionary) -> void:
	var best_action: String = str(ctx.get("best_action", "wander"))
	var plan: Dictionary = ctx.get("plan", {})
	var best_lair_plan: Dictionary = ctx.get("best_lair_plan", {})
	var raid_village: Node = ctx.get("raid_village", null)
	var raid_target: Dictionary = ctx.get("raid_target", {})
	var chosen_cand: Dictionary = ctx.get("chosen_cand", {})
	g._record_action_history(best_action)
	match best_action:
		"carry":
			g._cancel_roam()
			g._start_carry()
		"stone":
			g._cancel_roam()
			g._clear_intents()
			if g._gather_target != null and is_instance_valid(g._gather_target):
				g._go_to(g._gather_target.global_position)
				g.state = g.State.GATHERING
		"eat_food":
			g._cancel_roam()
			g._clear_intents()
			if g._gather_target != null and is_instance_valid(g._gather_target):
				g._go_to(g._gather_target.global_position)
				g.state = g.State.MOVE_TO_TARGET
				g.set_meta("want_eat", true)
		"gold":
			g._clear_intents()
			if g._gather_target != null and is_instance_valid(g._gather_target):
				# Не пересобираем AStar-маршрут на каждом тике, если уже идём к этой же куче.
				var keep_gold_path: bool = g.state == g.State.GATHERING and not g.path.is_empty() \
					and g.target_pos.distance_to(g._gather_target.global_position) < 10.0
				if not keep_gold_path:
					g._go_to(g._gather_target.global_position)
				g.state = g.State.GATHERING
		"rally":
			g._cancel_roam()
			g._clear_intents()
			if g._gather_target != null and is_instance_valid(g._gather_target):
				g._go_to(g._gather_target.global_position)
				g.state = g.State.MOVE_TO_TARGET
		"explore":
			g._clear_intents()
			if g._gather_target != null and is_instance_valid(g._gather_target):
				g._go_to(g._gather_target.global_position)
				g.state = g.State.GATHERING
		"raid_village":
			if raid_village != null and is_instance_valid(raid_village) and not raid_target.is_empty():
				g._start_loot(raid_village, raid_target)
		"collect_flag":
			g._cancel_roam()
			var flag_target_node: Node2D = g._gather_target as Node2D if is_instance_valid(g._gather_target) and g._gather_target is Node2D else null
			g._start_collect_flag(flag_target_node)
		"collect_key", "rescue_cage":
			g._cancel_roam()
			g._clear_intents()
			g._exp_goal_kind = best_action
			g._exp_goal_pos = chosen_cand.get("pos", Vector2.ZERO) if chosen_cand.has("pos") else Vector2.ZERO
			g._exp_goal_index = int(chosen_cand.get("index", -1))
			if g.state != g.State.GATHERING or g.path.is_empty() or g.target_pos.distance_to(g._exp_goal_pos) > 10.0:
				g._go_to(g._exp_goal_pos)
			g.state = g.State.GATHERING
		"seek_ally", "follow_warrior", "follow_pack":
			g._cancel_roam()
			g._clear_intents()
			if g._gather_target != null and is_instance_valid(g._gather_target):
				g._go_to((g._gather_target as Node2D).global_position)
				g.state = g.State.MOVE_TO_TARGET
		"attack":
			g._cancel_roam()
			g._clear_intents()
			g.state = g.State.ATTACKING
			g._attack_commit_cd = g.ATTACK_COMMIT_TIME
			if g._attack_target != null and is_instance_valid(g._attack_target):
				var ratio_v: float = float(plan.get("ratio", 0.0))
				var req_v: float = float(plan.get("required", 0.0))
				if g._logs_enabled():
					g._log("ATTACK target=%s ratio=%.2f req=%.2f hp=%d/%d motiv=%.0f" % [str(g._attack_target.name), ratio_v, req_v, g.hp, g.max_hp, g.carry_motivation])
				g._stat("attack_started")
		"attack_lair":
			g._cancel_roam()
			g._clear_intents()
			g.state = g.State.ATTACKING
			g._attack_commit_cd = g.ATTACK_COMMIT_TIME
			if g._attack_target != null and is_instance_valid(g._attack_target):
				if g._logs_enabled():
					g._log("ATTACK_LAIR target=%s ratio=%.2f req=%.2f hp=%d/%d" % [str(g._attack_target.name), float(best_lair_plan.get("ratio", 0.0)), float(best_lair_plan.get("required", 0.0)), g.hp, g.max_hp])
				g._stat("attack_lair_started")
				var lid_now: int = int(g._attack_target.get_instance_id())
				if lid_now != g._last_attack_lair_id:
					g._last_attack_lair_id = lid_now
					g._stat("attack_lair_new_target")
		"wander":
			g._clear_intents()
			if g._idle_fallback_target != Vector2.ZERO:
				var fb_t: Vector2 = g._idle_fallback_target
				g._idle_fallback_target = Vector2.ZERO
				g._cancel_roam()
				if g.state != g.State.MOVE_TO_TARGET or g.path.is_empty() or g.target_pos.distance_to(fb_t) > 10.0:
					g._go_to(fb_t)
				g.state = g.State.MOVE_TO_TARGET
			elif g.state != g.State.WANDER:
				g.state = g.State.WANDER
				g._pick_wander_target()
			elif g.path.is_empty() or g._arrived_at_target():
				g._pick_wander_target()
		_:
			g._clear_intents()
			if g.state != g.State.WANDER and g.state != g.State.MOVE_TO_TARGET and g.state != g.State.GUARDING:
				g.state = g.State.WANDER
				g._pick_wander_target()
			elif g.state == g.State.WANDER and (g.path.is_empty() or g._arrived_at_target()):
				g._pick_wander_target()
