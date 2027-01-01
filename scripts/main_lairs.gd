extends RefCounted
## Вынесено из main.gd: POI/логова (спавн, пул, вылазки, тревога, награда),
## стоянка и рассылка тревоги врагам. Состояние остаётся в полях main;
## модуль без class_name (preload).
const Generator = preload("res://scripts/world/world_generator.gd")
const LairScript = preload("res://scripts/lair.gd")
const EnemySpawner = preload("res://scripts/tactical/enemy_spawner.gd")
const Stimulus = preload("res://scripts/stimulus.gd")
const Enemy = preload("res://scripts/enemy.gd")
const CampScript = preload("res://scripts/camp.gd")


static func set_poi_spawn_mode(host, mode: String) -> void:
	host.poi_spawn_mode = mode
	if host.lair_mode_label != null:
		if mode == "":
			host.lair_mode_label.text = "Спавн логова (клик по карте):"
		else:
			host.lair_mode_label.text = "Режим: " + mode + " (кликни по карте)"


static func spawn_poi_at(host, world_pos: Vector2, poi_type: String) -> void:
	var pos: Vector2 = snap_world_pos(host, world_pos)
	var plan = Generator.new(host.map)
	if not plan.footprint_clear(pos):
		pos = plan.clear_pos_near(pos, 10)
	place_poi(host, poi_type, pos)


static func snap_world_pos(host, world_pos: Vector2) -> Vector2:
	var map = host.map
	var cell: Vector2i = map.world_to_grid(world_pos)
	var tc: Vector2i = cell if map.is_walkable(cell) else map.find_nearest_walkable(cell)
	if tc == Vector2i(-1,-1):
		# fallback to king/start
		if host.king != null and is_instance_valid(host.king):
			return host.king.global_position
		return world_pos
	return map.grid_to_world(tc) + Vector2(host.tile_size/2.0, host.tile_size/2.0)


static func place_poi(host, poi_type: String, center: Vector2, site_id := -1, camp = null) -> void:
	var safe_center := snap_world_pos(host, center)
	var lair = LairScript.new()
	lair.poi_type = poi_type
	lair.global_position = safe_center
	if site_id < 0:
		site_id = host._lair_id_seq
		host._lair_id_seq += 1
		host.map.reserve_site("lair:" + poi_type, host.map.world_to_grid(safe_center), 4)
	lair.lair_id = site_id
	host.add_child(lair)
	host.lairs.append(lair)
	host._invalidate_world_index()
	lair.setup(host.map, host.king, host, safe_center, site_id, host.map.map_seed + site_id * 97)
	lair.bind_campaign(camp)
	var cfg: Dictionary = LairScript.get_config(poi_type)
	var et: int = int(cfg.get("enemy_type", Enemy.EnemyType.RAT))
	# P1: логова стартуют заполненными, чтобы первый ранний выход (36-85с) сразу уходил в вылазку.
	for _i in range(int(lair.effective_bound_cap())):
		spawn_lair_enemy(host, lair, et, "resident", false)
	match poi_type:
		"rat_nest":
			spawn_gold_stash(host, safe_center + Vector2(12, -10), 6)
		"brute_den":
			spawn_gold_stash(host, safe_center + Vector2(-14, -10), 8)
		"bandit_camp":
			spawn_gold_stash(host, safe_center + Vector2(0, 18), 12)
	host.record_world_event("lair_populated", {"lair_id": lair.lair_id, "type": poi_type, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap()})


static func spawn_enemy_home(host, type: Enemy.EnemyType, pos: Vector2, home: Vector2, patrol: Array[Vector2], smart: bool = false, lair: Node = null, role: String = "stray") -> Enemy:
	return EnemySpawner.at_home(host, type, pos, home, patrol, smart, lair, role)


static func spawn_lair_enemy(host, lair: Node, type: int, role: String, is_sally: bool, attacker: Node = null) -> Node:
	return EnemySpawner.from_lair(host, lair, type, role, is_sally, attacker)


static func free_sally_slots(host, lair: Node, mode: String = "promote") -> int:
	# P0: ограничение активных вылазок одного логова (не более 2, для мести — 3).
	var active_sallies: int = 0
	for e: Variant in host.get_enemies():
		if not is_instance_valid(e):
			continue
		if not ("lair_id" in e) or int(e.lair_id) != int(lair.lair_id):
			continue
		if ("role" in e) and str(e.role) == "sally" and ("alive" in e) and bool(e.alive):
			active_sallies += 1
	var active_limit: int = 3 if mode == "revenge" else 2
	if host.world_pressure_level >= 30:
		active_limit += 1
	return maxi(0, active_limit - active_sallies)


const GLOBAL_SALLY_LIMIT: int = 12


static func global_sally_count(host) -> int:
	if host == null or not host.has_method("get_enemies"):
		return 0
	var n: int = 0
	for e: Variant in host.get_enemies():
		if is_instance_valid(e) and ("role" in e) and str(e.role) == "sally" and ("alive" in e) and bool(e.alive):
			n += 1
	return n


static func promote_lair_sally(host, lair: Node, min_count: int = 0, mode: String = "promote") -> bool:
	if lair == null or not is_instance_valid(lair) or not lair.alive:
		return false
	# Общий лимит одновременных вылазок на мир: логова не должны вытеснять
	# волны/диких монстров у капа 200 (live-партии: 170–190 врагов у короля).
	if global_sally_count(host) >= GLOBAL_SALLY_LIMIT:
		return false
	var leader: Node = lair.get_leader() if lair.has_method("get_leader") else null
	var candidates: Array = []
	for e: Variant in host.get_enemies():
		if not is_instance_valid(e): continue
		if not ("lair_id" in e) or int(e.lair_id) != int(lair.lair_id):
			continue
		if ("role" in e) and str(e.role) != "resident":
			continue
		if not ("state" in e): continue
		# Только спокойные жители у логова уходят в вылазку.
		if e.state in [Enemy.EnemyState.HOME_IDLE, Enemy.EnemyState.WANDER_HOME, Enemy.EnemyState.PATROL, Enemy.EnemyState.GUARD, Enemy.EnemyState.SLEEP]:
			if e == leader:
				candidates.push_front(e)
			else:
				candidates.append(e)
	var free_slots: int = free_sally_slots(host, lair, mode)
	if free_slots <= 0:
		return false
	var want: int = maxi(3 if lair.get_bound_count() >= 4 else 2, min_count)
	want = mini(want, 5)
	want = mini(want, free_slots)
	var promoted: int = 0
	for e: Variant in candidates:
		if promoted >= want:
			break
		e.role = "sally"
		e._roam_timer = float(lair.sally_duration)
		if e.has_method("_begin_sally_metric"):
			e._begin_sally_metric(mode)
		# Этап 8: на 320×240 (sc≥4) фланг вылазок шире (1.6); на ≤160×120 — прежний пин 1.25.
		e.roam_radius = float(lair.roam_radius) * minf(host._world_scale(), 1.6 if host._world_scale() >= 4.0 else 1.25)
		e.retreat_hp_ratio = float(lair.retreat_hp_ratio)
		host.inc_stat("lair_sally")
		host.record_world_event("lair_sally", {"lair_id": lair.lair_id, "type": str(e.enemy_type), "enemy": e.name, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap(), "mode": mode, "leader": e == leader, "paired": want > 1})
		e._enter_state(Enemy.EnemyState.ROAM)
		e._pick_roam_target()
		promoted += 1
	return promoted > 0


static func spawn_drum_call(host, pos: Vector2, source: Node = null) -> bool:
	if host.phase != host.GamePhase.PLAYING:
		return false
	if host._count_active_stimuli(Stimulus.StimulusType.DRUM) >= int(host.stim_max_active.get(Stimulus.StimulusType.DRUM, 2)):
		return false
	var snapped: Vector2 = snap_world_pos(host, pos)
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = Stimulus.StimulusType.DRUM
	s.global_position = snapped
	s.lifetime = 12.0
	s.radius = 260.0
	s.name = "DrumCall_%d" % host._stim_id_seq
	host._stim_id_seq += 1
	host.add_child(s)
	host.stimuli.append(s)
	host.record_noise(snapped, 350.0, "drum_call")
	host.inc_stat("drum_calls")
	host.record_world_event("drum_call", {"x": snapped.x, "y": snapped.y, "by": str(source.goblin_name) if source != null and is_instance_valid(source) and ("goblin_name" in source) else ""})
	return true


static func on_lair_alarm(host, lair: Node, attacker: Node) -> void:
	if lair == null or not is_instance_valid(lair) or not lair.alive:
		return
	if float(lair._alarm_cd) > 0.0:
		return
	lair._alarm_cd = 12.0
	if lair.has_method("trigger_alarm_visual"):
		lair.trigger_alarm_visual()
	host.inc_stat("lair_alarm")
	host.record_world_event("lair_alarm", {"lair_id": lair.lair_id, "type": lair.poi_type, "hp": lair.hp, "attacker": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else ""})
	# По тревоге поднимается весь гарнизон логова; временные защитники — отдельным пулом сверх жителей.
	alert_enemies_near(host, lair.global_position, 600.0, attacker, int(lair.lair_id))
	var active_defenders: int = 0
	for en: Variant in host.enemies:
		if not is_instance_valid(en) or ("alive" in en and not en.alive):
			continue
		if ("lair_id" in en) and int(en.lair_id) == int(lair.lair_id) and ("role" in en) and str(en.role) == "defender":
			active_defenders += 1
	var max_defenders: int = int(lair.effective_defense_allowance()) if lair.has_method("effective_defense_allowance") else int(lair.defense_allowance)
	var room: int = maxi(0, max_defenders - active_defenders)
	for _i in range(room):
		# р15: резерв под волны давления согласован с from_lair (раньше защитники недоспавнивались).
		if not host._can_auto_spawn_enemy(true):
			break
		spawn_lair_enemy(host, lair, int(lair.exit_enemy_type), "defender", false, attacker)
	if not host.headless_data_only:
		lair.queue_redraw()
	host._show_note("Логово «%s» атаковано! Выходят защитники" % str(lair.lair_name_ru))
	host._poke_goblins()


static func on_lair_destroyed(host, lair: Node, attacker: Node) -> void:
	if lair == null or not is_instance_valid(lair):
		return
	if lair.destroyed_rewarded:
		return
	lair.destroyed_rewarded = true
	if lair.campaign != null:
		lair.campaign.alive = false
		host.mission.local.record(host.mission.result.living.turn, "destroyed", "Разрушено логово «%s»" % lair.lair_name_ru, lair.lair_id)
	var lid: int = int(lair.lair_id)
	var lname: String = str(lair.lair_name_ru)
	host.inc_stat("lair_destroyed")
	var treasure_bonus: int = mini(int(lair.treasure), 30) if ("treasure" in lair) else 0
	var total_gold: int = int(lair.destroy_gold) + treasure_bonus
	host.record_noise(lair.global_position, 450.0, "lair_destroyed")
	host.record_world_event("lair_destroyed", {
		"lair_id": lid, "type": str(lair.base_poi_type), "name": lname,
		"by": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else "",
		"gold": total_gold, "exp": int(lair.destroy_exp), "treasure_bonus": treasure_bonus,
		"x": lair.global_position.x, "y": lair.global_position.y,
	})
	spawn_gold_stash(host, lair.global_position + Vector2(0, 16), total_gold)
	host._show_note("Логово «%s» разрушено! +%d зол." % [lname, total_gold])
	host.spawn_float_text(lair.global_position + Vector2(0, -30), "Логово разрушено! +%d зол." % total_gold, Color(1.0, 0.8, 0.3))
	var parts: Array = host._lair_participants(lair, attacker)
	if not parts.is_empty():
		var personal_gold: int = maxi(3, int(ceil(float(total_gold) * 0.3)))
		host._split_reward(parts, personal_gold, int(lair.destroy_exp), "lair")
	claim_lair_bounty(host, lair, attacker)
	# Оставшиеся монстры логова становятся бродячими, их можно добить обычной наградой
	for e: Variant in host.get_enemies():
		if "lair_id" in e and int(e.lair_id) == lid:
			if e.has_method("_end_sally_metric"):
				e._end_sally_metric("lair_destroyed")
			e.lair = null
			e.lair_id = -1
			e.role = "stray"
			e.retreat_hp_ratio = 0.0
			e.home_pos = e.global_position
			e.leash_radius = 340.0
			if "state" in e and e.state in [Enemy.EnemyState.ROAM, Enemy.EnemyState.RETREAT]:
				e._enter_state(Enemy.EnemyState.HOME_IDLE)
	var respawn_kind: String = str(lair.base_poi_type)
	host._lair_respawns.append({
		"pos": lair.global_position, "kind": respawn_kind, "id": lid,
		"campaign": lair.campaign, "old": lair, "timer": host.LAIR_RESPAWN_DELAY,
	})
	if not host.headless_data_only:
		lair.queue_redraw()


static func claim_lair_bounty(host, lair: Node, killer: Node) -> void:
	if lair == null or not is_instance_valid(lair):
		return
	for s: Variant in host.stimuli:
		if not is_instance_valid(s): continue
		if "taken" in s and s.taken: continue
		if not ("stimulus_type" in s): continue
		if int(s.stimulus_type) != int(Stimulus.StimulusType.BOUNTY): continue
		if not ("target_lair" in s) or int(s.target_lair) != int(lair.lair_id): continue
		var rg: int = int(s.reward_gold) if "reward_gold" in s else 0
		var re: int = int(s.reward_exp) if "reward_exp" in s else 0
		var parts: Array = host._lair_participants(lair, killer)
		var can_pay: bool = not parts.is_empty()
		if not can_pay:
			host._cancel_reward_marker(s)
			host.record_world_event("bounty_lair_cancelled", {
				"lair_id": int(lair.lair_id),
				"reason": "no_killer",
				"gold": rg, "exp": re, "stim_id": str(s.name),
			})
			return
		var taken_ok := true
		if s.has_method("take"):
			taken_ok = s.take()
		else:
			s.queue_free()
		if taken_ok and can_pay:
			host._split_reward(parts, rg, re, "lair")
			host.spawn_float_text((killer as Node2D).global_position + Vector2(0, -28) if killer != null and is_instance_valid(killer) else Vector2.ZERO, "+%d зол. +%d опыта" % [rg, re], Color(1.0, 0.9, 0.3))
			host.inc_stat("bounty_lair_claimed")
			host.record_world_event("bounty_claimed_lair", {
				"lair_id": int(lair.lair_id),
				"by": str(killer.goblin_name) if ("goblin_name" in killer) else str(killer),
				"gold": rg, "exp": re, "participants": parts.size(), "stim_id": str(s.name),
			})
		elif taken_ok:
			host.record_world_event("bounty_lair_cancelled", {
				"lair_id": int(lair.lair_id),
				"reason": "no_killer",
				"gold": rg, "exp": re, "stim_id": str(s.name),
			})
		return


static func find_lair_near_point(host, world_pos: Vector2, radius: float = 30.0) -> Node:
	var best: Node = null
	var best_d: float = radius
	for l: Variant in host.lairs:
		if not is_instance_valid(l) or not l.alive: continue
		var d: float = world_pos.distance_to(l.global_position)
		if d < best_d:
			best_d = d
			best = l
	return best


static func get_lairs(host) -> Array:
	if not host.is_inside_tree():
		return host.lairs.filter(func(l): return is_instance_valid(l))
	return host._world_index.lairs(host.goblins, host.enemies, host.lairs, host.villages)


static func clear_lairs(host) -> void:
	for l: Variant in host.lairs:
		if is_instance_valid(l):
			l.queue_free()
	host.lairs.clear()
	host._lair_respawns.clear()
	host._invalidate_world_index()
	host._lair_id_seq = 1


static func update_camp(host, delta: float) -> void:
	if host.king == null or not is_instance_valid(host.king):
		return
	# Стоянка появляется, когда король стоит на месте без цели переноски.
	if host.camp != null and is_instance_valid(host.camp):
		# Стоянка разбирается сразу при приказе королю двигаться (has_target) или когда он
		# отошёл от неё дальше break_dist: кузня/лавка и палатки исчезают вместе со стоянкой.
		var moved_from_camp: float = host.king.global_position.distance_to(host.camp.global_position)
		if host.king.has_target or moved_from_camp > CampScript.radius_cfg(host, "break_dist"):
			break_camp(host, "king_moved")
		else:
			# Пока стоянка стоит, якорь простоя привязан к ней (король может топтаться рядом).
			host._camp_anchor_pos = host.camp.global_position
			host.camp.tick(delta)
		return
	var moved: float = host.king.global_position.distance_to(host._camp_anchor_pos)
	if moved > 10.0:
		host._camp_anchor_pos = host.king.global_position
		host._camp_distance_ref = 0.0
	# Не ставим лагерь при активной цели переноса или пока король уже едет.
	if host.king.has_target:
		host._camp_distance_ref = 0.0
		host._camp_anchor_pos = host.king.global_position
		return
	host._camp_distance_ref += delta
	if host._camp_distance_ref >= float(CampScript.CONFIG["idle_to_form"]):
		form_camp(host)


static func form_camp(host) -> void:
	if host.camp != null and is_instance_valid(host.camp):
		return
	host.camp = CampScript.new()
	host.camp.global_position = host.king.global_position
	host.add_child(host.camp)
	host.camp.setup(host, host.map, host.king.global_position, host._camp_id_seq)
	host._camp_id_seq += 1
	host.inc_stat("camp_formed")
	host._show_note("Король разбил стоянку: палатки лечения и... мусор")


static func break_camp(host, reason: String) -> void:
	if host.camp != null and is_instance_valid(host.camp):
		host.camp.break_camp(reason)
	host.camp = null
	host._camp_distance_ref = 0.0
	host._camp_anchor_pos = host.king.global_position if host.king != null and is_instance_valid(host.king) else host._camp_anchor_pos


static func get_camp(host) -> Node:
	if host.camp != null and is_instance_valid(host.camp):
		return host.camp
	return null


static func spawn_camp_rat(host, camp_node: Node, pile_pos: Vector2) -> Node:
	if not host._can_auto_spawn_enemy():
		host.inc_stat("global_cap_blocked")
		return null
	host.sim_stats["enemy_spawned"] = int(host.sim_stats.get("enemy_spawned", 0)) + 1
	var e: Enemy = Enemy.new()
	e.enemy_type = Enemy.EnemyType.RAT
	host.add_child(e)
	var pos: Vector2 = snap_world_pos(host, pile_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0)))
	e.global_position = pos
	e.setup(host.map, host.king, host, snap_world_pos(host, pile_pos), [])
	e.is_camp_vermin = true
	e.camp_id = int(camp_node.camp_id) if camp_node != null and ("camp_id" in camp_node) else -1
	e.role = "camp_rat"
	# Множители сохраняются при level-up; кап крыс стоянки — строго 2.
	e.hp_mult = 0.75
	e.dmg_mult = 0.75
	e._recalc_stats()
	e.hp = e.max_hp
	e.aggro_range = 210.0
	e.leash_radius = 240.0
	e.roam_radius = 180.0
	e.sally_duration = 9999.0
	EnemySpawner.configure(host, e, 10)
	e.level_cap = int(CampScript.CONFIG.get("rat_level_cap", 2))
	# Крысы лагеря сразу «бродят» вокруг кучи, но без награды.
	e._enter_state(Enemy.EnemyState.ROAM)
	e._pick_roam_target()
	host.enemies.append(e)
	host._invalidate_world_index()
	host._mark_hostile_cache_dirty()
	host.inc_stat("camp_rat_spawned")
	host.record_world_event("camp_rat_spawned", {"camp_id": e.camp_id, "enemy": e.name, "x": pos.x, "y": pos.y})
	return e


static func clear_camp(host) -> void:
	if host.camp != null and is_instance_valid(host.camp):
		host.camp.queue_free()
	host.camp = null
	host._camp_distance_ref = 0.0
	host._camp_id_seq = 1


static func spawn_gold_stash(host, pos: Vector2, amount: int) -> void:
	var s: Stimulus = Stimulus.new()
	s.stimulus_type = Stimulus.StimulusType.GOLD
	s.global_position = snap_world_pos(host, pos)
	s.amount = amount
	s.lifetime = -1.0
	s.radius = 220.0
	s.is_loot = true
	host.add_child(s)
	host.stimuli.append(s)


static func alert_enemies_near(host, pos: Vector2, radius: float, target: Node2D = null, lair_id: int = -1) -> void:
	for e: Variant in host.enemies:
		if not is_instance_valid(e): continue
		if "alive" in e and not e.alive: continue
		var same_lair: bool = lair_id >= 0 and ("lair_id" in e) and int(e.lair_id) == lair_id
		var d_pos: float = (e as Node2D).global_position.distance_to(pos)
		if lair_id >= 0 and not same_lair and d_pos > radius:
			continue
		var call_radius: float = maxf(radius, 900.0) if same_lair else radius
		if d_pos > call_radius:
			continue
		if "state" in e and "last_seen_pos" in e:
			# Раненая вылазка в RETREAT продолжает отход в логово, а не бросается в бой.
			if e.state == Enemy.EnemyState.RETREAT:
				continue
			e.last_seen_pos = target.global_position if target != null and is_instance_valid(target) else pos
			if target != null and is_instance_valid(target):
				e._target = target
			# P0: тревога запоминается, чтобы первый _think() не стёр цель.
			if "_target_memory_timer" in e:
				e._target_memory_timer = maxf(float(e._target_memory_timer), 8.0)
			var defendable: bool = e.state in [Enemy.EnemyState.HOME_IDLE, Enemy.EnemyState.WANDER_HOME, Enemy.EnemyState.SLEEP, Enemy.EnemyState.PATROL, Enemy.EnemyState.GUARD, Enemy.EnemyState.RETURN_HOME, Enemy.EnemyState.ROAM]
			if defendable:
				if e.has_method("_enter_state"):
					e._enter_state(Enemy.EnemyState.ALERT)
				else:
					e.state = Enemy.EnemyState.ALERT
					e.idle_timer = 0.6
					e.search_timer = 6.0
				if "search_timer" in e:
					e.search_timer = maxf(float(e.search_timer), 6.0)
