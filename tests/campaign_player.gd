extends "res://tests/bot_autoplay.gd"
## Настоящие сцены вылазок, без записи в сохранение игрока.
const Journey = preload("res://scripts/journey.gd")
const Mission = preload("res://scripts/mission.gd")
const Main = preload("res://scenes/Main.tscn")
# Контроль с новыми начальными запасами, но без хозяйственных ходов.
class PlayerMission extends Mission:
	var frozen := false
	func _init(run: Journey) -> void:
		super(run)

	func update_living_world(world, delta: float) -> void:
		if not frozen:
			super.update_living_world(world,delta)

var style: String
var living: String
var raid_target: Node

func _run_bot() -> void:
	seed_val = int(_get_arg("seed","101"))
	style = _get_arg("mode","balanced")
	mode = "balanced" if style == "raid" else style
	living = _get_arg("living","on")
	sim_seconds = float(_get_arg("sim-seconds","180"))
	var run := Journey.new(seed_val, Journey.BELL)
	# В headless кампания по умолчанию идёт без презентационного слоя; --visuals=1 — явный opt-in.
	var cargs: PackedStringArray = OS.get_cmdline_user_args()
	var visuals_opt_in: bool = cargs.has("--visuals=1") or cargs.has("--visuals=true") or cargs.has("--visuals")
	var data_only_run: bool = cargs.has("--no-visuals") or (DisplayServer.get_name() == "headless" and not visuals_opt_in)
	if data_only_run:
		preload("res://tests/initial_world_cache.gd").prepare(run, cargs.has("--refresh-world"))
	else:
		run.ensure_world()
	var delay := int(_get_arg("delay","0"))
	if delay > 0:
		# Одинаковый мирный исход первого сектора. Бот играет только на второй карте.
		run.select(1)
		var first := Mission.new(run)
		Journey.Living.advance(first.result.living,run.nodes,float(delay))
		first.result.won = true
		run.complete(first.result)
		first.free()
		await process_frame
	while not run.choices().is_empty():
		run.select(run.choices().front())
		main = Main.instantiate()
		main.configure_simulation()
		main.mission = PlayerMission.new(run)
		if living == "off":
			main.mission.local.villages.clear()
			main.mission.local.lairs.clear()
			main.mission.result.living = null
		main.mission.frozen = living == "frozen"
		root.add_child(main)
		if not main.is_node_ready():
			await main.ready
		var defense := {"militia":0,"training":0,"delay":delay,"lair_hp":0,"guard_hp":0,"guard_damage":0,"guards":0}
		for village in main.villages:
			defense.militia += village.defense_training
		for camp in main.lairs:
			defense.training += camp.training
			defense.lair_hp += camp.max_hp
		for enemy in main.enemies:
			if enemy.lair_id >= 0:
				defense.guards += 1
				defense.guard_hp += enemy.max_hp
				defense.guard_damage += enemy.attack_damage
		var row := await _play_map()
		row.merge(defense)
		if main.headless_data_only:
			row["visuals_disabled"] = true
		print("[PLAYER] ",JSON.stringify(row))
		var won: bool = main.mission.result.won
		if won:
			run.complete(main.mission.result)
		main.queue_free()
		await process_frame
		if delay > 0 or not won:
			break
	print("[PLAYER_END] maps_won=",run.history.size() - int(delay > 0))
	quit()

func _reset_player() -> void:
	_setup_map_refs()
	_planner = null
	_planner_sig = ""
	_route.clear()
	_route_idx = 0
	_force_replan = true
	_goal_started_at = 0.0
	_balanced_lair = null
	_balanced_lair_until = 0.0
	_skipped_lairs.clear()
	_hold_until = 0.0
	_loot_pause_until = 0.0
	_loot_pause_cd = 0.0
	_last_rally_at = -999.0
	_last_explore_time = -999.0
	_last_camp_at = -999.0
	_camp_cd_until = 0.0
	_camp_until = 0.0
	_camp_walk_until = 0.0
	_camp_active = false
	_retreat_until = 0.0
	_retreat_pos = Vector2.ZERO
	_defend_until = 0.0
	_march_until = 0.0
	_lair_attempts = 0
	_last_raid_at = -999.0
	_was_defending = false
	for key in _bot_counters:
		_bot_counters[key] = 0
	_update_planner(main,true)
	raid_target = null
	if style == "raid" and not main.villages.is_empty():
		raid_target = main.villages.front()
		main._place_village_raid_marker(raid_target)
		_set_king_target(main,raid_target.global_position)

func _command() -> void:
	var m = main.mission
	if raid_target != null:
		if elapsed < 60 and raid_target.has_loot() and m.result.looted_buildings == 0:
			_support(main)
			return
		raid_target = null
		m.order(main)
	if m.goal == Mission.Goal.RING and m.near_finish:
		m.order(main)
		return
	if _finish_world != m.destination:
		_finish_world = m.destination
		_finish_cell = _world_cell(_finish_world)
		_force_replan = true
	_bot_tick(main)

func _stock() -> int:
	var total := 0
	for village in main.villages:
		total += village.barn_loot_left
	return total

func _play_map() -> Dictionary:
	await process_frame
	var party := []
	for g in main.goblins:
		party.append([g.goblin_name,g.global_position,g.formation_slot()])
	var start_signature := JSON.stringify(party).hash()
	_reset_player()
	var m = main.mission
	var start: Vector2 = main.king.global_position
	var initial: float = start.distance_to(m.finish)
	var hp_min: int = main.king.hp
	var moving := 0
	var samples := 0
	var before := start
	var stocks := [_stock()]
	var frames := 0
	var trace := []
	while main.is_sim_active() and main._world_time < sim_seconds - 0.000001:
		elapsed = main._world_time
		if frames % 15 == 0:
			_command()
		await process_frame
		frames += 1
		hp_min = mini(hp_min,main.king.hp)
		if frames % 60 == 0:
			samples += 1
			if before.distance_to(main.king.global_position) > 1:
				moving += 1
			before = main.king.global_position
		if frames % 1800 == 0:
			stocks.append(_stock())
			trace.append([roundi(100*(1-before.distance_to(m.finish)/initial)),main.king.hp,main.gold,main.sim_stats.goblin_died])
	var state: Journey.State = m.result.living
	var built := 0
	for v in m.local.villages.values():
		built += v.buildings.size()
	var income: int = int(main.total_village_raid_income)
	var markers: int = int(main.total_village_raid_markers)
	var thefts: Array = main.raid_thefts.duplicate(true)
	var thefts_truncated: bool = bool(main.raid_thefts_truncated) or int(main.total_village_raids) > thefts.size()
	return {"seed":seed_val,"mode":style,"living":living,"region":m.region.id,"map_seed":main.map.map_seed,
		"start_signature":start_signature,"outcome":"won" if m.result.won else ("timeout" if main.is_sim_active() else "lost"),
		"seconds":snappedf(main._world_time,0.1),"hp":main.king.hp,"min_hp":hp_min,
		"progress":roundi(100*(1-main.king.global_position.distance_to(m.finish)/initial)),
		"moving_s":moving,"idle_s":samples-moving,"deaths":main.sim_stats.goblin_died,
		"alive":main.get_goblins().size(),"gold":main.gold,"anger":main.human_anger,
		"loot":m.result.looted_buildings,"raids":m.result.raided_villages.size(),"markers":markers,
		"village_gold":income,"thefts":thefts,"thefts_truncated":thefts_truncated,"events_truncated":main.total_world_events_recorded > main.world_event_log.size(),
		"turn":state.turn if state != null else 0,"built":built,"stocks":stocks,"trace":trace,
		"targets":_bot_counters.bot_target_changes,"food":_bot_counters.bot_food,"hires":_bot_counters.bot_hire,
		# Аддитивные метрики экономики/лагеря для сводных таблиц серий.
		"camp_formed":int(main.sim_stats.get("camp_formed",0)),
		"camp_shop_opened":int(main.sim_stats.get("camp_shop_opened",0)),
		"camp_forge_opened":int(main.sim_stats.get("camp_forge_opened",0)),
		"potion_bought":int(main.sim_stats.get("potion_bought",0)),
		"potion_used":int(main.sim_stats.get("potion_used",0)),
		"gear_bought":int(main.sim_stats.get("gear_bought",0)),
		"gear_upgraded":int(main.sim_stats.get("gear_upgraded",0)),
		"personal_gold_spent_shop":int(main.sim_stats.get("personal_gold_spent_shop",0)),
		"personal_gold_spent_forge":int(main.sim_stats.get("personal_gold_spent_forge",0)),
		"shop_tax_gold":int(main.sim_stats.get("shop_tax_gold",0)),
		"shop_tax_count":int(main.sim_stats.get("shop_tax_count",0)),
		"talent_tree_learned":int(main.sim_stats.get("talent_tree_learned",0)),
		"skill_points_spent":int(main.sim_stats.get("skill_points_spent",0)),
		"revive_gold_spent":int(main.sim_stats.get("revive_gold_spent",0)),
		"goblin_revived":int(main.sim_stats.get("goblin_revived",0)),
		"lair_destroyed":int(main.sim_stats.get("lair_destroyed",0)),
		"bot_camps":int(_bot_counters.get("bot_camps",0)),
		"bot_retreats":int(_bot_counters.get("bot_retreats",0)),
		"bot_defends":int(_bot_counters.get("bot_defends",0)),
		"bot_camp_ticks":int(_bot_counters.get("bot_camp_ticks",0)),
		"king_damage_taken":int(main.sim_stats.get("king_damage_taken",0)),
		"pressure_wave_enemies":int(main.sim_stats.get("pressure_wave_enemies",0)),
		"lair_sally":int(main.sim_stats.get("lair_sally",0)),
		"camp_rat_spawned":int(main.sim_stats.get("camp_rat_spawned",0)),
		"lose_reason":str(main.last_lose_reason),
		"pressure_end":int(main.world_pressure_level),
		"king_hit_count":int(main.sim_stats.get("king_hit_count",0)),
		"camp_king_heal":int(main.sim_stats.get("camp_king_heal",0))}
