extends SceneTree

const SpriteStorage = preload("res://scripts/sprite_storage.gd")
const RunMetrics = preload("res://scripts/run_metrics.gd")

# Minimal GDScript tests for Goblin King prototype.
# Run (Godot 4): godot4 --headless --path . -s tests/run_tests.gd

class StubWorld extends Node:
	var world_pressure_level: int = 0
	var stats: Dictionary = {}
	var king_upgrades: Array = []
	var noise_pos: Vector2 = Vector2.ZERO
	var enemies_list: Array = []
	var goblins_list: Array = []
	var lairs_list: Array = []
	var stimuli_list: Array = []
	var villages_list: Array = []
	var gold: int = 0
	var human_anger: int = 0
	var sallies: int = 0
	var last_mode: String = ""
	var last_min_count: int = 0
	var king: Node = null
	var sim_active: bool = true
	var filter_stimuli_by_kind: bool = false
	var recorded_decisions: Array = []
	var world_events: Array = []
	var spawned_homes: Array = []
	var map: Node = null
	var MAX_GOBLINS: int = 20
	var spawned_goblin_types: Array = []
	var make_enemy_on_spawn: bool = false
	var spawned_enemies: Array = []
	var guardian_ref: Node = null
	var tile_size: int = 32
	var camp_node: Node = null
	func get_active_camp() -> Node:
		return camp_node
	func get_guardian() -> Node:
		return guardian_ref
	func _spawn_goblin(t: int, _p: Vector2) -> void:
		spawned_goblin_types.append(t)
	func is_sim_active() -> bool:
		return sim_active
	func get_enemies() -> Array:
		return enemies_list
	func get_goblins() -> Array:
		return goblins_list
	func get_lairs() -> Array:
		return lairs_list
	func get_stimuli(kind: String = "") -> Array:
		if not filter_stimuli_by_kind or kind == "":
			return stimuli_list
		var out: Array = []
		for s: Variant in stimuli_list:
			if not is_instance_valid(s) or not ("stimulus_type" in s):
				continue
			var st: int = int(s.stimulus_type)
			if kind == "food" and st == int(s.StimulusType.FOOD): out.append(s)
			elif kind == "gold" and st == int(s.StimulusType.GOLD): out.append(s)
			elif kind == "drum" and st == int(s.StimulusType.DRUM): out.append(s)
			elif kind in ["whip", "collection_flag"] and st == int(s.StimulusType.WHIP): out.append(s)
			elif kind == "stone" and st == int(s.StimulusType.STONE): out.append(s)
			elif kind == "explore" and st == int(s.StimulusType.EXPLORE): out.append(s)
			elif kind == "flag" and st == int(s.StimulusType.FLAG): out.append(s)
			elif kind == "bounty" and st == int(s.StimulusType.BOUNTY): out.append(s)
			elif kind == "village_raid" and st == int(s.StimulusType.VILLAGE_RAID): out.append(s)
		return out
	func get_food_upgrade_multiplier() -> float:
		return 1.4 if king_upgrades.has("hearty_stew_pot") else 1.0
	func get_villages() -> Array:
		return villages_list
	func get_human_combatants() -> Array:
		return []
	func inc_stat(n: String, amt: int = 1) -> void:
		stats[n] = int(stats.get(n, 0)) + amt
	func has_king_upgrade(id: String) -> bool:
		return king_upgrades.has(id)
	func record_world_event(_event: String, _meta: Dictionary = {}) -> void:
		world_events.append({"event": _event, "meta": _meta})
	func _spawn_enemy_home(type: int, pos: Vector2, home: Vector2, _patrol: Array, smart: bool = false, _lair: Node = null, role: String = "stray") -> Node:
		spawned_homes.append({"type": type, "pos": pos, "home": home, "smart": smart, "role": role})
		if not make_enemy_on_spawn:
			return null
		var sg = StubGuardEnemy.new()
		sg.enemy_type = type
		sg.global_position = pos
		sg.home_pos = home
		sg.role = role
		add_child(sg)
		spawned_enemies.append(sg)
		return sg
	func record_decision(d: Dictionary) -> void:
		recorded_decisions.append(d)
	func add_gold(amount: int) -> void:
		gold += amount
	func add_human_anger(amount: int, reason: String = "") -> void:
		var old_val: int = human_anger
		human_anger = clampi(human_anger + amount, 0, 100)
		var delta: int = human_anger - old_val
		if delta > 0:
			inc_stat("human_anger_added", delta)
			record_world_event("human_anger_change", {"old": old_val, "new": human_anger, "delta": delta, "reason": reason})
	func notify_village_loot(_v: Node, _g: Node, _r: Dictionary) -> void:
		inc_stat("village_building_looted")
	func notify_village_looted(_v: Node) -> void:
		inc_stat("village_looted")
	func notify_village_recovered(_v: Node) -> void:
		inc_stat("village_recovered")
	func notify_village_state(_v: Node, _old: int, _new: int) -> void:
		pass
	func notify_villager_killed(_v: Node, villager: Node, _attacker: Node) -> void:
		inc_stat("villager_killed")
		var is_elder: bool = villager != null and ("role" in villager) and str(villager.role) == "elder"
		add_human_anger(15 if is_elder else 10, "villager_killed")
	var punitive_ended: Array = []
	func notify_punitive_squad_ended(_squad: Node, result: String) -> void:
		punitive_ended.append(result)
		if result == "defeated":
			inc_stat("punitive_squad_defeated")
		else:
			inc_stat("punitive_squad_withdrew")
	func pick_punitive_exit_point(pos: Vector2) -> Vector2:
		return pos
	func notify_punitive_squad_finished(_squad: Node) -> void:
		pass
	func get_recent_noise(_pos: Vector2, _max_dist: float = 220.0, _max_age: float = 6.0) -> Vector2:
		return noise_pos
	func promote_lair_sally(_lair: Node, min_count: int = 0, mode: String = "promote") -> bool:
		last_min_count = min_count
		last_mode = mode
		sallies += 1
		return true

class StubKing extends Node2D:
	var under_attack_timer: float = 0.0
	var hp: int = 100
	var max_hp: int = 100
	var has_target: bool = true
	var free_slot_available: bool = false
	var attached_carriers: int = 0
	var carriers_needed: int = 4
	func can_move() -> bool:
		return true
	func has_free_slot() -> bool:
		return free_slot_available
	func take_damage(amount: int, _attacker: Node = null) -> void:
		hp = maxi(0, hp - maxi(1, amount))

class StubSquadMap extends Node:
	const tile_size: int = 32
	func get_path_world(_from: Vector2, to: Vector2) -> PackedVector2Array:
		return PackedVector2Array([to])
	func world_to_grid(p: Vector2) -> Vector2i:
		return Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
	func grid_to_world(c: Vector2i) -> Vector2:
		return Vector2(c.x * 32.0, c.y * 32.0)
	func is_walkable(_c: Vector2i) -> bool:
		return true

class StubBiomeMap extends Node:
	const tile_size: int = 32
	func get_biome_at_world(p: Vector2) -> String:
		if p.x < 200.0:
			return "meadow"
		if p.x < 400.0:
			return "dark_forest"
		return "bog"
	func get_biome_at_cell(c: Vector2i) -> String:
		return get_biome_at_world(Vector2(c.x * tile_size, c.y * tile_size))
	func world_to_grid(p: Vector2) -> Vector2i:
		return Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
	func grid_to_world(c: Vector2i) -> Vector2:
		return Vector2(c.x * 32.0, c.y * 32.0)
	func is_walkable(_c: Vector2i) -> bool:
		return true
	func find_nearest_walkable(c: Vector2i, _max_radius: int = 18) -> Vector2i:
		return c

class StubNoPathSquadMap extends Node:
	func get_path_world(_from: Vector2, _to: Vector2) -> PackedVector2Array:
		return PackedVector2Array()

class DummyTarget extends Node2D:
	var hp: int = 25
	var max_hp: int = 25
	var alive: bool = true
	func take_damage(amount: int, _attacker: Node = null) -> void:
		if not alive:
			return
		hp = maxi(0, hp - maxi(1, amount))
		if hp <= 0:
			alive = false

class DummyEnemy extends Node2D:
	var enemy_type: int = 0
	var alive: bool = true
	var hp: int = 20
	var max_hp: int = 20
	var level: int = 1
	var armor: int = 0

class DummyTowerEnemy extends Node2D:
	var alive: bool = true
	var hp: int = 20
	var max_hp: int = 20
	var hunts_king: bool = false
	var role: String = "resident"
	var is_camp_vermin: bool = false
	var is_villager: bool = false
	var is_punitive: bool = false
	var is_human_soldier: bool = false
	var neutral: bool = false
	var provoked: bool = false
	var last_attacker: Node = null
	func take_damage(amount: int, attacker: Node = null) -> void:
		if not alive:
			return
		last_attacker = attacker
		hp = maxi(0, hp - maxi(1, amount))
		if hp <= 0:
			alive = false

class StraightLineMap extends Node:
	const tile_size: int = 32
	func get_path_world(from_p: Vector2, to_p: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		var steps: int = maxi(1, int(ceil(from_p.distance_to(to_p) / 32.0)))
		for i in range(1, steps + 1):
			out.append(from_p.lerp(to_p, float(i) / float(steps)))
		return out
	func world_to_grid(p: Vector2) -> Vector2i:
		return Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
	func grid_to_world(c: Vector2i) -> Vector2:
		return Vector2(c.x * 32.0, c.y * 32.0)
	func is_walkable(c: Vector2i) -> bool:
		# Прямоугольная «стена» по бокам, сверху/снизу свободно для обхода.
		return c.y >= -20 and c.y <= 20 and c.x >= -5 and c.x <= 30

class FakeLootVillage extends Node2D:
	var village_id: int = 99
	var loot_left: int = 2
	func has_loot() -> bool:
		return loot_left > 0
	func can_loot(kind: String, index: int) -> bool:
		return loot_left > 0 and kind == "barn" and index == 0

class StubLair extends Node2D:
	var lair_id: int = 1
	var alive: bool = true
	var treasure: int = 0
	var added_total: int = 0
	func add_treasure(amount: int) -> void:
		added_total += amount
		treasure += amount

class StubExpEnemy extends Node2D:
	var alive: bool = true
	var state: int = 0
	var neutral: bool = false
	var provoked: bool = false
	var role: String = "stray"
	var home_pos: Vector2 = Vector2(900, 900)

class StubSallyLair extends Node2D:
	var lair_id: int = 7
	var alive: bool = true
	var roam_radius: float = 600.0
	var sally_duration: float = 110.0
	var retreat_hp_ratio: float = 0.2
	var bound: int = 0
	func get_leader() -> Node:
		return null
	func get_bound_count() -> int:
		return bound
	func effective_bound_cap() -> int:
		return 5

class StubCarryKing extends Node2D:
	var under_attack_timer: float = 0.0
	var hp: int = 140
	var max_hp: int = 140
	var has_target: bool = true
	var free_slot_available: bool = false
	var attached_carriers: int = 4
	var carriers_needed: int = 4
	var can_move_ok: bool = true
	var detached: bool = false
	var last_attacker: Node = null
	func can_move() -> bool:
		return can_move_ok
	func has_free_slot() -> bool:
		return free_slot_available
	func detach(_g: Node) -> void:
		detached = true
	func take_damage(amount: int, _attacker: Node = null) -> void:
		hp = maxi(0, hp - maxi(1, amount))

class StubGuardEnemy extends Node2D:
	var enemy_type: int = 0
	var alive: bool = true
	var hp: int = 20
	var max_hp: int = 20
	var level: int = 1
	var level_cap: int = 4
	var role: String = "guard"
	var home_pos: Vector2 = Vector2.ZERO
	var recalc_calls: int = 0
	func _recalc_stats() -> void:
		recalc_calls += 1
		max_hp = 20 + (level - 1) * 10
		hp = max_hp

class StubIdleCamp extends Node2D:
	var active: bool = true
	var tents: Array = []
	func is_near_tent(pos: Vector2) -> bool:
		for t_v: Variant in tents:
			if pos.distance_to(t_v) <= 110.0:
				return true
		return false

class StubLiveHost extends Node:
	var king: Node2D = null
	var map: Variant = null
	var world_pressure_level: int = 7
	var expedition: Variant = null
	var sim_stats: Dictionary = {"key_fragments_collected": 2}
	var gold: int = 55
	var phase: int = 0
	var start_seed: int = 123
	var decision_log: Array = []
	var world_event_log: Array = []
	var telemetry_log: Variant = null
	var _live_elapsed: float = 12.5
	var _live_session_id: String = "test_live"
	var _live_started_at: String = "2026-12-29T00:00:00"
	var _live_git_sha: String = "testsha"
	var _live_godot_version: String = "test"
	var _live_state_counts: Dictionary = {"goblin": {}, "enemy": {}}
	var _live_timeline: Array = []
	func get_goblins() -> Array:
		return []
	func get_enemies() -> Array:
		return []

class StubPressureMap extends Node:
	var tile_size: int = 32
	var map_width: int = 64
	var map_height: int = 48
	var map_seed: int = 12345
	func world_to_grid(p: Vector2) -> Vector2i:
		return Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
	func grid_to_world(c: Vector2i) -> Vector2:
		return Vector2(c.x * 32.0, c.y * 32.0)
	func is_walkable(_c: Vector2i) -> bool:
		return true
	func find_nearest_walkable(c: Vector2i, _r: int = 8) -> Vector2i:
		return c
	func get_path_world(from_p: Vector2, to_p: Vector2) -> PackedVector2Array:
		return PackedVector2Array([from_p, to_p])
	func get_biome_at_world(_p: Vector2) -> String:
		return "meadow"

var _passed := 0
var _failed := 0

func _init() -> void:
	print("[TEST] Starting tests")
	_test_stimulus_take()
	_test_goblin_base_stats()
	_test_bravado_ambition()
	_test_goblin_start_motivation()
	_test_enemy_defaults()
	_test_reward_marker_fields()
	_test_combat_power_formula()
	_test_attack_ratio_thresholds()
	_test_bounty_reward_pickup()
	_test_explore_reward_claim()
	_test_lair_config_and_bound_cap()
	_test_enemy_lair_states_and_exp()
	_test_stimulus_lair_bounty()
	_test_camp_config_and_logic()
	_test_camp_vermin_enemy_flags()
	_test_peon_sheet_asset()
	_test_sprite_storage_layout()
	_test_goblin_warrior_ai_assets()
	_test_melee_attack_animation_sync()
	_test_goblin_peon_ai_assets()
	_test_goblin_gatherer_and_carrier_ai_assets()
	_test_enemy_king_textures()
	_test_surface_tile_blending()
	_test_map_and_blind_tools()
	_test_map_generation_route_v2()
	_test_biome_objects_in_maps()
	_test_mapgen_weights()
	_test_water_layer()
	_test_distance_field()
	_test_start_cache()
	_test_lair_snap_rejection()
	_test_region_majority()
	_test_sim_hotpaths()
	_test_p0_balance_and_talents()
	_test_policy_tree()
	_test_policy_p1_sync()
	_test_policy_hysteresis_p0()
	_test_gold_motivation_p0()
	_test_ai_motivation_rebalance_p0()
	_test_stone_replenishment_p0()
	_test_collection_flag_replaces_whip()
	_test_world_scavenging_p0()
	_test_hostile_cache_p0()
	_test_spawn_order()
	_test_king_threat_selection()
	_test_raid_filtering()
	_test_stimulus_index()
	_test_run_metrics_helper()
	_test_economy_p0_fixes()
	_test_telemetry_review_fixes()
	_test_archer_drummer_ai_and_range()
	_test_flee_escort_and_party()
	_test_carrier_relay_idle_fallback_and_live_telemetry()
	_test_monster_life_and_passive_xp()
	_test_p1_world_automation()
	_test_p2_world_automation()
	_test_analyst_p0_fixes()
	_test_revive_and_leaders()
	_test_camp_shop()
	_test_review_regressions()
	_test_stage1_telemetry_fixes()
	_test_inventory_module()
	_test_stage5_simulation_resilience()
	_test_stage6_fixes()
	_test_stage7a_optimizations()
	_test_stage7c_optimizations()
	_test_stage7b_optimizations()
	_test_stage10_11_extraction()
	_test_stage8_map_320x240()
	_test_stage9_world_facade()
	_test_stage_b1_hooks()
	_test_stage_b2_wave_pools()
	_test_stage_c_lairs_guards_bosses()
	_test_stage_world_balance_fixes()
	_test_local_life_leash()
	_test_goblin_development()
	_test_balance_p0_p1_round()
	_test_hostile_villages_p0()
	_test_punitive_squad_p1()
	_test_nav_lifecycle_review_fixes()
	_test_architecture_modules()
	_test_lair_defense_and_damage()
	_test_p1_difficulty_and_defense_fixes()
	_test_expedition_and_new_goals()
	_test_talent_tree_p1()
	_test_p0_p1_world_sync()
	_test_stage_a_catalog_and_sprites()
	_test_pause_and_reward_split()
	_test_carrier_need_antideadlock()
	_test_king_survivability_p0()
	_test_survival_and_waves_p0()
	_test_all_scripts_load()
	_test_biome_idle_fallback()
	_test_enemy_multipliers_survive_levelup()
	_test_meat_drops_and_appetite()
	_test_ui_assets_layout()
	_test_kartinochki_assets()
	_test_ai_debug_snapshot()
	_test_ai_threat_events()
	_test_ai_curves()
	_test_ai_profiles()
	_test_drive_telemetry()
	_test_profile_curve_dispatch()
	_test_profile_weights()
	print("[TEST] Done. passed=%d failed=%d" % [_passed, _failed])
	if _failed > 0:
		quit(1)
	else:
		quit(0)

func _assert(cond: bool, name: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", name)
	else:
		_failed += 1
		push_error("[FAIL] " + name)
		print("[FAIL] ", name)

func _test_stimulus_take() -> void:
	var s = load("res://scripts/stimulus.gd").new()
	_assert(s.taken == false, "stimulus default not taken")
	var ok = s.take()
	_assert(ok == true, "stimulus take returns true")
	var ok2 = s.take()
	_assert(ok2 == false, "stimulus second take returns false")
	s.free()

func _test_goblin_base_stats() -> void:
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	_assert(g.max_hp > 0, "goblin max_hp > 0")
	_assert(g.attack_damage > 0, "goblin attack_damage > 0")
	_assert(g.move_speed > 0, "goblin move_speed > 0")
	# level up should increase stats
	var hp_before = g.max_hp
	var dmg_before = g.attack_damage
	g.gain_exp(g.exp_to_next)
	_assert(g.level == 2, "goblin leveled up")
	_assert(g.max_hp >= hp_before, "max_hp increased or same")
	_assert(g.attack_damage >= dmg_before, "damage increased or same")
	g.free()

func _test_bravado_ambition() -> void:
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	var a1 = g._ambition()
	var b1 = g._bravado()
	g.level = 5
	g.strength = 10
	g.agility = 10
	g.armor = 5
	g._recalc_stats()
	var a2 = g._ambition()
	var b2 = g._bravado()
	_assert(a2 >= a1, "ambition grows with level/stats")
	_assert(b2 >= b1, "bravado grows with level/stats")
	_assert(b2 <= 1.0, "bravado clamped <= 1")
	g.free()

func _test_goblin_start_motivation() -> void:
	var g = load("res://scripts/goblin.gd").new()
	g.carry_motivation = 100.0
	_assert(g.carry_motivation == 100.0, "start motivation can be set to 100")
	g.free()

func _test_enemy_defaults() -> void:
	var e = load("res://scripts/enemy.gd").new()
	e.enemy_type = e.EnemyType.RAT
	e._apply_type_stats()
	_assert(e.max_hp > 0, "enemy hp > 0")
	_assert(e.attack_damage > 0, "enemy dmg > 0")
	_assert(e.home_radius > 0, "enemy home radius > 0")
	var hp1: int = e.max_hp
	var dmg1: int = e.attack_damage
	e._recalc_stats()
	_assert(e.max_hp == hp1, "enemy recalc does not compound hp")
	_assert(e.attack_damage == dmg1, "enemy recalc does not compound dmg")
	e.free()

func _test_reward_marker_fields() -> void:
	var s = load("res://scripts/stimulus.gd").new()
	s.stimulus_type = s.StimulusType.BOUNTY
	s.reward_gold = 8
	s.reward_exp = 12
	_assert(s.reward_gold == 8, "reward gold set")
	_assert(s.reward_exp == 12, "reward exp set")
	var s2 = load("res://scripts/stimulus.gd").new()
	s2.stimulus_type = s2.StimulusType.EXPLORE
	_assert(int(s2.stimulus_type) == int(s2.StimulusType.EXPLORE), "explore type exists")
	s.free(); s2.free()

func _test_combat_power_formula() -> void:
	var G = load("res://scripts/goblin.gd")
	# peon-like vs brute-like (approx real stats)
	var peon_p: float = G.calc_power_from_stats(5, 0.81, 28, 1, 20.0, 3, 20.0)
	var brute_p: float = G.calc_power_from_stats(11, 1.18, 47, 3, 20.0, 1, 20.0)
	_assert(brute_p > peon_p, "brute stronger than peon")
	var two_peons: float = peon_p * 2.0
	var ratio_2v1: float = G.calc_attack_ratio(two_peons, brute_p)
	var ratio_1v1: float = G.calc_attack_ratio(peon_p, brute_p)
	_assert(ratio_2v1 > ratio_1v1, "2 peons have better ratio than 1 peon")
	_assert(ratio_2v1 > 0.6, "2 peons vs brute ratio is meaningful")
	# ranged penalty/bonus at distance
	var archer_close: float = G.calc_power_from_stats(5, 1.4, 16, 1, 140.0, 1, 30.0)
	var archer_far: float = G.calc_power_from_stats(5, 1.4, 16, 1, 140.0, 1, 120.0)
	_assert(archer_far > archer_close, "ranged enemy more dangerous at distance")

func _test_attack_ratio_thresholds() -> void:
	var G = load("res://scripts/goblin.gd")
	var req_no_bounty: float = G.calc_required_attack_ratio(0.0, false)
	var req_bounty: float = G.calc_required_attack_ratio(1.0, false)
	var req_defend: float = G.calc_required_attack_ratio(0.0, true)
	_assert(abs(req_no_bounty - 1.00) < 0.001, "base required ratio 1.00")
	_assert(req_bounty < req_no_bounty, "bounty lowers required ratio")
	_assert(req_defend < req_no_bounty, "defend king lowers required ratio")
	_assert(req_defend >= 0.45, "defend ratio has floor")
	# group example: solo peon should not attack brute; 2 can with bounty
	var peon_p: float = G.calc_power_from_stats(5, 0.81, 28, 1, 20.0, 3, 20.0)
	var brute_p: float = G.calc_power_from_stats(11, 1.18, 47, 3, 20.0, 1, 20.0)
	var ratio1: float = G.calc_attack_ratio(peon_p, brute_p)
	var ratio2: float = G.calc_attack_ratio(peon_p * 2.0, brute_p)
	var ratio3: float = G.calc_attack_ratio(peon_p * 3.0, brute_p)
	_assert(ratio1 < req_no_bounty, "1 peon should not attack brute")
	_assert(ratio2 < req_no_bounty, "2 peons should not attack brute without bounty")
	_assert(ratio2 >= req_bounty, "2 peons can attack brute with bounty")
	_assert(ratio3 > req_no_bounty, "3 peons can attack brute")

func _test_bounty_reward_pickup() -> void:
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	_assert(g.personal_gold == 0, "personal gold starts at 0")
	g.receive_bounty_reward(8, 12, "kill")
	_assert(g.personal_gold == 8, "kill reward gives personal gold")
	_assert(g.exp_points > 0 or g.level > 1, "kill reward gives exp")
	g.free()

func _test_explore_reward_claim() -> void:
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.receive_bounty_reward(5, 10, "explore")
	_assert(g.personal_gold == 5, "explore reward gives personal gold")
	_assert(g.exp_points == 10 or g.level > 1, "explore reward gives exp")
	g.free()

func _test_lair_config_and_bound_cap() -> void:
	var L = load("res://scripts/lair.gd")
	var all_cfg: Dictionary = L.get_config_all()
	_assert(all_cfg.size() >= 3, "lair config has 3 settlement types")
	var rat: Dictionary = L.get_config("rat_nest")
	_assert(rat["bound_cap"] >= rat["base_bound"], "rat nest cap >= base bound")
	_assert(rat["exit_interval"] >= 100.0, "lair exit interval tuned for long runs")
	_assert(rat["max_hp"] >= 60, "rat nest hp sized for settlement assault")
	for k: String in ["rat_nest", "bandit_camp", "brute_den"]:
		_assert(float(L.get_config(k).get("retreat_hp_ratio", 0.0)) >= 0.24, "lair sally retreats early enough: " + k)
	var l = L.new()
	l.poi_type = "rat_nest"
	l.setup(null, null, null, Vector2.ZERO, 7, 12345)
	_assert(l.lair_id == 7, "lair id assigned")
	_assert(l.hp == l.max_hp, "lair starts at full hp")
	_assert(l.get_bound_count() == 0, "bound count computed from live enemies")
	_assert(l.can_spawn_more(), "empty lair can spawn")
	_assert(l.lair_name_ru != "", "lair has russian name")
	l.trigger_alarm_visual()
	_assert(l._alarm_flash > 0.0, "lair alarm visual triggers")
	l.tick(4.0)
	_assert(l._alarm_flash == 0.0, "lair alarm visual decays")
	l.take_damage(10)
	_assert(l.hp == l.max_hp - 10, "lair takes damage")
	l.take_damage(l.max_hp)
	_assert(not l.alive, "lair dies at zero hp")
	l.free()

func _test_enemy_lair_states_and_exp() -> void:
	var E = load("res://scripts/enemy.gd")
	_assert(int(E.EnemyState.ROAM) == 8, "ROAM appended at enum index 8")
	_assert(int(E.EnemyState.RETREAT) == 9, "RETREAT appended at enum index 9")
	var e = E.new()
	e.level_cap = 2
	e.exp_to_next_base = 10
	e.exp_to_next = 10
	e.gain_exp(100)
	_assert(e.level == 2, "enemy exp capped by level_cap")
	_assert(e.exp_points < e.exp_to_next, "enemy exp does not overflow cap")
	e.free()
	var e2 = E.new()
	e2.enemy_type = E.EnemyType.RAT
	e2.level = 1
	e2._recalc_stats()
	var hp_l1: int = e2.max_hp
	e2.level = 2
	e2._recalc_stats()
	_assert(e2.max_hp - hp_l1 == 3, "P0: enemy hp scales multiplicatively per level")
	e2.free()

func _test_stimulus_lair_bounty() -> void:
	var s = load("res://scripts/stimulus.gd").new()
	_assert(s.target_lair == -1, "stimulus has no lair target by default")
	s.target_lair = 7
	_assert(s.target_lair == 7, "stimulus can target lair")
	s.free()

func _test_camp_config_and_logic() -> void:
	var C = load("res://scripts/camp.gd")
	var cfg: Dictionary = C.get_config_all()
	_assert(int(cfg.get("max_tents", 0)) >= 1, "camp has tents config")
	_assert(float(cfg.get("idle_to_form", 0.0)) >= 10.0, "camp forms after long idle")
	_assert(float(cfg.get("heal_stop_max", 0.0)) <= 0.75, "camp heal capped below full HP")
	_assert(int(cfg.get("max_rats_total", 0)) <= 10, "camp rats capped (anti-AFK)")
	var c = C.new()
	# fake minimal setup without world/map
	c.camp_id = 9
	c.anchor = Vector2(100, 100)
	c.tents.assign([Vector2(100, 100)])
	c.piles.assign([{"pos": Vector2(150, 150), "level": 0}])
	c.active = true
	_assert(c.is_near_tent(Vector2(110, 100)), "tent detects nearby goblin")
	_assert(not c.is_near_tent(Vector2(400, 400)), "tent ignores far goblin")
	_assert(c.get_level() == 0, "camp starts at pile level 0")
	c.piles[0]["level"] = 2
	_assert(c.get_level() == 2, "camp level reflects pile growth")
	c.free()

func _test_camp_vermin_enemy_flags() -> void:
	var e = load("res://scripts/enemy.gd").new()
	_assert(e.is_camp_vermin == false, "enemy not camp vermin by default")
	_assert(e.camp_id == -1, "enemy has no camp id by default")
	e.is_camp_vermin = true
	e.camp_id = 3
	_assert(e.is_camp_vermin == true, "camp vermin flag set")
	_assert(e.camp_id == 3, "camp id set")
	e.free()



func _test_peon_sheet_asset() -> void:
	var sheets: Dictionary = {
		"goblin_peon": [256, 512], "goblin_carrier": [256, 512], "goblin_warrior": [256, 512],
		"goblin_gatherer": [256, 512], "goblin_archer": [256, 512], "goblin_drummer": [256, 512],
		"enemy_archer": [256, 512], "enemy_road_raider": [256, 512], "enemy_brute": [320, 640],
		"enemy_rat": [256, 512], "enemy_wild_boar": [256, 512], "enemy_forest_spider": [256, 512],
		"king": [256, 256],
	}
	for cid: String in sheets.keys():
		var path: String = SpriteStorage.sheet_path(cid)
		var tex: Variant = load(path) if ResourceLoader.exists(path) else null
		_assert(tex is Texture2D, "sprite sheet loads: " + cid)
		if tex is Texture2D:
			_assert(tex.get_width() == int(sheets[cid][0]) and tex.get_height() == int(sheets[cid][1]), "sprite sheet size: " + cid)
	var g = load("res://scripts/goblin.gd").new()
	for gt: int in [g.GoblinType.PEON, g.GoblinType.CARRIER, g.GoblinType.WARRIOR, g.GoblinType.GATHERER, g.GoblinType.ARCHER, g.GoblinType.DRUMMER]:
		g.goblin_type = gt
		var sid: String = g._goblin_sheet_id()
		_assert(ResourceLoader.exists(SpriteStorage.sheet_path(sid)), "goblin type sheet mapped: " + sid)
	g.goblin_type = g.GoblinType.PEON
	_assert(g._sprite_dir_col(Vector2(0, 1)) == 0, "sprite dir down col 0")
	_assert(g._sprite_dir_col(Vector2(-1, 0)) == 1, "sprite dir left col 1")
	_assert(g._sprite_dir_col(Vector2(1, 0)) == 2, "sprite dir right col 2")
	_assert(g._sprite_dir_col(Vector2(0, -1)) == 3, "sprite dir up col 3")
	g.state = g.State.CARRYING
	_assert(g._sprite_action_row(true, false) == 2, "carry maps to row 2")
	g.state = g.State.FLEEING
	_assert(g._sprite_action_row(true, false) == 6, "flee maps to row 6")
	g.state = g.State.HEALING
	_assert(g._sprite_action_row(false, false) == 7, "heal maps to rest row 7")
	g.free()
	var E = load("res://scripts/enemy.gd")
	var e = E.new()
	for et: int in range(E.EnemyType.size()):
		e.enemy_type = et
		var eid: String = e._enemy_sheet_id()
		_assert(ResourceLoader.exists(SpriteStorage.sheet_path(eid)), "enemy type sheet mapped: " + eid)
	e.free()


func _test_goblin_warrior_ai_assets() -> void:
	var anims: Array = ["idle", "walk", "attack", "death"]
	for anim: String in anims:
		for i in range(4):
			var path: String = "res://assets/sprites/goblin_warrior_ai/frames/%s_%d.png" % [anim, i]
			var tex: Variant = load(path) if ResourceLoader.exists(path) else null
			_assert(tex is Texture2D, "warrior AI frame loads: %s_%d" % [anim, i])
			if tex is Texture2D:
				_assert(tex.get_width() == 208 and tex.get_height() == 256, "warrior AI frame size: %s_%d" % [anim, i])
	_assert(FileAccess.file_exists("res://assets/sprites/goblin_warrior_ai/goblin_warrior_ai.json"), "warrior AI metadata exists")
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.WARRIOR
	_assert(g._load_warrior_ai_frames() == true, "warrior AI frames load into goblin")
	for anim: String in anims:
		_assert(g._warrior_ai_frames.has(anim) and g._warrior_ai_frames[anim].size() == 4, "warrior AI anim loaded: " + anim)
	g.alive = true
	_assert(g._warrior_ai_desired_anim(false, false) == "idle", "warrior AI idle mapping")
	_assert(g._warrior_ai_desired_anim(true, false) == "walk", "warrior AI walk mapping")
	_assert(g._warrior_ai_desired_anim(false, true) == "attack", "warrior AI attack mapping")
	g.alive = false
	_assert(g._warrior_ai_desired_anim(false, false) == "death", "warrior AI death mapping")
	g.free()


func _test_melee_attack_animation_sync() -> void:
	var G = load("res://scripts/goblin.gd")
	var stub = StubWorld.new()
	stub.filter_stimuli_by_kind = true
	var sk = StubKing.new()
	sk.has_target = false
	sk.global_position = Vector2.ZERO

	# 1) Ближний воин: в ATTACKING, но далеко от цели — идёт шагом, без замаха/удара.
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.WARRIOR
	g._apply_type_base_stats()
	g._recalc_stats()
	g.hp = g.max_hp
	g.stones = 0
	g.global_position = Vector2.ZERO
	g.world = stub
	g.king = sk
	g.map = StubSquadMap.new()
	g.state = G.State.ATTACKING
	g._warrior_ai_ready = g._load_ai_frames()
	_assert(g._warrior_ai_ready, "anim sync: warrior AI frames ready")
	var foe = DummyTarget.new()
	foe.global_position = Vector2(160, 0)
	g._attack_target = foe
	g._attack_commit_cd = 2.0
	g._do_attack(0.016)
	g._update_warrior_ai_anim(0.016)
	_assert(g._warrior_anim == "walk" and not g._is_attack_strike_anim_active(), "anim sync: warrior far from target plays walk, not attack")
	_assert(g._sprite_action_row(true, g._is_attack_strike_anim_active()) == 1, "anim sync: sheet sprite uses walk row while closing in")
	_assert(foe.hp == foe.max_hp and g._attack_anim_t <= 0.0, "anim sync: no damage and no attack timer during approach")

	# Продолжаем сближение до радиуса удара — анимация остаётся ходьбой.
	foe.global_position = Vector2(60, 0)
	g.path = PackedVector2Array([foe.global_position])
	g.path_index = 0
	g.target_pos = foe.global_position
	g._do_attack(0.016)
	g._update_warrior_ai_anim(0.016)
	_assert(g._warrior_anim == "walk" and foe.hp == foe.max_hp, "anim sync: still approaching at 60px -> walk")

	# 2) Реальный удар в радиусе: урон нанесён в этом же тике, attack-анимация стартует с 0-го кадра.
	foe.global_position = Vector2(g.attack_range - 2.0, 0)
	g.path = PackedVector2Array()
	g.path_index = 0
	g._attack_cd = 0.0
	g._do_attack(0.016)
	_assert(foe.hp < foe.max_hp and g._attack_anim_t > 0.0 and g._attack_cd > 0.0, "anim sync: in-range attack deals damage and starts swing timer")
	g._update_warrior_ai_anim(0.016)
	_assert(g._warrior_anim == "attack" and g._is_attack_strike_anim_active(), "anim sync: strike anim active on hit frame")
	_assert(g._warrior_ai_current_frame() == (g._warrior_ai_frames["attack"] as Array)[0], "anim sync: attack frame 0 on damage frame")
	# Фаза продолжается следующие кадры, а не сбрасывается каждый тик.
	g._update_warrior_ai_anim(0.11)
	_assert(g._warrior_anim == "attack" and g._warrior_ai_current_frame() == (g._warrior_ai_frames["attack"] as Array)[1], "anim sync: attack animation advances phase")

	# После окна удара в радиусе (пока кулдаун) — стойка, а не бесконечный удар.
	g._attack_anim_t = 0.0
	g._update_warrior_ai_anim(0.016)
	_assert(g._warrior_anim == "idle" and not g._is_attack_strike_anim_active(), "anim sync: between swings at close range plays idle recovery")

	# 3) Метание камня: урон/расход камня синхронны с throw/attack-анимацией и рядом throw листа.
	var thr = G.new()
	thr.alive = true
	thr.goblin_type = G.GoblinType.WARRIOR
	thr._apply_type_base_stats()
	thr._recalc_stats()
	thr.hp = thr.max_hp
	thr.global_position = Vector2.ZERO
	thr.world = stub
	thr.king = sk
	thr.map = StubSquadMap.new()
	thr.state = G.State.ATTACKING
	thr._warrior_ai_ready = thr._load_ai_frames()
	thr.stones = 2
	var foe2 = DummyTarget.new()
	foe2.global_position = Vector2(90, 0)
	thr._attack_target = foe2
	thr._attack_cd = 0.0
	thr._do_attack(0.016)
	_assert(thr.stones == 1 and foe2.hp < foe2.max_hp and thr._last_attack_was_throw, "anim sync: stone thrown in throw range deals damage")
	thr._update_warrior_ai_anim(0.016)
	_assert(thr._is_attack_strike_anim_active() and thr._warrior_anim == "attack" and thr._sprite_action_row(false, true) == 4, "anim sync: throw triggers throw animation/sheet row only on throw")
	# Бросок на кулдауне не крутит удар безостановочно после окна анимации.
	thr._attack_anim_t = 0.0
	thr._update_warrior_ai_anim(0.016)
	_assert(thr._warrior_anim == "idle", "anim sync: throw recovery uses idle between throws")

	# 4) Лучник: при приближении вне 150px идёт шагом/прицелом, стрельба идёт с shoot-анимацией в момент выстрела.
	var ar = G.new()
	ar.alive = true
	ar.goblin_type = G.GoblinType.ARCHER
	ar._apply_type_base_stats()
	ar._recalc_stats()
	ar.hp = ar.max_hp
	ar.stones = 0
	ar.global_position = Vector2.ZERO
	ar.world = stub
	ar.king = sk
	ar.map = StubSquadMap.new()
	ar.state = G.State.ATTACKING
	ar._warrior_ai_ready = ar._load_ai_frames()
	var foe3 = DummyTarget.new()
	foe3.global_position = Vector2(220, 0)
	ar._attack_target = foe3
	ar.path = PackedVector2Array([Vector2(150, 0)])
	ar.path_index = 0
	ar._do_attack(0.016)
	ar._update_warrior_ai_anim(0.016)
	_assert(ar._warrior_anim != "shoot" and not ar._is_attack_strike_anim_active(), "anim sync: archer does not shoot while out of range")
	foe3.global_position = Vector2(130, 0)
	ar.path = PackedVector2Array()
	ar._attack_cd = 0.0
	ar._do_attack(0.016)
	ar._update_warrior_ai_anim(0.016)
	_assert(foe3.hp < foe3.max_hp and ar._warrior_anim == "shoot", "anim sync: archer shoot anim plays on shot")

	g.free(); thr.free(); ar.free()
	foe.free(); foe2.free(); foe3.free()
	sk.free(); stub.free()

func _test_goblin_peon_ai_assets() -> void:
	var anims: Array = ["idle", "walk", "carry", "rest"]
	for anim: String in anims:
		for i in range(4):
			var path: String = "res://assets/sprites/goblin_peon_ai/frames/%s_%d.png" % [anim, i]
			var tex: Variant = load(path) if ResourceLoader.exists(path) else null
			_assert(tex is Texture2D, "peon AI frame loads: %s_%d" % [anim, i])
			if tex is Texture2D:
				_assert(tex.get_width() == 232 and tex.get_height() == 272, "peon AI frame size: %s_%d" % [anim, i])
	_assert(FileAccess.file_exists("res://assets/sprites/goblin_peon_ai/goblin_peon_ai.json"), "peon AI metadata exists")
	_assert(not ResourceLoader.exists("res://assets/sprites/goblin_peon_ai/frames/attack_0.png"), "old peon attack frames removed")
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.PEON
	_assert(g._load_ai_frames() == true, "peon AI frames load into goblin")
	for anim: String in anims:
		_assert(g._warrior_ai_frames.has(anim) and g._warrior_ai_frames[anim].size() == 4, "peon AI anim loaded: " + anim)
	g.alive = true
	g.state = g.State.IDLE
	_assert(g._warrior_ai_desired_anim(false, false) == "idle", "peon AI idle mapping")
	_assert(g._warrior_ai_desired_anim(true, false) == "walk", "peon AI walk mapping")
	g.state = g.State.CARRYING
	_assert(g._warrior_ai_desired_anim(true, false) == "carry", "peon AI carry mapping")
	g.state = g.State.ATTACKING
	_assert(g._warrior_ai_desired_anim(false, true) == "idle", "peon AI attack falls back to idle")
	g.state = g.State.HEALING
	_assert(g._warrior_ai_desired_anim(false, false) == "rest", "peon AI rest mapping")
	g.free()


func _test_goblin_gatherer_and_carrier_ai_assets() -> void:
	var anims: Array = ["idle", "walk", "gather", "rest"]
	for anim: String in anims:
		for i in range(4):
			var path: String = "res://assets/sprites/goblin_gatherer_ai/frames/%s_%d.png" % [anim, i]
			var tex: Variant = load(path) if ResourceLoader.exists(path) else null
			_assert(tex is Texture2D, "gatherer AI frame loads: %s_%d" % [anim, i])
			if tex is Texture2D:
				_assert(tex.get_width() == 232 and tex.get_height() == 272, "gatherer AI frame size: %s_%d" % [anim, i])
	_assert(FileAccess.file_exists("res://assets/sprites/goblin_gatherer_ai/goblin_gatherer_ai.json"), "gatherer AI metadata exists")
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.GATHERER
	_assert(g._ai_key() == "gatherer", "gatherer uses own AI frames")
	_assert(g._load_ai_frames() == true, "gatherer AI frames load into goblin")
	for anim: String in anims:
		_assert(g._warrior_ai_frames.has(anim) and g._warrior_ai_frames[anim].size() == 4, "gatherer AI anim loaded: " + anim)
	g.alive = true
	g.state = g.State.IDLE
	_assert(g._warrior_ai_desired_anim(false, false) == "idle", "gatherer AI idle mapping")
	_assert(g._warrior_ai_desired_anim(true, false) == "walk", "gatherer AI walk mapping")
	g.state = g.State.GATHERING
	_assert(g._warrior_ai_desired_anim(true, false) == "walk", "gatherer AI walks to gather target")
	_assert(g._warrior_ai_desired_anim(false, false) == "gather", "gatherer AI gather mapping")
	g.state = g.State.LOOTING
	_assert(g._warrior_ai_desired_anim(false, false) == "gather", "gatherer AI loot uses gather")
	g.state = g.State.HEALING
	_assert(g._warrior_ai_desired_anim(false, false) == "rest", "gatherer AI rest mapping")
	g.free()
	# Носильщик — это пеон: использует новые кадры пеона (carrier.png) и цикл carry.
	var c = load("res://scripts/goblin.gd").new()
	c.goblin_type = c.GoblinType.CARRIER
	_assert(c._ai_key() == "peon", "carrier is a peon: shares peon AI skin")
	_assert(c._has_ai_sprite() == true, "carrier has AI sprite")
	_assert(c._load_ai_frames() == true, "carrier loads peon AI frames")
	_assert(c._warrior_ai_frames.has("carry") and c._warrior_ai_frames.has("idle"), "carrier peon frames include carry/idle")
	c.free()


func _test_enemy_king_textures() -> void:
	var ids: Array = ["enemy_rat", "enemy_archer", "enemy_brute", "enemy_wild_boar", "enemy_forest_spider", "enemy_road_raider"]
	for cid: String in ids:
		var meta_txt: String = FileAccess.get_file_as_string(SpriteStorage.meta_path(cid))
		var meta: Variant = JSON.parse_string(meta_txt)
		var src: String = str(meta.get("source", "")) if meta is Dictionary else ""
		_assert(src.begins_with("art/concepts/GoblinKing/P2/"), "enemy P2 texture wired into sheet metadata: " + cid)


func _test_chunk_seams(M) -> void:
	# Четыре однотонные текстуры на пересечении чанков. В центре ожидаем
	# равные вклады красного, зелёного, синего и чёрного.
	var m = M.new()
	m.map_width = 17
	m.map_height = 17
	m.tile_size = 32
	m._surface_cache_ready = true
	var textures := []
	for color in [Color.RED, Color.GREEN, Color.BLUE, Color.BLACK]:
		var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
		image.fill(color)
		textures.append(image)
	var keys := ["rock:test", "test_grass", "test_road", "test_dirt"]
	for y in range(17):
		for x in range(17):
			var id := int(x >= 16) + 2 * int(y >= 16)
			m._surf_keys.append(keys[id])
			m._surf_imgs.append(textures[id])
	for cc in [Vector2i.ONE, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.ZERO]:
		var chunk: Image = m._ensure_chunk_texture(cc).get_image()
		var px := 511 if cc.x == 0 else 0
		var py := 511 if cc.y == 0 else 0
		var corner := chunk.get_pixel(px, py)
		_assert(absf(corner.r - 0.25) < 0.02 and absf(corner.g - 0.25) < 0.02 and absf(corner.b - 0.25) < 0.02, "equal four-way blend at chunk corner %s" % cc)
		if cc.y == 0:
			var edge := chunk.get_pixel(px, 16)
			_assert(absf(edge.r - 0.5) < 0.01 and absf(edge.g - 0.5) < 0.01, "rock blends across chunk border %s" % cc)
			_assert(chunk.get_pixel(16, 16) == textures[cc.x].get_pixel(0, 0), "tile centers retain original texture")
	for key in keys:
		M._masked_edge_cache.erase(key + "|32|14|50")
	m.free()

func _test_surface_tile_blending() -> void:
	var M = load("res://scripts/map_generator.gd")
	_test_chunk_seams(M)
	_assert(M._tile_blend_fade(32) == 14, "surface blend: fade width for 32px tiles is 14px")
	_assert(M._tile_blend_fade(2) == 0, "surface blend: tiny tiles disable blending")
	_assert(absf(M._tile_edge_alpha(0, 14, 0.80) - 0.80) < 0.001, "surface blend: edge alpha is full strength")
	_assert(M._tile_edge_alpha(14, 14, 0.80) == 0.0, "surface blend: alpha fades to zero")
	_assert(M._tile_edge_alpha(4, 14, 0.80) > M._tile_edge_alpha(9, 14, 0.80), "surface blend: alpha decreases with distance")
	var m = M.new()
	m.map_width = 14
	m.map_height = 12
	m.map_seed = 123
	var timg: Image = m._tex_as_image(M.BIOME_TEX_V1["meadow"])
	var masked: Array = m._masked_edges_for("test_surface_blend", timg, 32, 14)
	_assert(masked.size() == 8, "surface blend: four edge + four corner masks built")
	var ml: Image = masked[0] as Image
	var mr: Image = masked[1] as Image
	var mtl: Image = masked[4] as Image
	_assert(ml.get_size() == Vector2i(256, 256), "surface blend: mask texture size preserved")
	_assert(absf(ml.get_pixel(0, 0).a - 0.5) < 0.01 and ml.get_pixel(20, 0).a == 0.0, "surface blend: left edge alpha gradient")
	_assert(absf(mr.get_pixel(255, 0).a - 0.5) < 0.01 and mr.get_pixel(230, 0).a == 0.0, "surface blend: right edge alpha gradient")
	_assert(absf(mtl.get_pixel(0, 0).a - 0.25) < 0.01 and mtl.get_pixel(20, 20).a == 0.0, "surface blend: top-left corner alpha gradient")
	m.generate()
	var t0: int = Time.get_ticks_msec()
	var chunk0: ImageTexture = m._ensure_chunk_texture(Vector2i(0, 0))
	var dt: int = Time.get_ticks_msec() - t0
	_assert(chunk0 != null, "surface blend: map chunk texture built")
	if chunk0 != null:
		_assert(chunk0.get_width() == 14 * 32 and chunk0.get_height() == 12 * 32, "surface blend: single chunk covers small map")
	_assert(m.get_chunk_count() == Vector2i(1, 1), "map chunks: 14x12 map is one chunk")
	_assert(m.get_cached_chunk_count() == 1, "map chunks: built chunk is cached")
	var cache: Dictionary = M._masked_edge_cache
	_assert(cache.has("test_surface_blend|32|14|50"), "surface blend: edge masks cached")
	# Многочанковая карта: размеры крайних чанков и LRU-вытеснение.
	var m2 = M.new()
	m2.map_width = 20
	m2.map_height = 18
	m2.map_seed = 123
	m2.generate()
	_assert(m2.get_chunk_count() == Vector2i(2, 2), "map chunks: 20x18 map is 2x2 chunks")
	var c00: ImageTexture = m2._ensure_chunk_texture(Vector2i(0, 0), Rect2i())
	var c10: ImageTexture = m2._ensure_chunk_texture(Vector2i(1, 0), Rect2i())
	var c01: ImageTexture = m2._ensure_chunk_texture(Vector2i(0, 1), Rect2i())
	var c11: ImageTexture = m2._ensure_chunk_texture(Vector2i(1, 1), Rect2i())
	_assert(c00 != null and c00.get_width() == 16 * 32 and c00.get_height() == 16 * 32, "map chunks: full chunk is 512x512")
	_assert(c10 != null and c10.get_width() == 4 * 32 and c10.get_height() == 16 * 32, "map chunks: right edge chunk trimmed")
	_assert(c01 != null and c01.get_width() == 16 * 32 and c01.get_height() == 2 * 32, "map chunks: bottom edge chunk trimmed")
	_assert(c11 != null and c11.get_width() == 4 * 32 and c11.get_height() == 2 * 32, "map chunks: corner chunk trimmed both axes")
	_assert(m2._ensure_chunk_texture(Vector2i(5, 5), Rect2i()) == null, "map chunks: out-of-range chunk returns null")
	_assert(m2._visible_chunk_rect() == Rect2i(0, 0, 2, 2), "map chunks: off-tree fallback sees all chunks")
	# LRU: лимит 2 — при сборке третьего чанка самый старый вытесняется.
	m2.chunk_cache_limit = 2
	m2._chunks.clear(); m2._chunk_order.clear(); m2._chunk_build_count = 0; m2._chunk_evict_count = 0
	m2._ensure_chunk_texture(Vector2i(0, 0), Rect2i())
	m2._ensure_chunk_texture(Vector2i(1, 0), Rect2i())
	m2._ensure_chunk_texture(Vector2i(0, 1), Rect2i())
	_assert(m2.get_cached_chunk_count() <= 2 and int(m2._chunk_evict_count) >= 1, "map chunks: LRU cache respects limit")
	_assert(not m2._chunks.has(Vector2i(0, 0)) and m2._chunks.has(Vector2i(1, 0)) and m2._chunks.has(Vector2i(0, 1)), "map chunks: oldest chunk evicted first")
	var stats: Dictionary = m2.get_chunk_stats()
	_assert(int(stats.get("chunk_cells", 0)) == 16 and int(stats.get("chunk_px", 0)) == 512, "map chunks: stats expose chunk size")
	print("[TEST] surface blend build ms=%d (first chunk)" % dt)
	m2.free()
	m.free()


func _test_mapgen_weights() -> void:
	# Этап1 MapgenSpecReview: диагностические веса (без влияния на генерацию).
	var MW = load("res://scripts/mapgen_weights.gd")
	var res: Dictionary = MW.compute(64, 48, 101)
	var w: Array = res.get("weights", [])
	_assert(w.size() == 4, "mapgen weights: 4 biome weight arrays")
	_assert(w[0].size() == 64 * 48, "mapgen weights: grid size matches")
	# Нормализация: сумма весов ≈ 1 в каждой клетке.
	var sum_ok := true
	for i in range(0, 64 * 48, 97):
		var tot: float = 0.0
		for k in range(4):
			tot += float(w[k][i])
		if absf(tot - 1.0) > 0.01:
			sum_ok = false
	_assert(sum_ok, "mapgen weights: sum normalized to 1")
	# Детерминизм: тот же seed → те же веса.
	var res2: Dictionary = MW.compute(64, 48, 101)
	_assert(float(w[1][100]) == float(res2["weights"][1][100]), "mapgen weights: deterministic by seed")
	var res3: Dictionary = MW.compute(64, 48, 202)
	_assert(float(w[1][100]) != float(res3["weights"][1][100]) or float(w[2][500]) != float(res3["weights"][2][500]),
		"mapgen weights: different seed differs")
	# Сглаживание убирает одиночные островки (raw > smooth).
	var dom: Dictionary = MW.dominance_and_shares(w, 64 * 48)
	var raw_dom: Dictionary = MW.dominance_and_shares(res.get("raw", w), 64 * 48)
	var isl_smooth: int = MW.count_single_islands(dom.get("dominant", PackedInt32Array()), 64, 48)
	_assert(isl_smooth <= int(0.5 * 64 * 48), "mapgen weights: smoothed dominance has few islands (%d)" % isl_smooth)
	# Доли биомов sum до 1.
	var sh: Dictionary = dom.get("shares", {})
	var sh_sum: float = 0.0
	for k: String in MW.BIOMES:
		sh_sum += float(sh.get(k, 0.0))
	_assert(absf(sh_sum - 1.0) < 0.01, "mapgen weights: shares sum to 1")
	# Границы функций.
	_assert(MW.count_single_islands(PackedInt32Array([0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]), 4, 4) == 0,
		"mapgen weights: uniform dominance has 0 islands")
	var fld: PackedFloat32Array = MW.noise_field(8, 8, 7, 0.02, 3)
	_assert(fld.size() == 64 and float(fld[0]) >= 0.0 and float(fld[0]) <= 1.0, "mapgen weights: noise field in 0..1")
	var zeros: PackedFloat32Array = MW.smooth_gauss(PackedFloat32Array([1, 1, 1, 1]), 2, 2)
	_assert(absf(float(zeros[0]) - 1.0) < 0.0001, "mapgen weights: smooth of constant is constant")
	# Интеграция в map_generator (этап2): большая карта — биомы по весам (weights_v1) по умолчанию.
	var M = load("res://scripts/map_generator.gd")
	var gm = M.new()
	gm.map_width = 240
	gm.map_height = 180
	gm.map_seed = 101
	gm.generate()
	var rep_def: Dictionary = gm.get_generation_report()
	_assert(gm.weight_grid.size() == 4 and str(rep_def.get("biome_mode", "")) == "weights_v1",
		"mapgen weights: biome weights layer active by default")
	_assert(rep_def.has("weight_shares"), "mapgen weights: shares reported with weights layer")
	gm.biome_weights_enabled = false
	gm.weight_fields_enabled = true
	gm.weight_debug = true
	gm.generate()
	var rep_w: Dictionary = gm.get_generation_report()
	_assert(rep_w.has("weight_shares") and rep_w.has("weight_single_islands"),
		"mapgen weights: big map diagnostics reported")
	_assert(str(rep_w.get("biome_mode", "")) == "biome_regions",
		"mapgen weights: legacy biome mode when disabled")
	gm.biome_weights_enabled = true
	gm.generate()
	_assert(str(gm.get_generation_report().get("biome_mode", "")) == "weights_v1",
		"mapgen weights: new mode restores weights_v1")
	var wsh: Dictionary = rep_w.get("weight_shares", {})
	var wsum: float = 0.0
	for wk: String in ["meadow", "dark_forest", "bog", "rocky_ridge"]:
		wsum += float(wsh.get(wk, 0.0))
	_assert(absf(wsum - 1.0) < 0.01 and gm.weight_grid.size() == 4,
		"mapgen weights: diagnostic shares sum to 1 and weights stored")
	_assert(gm.weight_debug_color(Vector2i(5, 5)).a > 0.0, "mapgen weights: debug color available")
	var cost_ok: bool = true
	for cy: int in [10, 40, 120, 170]:
		for cx: int in [10, 60, 150, 230]:
			var cst: float = gm.road_cell_cost(Vector2i(cx, cy))
			if cst < 1.0 or cst > 9.5:
				cost_ok = false
	_assert(cost_ok, "mapgen weights: road cost in 1..9.5 range")
	_assert(absf(gm.road_cell_cost(Vector2i(-5, -5)) - 1.0) < 0.0001, "mapgen weights: out-of-range cost neutral")
	_assert(gm.weight_debug_cost_color(Vector2i(5, 5)).a > 0.0, "mapgen weights: cost debug color available")
	gm.free()
	var smw = M.new()
	smw.map_width = 112
	smw.map_height = 84
	smw.map_seed = 101
	smw.weight_fields_enabled = true
	smw.generate()
	_assert(smw.weight_grid.is_empty(), "mapgen weights: small map skips diagnostics")
	_assert(smw.get_generation_report().get("weight_shares", null) == null, "mapgen weights: small map no weight shares")
	smw.free()
	# Этап3: дорожная сеть по стоимости биомов (A* по road_cell_cost + MST + выходы к краям).
	var rm = M.new()
	rm.map_width = 240
	rm.map_height = 180
	rm.map_seed = 101
	rm.generate()
	var anchors_t: Array = []
	var rng_t := RandomNumberGenerator.new()
	rng_t.seed = 5
	for _k3 in range(6):
		for _try3 in range(60):
			var c3 := Vector2i(rng_t.randi_range(20, 220), rng_t.randi_range(20, 160))
			if rm.is_walkable(c3) and not anchors_t.has(c3):
				anchors_t.append(c3)
				break
	var rw: Dictionary = rm.build_weighted_roads(anchors_t, 2)
	_assert(bool(rw.get("ok", false)) and int(rw.get("paths", 0)) >= 5 and int(rw.get("cells", 0)) > 10,
		"mapgen roads: weighted network built (MST + exits)")
	_assert(int(rw.get("exits", 0)) == 2, "mapgen roads: two exits to edges")
	var old_road_after: int = 0
	for yy in range(rm.map_height):
		for xx in range(rm.map_width):
			if str(rm.biome_grid[yy][xx]) == "old_road":
				old_road_after += 1
	_assert(old_road_after > 0, "mapgen roads: old_road painted")
	_assert(not rm.get_generation_report().get("weighted_roads", {}).is_empty(), "mapgen roads: report entry")
	_assert(rm.route_cells.size() >= 2 and int(rw.get("route_cells", 0)) > 0,
		"mapgen roads: tract thread rebuilt via villages and edges")
	# р7: нить идёт по сглаженной сети без сырых A*-дублей и без разрывов/стен.
	_assert(int(rw.get("chain_extra_cells", -1)) == 0, "mapgen roads: no raw A* duplicate lanes (chain_extra=0)")
	var route_bad: int = 0
	for ri in range(rm.route_cells.size() - 1):
		var ra_c: Vector2i = rm.route_cells[ri]
		var rb_c: Vector2i = rm.route_cells[ri + 1]
		if maxi(absi(ra_c.x - rb_c.x), absi(ra_c.y - rb_c.y)) > 1:
			route_bad += 1
	_assert(route_bad == 0, "mapgen roads: route walk continuous (jumps=%d)" % route_bad)
	var route_wall: int = 0
	for rc2: Vector2i in rm.route_cells:
		if not rm.is_walkable(rc2):
			route_wall += 1
	_assert(route_wall == 0, "mapgen roads: route cells walkable (walls=%d)" % route_wall)
	# р11: данные мостов/бродов для оверлея (структура; количество зависит от пересечений).
	_assert(rm.river_crossings is Array and rm.extra_fords is Array,
		"mapgen roads: river crossings/fords arrays present")
	for rcw: Variant in rm.river_crossings:
		_assert((rcw as Dictionary).has("center") and (rcw as Dictionary).has("angle") and float((rcw as Dictionary).get("deck_px", 0.0)) > 0.0,
			"mapgen roads: crossing entry has center/angle/deck_px")
		break
	# Этап4 (схема C): средний вес биома в радиусе (для правил размещения деревень).
	var w_avg: float = rm.get_biome_weight_avg(Vector2i(100, 90), "bog", 8)
	var w_bad: float = rm.get_biome_weight_avg(Vector2i(100, 90), "nope", 8)
	_assert(w_avg >= 0.0 and w_avg <= 1.0 and w_bad < 0.0, "mapgen weights: biome avg weight in radius")
	var smw2 = M.new()
	smw2.map_width = 112
	smw2.map_height = 84
	smw2.map_seed = 101
	smw2.generate()
	_assert(smw2.get_biome_weight_avg(Vector2i(50, 40), "bog", 8) < 0.0, "mapgen weights: avg weight legacy -1 on small map")
	smw2.free()
	_assert(not rm.build_weighted_roads([], 2).get("ok", true), "mapgen roads: no anchors no-op")
	rm.free()
	var smr = M.new()
	smr.map_width = 112
	smr.map_height = 84
	smr.map_seed = 101
	smr.generate()
	_assert(smr.build_weighted_roads([Vector2i(10, 10), Vector2i(90, 70)], 2).get("ok", true) == false, "mapgen roads: small map no-op")
	smr.free()
	# Этап4б: декор-хуторы (16–24 на большой карте) + ответвления к ним.
	var rm2 = M.new()
	rm2.map_width = 240
	rm2.map_height = 180
	rm2.map_seed = 101
	rm2.generate()
	var h_anchors: Array = []
	for k_h in range(6):
		var hc_try := Vector2i(30 + k_h * 30, 40 + (k_h % 3) * 45)
		if rm2.is_walkable(hc_try):
			h_anchors.append(hc_try)
	var h_n: int = rm2.place_decoration_hutors(16, 24, h_anchors)
	_assert(h_n >= 8 and h_n <= 24 and int(rm2.get_generation_report().get("hutors", 0)) == h_n,
		"mapgen hutors: decoration hutors placed in 16..24 range (%d)" % h_n)
	var h_bad: int = 0
	for hh2: Variant in rm2.decoration_hutors:
		var hd2: Dictionary = hh2
		var hc2: Vector2i = hd2.get("cell", Vector2i(-1, -1))
		if not rm2.is_walkable(hc2) or not rm2.is_site_reserved(hc2, 2):
			h_bad += 1
			print("[DBG hutor] cell=", hc2, " walk=", rm2.is_walkable(hc2), " res=", rm2.is_site_reserved(hc2, 2))
	_assert(h_bad == 0, "mapgen hutors: all hutors walkable and reserved (bad=%d)" % h_bad)
	var h_cells: Array = []
	for hh3: Variant in rm2.decoration_hutors:
		h_cells.append((hh3 as Dictionary).get("cell", Vector2i.ZERO))
	var rw2: Dictionary = rm2.build_weighted_roads(h_anchors, 2, 1, h_cells)
	_assert(int(rw2.get("hutors", 0)) > 0, "mapgen hutors: road branches connected to hutors")
	rm2.free()
	var smh = M.new()
	smh.map_width = 112
	smh.map_height = 84
	smh.map_seed = 101
	smh.generate()
	_assert(smh.place_decoration_hutors(16, 24, []) == 0, "mapgen hutors: small map gets no hutors")
	smh.free()
	print("[TEST] mapgen_weights done")

func _test_water_layer() -> void:
	# р8: визуальный слой воды — ядро реки + кольцо мелководья (контракт bog не трогаем).
	var M = load("res://scripts/map_generator.gd")
	var m = M.new()
	m.map_width = 320
	m.map_height = 240
	m.map_seed = 101
	m.generate()
	_assert(m.water_cells.size() > 0, "water layer: river core marked (%d)" % m.water_cells.size())
	_assert(m.shallow_cells.size() > 0, "water layer: shallow ring marked (%d)" % m.shallow_cells.size())
	var overlap: int = 0
	var bad_wall: int = 0
	var touches_border: bool = false
	var bt_t: int = m.border_thickness
	for k: Variant in m.water_cells.keys():
		var kk: int = int(k)
		if m.shallow_cells.has(kk):
			overlap += 1
		var wc := Vector2i(kk % m.map_width, kk / m.map_width)
		var on_frame: bool = wc.x < bt_t or wc.y < bt_t or wc.x >= m.map_width - bt_t or wc.y >= m.map_height - bt_t
		if on_frame:
			touches_border = true
		elif not m.is_walkable(wc):
			bad_wall += 1
	_assert(overlap == 0, "water layer: no water/shallow overlap (%d)" % overlap)
	_assert(bad_wall == 0, "water layer: water cells walkable (walls=%d)" % bad_wall)
	_assert(touches_border, "water layer: river reaches map border (р12)")
	# р13: озёра — 0..3 на карту, суммарно ≤5% карты, без пересечения со стартом/финишем.
	var lakes_n: int = int(m.get_generation_report().get("lakes", -1))
	var lake_cells_n: int = int(m.get_generation_report().get("lake_cells", -1))
	_assert(lakes_n >= 0 and lakes_n <= 3, "lake layer: lakes count 0..3 (%d)" % lakes_n)
	_assert(lake_cells_n <= int(floor(float(m.map_width * m.map_height) * 0.05)),
		"lake layer: total lake area <=5%% (%d)" % lake_cells_n)
	var lake_bad: int = 0
	for lk: Variant in m.lake_cells.keys():
		var lc := Vector2i(int(lk) % m.map_width, int(lk) / m.map_width)
		if lc.distance_to(m.start_cell) < 4 or lc.distance_to(m.finish_cell) < 4:
			lake_bad += 1
		if not m.water_cells.has(lk):
			lake_bad += 1
	_assert(lake_bad == 0, "lake layer: lake cells are water and away from start/finish (%d)" % lake_bad)
	_assert(int(m.get_generation_report().get("water_cells", -1)) == m.water_cells.size(),
		"water layer: report water metric")
	_assert(int(m.get_generation_report().get("shallow_cells", -1)) == m.shallow_cells.size(),
		"water layer: report shallow metric")
	# Поверхности: клетка реки -> water, кольцо -> water_shallow (старые дороги остаются old_road).
	m._prepare_surface_cache()
	var w_key: String = ""
	for k2: Variant in m.water_cells.keys():
		w_key = str(m._surf_keys[int(k2)])
		if w_key.begins_with("water:"):
			break
	var s_key: String = ""
	for k3: Variant in m.shallow_cells.keys():
		s_key = str(m._surf_keys[int(k3)])
		if s_key.begins_with("water_shallow:"):
			break
	_assert(w_key.begins_with("water:"), "water layer: surface key is water (%s)" % w_key)
	_assert(s_key.begins_with("water_shallow:"), "water layer: surface key is shallow (%s)" % s_key)
	# Чанк с водой собирается без ошибок.
	var first_w: int = int(m.water_cells.keys()[0])
	var cc := Vector2i((first_w % m.map_width) / M.CHUNK_CELLS, (first_w / m.map_width) / M.CHUNK_CELLS)
	var tex = m._build_chunk_texture(cc)
	_assert(tex != null, "water layer: chunk with water builds")
	m.free()
	print("[TEST] water_layer done")

func _test_map_and_blind_tools() -> void:
	var M = load("res://scripts/map_generator.gd")
	var m = M.new()
	_assert(m.map_width == 320, "default map width 320")
	_assert(m.map_height == 240, "default map height 240")
	_assert(m.finish_cell == Vector2i(317, 237), "default finish cell matches map size")
	m.free()
	var blind = load("res://tests/blind_playthrough.gd")
	_assert(blind != null, "blind playthrough script loads")
	_assert(FileAccess.file_exists("res://tests/blind_playthrough.gd"), "blind playthrough script exists")
	var batch = load("res://tests/blind_batch.gd")
	_assert(batch != null, "blind batch script loads")
	_assert(FileAccess.file_exists("res://tests/blind_batch.gd"), "blind batch script exists")
	var es_all = load("res://scripts/enemy.gd")
	_assert(blind.ENEMY_TYPES.size() == int(es_all.EnemyType.size()), "blind lists: all 24 enemy types covered")
	_assert(str(blind.STIM_NAMES.get("8", "")) == "VILLAGE_RAID", "blind lists: stimulus VILLAGE_RAID")
	_assert(blind.GOBLIN_STATES.has("LOOTING"), "blind lists: LOOTING state covered")
	var app_js: String = FileAccess.get_file_as_string("res://tools/sim_dashboard/static/app.js")
	_assert(app_js.find("collect_flag") >= 0 and app_js.find("rescue_cage") >= 0, "dashboard: knows collect_flag/rescue_cage actions")
	_assert(app_js.find("buy_gear") >= 0 and app_js.find("use_potion") >= 0 and app_js.find("shop") >= 0,
		"dashboard: knows shop/potion/gear actions")
	var mt_path: String = "res://tools/sim_dashboard/static/motivation_tree.json"
	_assert(FileAccess.file_exists(mt_path), "dashboard: motivation tree JSON exists")
	var mt: Variant = JSON.parse_string(FileAccess.get_file_as_string(mt_path))
	_assert(mt is Dictionary and int((mt as Dictionary).get("version", 0)) == 3,
		"dashboard: motivation tree v3 JSON parses")
	var mt_dict: Dictionary = mt if mt is Dictionary else {}
	_assert((mt_dict.get("branches", []) as Array).size() >= 6,
		"dashboard: motivation tree has safety..dominance branches")
	_assert((mt_dict.get("drives", []) as Array).size() >= 12,
		"dashboard: motivation tree lists 12 drives (8 base + 4 v3)")
	_assert((mt_dict.get("influences", []) as Array).size() >= 8,
		"dashboard: motivation tree describes new mechanics influences")
	var mt_graph: Variant = mt_dict.get("graph", {})
	var mt_graph_dict: Dictionary = mt_graph if mt_graph is Dictionary else {}
	_assert((mt_graph_dict.get("nodes", []) as Array).size() >= 7
		and (mt_graph_dict.get("edges", []) as Array).size() >= 12,
		"dashboard: motivation graph has branch nodes and transitions")
	var mt_js: String = FileAccess.get_file_as_string("res://tools/sim_dashboard/static/motivation_tree.js")
	_assert(mt_js.find("MotivationTree") >= 0 and mt_js.find("motivation_tree.json") >= 0,
		"dashboard: motivation tree renderer loads JSON")
	_assert(mt_js.find("renderGraph") >= 0 and mt_js.find("mgraph-svg") >= 0 and mt_js.find("bindGraph") >= 0,
		"dashboard: motivation graph renderer and focus transitions exist")
	var idx_html: String = FileAccess.get_file_as_string("res://tools/sim_dashboard/static/index.html")
	var an_html: String = FileAccess.get_file_as_string("res://tools/sim_dashboard/static/analytics.html")
	_assert(idx_html.find("data-motivation-tree") >= 0 and idx_html.find("motivation_tree.js") >= 0,
		"dashboard: index page shows motivation tree")
	_assert(an_html.find("data-motivation-tree") >= 0 and an_html.find("motivation_tree.js") >= 0,
		"analytics: page shows motivation tree")
	# Панель кривых отклика: curves.json синхронизирован с goblin_profile.PRESETS.
	var cv_path: String = "res://tools/sim_dashboard/static/curves.json"
	_assert(FileAccess.file_exists(cv_path), "dashboard: curves JSON exists")
	var cv: Variant = JSON.parse_string(FileAccess.get_file_as_string(cv_path))
	_assert(cv is Dictionary and int((cv as Dictionary).get("version", 0)) >= 1,
		"dashboard: curves JSON parses")
	var cv_dict: Dictionary = cv if cv is Dictionary else {}
	_assert((cv_dict.get("functions", []) as Array).size() >= 7,
		"dashboard: curves JSON lists all 7 curve functions")
	var cv_names: Array = []
	for fn: Variant in (cv_dict.get("functions", []) as Array):
		cv_names.append(str((fn as Dictionary).get("name", "")))
	for required: String in ["clamp01", "linear", "quadratic", "inverse", "exp_decay", "bell", "threshold"]:
		_assert(cv_names.has(required), "dashboard: curves JSON has function %s" % required)
	# Пресеты в JSON обязаны бит-в-бит совпадать с goblin_profile.PRESETS.
	var prof: Variant = load("res://scripts/goblin_profile.gd")
	var sync_ok: bool = true
	var wire_ok: bool = true
	for cv_p: Variant in (cv_dict.get("personalities", []) as Array):
		var cname: String = str((cv_p as Dictionary).get("name", ""))
		if not prof.PRESETS.has(cname):
			sync_ok = false
			continue
		var real: Dictionary = prof.PRESETS[cname]
		var real_curves: Dictionary = real.get("curves", {})
		var json_curves: Dictionary = (cv_p as Dictionary).get("curves", {})
		if real_curves.size() != json_curves.size():
			sync_ok = false
		for k: Variant in real_curves:
			if not json_curves.has(k) or str(json_curves[k]) != str(real_curves[k]):
				sync_ok = false
		var real_w: Dictionary = {}
		for wk: String in ["greed_base", "loyalty_mult", "carry_weight", "raid_weight", "loot_weight", "bravado_weight"]:
			real_w[wk] = real.get(wk, 0.0)
		var json_w: Dictionary = (cv_p as Dictionary).get("weights", {})
		for wk: String in real_w:
			if not json_w.has(wk) or absf(float(json_w[wk]) - float(real_w[wk])) > 0.0001:
				sync_ok = false
		var real_flee: Dictionary = {"hp_delta": real.get("flee_hp_delta", 0.0), "morale_delta": real.get("flee_morale_delta", 0.0)}
		var json_flee: Dictionary = (cv_p as Dictionary).get("flee", {})
		for wk: Variant in real_flee:
			if not json_flee.has(wk) or absf(float(json_flee[wk]) - float(real_flee[wk])) > 0.0001:
				sync_ok = false
	_assert(sync_ok, "dashboard: curves JSON personalities match goblin_profile.PRESETS")
	var cv_src: String = FileAccess.get_file_as_string("res://scripts/goblin_curves.gd")
	for fn2: Dictionary in (cv_dict.get("functions", []) as Array):
		if not cv_src.contains("static func %s(" % str(fn2.get("name", ""))):
			wire_ok = false
	_assert(wire_ok, "dashboard: every curves JSON function exists in goblin_curves.gd")
	_assert((cv_dict.get("drives", []) as Array).size() >= 4,
		"dashboard: curves JSON maps drives to curves")
	var cv_js: String = FileAccess.get_file_as_string("res://tools/sim_dashboard/static/curves.js")
	_assert(cv_js.find("CurvesPanel") >= 0 and cv_js.find("curves.json") >= 0,
		"dashboard: curves renderer loads JSON")
	_assert(cv_js.find("exp_decay") >= 0 and cv_js.find("threshold") >= 0,
		"dashboard: curves renderer mirrors curve functions")
	_assert(idx_html.find("data-curves") >= 0 and idx_html.find("curves.js") >= 0,
		"dashboard: index page shows curves panel")
	_assert(an_html.find("data-curves") >= 0 and an_html.find("curves.js") >= 0,
		"analytics: page shows curves panel")


func _test_distance_field() -> void:
	var map = load("res://scripts/map_generator.gd").new()
	map.map_width = 5
	map.map_height = 3
	var sources: Array[Vector2i] = [Vector2i(0, 2), Vector2i(4, 0), Vector2i(-1, 0)]
	_assert(map._distance_field(sources) == [[2, 2, 2, 1, 0], [1, 1, 2, 1, 1], [0, 1, 2, 2, 2]], "8-way distance to closest source")
	sources.clear()
	_assert(map._distance_field(sources)[1][2] == 9999, "empty distance field")
	map.free()


func _test_biome_objects_in_maps() -> void:
	var M = load("res://scripts/map_generator.gd")
	var BO = load("res://scripts/biome_objects.gd")
	var bcat: Dictionary = BO.load_catalog()
	var objs: Dictionary = bcat.get("objects", {})
	# Фикстура ≤160×120: сетка выделена, объектов 0 (поведение малых карт не меняется).
	var sm = M.new()
	sm.map_width = 112
	sm.map_height = 84
	sm.map_seed = 101
	sm.generate()
	_assert(sm.object_grid.size() == 112 * 84, "biome_objects map: fixture grid allocated")
	_assert(int(sm.get_generation_report().get("biome_object_count", -1)) == 0,
		"biome_objects map: fixture <=160x120 gets no objects")
	sm.free()
	# Карта 240×180: объекты по биомам, вне резерваций/тракта/рек, solid не липнут друг к другу.
	var m = M.new()
	m.map_width = 240
	m.map_height = 180
	m.map_seed = 101
	m.generate()
	m.place_biome_objects()
	var rep: Dictionary = m.get_generation_report()
	var count: int = int(rep.get("biome_object_count", 0))
	var by_id: Dictionary = rep.get("biome_objects_by_id", {})
	var by_id_sum: int = 0
	for k: Variant in by_id.keys():
		by_id_sum += int(by_id[k])
	_assert(count > 0 and by_id_sum == count, "biome_objects map: report counts objects by id")
	_assert(by_id.size() >= 5, "biome_objects map: several object types placed across biomes")
	_assert(m.object_grid.size() == 240 * 180, "biome_objects map: object grid covers map")
	var bad_biome: int = 0
	var on_route: int = 0
	var on_reserved: int = 0
	var solid_bad: int = 0
	var cover_cell := Vector2i(-1, -1)
	var solid_seen: Array[Vector2i] = []
	for y in range(m.map_height):
		for x in range(m.map_width):
			var cell := Vector2i(x, y)
			var id: String = m.get_object_at_cell(cell)
			if id == "":
				continue
			var def: Dictionary = objs.get(id, {})
			if str(def.get("biome", "")) != m.get_biome_at_cell(cell):
				bad_biome += 1
			if m.get_route_distance_cell(cell) <= 2:
				on_route += 1
			if m.is_site_reserved(cell, 0):
				on_reserved += 1
			if bool(def.get("solid", false)):
				for prev: Vector2i in solid_seen:
					if absi(prev.x - x) <= 2 and absi(prev.y - y) <= 2:
						solid_bad += 1
				solid_seen.append(cell)
			if cover_cell.x < 0 and bool(def.get("cover", false)):
				cover_cell = cell
	_assert(bad_biome == 0, "biome_objects map: every object sits in its native biome")
	_assert(on_route == 0, "biome_objects map: route corridor kept clear")
	_assert(on_reserved == 0, "biome_objects map: reserved sites kept clear")
	_assert(solid_bad == 0, "biome_objects map: solid objects spaced apart")
	# API-обёртки отдают данные объекта.
	_assert(cover_cell.x >= 0, "biome_objects map: cover object placed")
	if cover_cell.x >= 0:
		var cid: String = m.get_object_at_cell(cover_cell)
		var cdef: Dictionary = m.get_object_def_at_cell(cover_cell)
		var cpos: Vector2 = m.grid_to_world(cover_cell) + Vector2(m.tile_size / 2.0, m.tile_size / 2.0)
		_assert(str(cdef.get("id", "")) == cid and m.get_object_at_world(cpos) == cid,
			"biome_objects map: cell/world object lookup by id")
		_assert(m.is_cover_at_cell(cover_cell) and m.is_cover_at_world(cpos),
			"biome_objects map: cover lookup matches catalog")
		_assert(absf(m.get_cover_mult_world(cpos) - float(cdef.get("detect_mult", 1.0))) < 0.0001,
			"biome_objects map: cover mult from catalog")
		_assert(absf(m.get_object_move_mult_at_world(cpos) - float(cdef.get("move_mult", 1.0))) < 0.0001,
			"biome_objects map: move mult from catalog")
	# Этап5: 4-проходный скаттер — слои small/decal, грибы только в тени.
	_assert(int(rep.get("biome_object_small", 0)) > 0 and int(rep.get("biome_object_decals", 0)) > 0,
		"mapgen scatter: small and decal layers placed")
	var shade_bad: int = 0
	for y5 in range(m.map_height):
		for x5 in range(m.map_width):
			var si5: int = int(m.small_grid[y5 * m.map_width + x5])
			if si5 <= 0:
				continue
			var sdef5: Dictionary = objs.get(m._object_ids[si5 - 1], {})
			if bool(sdef5.get("needs_shade", false)) and not m._shade_near(x5, y5):
				shade_bad += 1
	_assert(shade_bad == 0, "mapgen scatter: mushrooms only in shade (bad=%d)" % shade_bad)
	# Детерминизм и исключение новых резерваций при повторной расстановке.
	var saved_grid: PackedByteArray = m.object_grid.duplicate()
	var saved_small: PackedByteArray = m.small_grid.duplicate()
	var saved_decal: PackedByteArray = m.decal_grid.duplicate()
	m.place_biome_objects()
	_assert(m.object_grid == saved_grid and m.small_grid == saved_small and m.decal_grid == saved_decal,
		"biome_objects map: deterministic by seed (all layers)")
	if cover_cell.x >= 0:
		m.reserve_site("village", cover_cell, 2)
		m.place_biome_objects()
		_assert(m.get_object_at_cell(cover_cell) == "", "biome_objects map: reserved site removes objects")
	_assert(int(m.get_generation_report().get("biome_object_count", 0)) > 0,
		"biome_objects map: report refreshed after placement")
	# Чанк-текстура с запечёнными объектами собирается без ошибок.
	var chunk: ImageTexture = m._ensure_chunk_texture(Vector2i(0, 0))
	_assert(chunk != null and not m._object_images.is_empty(),
		"biome_objects map: chunk texture bakes object sprites")
	m.free()


func _test_map_generation_route_v2() -> void:
	var M = load("res://scripts/map_generator.gd")
	var m = M.new()
	m.map_width = 112
	m.map_height = 84
	m.map_seed = 101
	m.generate()
	var rep: Dictionary = m.get_generation_report()
	_assert(str(rep.get("mode", "")) == "biome_regions", "map v2: large map uses biome_regions mode")
	_assert(m.regions.size() >= 6, "map B: several large biome regions created")
	_assert(m.region_grid.size() == 84 and m.region_grid[0].size() == 112, "map B: region grid covers map")
	_assert(m.region_edges.size() >= m.regions.size() - 1, "map B: region adjacency graph connected enough")
	_assert(m.route_regions.size() >= 3, "map B: route crosses multiple regions")
	_assert(m.road_edges.size() >= m.regions.size() - 1, "map B: road graph connects regions")
	var rb_set: Dictionary = {}
	for r_i in range(m.regions.size()):
		rb_set[str(m.get_region_biome(r_i))] = true
	_assert(rb_set.has("meadow") and rb_set.has("dark_forest") and rb_set.has("bog") and rb_set.has("rocky_ridge"), "map B: regions include all base biomes")
	var mid_region: int = m.get_region_at_cell(m.route_cells[m.route_cells.size() / 2])
	_assert(mid_region >= 0 and m.route_regions.has(mid_region), "map B: route cells lie in route regions")
	# Этап C: рельеф, влажность, псевдорека и броды.
	_assert(m.height_grid.size() == 84 and m.height_grid[0].size() == 112, "map C: heightmap grid built")
	var hrange: Array = rep.get("height_range", [])
	_assert(hrange.size() == 2 and float(hrange[0]) >= 0.0 and float(hrange[1]) <= 1.0 and float(hrange[1]) > float(hrange[0]), "map C: height range valid")
	var h_sample: float = m.get_height_at_cell(m.route_cells[m.route_cells.size() / 2])
	_assert(h_sample >= 0.0 and h_sample <= 1.0, "map C: height accessor works")
	_assert(m.get_moisture_at_cell(m.route_cells[m.route_cells.size() / 2]) >= 0.0, "map C: moisture accessor works")
	_assert(m.river_cells.size() >= 20, "map C: river band built")
	_assert(m.ford_cells.size() >= 1, "map C: river has at least one ford")
	var ford_on_road: bool = false
	for fc: Vector2i in m.ford_cells:
		if m.road_cells.has(fc) or m.route_cells.has(fc):
			ford_on_road = true
			break
	_assert(ford_on_road, "map C: ford lies on road/route")
	var river_ok: int = 0
	for rc: Vector2i in m.river_cells:
		var rb: String = m.get_biome_at_cell(rc)
		if rb == "bog" or rb == "old_road":
			river_ok += 1
	_assert(float(river_ok) / float(maxi(1, m.river_cells.size())) > 0.85, "map C: river cells are bog/ford")
	_assert(bool(rep.get("validation", {}).get("route_connected", false)) == true, "map v2: start-finish route connected")
	_assert(m.route_cells.size() >= 60 and m.route_world.size() == m.route_cells.size(), "map v2: curved route built")
	_assert(m.start_cell != m.finish_cell and m.start_cell != Vector2i(2, 2), "map v2: start not fixed corner")
	var all_route_walkable: bool = true
	for c: Vector2i in m.route_cells:
		if not m.is_walkable(c):
			all_route_walkable = false
			break
	_assert(all_route_walkable, "map v2: all route cells walkable")
	_assert(not m.get_path_world(m.grid_to_world(m.start_cell) + Vector2(16, 16), m.grid_to_world(m.finish_cell) + Vector2(16, 16)).is_empty(), "map v2: AStar path exists")
	_assert(m.get_zone_at_cell(m.route_cells[m.route_cells.size() / 2]) == "core", "map v2: route cell is core zone")
	var cov: Dictionary = rep.get("biome_coverage", {})
	_assert(float(cov.get("dark_forest", 0.0)) >= 0.02 and float(cov.get("bog", 0.0)) >= 0.02 and float(cov.get("rocky_ridge", 0.0)) >= 0.02, "map v2: coherent biome coverage")
	_assert(float(cov.get("old_road", 0.0)) >= 0.01 and float(cov.get("meadow", 0.0)) >= 0.2, "map v2: road and meadow present")
	_assert(m.is_site_reserved(m.start_cell, 0) and m.is_site_reserved(m.finish_cell, 0), "map v2: start/finish reserved")
	var probe: Vector2i = m.route_cells[m.route_cells.size() / 2]
	m.reserve_site("village", probe, 6)
	_assert(m.is_site_reserved(probe, 2) == true, "map v2: reserved site blocks nearby placement")
	var resp: Array = m.sample_route(0.5)
	_assert((resp[0] as Vector2).distance_to(m.grid_to_world(m.start_cell)) > 0.0 and (resp[1] as Vector2).length() > 0.9, "map v2: route sampling gives point and tangent")
	m.free()
	# Малые карты (тесты/превью) остаются в простом режиме.
	var sm = M.new()
	sm.map_width = 14
	sm.map_height = 12
	sm.map_seed = 123
	sm.generate()
	_assert(str(sm.get_generation_report().get("mode", "")) == "small", "map v2: small map keeps compact mode")
	_assert(bool(sm.get_generation_report().get("validation", {}).get("route_connected", false)) == true, "map v2: small map connected")
	sm.free()


func _test_p0_balance_and_talents() -> void:
	var M = load("res://scripts/map_generator.gd")
	_assert(absf(float(M.BIOME_CARRY_MULT["bog"]) - 0.70) < 0.001, "P0: bog carry mult 0.70")
	_assert(absf(float(M.BIOME_CARRY_MULT["dark_forest"]) - 0.90) < 0.001, "P0: dark forest carry mult 0.90")
	var main_script = load("res://scripts/main.gd")
	_assert(int(main_script.START_GOLD) == 30, "P0: start gold 30")
	var G = load("res://scripts/goblin.gd")
	_assert(absf(float(G.CARRY_DRAIN_PER_SEC) - 7.5) < 0.001, "P0: carry drain 7.5")
	# P1: старые общие ветки свёрнуты в дерево; legacy-таланты дают эффекты только из старых снимков.
	var g = G.new()
	g.alive = true
	g.goblin_type = g.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.level = 3
	g.action_history = {"attack": 10}
	g.personal_gold = 10
	_assert(g._maybe_pick_talent() == false, "legacy talent auto-pick disabled (folded into tree)")
	var atk_before: int = g.attack_damage
	g.talents.append("warrior_hard_hit")
	g._recalc_stats()
	_assert(absf(g.tree_fx("dmg_mult") - 0.20) < 0.001, "legacy warrior hard hit gives +20% damage via tree_fx")
	_assert(g.attack_damage > atk_before, "legacy damage bonus affects attack_damage via recalc")
	# Legacy-эффекты старого снимка сохраняются, новые не выдаются.
	var g2 = G.new()
	g2.alive = true
	g2.level = 3
	g2.personal_gold = 0
	g2.action_history = {"carry": 10}
	_assert(g2._maybe_pick_talent() == false, "legacy talent not picked")
	g2.talents.append("carrier_tireless")
	_assert(absf(g2.tree_fx("carry_drain_mult") + 0.30) < 0.001, "legacy carrier tireless folded into tree_fx")
	# Эффекты талантов
	var g3 = G.new()
	g3.alive = true
	g3.goblin_type = g3.GoblinType.PEON
	g3._apply_type_base_stats()
	g3._recalc_stats()
	var hp0: int = g3.max_hp
	g3.talents.append("survivor_tough_skin")
	g3._recalc_stats()
	_assert(g3.max_hp == hp0 + 10 and g3.armor_bonus == 1, "survivor tough skin gives +10 HP and +1 armor")
	g3.talents.append("scout_keen_eye")
	g3.personal_gold = 0
	g3.exp_points = 0
	g3.exp_to_next = 9999
	g3.receive_bounty_reward(7, 14, "explore")
	_assert(g3.personal_gold == 9, "scout keen eye gives +25% explore gold")
	g3.talents.clear()
	g3.talents.append("siege_ram")
	var dummy := Node2D.new()
	_assert(g3._calc_outgoing_damage(dummy, 10) == 13, "siege ram gives +25% damage to lairs")
	dummy.free()
	g.free(); g2.free(); g3.free()


func _gold_cand_score(brain: Variant, g: Variant) -> float:
	var res: Dictionary = brain.evaluate_needs(g, "")
	for nc: Variant in res.get("candidates", []):
		if (nc as Dictionary).get("action", "") == "gold":
			return float((nc as Dictionary).get("score", 0.0))
	return -1.0

func _gold_cand(brain: Variant, g: Variant) -> Dictionary:
	var res: Dictionary = brain.evaluate_needs(g, "")
	for nc: Variant in res.get("candidates", []):
		if (nc as Dictionary).get("action", "") == "gold":
			return nc as Dictionary
	return {}

func _make_gold_goblin(G: Variant, stub: Node, sk: Node, gtype: int = 0) -> Variant:
	var g = G.new()
	g.alive = true
	g.goblin_type = gtype
	g._apply_type_base_stats()
	g._recalc_stats()
	g.personality = "normal"
	g.drives["greed"] = 0.0
	g.world = stub
	g.king = sk
	g.global_position = Vector2.ZERO
	g.hp = g.max_hp
	g.state = G.State.WANDER
	g.carry_motivation = 0.0
	return g

func _gold_stim(S: Variant, pos: Vector2, lure: bool = false) -> Variant:
	var s = S.new()
	s.stimulus_type = S.StimulusType.GOLD
	s.is_loot = not lure
	s.is_lure = lure
	s.amount = 0 if lure else 5
	s.global_position = pos
	return s

func _test_gold_motivation_p0() -> void:
	var G = load("res://scripts/goblin.gd")
	var S = load("res://scripts/stimulus.gd")
	var BrainScript = load("res://scripts/goblin_brain.gd")
	var brain = BrainScript.new()
	var stub = StubWorld.new()
	stub.filter_stimuli_by_kind = true
	var sk = StubKing.new()
	sk.global_position = Vector2.ZERO
	sk.has_target = false
	sk.free_slot_available = false
	var g = _make_gold_goblin(G, stub, sk, G.GoblinType.PEON)
	stub.goblins_list = [g]
	stub.stimuli_list = []
	# 1) Золото в 300 px (за старым жёстким порогом 1.2×поводка) всё ещё желанно.
	var gold300 = _gold_stim(S, Vector2(300, 0))
	stub.stimuli_list.append(gold300)
	var sc300: float = _gold_cand_score(brain, g)
	_assert(sc300 > 0.12, "gold P0: loot at 300px within soft leash reach beats wander")
	# 2) За пределом 2.2×поводка золото не тянет гоблина через карту.
	gold300.global_position = Vector2(460, 0)
	var far_cand: Dictionary = _gold_cand(brain, g)
	_assert(far_cand.is_empty() or float(far_cand.get("score", 0.0)) <= 0.12, "gold P0: gold beyond 2.2x leash is ignored")
	# 3) Роли и характеры: собиратель > пеон > воин; жадный > обычный.
	gold300.global_position = Vector2(300, 0)
	var peon_sc: float = _gold_cand_score(brain, g)
	g.goblin_type = G.GoblinType.GATHERER
	g._apply_type_base_stats(); g._recalc_stats(); g.personality = "normal"
	var gatherer_sc: float = _gold_cand_score(brain, g)
	g.goblin_type = G.GoblinType.WARRIOR
	g._apply_type_base_stats(); g._recalc_stats(); g.personality = "normal"
	var warrior_sc: float = _gold_cand_score(brain, g)
	_assert(gatherer_sc > peon_sc and peon_sc > warrior_sc, "gold P0: role affinity gatherer > peon > warrior")
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats(); g._recalc_stats(); g.personality = "greedy"
	var greedy_sc: float = _gold_cand_score(brain, g)
	_assert(greedy_sc > peon_sc, "gold P0: greedy personality values gold more")
	g.personality = "normal"
	# 4) Приманка (G) чуть приоритетнее обычной кучи той же дистанции.
	stub.stimuli_list.clear()
	var lure300 = _gold_stim(S, Vector2(300, 0), true)
	stub.stimuli_list.append(lure300)
	var lure_sc: float = _gold_cand_score(brain, g)
	_assert(lure_sc > peon_sc, "gold P0: player lure gets priority over equal loot")
	# 5) Безопасность: враг рядом подавляет сбор золота (ниже wander).
	var foe = DummyEnemy.new()
	foe.global_position = Vector2(80, 0)
	stub.enemies_list = [foe]
	var blocked_sc: float = _gold_cand_score(brain, g)
	_assert(blocked_sc >= 0.0 and blocked_sc < 0.12, "gold P0: nearby enemy suppresses gold below wander")
	stub.enemies_list = []
	sk.under_attack_timer = 1.0
	var king_danger_sc: float = _gold_cand_score(brain, g)
	_assert(king_danger_sc >= 0.0 and king_danger_sc < 0.12, "gold P0: king in danger suppresses gold")
	sk.under_attack_timer = 0.0
	# 6) Критическая переноска: если королю нужны носильщики, carry важнее золота.
	stub.stimuli_list.clear()
	stub.stimuli_list.append(_gold_stim(S, Vector2(60, 0)))
	sk.has_target = true
	sk.free_slot_available = true
	g.carry_motivation = 80.0
	var needs: Array = brain.evaluate_needs(g, "").get("candidates", [])
	var carry_s: float = -1.0
	var gold_s: float = -1.0
	for nc: Variant in needs:
		var a: String = str((nc as Dictionary).get("action", ""))
		if a == "carry": carry_s = float((nc as Dictionary).get("score", 0.0))
		if a == "gold": gold_s = float((nc as Dictionary).get("score", 0.0))
	_assert(carry_s > 0.5 and gold_s >= 0.0 and gold_s < carry_s, "gold P0: carry priority beats gold when king needs carriers")
	sk.has_target = false
	sk.free_slot_available = false
	g.carry_motivation = 0.0
	# 7) Конкуренция: если более близкий союзник уже идёт к куче — вес снижается.
	stub.stimuli_list.clear()
	var pile = _gold_stim(S, Vector2(300, 0))
	stub.stimuli_list.append(pile)
	g.global_position = Vector2.ZERO
	var unclaimed_sc: float = _gold_cand_score(brain, g)
	var g2 = G.new()
	g2.alive = true
	g2.global_position = Vector2(260, 0)
	g2._gather_target = pile
	g2._current_choice = "gold"
	stub.goblins_list = [g, g2]
	var claimed_sc: float = _gold_cand_score(brain, g)
	_assert(claimed_sc > 0.0 and claimed_sc < unclaimed_sc * 0.8, "gold P0: pile claimed by closer ally is deprioritized")
	stub.goblins_list = [g]
	# 8) Из нескольких куч выбирается лучшая (ближняя), а не просто первая в списке.
	stub.stimuli_list.clear()
	var far_pile = _gold_stim(S, Vector2(380, 0))
	var near_pile = _gold_stim(S, Vector2(120, 0))
	stub.stimuli_list.append(far_pile)
	stub.stimuli_list.append(near_pile)
	var best_cand: Dictionary = _gold_cand(brain, g)
	_assert(best_cand.get("target", null) == near_pile, "gold P0: best-scoring gold target selected among piles")
	# 9) Мотивация собирать золото выросла; GUARDING не блокирует сбор, когда король стоит (не сопровождение).
	stub.stimuli_list.clear()
	stub.stimuli_list.append(_gold_stim(S, Vector2(300, 0)))
	g.state = G.State.GUARDING
	sk.has_target = false
	var guard_idle_sc: float = _gold_cand_score(brain, g)
	_assert(guard_idle_sc >= 0.35 and guard_idle_sc > 2.0 * 0.16, "gold fix: guarding near idle king still desires gold strongly (%f)" % guard_idle_sc)
	sk.has_target = true
	var guard_escort_sc: float = _gold_cand_score(brain, g)
	_assert(guard_escort_sc >= 0.0 and guard_escort_sc < 0.12, "gold fix: escorting moving king still suppresses gold (%f)" % guard_escort_sc)
	sk.has_target = false
	g.state = G.State.WANDER
	g2.free(); g.free(); foe.free()
	sk.free(); stub.free()
	for s: Variant in [gold300, lure300, pile, far_pile, near_pile]:
		if is_instance_valid(s):
			s.free()

func _test_ai_motivation_rebalance_p0() -> void:
	var G = load("res://scripts/goblin.gd")
	var S = load("res://scripts/stimulus.gd")
	var BrainScript = load("res://scripts/goblin_brain.gd")
	var brain = BrainScript.new()

	# 1) Гистерезис: маржа 0.08 удерживает полезное действие, но не «залипает» на wander.
	brain.current_choice = "gold"
	var keep_res: Dictionary = brain.pick_action_with_hysteresis(
		[{"action":"gold","score":0.40},{"action":"eat_food","score":0.45}], "eat_food", 0.45)
	_assert(str(keep_res.get("action", "")) == "gold", "ai rebalance: hysteresis margin 0.08 keeps close needs action")
	brain.current_choice = "wander"
	var leave_wander: Dictionary = brain.pick_action_with_hysteresis(
		[{"action":"wander","score":0.16},{"action":"gold","score":0.20}], "gold", 0.20)
	_assert(str(leave_wander.get("action", "")) == "gold", "ai rebalance: wander does not inertia-block better needs action")

	# 2) В безопасной обстановке близкие золото, еда (при голоде) и флаг разведки перебивают wander.
	var stub = StubWorld.new()
	stub.filter_stimuli_by_kind = true
	var sk = StubKing.new()
	sk.has_target = false
	sk.free_slot_available = false
	sk.global_position = Vector2.ZERO
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.personality = "normal"
	g._recalc_stats()
	g.hp = g.max_hp
	g.global_position = Vector2.ZERO
	g.world = stub
	g.king = sk
	g.map = StubSquadMap.new()
	g.state = G.State.WANDER
	g.carry_motivation = 40.0
	stub.goblins_list = [g]
	g._update_drives(0.1)

	var gold_node = _gold_stim(S, Vector2(120, 0), false)
	stub.stimuli_list = [gold_node]
	g._current_choice = ""
	g._needs_commit_cd = 0.0
	g._decide()
	_assert(str(g._current_choice) == "gold", "ai rebalance: nearby gold beats wander in _decide")
	g.brain.needs_commit_action = ""
	g.brain.needs_commit_cd = 0.0

	stub.stimuli_list.clear()
	var food_node = S.new()
	food_node.stimulus_type = S.StimulusType.FOOD
	food_node.food_kind = "ration"
	food_node.nutrition = 70.0
	food_node.global_position = Vector2(90, 0)
	stub.stimuli_list = [food_node]
	g.carry_motivation = 30.0
	g._update_drives(0.1)
	g._current_choice = ""
	g._needs_commit_cd = 0.0
	g._decide()
	_assert(str(g._current_choice) == "eat_food", "ai rebalance: hungry goblin near food chooses eat_food over wander")

	# При сытости ненужная еда не засоряет кандидатов микро-весом.
	g.carry_motivation = 100.0
	g._update_drives(0.1)
	var full_needs: Dictionary = brain.evaluate_needs(g, "")
	var full_has_food: bool = false
	for c: Variant in full_needs.get("candidates", []):
		if str((c as Dictionary).get("action", "")) == "eat_food":
			full_has_food = true
	_assert(not full_has_food, "ai rebalance: full-motivation goblin skips negligible food candidate")

	# Разведка: eligible lv3 пеон идёт к флагу награды, а не бродит просто так.
	stub.stimuli_list.clear()
	var exp_node = S.new()
	exp_node.stimulus_type = S.StimulusType.EXPLORE
	exp_node.reward_gold = 7
	exp_node.reward_exp = 14
	exp_node.global_position = Vector2(130, 0)
	stub.stimuli_list = [exp_node]
	g.level = 3
	g.personality = "normal"
	g.carry_motivation = 70.0
	g._update_drives(0.1)
	g._current_choice = ""
	g._needs_commit_cd = 0.0
	g._decide()
	_assert(str(g._current_choice) == "explore", "ai rebalance: eligible peon near explore flag chooses explore over wander")

	# 3) Приоритеты: carry при свободном слоте и мотивации >5 держит пол >=0.35 и бьёт золото.
	stub.stimuli_list = [_gold_stim(S, Vector2(40, 0), false)]
	sk.has_target = true
	sk.free_slot_available = true
	g.level = 1
	g.carry_motivation = 40.0
	var carry_needs: Array = brain.evaluate_needs(g, "").get("candidates", [])
	var c_sc: float = -1.0
	var g_sc: float = -1.0
	for nc: Variant in carry_needs:
		var a: String = str((nc as Dictionary).get("action", ""))
		if a == "carry": c_sc = float((nc as Dictionary).get("score", 0.0))
		elif a == "gold": g_sc = float((nc as Dictionary).get("score", 0.0))
	_assert(c_sc >= 0.35 and c_sc > g_sc, "ai rebalance: carry floor >=0.35 and carry beats nearby gold")

	# 4) После серии path_fail needs заблокированы, а wander получает recovery-бонус.
	sk.has_target = false
	sk.free_slot_available = false
	stub.stimuli_list = [food_node]
	g._path_fail_cd = 4.0
	g._path_fail_streak = 3
	var pf_needs: Array = brain.evaluate_needs(g, "").get("candidates", [])
	var pf_wander: float = -1.0
	var pf_has_food: bool = false
	for pc: Variant in pf_needs:
		var a: String = str((pc as Dictionary).get("action", ""))
		if a == "wander": pf_wander = float((pc as Dictionary).get("score", 0.0))
		elif a == "eat_food": pf_has_food = true
	_assert(pf_wander > BrainScript.WANDER_BASE_SCORE and not pf_has_food, "ai rebalance: path_fail recovery boosts wander and suppresses locked needs")
	g._path_fail_cd = 0.0
	g._path_fail_streak = 0

	# 5) Путь к деревне держится: повторный think не перезапускает _start_loot и не спамит решения.
	var fv = FakeLootVillage.new()
	fv.global_position = Vector2(260, 0)
	stub.villages_list = [fv]
	stub.recorded_decisions.clear()
	g.global_position = Vector2.ZERO
	g.state = G.State.MOVE_TO_TARGET
	g.target_pos = fv.global_position
	g.path = PackedVector2Array([Vector2(32, 0), fv.global_position])
	g.path_index = 0
	g._raid_village = fv
	g._loot_target = {"kind":"barn", "index":0, "pos":fv.global_position}
	g.set_meta("want_loot", true)
	g._current_choice = "raid_village"
	g._decide()
	g._decide()
	var raid_logs: int = 0
	for rd: Variant in stub.recorded_decisions:
		if str((rd as Dictionary).get("action", "")) == "raid_village":
			raid_logs += 1
	_assert(g.state == G.State.MOVE_TO_TARGET and g._raid_village == fv and raid_logs == 0, "ai rebalance: raid transit keeps path and does not restart loot")

	g.free(); sk.free(); stub.free(); fv.free()
	food_node.free(); exp_node.free()
	if is_instance_valid(gold_node): gold_node.free()

func _test_stone_replenishment_p0() -> void:
	var G = load("res://scripts/goblin.gd")
	var S = load("res://scripts/stimulus.gd")
	var BrainScript = load("res://scripts/goblin_brain.gd")
	var brain = BrainScript.new()
	var stub = StubWorld.new()
	stub.filter_stimuli_by_kind = true
	var sk = StubKing.new()
	sk.has_target = false
	sk.free_slot_available = false
	sk.global_position = Vector2.ZERO
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.personality = "normal"
	g._recalc_stats()
	g.hp = g.max_hp
	g.global_position = Vector2.ZERO
	g.world = stub
	g.king = sk
	g.map = StubSquadMap.new()
	g.state = G.State.WANDER
	g.carry_motivation = 80.0
	g.stones = 2
	g._update_drives(0.1)
	stub.goblins_list = [g]

	var pile = S.new()
	pile.stimulus_type = S.StimulusType.STONE
	pile.amount = 3
	pile.global_position = Vector2(100, 0)
	stub.stimuli_list = [pile]
	g._current_choice = ""
	g._needs_commit_cd = 0.0
	g._decide()
	_assert(str(g._current_choice) == "stone", "stone P0: peon with 2 stones seeks nearby stone pile over wander even at high carry motivation")

	# Лимит 5: при 5 камнях кандидата сбора нет.
	g.stones = 5
	g.brain.needs_commit_action = ""
	g.brain.needs_commit_cd = 0.0
	var cap_needs: Array = brain.evaluate_needs(g, "").get("candidates", [])
	var has_stone_at_cap: bool = false
	for nc: Variant in cap_needs:
		if str((nc as Dictionary).get("action", "")) == "stone": has_stone_at_cap = true
	_assert(not has_stone_at_cap, "stone P0: no stone candidate at cap 5")

	# Переноска короля приоритетнее камней.
	g.stones = 0
	sk.has_target = true
	sk.free_slot_available = true
	g.carry_motivation = 60.0
	var cr_needs: Array = brain.evaluate_needs(g, "").get("candidates", [])
	var c_score: float = -1.0
	var st_score: float = -1.0
	for nc2: Variant in cr_needs:
		var a: String = str((nc2 as Dictionary).get("action", ""))
		if a == "carry": c_score = float((nc2 as Dictionary).get("score", 0.0))
		elif a == "stone": st_score = float((nc2 as Dictionary).get("score", 0.0))
	_assert(c_score > 0.35 and st_score >= 0.0 and st_score < c_score, "stone P0: carry beats stone replenishment when king needs carriers")
	sk.has_target = false
	sk.free_slot_available = false

	# Опасность рядом подавляет сбор камней ниже wander.
	var foe = DummyEnemy.new()
	foe.global_position = Vector2(110, 0)
	stub.enemies_list = [foe]
	g.stones = 0
	g._needs_commit_action = ""
	g._needs_commit_cd = 0.0
	g._current_choice = "wander"
	g._decide()
	_assert(str(g._current_choice) != "stone", "stone P0: nearby enemy suppresses stone run")
	var unsafe_needs: Array = brain.evaluate_needs(g, "").get("candidates", [])
	for un: Variant in unsafe_needs:
		if str((un as Dictionary).get("action", "")) == "stone":
			_assert(float((un as Dictionary).get("score", 1.0)) <= 0.06, "stone P0: unsafe stone candidate capped at 0.06")
	stub.enemies_list.clear()
	foe.free()

	# Частичный разбор кучи: 4 -> 5 камней, в куче остаётся 2, куча не исчезает.
	g.stones = 4
	g.state = G.State.GATHERING
	g._gather_target = pile
	g.global_position = pile.global_position
	pile.global_position = Vector2(50, 0)
	g.global_position = pile.global_position
	g._on_arrived()
	_assert(g.stones == 5 and not pile.taken and int(pile.amount) == 2, "stone P0: partial stack pickup tops to 5 and leaves remainder")
	_assert(int(stub.stats.get("stone_picked", 0)) == 1, "stone P0: stone_picked counter increments by stones taken")

	# Полный разбор: 0 -> 3 камня, пустая куча убрана.
	g.stones = 0
	var pile2 = S.new()
	pile2.stimulus_type = S.StimulusType.STONE
	pile2.amount = 3
	pile2.global_position = Vector2(30, 0)
	g.state = G.State.GATHERING
	g._gather_target = pile2
	g.global_position = pile2.global_position
	g._on_arrived()
	_assert(g.stones == 3 and pile2.taken and int(stub.stats.get("stone_picked", 0)) == 4, "stone P0: full stack pickup gives 3 stones and consumes pile")

	# Commit сбора камня не мешает override атаки.
	g.brain.current_choice = "stone"
	g.brain.needs_commit_action = "stone"
	g.brain.needs_commit_cd = 2.0
	var ov: Dictionary = brain.pick_action_with_hysteresis(
		[{"action":"stone","score":0.50},{"action":"attack","score":0.62}], "attack", 0.62)
	_assert(str(ov.get("action", "")) == "attack", "stone P0: attack overrides stone commit")

	g.free(); sk.free(); stub.free()
	pile.free()
	pile2.free()

func _test_collection_flag_replaces_whip() -> void:
	var G = load("res://scripts/goblin.gd")
	var S = load("res://scripts/stimulus.gd")
	var M = load("res://scripts/map_generator.gd")
	var MainScript = load("res://scripts/main.gd")
	var BrainScript = load("res://scripts/goblin_brain.gd")

	# 1) Enum id и экономика: WHIP=3 сохранён, это флаг сбора с параметрами точки сбора и переносом лимит 1.
	_assert(int(S.StimulusType.WHIP) == 3, "collect flag: StimulusType.WHIP keeps id 3 for compatibility")
	var m = MainScript.new()
	m.map = M.new()
	m.map.map_width = 24
	m.map.map_height = 24
	m.map.map_seed = 11
	m.map.generate()
	m.tile_size = 32
	m.gold = 50
	var pos1: Vector2 = m.map.grid_to_world(Vector2i(8, 8)) + Vector2(16, 16)
	var pos2: Vector2 = m.map.grid_to_world(Vector2i(12, 10)) + Vector2(16, 16)
	_assert(int(m.stim_costs[S.StimulusType.WHIP]) == 3 and absf(float(m.stim_cooldowns[S.StimulusType.WHIP]) - 5.0) < 0.01 and int(m.stim_max_active[S.StimulusType.WHIP]) == 1, "collect flag: cost 3, cd 5s, max active 1")
	m._place_stimulus_at(pos1, S.StimulusType.WHIP)
	var fl1: Node = m._find_active_collection_flag()
	_assert(fl1 != null and int(fl1.stimulus_type) == 3 and m.gold == 47, "collect flag: placed via WHIP type for 3 gold")
	_assert(absf(float(fl1.lifetime) - 45.0) < 0.01 and absf(float(fl1.radius) - 300.0) < 0.01, "collect flag: lifetime 45s and radius 300px")
	# Второй флаг сразу (кулдаун) не ставится; после сброса кулдауна — переносит тот же узел, а не создаёт второй.
	m._place_stimulus_at(pos2, S.StimulusType.WHIP)
	_assert(m.gold == 47 and is_same(m._find_active_collection_flag(), fl1), "collect flag: cooldown blocks immediate second placement")
	m.stim_cd_left[S.StimulusType.WHIP] = 0.0
	m._place_stimulus_at(pos2, S.StimulusType.WHIP)
	_assert(is_same(m._find_active_collection_flag(), fl1) and m.get_stimuli("collection_flag").size() == 1 and m.gold == 44, "collect flag: second placement moves single flag and charges cost")
	_assert(float(fl1.lifetime) > 44.0 and absf(float(fl1.lifetime) - 45.0) < 0.01, "collect flag: moved flag refreshes lifetime")
	# Эффекта страха/мотивации больше нет.
	m.free()

	# 2) Мотивация переноски от флага не растёт, influence("whip") = 0.
	var stub = StubWorld.new()
	stub.filter_stimuli_by_kind = true
	var sk = StubKing.new()
	sk.has_target = false
	sk.free_slot_available = false
	sk.global_position = Vector2.ZERO
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.personality = "normal"
	g._recalc_stats()
	g.hp = g.max_hp
	g.global_position = Vector2.ZERO
	g.world = stub
	g.king = sk
	g.map = StraightLineMap.new()
	g.state = G.State.WANDER
	g.carry_motivation = 50.0
	stub.goblins_list = [g]
	var flag_stim = S.new()
	flag_stim.stimulus_type = S.StimulusType.WHIP
	flag_stim.lifetime = 45.0
	flag_stim.radius = 300.0
	flag_stim.global_position = Vector2(240, 0)
	stub.stimuli_list = [flag_stim]
	g._update_carry_motivation(1.0)
	_assert(absf(g.carry_motivation - 50.0) < 0.01 and g._stimulus_influence("whip") == 0.0, "collect flag: WHIP gives no fear/motivation influence")

	# 3) Свободный пеон в безопасности идёт к флагу, доходит и стоит на сборе (IDLE + collect_flag), затем отвязывается.
	g._current_choice = ""
	g._needs_commit_cd = 0.0
	g._decide()
	_assert(str(g._current_choice) == "collect_flag" and bool(g.get_meta("want_collect_flag", false)), "collect flag: free safe peon chooses collect_flag over wander")
	# Доводим до флага шагами (моделируем движение по пути).
	for _i in range(30):
		if int(g.state) != int(G.State.MOVE_TO_TARGET):
			break
		g._move_along_path(0.2)
		if g._arrived_at_target():
			g._on_arrived()
	_assert(int(g.state) == int(G.State.IDLE) and g._flag_hold_timer > 0.0 and int(stub.stats.get("collect_flag_arrived", 0)) == 1, "collect flag: goblin arrives and enters muster hold")
	g._decide()
	_assert(str(g._current_choice) == "collect_flag" and int(g.state) == int(G.State.IDLE), "collect flag: goblin stays on muster hold while timer runs")
	g._flag_hold_timer = 0.0
	g._decide()
	_assert(str(g._current_choice) != "collect_flag" and g._flag_revisit_cd > 0.0, "collect flag: after muster hold goblin resumes other needs with revisit cooldown")

	# 4) Приоритет короля: несущий пеон не сходит с носилок; нужный носильщик не уходит к флагу.
	g._flag_revisit_cd = 0.0
	g.state = G.State.CARRYING
	g.carry_motivation = 60.0
	sk.has_target = true
	g._current_choice = "carry"
	g._decide()
	_assert(int(g.state) == int(G.State.CARRYING) and str(g._current_choice) == "carry", "collect flag: carrying peon stays on stretcher")
	g.state = G.State.WANDER
	sk.free_slot_available = true
	g.carry_motivation = 60.0
	var needs_cf: Dictionary = g.brain.evaluate_needs(g, "")
	var cf_sc: float = 0.0
	for nc_f: Variant in needs_cf.get("candidates", []):
		if str((nc_f as Dictionary).get("action", "")) == "collect_flag":
			cf_sc = float((nc_f as Dictionary).get("score", 0.0))
	# Используем настоящий KingStretcher: can_move()=false при пустых носилках (не эскорт, а выбор carry).
	var K = load("res://scripts/king_stretcher.gd")
	var rk = K.new()
	rk.global_position = Vector2.ZERO
	rk.has_target = true
	rk.carriers_needed = 4
	rk.attached_carriers = 0
	g.king = rk
	g._needs_commit_action = ""
	g._needs_commit_cd = 0.0
	g._current_choice = ""
	g._decide()
	_assert(str(g._current_choice) == "carry" and cf_sc < 0.30, "collect flag: carry beats flag when king needs carriers")
	g.king = sk
	rk.free()
	sk.has_target = false
	sk.free_slot_available = false

	# 5) Отказ/отступление: опасность у самого флага или ранение гоблина -> флаг не притягивает.
	g.state = G.State.WANDER
	g._current_choice = ""
	g._gather_target = null
	g.set_meta("want_collect_flag", false)
	var bad_foe = DummyEnemy.new()
	bad_foe.global_position = flag_stim.global_position + Vector2(10, 0)
	stub.enemies_list = [bad_foe]
	g._flag_node_unsafe(flag_stim.global_position)
	var fcand_bad: Dictionary = g.brain.evaluate_collection_flag(g, 0.0, false)
	_assert(g._flag_node_unsafe(flag_stim.global_position) and (fcand_bad.is_empty() or float(fcand_bad.get("score", 1.0)) <= 0.05), "collect flag: flag next to enemy is suppressed in candidates")
	g._decide()
	_assert(str(g._current_choice) != "collect_flag", "collect flag: goblin refuses flag in enemy danger zone")
	stub.enemies_list = []
	bad_foe.free()

	# 6) Обход опасного маршрута через waypoint и отказ при невозможности обхода.
	var lg = G.new()
	lg.alive = true
	lg.goblin_type = G.GoblinType.PEON
	lg._apply_type_base_stats()
	lg.hp = lg.max_hp
	lg.global_position = Vector2.ZERO
	lg.world = stub
	lg.king = sk
	lg.map = StraightLineMap.new()
	lg.state = G.State.WANDER
	var mid_foe = DummyEnemy.new()
	mid_foe.global_position = Vector2(200, 0)
	stub.enemies_list = [mid_foe]
	var f2 = S.new()
	f2.stimulus_type = S.StimulusType.WHIP
	f2.global_position = Vector2(400, 0)
	stub.stimuli_list = [f2]
	var safe_route: PackedVector2Array = lg._build_safe_flag_path(Vector2(378, 0))
	_assert(safe_route.size() > 0, "collect flag: finds detour waypoint route around enemy on direct path")
	var route_threats: Array = lg._flag_route_threats()
	_assert(int(lg._eval_flag_route_safety(safe_route, route_threats)["violations"]) == 0, "collect flag: detour route avoids enemy danger radii")
	# Когда безопасного обхода нет (флаг насыщен угрозами/у логова), _start_collect_flag отказывается и не идёт вперёд.
	f2.global_position = Vector2(400, 0)
	var bad_foe2 = DummyEnemy.new()
	bad_foe2.global_position = Vector2(390, 0)
	stub.enemies_list = [mid_foe, bad_foe2]
	lg._start_collect_flag(f2)
	_assert(not bool(lg.get_meta("want_collect_flag", false)) and int(lg.state) == int(G.State.WANDER), "collect flag: refuses trip when flag is dangerous / route unsafe")
	stub.enemies_list.clear()
	mid_foe.free(); bad_foe2.free()

	# Низкий HP отменяет флаг и ведёт к побегу/отступлению.
	f2.global_position = Vector2(220, 0)
	stub.stimuli_list = [f2]
	lg.global_position = Vector2.ZERO
	lg.hp = int(lg.max_hp * 0.40)
	lg.state = G.State.WANDER
	lg._flag_revisit_cd = 0.0
	lg._needs_commit_cd = 0.0
	lg._decide()
	_assert(str(lg._current_choice) != "collect_flag", "collect flag: low HP goblin does not chase flag")

	lg.free(); g.free(); sk.free(); stub.free()
	if is_instance_valid(flag_stim): flag_stim.free()
	if is_instance_valid(f2): f2.free()

func _test_world_scavenging_p0() -> void:
	var E = load("res://scripts/enemy.gd")
	var S = load("res://scripts/stimulus.gd")
	var G = load("res://scripts/goblin.gd")
	var stub = StubWorld.new()
	stub.filter_stimuli_by_kind = true
	var lair = StubLair.new()
	lair.lair_id = 7
	lair.global_position = Vector2(0, 0)
	var e = E.new()
	e.enemy_type = E.EnemyType.RAT
	e._apply_type_stats()
	e.world = stub
	e.home_pos = Vector2(500, 500)
	e.global_position = Vector2(500, 500)
	e.lair = lair
	e.lair_id = 7
	# Еда и золотая добыча рядом; падальщик выбирает ближайшую выгодную цель.
	var food = S.new()
	food.stimulus_type = S.StimulusType.FOOD
	food.food_kind = "meat"
	food.is_loot = true
	food.global_position = Vector2(500, 550)
	var gold = S.new()
	gold.stimulus_type = S.StimulusType.GOLD
	gold.is_loot = true
	gold.amount = 7
	gold.global_position = Vector2(540, 500)
	gold._t = 12.0
	# Свежая добыча (моложе 8 секунд) падальщику недоступна — приоритет гоблинам.
	stub.stimuli_list = [food, gold]
	gold._t = 2.0
	_assert(e._find_forage_target() == food, "world P0: fresh gold drop is reserved for goblins (age < 8s)")
	gold._t = 12.0
	stub.stimuli_list = [food, gold]
	var picked: Variant = e._find_forage_target()
	_assert(picked == gold, "world P0: scavenger picks nearby gold loot as forage target")
	# Подбор золота: куча исчезает, клад логова растёт, счётчик и событие пишутся.
	var treasure_before: int = lair.treasure
	e._forage_target = gold
	e._consume_forage_target()
	_assert(gold.taken == true, "world P0: scavenger consumes stolen gold pile")
	_assert(lair.treasure == treasure_before + 1, "world P0: stolen gold adds 1 to lair hoard")
	_assert(int(stub.stats.get("enemy_gold_stolen", 0)) == 1, "world P0: enemy_gold_stolen counter increments")
	_assert(e._forage_target == null, "world P0: forage target cleared after theft")
	# Еда: подбирается, счётчик отдельный, клад не меняется.
	e.life_substate = "scavenge"
	e._forage_target = food
	var treasure_before_food: int = lair.treasure
	e._consume_forage_target()
	_assert(food.taken == true, "world P0: scavenger consumes food/meat")
	_assert(int(stub.stats.get("enemy_food_foraged", 0)) == 1, "world P0: enemy_food_foraged counter increments")
	_assert(lair.treasure == treasure_before_food, "world P0: foraged food does not add hoard gold")
	# Приманка игрока (G) и обычная еда без добычи не считаются золотом для воровства.
	var lure = S.new()
	lure.stimulus_type = S.StimulusType.GOLD
	lure.is_lure = true
	lure.is_loot = false
	lure.amount = 0
	lure.global_position = Vector2(500, 520)
	stub.stimuli_list = [lure]
	_assert(e._find_forage_target() == null, "world P0: player gold lure is not stolen by monsters")
	# Кладовые у живых логов защищены от падальщиков (и своих, и чужих).
	var own_gold = S.new()
	own_gold.stimulus_type = S.StimulusType.GOLD
	own_gold.is_loot = true
	own_gold.amount = 10
	own_gold.global_position = Vector2(520, 500)
	own_gold._t = 12.0
	lair.global_position = Vector2(450, 500)
	stub.lairs_list = [lair]
	stub.stimuli_list = [own_gold]
	_assert(e._find_forage_target() == null, "world P0: lair stash is protected from scavengers")
	# Разбойник без логова тоже не трогает чужой клад у логова.
	e.lair = null
	e.lair_id = -1
	e.home_pos = Vector2(520, 500)
	e.global_position = Vector2(520, 500)
	_assert(e._find_forage_target() == null, "world P0: stray scavenger does not rob lair stash")
	e.lair = lair
	e.lair_id = 7
	e.home_pos = Vector2(500, 500)
	e.global_position = Vector2(500, 500)
	stub.lairs_list = []
	lair.global_position = Vector2(0, 0)
	# Крысы стоянки (анти-AFK) не занимаются падалью.
	stub.stimuli_list = [gold]
	var food2 = S.new()
	food2.stimulus_type = S.StimulusType.FOOD
	food2.food_kind = "ration"
	food2.global_position = Vector2(500, 510)
	stub.stimuli_list = [food2]
	e.is_camp_vermin = true
	_assert(e._find_forage_target() == null, "world P0: camp vermin ignore forage")
	e.is_camp_vermin = false
	# Переход в подсостояние scavenge сам выбирает цель и ведёт к ней.
	var e2 = E.new()
	e2.enemy_type = E.EnemyType.RAT
	e2._apply_type_stats()
	e2.world = stub
	e2.home_pos = Vector2(500, 500)
	e2.global_position = Vector2(500, 500)
	e2.lair = null
	e2.lair_id = -1
	e2._start_life_substate("scavenge")
	_assert(e2.life_substate == "scavenge" and e2.state == E.EnemyState.WANDER_HOME and e2._forage_target == food2, "world P0: scavenge substate acquires forage target")
	# Видимое событие убийства врага с именем убийцы в main.on_enemy_died.
	var m = load("res://scripts/main.gd").new()
	var enemy_dummy = E.new()
	enemy_dummy.enemy_type = E.EnemyType.RAT
	enemy_dummy._apply_type_stats()
	enemy_dummy.global_position = Vector2(10, 10)
	enemy_dummy.alive = false
	var killer = G.new()
	killer.goblin_type = G.GoblinType.PEON
	killer._apply_type_base_stats()
	killer.goblin_name = "Тестовый Гоблин"
	killer.global_position = Vector2.ZERO
	killer.alive = true
	m.on_enemy_died(enemy_dummy, killer)
	var killed_ev: Dictionary = {}
	for we: Variant in m.world_event_log:
		if (we as Dictionary).get("event", "") == "enemy_killed":
			killed_ev = we as Dictionary
	_assert(str((killed_ev.get("meta", {}) as Dictionary).get("by", "")) == "Тестовый Гоблин", "world P0: enemy_killed world event records killer name")
	_assert(m.sim_stats.has("enemy_gold_stolen") and m.sim_stats.has("enemy_food_foraged") and m.sim_stats.has("king_defended"), "world P0: new additive world counters exist in sim_stats")
	m.free(); killer.free(); enemy_dummy.free()
	e2.free(); e.free(); lair.free(); stub.free()
	for st: Variant in [food, gold, lure, own_gold, food2]:
		if is_instance_valid(st):
			st.free()

func _test_hostile_cache_p0() -> void:
	var m = load("res://scripts/main.gd").new()
	var e1 = DummyEnemy.new()
	e1.global_position = Vector2(10, 0)
	e1.alive = true
	var e2 = DummyEnemy.new()
	e2.global_position = Vector2(20, 0)
	e2.alive = false
	m.enemies = [e1, e2]
	m._update_hostile_cache(0.0)
	var host: Array = m.get_hostile_targets_cached()
	_assert(host.size() == 1 and host[0] == e1, "hostile cache: only alive enemies included")
	e2.alive = true
	m._mark_hostile_cache_dirty()
	_assert(m.get_hostile_targets_cached() == [e1], "hostile cache: reader does not rebuild dirty list")
	m._update_hostile_cache(0.04)
	host = m.get_hostile_targets_cached()
	_assert(host.size() == 2 and host.has(e1) and host.has(e2), "hostile cache: dirty flag rebuilds list")
	e1.alive = false
	m._remove_hostile(e1)
	_assert(m.get_hostile_targets_cached() == [e2], "hostile cache: immediate death removal")
	m._update_hostile_cache(0.01)
	host = m.get_hostile_targets_cached()
	_assert(host.size() == 1 and host[0] == e2, "hostile cache: dead enemy removed on rebuild")
	m.enemies.clear()
	m._update_hostile_cache(0.04)
	_assert(m.get_hostile_targets_cached() == [e2], "hostile cache: stable before deadline")
	m._update_hostile_cache(0.01)
	host = m.get_hostile_targets_cached()
	_assert(host.is_empty(), "hostile cache: empty world gives empty list")
	m.free(); e1.free(); e2.free()

func _test_spawn_order() -> void:
	var G = load("res://scripts/goblin.gd")
	var later = G.new()
	var earlier = G.new()
	var world := StubWorld.new()
	var gold := Node2D.new()
	world.goblins_list = [earlier, later]
	earlier.stable_id = 0
	later.stable_id = 9
	for g in world.goblins_list:
		g.world = world
		g._gather_target = gold
		g._current_choice = "gold"
	_assert(later._escort_offset() == G.ESCORT_OFFSETS[1], "escort: ninth index wraps to slot one")
	_assert(earlier._flag_hold_spot(Vector2.ZERO) == Vector2(G.FLAG_SPOT_RING_R, 0), "flag: slot zero faces right")
	earlier.position.x = 8
	_assert(later.brain._gold_claimed_by_other(later, gold), "gold: earlier spawn wins tie at eight pixels")
	earlier.position.x = 9
	_assert(not later.brain._gold_claimed_by_other(later, gold), "gold: distance wins beyond eight pixels")
	later.free(); earlier.free(); gold.free(); world.free()

func _test_king_threat_selection() -> void:
	var g = load("res://scripts/goblin.gd").new()
	var king = load("res://scripts/king_stretcher.gd").new()
	var world := StubWorld.new()
	g.world = world
	g.king = king
	var first := DummyEnemy.new()
	var second := DummyEnemy.new()
	var retreat = load("res://scripts/enemy.gd").new()
	retreat.state = retreat.EnemyState.RETREAT
	world.enemies_list = [retreat]
	_assert(not g._king_in_danger(), "retreating enemy is not a threat")
	world.enemies_list = [retreat, first, second]
	first.position = Vector2(g.KING_DANGER_RADIUS, 0)
	second.position = -first.position
	_assert(g._find_enemy_near_king() == first, "defense: inclusive radius and stable tie order")
	second.position = Vector2(10, 0)
	_assert(g._king_in_danger() and g._find_enemy_near_king() == second, "any threat vs closest defense target")
	first.position = Vector2(320, 0)
	_assert(g._find_enemy_near_king() == second, "defense: outside radius ignored")
	king.last_attacker = first
	_assert(g._find_enemy_near_king() == first, "defense: last attacker at 320 takes priority")
	first.position.x += 1
	_assert(g._find_enemy_near_king() == second, "defense: last attacker beyond 320 ignored")
	first.free(); second.free(); retreat.free(); g.free(); king.free(); world.free()

func _test_stimulus_index() -> void:
	var m = load("res://scripts/main.gd").new()
	var S = load("res://scripts/stimulus.gd")
	var food = S.new()
	food.stimulus_type = S.StimulusType.FOOD
	var drum = S.new()
	drum.stimulus_type = S.StimulusType.DRUM
	m.stimuli.append(food)
	_assert(m.get_stimuli("drum").is_empty(), "stimuli: filter by kind")
	m.stimuli.append(drum)
	m.get_stimuli("drum").clear()
	_assert(m.get_stimuli("drum") == [drum], "stimuli: immediate append and independent result")
	food.taken = true
	_assert(m.get_stimuli("food").is_empty(), "stimuli: taken immediately excluded")
	food.free()
	_assert(m.get_stimuli("food").is_empty(), "stimuli: freed node ignored")
	m._cleanup_arrays()
	_assert(m.get_stimuli("drum") == [drum], "stimuli: rebuild after compaction")
	drum.free(); m.free()

func _test_policy_tree() -> void:
	var PT = load("res://scripts/policy_tree.gd")
	_assert(PT != null, "policy tree script loads")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.2}).get("action", "") == "flee", "policy: low hp -> flee")
	var flee_res: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.2})
	_assert(str(flee_res.get("node_type", "")) == "safety" and float(flee_res.get("confidence", 0.0)) >= 0.9, "policy v2: leaf has type and confidence")
	_assert((flee_res.get("trace", []) as Array).size() > 0, "policy v2: leaf has trace for dashboard")
	var gold_res: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.9, "gold_dist": 100.0})
	_assert(float(gold_res.get("weight", 0.0)) > 0.12 and (gold_res.get("alternatives", []) as Array).size() > 0, "policy v2: needs leaf has weight and alternatives")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "escort_active": true}).get("action", "") == "escort", "policy v2: escort leaf")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "drummer_follow": true}).get("action", "") == "follow_warrior", "policy v2: drummer follow leaf")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "archer_seek_ally": true}).get("action", "") == "seek_ally", "policy v2: archer seek ally leaf")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "pack_follow": true}).get("action", "") == "follow_pack", "policy v2: pack follow leaf")
	# Drives: гибкая мотивация обновляется и ограничена 0..1
	var GDrv = load("res://scripts/goblin.gd")
	var gd = GDrv.new()
	gd.alive = true
	gd.goblin_type = gd.GoblinType.PEON
	gd._apply_type_base_stats()
	gd._recalc_stats()
	gd.carry_motivation = 80.0
	# _apply_type_base_stats() роллит характер (randf) — фиксируем normal, чтобы формула
	# hunger=дефицит проверялась детерминированно (у coward теперь threshold от дефицита).
	gd.personality = "normal"
	gd._update_drives(1.0)
	_assert(gd.drives.size() == 8, "drives: 8 drives present")
	_assert(absf(float(gd.drives.get("hunger", -1.0)) - 0.2) < 0.01, "drives: hunger = 1 - motivation")
	gd.personality = "coward"
	gd.carry_motivation = 80.0
	gd._update_drives(1.0)
	_assert(absf(float(gd.drives.get("hunger", -1.0)) - 0.0) < 0.01,
		"drives: coward hunger = threshold(deficit 0.2) = 0")
	var all_in_range: bool = true
	for k: Variant in gd.drives.keys():
		var v: float = float(gd.drives[k])
		if v < 0.0 or v > 1.0:
			all_in_range = false
	_assert(all_in_range, "drives: all values in 0..1")
	gd.free()
	_assert(PT.evaluate_ctx({"hp_ratio": 0.4, "nearest_enemy_dist": 100.0, "allies_nearby": 0}).get("action", "") == "flee", "policy: hurt + enemy close + alone -> flee")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.4, "nearest_enemy_dist": 100.0, "allies_nearby": 3, "enemy_power_ratio": 1.0}).get("action", "") == "attack", "policy: hurt + enemy close + allies -> attack")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "king_under_attack": true}).get("action", "") == "defend_king", "policy: king under attack -> defend_king")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "carry_need": 0.5, "motivation": 0.8}).get("action", "") == "carry", "policy: carry need -> carry")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "has_lair_bounty": true, "lair_plan_ok": true, "lair_ratio": 1.0, "lair_required": 0.75}).get("action", "") == "attack_lair", "policy: lair bounty -> attack_lair")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "motivation": 0.1, "food_dist": 100.0}).get("action", "") == "eat_food", "policy: low motivation + food -> eat_food")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "gold_dist": 100.0}).get("action", "") == "gold", "policy: gold nearby -> gold")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "explore_dist": 200.0}).get("action", "") == "explore", "policy: explore nearby -> explore")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 0}).get("action", "") == "stone", "policy: stone nearby -> stone")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 4, "goblin_type": 0, "nearest_enemy_dist": 9999.0}).get("action", "") == "stone", "policy: peon tops up from 4 stones when stone is close and calm")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 5, "nearest_enemy_dist": 9999.0}).get("action", "") == "wander", "policy: no stone when stocked at cap 5 and calm")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9}).get("action", "") == "wander", "policy: default -> wander")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "collect_flag_dist": 120.0}).get("action", "") == "collect_flag", "policy: collect_flag leaf")
	var no_idle_seen := true
	for alt_i: Variant in PT.evaluate_ctx({"hp_ratio": 0.9}).get("alternatives", []):
		if str((alt_i as Dictionary).get("action", "")) == "idle":
			no_idle_seen = false
	_assert(no_idle_seen, "policy: dead idle leaf removed from alternatives")
	var w_no_collect: float = float(PT.evaluate_ctx({"hp_ratio": 0.6, "nearest_enemy_dist": 170.0, "collect_flag_dist": 100.0}).get("weight", 0.0))
	var w_far_collect: float = float(PT.evaluate_ctx({"hp_ratio": 0.6, "nearest_enemy_dist": 170.0}).get("weight", 0.0))
	_assert(w_no_collect > 0.60 and absf(w_far_collect - 0.315) < 0.01, "P1-A policy: collect_flag candidate suppresses no_stimulus bonus and mirrors brain score")
	var G = load("res://scripts/goblin.gd")
	var g = G.new()
	g.alive = true
	g.hp = 10
	g.max_hp = 100
	_assert(PT.evaluate(g).get("action", "") == "flee", "policy: evaluate() on goblin works (low hp -> flee)")
	g.free()


func _test_policy_p1_sync() -> void:
	var PT = load("res://scripts/policy_tree.gd")
	var G = load("res://scripts/goblin.gd")
	# 1) Логово: только по плану логова (lair_ratio >= lair_required), rejected/under_attack/engage_lock блокируют
	var lctx: Dictionary = {"hp_ratio": 0.9, "has_lair_bounty": true, "lair_plan_ok": true, "lair_ratio": 0.80, "lair_required": 0.75, "enemy_power_ratio": 0.1}
	_assert(PT.evaluate_ctx(lctx).get("action", "") == "attack_lair", "P1-A: lair attack uses lair plan ratio, not enemy ratio")
	var lctx2: Dictionary = lctx.duplicate(true)
	lctx2["lair_ratio"] = 0.70
	_assert(PT.evaluate_ctx(lctx2).get("action", "") != "attack_lair", "P1-A: lair ratio below required blocks attack_lair")
	var lctx3: Dictionary = lctx.duplicate(true)
	lctx3["lair_plan_ok"] = false
	_assert(PT.evaluate_ctx(lctx3).get("action", "") != "attack_lair", "P1-A: rejected lair plan blocks attack_lair")
	var lctx4: Dictionary = lctx.duplicate(true)
	lctx4["under_attack"] = true
	_assert(PT.evaluate_ctx(lctx4).get("action", "") != "attack_lair", "P1-A: under_attack blocks attack_lair")
	var lctx5: Dictionary = lctx.duplicate(true)
	lctx5["engage_locked"] = true
	_assert(PT.evaluate_ctx(lctx5).get("action", "") != "attack_lair", "P1-A: engage lock blocks attack_lair")
	# 2) Еда/золото/разведка/камни/флаг/грабёж: гейты синхронизированы с goblin_brain
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "motivation": 0.1, "food_dist": 100.0, "path_locked": true}).get("action", "") != "eat_food", "P1-A: path_locked blocks eat_food")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "motivation": 0.1, "food_dist": 500.0, "leash": 200.0}).get("action", "") != "eat_food", "P1-A: food beyond food_reach (leash*1.5) is skipped")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "gold_dist": 100.0, "gold_blocked": true}).get("action", "") != "gold", "P1-A: gold safety block removes gold leaf")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "gold_dist": 100.0, "gold_candidate_ok": false}).get("action", "") != "gold", "P1-A: no gold candidate -> no gold leaf")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "gold_dist": 100.0, "gold_home_dist": 700.0, "leash": 200.0}).get("action", "") != "gold", "P1-A: gold beyond reach from home skipped")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "explore_dist": 260.0, "leash": 100.0}).get("action", "") != "explore", "P1-A: explore beyond clamp(leash*2.5,200,700) skipped")
	var ehalf: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.9, "explore_dist": 200.0, "explore_eligible": 0.5})
	_assert(ehalf.get("action", "") == "explore" and float(ehalf.get("weight", 0.0)) > 0.3, "P1-A: explore eligibility scales factor instead of zeroing leaf")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 0, "stone_home_dist": 800.0, "leash": 200.0}).get("action", "") != "stone", "P1-A: stone beyond leash*2.4 from home skipped")
	var st_res: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 0, "stone_scared": true})
	_assert(st_res.get("action", "") == "wander", "P1-A: scared stone does not beat wander")
	var st_alt_sc: float = -1.0
	for alt_s: Variant in st_res.get("alternatives", []):
		if str((alt_s as Dictionary).get("action", "")) == "stone":
			st_alt_sc = float((alt_s as Dictionary).get("weight", 0.0))
	_assert(st_alt_sc >= 0.0 and st_alt_sc <= 0.06, "P1-A: stone scared score capped at 0.06")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "collect_flag_dist": 200.0, "flag_unsafe": true}).get("action", "") != "collect_flag", "P1-A: unsafe flag skipped")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "collect_flag_dist": 200.0, "flag_revisit_cd": 3.0}).get("action", "") != "collect_flag", "P1-A: flag revisit cd blocks collect_flag")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "collect_flag_dist": 200.0, "under_attack": true}).get("action", "") != "collect_flag", "P1-A: under_attack blocks collect_flag")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "collect_flag_dist": 200.0, "nearest_enemy_dist": 160.0}).get("action", "") != "collect_flag", "P1-A: enemy<170 blocks collect_flag")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "raid_available": true, "raid_score": 0.9}).get("action", "") == "raid_village", "P1-A: raid candidate from _find_raid_candidate used")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "raid_available": false}).get("action", "") != "raid_village", "P1-A: no raid candidate -> no raid leaf")
	# 3) rally / expedition leaves
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "goblin_type": 2, "drum_influence": 0.8}).get("action", "") == "rally", "P1-A: warrior with drum influence -> rally")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "goblin_type": 2, "drum_influence": 0.8, "path_locked": true}).get("action", "") != "rally", "P1-A: path_locked blocks rally")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "goblin_type": 0, "drum_influence": 0.8}).get("action", "") != "rally", "P1-A: non-warrior does not rally")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "expedition_action": "collect_key", "expedition_score": 0.58}).get("action", "") == "collect_key", "P1-A: expedition collect_key leaf")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "expedition_action": "rescue_cage", "expedition_score": 0.58}).get("action", "") == "rescue_cage", "P1-A: expedition rescue_cage leaf")
	# 4) _build_context на живом Goblin: P1-поля присутствуют, план логова кэшируется
	var stub = StubWorld.new()
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = stub
	g.hp = g.max_hp
	g.global_position = Vector2.ZERO
	var ctx: Dictionary = PT._build_context(g)
	for key: String in ["attack_required", "attack_plan_ok", "lair_plan_ok", "lair_ratio", "lair_required", "path_locked", "free_self", "leash", "under_attack", "engage_locked", "drum_influence", "raid_available", "raid_marked", "raid_score", "raid_ratio", "raid_required", "gold_candidate_ok", "gold_blocked", "stone_scared", "flag_unsafe", "expedition_action", "gold_reach", "carry_score"]:
		_assert(ctx.has(key), "P1-A context has " + key)
	_assert("policy_lair_plan_cache" in g, "P1-A: lair plan cache stored on goblin")
	g.free()
	stub.free()
	# 5) policy-побег больше не форсируется в обход _should_flee/носильщика/талантов
	var src: String = FileAccess.get_file_as_string("res://scripts/goblin.gd")
	_assert(src.find("if policy_pref == \"flee\" and state != State.FLEEING:") < 0, "P1-A: forced policy flee removed from _decide")
	_assert(src.find("if _should_flee():\n\t\t_start_flee(flee_extra)") >= 0, "P1-A: standard flee receives policy trace")
	# 6) policy-бонусы для rally/collect_key/rescue_cage в мозге
	var BrainScript = load("res://scripts/goblin_brain.gd")
	var gb_g = G.new()
	var gb_stub = StubWorld.new()
	var gb_king = StubKing.new()
	gb_g.alive = true
	gb_g.goblin_type = G.GoblinType.WARRIOR
	gb_g._apply_type_base_stats()
	gb_g._recalc_stats()
	gb_g.world = gb_stub
	gb_g.king = gb_king
	gb_g.king.has_target = true
	gb_g.global_position = Vector2.ZERO
	var gb = BrainScript.new()
	gb.decide_policy_action = "rally"
	gb.decide_policy_confidence = 1.0
	gb_g.brain = gb
	_assert(absf(gb_g._policy_bonus_for("rally", 0.15, 0.30) - 0.30) < 0.001, "P1-A: brain rally policy bonus")
	_assert(gb_g._policy_bonus_for("collect_key", 0.25, 0.40) == 0.0, "P1-A: brain policy bonus only for chosen action")
	gb_stub.free(); gb_king.free(); gb_g.free()


func _test_policy_hysteresis_p0() -> void:
	var PT = load("res://scripts/policy_tree.gd")
	var G = load("res://scripts/goblin.gd")
	# Policy tree: микро-инерция и бонус wander без стимулов рядом.
	var near_ctx: Dictionary = {"hp_ratio": 0.9, "gold_dist": 520.0}
	_assert(PT.evaluate_ctx(near_ctx).get("action", "") == "wander", "policy: far gold vs wander")
	var near_ctx2: Dictionary = near_ctx.duplicate()
	near_ctx2["current_action"] = "gold"
	_assert(PT.evaluate_ctx(near_ctx2).get("action", "") == "gold", "policy: current_action inertia breaks close tie")
	_assert(float(PT.evaluate_ctx({"hp_ratio": 0.9}).get("weight", 0.0)) >= 0.31, "policy: wander bonus when no stimuli nearby")
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	# Адаптивный бонус policy tree с порогом уверенности.
	g._decide_policy_action = "gold"
	g._decide_policy_confidence = 0.5
	_assert(g._policy_bonus_for("gold", 0.25, 0.40) == 0.0, "policy bonus: below confidence threshold is ignored")
	g._decide_policy_confidence = 0.65
	_assert(absf(g._policy_bonus_for("gold", 0.25, 0.40) - 0.25) < 0.001, "policy bonus: base at threshold")
	g._decide_policy_confidence = 0.95
	var hi: float = g._policy_bonus_for("gold", 0.25, 0.40)
	_assert(hi > 0.25 and hi <= 0.40, "policy bonus: grows with confidence up to cap")
	_assert(g._policy_bonus_for("carry", 0.25, 0.40) == 0.0, "policy bonus: only for chosen policy action")
	# Гистерезис выбора: маржа/инерция и commit-окно needs-действий.
	g._current_choice = "gold"
	g._needs_commit_cd = 0.0
	g._needs_commit_action = ""
	var res: Dictionary = g._pick_action_with_hysteresis([{"action": "gold", "score": 0.50}, {"action": "eat_food", "score": 0.53}], "eat_food", 0.53)
	_assert(str(res.get("action", "")) == "gold", "hysteresis: margin keeps current action")
	res = g._pick_action_with_hysteresis([{"action": "gold", "score": 0.50}, {"action": "eat_food", "score": 0.60}], "eat_food", 0.60)
	_assert(str(res.get("action", "")) == "eat_food", "hysteresis: clear better action switches")
	g._current_choice = "carry"
	g._needs_commit_action = "carry"
	g._needs_commit_cd = 2.0
	res = g._pick_action_with_hysteresis([{"action": "carry", "score": 0.50}, {"action": "gold", "score": 0.90}], "gold", 0.90)
	_assert(str(res.get("action", "")) == "carry", "hysteresis: needs commit blocks another needs action")
	res = g._pick_action_with_hysteresis([{"action": "carry", "score": 0.50}, {"action": "attack", "score": 0.60}], "attack", 0.60)
	_assert(str(res.get("action", "")) == "attack", "hysteresis: attack overrides needs commit")
	# Deadzone социального следования (start 90 / stop 45).
	var sk = StubKing.new()
	var stub = StubWorld.new()
	g.king = sk
	g.world = stub
	g.global_position = Vector2.ZERO
	g.hp = g.max_hp
	g.state = g.State.WANDER
	g.drives["pack"] = 0.5
	var leader := Node2D.new()
	leader.global_position = Vector2(100, 0)
	g._pack_leader = leader
	g._pack_following = false
	_assert(g._pack_follow_needed() == true, "follow deadzone: starts when leader beyond 90px")
	leader.global_position = Vector2(70, 0)
	_assert(g._pack_follow_needed() == true, "follow deadzone: keeps following inside deadzone")
	leader.global_position = Vector2(40, 0)
	_assert(g._pack_follow_needed() == false, "follow deadzone: stops when close <=45px")
	leader.global_position = Vector2(70, 0)
	_assert(g._pack_follow_needed() == false, "follow deadzone: does not restart below 90px")
	leader.global_position = Vector2(95, 0)
	_assert(g._pack_follow_needed() == true, "follow deadzone: restarts above 90px")
	leader.free()
	sk.free()
	stub.free()
	g.free()


func _test_run_metrics_helper() -> void:
	var RM = load("res://scripts/run_metrics.gd")
	var decs: Array = [
		{"team": "goblin", "unit_id": "u1", "unit_name": "Гоб", "action": "gold", "t": 1.0, "score": 0.50, "alt1_action": "eat_food", "alt1_score": 0.45},
		{"team": "goblin", "unit_id": "u1", "unit_name": "Гоб", "action": "eat_food", "t": 2.0, "score": 0.60, "alt1_action": "", "alt1_score": 0.0},
		{"team": "goblin", "unit_id": "u1", "unit_name": "Гоб", "action": "gold", "t": 3.0, "score": 0.70, "alt1_action": "", "alt1_score": 0.0},
		{"team": "goblin", "unit_id": "u1", "unit_name": "Гоб", "action": "attack_hit", "t": 3.5, "score": 1.0},
	]
	var m: Dictionary = RM.compute_osc_metrics(decs)
	_assert(int(m.get("goblin_decisions", 0)) == 4, "run metrics: counts goblin decisions")
	_assert(int(m.get("choice_decisions", 0)) == 3, "run metrics: excludes event actions")
	_assert(int(m.get("action_switches", 0)) == 2, "run metrics: counts action switches")
	_assert(int(m.get("aba_10s", 0)) == 1, "run metrics: detects A->B->A within 10s")
	_assert(int(m.get("close_gap", 0)) == 1, "run metrics: counts close score gap")
	_assert(absf(float(m.get("osc_index", 0.0)) - 33.33) < 0.05, "run metrics: osc_index = 100*aba/choices")


func _test_economy_p0_fixes() -> void:
	var M = load("res://scripts/map_generator.gd")
	var G = load("res://scripts/goblin.gd")
	var S = load("res://scripts/stimulus.gd")
	var MainScript = load("res://scripts/main.gd")
	# --- 1) Отмена/усиление флага разведки: возврат ровно уплаченного, без прибыли ---
	var m = MainScript.new()
	m.map = M.new()
	m.map.map_width = 12
	m.map.map_height = 12
	m.map.map_seed = 7
	m.map.generate()
	m.tile_size = 32
	var pos: Vector2 = m.map.grid_to_world(Vector2i(4, 4)) + Vector2(16, 16)
	m.gold = 50
	m._place_explore_reward_at(pos)
	_assert(m.gold == 45, "economy: explore flag costs 5")
	var fm: Node = null
	for s: Variant in m.stimuli:
		if is_instance_valid(s) and int(s.stimulus_type) == int(S.StimulusType.EXPLORE):
			fm = s
	_assert(fm != null and int(fm.paid_gold) == 5 and int(fm.reward_gold) == 7, "economy: explore marker separates paid (5) and reward (7)")
	m._boost_reward_marker(fm)
	_assert(m.gold == 43 and int(fm.paid_gold) == 7 and int(fm.reward_gold) == 9, "economy: boost adds 2 to both paid and reward")
	m._cancel_reward_marker(fm)
	_assert(m.gold == 50, "economy: cancel refunds paid gold (no profit)")
	for _i in range(10):
		m.stim_cd_left.clear()
		m._place_explore_reward_at(pos)
		var mk: Node = m.stimuli[m.stimuli.size() - 1]
		m._cancel_reward_marker(mk)
	_assert(m.gold == 50, "economy: 10 place/cancel cycles leave treasury unchanged")
	# --- 2) G — приманка: при подборе не даёт золота, опыта и склонности ---
	m.stim_cd_left.clear()
	m.stimuli.clear()
	m.gold = 50
	m._place_stimulus_at(pos, S.StimulusType.GOLD)
	_assert(m.gold == 50, "economy: G lure is free")
	var lure_m: Node = null
	for s: Variant in m.stimuli:
		if is_instance_valid(s) and int(s.stimulus_type) == int(S.StimulusType.GOLD):
			lure_m = s
	_assert(lure_m != null and bool(lure_m.is_lure) and int(lure_m.amount) == 0, "economy: G creates a lure with 0 amount")
	var stub = StubWorld.new()
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = stub
	g.global_position = Vector2.ZERO
	g.state = G.State.GATHERING
	var lure = S.new()
	lure.stimulus_type = S.StimulusType.GOLD
	lure.is_lure = true
	lure.amount = 0
	lure.global_position = Vector2.ZERO
	g._gather_target = lure
	var gold0: int = stub.gold
	var exp0: int = g.exp_points
	var apt0: float = float(g.aptitude.get("gather", 0.0))
	g._on_arrived()
	_assert(stub.gold == gold0, "economy: picking up G lure gives no treasury gold")
	_assert(g.exp_points == exp0, "economy: picking up G lure gives no exp")
	_assert(absf(float(g.aptitude.get("gather", 0.0)) - apt0) < 0.001, "economy: picking up G lure gives no gather aptitude")
	_assert(int(stub.stats.get("gold_lure_taken", 0)) == 1, "economy: gold_lure_taken counter increments")
	# Настоящая добыча золота (не приманка) по-прежнему даёт казну и опыт.
	var real_gold = S.new()
	real_gold.stimulus_type = S.StimulusType.GOLD
	real_gold.is_loot = true
	real_gold.amount = 5
	real_gold.global_position = Vector2.ZERO
	g._gather_target = real_gold
	g.state = G.State.GATHERING
	var gold1: int = stub.gold
	var exp1: int = g.exp_points
	var pg1: int = g.personal_gold
	g._on_arrived()
	_assert(stub.gold == gold1 + 4, "economy: real gold loot adds 70% to treasury")
	_assert(g.personal_gold == pg1 + 1, "economy: real gold loot gives 30% to personal wallet")
	_assert(g.exp_points > exp1 or g.level > 1, "economy: real gold loot still gives exp")
	# Крупная куча: 10 золота -> 3 личных / 7 в казну.
	var big_gold = S.new()
	big_gold.stimulus_type = S.StimulusType.GOLD
	big_gold.is_loot = true
	big_gold.amount = 10
	big_gold.global_position = Vector2.ZERO
	g._gather_target = big_gold
	g.state = G.State.GATHERING
	var gold_b2: int = stub.gold
	var pg_b2: int = g.personal_gold
	g._on_arrived()
	_assert(stub.gold == gold_b2 + 7 and g.personal_gold == pg_b2 + 3, "economy: 10 gold splits 7 treasury / 3 personal (30%)")
	g.free()
	stub.free()
	m.free()
	# --- 3) «Королевское знамя»: +10% скорость и урон в радиусе 260 px ---
	var stub2 = StubWorld.new()
	var sk = StubKing.new()
	var g2 = G.new()
	g2.goblin_type = G.GoblinType.PEON
	g2._apply_type_base_stats()
	g2._recalc_stats()
	g2.personality = "normal"
	g2.world = stub2
	g2.king = sk
	g2.global_position = Vector2.ZERO
	sk.global_position = Vector2(100, 0)
	_assert(g2._calc_outgoing_damage(null, 10) == 10, "banner: no damage bonus without upgrade")
	stub2.king_upgrades.append("royal_banner")
	_assert(g2._calc_outgoing_damage(null, 10) == 11, "banner: +10% damage inside 260 px aura")
	sk.global_position = Vector2(300, 0)
	_assert(g2._calc_outgoing_damage(null, 10) == 10, "banner: no damage bonus outside aura")
	# Скорость: near (100 px) -> 50*1.1=55; far (265 px, до catch-up 270 px) -> 50.
	sk.global_position = Vector2(100, 0)
	g2.move_speed = 50.0
	g2.path = PackedVector2Array([Vector2(1000, 0)])
	g2.path_index = 0
	g2.global_position = Vector2.ZERO
	g2.state = G.State.WANDER
	g2._move_along_path(1.0)
	_assert(absf(g2.global_position.x - 55.0) < 0.05, "banner: +10% speed inside aura")
	sk.global_position = Vector2(265, 0)
	g2.move_speed = 50.0
	g2.path = PackedVector2Array([Vector2(1000, 0)])
	g2.path_index = 0
	g2.global_position = Vector2.ZERO
	g2.state = G.State.WANDER
	g2._move_along_path(1.0)
	_assert(absf(g2.global_position.x - 50.0) < 0.05, "banner: no speed bonus outside aura")
	g2.free()
	stub2.free()
	sk.free()


func _test_telemetry_review_fixes() -> void:
	var G = load("res://scripts/goblin.gd")
	var K = load("res://scripts/king_stretcher.gd")
	var RM = load("res://scripts/run_metrics.gd")
	# №11: одно успешное прикрепление к носилкам увеличивает carry_attached ровно на 1.
	var stub = StubWorld.new()
	var k = K.new()
	k.global_position = Vector2.ZERO
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = stub
	g.king = k
	g.global_position = Vector2(10, 0)
	g.carry_motivation = 80.0
	g.set_meta("want_carry", true)
	g._on_arrived()
	_assert(g.state == G.State.CARRYING, "telemetry: goblin attaches to king on arrival")
	_assert(int(stub.stats.get("carry_attached", 0)) == 1, "telemetry: one attach increments carry_attached exactly once")
	g.free()
	k.free()
	stub.free()
	# Метаданные телеметрии: схема, версия Godot, git SHA доступны.
	_assert(int(RM.TELEMETRY_SCHEMA_VERSION) >= 2, "telemetry: schema version is set")
	_assert(str(RM.godot_version_string()).length() > 0, "telemetry: godot version string available")
	_assert(str(RM.read_git_short_sha()).length() > 0, "telemetry: git sha helper returns a value")


func _test_archer_drummer_ai_and_range() -> void:
	var G = load("res://scripts/goblin.gd")
	# Дальность лучника: стреляет с дистанции, а не в упор
	var ar = G.new()
	ar.goblin_type = ar.GoblinType.ARCHER
	ar._apply_type_base_stats()
	ar._recalc_stats()
	_assert(ar.attack_range >= 120.0, "archer attack_range is ranged (>=120)")
	_assert(ar.attack_range <= 200.0, "archer attack_range is not too huge (<=200)")
	var pe = G.new()
	pe.goblin_type = pe.GoblinType.PEON
	pe._apply_type_base_stats()
	_assert(pe.attack_range <= 30.0, "peon attack_range stays melee")
	pe.free()
	# AI-анимации лучника
	ar.alive = true
	_assert(ar._load_ai_frames() == true, "archer AI frames load")
	for anim: String in ["idle", "aim", "draw", "release", "shoot"]:
		_assert(ar._warrior_ai_frames.has(anim), "archer AI anim loaded: " + anim)
	_assert(ar._warrior_ai_frames["idle"].size() == 1, "archer idle has 1 frame")
	_assert(ar._warrior_ai_frames["shoot"].size() == 4, "archer shoot has 4 frames")
	ar.state = ar.State.IDLE
	_assert(ar._warrior_ai_desired_anim(false, false) == "idle", "archer idle mapping")
	_assert(ar._warrior_ai_desired_anim(true, false) == "aim", "archer move mapping")
	_assert(ar._warrior_ai_desired_anim(false, true) == "shoot", "archer attack mapping")
	_assert(ar._warrior_ai_frames["shoot"][0].get_width() == 232, "archer AI frame width 232")
	ar.free()
	# AI-анимации барабанщика
	var dr = G.new()
	dr.goblin_type = dr.GoblinType.DRUMMER
	dr._apply_type_base_stats()
	dr._recalc_stats()
	dr.alive = true
	_assert(dr._load_ai_frames() == true, "drummer AI frames load")
	for anim: String in ["idle", "drum", "march", "death"]:
		_assert(dr._warrior_ai_frames.has(anim) and dr._warrior_ai_frames[anim].size() == 4, "drummer AI anim loaded: " + anim)
	dr.state = dr.State.IDLE
	_assert(dr._warrior_ai_desired_anim(false, false) == "idle", "drummer idle mapping")
	_assert(dr._warrior_ai_desired_anim(true, false) == "march", "drummer move mapping")
	_assert(dr._warrior_ai_desired_anim(false, true) == "drum", "drummer attack mapping")
	dr.alive = false
	_assert(dr._warrior_ai_desired_anim(false, false) == "death", "drummer death mapping")
	_assert(dr._warrior_ai_frames["drum"][0].get_width() == 232, "drummer AI frame width 232")
	dr.free()


func _test_flee_escort_and_party() -> void:
	var G = load("res://scripts/goblin.gd")
	_assert(G.FLEE_SPEED_MULT > 1.2, "flee speed multiplier > 1.2")
	_assert(G.KING_ESCORT_SPEED_MULT > 1.2, "escort speed multiplier > 1.2")
	_assert(G.KING_DANGER_RADIUS >= 150.0, "king danger radius >= 150")
	var main_script = load("res://scripts/main.gd")
	var party: Array = main_script.INITIAL_PARTY_TYPES
	var peons: int = party.count(0)
	var carriers: int = party.count(1)
	var warriors: int = party.count(2)
	var gatherers: int = party.count(3)
	var archers: int = party.count(4)
	var drummers: int = party.count(5)
	_assert(party.size() == 9, "initial party size 9")
	_assert(peons == 9, "initial party: all 9 goblins are peons")
	_assert(carriers == 0 and warriors == 0 and gatherers == 0 and archers == 0 and drummers == 0, "initial party: no pre-assigned classes")
	# Проверка опасности короля и сопровождения на реальном KingStretcher
	var K = load("res://scripts/king_stretcher.gd")
	var king = K.new()
	king.attached_carriers = 4
	king.carriers_needed = 4
	king.has_target = true
	var g = G.new()
	g.alive = true
	g.king = king
	_assert(g._king_in_danger() == false, "king not in danger when calm")
	king.under_attack_timer = 6.0
	_assert(g._king_in_danger() == true, "king in danger when under attack")
	_assert(g._should_escort_king() == true, "non-carrier escorts moving king")
	g._start_escort_king()
	_assert(g.state == g.State.GUARDING, "escort sets GUARDING state")
	_assert(g._escort_offset().length() > 10.0, "escort offset is non-zero")
	king.has_target = false
	_assert(g._should_escort_king() == false, "no escort without king target")
	g.free()
	king.free()
	# Мотивация камня: обычный ресурс, не доминирует и угасает с запасом/переноской
	var stone := Node2D.new()
	stone.global_position = Vector2(50, 0)
	var gs = G.new()
	gs.alive = true
	gs.goblin_type = gs.GoblinType.PEON
	gs._apply_type_base_stats()
	gs._recalc_stats()
	gs.global_position = Vector2.ZERO
	gs.king = K.new()
	gs.king.has_target = false
	gs.stones = 0
	var s0: float = gs._stone_motivation(stone, 0.0)
	_assert(s0 <= 0.65 and s0 > 0.2, "stone motivation is solid at zero stones")
	gs.stones = 2
	var s2: float = gs._stone_motivation(stone, 0.0)
	gs.stones = 4
	var s4: float = gs._stone_motivation(stone, 0.0)
	_assert(s4 < s2 and s2 < s0, "stone motivation drops monotonically from 0 to 4 stones")
	gs.stones = 0
	var sc: float = gs._stone_motivation(stone, 0.5)
	_assert(sc < s0, "stone motivation drops when carry drive is high")
	gs.stones = 5
	_assert(gs._stone_motivation(stone, 0.0) == 0.0, "no stone motivation at cap 5")
	gs.free()
	stone.free()


func _test_carrier_relay_idle_fallback_and_live_telemetry() -> void:
	var G = load("res://scripts/goblin.gd")
	var K = load("res://scripts/king_stretcher.gd")
	var ML = load("res://scripts/main_live_run.gd")
	var TL = load("res://scripts/telemetry_log.gd")
	var MainS = load("res://scripts/main.gd")
	var LairS = load("res://scripts/lair.gd")
	# 1) Отдельное кольцо решений гоблинов в TelemetryLog (аддитивно).
	var tl = TL.new(4, 4)
	tl.add_decision({"action": "state_transition", "team": "enemy", "reason": "state_transition"}, 1.0)
	tl.add_decision({"action": "wander", "team": "goblin", "reason": "default"}, 2.0)
	tl.add_decision({"action": "carry", "team": "goblin", "reason": "carry_target"}, 3.0)
	_assert(tl.decisions_total == 3 and tl.goblin_decisions_total == 2 and tl.goblin_decisions.size() == 2,
		"telemetry: goblin decisions have separate ring")
	_assert(str(tl.goblin_decisions[0]["action"]) == "wander", "telemetry: goblin ring stores only goblin entries")
	_assert(int(tl.export_counts().get("goblin_decisions_exported", -1)) == 2,
		"telemetry: export counts include goblin ring")
	tl.reset()
	_assert(tl.goblin_decisions.is_empty() and tl.goblin_decisions_total == 0, "telemetry: reset clears goblin ring")
	# 2) Live timeline и payload: hp/позиция/цель/носильщики/P/ключи + goblin_decisions.
	var host = StubLiveHost.new()
	var host_tl = TL.new(10, 10)
	host.telemetry_log = host_tl
	host_tl.add_decision({"action": "wander", "team": "goblin", "reason": "default", "unit_name": "Гоб", "unit_type": "0"}, 2.0)
	host.decision_log = host_tl.decisions
	var hk = K.new()
	hk.global_position = Vector2(100.0, 50.0)
	hk.hp = 77
	hk.max_hp = 130
	hk.has_target = true
	hk.target_position = Vector2(300.0, 200.0)
	hk.carriers_needed = 4
	hk.attached_carriers = 3
	host.king = hk
	ML.sample_live_state(host)
	_assert(host._live_timeline.size() == 1, "live: sample appends timeline entry")
	var te: Dictionary = host._live_timeline[0]
	_assert(int(te.get("khp", -1)) == 77 and int(te.get("p", -1)) == 7, "live timeline: king hp and pressure")
	_assert(absf(float(te.get("kx", 0.0)) - 100.0) < 0.1 and bool(te.get("kt", false)),
		"live timeline: king position and target flag")
	_assert(int(te.get("ca", -1)) == 3 and int(te.get("cn", -1)) == 4, "live timeline: carriers attached/needed")
	_assert(int(te.get("keys", -1)) == 2, "live timeline: expedition keys")
	var payload: Dictionary = ML.build_live_payload(host, true, "loss")
	_assert((payload.get("goblin_decisions", []) as Array).size() == 1, "live payload: goblin_decisions ring exported")
	var cfg: Dictionary = payload.get("config", {})
	_assert(int(cfg.get("goblin_decisions_total", -1)) == 1 and int(cfg.get("goblin_decisions_exported", -1)) == 1,
		"live payload: goblin decision counts in config")
	_assert((payload.get("timeline", []) as Array).size() == 1
		and bool(((payload.get("timeline", []) as Array)[0] as Dictionary).get("kt", false)),
		"live payload: enriched timeline exported")
	hk.free()
	host.free()
	# 3) Эстафета носильщиков: низкая мотивация -> relief рядом -> отрыв с reason=relay и lock.
	var stub = StubWorld.new()
	var slmap = StraightLineMap.new()
	stub.map = slmap
	var ck = K.new()
	ck.global_position = Vector2.ZERO
	ck.has_target = true
	ck.carriers_needed = 4
	stub.king = ck
	ck.attach_carrier(); ck.attach_carrier(); ck.attach_carrier()
	var carrier = G.new()
	carrier.goblin_type = G.GoblinType.PEON
	carrier._apply_type_base_stats()
	carrier._recalc_stats()
	carrier.world = stub
	carrier.king = ck
	carrier.map = slmap
	carrier.alive = true
	carrier.hp = carrier.max_hp
	carrier.state = carrier.State.CARRYING
	carrier.carry_motivation = 12.0
	carrier.global_position = Vector2(10.0, 0.0)
	carrier._carry_slot = ck.request_attach(carrier)
	var relief = G.new()
	relief.goblin_type = G.GoblinType.PEON
	relief._apply_type_base_stats()
	relief._recalc_stats()
	relief.world = stub
	relief.king = ck
	relief.map = slmap
	relief.alive = true
	relief.hp = relief.max_hp
	relief.state = relief.State.WANDER
	relief.carry_motivation = 80.0
	relief.global_position = Vector2(20.0, 0.0)
	stub.goblins_list = [carrier, relief]
	carrier._decide()
	_assert(carrier.state != carrier.State.CARRYING, "relay: low-motivation carrier leaves stretcher")
	_assert(int(stub.stats.get("carry_relay", 0)) == 1, "relay: carry_relay stat increments")
	var detach_reason := ""
	for ev_v: Variant in stub.world_events:
		var ev: Dictionary = ev_v
		if str(ev.get("event", "")) == "carry_detach":
			detach_reason = str((ev.get("meta", {}) as Dictionary).get("reason", ""))
	_assert(detach_reason == "relay", "relay: carry_detach records reason=relay")
	_assert(relief.state == relief.State.MOVE_TO_TARGET and bool(relief.get_meta("want_carry", false)),
		"relay: relief goblin starts carry approach")
	_assert(float(ck.relay_lock) > 0.0, "relay: king relay_lock set")
	# Второй носильщик при активном lock не отрывается, даже если relief рядом.
	var carrier2 = G.new()
	carrier2.goblin_type = G.GoblinType.PEON
	carrier2._apply_type_base_stats()
	carrier2._recalc_stats()
	carrier2.world = stub
	carrier2.king = ck
	carrier2.map = slmap
	carrier2.alive = true
	carrier2.hp = carrier2.max_hp
	carrier2.state = carrier2.State.CARRYING
	carrier2.carry_motivation = 12.0
	carrier2.global_position = Vector2(10.0, 0.0)
	carrier2._carry_slot = ck.request_attach(carrier2)
	var relief2 = G.new()
	relief2.goblin_type = G.GoblinType.PEON
	relief2._apply_type_base_stats()
	relief2._recalc_stats()
	relief2.world = stub
	relief2.king = ck
	relief2.map = slmap
	relief2.alive = true
	relief2.hp = relief2.max_hp
	relief2.state = relief2.State.WANDER
	relief2.carry_motivation = 80.0
	relief2.global_position = Vector2(20.0, 0.0)
	stub.goblins_list = [carrier, relief, carrier2, relief2]
	carrier2._decide()
	_assert(carrier2.state == carrier2.State.CARRYING and int(stub.stats.get("carry_relay", 0)) == 1,
		"relay: relay_lock blocks second drop in same window")
	# P0: мотивация <=5 не даёт attach даже при want_carry (защита от цикла на 0).
	carrier2.state = carrier2.State.WANDER
	carrier2.carry_motivation = 0.0
	carrier2.set_meta("want_carry", true)
	carrier2.global_position = ck.global_position
	var attached_low: bool = carrier2._try_attach_to_king()
	_assert(not attached_low and not bool(carrier2.get_meta("want_carry", false)), "relay: low motivation never attaches")
	carrier.free(); relief.free(); carrier2.free(); relief2.free(); ck.free(); slmap.free(); stub.free()
	# 4) Idle fallback: при активной стоянке раненый гоблин идёт к ближайшей палатке.
	var istub = StubWorld.new()
	var imap = StraightLineMap.new()
	istub.map = imap
	var icamp = StubIdleCamp.new()
	icamp.global_position = Vector2(100.0, 0.0)
	icamp.tents = [Vector2(100.0, 0.0), Vector2(50.0, 0.0)]
	istub.camp_node = icamp
	var ik = K.new()
	ik.global_position = Vector2(100.0, 0.0)
	ik.has_target = false
	ik.carriers_needed = 4
	istub.king = ik
	var ig = G.new()
	ig.goblin_type = G.GoblinType.PEON
	ig._apply_type_base_stats()
	ig._recalc_stats()
	ig.world = istub
	ig.king = ik
	ig.map = imap
	ig.alive = true
	ig.state = ig.State.WANDER
	ig.carry_motivation = 100.0
	ig._morale = 1.0
	ig._burst_damage = 0.0
	ig.hp = 30
	ig.max_hp = 100
	ig.camp_heal_stop = 0.45
	ig.global_position = Vector2(0.0, 200.0)
	istub.goblins_list = [ig]
	ig._decide()
	_assert(ig.state == ig.State.MOVE_TO_TARGET and ig.target_pos.distance_to(Vector2(50.0, 0.0)) < 1.0,
		"idle fallback: wounded goblin goes to nearest camp tent")
	_assert(ig._camp_active_without_target(), "idle fallback: active camp without king target detected")
	# 5) Увеличенная дистанция спавна волн и награда за логово синхронизированы.
	_assert(float(MainS.PRESSURE_SPAWN_DIST_MIN) >= 300.0
		and float(MainS.PRESSURE_SPAWN_DIST_MAX) > float(MainS.PRESSURE_SPAWN_DIST_MIN)
		and float(MainS.PRESSURE_SPAWN_MIN_KING_DIST) >= 280.0,
		"balance: pressure wave spawn distance increased")
	_assert(int(LairS.get_config("rat_nest").get("destroy_gold", 0)) == 40
		and int(LairS.get_config("brute_den").get("destroy_gold", 0)) == 100
		and int(LairS.get_config("troll_ravine").get("destroy_gold", 0)) == 120,
		"balance: lair destroy gold raised")
	var lj: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/bestiary/lairs.json"))
	var ljd: Dictionary = lj if lj is Dictionary else {}
	var ljm: Dictionary = ljd.get("lairs", {})
	_assert(int((ljm.get("rat_nest", {}) as Dictionary).get("destroy_gold", 0)) == 40
		and int((ljm.get("bandit_camp", {}) as Dictionary).get("destroy_gold", 0)) == 65,
		"balance: lairs.json destroy_gold matches Lair.CONFIG")
	ig.free(); ik.free(); icamp.free(); imap.free(); istub.free()


func _test_monster_life_and_passive_xp() -> void:
	var E = load("res://scripts/enemy.gd")
	var e = E.new()
	e.enemy_type = E.EnemyType.RAT
	e._apply_type_stats()
	e.level = 1
	e.lair_id = -1
	var r_stray: float = e.passive_xp_rate()
	e.lair_id = 1
	var r_lair: float = e.passive_xp_rate()
	_assert(r_lair < r_stray, "passive xp: lair-bound learns faster than stray")
	e.level = 4
	var r_lvl4: float = e.passive_xp_rate()
	_assert(r_lvl4 > r_lair, "passive xp: diminishing returns with level")
	e.lair_id = -1
	var allowed: Array = ["hunt", "scavenge", "idle_none", "socialize", "train", "hoard", "rest", "spar", "mark", "migrate", "investigate"]
	var sub_ok: bool = true
	for _i in range(10):
		if not allowed.has(e._pick_life_substate()):
			sub_ok = false
	_assert(sub_ok, "life substate is valid for rat")
	e.free()
	# Логово: клад, укрепление, лидер
	var L = load("res://scripts/lair.gd")
	var l = L.new()
	l.alive = true
	l.lair_id = 5
	l.add_treasure(10)
	_assert(l.treasure == 10, "lair treasure accumulates")
	l.add_treasure(100)
	_assert(l.treasure == 50, "lair treasure capped at 50")
	l.reinforcement = 2
	_assert(l.effective_defense_allowance() == l.defense_allowance + 1, "lair reinforcement boosts defense allowance")
	l.reinforcement = 0
	var hp_before: int = l.max_hp
	l.tick(119.0)
	_assert(l.reinforcement == 0 and l.max_hp == hp_before, "lair does not reinforce before 2 minutes of peace")
	l.tick(1.0)
	_assert(l.reinforcement == 1 and l.max_hp > hp_before, "lair reinforces after 2 minutes of peace")
	l.leader_id = 12345
	_assert(l.is_leader(null) == false, "lair is_leader handles null")
	l.free()


func _test_p1_world_automation() -> void:
	var E = load("res://scripts/enemy.gd")
	var L = load("res://scripts/lair.gd")
	var G = load("res://scripts/goblin.gd")
	var C = load("res://scripts/camp.gd")
	var stub = StubWorld.new()
	# 1) Умный монстр слышит шум и идёт исследовать
	var e = E.new()
	e.enemy_type = E.EnemyType.ARCHER
	e._apply_type_stats()
	e.is_smart = true
	e.state = E.EnemyState.HOME_IDLE
	e.world = stub
	stub.noise_pos = Vector2(120, 80)
	var heard: bool = e._try_hear_noise()
	_assert(heard == true, "P1: smart enemy hears noise")
	_assert(e.state == E.EnemyState.ALERT, "P1: noise puts smart enemy into ALERT")
	_assert(e.life_substate == "investigate", "P1: noise sets investigate substate")
	_assert(int(stub.stats.get("enemy_investigate_triggered", 0)) == 1, "P1: investigate counter incremented")
	_assert(e._try_hear_noise() == false, "P1: noise cooldown blocks immediate re-investigate")
	_assert(e.age_sec == 0.0, "P1: enemy age telemetry starts at zero")
	# 2) Логово: вылазка мести
	var l = L.new()
	l.alive = true
	l.lair_id = 7
	l.world = stub
	l.reinforcement = 2
	l.treasure = 20
	var e1 = E.new()
	e1.lair_id = 7
	e1.alive = true
	var e2 = E.new()
	e2.lair_id = 7
	e2.alive = true
	stub.enemies_list = [e1, e2]
	_assert(l.can_revenge() == true, "P1: reinforced lair with treasure can revenge")
	_assert(l.revenge_sally_size() == 2, "P1: revenge sally starts at pair")
	l.reinforcement = 3
	l.treasure = 40
	_assert(l.revenge_sally_size() == 4, "P1: max revenge sally grows to 4")
	l.tick(0.01)
	_assert(int(stub.sallies) == 1 and stub.last_mode == "revenge", "P1: lair tick triggers revenge sally")
	_assert(int(stub.last_min_count) == 4, "P1: revenge sally requests 4 monsters")
	_assert(int(stub.stats.get("lair_revenge_sally", 0)) == 1, "P1: revenge counter incremented")
	# 3) Раненый житель логова отступает и лечится в логове (+25% HP за 10 с)
	var er = E.new()
	er.enemy_type = E.EnemyType.RAT
	er._apply_type_stats()
	er.max_hp = 40
	er.hp = 10
	er.lair = l
	er.lair_id = 7
	er.role = "resident"
	er.world = stub
	er.take_damage(1, null)
	_assert(er.state == E.EnemyState.RETREAT, "P1: low-HP resident retreats to lair")
	er.global_position = l.global_position
	er._arrive_retreat()
	_assert(er._lair_heal_timer == 10.0, "P1: lair retreat starts 10s heal")
	var hp_before: int = er.hp
	er._update_lair_healing(10.0)
	_assert(er.hp == hp_before + 10, "P1: lair heals 25% max HP over 10s")
	_assert(int(stub.stats.get("lair_heal", 0)) == 10, "P1: lair heal counter records HP")
	# 4) Стоянка: давление, кратное 5, ускоряет крыс
	var c = C.new()
	c.world = stub
	stub.world_pressure_level = 5
	_assert(c._rat_pressure_mult() == 1.25, "P1: pressure x5 speeds camp rats")
	_assert(c._effective_rat_first() < float(C.get_config_all()["rat_first"]), "P1: pressure x5 spawns first camp rat earlier")
	stub.world_pressure_level = 4
	_assert(c._rat_pressure_mult() == 1.0, "P1: non-multiple pressure does not speed camp rats")
	c.free()
	# 5) Основной мир: смягчённый рост HP и барабанный зов
	var m = load("res://scripts/main.gd").new()
	_assert(absf(m.pressure_hp_mult(20) - 1.45) < 0.001, "P3: pressure HP mult 0.018/level до P5 и 0.024/level с P6")
	_assert(m.has_method("spawn_drum_call"), "P1: main exposes spawn_drum_call")
	m.free()
	# 6) Авто-выдергивание застрявшего гоблина к союзнику
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.world = stub
	var ally = G.new()
	ally.goblin_type = G.GoblinType.WARRIOR
	ally._apply_type_base_stats()
	ally.global_position = Vector2(500, 500)
	stub.goblins_list = [ally, g]
	g.global_position = Vector2.ZERO
	var tp: bool = g._try_unstuck_teleport()
	_assert(tp == true, "P1: unstuck teleport succeeds with ally")
	_assert(absf(g.global_position.distance_to(ally.global_position) - 60.0) < 2.0, "P1: unstuck teleport places goblin near ally")
	_assert(int(stub.stats.get("goblin_unstuck_teleport", 0)) == 1, "P1: unstuck teleport counter incremented")
	# cleanup
	ally.free()
	g.free()
	e1.free()
	e2.free()
	er.free()
	l.free()
	e.free()
	stub.free()


func _test_p2_world_automation() -> void:
	var E = load("res://scripts/enemy.gd")
	var L = load("res://scripts/lair.gd")
	var G = load("res://scripts/goblin.gd")
	var stub = StubWorld.new()
	# 1) Миграция к богатому логову (hoard raid)
	var lr = L.new()
	lr.alive = true
	lr.lair_id = 4
	lr.treasure = 30
	lr.global_position = Vector2(500, 0)
	stub.lairs_list = [lr]
	var boar = E.new()
	boar.enemy_type = E.EnemyType.WILD_BOAR
	boar._apply_type_stats()
	boar.world = stub
	boar.global_position = Vector2.ZERO
	_assert(boar._find_hoard_raid_lair(1200.0) == lr, "P2: boar finds rich lair for hoard raid")
	lr.treasure = 29
	_assert(boar._find_hoard_raid_lair(1200.0) == null, "P2: lair with treasure <30 is not raid target")
	boar.free()
	# 2) Социальная жизнь логова
	lr.lair_id = 7
	lr.treasure = 10
	lr.reinforcement = 1
	lr.world = stub
	var se1 = E.new()
	se1.enemy_type = E.EnemyType.RAT
	se1._apply_type_stats()
	se1.lair_id = 7
	se1.role = "resident"
	se1.state = E.EnemyState.HOME_IDLE
	se1.alive = true
	se1.world = stub
	var se2 = E.new()
	se2.enemy_type = E.EnemyType.RAT
	se2._apply_type_stats()
	se2.lair_id = 7
	se2.role = "resident"
	se2.state = E.EnemyState.HOME_IDLE
	se2.alive = true
	se2.world = stub
	stub.enemies_list = [se1, se2]
	_assert(lr.can_social() == true, "P2: reinforced lair with treasure can socialize")
	lr._social_cd = 0.0
	lr.tick(0.01)
	_assert(int(stub.stats.get("lair_social_event", 0)) == 1, "P2: lair tick triggers social event")
	_assert(se1.life_substate == "socialize" or se2.life_substate == "socialize", "P2: lair residents get socialize substate")
	# 3) Король под давлением: событие и +20 loyalty охране
	var m = load("res://scripts/main.gd").new()
	var k = load("res://scripts/king_stretcher.gd").new()
	k.under_attack_timer = 6.0
	k.hp = 80
	m.king = k
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.global_position = Vector2(50, 0)
	g.world = stub
	m.goblins = [g]
	m.sim_stats["king_under_pressure"] = 0
	m._king_pressure_cd = 0.0
	m._update_king_pressure()
	_assert(int(m.sim_stats.get("king_under_pressure", 0)) == 1, "P2: king under pressure counter incremented")
	_assert(g.king_loyalty_boost_timer > 0.0, "P2: nearby goblin receives loyalty boost timer")
	stub.enemies_list = []
	g.king = null
	g.king_loyalty_boost_timer = 0.0
	g._update_drives(0.0)
	var l0: float = float(g.drives.get("loyalty", 0.0))
	g.king_loyalty_boost_timer = 3.0
	g._update_drives(0.0)
	var l1: float = float(g.drives.get("loyalty", 0.0))
	_assert(l1 > l0, "P2: king pressure boosts goblin loyalty drive")
	# 4) Рейд стаи на ближайшее логово
	var m2 = load("res://scripts/main.gd").new()
	var lr2 = L.new()
	lr2.alive = true
	lr2.lair_id = 3
	lr2.global_position = Vector2(300, 0)
	lr2.lair_name_ru = "Тест-логово"
	m2.lairs = [lr2]
	m2.king = k
	m2.sim_stats["pack_raid_started"] = 0
	var raid_ok: bool = m2.spawn_pack_raid_target()
	_assert(raid_ok == true, "P2: pack raid target spawned")
	_assert(int(m2.sim_stats.get("pack_raid_started", 0)) == 1, "P2: pack raid counter incremented")
	_assert(m2.stimuli.size() == 1 and int(m2.stimuli[0].target_lair) == 3, "P2: pack raid creates bounty on nearest lair")
	# 5) Каскадное отступление после 4 смертей рядом
	var m3 = load("res://scripts/main.gd").new()
	var ce1 = E.new()
	ce1.enemy_type = E.EnemyType.RAT
	ce1._apply_type_stats()
	ce1.alive = true
	ce1.global_position = Vector2(100, 100)
	var ce2 = E.new()
	ce2.enemy_type = E.EnemyType.RAT
	ce2._apply_type_stats()
	ce2.alive = true
	ce2.global_position = Vector2(120, 100)
	m3.enemies = [ce1, ce2]
	m3.sim_stats["enemy_cascade_retreat"] = 0
	for _i in range(4):
		m3._check_enemy_death_cascade(int(E.EnemyType.RAT), Vector2(100, 100))
	_assert(int(m3.sim_stats.get("enemy_cascade_retreat", 0)) == 1, "P2: death cascade triggers after 4 same-type deaths")
	_assert(ce1.state == E.EnemyState.ALERT and ce1.life_substate == "investigate", "P2: stray survivor investigates death spot")
	# 6) События мира пишутся в игровом времени
	m3._world_time = 12.5
	m3.record_world_event("test_t", {"x": 1})
	_assert(absf(float(m3.world_event_log[-1]["t"]) - 12.5) < 0.001, "P2: world events use game time")
	# cleanup
	m.free()
	m2.free()
	m3.free()
	g.free()
	k.free()
	se1.free()
	se2.free()
	ce1.free()
	ce2.free()
	lr.free()
	stub.free()


func _test_analyst_p0_fixes() -> void:
	var PT = load("res://scripts/policy_tree.gd")
	# 1) needs-слой всегда даёт хотя бы одну альтернативу (wander)
	var def_res: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.9})
	_assert(def_res.get("action", "") == "wander" and (def_res.get("alternatives", []) as Array).size() > 0, "P0 fix: default wander has alternatives")
	var low_hp_res: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.2})
	_assert((low_hp_res.get("alternatives", []) as Array).size() > 0, "P0 fix: safety leaf has alternatives")
	# 2) P1-A: атака в needs-слое идёт по плану планировщика (ratio >= required), без ролевых порогов
	var atk_ctx: Dictionary = {"hp_ratio": 0.9, "enemy_power_ratio": 1.0, "attack_plan_ok": true, "attack_required": 1.0, "nearest_enemy_dist": 150.0, "goblin_type": 2, "drives": {"bravado": 0.2}}
	_assert(PT.evaluate_ctx(atk_ctx).get("action", "") == "attack", "P1-A: attack leaf when planner plan accepted (ratio >= required)")
	var atk_ctx2: Dictionary = atk_ctx.duplicate(true)
	atk_ctx2["attack_plan_ok"] = false
	_assert(PT.evaluate_ctx(atk_ctx2).get("action", "") != "attack", "P1-A: rejected attack plan blocks attack leaf")
	var atk_ctx3: Dictionary = atk_ctx.duplicate(true)
	atk_ctx3["enemy_power_ratio"] = 0.9
	_assert(PT.evaluate_ctx(atk_ctx3).get("action", "") != "attack", "P1-A: ratio below required blocks attack leaf")
	var atk_ctx4: Dictionary = atk_ctx.duplicate(true)
	atk_ctx4["engage_locked"] = true
	_assert(PT.evaluate_ctx(atk_ctx4).get("action", "") != "attack", "P1-A: engage lock blocks attack leaf")
	# 3) Недостижимый стимул исключается из поиска после path_fail
	var G = load("res://scripts/goblin.gd")
	var E = load("res://scripts/stimulus.gd")
	var stub = StubWorld.new()
	var s = E.new()
	s.stimulus_type = E.StimulusType.GOLD
	s.global_position = Vector2(200, 0)
	stub.stimuli_list = [s]
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.world = stub
	g.global_position = Vector2.ZERO
	_assert(g._find_nearest_stimulus("gold") == s, "P0 fix: reachable stimulus is found")
	g._unreachable_stimuli[int(s.get_instance_id())] = 5.0
	_assert(g._find_nearest_stimulus("gold") == null, "P0 fix: blacklisted stimulus skipped")
	# 3b) Кулдаун после выхода из побега/лечения не даёт циклиться по HP
	g.hp = 25
	g.max_hp = 100
	g.personality = "normal"
	g._morale = 1.0
	g._burst_damage = 0.0
	g._flee_exit_cooldown = 8.0
	_assert(g._should_flee() == false, "P0 fix: flee exit cooldown suppresses non-critical HP flee cycle")
	g.hp = 10
	_assert(g._should_flee() == true, "P0 fix: critical HP can still flee during cooldown")
	g.hp = 20
	g._flee_exit_cooldown = 0.0
	_assert(g._should_flee() == true, "P0 fix: low HP flees again after cooldown")
	# 4) Убийца получает личное золото за убийство (экономика талантов)
	var m = load("res://scripts/main.gd").new()
	var enemy = load("res://scripts/enemy.gd").new()
	enemy.enemy_type = 0
	enemy._apply_type_stats()
	enemy.global_position = Vector2(10, 10)
	enemy.alive = false
	var killer = G.new()
	killer.goblin_type = G.GoblinType.WARRIOR
	killer._apply_type_base_stats()
	killer.global_position = Vector2(0, 0)
	killer.alive = true
	m.sim_stats["enemy_died"] = 0
	m.sim_stats["kill_gold_earned"] = 0
	m.on_enemy_died(enemy, killer)
	_assert(killer.personal_gold > 0, "P0 fix: killer receives personal gold")
	_assert(int(m.sim_stats.get("kill_gold_earned", 0)) > 0, "P0 fix: kill_gold_earned counter increments")
	m.free()
	killer.free()
	enemy.free()
	# P0-B: нейтральный кабан не должен вызывать ложную защиту короля.
	var K = load("res://scripts/king_stretcher.gd")
	var boar = load("res://scripts/enemy.gd").new()
	boar.enemy_type = 3 # WILD_BOAR
	boar._apply_type_stats()
	boar.alive = true
	boar.global_position = Vector2(50, 0)
	var k2 = K.new()
	k2.global_position = Vector2.ZERO
	var gk = G.new()
	gk.goblin_type = G.GoblinType.PEON
	gk._apply_type_base_stats()
	gk._recalc_stats()
	gk.king = k2
	gk.global_position = Vector2(10, 0)
	var stub_b = StubWorld.new()
	stub_b.enemies_list = [boar]
	gk.world = stub_b
	_assert(boar.neutral and not boar.provoked, "P0-B: wild boar starts neutral")
	_assert(not gk._hostile_targets().has(boar), "P0-B: neutral unprovoked boar is not hostile target")
	_assert(gk._find_enemy_near_king() == null, "P0-B: neutral boar does not trigger king defense")
	boar.provoked = true
	stub_b.enemies_list = [boar]
	_assert(gk._hostile_targets().has(boar), "P0-B: provoked boar becomes hostile target")
	# P0-E: осиротевший баунти логова очищается, а бесплатный PackRaid не занимает лимит наград.
	var MainScript = load("res://scripts/main.gd")
	var m2p = MainScript.new()
	m2p.stimuli.clear()
	var bounty_orphan = load("res://scripts/stimulus.gd").new()
	bounty_orphan.stimulus_type = 5 # BOUNTY
	bounty_orphan.target_lair = 999
	bounty_orphan.world = m2p
	m2p.stimuli.append(bounty_orphan)
	bounty_orphan._process(0.0)
	_assert(bounty_orphan.taken or not is_instance_valid(bounty_orphan) or bounty_orphan.is_queued_for_deletion(), "P0-E: orphan lair bounty is removed")
	var pack = load("res://scripts/stimulus.gd").new()
	pack.stimulus_type = 5 # BOUNTY
	pack.reward_gold = 0
	pack.lifetime = -1.0
	pack.name = "PackRaid_test"
	pack.world = m2p
	m2p.stimuli.append(pack)
	_assert(m2p._count_active_stimuli(5) == 0, "P0-E: free PackRaid bounty does not consume bounty limit")
	pack.queue_free()
	m2p.free()
	gk.free()
	k2.free()
	boar.free()
	stub_b.free()
	g.free()
	s.free()
	stub.free()


func _test_revive_and_leaders() -> void:
	var G = load("res://scripts/goblin.gd")
	var MainScript = load("res://scripts/main.gd")
	var m = MainScript.new()
	# 1) Цена оживления растёт с уровнем и талантами
	var c1: int = m.revive_cost_for({"level": 1, "talents": []})
	var c3: int = m.revive_cost_for({"level": 3, "talents": []})
	var c3t: int = m.revive_cost_for({"level": 3, "talents": ["scout_light_step"]})
	_assert(c1 == 8, "P2 revive: lvl1 base cost is 8")
	_assert(c3 == 40 and c3 > c1, "P2 revive: lvl3 cost is 40 (quadratic level term)")
	_assert(c3t == 49 and c3t > c3, "P2 revive: talent adds 9")
	m.world_pressure_level = 5
	m.sim_stats["goblin_revived"] = 10
	_assert(m.revive_cost_for({"level": 1, "talents": []}) == 8, "P1 revive: no inflation below P6")
	m.world_pressure_level = 6
	m.sim_stats["goblin_revived"] = 2
	_assert(m.revive_cost_for({"level": 1, "talents": []}) == 8, "P1 revive: first 3 revives have base price")
	m.sim_stats["goblin_revived"] = 3
	_assert(m.revive_cost_for({"level": 1, "talents": []}) == 10, "P1 revive: 4th revive costs x1.25 at P6")
	m.sim_stats["goblin_revived"] = 9
	_assert(m.revive_cost_for({"level": 1, "talents": []}) == 32, "P1 revive: inflation caps at x4")
	m.world_pressure_level = 0
	m.sim_stats["goblin_revived"] = 0
	# 2) Лимит максимального отряда
	_assert(m.MAX_GOBLINS == 20, "revive: max goblin cap is 20")
	var crowd: Array = []
	for _i in range(m.MAX_GOBLINS):
		var cg = G.new()
		cg.alive = true
		crowd.append(cg)
	m.goblins = crowd
	_assert(m._try_spawn_goblin_paid(G.GoblinType.PEON) == false, "revive: max goblin cap blocks paid hire")
	m.goblins = []
	for cg: Variant in crowd:
		cg.free()
	# 3) Снимок гоблина и восстановление с вещами/талантами
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.goblin_name = "Тест"
	g.personality = "greedy"
	g.level = 4
	g.exp_points = 7
	g.exp_to_next = 65
	g.personal_gold = 11
	g.stones = 3
	g.is_leader = true
	g.talents.append("scout_light_step")
	g.talent_branch = "scout"
	g.action_history = {"carry": 3}
	g._recalc_stats()
	var snap: Dictionary = g.make_snapshot()
	var g2 = G.new()
	g2.goblin_type = G.GoblinType.PEON
	g2._apply_type_base_stats()
	g2._recalc_stats()
	g2.apply_snapshot(snap)
	_assert(g2.goblin_name == "Тест" and g2.level == 4, "revive: snapshot restores name and level")
	_assert(g2.talents.has("scout_light_step") and g2.talent_branch == "scout", "revive: snapshot restores talents")
	_assert(g2.personal_gold == 11 and g2.stones == 3, "revive: snapshot restores belongings (gold/stones)")
	_assert(g2.is_leader == true and g2.max_hp == g.max_hp and g2.hp == g2.max_hp, "revive: snapshot restores leader flag and full stats")
	_assert(int(g2.action_history.get("carry", 0)) == 3 and g2.personality == "greedy", "revive: snapshot restores history and personality")
	# 4) Смерть сохраняет павшего в лазарет
	var m2 = MainScript.new()
	var g3 = G.new()
	g3.goblin_type = G.GoblinType.WARRIOR
	g3._apply_type_base_stats()
	g3._recalc_stats()
	g3.goblin_name = "Павший"
	g3.level = 3
	g3.talents.append("warrior_hard_hit")
	g3.personal_gold = 5
	g3.alive = true
	m2.goblins = [g3]
	m2.on_goblin_died(g3, null)
	_assert(m2.fallen_goblins.size() == 1 and m2.goblins.is_empty(), "revive: death stores fallen goblin")
	_assert(str(m2.fallen_goblins[0].get("name", "")) == "Павший" and int(m2.fallen_goblins[0].get("level", 0)) == 3, "revive: fallen snapshot keeps name/level")
	_assert((m2.fallen_goblins[0].get("talents", []) as Array).has("warrior_hard_hit"), "revive: fallen snapshot keeps talents")
	# 4b) Само оживление: списывает золото и возвращает гоблина с вещами/талантами
	m2.gold = 100
	var cost_before: int = m2.revive_cost_for(m2.fallen_goblins[0])
	var revived_ok: bool = m2.revive_goblin(0)
	_assert(revived_ok == true and m2.fallen_goblins.is_empty(), "revive: revive_goblin clears fallen entry")
	_assert(m2.gold == 100 - cost_before, "revive: revive deducts gold cost from treasury upfront")
	_assert(m2.revive_queue.size() == 1 and m2.get_goblins().is_empty(), "revive: goblin waits in queue instead of instant spawn")
	m2._tick_revive_queue(30.0)
	_assert(m2.revive_queue.is_empty() and m2.get_goblins().size() == 1, "revive: queued goblin spawns after delay")
	var rg: Variant = m2.get_goblins()[0] if m2.get_goblins().size() > 0 else null
	_assert(rg != null and str(rg.goblin_name) == "Павший" and int(rg.level) == 3 and int(rg.personal_gold) == 5 and rg.talents.has("warrior_hard_hit"), "revive: revived goblin keeps name, level, gold and talents")
	_assert(int(m2.sim_stats.get("goblin_revived", 0)) == 1 and int(m2.sim_stats.get("revive_queued", 0)) == 1, "revive: queued/reborn counters increment")
	# 4c) Очередь последовательная: второй ждёт первого, задержка растёт с уровнем.
	var m2q = MainScript.new()
	var q1 = G.new(); q1.goblin_type = G.GoblinType.WARRIOR; q1._apply_type_base_stats(); q1._recalc_stats(); q1.goblin_name = "Оч1"; q1.level = 2; q1.alive = true
	var q2 = G.new(); q2.goblin_type = G.GoblinType.WARRIOR; q2._apply_type_base_stats(); q2._recalc_stats(); q2.goblin_name = "Оч2"; q2.level = 4; q2.alive = true
	var qs1: Dictionary = q1.make_snapshot(); var qs2: Dictionary = q2.make_snapshot()
	q1.free(); q2.free()
	var qfallen: Array[Dictionary] = [qs1, qs2]
	m2q.fallen_goblins = qfallen
	m2q.gold = 1000
	_assert(absf(m2q.revive_duration_for(qs1) - 6.0) < 0.01 and absf(m2q.revive_duration_for(qs2) - 10.0) < 0.01, "revive: delay grows with level (6s lvl2, 10s lvl4)")
	_assert(m2q.revive_goblin(0) == true and m2q.revive_goblin(0) == true, "revive: two goblins can be queued")
	_assert(m2q.revive_queue.size() == 2 and m2q.fallen_goblins.is_empty(), "revive: FIFO queue holds two")
	m2q._tick_revive_queue(5.0)
	_assert(m2q.get_goblins().is_empty() and m2q.revive_queue.size() == 2, "revive: first not ready at 5s of 6s")
	m2q._tick_revive_queue(1.5)
	_assert(m2q.get_goblins().size() == 1 and str(m2q.get_goblins()[0].goblin_name) == "Оч1" and m2q.revive_queue.size() == 1, "revive: first finishes, second starts only after first")
	m2q._tick_revive_queue(9.0)
	_assert(m2q.get_goblins().size() == 1, "revive: second waits 10s sequentially")
	m2q._tick_revive_queue(1.5)
	_assert(m2q.get_goblins().size() == 2 and int(m2q.sim_stats.get("goblin_revived", 0)) == 2, "revive: second finishes after its own delay")
	m2q.free()
	# 5) Лидеры: не больше двух, переносятся через _capture_campaign_leaders
	var m3 = MainScript.new()
	var l1 = G.new(); l1.alive = true; l1.goblin_type = G.GoblinType.WARRIOR; l1._apply_type_base_stats(); l1.goblin_name = "Л1"
	var l2 = G.new(); l2.alive = true; l2.goblin_type = G.GoblinType.ARCHER; l2._apply_type_base_stats(); l2.goblin_name = "Л2"
	var l3 = G.new(); l3.alive = true; l3.goblin_type = G.GoblinType.PEON; l3._apply_type_base_stats(); l3.goblin_name = "Л3"
	m3.goblins = [l1, l2, l3]
	m3.selected_goblin = l1; m3._toggle_selected_leader()
	m3.selected_goblin = l2; m3._toggle_selected_leader()
	m3.selected_goblin = l3; m3._toggle_selected_leader()
	_assert(l1.is_leader and l2.is_leader and not l3.is_leader, "leaders: max 2 leaders enforced")
	m3._capture_campaign_leaders()
	_assert(m3.campaign_leaders.size() == 2, "leaders: up to 2 leaders captured for next level")
	_assert(bool(m3.campaign_leaders[0].get("is_leader", false)) and bool(m3.campaign_leaders[1].get("is_leader", false)), "leaders: captured snapshots keep leader flag")
	m3.free(); m2.free(); m.free()
	l1.free(); l2.free(); l3.free()
	g2.free(); g.free(); g3.free()


func _test_local_life_leash() -> void:
	var G = load("res://scripts/goblin.gd")
	var PT = load("res://scripts/policy_tree.gd")
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.level = 1
	g.personality = "normal"
	g.talents.clear()
	_assert(absf(g._personal_leash() - 180.0) < 0.01, "leash: lv1 peon normal = 180")
	g.personality = "brave"
	_assert(absf(g._personal_leash() - 240.0) < 0.01, "leash: brave adds +60")
	g.personality = "coward"
	_assert(absf(g._personal_leash() - 120.0) < 0.01, "leash: coward subtracts 60")
	g.goblin_type = G.GoblinType.GATHERER
	g.level = 2
	g.personality = "greedy"
	g.talents.append("scout_light_step")
	_assert(absf(g._personal_leash() - 370.0) < 0.01, "leash: level/role/personality/scout talent combine")
	# Explore eligibility
	var p = G.new()
	p.goblin_type = G.GoblinType.PEON
	p._apply_type_base_stats()
	p.level = 1
	p.personality = "normal"
	p.talents.clear()
	_assert(p._explore_eligible() == 0.0, "explore: lv1 normal peon is not eligible")
	p.level = 2
	_assert(p._explore_eligible() > 0.0, "explore: lv2 non-coward peon is eligible")
	p.level = 1
	p.talents.append("scout_light_step")
	_assert(p._explore_eligible() > 0.0, "explore: scout talent makes eligible")
	p.talents.clear()
	p.level = 3
	p.personality = "coward"
	_assert(p._explore_eligible() == 0.0, "explore: lv3 coward without scout talent is not eligible")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "explore_dist": 200.0, "explore_eligible": 0.0}).get("action", "") != "explore", "explore: policy needs skips ineligible explorer")
	p.free()
	g.free()


func _test_goblin_development() -> void:
	var G = load("res://scripts/goblin.gd")
	# 1) Без явной склонности — сбалансированный рост +1/+1, становление не готово.
	var g = G.new()
	g.alive = true
	g.goblin_type = g.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	var s0: int = g.strength
	var a0: int = g.agility
	g.gain_exp(g.exp_to_next)
	_assert(g.level == 2 and g.str_growth == 1 and g.agi_growth == 1, "dev: no aptitude -> balanced +1/+1 growth")
	_assert(g.strength == s0 + 1 and g.agility == a0 + 1, "dev: balanced growth applies +1/+1 stats")
	_assert(g.evolution_candidate() == "", "dev: peon without clear aptitude does not evolve")
	g.free()
	# 2) Доминирует ближний бой -> Сила растёт быстрее -> потенциал воина.
	var w = G.new()
	w.alive = true
	w.goblin_type = w.GoblinType.PEON
	w._apply_type_base_stats()
	w._recalc_stats()
	w.aptitude["melee"] = 10.0
	var ws0: int = w.strength
	var wa0: int = w.agility
	w.gain_exp(w.exp_to_next)
	_assert(w.strength == ws0 + 2 and w.agility == wa0, "dev: melee aptitude gives +2 STR / +0 AGI on level up")
	_assert(w.str_growth == 2 and w.agi_growth == 0, "dev: str/agi growth counters track differential growth")
	_assert(float(w.class_potential()["warrior"]) >= 0.75, "dev: STR growth + melee gives warrior potential >= 0.75")
	_assert(float(w.class_potential()["archer"]) < 0.5, "dev: warrior build has low archer potential")
	_assert(w.evolution_candidate() == "warrior", "dev: melee peon candidate is warrior")
	_assert(w.development_summary_ru().contains("Воин"), "dev: inspector summary shows potentials")
	# 3) Безопасность: без короля/стоянки становление не запускается, _maybe_evolve ждёт.
	var stub = StubWorld.new()
	var sk = StubKing.new()
	sk.global_position = w.global_position
	w.hp = w.max_hp
	w.world = stub
	w.king = sk
	w.state = w.State.WANDER
	# король рядом -> можно становиться
	var evolved_ok: bool = w._maybe_evolve()
	_assert(evolved_ok == true and int(w.goblin_type) == int(w.GoblinType.WARRIOR), "dev: peon evolves into warrior near king")
	_assert(int(stub.stats.get("goblin_evolved", 0)) == 1 and int(stub.stats.get("evolution_peon_to_warrior", 0)) == 1, "dev: evolution counters recorded")
	_assert(w.level == 2 and w.str_growth == 2, "dev: evolution preserves level and growth")
	# 4) Лидеры не меняют класс.
	var ldr = G.new()
	ldr.alive = true
	ldr.goblin_type = ldr.GoblinType.PEON
	ldr._apply_type_base_stats()
	ldr._recalc_stats()
	ldr.aptitude["melee"] = 10.0
	ldr.gain_exp(ldr.exp_to_next)
	ldr.is_leader = true
	_assert(ldr.evolution_candidate() == "" and ldr._evolve_to("warrior") == false, "dev: leaders do not evolve class")
	ldr.free()
	# 5) Дальний бой -> Ловкость -> лучник.
	var r = G.new()
	r.alive = true
	r.goblin_type = r.GoblinType.PEON
	r._apply_type_base_stats()
	r._recalc_stats()
	r.aptitude["ranged"] = 10.0
	var rs0: int = r.strength
	var ra0: int = r.agility
	r.gain_exp(r.exp_to_next)
	_assert(r.strength == rs0 and r.agility == ra0 + 2, "dev: ranged aptitude gives +0 STR / +2 AGI on level up")
	_assert(r.evolution_candidate() == "archer", "dev: AGI growth + ranged gives archer candidate")
	_assert(r._evolve_to("archer") == true and int(r.goblin_type) == int(r.GoblinType.ARCHER), "dev: peon evolves into archer")
	_assert(r.attack_range >= 120.0, "dev: evolved archer has ranged attack_range")
	r.free()
	# 6) Сбор -> собиратель; переноска -> носильщик; поддержка -> барабанщик.
	var ga = G.new()
	ga.alive = true
	ga.goblin_type = ga.GoblinType.PEON
	ga._apply_type_base_stats()
	ga.aptitude["gather"] = 10.0
	ga.gain_exp(ga.exp_to_next)
	_assert(ga.evolution_candidate() == "gatherer" and ga.agi_growth == 2, "dev: gather aptitude -> gatherer")
	ga.free()
	var ca = G.new()
	ca.alive = true
	ca.goblin_type = ca.GoblinType.PEON
	ca._apply_type_base_stats()
	ca.aptitude["carry"] = 10.0
	ca.gain_exp(ca.exp_to_next)
	_assert(ca.evolution_candidate() == "carrier" and ca.str_growth == 2, "dev: carry aptitude -> carrier")
	ca.free()
	var dr = G.new()
	dr.alive = true
	dr.goblin_type = dr.GoblinType.PEON
	dr._apply_type_base_stats()
	dr.aptitude["support"] = 10.0
	dr.gain_exp(dr.exp_to_next)
	_assert(dr.str_growth == 1 and dr.agi_growth == 1, "dev: support aptitude keeps balanced stat growth")
	_assert(dr.evolution_candidate() == "drummer" and dr._evolve_to("drummer"), "dev: support aptitude -> drummer")
	_assert(dr.stones >= 5, "dev: evolved drummer receives stones for throws")
	dr.free()
	# Смешанный ритм с явным перевесом поддержки (~25% support, остальное переноска/сбор/бой) даёт барабанщика.
	var dm = G.new()
	dm.alive = true
	dm.goblin_type = dm.GoblinType.PEON
	dm._apply_type_base_stats()
	dm.personality = "normal"
	dm.aptitude = {"melee": 2.0, "ranged": 1.5, "carry": 6.0, "gather": 4.5, "support": 4.5}
	dm.level = 2
	dm.str_growth = 1
	dm.agi_growth = 1
	_assert(float(dm.class_potential()["drummer"]) >= 0.70 and dm.evolution_candidate() == "drummer", "dev: 25% support mix becomes drummer candidate")
	# Но небольшая примесь support (5%) не перебивает боевую/сборную профессию.
	dm.aptitude = {"melee": 8.0, "ranged": 1.0, "carry": 3.0, "gather": 1.0, "support": 1.8}
	dm.str_growth = 2
	# Ровно 10% поддержки (~0.43 потенциала) и даже 18% (~0.60) не перебивают выраженного воина.
	_assert(float(dm.class_potential()["drummer"]) < 0.62 and dm.evolution_candidate() != "drummer", "dev: moderate support admixture does not displace warrior")
	dm.free()

	# Мягкий потолок барабанщиков (~25% живого отряда): 2 барабанщика из 9 уже закрывают слот третьему.
	var cstub = StubWorld.new()
	var cparty: Array = []
	for i in range(8):
		var cgp = G.new()
		cgp.alive = true
		cgp.goblin_type = G.GoblinType.DRUMMER if i < 2 else G.GoblinType.PEON
		cstub.goblins_list.append(cgp)
		cparty.append(cgp)
	var cdr = G.new()
	cdr.alive = true
	cdr.goblin_type = G.GoblinType.PEON
	cdr._apply_type_base_stats()
	cdr.personality = "normal"
	cdr.level = 2
	cdr.aptitude["support"] = 10.0
	cdr.world = cstub
	cstub.goblins_list.append(cdr)
	_assert(not cdr._drummer_cap_available() and cdr.evolution_candidate() != "drummer", "dev: drummer party cap prevents >25% drummer clump")
	(cparty[1] as Node2D).goblin_type = G.GoblinType.PEON
	_assert(cdr._drummer_cap_available() and cdr.evolution_candidate() == "drummer", "dev: drummer slot reopens when party share drops below cap")
	cdr.free()
	for cp: Variant in cparty: (cp as Node).free()
	cstub.free()
	# Support-перекос как в ручном прогоне: при полных слотах барабанщиков пеон не застревает.
	var fstub = StubWorld.new()
	for fi in range(11):
		var fg = G.new()
		fg.alive = true
		fg.goblin_type = G.GoblinType.DRUMMER if fi < 3 else G.GoblinType.PEON
		fstub.goblins_list.append(fg)
	var fx = G.new()
	fx.alive = true
	fx.goblin_type = G.GoblinType.PEON
	fx._apply_type_base_stats()
	fx.personality = "normal"
	fx.level = 7
	fx.str_growth = 1
	fx.agi_growth = 1
	fx.aptitude = {"melee": 40.0, "ranged": 6.0, "carry": 34.0, "gather": 56.0, "support": 180.0}
	fx.world = fstub
	_assert(not fx._drummer_cap_available(), "dev: support-heavy peon sees drummer cap full")
	_assert(fx.evolution_candidate() != "" and fx.evolution_candidate() != "drummer",
		"dev: support-heavy peon evolves via fallback instead of staying peon")
	var fparty: Array = fstub.goblins_list
	fx.free()
	for fp: Variant in fparty:
		if is_instance_valid(fp):
			(fp as Node).free()
	fstub.free()
	# 7) Ветки 4 уровня: выбор по второй склонности/характеру, а не по тому же стату, что дал рост.
	var v = G.new()
	v.alive = true
	v.goblin_type = v.GoblinType.WARRIOR
	v._apply_type_base_stats()
	v.personality = "normal"
	v.aptitude["melee"] = 10.0
	v._recalc_stats()
	v.level = 3
	var hp_before: int = v.max_hp
	v.gain_exp(v.exp_to_next)
	_assert(v.level == 4 and v.specialization == "veteran", "dev: pure normal warrior specializes into veteran at lv4")
	_assert(v.specialization_name_ru() == "Ветеран" and v.max_hp > hp_before, "dev: veteran grants +20% HP")
	_assert(v._calc_outgoing_damage(null, 100) == 115, "dev: veteran grants +15% damage")
	v.free()
	var b = G.new()
	b.alive = true
	b.goblin_type = b.GoblinType.WARRIOR
	b._apply_type_base_stats()
	b.personality = "brave"
	b.aptitude["melee"] = 10.0
	b._recalc_stats()
	b.level = 3
	b.gain_exp(b.exp_to_next)
	_assert(b.specialization == "berserker", "dev: pure brave warrior specializes into berserker at lv4")
	b.hp = int(b.max_hp * 0.3)
	_assert(b._calc_outgoing_damage(null, 100) == 120, "dev: berserker grants low-HP damage bonus")
	b.free()
	var sn = G.new()
	sn.alive = true
	sn.goblin_type = sn.GoblinType.ARCHER
	sn._apply_type_base_stats()
	sn.aptitude["ranged"] = 10.0
	sn._recalc_stats()
	sn.specialization = sn._pick_specialization()
	sn._recalc_stats()
	_assert(sn.specialization == "sniper" and absf(sn.attack_range - 187.5) < 0.01, "dev: pure archer -> sniper with +25% range")
	sn.free()
	# 8) Снимок сохраняет склонности, прирост и ветку.
	var snap: Dictionary = w.make_snapshot()
	_assert(snap.has("aptitude") and snap.has("str_growth") and snap.has("specialization"), "dev: snapshot includes development fields")
	var w2 = G.new()
	w2.goblin_type = w.GoblinType.PEON
	w2._apply_type_base_stats()
	w2._recalc_stats()
	w2.apply_snapshot(snap)
	_assert(w2.str_growth == 2 and w2.agi_growth == 0 and absf(float(w2.aptitude.get("melee", 0.0)) - 10.0) < 0.01, "dev: snapshot restores aptitude and growth")
	w2.free()
	w.free()
	stub.free()
	sk.free()


func _test_balance_p0_p1_round() -> void:
	var G = load("res://scripts/goblin.gd")
	var stub = StubWorld.new()
	var sk = StubKing.new()
	# P0: переноска даёт 0.25 склонности/с и 0.20 опыта/с (было 0.60 и 0.45).
	var c = G.new()
	c.alive = true
	c.goblin_type = G.GoblinType.PEON
	c._apply_type_base_stats()
	c._recalc_stats()
	c.world = stub
	c.king = sk
	c.state = c.State.CARRYING
	c.carry_motivation = 100.0
	c.exp_to_next = 1000
	c.aptitude["carry"] = 0.0
	c._carry_exp_acc = 0.0
	c._update_carry_motivation(10.0)
	_assert(absf(float(c.aptitude["carry"]) - 2.5) < 0.01, "P0: carry aptitude is 0.25/s (was 0.60/s)")
	_assert(c.exp_points == 2, "P0: carry exp is 0.20/s (2 exp over 10 s, was 4.5)")
	c.free()
	# P2: стартовые пеоны выходят с 4 камнями; сопровождение короля даёт поддержку и опыт.
	_assert(G.PEON_START_STONES == 4, "P2: starting peons have 4 stones")
	_assert(G.CARRY_ATTACH_APTITUDE < 1.0, "P0: carry attach bonus reduced")
	_assert(G.GATHER_GOLD_APTITUDE >= 3.0 and G.GATHER_STONE_APTITUDE > 1.5, "P1: gather aptitude channels boosted")
	var eg = G.new()
	eg.alive = true
	eg.goblin_type = G.GoblinType.PEON
	eg._apply_type_base_stats()
	eg._recalc_stats()
	eg.state = eg.State.GUARDING
	eg.king = sk
	eg.personality = "greedy"
	eg.aptitude["support"] = 0.0
	eg._escort_exp_acc = 0.0
	eg.exp_to_next = 1000
	sk.global_position = Vector2.ZERO
	eg._update_escort(2.0)
	var greedy_2s: float = float(eg.aptitude["support"])
	eg._update_escort(4.0)
	_assert(absf(float(eg.aptitude["support"]) - 6.0 * G.ESCORT_SUPPORT_PER_SEC) < 0.01 and absf(G.ESCORT_SUPPORT_PER_SEC - 0.22) < 0.001, "P2: escorting the king trains support aptitude (0.22/s base)")
	var eg2 = G.new()
	eg2.alive = true
	eg2.goblin_type = G.GoblinType.PEON
	eg2._apply_type_base_stats()
	eg2.personality = "coward"
	eg2.king = sk
	eg2.state = eg2.State.GUARDING
	eg2.aptitude["support"] = 0.0
	eg2._update_escort(2.0)
	_assert(float(eg2.aptitude["support"]) > greedy_2s, "P2: coward learns support from escort faster than greedy baseline")
	eg2.free()
	_assert(eg.exp_points == 1, "P2: escorting the king gives carry-style exp (0.20/s)")
	eg.free()
	# P0: ближний бой — 1.0 за удар и +1.0 за добивание.
	var atk = G.new()
	atk.alive = true
	atk.goblin_type = G.GoblinType.PEON
	atk._apply_type_base_stats()
	atk._recalc_stats()
	atk.stones = 0
	atk.attack_range = 20.0
	atk.attack_damage = 10
	atk.aptitude["melee"] = 0.0
	atk.exp_to_next = 1000
	var dummy = DummyTarget.new()
	atk._attack_target = dummy
	atk._attack_cd = 0.0
	atk._do_attack(0.1)
	_assert(absf(float(atk.aptitude["melee"]) - 1.0) < 0.001, "P0: melee hit gives +1.0 aptitude")
	atk._attack_cd = 0.0
	atk._do_attack(0.1)
	_assert(absf(float(atk.aptitude["melee"]) - 2.0) < 0.001, "P0: second melee hit gives +1.0 aptitude")
	atk._attack_cd = 0.0
	atk._do_attack(0.1)
	_assert(dummy.alive == false and absf(float(atk.aptitude["melee"]) - 4.0) < 0.001, "P0: killing blow gives +1.0 hit and +1.0 kill bonus")
	atk.free()
	dummy.free()
	# Бросок камня — мягкий прирост ranged (меньше лука): 0.35 за бросок + 0.35 за добивание = 0.70.
	var thr = G.new()
	thr.alive = true
	thr.goblin_type = G.GoblinType.PEON
	thr._apply_type_base_stats()
	thr._recalc_stats()
	thr.stones = 1
	thr.attack_range = 20.0
	thr.attack_damage = 10
	thr.throw_range = 150.0
	thr.aptitude["ranged"] = 0.0
	thr.exp_to_next = 1000
	var tdummy = DummyTarget.new()
	tdummy.hp = 5
	tdummy.max_hp = 5
	tdummy.global_position = Vector2(60, 0)
	thr._attack_target = tdummy
	thr._attack_cd = 0.0
	thr._do_attack(0.1)
	_assert(absf(float(thr.aptitude["ranged"]) - (G.THROW_APTITUDE + G.THROW_KILL_APTITUDE)) < 0.001 and absf(G.THROW_APTITUDE - 0.60) < 0.001 and absf(G.THROW_KILL_APTITUDE - 0.60) < 0.001, "P2: thrown stone kill gives ranged aptitude 0.60 + 0.60 (not full bow 1.0 + 1.0)")
	thr.free()
	tdummy.free()
	# P1: ветки специализации выбираются по второй склонности/характеру, а не по основному стату.
	var w = G.new()
	w.goblin_type = G.GoblinType.WARRIOR
	w._apply_type_base_stats()
	w.personality = "normal"
	w.aptitude["melee"] = 10.0
	w.aptitude["ranged"] = 4.0
	_assert(w.secondary_aptitude_kind() == "ranged", "P1: secondary aptitude picks strongest non-profile kind")
	_assert(w._pick_specialization() == "berserker", "P1: warrior with ranged secondary -> berserker")
	w.aptitude["ranged"] = 2.0
	_assert(w.secondary_aptitude_kind() == "" and w._pick_specialization() == "veteran", "P1: weak secondary ignored; pure normal warrior -> veteran")
	w.aptitude.erase("ranged")
	w.aptitude["support"] = 4.0
	_assert(w._pick_specialization() == "veteran", "P1: warrior with support secondary -> veteran")
	w.aptitude.erase("support")
	w.personality = "brave"
	_assert(w._pick_specialization() == "berserker", "P1: pure brave warrior -> berserker")
	w.free()
	var ar = G.new()
	ar.goblin_type = G.GoblinType.ARCHER
	ar._apply_type_base_stats()
	ar.aptitude["ranged"] = 10.0
	_assert(ar._pick_specialization() == "sniper", "P1: pure archer -> sniper")
	ar.aptitude["gather"] = 4.0
	_assert(ar._pick_specialization() == "hunter", "P1: archer with gather secondary -> hunter")
	ar.aptitude.erase("gather")
	ar.aptitude["melee"] = 4.0
	_assert(ar._pick_specialization() == "hunter", "P1: archer with melee secondary -> hunter")
	ar.free()
	var ca = G.new()
	ca.goblin_type = G.GoblinType.CARRIER
	ca._apply_type_base_stats()
	ca.personality = "normal"
	ca.aptitude["carry"] = 10.0
	_assert(ca._pick_specialization() == "porter", "P1: pure normal carrier -> porter")
	ca.personality = "brave"
	_assert(ca._pick_specialization() == "foreman", "P1: pure brave carrier -> foreman")
	ca.personality = "normal"
	ca.aptitude["melee"] = 4.0
	_assert(ca._pick_specialization() == "foreman", "P1: carrier with combat secondary -> foreman")
	ca.aptitude.erase("melee")
	ca.aptitude["gather"] = 4.0
	_assert(ca._pick_specialization() == "porter", "P1: carrier with gather secondary -> porter")
	ca.free()
	var ga = G.new()
	ga.goblin_type = G.GoblinType.GATHERER
	ga._apply_type_base_stats()
	ga.personality = "normal"
	ga.aptitude["gather"] = 10.0
	_assert(ga._pick_specialization() == "pathfinder", "P1: pure gatherer -> pathfinder")
	ga.aptitude["ranged"] = 4.0
	_assert(ga._pick_specialization() == "treasure_hunter", "P1: gatherer with combat secondary -> treasure hunter")
	ga.aptitude.erase("ranged")
	ga.aptitude["carry"] = 4.0
	_assert(ga._pick_specialization() == "pathfinder", "P1: gatherer with carry secondary -> pathfinder")
	ga.free()
	var dr = G.new()
	dr.goblin_type = G.GoblinType.DRUMMER
	dr._apply_type_base_stats()
	dr.personality = "brave"
	dr.aptitude["support"] = 10.0
	_assert(dr._pick_specialization() == "shaman", "P1: support-dominant drummer -> shaman")
	dr.aptitude["melee"] = 4.0
	_assert(dr._pick_specialization() == "chieftain", "P1: drummer with combat secondary -> chieftain")
	dr.aptitude.erase("melee")
	dr.aptitude["gather"] = 4.0
	_assert(dr._pick_specialization() == "shaman", "P1: drummer with gather secondary -> shaman")
	dr.free()
	# P1: накопленная поддержка барабанщика усиливает его ауру (до +30%) и видна в инспекторе.
	var da = G.new()
	da.goblin_type = G.GoblinType.DRUMMER
	da._apply_type_base_stats()
	da._recalc_stats()
	da.aptitude["support"] = 100.0
	_assert(absf(da.drummer_support_aura_bonus() - 0.10) < 0.001, "P1: 100 support points give +10% drummer aura")
	_assert(da.development_summary_ru().contains("Аура поддержки"), "P1: inspector shows drummer support aura bonus")
	da.aptitude["support"] = 1000.0
	_assert(absf(da.drummer_support_aura_bonus() - 0.30) < 0.001, "P1: support aura bonus caps at +30%")
	da.aptitude["support"] = 100.0
	var ally = G.new()
	ally.goblin_type = G.GoblinType.PEON
	ally._apply_type_base_stats()
	ally._recalc_stats()
	ally.carry_motivation = 0.0
	ally.global_position = Vector2(50, 0)
	da.global_position = Vector2.ZERO
	da._assigned_warrior = null
	stub.goblins_list = [ally]
	da.world = stub
	da._apply_drummer_aura(1.0)
	_assert(ally.carry_motivation > 7.5 and ally.carry_motivation < 8.0, "P1: drummer aura applies support bonus to allies")
	ally.free()
	da.free()
	stub.free()
	sk.free()


func _make_test_village(V: Variant, stub: Variant, id: int, peasants: int = 3, rich: bool = false) -> Node:
	var v = V.new()
	v.village_id = id
	v.village_type = "old_road" if rich else "meadow"
	v.is_rich = rich
	v.display_name_ru = "Тестовая деревня %d" % id
	v.world = stub
	v.global_position = Vector2(1000.0 * float(id), 1000.0)
	v.barn_offset = Vector2(0, 0)
	var n_houses: int = 6 if rich else 4
	var h_offsets: Array[Vector2] = []
	for i in range(n_houses):
		var col: int = i % 2
		var row: int = i / 2
		h_offsets.append(Vector2(-96.0 + 192.0 * float(col), -96.0 + 72.0 * float(row)))
	v.house_offsets = h_offsets
	var n_gardens: int = 4 if rich else 2
	var g_offsets: Array[Vector2] = []
	for i in range(n_gardens):
		g_offsets.append(Vector2(-150.0 + 96.0 * float(i % 3), 96.0 + 64.0 * float(i / 3)))
	v.garden_offsets = g_offsets
	v.garden_ready.clear()
	v.garden_timers.clear()
	for _i in range(n_gardens):
		v.garden_ready.append(true)
		v.garden_timers.append(0.0)
	v.well_offset = Vector2(28, 28)
	v.campfire_offset = Vector2(-28, 28)
	v.muster_offset = Vector2(-28, 28)
	v.barn_portions_total = 3
	v.barn_loot_left = 3
	stub.villages_list.append(v)
	v.setup_villagers(peasants, true)
	return v

func _test_hostile_villages_p0() -> void:
	var V = load("res://scripts/village.gd")
	var G = load("res://scripts/goblin.gd")
	# 1) Добыча, злость, разграбление, пауза и восстановление.
	var stub = StubWorld.new()
	var v = _make_test_village(V, stub, 1, 3, false)
	_assert(v.villagers.size() == 4, "village P0: 3 peasants + elder spawned")
	_assert(v.has_loot() and v.barn_loot_left == 3 and v.garden_ready.size() == 2, "village P0: has barn portions and ripe gardens")
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = stub
	g.personal_gold = 0
	g.carry_motivation = 0.0
	g.goblin_name = "Тест"
	var res = v.apply_loot("barn", 0, g)
	_assert(int(res.get("treasury", 0)) == 4 and int(res.get("personal", 0)) == 4, "village P1: barn portion splits loot 50/50 (king/goblin)")
	_assert(stub.gold == 4 and g.personal_gold == 4, "village P1: treasury gets half, looter gets the rest")
	_assert(stub.human_anger == 8 and v.barn_loot_left == 2, "village P0: barn portion gives +8 anger")
	_assert(int(stub.stats.get("village_building_looted", 0)) == 1, "village P0: loot counter increments")
	var gres = v.apply_loot("garden", 1, g)
	_assert(int(gres.get("treasury", 0)) == 2 and int(gres.get("personal", 0)) == 1 and v.garden_ready[1] == false and stub.human_anger == 11, "village P1: garden loot splits 2 king / 1 looter and +3 anger")
	_assert(v.apply_loot("garden", 1, g).is_empty(), "village P0: looted garden cannot be looted again")
	v.apply_loot("barn", 0, g)
	v.apply_loot("barn", 0, g)
	_assert(v.barn_loot_left == 0 and v.state == V.VillageState.LOOTED, "village P0: empty barn -> LOOTED")
	_assert(int(stub.stats.get("village_looted", 0)) == 1 and not v.has_loot(), "village P0: looted village has no loot and event")
	_assert(stub.human_anger == 27, "village P0: full barn (24) + garden (3) = 27 anger")
	# Восстановление стоит, пока гоблин рядом (≤200 px).
	g.global_position = v.global_position + Vector2(50, 0)
	stub.goblins_list = [g]
	for _i in range(60):
		v.tick(1.0)
	_assert(v.state == V.VillageState.LOOTED and v.recovery_timer >= 240.0, "village P0: recovery pauses while goblins nearby")
	stub.goblins_list.clear()
	for _i in range(250):
		v.tick(1.0)
	_assert(v.state == V.VillageState.WORKING and v.barn_loot_left == 3 and v.has_loot(), "village P0: village recovers after timer")
	_assert(int(stub.stats.get("village_recovered", 0)) == 1, "village P0: recovery counter increments")
	g.free()
	v.free()
	stub.free()
	# 2) Тревога -> сбор ополчения -> бой.
	var stub2 = StubWorld.new()
	var v2 = _make_test_village(V, stub2, 2, 3, false)
	var threat = G.new()
	threat.alive = true
	threat.goblin_type = G.GoblinType.PEON
	threat._apply_type_base_stats()
	threat._recalc_stats()
	threat.global_position = v2.global_position + Vector2(100, 0)
	threat.max_hp = 1000
	threat.hp = 1000
	threat.world = stub2
	stub2.goblins_list = [threat]
	v2.tick(0.2)
	_assert(v2.state == V.VillageState.ALERT, "village P0: goblin in radius triggers ALERT")
	for _i in range(30):
		v2.tick(0.2)
	_assert(v2.state == V.VillageState.MUSTER or v2.state == V.VillageState.FIGHTING, "village P0: persistent threat triggers mob muster")
	_assert(int(stub2.stats.get("village_mob_formed", 0)) == 1, "village P0: mob formed counter")
	for _i in range(25):
		v2.tick(0.2)
	_assert(v2.state == V.VillageState.FIGHTING, "village P0: muster completes into FIGHTING")
	_assert(int(stub2.stats.get("village_battle_started", 0)) == 1, "village P0: battle started counter")
	var hp_before: int = threat.hp
	for _i in range(80):
		v2.tick(0.2)
	_assert(threat.hp < hp_before, "village P0: mob damages goblin in fight")
	threat.free()
	v2.free()
	stub2.free()
	# 3) Гибель старосты -> злость +15, ополчение бежит.
	var stub3 = StubWorld.new()
	var v3 = _make_test_village(V, stub3, 3, 2, true)
	v3._begin_muster()
	var elder: Variant = null
	for vill: Variant in v3.villagers:
		if str(vill.role) == "elder":
			elder = vill
	_assert(elder != null, "village P0: elder exists")
	if elder != null:
		elder.take_damage(999, null)
	_assert(int(stub3.stats.get("villager_killed", 0)) == 1 and stub3.human_anger == 15, "village P0: elder death gives +15 anger")
	_assert(v3.state == V.VillageState.ROUT, "village P0: elder death routs militia")
	v3.free()
	stub3.free()
	# 4) Богатая деревня: больше домов/грядок, добыча и злость ×1.5.
	var stub4 = StubWorld.new()
	var vr = _make_test_village(V, stub4, 4, 2, true)
	_assert(vr.is_rich and vr.house_offsets.size() == 6 and vr.garden_offsets.size() == 4, "village P0: rich layout has 6 houses and 4 gardens")
	var g4 = G.new()
	g4.world = stub4
	g4.personal_gold = 0
	var rr = vr.apply_loot("barn", 0, g4)
	_assert(int(rr.get("treasury", 0)) == 6 and int(rr.get("personal", 0)) == 6 and g4.personal_gold == 6, "village P1: rich barn splits 6 king / 6 looter")
	_assert(stub4.human_anger == 12, "village P0: rich barn portion gives 8*1.5=12 anger")
	g4.free()
	vr.free()
	stub4.free()


func _test_punitive_squad_p1() -> void:
	var HS = load("res://scripts/human_squad.gd")
	var G = load("res://scripts/goblin.gd")
	var stub = StubWorld.new()
	var smap = StubSquadMap.new()
	var sk = StubKing.new()
	var squad = HS.new()
	squad.auto_process = false
	sk.global_position = Vector2(2200, 1000)
	sk.hp = 100000
	squad.setup(stub, smap, sk, 1, [Vector2(2200, 1000)], Vector2(2000, 1000))
	_assert(squad.units.size() == 7, "P1 squad: first wave has 7 units")
	var counts: Dictionary = {"captain": 0, "spearman": 0, "crossbowman": 0, "standard": 0}
	for u: Variant in squad.units:
		counts[str(u.role_key)] = int(counts.get(str(u.role_key), 0)) + 1
	_assert(int(counts["captain"]) == 1 and int(counts["spearman"]) == 3 and int(counts["crossbowman"]) == 2 and int(counts["standard"]) == 1, "P1 squad: first wave is 1 captain / 3 spearmen / 2 crossbowmen / 1 standard")
	_assert(int(squad.units[0].level) == 2, "P1 squad: first wave soldiers are level 2")
	for _i in range(70):
		squad.tick(0.1)
	_assert(int(stub.stats.get("punitive_squad_arrived", 0)) == 1, "P1 squad: arrival at search goal is counted")
	sk.hp = 100
	squad.tick(0.1)
	_assert(int(squad.state) == 0 and squad.combat_target == sk, "P1 squad: after search goals keeps chasing/fighting king, not camping")
	# Король рядом без гоблинов — каратели переключаются на него.
	sk.hp = 100
	squad.tick(0.1)
	_assert(squad.combat_target == sk, "P1 squad: without goblins soldiers target the king")
	sk.hp = 100
	for _i in range(15):
		squad.tick(0.1)
	_assert(sk.hp < 100, "P1 squad: nearby king takes damage from soldiers")
	sk.hp = 100
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = stub
	g.goblin_name = "Цель"
	g.global_position = squad.global_position + Vector2(60, 0)
	g.max_hp = 500
	g.hp = 500
	stub.goblins_list = [g]
	for _i in range(25):
		squad.tick(0.1)
	_assert(g.hp < 500, "P1 squad: soldiers engage and damage a nearby goblin")
	squad.captain.take_damage(99999, g)
	_assert(squad.ended_notified == true and stub.punitive_ended.has("defeated"), "P1 squad: captain death ends squad as defeated")
	_assert(int(stub.stats.get("punitive_units_killed", 0)) >= 1, "P1 squad: unit kill counter increments")
	_assert(int(squad.state) == 2, "P1 squad: survivors switch to withdrawal")
	squad.tick(0.1)
	_assert(int(squad.state) == 3, "P1 squad: withdrawal completes to FINISHED")
	g.free()
	stub.free()
	smap.free()
	# Вторая волна: усиление состава и уровня.
	var stub2 = StubWorld.new()
	var smap2 = StubSquadMap.new()
	var sq2 = HS.new()
	sq2.auto_process = false
	sk.global_position = Vector2(2200, 1000)
	sq2.setup(stub2, smap2, sk, 2, [Vector2(2200, 1000)], Vector2(2000, 1000))
	_assert(sq2.units.size() == 8, "P1 squad: second wave has 8 units")
	var sp2: int = 0
	for u2: Variant in sq2.units:
		if str(u2.role_key) == "spearman":
			sp2 += 1
	_assert(sp2 == 4, "P1 squad: second wave has 4 spearmen")
	_assert(int(sq2.units[0].level) == 3, "P1 squad: second wave soldiers are level 3")
	sq2.free()
	stub2.free()
	smap2.free()
	# Отряд ищет короля/гоблинов, пока не найдёт: после цели не уходит в лагерь.
	var stub3 = StubWorld.new()
	var smap3 = StubSquadMap.new()
	var sk3 = StubKing.new()
	sk3.global_position = Vector2(2450, 1000)
	sk3.hp = 100000
	var sq3 = HS.new()
	sq3.auto_process = false
	sq3.setup(stub3, smap3, sk3, 1, [Vector2(2050, 1000)], Vector2(2000, 1000))
	for _i in range(120):
		sq3.tick(0.1)
	_assert(not stub3.punitive_ended.has("withdrew") and int(sq3.state) == 0, "P1 squad: keeps searching/chasing instead of withdrawing on timeout")
	_assert(sq3.global_position.distance_to(Vector2(2450, 1000)) < 80.0, "P1 squad: reaches current king position while searching")
	stub3.free()
	smap3.free()
	sk3.free()
	sk.free()


func _test_nav_lifecycle_review_fixes() -> void:
	var V = load("res://scripts/village.gd")
	var G = load("res://scripts/goblin.gd")
	var HS = load("res://scripts/human_squad.gd")
	var M = load("res://scripts/map_generator.gd")
	var MainScript = load("res://scripts/main.gd")
	var KS = load("res://scripts/king_stretcher.gd")

	# --- №4: недоступная деревня не грабится на расстоянии ---
	var stub4 = StubWorld.new()
	var v4 = _make_test_village(V, stub4, 11, 2, false)
	var g4 = G.new()
	g4.alive = true
	g4.goblin_type = G.GoblinType.PEON
	g4._apply_type_base_stats()
	g4._recalc_stats()
	g4.world = stub4
	g4.goblin_name = "Рейдер"
	g4.global_position = Vector2.ZERO
	var raid_target: Dictionary = v4.lootable_targets()[0]
	g4._start_loot(v4, raid_target)
	_assert(int(g4.state) == int(G.State.WANDER), "raid #4: unreachable path aborts raid to WANDER")
	_assert(g4._raid_village == null and g4._loot_target.is_empty(), "raid #4: unreachable raid leaves no active loot target")
	_assert(g4._raid_cooldown >= g4.LOOT_ABORT_COOLDOWN - 0.01, "raid #4: unreachable raid sets cooldown")
	_assert(int(stub4.stats.get("village_raid_started", 0)) == 0 and v4.barn_loot_left == 3, "raid #4: unreachable raid gives no loot")
	g4._raid_cooldown = 0.0
	g4._raid_village = v4
	g4._loot_target = raid_target.duplicate()
	_assert(g4._can_complete_raid_target() == false, "raid #4: distant loot target rejected by proximity check")
	g4.global_position = (raid_target.get("pos", v4.global_position) as Vector2) + Vector2(20, 0)
	_assert(g4._can_complete_raid_target() == true, "raid #4: nearby loot target accepted")
	g4.global_position = Vector2.ZERO
	g4.state = G.State.MOVE_TO_TARGET
	g4.set_meta("want_loot", true)
	g4._on_arrived()
	_assert(int(g4.state) == int(G.State.WANDER) and g4._loot_target.is_empty(), "raid #4: arrival far from building aborts instead of looting")
	_assert(int(stub4.stats.get("village_raid_started", 0)) == 0 and v4.barn_loot_left == 3, "raid #4: no loot started from afar")
	g4.free()
	v4.free()
	stub4.free()

	# --- №5: выбор входа карателей связан с основной частью карты ---
	var nav_map = M.new()
	nav_map.map_width = 36
	nav_map.map_height = 12
	nav_map.tile_size = 32
	nav_map.grid = []
	for y in range(nav_map.map_height):
		var row: Array = []
		for x in range(nav_map.map_width):
			row.append(1 if x == 20 else 0)
		nav_map.grid.append(row)
	nav_map.start_cell = Vector2i(2, 6)
	nav_map.finish_cell = Vector2i(33, 6)
	nav_map._build_astar()
	var m5 = MainScript.new()
	m5.map = nav_map
	m5.tile_size = 32
	var ks5 = KS.new()
	m5.king = ks5
	ks5.global_position = Vector2(5 * 32 + 16, 6 * 32 + 16)
	var entry: Dictionary = m5._pick_punitive_entry(Vector2(30 * 32 + 16, 6 * 32 + 16))
	_assert(not entry.is_empty(), "punitive #5: entry point selected")
	var entry_pos: Vector2 = entry.get("pos", Vector2.ZERO)
	_assert(nav_map.world_to_grid(entry_pos).x < 20, "punitive #5: entry stays in king-connected component")
	_assert(not nav_map.get_path_world(entry_pos, ks5.global_position).is_empty(), "punitive #5: chosen entry has path to king")
	# Путь к цели пуст — это недоступность, а не прибытие.
	var stub5 = StubWorld.new()
	var np_map = StubNoPathSquadMap.new()
	var sk5 = StubKing.new()
	sk5.global_position = Vector2(2200, 1000)
	var sq5 = HS.new()
	sq5.auto_process = false
	sq5.setup(stub5, np_map, sk5, 1, [Vector2(2500, 1000)], Vector2(1000, 1000))
	for _i in range(12):
		sq5.tick(0.1)
	_assert(int(stub5.stats.get("punitive_squad_arrived", 0)) == 0, "punitive #5: empty path is not counted as arrival")
	_assert(int(stub5.stats.get("punitive_stuck_detected", 0)) >= 1, "punitive #5: unreachable goal raises stuck signal")
	_assert(sq5.global_position.distance_to(Vector2(2500, 1000)) > 100.0, "punitive #5: squad does not teleport/arrive at unreachable goal")
	_assert(int(sq5.state) == 0, "punitive #5: while king alive unreachable goals keep squad searching, not camping")
	# Отход по недостижимому маршруту не зависает.
	var stub5b = StubWorld.new()
	var sq5b = HS.new()
	sq5b.auto_process = false
	sq5b.setup(stub5b, np_map, sk5, 1, [Vector2(2500, 1000)], Vector2(1000, 1000))
	sq5b.state = 2
	sq5b.withdraw_timeout = 100.0
	sq5b._set_goal(Vector2(2500, 1000))
	for _i in range(12):
		sq5b.tick(0.1)
	_assert(int(sq5b.state) == 3, "punitive #5: unreachable withdrawal finishes instead of hanging")
	sq5b.free()
	sq5.free()
	np_map.free()
	stub5.free()
	stub5b.free()
	sk5.free()

	# --- №6: после завершения партии каратели не воюют ---
	var stub6 = StubWorld.new()
	var smap6 = StubSquadMap.new()
	var sk6 = StubKing.new()
	sk6.global_position = Vector2(1040, 1000)
	var sq6 = HS.new()
	sq6.auto_process = false
	sq6.setup(stub6, smap6, sk6, 1, [Vector2(3000, 1000)], Vector2(1000, 1000))
	var gt6 = DummyTarget.new()
	gt6.global_position = Vector2(1080, 1000)
	stub6.goblins_list = [gt6]
	for _i in range(5):
		sq6.tick(0.1)
	_assert(sq6.combat_target == gt6 or sq6.combat_target == sk6, "punitive #6: squad acquires combat target while game is active")
	_assert(gt6.hp < 25 or sk6.hp < 100, "punitive #6: squad deals damage while game is active")
	stub6.sim_active = false
	var sk_hp6: int = sk6.hp
	var gob_hp6: int = gt6.hp
	var sq_pos6: Vector2 = sq6.global_position
	var sq_state6: int = int(sq6.state)
	for _i in range(20):
		sq6.tick(0.1)
	_assert(sk6.hp == sk_hp6 and gt6.hp == gob_hp6, "punitive #6: no damage after game ends")
	_assert(sq6.global_position == sq_pos6 and int(sq6.state) == sq_state6, "punitive #6: squad does not move or change state after game ends")
	var m6 = MainScript.new()
	_assert(m6.is_sim_active() == true, "lifecycle #6: active in PLAYING")
	m6.phase = MainScript.GamePhase.WON
	_assert(m6.is_sim_active() == false, "lifecycle #6: inactive in WON")
	m6.phase = MainScript.GamePhase.LOST
	_assert(m6.is_sim_active() == false, "lifecycle #6: inactive in LOST")
	m6.free()
	gt6.free()
	sq6.free()
	sk6.free()
	smap6.free()
	stub6.free()

	# --- №8: снятый лидер не возвращается; две смены карты ---
	var m8 = MainScript.new()
	m8.map = nav_map
	m8.tile_size = 32
	var l1 = G.new(); l1.alive = true; l1.goblin_type = G.GoblinType.WARRIOR; l1._apply_type_base_stats(); l1._recalc_stats(); l1.goblin_name = "Лидер-1"
	var l2 = G.new(); l2.alive = true; l2.goblin_type = G.GoblinType.ARCHER; l2._apply_type_base_stats(); l2._recalc_stats(); l2.goblin_name = "Лидер-2"
	m8.goblins = [l1, l2]
	m8.selected_goblin = l1; m8._toggle_selected_leader()
	m8.selected_goblin = l2; m8._toggle_selected_leader()
	m8._capture_campaign_leaders()
	_assert(m8.campaign_leaders.size() == 2, "leaders #8: both leaders captured for next map")
	# Смена карты 1→2: переносим одного, затем снимаем лидерство.
	m8.selected_goblin = l1; m8._toggle_selected_leader()
	m8._capture_campaign_leaders()
	_assert(m8.campaign_leaders.size() == 1 and str(m8.campaign_leaders[0].get("name", "")) == "Лидер-2", "leaders #8: removed leader dropped from campaign list")
	m8.goblins = []
	m8._spawn_campaign_leaders(Vector2.ZERO)
	_assert(m8.get_goblins().size() == 1 and str(m8.get_goblins()[0].goblin_name) == "Лидер-2", "leaders #8: only remaining leader spawns on next map")
	# Смена карты 2→3: снимаем последнего лидера — следующий уровень пуст.
	var carried2: Variant = m8.get_goblins()[0]
	m8.selected_goblin = carried2
	m8._toggle_selected_leader()
	m8._capture_campaign_leaders()
	_assert(m8.campaign_leaders.is_empty(), "leaders #8: removing last leader clears campaign list")
	m8.goblins = []
	m8._spawn_campaign_leaders(Vector2.ZERO)
	_assert(m8.get_goblins().is_empty(), "leaders #8: removed last leader is not restored on next map")
	m8.free()

	# --- №9: оживление не превышает лимит лидеров ---
	var m9 = MainScript.new()
	var a9 = G.new(); a9.alive = true; a9.goblin_type = G.GoblinType.WARRIOR; a9._apply_type_base_stats(); a9._recalc_stats(); a9.goblin_name = "Живой лидер A"; a9.is_leader = true
	var b9 = G.new(); b9.alive = true; b9.goblin_type = G.GoblinType.ARCHER; b9._apply_type_base_stats(); b9._recalc_stats(); b9.goblin_name = "Живой лидер B"; b9.is_leader = true
	m9.goblins = [a9, b9]
	var f9 = G.new(); f9.alive = true; f9.goblin_type = G.GoblinType.DRUMMER; f9._apply_type_base_stats(); f9._recalc_stats(); f9.goblin_name = "Павший лидер"; f9.is_leader = true
	var fsnap: Dictionary = f9.make_snapshot()
	f9.free()
	var fallen9: Array[Dictionary] = [fsnap]
	m9.fallen_goblins = fallen9
	m9.gold = 500
	_assert(m9.revive_goblin(0) == true, "leaders #9: fallen leader can be queued even when leader cap is full")
	m9._tick_revive_queue(30.0)
	var revived9: Variant = null
	for gg: Variant in m9.get_goblins():
		if str(gg.goblin_name) == "Павший лидер":
			revived9 = gg
	_assert(revived9 != null and not bool(revived9.is_leader), "leaders #9: revived leader demoted when cap is full")
	_assert(m9._live_leaders_count() == 2, "leaders #9: live leader count never exceeds MAX_LEADERS")
	var demoted_ev: bool = false
	for ev: Variant in m9.world_event_log:
		var ev_d: Dictionary = ev
		if str(ev_d.get("event", "")) == "goblin_revived":
			var meta: Dictionary = ev_d.get("meta", {})
			if bool(meta.get("leader_demoted", false)):
				demoted_ev = true
	_assert(demoted_ev, "leaders #9: revive event reports leader demotion")
	# Если место свободно — статус лидера возвращается.
	var m9b = MainScript.new()
	var c9 = G.new(); c9.alive = true; c9.goblin_type = G.GoblinType.WARRIOR; c9._apply_type_base_stats(); c9._recalc_stats(); c9.goblin_name = "Один лидер"; c9.is_leader = true
	m9b.goblins = [c9]
	var fallen9b: Array[Dictionary] = [fsnap.duplicate(true)]
	m9b.fallen_goblins = fallen9b
	m9b.gold = 500
	_assert(m9b.revive_goblin(0) == true, "leaders #9: fallen leader queued with free slot")
	m9b._tick_revive_queue(30.0)
	var revived9b: Variant = null
	for gg: Variant in m9b.get_goblins():
		if str(gg.goblin_name) == "Павший лидер":
			revived9b = gg
	_assert(revived9b != null and bool(revived9b.is_leader), "leaders #9: leader status restored when slot is free")
	_assert(m9b._live_leaders_count() == 2, "leaders #9: restored leader keeps count at cap")
	for old_g: Variant in m9.goblins:
		if is_instance_valid(old_g):
			old_g.queue_free()
	for old_g: Variant in m9b.goblins:
		if is_instance_valid(old_g):
			old_g.queue_free()
	m9.free()
	m9b.free()

	# --- №10: отступающий отряд сохраняет ссылку и очищается миром ---
	var m10 = MainScript.new()
	var stub10 = StubWorld.new()
	var smap10 = StubSquadMap.new()
	var sk10 = StubKing.new()
	sk10.global_position = Vector2(1200, 1000)
	var sq10 = HS.new()
	sq10.auto_process = false
	sq10.setup(stub10, smap10, sk10, 1, [Vector2(1200, 1000)], Vector2(1000, 1000))
	sq10.state = 2 # WITHDRAWING
	m10._punitive_squad = sq10
	m10.notify_punitive_squad_ended(sq10, "withdrew")
	_assert(m10._punitive_squad == sq10, "punitive #10: reference retained until node actually finishes")
	_assert(int(m10.sim_stats.get("punitive_squad_withdrew", 0)) == 1, "punitive #10: withdrawal result recorded once")
	_assert(sq10.is_combat_active() == false, "punitive #10: withdrawing squad is not combat-active")
	_assert(m10.get_human_combatants().is_empty(), "punitive #10: withdrawing squad excluded from combatant targets")
	sq10.state = 0 # SEARCHING
	_assert(sq10.is_combat_active() == true and m10.get_human_combatants().size() == sq10.units.size(), "punitive #10: active squad listed as combatants")
	sq10.state = 2
	m10._clear_villages()
	_assert(m10._punitive_squad == null, "punitive #10: world cleanup releases withdrawing squad")
	_assert(int(sq10.state) == 3, "punitive #10: cleared squad finished and queued for deletion")
	m10.free()
	sk10.free()
	smap10.free()
	stub10.free()

	ks5.free()
	m5.free()
	nav_map.free()


func _test_architecture_modules() -> void:
	var G = load("res://scripts/goblin.gd")
	var MainScript = load("res://scripts/main.gd")
	var Economy = load("res://scripts/game_economy.gd")
	var Telemetry = load("res://scripts/telemetry_log.gd")
	var CampaignRules = load("res://scripts/campaign.gd")
	var Nav = load("res://scripts/navigation.gd")

	# --- GameEconomy: казна и запрет отрицательного баланса ---
	var eco = Economy.new(30)
	_assert(eco.gold == 30, "economy: initializes with start gold")
	_assert(eco.can_afford(30) == true and eco.can_afford(31) == false, "economy: affordability check")
	_assert(eco.spend(31) == false and eco.gold == 30, "economy: failed spend leaves balance untouched")
	_assert(eco.spend(12) == true and eco.gold == 18, "economy: successful spend deducts gold")
	_assert(eco.earn(7) == 7 and eco.gold == 25, "economy: earn adds gold")
	_assert(eco.earn(-5) == 0 and eco.gold == 25, "economy: negative earn ignored")
	_assert(eco.refund(5) == 5 and eco.gold == 30, "economy: refund returns paid gold")
	eco.reset(0)
	_assert(eco.gold == 0 and eco.spend(1) == false, "economy: reset to zero and blocks spending")
	var m_eco = MainScript.new()
	_assert(m_eco.gold == 30 and m_eco.economy.gold == 30, "economy: main gold delegates to GameEconomy")
	m_eco.gold = 45
	_assert(m_eco.economy.gold == 45, "economy: main gold setter updates GameEconomy")
	_assert(m_eco.economy.spend(10) == true and m_eco.gold == 35, "economy: main gold getter reads GameEconomy")
	m_eco.add_gold(4)
	_assert(m_eco.gold == 39, "economy: add_gold routes through GameEconomy")
	m_eco.gold = -10
	_assert(m_eco.gold == 0, "economy: main gold never negative")
	m_eco.free()

	# --- TelemetryLog: лимиты, обрезка и счётчики ---
	var tl = Telemetry.new(2, 2)
	tl.add_decision({"action": "a"}, 1.0)
	tl.add_decision({"action": "b"}, 2.0)
	_assert(tl.decisions_total == 2 and tl.decisions.size() == 2 and tl.decisions[0]["t"] == 1.0, "telemetry: stores decisions with time")
	_assert(tl.decisions_truncated() == false, "telemetry: not truncated within batch margin")
	for i in range(203):
		tl.add_decision({"action": "x%d" % i}, float(i))
	_assert(tl.decisions_total == 205 and tl.decisions_truncated() == true, "telemetry: trims decisions but counts total")
	_assert(tl.decisions.size() <= 2 + Telemetry.TRIM_MARGIN, "telemetry: decision buffer bounded by max + trim margin")
	var counts: Dictionary = tl.export_counts()
	_assert(int(counts.get("decisions_exported", -1)) == tl.decisions.size(), "telemetry: export counts match buffer size")
	tl.add_world_event("evt", {"k": 1}, 12.5)
	_assert(tl.events_total == 1 and str(tl.events[0]["event"]) == "evt" and float(tl.events[0]["t"]) == 12.5, "telemetry: stores world events with time")
	tl.reset()
	_assert(tl.decisions.is_empty() and tl.events.is_empty() and tl.decisions_total == 0 and tl.events_total == 0, "telemetry: reset clears logs and counters")
	var m_tel = MainScript.new()
	m_tel._world_time = 7.5
	m_tel.record_world_event("test_event", {"x": 1})
	m_tel.record_decision({"action": "wander", "reason": "idle"})
	_assert(m_tel.world_event_log.size() == 1 and float(m_tel.world_event_log[0]["t"]) == 7.5, "telemetry: main world_event_log delegates to TelemetryLog")
	_assert(m_tel.decision_log.size() == 1 and m_tel.total_decisions_recorded == 1, "telemetry: main decision_log and counters delegate")
	m_tel.telemetry_log.reset()
	_assert(m_tel.world_event_log.is_empty() and m_tel.total_world_events_recorded == 0, "telemetry: main reset clears delegated logs")
	m_tel.free()

	# --- Campaign: цена оживления, лидеры и лимит ---
	_assert(CampaignRules.revive_cost({"level": 1, "talents": []}, 8, 6, 8) == 8, "campaign: revive cost base")
	_assert(CampaignRules.revive_cost({"level": 3, "talents": ["a", "b"]}, 8, 6, 8) == 8 + 12 + 16, "campaign: revive cost grows with level and talents")
	_assert(CampaignRules.revive_cost({"level": 0, "talents": []}, 8, 6, 8) == 8, "campaign: revive cost clamps level to 1")
	var c1 = G.new(); c1.alive = true; c1.goblin_type = G.GoblinType.WARRIOR; c1._apply_type_base_stats(); c1._recalc_stats(); c1.goblin_name = "К1"; c1.is_leader = true
	var c2 = G.new(); c2.alive = true; c2.goblin_type = G.GoblinType.ARCHER; c2._apply_type_base_stats(); c2._recalc_stats(); c2.goblin_name = "К2"; c2.is_leader = true
	var c3 = G.new(); c3.alive = true; c3.goblin_type = G.GoblinType.PEON; c3._apply_type_base_stats(); c3._recalc_stats(); c3.goblin_name = "К3"
	var caps: Array[Dictionary] = CampaignRules.capture_leader_snapshots([c1, c2, c3], 2)
	_assert(caps.size() == 2 and str(caps[0].get("name", "")) == "К1" and str(caps[1].get("name", "")) == "К2", "campaign: captures only leaders")
	var cap1: Array[Dictionary] = CampaignRules.capture_leader_snapshots([c1, c2, c3], 1)
	_assert(cap1.size() == 1, "campaign: capture respects max leaders")
	var cap0: Array[Dictionary] = CampaignRules.capture_leader_snapshots([c3], 2)
	_assert(cap0.is_empty(), "campaign: capture returns empty when no leaders")
	_assert(CampaignRules.live_leaders_count([c1, c2, c3]) == 2, "campaign: live leaders count")
	_assert(CampaignRules.revive_leader_status({"is_leader": false}, 0, 2) == CampaignRules.LEADER_NONE, "campaign: non-leader revive status")
	_assert(CampaignRules.revive_leader_status({"is_leader": true}, 1, 2) == CampaignRules.LEADER_ACTIVE, "campaign: leader restored with free slot")
	_assert(CampaignRules.revive_leader_status({"is_leader": true}, 2, 2) == CampaignRules.LEADER_DEMOTED, "campaign: leader demoted at cap")
	c1.free(); c2.free(); c3.free()

	# --- Navigation: общий шаг по пути ---
	var path_n: PackedVector2Array = PackedVector2Array([Vector2(10, 0), Vector2(20, 0)])
	_assert(Nav.start_index(PackedVector2Array(), Vector2.ZERO, 4.0) == 0, "navigation: empty path start index")
	_assert(Nav.start_index(path_n, Vector2(9, 0), 4.0) == 1, "navigation: skips first point when already near")
	_assert(Nav.start_index(path_n, Vector2(0, 0), 4.0) == 0, "navigation: starts at first point when far")
	var path_back := PackedVector2Array([Vector2(8, 0), Vector2(24, 0)])
	_assert(Nav.start_index(path_back, Vector2(20, 0), 4.0) == 1, "navigation: skips point behind agent on route")
	_assert(Nav.start_index(path_back, Vector2(0, 0), 4.0) == 0, "navigation: keeps first point when it is ahead")
	var single5: Dictionary = Nav.step_along_path(path_n, 0, Vector2.ZERO, 5.0, false)
	_assert((single5.position as Vector2).is_equal_approx(Vector2(5, 0)) and int(single5.path_index) == 0, "navigation: partial single step moves along segment")
	var single15: Dictionary = Nav.step_along_path(path_n, 0, Vector2.ZERO, 15.0, false)
	_assert((single15.position as Vector2).is_equal_approx(Vector2(10, 0)) and int(single15.path_index) == 1, "navigation: single step stops at waypoint")
	var multi15: Dictionary = Nav.step_along_path(path_n, 0, Vector2.ZERO, 15.0, true)
	_assert((multi15.position as Vector2).is_equal_approx(Vector2(15, 0)) and int(multi15.path_index) == 1, "navigation: multi step spends remaining budget on next segment")
	var multi99: Dictionary = Nav.step_along_path(path_n, 0, Vector2.ZERO, 99.0, true)
	_assert((multi99.position as Vector2).is_equal_approx(Vector2(20, 0)) and int(multi99.path_index) == 2 and Nav.is_finished(path_n, int(multi99.path_index)), "navigation: multi step finishes path")
	_assert(Nav.arrived(path_n, 2, Vector2(20, 0), Vector2(20, 0), 6.0) == true, "navigation: arrived when path finished")
	_assert(Nav.arrived(path_n, 1, Vector2(19, 0), Vector2(20, 0), 6.0) == true, "navigation: arrived within distance")
	_assert(Nav.arrived(path_n, 1, Vector2(0, 0), Vector2(20, 0), 6.0) == false, "navigation: not arrived while far")
	var empty_step: Dictionary = Nav.step_along_path(PackedVector2Array(), 0, Vector2(3, 4), 10.0, true)
	_assert((empty_step.position as Vector2).is_equal_approx(Vector2(3, 4)) and int(empty_step.path_index) == 0, "navigation: empty path leaves position unchanged")

	# --- GameHud: вынос интерфейса из main.gd ---
	var m_hud = MainScript.new()
	m_hud._setup_hud()
	_assert(m_hud.hud != null and m_hud.info_label != null, "hud: GameHud builds info panel")
	_assert(m_hud.goblin_info_label != null and m_hud.status_label != null, "hud: GameHud builds inspector and status panels")
	_assert(m_hud.revive_panel != null and m_hud.upgrades_panel != null, "hud: GameHud builds revive and upgrades panels")
	_assert(m_hud.lair_mode_label != null and m_hud.lair_mode_label.text.begins_with("Логова"), "hud: GameHud builds lair controls")
	_assert(m_hud.hud._minimap != null and m_hud.hud._campaign_route != null, "hud B: minimap and campaign route controls built")
	_assert(m_hud.hud._gold_label != null and m_hud.hud._anger_bar != null and m_hud.hud._insp_hp_bar != null, "hud B: top bar, anger bar and inspector bars built")
	_assert(m_hud.hud._squad_count_labels.size() == 6 and m_hud.hud._action_cd_labels.size() == 7, "hud: six squad tiles and seven action buttons built")
	_assert(m_hud.hud._action_buttons.size() == 7 and m_hud.hud._action_icons.size() == 7, "hud: all seven actions have vector icons")
	var armed_food_type: int = int(m_hud.hud._action_defs()[0]["type"])
	m_hud.arm_action(armed_food_type)
	_assert(m_hud.armed_action_type == armed_food_type and m_hud.hud._armed_action_type == armed_food_type,
		"hud: action click arms placement mode")
	_assert(m_hud.hud._cursor_textures.has(armed_food_type), "hud: armed action builds icon cursor texture")
	m_hud.toggle_armed_action(armed_food_type)
	_assert(m_hud.armed_action_type == -1 and m_hud.hud._armed_action_type == -1,
		"hud: repeated action click disarms placement mode")
	_assert(m_hud.hud._minimap.mouse_filter == Control.MOUSE_FILTER_STOP, "hud: minimap accepts clicks")
	_assert(m_hud.hud._minimap.world_pos_at_mini(Vector2.ZERO) == Vector2.ZERO,
		"hud: minimap click maps to world origin")
	_assert(m_hud.hud._event_labels.size() >= 8, "hud: event feed has dense lines")
	_assert(m_hud.hud._ru_action("carry") == "Идёт к носилкам", "hud: Russian action labels")
	_assert(m_hud.hud._ru_reason("villager_interrupt") == "жители помешали", "hud: Russian reason labels")
	m_hud.human_anger = 75
	_assert(m_hud.hud._human_anger_label() == "тревога", "hud: human anger label threshold")
	m_hud._show_status("ПОБЕДА")
	_assert(m_hud.status_label.text == "ПОБЕДА", "hud: status label updates")
	m_hud._toggle_revive_panel()
	_assert(m_hud.revive_open == true and m_hud.revive_panel.visible == true, "hud: revive panel toggles open")
	m_hud._toggle_revive_panel()
	_assert(m_hud.revive_open == false and m_hud.revive_panel.visible == false, "hud: revive panel toggles closed")
	m_hud._set_poi_spawn_mode("rat_nest")
	_assert(m_hud.lair_mode_label.text.contains("rat_nest"), "hud: lair spawn mode label updates")
	m_hud._set_poi_spawn_mode("")
	_assert(m_hud.lair_mode_label.text.begins_with("Спавн логова"), "hud: lair spawn mode label resets")
	m_hud.free()

	# --- GameInput: камера, колесо зума и центр на короле ---
	var m_in = MainScript.new()
	m_in._setup_camera()
	_assert(m_in.camera != null and m_in.input_controller != null, "input: GameInput creates camera")
	var zoom_before: Vector2 = m_in.camera.zoom
	var wheel_ev := InputEventMouseButton.new()
	wheel_ev.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_ev.pressed = true
	m_in._unhandled_input(wheel_ev)
	_assert(m_in.camera.zoom.x > zoom_before.x, "input: mouse wheel zoom delegated to GameInput")
	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	var zoom_after_up: Vector2 = m_in.camera.zoom
	m_in._unhandled_input(wheel_down)
	_assert(m_in.camera.zoom.x < zoom_after_up.x, "input: mouse wheel down zooms out")
	m_in._handle_camera_pan(0.0)
	_assert(m_in.camera.zoom.x > 0.0, "input: camera pan handler works")
	var KS = load("res://scripts/king_stretcher.gd")
	var k_in = KS.new()
	k_in.global_position = Vector2(123, 456)
	m_in.king = k_in
	m_in._center_camera_on_king()
	_assert(m_in.camera.global_position.is_equal_approx(Vector2(123, 456)), "input: camera centers on king via GameInput")
	k_in.free()
	m_in.free()

	# --- GoblinBrain: гистерезис, commit-окно и policy-бонус ---
	var BrainScript = load("res://scripts/goblin_brain.gd")
	var gb = BrainScript.new()
	_assert(gb.is_needs_commit_action("carry") == true and gb.is_needs_commit_action("wander") == false, "brain: needs commit classification")
	_assert(gb.is_needs_commit_action("raid_village") == true and gb.is_needs_commit_action("attack") == false, "brain: attack is not a needs-commit action")
	gb.decide_policy_action = "gold"
	gb.decide_policy_confidence = 0.5
	_assert(gb.policy_bonus_for("gold", 0.25, 0.40) == 0.0, "brain: policy bonus ignored below confidence threshold")
	gb.decide_policy_confidence = 0.65
	_assert(absf(gb.policy_bonus_for("gold", 0.25, 0.40) - 0.25) < 0.001, "brain: policy bonus base at threshold")
	gb.decide_policy_confidence = 0.95
	var hi_b: float = gb.policy_bonus_for("gold", 0.25, 0.40)
	_assert(hi_b > 0.25 and hi_b <= 0.40, "brain: policy bonus grows with confidence")
	_assert(gb.policy_bonus_for("stone", 0.25, 0.40) == 0.0, "brain: policy bonus only for policy action")
	gb.current_choice = "gold"
	gb.needs_commit_cd = 0.0
	var res_b: Dictionary = gb.pick_action_with_hysteresis([{"action": "gold", "score": 0.50}, {"action": "eat_food", "score": 0.53}], "eat_food", 0.53)
	_assert(str(res_b.get("action", "")) == "gold", "brain: margin keeps current action")
	_assert((res_b.get("candidate", {}) as Dictionary).get("action", "") == "gold", "brain: result includes chosen candidate")
	res_b = gb.pick_action_with_hysteresis([{"action": "gold", "score": 0.50}, {"action": "eat_food", "score": 0.60}], "eat_food", 0.60)
	_assert(str(res_b.get("action", "")) == "eat_food", "brain: clear better action switches")
	res_b = gb.pick_action_with_hysteresis([{"action": "gold", "score": 0.50}, {"action": "attack_rejected", "score": 0.99}], "attack_rejected", 0.99)
	_assert(str(res_b.get("action", "")) == "attack_rejected", "brain: raw best remains if no valid alternatives")
	gb.current_choice = "carry"
	gb.needs_commit_action = "carry"
	gb.needs_commit_cd = 2.0
	res_b = gb.pick_action_with_hysteresis([{"action": "carry", "score": 0.50}, {"action": "gold", "score": 0.90}], "gold", 0.90)
	_assert(str(res_b.get("action", "")) == "carry", "brain: commit blocks switching to another needs action")
	res_b = gb.pick_action_with_hysteresis([{"action": "carry", "score": 0.50}, {"action": "attack", "score": 0.60}], "attack", 0.60)
	_assert(str(res_b.get("action", "")) == "attack", "brain: attack overrides commit")
	res_b = gb.pick_action_with_hysteresis([{"action": "carry", "score": 0.50}, {"action": "defend_king", "score": 0.55}], "defend_king", 0.55)
	_assert(str(res_b.get("action", "")) == "defend_king", "brain: defend_king overrides commit")
	gb.tick(1.5)
	_assert(gb.needs_commit_cd > 0.0 and gb.needs_commit_action == "carry", "brain: tick counts down commit window")
	gb.tick(1.0)
	_assert(gb.needs_commit_cd == 0.0 and gb.needs_commit_action == "", "brain: tick expires commit window")
	# Оценка кандидатов в GoblinBrain (потребности/социум)
	var gb_g = G.new()
	gb_g.alive = true
	gb_g.goblin_type = G.GoblinType.PEON
	gb_g._apply_type_base_stats()
	gb_g._recalc_stats()
	gb_g.world = StubWorld.new()
	gb_g.king = StubKing.new()
	gb_g.king.has_target = true
	gb_g.global_position = Vector2.ZERO
	gb_g.carry_motivation = 80.0
	gb_g.drives["loyalty"] = 0.6
	var need_res_b: Dictionary = gb.evaluate_needs(gb_g, "")
	var need_list_b: Array = need_res_b.get("candidates", [])
	var has_carry_cand: bool = false
	for nc: Variant in need_list_b:
		if (nc as Dictionary).get("action", "") == "carry":
			has_carry_cand = true
	_assert(has_carry_cand, "brain: evaluate_needs produces carry candidate")
	_assert(str(need_res_b.get("raid_reason", "")) == "", "brain: evaluate_needs returns raid reason field")
	_assert(gb.evaluate_social(gb_g) is Array, "brain: evaluate_social returns candidate array")
	gb_g.world.free()
	gb_g.king.free()
	gb_g.free()

	# --- GoblinProgression: чистые расчёты склонностей и веток ---
	var ProgScript = load("res://scripts/goblin_progression.gd")
	var kinds_p: Array = ["melee", "ranged", "carry", "gather", "support"]
	var apt_p: Dictionary = {"melee": 6.0, "ranged": 2.0, "carry": 1.0, "gather": 1.0, "support": 0.0}
	_assert(absf(ProgScript.aptitude_ratio(apt_p, kinds_p, "melee") - 0.6) < 0.001, "progression: aptitude ratio")
	_assert(ProgScript.aptitude_ratio({}, kinds_p, "melee") == 0.0, "progression: empty aptitude ratio is zero")
	_assert(ProgScript.dominant_aptitude(apt_p, kinds_p) == "melee", "progression: dominant aptitude above threshold")
	_assert(ProgScript.dominant_aptitude({"melee": 1.0, "ranged": 1.0}, kinds_p) == "", "progression: weak lead is not dominant")
	_assert(ProgScript.secondary_aptitude_kind({"melee": 6.0, "ranged": 4.0, "carry": 0.0, "gather": 0.0, "support": 0.0}, kinds_p, "melee") == "ranged", "progression: secondary aptitude skips profile")
	_assert(ProgScript.secondary_aptitude_kind({"melee": 10.0, "ranged": 1.0}, kinds_p, "melee") == "", "progression: weak secondary ignored")
	_assert(absf(ProgScript.dominance_score(apt_p, kinds_p, "melee") - 0.6666667) < 0.01, "progression: dominance score normalized 20..80%")
	var pot_p: Dictionary = ProgScript.class_potential(apt_p, kinds_p, 4, 0)
	_assert(float(pot_p.get("warrior", 0.0)) > 0.8 and float(pot_p.get("archer", 0.0)) < float(pot_p.get("warrior", 0.0)), "progression: class potential favors melee build")
	var evo_p: String = ProgScript.evolution_candidate(0, false, 2, apt_p, pot_p, 0, 2, ["warrior", "archer", "carrier", "gatherer", "drummer"], 0.70, 3.0, {"warrior": "melee", "archer": "ranged", "carrier": "carry", "gatherer": "gather", "drummer": "support"})
	_assert(evo_p == "warrior", "progression: evolution candidate chooses highest valid potential")
	_assert(ProgScript.evolution_candidate(0, true, 2, apt_p, pot_p, 0, 2, ["warrior"], 0.70, 3.0, {"warrior": "melee"}) == "", "progression: leaders do not evolve")
	_assert(ProgScript.evolution_candidate(2, false, 2, apt_p, pot_p, 0, 2, ["warrior"], 0.70, 3.0, {"warrior": "melee"}) == "", "progression: only peons evolve")
	_assert(ProgScript.pick_specialization("warrior", "ranged", "normal", 0.0) == "berserker", "progression: warrior ranged secondary -> berserker")
	_assert(ProgScript.pick_specialization("warrior", "", "brave", 0.0) == "berserker", "progression: brave warrior fallback")
	_assert(ProgScript.pick_specialization("warrior", "", "normal", 0.0) == "veteran", "progression: normal warrior fallback")
	_assert(ProgScript.pick_specialization("archer", "", "normal", 0.0) == "sniper", "progression: pure archer -> sniper")
	_assert(ProgScript.pick_specialization("drummer", "", "normal", 0.7) == "shaman", "progression: support drummer -> shaman")
	_assert(ProgScript.pick_specialization("drummer", "melee", "normal", 0.1) == "chieftain", "progression: combat drummer -> chieftain")
	_assert(ProgScript.drummer_aura_bonus(5, 5, 100.0, 0.001, 0.30) == 0.1, "progression: drummer aura bonus from support")
	var dm_pot: Dictionary = ProgScript.class_potential({"melee": 4.0, "ranged": 1.0, "carry": 6.0, "gather": 4.0, "support": 5.0}, kinds_p, 1, 1)
	_assert(absf(float(dm_pot.get("drummer", 0.0)) - 0.7725) < 0.001, "progression: 25% support ratio maps to ~0.7725 drummer potential")
	_assert(ProgScript.evolution_candidate(0, false, 2, {"support": 2.2}, {"drummer": 0.80}, 0, 2, ["drummer"], 0.70, 3.0, {"drummer": "support"}, {"drummer": 2.0}) == "drummer", "progression: drummer profile_min override 2.0 works")
	_assert(ProgScript.drummer_aura_bonus(0, 5, 100.0, 0.001, 0.30) == 0.0, "progression: aura bonus only for drummer")

	# --- GoblinCombatPlanner: сила, пороги и выбор цели ---
	var CP = load("res://scripts/goblin_combat_planner.gd")
	_assert(absf(CP.calc_required_attack_ratio(0.0, false) - 1.0) < 0.001, "combat planner: base required ratio")
	_assert(absf(CP.calc_required_attack_ratio(1.0, false) - 0.75) < 0.001, "combat planner: bounty lowers required ratio")
	_assert(absf(CP.calc_required_attack_ratio(0.0, true) - 0.55) < 0.001, "combat planner: defend king lowers ratio")
	_assert(absf(CP.calc_attack_ratio(10.0, 4.0) - 2.5) < 0.001, "combat planner: attack ratio divides by enemy power")
	var cp_stub = StubWorld.new()
	var cp_g = G.new()
	cp_g.alive = true
	cp_g.goblin_type = G.GoblinType.WARRIOR
	cp_g._apply_type_base_stats()
	cp_g._recalc_stats()
	cp_g.world = cp_stub
	cp_g.global_position = Vector2.ZERO
	var cp_enemy = DummyTarget.new()
	cp_enemy.global_position = Vector2(50, 0)
	cp_enemy.hp = 8
	cp_enemy.max_hp = 8
	cp_stub.enemies_list = [cp_enemy]
	cp_stub.goblins_list = [cp_g]
	_assert(absf(CP.power(cp_g, cp_g, cp_enemy) - cp_g._power(cp_g, cp_enemy)) < 0.001, "combat planner: power matches goblin wrapper")
	var cp_plan: Dictionary = cp_g._best_attack_plan(false)
	_assert(cp_plan.get("target", null) == cp_enemy and not cp_plan.get("rejected", false), "combat planner: selects nearby weak enemy")
	var support := DummyEnemy.new()
	cp_enemy.position = Vector2(cp_g.AGGRO_SEE_RADIUS, 0)
	support.position = cp_enemy.position + Vector2(1, 0)
	cp_stub.enemies_list.append(support)
	cp_plan = cp_g._best_attack_plan(false)
	var combined: float = CP.power(cp_g, cp_enemy, cp_g) + CP.power(cp_g, support, cp_g)
	_assert(cp_plan.get("enemy_power") == combined, "combat planner: support beyond sight still counts in pack")
	support.free()
	_assert(cp_g.calc_power_from_stats(5, 0.81, 28, 1, 20.0, 3, 20.0) == CP.calc_power_from_stats(5, 0.81, 28, 1, 20.0, 3, 20.0), "combat planner: static power wrapper matches module")
	cp_enemy.free()
	cp_g.free()
	cp_stub.free()


func _test_lair_defense_and_damage() -> void:
	var L = load("res://scripts/lair.gd")
	var E = load("res://scripts/enemy.gd")
	var G = load("res://scripts/goblin.gd")
	var MainScript = load("res://scripts/main.gd")
	var l = L.new()
	l.alive = true
	l.max_hp = 80
	l.hp = 80
	l.take_damage(10, null)
	_assert(l.hp == 70, "lair: take_damage reduces HP")
	# На тревогу выходит весь гарнизон логова (все привязанные защитники)
	var m = MainScript.new()
	var garrison: Array = []
	for i in range(5):
		var e = E.new()
		e.enemy_type = E.EnemyType.RAT
		e._apply_type_stats()
		e.lair_id = 7
		e.role = "resident"
		e.alive = true
		e.state = E.EnemyState.HOME_IDLE
		e.global_position = Vector2(i * 12, 0)
		garrison.append(e)
	m.enemies = garrison
	var lair = L.new()
	lair.alive = true
	lair.lair_id = 7
	var attacker = G.new()
	attacker.global_position = Vector2(60, 0)
	m.alert_enemies_near(lair.global_position, 280.0, attacker, 7)
	var in_alert: int = 0
	var still_home: int = 0
	for e: Variant in garrison:
		if int(e.state) == int(E.EnemyState.ALERT):
			in_alert += 1
		elif int(e.state) == int(E.EnemyState.HOME_IDLE):
			still_home += 1
	_assert(in_alert == 5, "lair: all 5 defenders leave on alarm")
	_assert(still_home == 0, "lair: no residents stay inside on alarm")
	_assert(garrison.size() == 5, "lair: garrison has 5 residents")
	m.free(); l.free(); lair.free(); attacker.free()
	for e: Variant in garrison:
		e.free()


func _test_sprite_storage_layout() -> void:
	_assert(SpriteStorage.category_for("goblin_peon") == "goblins", "goblin category")
	_assert(SpriteStorage.category_for("enemy_rat") == "enemies", "enemy category")
	_assert(SpriteStorage.category_for("king") == "king", "king category")
	_assert(SpriteStorage.category_for("royal_guard_captain") == "humans", "human royal guard category")
	_assert(SpriteStorage.category_for("villager_farmer") == "humans", "human villager category")
	_assert(SpriteStorage.sheet_path("goblin_peon") == "res://assets/sprites/goblins/goblin_peon/goblin_peon_sheet.png", "goblin sheet path layout")
	_assert(SpriteStorage.meta_path("enemy_rat") == "res://assets/sprites/enemies/enemy_rat/enemy_rat_sheet.json", "enemy meta path layout")
	_assert(SpriteStorage.preview_path("king") == "res://assets/sprites/king/king/king_preview.png", "king preview path layout")
	_assert(SpriteStorage.sheet_path("royal_guard_swordsman") == "res://assets/sprites/humans/royal_guard_swordsman/royal_guard_swordsman_sheet.png", "human sheet path layout")
	var manifest: Dictionary = SpriteStorage.load_manifest()
	_assert(not manifest.is_empty(), "sprite manifest loads")
	var entries: Dictionary = manifest.get("characters", {})
	_assert(entries.size() == 38, "manifest lists all 38 characters")
	for cid: String in ["goblin_peon", "goblin_carrier", "goblin_warrior", "goblin_gatherer", "goblin_archer", "goblin_drummer", "enemy_rat", "enemy_archer", "enemy_brute", "enemy_wild_boar", "enemy_forest_spider", "enemy_road_raider", "enemy_field_harrier", "enemy_mushroom_sprout", "enemy_wandering_scarecrow", "enemy_bone_slime", "enemy_drowned_one", "enemy_straw_golem", "enemy_sickle_bandit", "enemy_shadow_archer", "enemy_mud_elemental", "enemy_ogre_flame", "enemy_rot_sapling", "enemy_moss_troll", "enemy_fallen_druid", "enemy_fallen_knight", "enemy_bone_dragonkin", "enemy_goliath_snail", "enemy_crowned_spider", "enemy_bog_kraken", "king", "royal_guard_swordsman", "royal_guard_captain", "royal_guard_crossbowman", "royal_guard_standard_bearer", "villager_farmer", "villager_woman", "villager_elder"]:
		var ok: bool = entries.has(cid)
		_assert(ok, "manifest entry: " + cid)
		if not ok:
			continue
		var e: Dictionary = entries[cid]
		var sheet_rel: String = str(e.get("sheet", ""))
		var meta_rel: String = str(e.get("meta", ""))
		var preview_rel: String = str(e.get("preview", ""))
		_assert(str(e.get("category", "")) == SpriteStorage.category_for(cid), "manifest category: " + cid)
		_assert(ResourceLoader.exists(SpriteStorage.ROOT + "/" + sheet_rel), "manifest sheet exists: " + cid)
		_assert(FileAccess.file_exists(SpriteStorage.ROOT + "/" + meta_rel), "manifest meta exists: " + cid)
		_assert(FileAccess.file_exists(SpriteStorage.ROOT + "/" + preview_rel), "manifest preview exists: " + cid)
		_assert(ResourceLoader.exists(SpriteStorage.sheet_path(cid)), "storage path matches manifest: " + cid)

func _test_all_scripts_load() -> void:
	for f: String in ["goblin.gd", "enemy.gd", "main.gd", "lair.gd", "camp.gd", "watchtower.gd", "stimulus.gd", "king_stretcher.gd", "map_generator.gd", "poi_marker.gd", "sprite_storage.gd", "village.gd", "villager.gd", "human_squad.gd", "human_soldier.gd", "punitive_marker.gd", "run_metrics.gd", "game_economy.gd", "telemetry_log.gd", "campaign.gd", "navigation.gd", "game_hud.gd", "game_input.gd", "hud_resize_handle.gd", "goblin_brain.gd", "goblin_progression.gd", "goblin_combat_planner.gd", "enemy_catalog.gd", "meat_drops.gd", "hud_bar.gd", "hud_route.gd", "hud_minimap.gd"]:
		var sc: Variant = load("res://scripts/" + f)
		_assert(sc != null, "script loads: " + f)

func _test_biome_idle_fallback() -> void:
	var E = load("res://scripts/enemy.gd")
	for t: int in [E.EnemyType.WILD_BOAR, E.EnemyType.FOREST_SPIDER, E.EnemyType.ROAD_RAIDER]:
		var e = E.new()
		e.enemy_type = t
		e.state = E.EnemyState.HOME_IDLE
		e._next_idle_state()
		_assert(e.state != E.EnemyState.HOME_IDLE, "biome inhabitant leaves HOME_IDLE: type %d" % t)
		e.free()

func _test_enemy_multipliers_survive_levelup() -> void:
	var E = load("res://scripts/enemy.gd")
	var e = E.new()
	e.enemy_type = E.EnemyType.RAT
	e._apply_type_stats()
	e.hp_mult = 0.75
	e.dmg_mult = 0.75
	e.level_cap = 2
	e.exp_to_next_base = 10
	e.exp_to_next = 10
	e._recalc_stats()
	var hp_before: int = e.max_hp
	var dmg_before: int = e.attack_damage
	e.gain_exp(100)
	_assert(e.level == 2, "enemy levels up under custom cap")
	_assert(e.max_hp > hp_before, "hp_mult persists after level up")
	_assert(e.attack_damage >= dmg_before, "dmg_mult persists after level up")
	_assert(e.level_cap == 2, "custom level cap kept after level up")
	e.free()

func _find_rng_seed_below(limit: float) -> int:
	for s in range(1, 500):
		var r := RandomNumberGenerator.new()
		r.seed = s
		if r.randf() < limit:
			return s
	return 1

func _find_rng_seed_above(limit: float) -> int:
	for s in range(1, 500):
		var r := RandomNumberGenerator.new()
		r.seed = s
		if r.randf() > limit:
			return s
	return 2

func _collect_meat_stimuli(m: Node, S: Variant) -> Array:
	var out: Array = []
	for st: Variant in m.stimuli:
		if not is_instance_valid(st):
			continue
		if not ("stimulus_type" in st and "food_kind" in st):
			continue
		if int(st.stimulus_type) == int(S.StimulusType.FOOD) and str(st.food_kind) == "meat" and not bool(st.taken):
			out.append(st)
	return out

func _last_world_event_meta(m: Node, event_name: String) -> Dictionary:
	for i in range(m.world_event_log.size() - 1, -1, -1):
		var ev: Variant = m.world_event_log[i]
		if ev is Dictionary and str(ev.get("event", "")) == event_name:
			var meta: Variant = ev.get("meta", {})
			return meta if meta is Dictionary else {}
	return {}

func _test_meat_drops_and_appetite() -> void:
	var MD = load("res://scripts/meat_drops.gd")
	var E = load("res://scripts/enemy.gd")
	var G = load("res://scripts/goblin.gd")
	var S = load("res://scripts/stimulus.gd")
	var MainScript = load("res://scripts/main.gd")
	var HS = load("res://scripts/human_squad.gd")

	# --- Чистые правила M1: кто даёт мясо, шансы и множитель логова ---
	_assert(MD.drop_chance("forest_spider") == 0.0 and MD.source_config("forest_spider").is_empty(), "meat rules: spider has no meat")
	_assert(MD.drop_chance("camp_rat") == 0.0 and MD.drop_chance("goblin") == 0.0, "meat rules: camp rats and goblins give no meat")
	var enemy_map: Dictionary = {
		E.EnemyType.RAT: "rat",
		E.EnemyType.ARCHER: "archer",
		E.EnemyType.BRUTE: "brute",
		E.EnemyType.WILD_BOAR: "wild_boar",
		E.EnemyType.FOREST_SPIDER: "",
		E.EnemyType.ROAD_RAIDER: "road_raider",
	}
	for t: Variant in enemy_map.keys():
		_assert(MD.enemy_source_key(int(t)) == str(enemy_map[t]), "meat rules: enemy source key %d" % int(t))
	_assert(MD.villager_source_key("peasant") == "peasant" and MD.villager_source_key("elder") == "elder", "meat rules: villager source keys")
	_assert(MD.soldier_source_key("spearman") == "soldier_melee" and MD.soldier_source_key("crossbowman") == "crossbowman" and MD.soldier_source_key("standard") == "standard" and MD.soldier_source_key("captain") == "captain", "meat rules: punitive soldier source keys")
	_assert(absf(MD.drop_chance("wild_boar") - 0.85) < 0.0001, "meat rules: boar chance 85%")
	_assert(absf(MD.drop_chance("wild_boar", true) - 0.51) < 0.0001, "meat rules: lair-bound chance x0.6")
	_assert(absf(MD.drop_chance("peasant") - 0.45) < 0.0001 and MD.drop_chance("peasant") < MD.drop_chance("wild_boar"), "meat rules: human meat chance below boar")
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 777
	var roll_a: Dictionary = MD.roll_drop("wild_boar", rng_a)
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 777
	var roll_b: Dictionary = MD.roll_drop("wild_boar", rng_b)
	_assert(roll_a == roll_b, "meat rules: drop roll is deterministic for seed")
	_assert(str(roll_a.get("portion", "")) == "large" and absf(float(roll_a.get("nutrition", 0.0)) - 35.0) < 0.001 and absf(float(roll_a.get("chance", 0.0)) - 0.85) < 0.001, "meat rules: roll carries portion, nutrition, chance")
	var roll_spider: Dictionary = MD.roll_drop("forest_spider", rng_b)
	_assert(not bool(roll_spider.get("dropped", true)) and float(roll_spider.get("chance", 1.0)) == 0.0, "meat rules: spider roll never drops")

	# --- Вариант A: аппетит по уровню и сытость еды ---
	_assert(absf(MD.appetite_mult(1) - 1.0) < 0.0001 and absf(MD.appetite_mult(5) - 1.4) < 0.0001, "appetite A: level 1 and 5 multipliers")
	_assert(absf(MD.appetite_mult(10) - 1.9) < 0.0001 and absf(MD.appetite_mult(13) - 2.2) < 0.0001 and absf(MD.appetite_mult(25) - 2.2) < 0.0001, "appetite A: level 10 and cap x2.2")
	_assert(absf(MD.food_gain(70.0, 5) - 50.0) < 0.01, "appetite A: level 5 ration gives 50")
	_assert(absf(MD.food_gain(70.0, 5, 1.4) - 70.0) < 0.01, "appetite A: stew multiplies base before appetite")
	_assert(absf(MD.food_gain(25.0, 10) - 25.0 / 1.9) < 0.01, "appetite A: level 10 meat is weaker")
	var probe_food = S.new()
	probe_food.nutrition = 25.0
	_assert(absf(MD.food_base_nutrition(probe_food) - 25.0) < 0.001, "food metadata: custom nutrition read from FOOD")
	probe_food.nutrition = 0.0
	_assert(absf(MD.food_base_nutrition(probe_food) - 70.0) < 0.001, "food metadata: zero nutrition falls back to ration 70")
	probe_food.free()

	# --- Интеграция main: дроп с врагов, жителей и карателей ---
	var m = MainScript.new()
	var seed_ok: int = _find_rng_seed_below(0.85)
	m._seed_meat_rng(seed_ok)
	var boar = E.new()
	boar.enemy_type = E.EnemyType.WILD_BOAR
	boar._apply_type_stats()
	boar.global_position = Vector2(100, 100)
	boar.alive = false
	m.on_enemy_died(boar, null)
	boar.free()
	var meats: Array = _collect_meat_stimuli(m, S)
	_assert(meats.size() == 1, "meat M1: boar drops one FOOD meat on successful roll")
	var meat: Variant = meats[0] if meats.size() > 0 else null
	_assert(meat != null and str(meat.source_type) == "wild_boar" and absf(float(meat.nutrition) - 35.0) < 0.001 and str(meat.portion) == "large", "meat M1: boar meat carries source/nutrition/portion metadata")
	_assert(meat != null and bool(meat.is_loot) and absf(float(meat.lifetime) - 90.0) < 0.001 and meat.world == m and not bool(meat.taken), "meat M1: meat is loot FOOD with 90s lifetime and expiry hook")
	_assert(int(m.sim_stats.get("meat_dropped", 0)) == 1 and int(m.sim_stats.get("meat_by_source_wild_boar", 0)) == 1, "meat telemetry: drop counters increment")
	var drop_meta: Dictionary = _last_world_event_meta(m, "meat_drop")
	_assert(str(drop_meta.get("source", "")) == "wild_boar" and absf(float(drop_meta.get("chance", 0.0)) - 0.85) < 0.001 and not bool(drop_meta.get("lair_bound", true)), "meat telemetry: meat_drop event records source/chance/roll")

	m._seed_meat_rng(seed_ok)
	var spider = E.new()
	spider.enemy_type = E.EnemyType.FOREST_SPIDER
	spider._apply_type_stats()
	spider.global_position = Vector2(120, 100)
	spider.alive = false
	m.on_enemy_died(spider, null)
	spider.free()
	_assert(_collect_meat_stimuli(m, S).size() == 1 and int(m.sim_stats.get("meat_dropped", 0)) == 1, "meat M1: spider drops no meat even on low roll")

	var camp_rat = E.new()
	camp_rat.enemy_type = E.EnemyType.RAT
	camp_rat._apply_type_stats()
	camp_rat.global_position = Vector2(130, 100)
	camp_rat.alive = false
	camp_rat.is_camp_vermin = true
	camp_rat.camp_id = 1
	m.on_enemy_died(camp_rat, null)
	camp_rat.free()
	_assert(_collect_meat_stimuli(m, S).size() == 1 and int(m.sim_stats.get("meat_dropped", 0)) == 1, "meat M1: camp vermin drops no meat (anti-AFK)")

	var seed_bound: int = _find_rng_seed_below(0.51)
	m._seed_meat_rng(seed_bound)
	var bound_boar = E.new()
	bound_boar.enemy_type = E.EnemyType.WILD_BOAR
	bound_boar._apply_type_stats()
	bound_boar.global_position = Vector2(140, 100)
	bound_boar.alive = false
	bound_boar.lair_id = 7
	bound_boar.role = "resident"
	m.on_enemy_died(bound_boar, null)
	bound_boar.free()
	_assert(_collect_meat_stimuli(m, S).size() == 2 and int(m.sim_stats.get("meat_dropped", 0)) == 2, "meat M1: lair-bound boar drops at reduced chance")
	var bound_meta: Dictionary = _last_world_event_meta(m, "meat_drop")
	_assert(bool(bound_meta.get("lair_bound", false)) and absf(float(bound_meta.get("chance", 0.0)) - 0.51) < 0.001, "meat telemetry: lair-bound drop records reduced chance")

	var seed_fail: int = _find_rng_seed_above(0.85)
	m._seed_meat_rng(seed_fail)
	var unlucky_boar = E.new()
	unlucky_boar.enemy_type = E.EnemyType.WILD_BOAR
	unlucky_boar._apply_type_stats()
	unlucky_boar.global_position = Vector2(150, 100)
	unlucky_boar.alive = false
	m.on_enemy_died(unlucky_boar, null)
	unlucky_boar.free()
	_assert(_collect_meat_stimuli(m, S).size() == 2 and int(m.sim_stats.get("meat_dropped", 0)) == 2, "meat M1: failed roll drops no meat")

	var seed_vil: int = _find_rng_seed_below(0.45)
	m._seed_meat_rng(seed_vil)
	var villager = load("res://scripts/villager.gd").new()
	villager.role = "peasant"
	villager.villager_name_ru = "Крестьянин"
	villager.global_position = Vector2(210, 120)
	m.notify_villager_killed(null, villager, null)
	villager.free()
	var vil_meats: Array = _collect_meat_stimuli(m, S)
	_assert(vil_meats.size() == 3 and str(vil_meats[2].source_type) == "peasant" and absf(float(vil_meats[2].nutrition) - 24.0) < 0.001 and str(vil_meats[2].portion) == "medium", "meat M1: villager kill drops peasant meat")

	var seed_cap: int = _find_rng_seed_below(0.75)
	m._seed_meat_rng(seed_cap)
	var squad = HS.new()
	squad.auto_process = false
	squad.world = m
	squad.ended_notified = true
	var captain = load("res://scripts/human_soldier.gd").new()
	captain.role_key = "captain"
	captain.global_position = Vector2(260, 140)
	captain.alive = false
	squad.units = [captain]
	squad.on_unit_killed(captain, null)
	var sol_meats: Array = _collect_meat_stimuli(m, S)
	_assert(sol_meats.size() == 4 and str(sol_meats[3].source_type) == "captain" and absf(float(sol_meats[3].nutrition) - 40.0) < 0.001 and str(sol_meats[3].portion) == "large", "meat M1: punitive captain kill drops large meat")
	captain.free()
	squad.free()

	# --- Поедание: аппетит уровня, похлёбка, телеметрия ---
	var seed_second: int = _find_rng_seed_below(0.85)
	m._seed_meat_rng(seed_second)
	var gob = G.new()
	gob.goblin_type = G.GoblinType.PEON
	gob._apply_type_base_stats()
	gob._recalc_stats()
	gob.world = m
	gob.global_position = meat.global_position
	gob.level = 5
	gob.carry_motivation = 0.0
	gob.state = G.State.IDLE
	gob._maybe_eat_food()
	_assert(absf(gob.carry_motivation - (35.0 / 1.4)) < 0.05, "appetite A: level 5 boar meat gives ~25 motivation")
	_assert(bool(meat.taken), "meat M1: eating consumes the FOOD stimulus")
	_assert(int(m.sim_stats.get("meat_eaten", 0)) == 1 and int(m.sim_stats.get("food_eaten", 0)) == 1 and int(m.sim_stats.get("meat_fed_total", 0)) == 25, "meat telemetry: eat counters increment")
	var eat_meta: Dictionary = _last_world_event_meta(m, "meat_eaten")
	_assert(int(eat_meta.get("level", 0)) == 5 and absf(float(eat_meta.get("appetite_mult", 0.0)) - 1.4) < 0.001 and absf(float(eat_meta.get("nutrition", 0.0)) - 35.0) < 0.001, "meat telemetry: meat_eaten records level, appetite and nutrition")

	m.owned_king_upgrades["hearty_stew_pot"] = true
	_assert(absf(m.get_food_upgrade_multiplier() - 1.4) < 0.001 and absf(m.get_food_buff_amount() - 98.0) < 0.01, "appetite A: hearty stew multiplies base food by 1.4")
	var ration = S.new()
	ration.stimulus_type = S.StimulusType.FOOD
	ration.food_kind = "ration"
	ration.nutrition = 70.0
	gob.carry_motivation = 0.0
	gob.level = 5
	gob.consume_food_node(ration)
	_assert(absf(gob.carry_motivation - 70.0) < 0.05, "appetite A: level 5 ration with stew gives 70 (base 70 x1.4 / 1.4)")
	_assert(int(m.sim_stats.get("food_eaten", 0)) == 2 and int(m.sim_stats.get("meat_eaten", 0)) == 1, "food telemetry: non-meat ration counted as food only")

	# Барабан не зависит от аппетита: уровень 1 и 10 получают одинаковый прирост.
	var stub_drum = StubWorld.new()
	stub_drum.filter_stimuli_by_kind = true
	var drum = S.new()
	drum.stimulus_type = S.StimulusType.DRUM
	drum.global_position = Vector2.ZERO
	drum.radius = 220.0
	drum.power = 1.0
	stub_drum.stimuli_list = [drum]
	var g1 = G.new()
	g1.goblin_type = G.GoblinType.PEON
	g1._apply_type_base_stats()
	g1.world = stub_drum
	g1.level = 1
	g1.state = G.State.IDLE
	g1.carry_motivation = 0.0
	g1.global_position = Vector2.ZERO
	var g10 = G.new()
	g10.goblin_type = G.GoblinType.PEON
	g10._apply_type_base_stats()
	g10.world = stub_drum
	g10.level = 10
	g10.state = G.State.IDLE
	g10.carry_motivation = 0.0
	g10.global_position = Vector2.ZERO
	g1._update_carry_motivation(1.0)
	g10._update_carry_motivation(1.0)
	_assert(absf(g1.carry_motivation - g10.carry_motivation) < 0.001 and absf(g1.carry_motivation - 18.0) < 0.01, "appetite A: drum recovery does not depend on level")
	g1.free()
	g10.free()
	drum.free()
	stub_drum.free()

	# --- Порча мяса: событие и счётчик только для meat ---
	m._seed_meat_rng(seed_ok)
	var expired = S.new()
	expired.stimulus_type = S.StimulusType.FOOD
	expired.food_kind = "meat"
	expired.nutrition = 24.0
	expired.source_type = "peasant"
	expired.lifetime = 0.01
	expired.world = m
	m.add_child(expired)
	m.stimuli.append(expired)
	expired._process(1.0)
	_assert(bool(expired.taken) and int(m.sim_stats.get("meat_spoiled", 0)) == 1, "meat telemetry: expired meat counts as spoiled")
	var spoil_meta: Dictionary = _last_world_event_meta(m, "meat_spoiled")
	_assert(str(spoil_meta.get("source", "")) == "peasant", "meat telemetry: meat_spoiled event records source")
	var wild_food = S.new()
	wild_food.stimulus_type = S.StimulusType.FOOD
	wild_food.food_kind = "wild"
	wild_food.lifetime = 0.01
	wild_food.world = m
	m.add_child(wild_food)
	wild_food._process(1.0)
	_assert(int(m.sim_stats.get("meat_spoiled", 0)) == 1, "meat telemetry: non-meat food expiry is not counted as spoiled meat")

	var meat_cfg: Variant = m.get_ai_config().get("meat", {})
	_assert(meat_cfg is Dictionary and str(meat_cfg.get("mode", "")) == "M1+A", "meat config: AI config exposes M1+A parameters")
	gob.free()
	m.free()

func _test_ui_assets_layout() -> void:
	var manifest_path := "res://assets/ui/ui_manifest.json"
	_assert(FileAccess.file_exists(manifest_path), "ui assets: manifest exists")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	_assert(parsed is Dictionary, "ui assets: manifest is valid JSON")
	if not (parsed is Dictionary):
		return
	var icons: Dictionary = parsed.get("icons", {})
	_assert(icons.size() == 10, "ui assets: 10 icons in manifest")
	for id: String in ["action_food", "action_drum", "action_whip", "action_gold_lure", "action_bounty", "action_explore", "action_collect_flag", "action_village_raid", "crown_emblem", "campfire"]:
		var icon: Dictionary = icons.get(id, {})
		var p: String = "res://assets/ui/" + str(icon.get("path", ""))
		_assert(icon.get("path", "") != "" and FileAccess.file_exists(p), "ui assets: icon file exists: " + id)
		_assert(icon.get("game_element", "") != "" and icon.get("source", "") != "", "ui assets: icon mapped to game element: " + id)
	var anims: Dictionary = parsed.get("animations", {})
	_assert(anims.size() == 10, "ui assets: 10 animation strips in manifest")
	for an: String in ["action_food_idle", "action_drum_idle", "action_whip_idle", "action_gold_lure_idle", "action_bounty_idle", "action_explore_idle", "action_collect_flag_idle", "action_village_raid_idle", "crown_idle", "campfire_loop"]:
		var a: Dictionary = anims.get(an, {})
		var strip_path: String = "res://assets/ui/" + str(a.get("strip", ""))
		var cell: Array = a.get("cell", [])
		_assert(int(a.get("frames", 0)) == 8 and cell.size() == 2 and float(a.get("fps", 0.0)) > 0.0 and bool(a.get("loop", false)), "ui assets: animation metadata valid: " + an)
		_assert(FileAccess.file_exists(strip_path), "ui assets: animation strip exists: " + an)
		var tex: Texture2D = load(strip_path) as Texture2D
		_assert(tex != null and cell.size() == 2 and tex.get_width() == int(cell[0]) * 8 and tex.get_height() == int(cell[1]), "ui assets: animation strip is 8 horizontal frames: " + an)
	var bgs: Dictionary = parsed.get("backgrounds", {})
	_assert(bgs.size() == 3, "ui assets: 3 menu background plates")
	for bg_name: String in ["menu_start_art", "menu_road_art", "menu_camp_art"]:
		var bg: Dictionary = bgs.get(bg_name, {})
		var bp: String = "res://assets/ui/" + str(bg.get("path", ""))
		_assert(bool(bg.get("path", "") != "") and FileAccess.file_exists(bp), "ui assets: background plate exists: " + bg_name)
		if bg_name == "menu_start_art":
			var start_img := Image.new()
			var img_err: int = start_img.load(ProjectSettings.globalize_path(bp))
			_assert(img_err == OK and start_img.get_width() == 1920 and start_img.get_height() == 1080, "ui assets: start background is 1920x1080")
	var concepts: Dictionary = parsed.get("concepts", {})
	_assert(concepts.size() == 8 and concepts.has("menu_variant_a.png") and concepts.has("ingame_variant_b.png"), "ui assets: all 8 source concepts mapped")
	var skin_manifest_path := "res://assets/ui/skin/skin_manifest.json"
	_assert(FileAccess.file_exists(skin_manifest_path), "ui skin B: manifest exists")
	var skin_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(skin_manifest_path))
	_assert(skin_parsed is Dictionary and (skin_parsed as Dictionary).get("skin_name", "") == "ingame_variant_b", "ui skin B: manifest references ingame_variant_b")
	if skin_parsed is Dictionary:
		var sp: Dictionary = skin_parsed
		for f: String in ["panel.png", "button.png", "button_hover.png", "button_pressed.png", "button_disabled.png", "bar_bg.png", "bar_green.png", "bar_gold.png", "bar_anger.png", "parchment.png", "portrait_king.png", "res_coin.png", "units/unit_peon.png", "units/unit_drummer.png"]:
			_assert(FileAccess.file_exists("res://assets/ui/skin/" + f), "ui skin B: file exists: " + f)
		_assert((sp.get("buttons", {}) as Dictionary).size() == 4 and (sp.get("units", {}) as Dictionary).size() == 6, "ui skin B: button states and six unit portraits in manifest")

func _test_kartinochki_assets() -> void:
	var manifest_path := "res://assets/kartinochki_manifest.json"
	_assert(FileAccess.file_exists(manifest_path), "kartinochki: manifest exists")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	_assert(parsed is Dictionary, "kartinochki: manifest valid JSON")
	if not (parsed is Dictionary):
		return
	var m: Dictionary = parsed
	var chars: Dictionary = m.get("characters", {})
	var villages: Dictionary = m.get("villages", {})
	var items: Dictionary = m.get("items", {})
	_assert(chars.size() == 7 and villages.size() == 6 and items.size() == 12, "kartinochki: 7 characters + 6 villages + 12 items")
	for cid: String in chars.keys():
		var c: Dictionary = chars[cid]
		var sheet_path: String = "res://" + str(c.get("sheet", ""))
		var tex: Texture2D = load(sheet_path) as Texture2D
		_assert(tex != null and tex.get_width() == 512 and tex.get_height() == 512, "kartinochki: character sheet 512×512: " + cid)
		_assert(FileAccess.file_exists("res://" + str(c.get("meta", ""))) and FileAccess.file_exists("res://" + str(c.get("preview", ""))), "kartinochki: meta and preview exist: " + cid)
	for vid: String in villages.keys():
		var v: Dictionary = villages[vid]
		var vt: Texture2D = load("res://" + str(v.get("file", ""))) as Texture2D
		_assert(vt != null and vt.get_width() == 384 and vt.get_height() == 384, "kartinochki: village texture 384×384: " + vid)
	for iid: String in items.keys():
		var it: Dictionary = items[iid]
		var itex: Texture2D = load("res://" + str(it.get("file", ""))) as Texture2D
		_assert(itex != null and itex.get_width() == 128 and itex.get_height() == 128, "kartinochki: item texture 128×128: " + iid)

	# Привязка новых артов к игровым классам.
	var HS = load("res://scripts/human_soldier.gd")
	for role_key: String in ["spearman", "captain", "crossbowman", "standard"]:
		var soldier = HS.new()
		soldier.setup(null, role_key, 2, Vector2.ZERO)
		_assert(soldier._art_tex != null, "kartinochki: human soldier art wired: " + role_key)
		soldier.free()
	var Vill = load("res://scripts/villager.gd")
	var empty_pts: Array[Vector2] = []
	var vf = Vill.new(); vf.setup(null, "peasant", Vector2.ZERO, empty_pts, 0)
	var vw = Vill.new(); vw.setup(null, "peasant", Vector2.ZERO, empty_pts, 1)
	var ve = Vill.new(); ve.setup(null, "elder", Vector2.ZERO, empty_pts, 0)
	_assert(vf._art_key == "farmer" and vf._art_tex != null, "kartinochki: villager farmer art wired")
	_assert(vw._art_key == "woman" and vw._art_tex != null, "kartinochki: villager woman art wired for odd index")
	_assert(ve._art_key == "elder" and ve._art_tex != null, "kartinochki: villager elder art wired")
	vf.free(); vw.free(); ve.free()
	var V = load("res://scripts/village.gd")
	var vv = V.new()
	vv.village_type = "meadow"; vv.is_rich = false
	_assert(vv._village_art_tex(false) == load("res://assets/textures/villages/village_simple.png"), "kartinochki: simple village art selected")
	_assert(vv._village_art_tex(true) == load("res://assets/textures/villages/village_simple_destroyed.png"), "kartinochki: destroyed simple village art selected")
	vv.is_rich = true
	_assert(vv._village_art_tex(false) == load("res://assets/textures/villages/village_rich.png"), "kartinochki: rich village art selected")
	vv.village_type = "dark_forest"; vv.is_rich = false
	_assert(vv._village_art_tex(false) == load("res://assets/textures/villages/village_forest.png"), "kartinochki: forest village art selected")
	_assert(vv._village_art_tex(true) == load("res://assets/textures/villages/village_forest_destroyed.png"), "kartinochki: destroyed forest village art selected")
	var tpl: Dictionary = vv._art_anchor_template()
	_assert((tpl["barn"] as Vector2).x > 30.0 and (tpl["barn"] as Vector2).y < -20.0, "kartinochki: barn anchor is on the NE barn of the art")
	_assert((tpl["houses"] as Array).size() == 6 and (tpl["gardens"] as Array).size() == 4, "kartinochki: anchor template has 6 house and 4 garden points")
	_assert((tpl["well"] as Vector2).distance_to(Vector2.ZERO) < 40.0, "kartinochki: well anchor is near the art center")
	_assert((tpl["gardens"] as Array)[0] is Vector2 and ((tpl["gardens"] as Array)[0] as Vector2).x < 0.0, "kartinochki: garden anchors are on the west/center beds")
	vv.free()
	var S = load("res://scripts/stimulus.gd")
	var st = S.new()
	st.stimulus_type = S.StimulusType.GOLD; st.is_lure = true
	_assert(st._art_tex() == load("res://assets/textures/items/gold_coin.png"), "kartinochki: GOLD lure uses coin art")
	st.is_lure = false
	_assert(st._art_tex() == load("res://assets/textures/items/gold_pile.png"), "kartinochki: GOLD pile uses pile art")
	st.stimulus_type = S.StimulusType.FOOD; st.food_kind = "meat"
	_assert(st._art_tex() == load("res://assets/textures/items/meat.png"), "kartinochki: meat FOOD uses meat art")
	st.food_kind = "ration"
	_assert(st._art_tex() == load("res://assets/textures/items/ration.png"), "kartinochki: ration FOOD uses ration art")
	st.food_kind = "wild"; st.source_type = "herb"
	_assert(st._art_tex() == load("res://assets/textures/items/wild_herb.png"), "kartinochki: bog herb uses herb art")
	st.source_type = "mushroom"
	_assert(st._art_tex() == load("res://assets/textures/items/wild_mushroom.png"), "kartinochki: forest mushrooms use mushroom art")
	st.stimulus_type = S.StimulusType.BOUNTY; st.target_lair = -1
	_assert(st._art_tex() == load("res://assets/textures/items/bounty.png"), "kartinochki: BOUNTY enemy uses star art")
	st.target_lair = 3
	_assert(st._art_tex() == load("res://assets/textures/items/bounty_lair.png"), "kartinochki: BOUNTY lair uses ring art")
	st.stimulus_type = S.StimulusType.EXPLORE
	_assert(st._art_tex() == load("res://assets/textures/items/explore_flag.png"), "kartinochki: EXPLORE uses blue flag art")
	st.stimulus_type = S.StimulusType.VILLAGE_RAID
	_assert(st._art_tex() == load("res://assets/textures/items/village_raid.png"), "kartinochki: VILLAGE_RAID uses sack art")
	st.free()

func _test_p1_difficulty_and_defense_fixes() -> void:
	var E = load("res://scripts/enemy.gd")
	var G = load("res://scripts/goblin.gd")
	var K = load("res://scripts/king_stretcher.gd")
	var M = load("res://scripts/map_generator.gd")
	var MainScript = load("res://scripts/main.gd")
	# P1: пробитие брони у тяжёлых/спец. врагов
	var eb = E.new(); eb.enemy_type = 2; eb._apply_type_stats()
	_assert(eb.armor_pen == 2, "P1: brute has armor_pen=2")
	var er = E.new(); er.enemy_type = 0; er._apply_type_stats()
	_assert(er.armor_pen == 0, "P1: rat has no armor_pen")
	var esp = E.new(); esp.enemy_type = 4; esp._apply_type_stats()
	_assert(esp.armor_pen == 2, "P1: forest spider has armor_pen=2")
	var era = E.new(); era.enemy_type = 5; era._apply_type_stats()
	_assert(era.armor_pen == 1, "P1: road raider has armor_pen=1")
	eb.free(); er.free(); esp.free(); era.free()
	# P0: king remembers last attacker and counts damage
	var king = K.new()
	var attacker := Node2D.new()
	king.take_damage(7, attacker)
	_assert(king.last_attacker == attacker and king.last_attacker_timer > 0.0, "P0: king remembers last attacker")
	_assert(king.hp == king.max_hp - 7, "P0: king damage applied")
	attacker.free(); king.free()
	# P0: explore flag rejected near king (no gold spent)
	var m = MainScript.new()
	m.map = M.new()
	m.map.map_width = 12
	m.map.map_height = 12
	m.map.map_seed = 7
	m.map.generate()
	m.tile_size = 32
	var pos: Vector2 = m.map.grid_to_world(Vector2i(4, 4)) + Vector2(16, 16)
	var k2 = K.new()
	k2.set_map(m.map)
	k2.global_position = pos
	m.king = k2
	m.gold = 50
	m.stimuli.clear()
	m._place_explore_reward_at(pos)
	_assert(m.gold == 50, "P0: explore flag near king costs nothing")
	var any_explore: bool = false
	for s: Variant in m.stimuli:
		if is_instance_valid(s) and int(s.stimulus_type) == 7:
			any_explore = true
	_assert(not any_explore, "P0: explore flag near king is rejected")
	m.free(); k2.free()
	# P1: drummer aura does not restore carrying motivation
	var stub = StubWorld.new()
	var dr = G.new(); dr.goblin_type = G.GoblinType.DRUMMER; dr._apply_type_base_stats()
	var cg = G.new(); cg.goblin_type = G.GoblinType.PEON; cg._apply_type_base_stats()
	dr.global_position = Vector2.ZERO; cg.global_position = Vector2(10, 0)
	cg.state = G.State.CARRYING; cg.carry_motivation = 10.0
	var idle = G.new(); idle.goblin_type = G.GoblinType.PEON; idle._apply_type_base_stats()
	idle.global_position = Vector2(12, 0); idle.carry_motivation = 10.0
	stub.goblins_list = [dr, cg, idle]
	dr.world = stub; cg.world = stub; idle.world = stub
	dr._apply_drummer_aura(1.0)
	_assert(absf(cg.carry_motivation - 10.0) < 0.001, "P1: drummer aura skips CARRYING goblin")
	_assert(idle.carry_motivation > 10.0, "P1: drummer aura still restores non-carrying goblin")
	dr.free(); cg.free(); idle.free(); stub.free()
	# P1: new additive telemetry counters exist
	var m2 = MainScript.new()
	for key: String in ["king_damage_taken", "king_hit_count", "explore_claimed", "goblin_died_fleeing", "pressure_wave_engaged"]:
		_assert(m2.sim_stats.has(key), "P1: sim_stats has additive counter " + key)
	m2.free()


func _test_expedition_and_new_goals() -> void:
	var Def = load("res://scripts/campaign_definition.gd")
	_assert(int(Def.Goal.PORTAL) == 4, "expedition: Goal.PORTAL appended without renumbering")
	_assert(int(Def.Goal.RITUAL) == 5, "expedition: Goal.RITUAL appended without renumbering")
	var MainScript = load("res://scripts/main.gd")
	var K = load("res://scripts/king_stretcher.gd")
	var Exp = load("res://scripts/expedition.gd")
	var m = MainScript.new()
	var king = K.new()
	m.king = king
	king.global_position = Vector2(100, 100)
	var exp = Exp.new()
	exp.world = m
	exp.mode = "portal"
	exp.portal_pos = Vector2(100, 100)
	exp.portal_active = false
	_assert(exp.is_won() == false, "expedition: portal inactive is not a win")
	exp.portal_active = true
	_assert(exp.is_won() == true, "expedition: king at active portal wins")
	king.global_position = Vector2(400, 100)
	_assert(exp.is_won() == false, "expedition: king away from portal does not win")
	exp.mode = "ritual"
	exp.ritual_done = false
	_assert(exp.is_won() == false, "expedition: ritual not done is not a win")
	exp.ritual_done = true
	_assert(exp.is_won() == true, "expedition: completed ritual wins")
	# Портал: 3 ключа открывают его, и король в открытом портале завершает поход в любом режиме.
	exp.mode = "ritual"
	exp.ritual_done = false
	exp.portal_active = false
	king.global_position = exp.portal_pos
	_assert(exp.is_won() == false, "expedition: closed portal does not win even under king")
	exp.portal_active = true
	_assert(exp.is_won() == true, "expedition: king on open portal wins in ritual mode")
	king.global_position = exp.portal_pos + Vector2(200, 0)
	_assert(exp.is_won() == false, "expedition: open portal wins only when king stands in it")
	exp.required_keys = 3
	exp.keys_collected = 1
	_assert(exp.progress_text().contains("1/3"), "expedition: progress text shows keys")
	exp.free(); king.free(); m.free()


func _test_talent_tree_p1() -> void:
	var G = load("res://scripts/goblin.gd")
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.alive = true
	g.level = 2
	g.personal_gold = 5
	_assert(g.talent_tree_key() == "peon", "tree: peon type key")
	_assert(g.can_learn_tree_talent("peon_quick_learner") == true, "tree: peon level 2 can learn quick learner for gold")
	_assert(g.learn_tree_talent("peon_quick_learner") == true, "tree: learn quick learner")
	_assert(g.personal_gold == 0 and g.tree_has("peon_quick_learner"), "tree: gold spent and node learned")
	_assert(g.can_learn_tree_talent("peon_quick_learner") == false, "tree: cannot learn same node twice")
	g.personal_gold = 10
	_assert(g.can_learn_tree_talent("peon_adaptable") == false, "tree: adaptable blocked by level")
	g.level = 3
	_assert(g.can_learn_tree_talent("peon_adaptable") == true, "tree: adaptable available at level 3 with prereq and gold")
	_assert(g.learn_tree_talent("peon_adaptable") == true, "tree: learn adaptable")
	var apt_before: float = float(g.aptitude.get("melee", 0.0))
	g._add_aptitude("melee", 1.0)
	_assert(absf(float(g.aptitude.get("melee", 0.0)) - apt_before - 1.15) < 0.001, "tree: adaptable boosts aptitude gain by 15%")
	_assert(g.can_learn_tree_talent("warrior_fierce") == false, "tree: peon cannot learn warrior node")
	var old_max: int = g.max_hp
	g.personal_gold = 5
	g.level = 3
	_assert(g.learn_tree_talent("peon_resilient") == true, "tree: learn resilient")
	_assert(g.max_hp >= old_max + 15, "tree: resilient adds HP")
	g.personal_gold = 10
	_assert(g.reset_talent_tree(10) == true, "tree: reset succeeds with gold")
	_assert(g.personal_gold == 0 and g.talent_tree.is_empty(), "tree: reset clears tree and pays gold")
	# Автовыбор: гоблин сам покупает доступный навык за личное золото.
	var g_auto = G.new()
	g_auto.goblin_type = G.GoblinType.WARRIOR
	g_auto._apply_type_base_stats()
	g_auto.alive = true
	g_auto.level = 3
	g_auto.personal_gold = 10
	g_auto.aptitude["melee"] = 4.0
	g_auto.personality = "brave"
	_assert(g_auto._maybe_learn_tree_talent() == true, "tree: goblin auto-learns an available skill")
	_assert(g_auto.tree_learned_count() == 1 and g_auto.personal_gold < 10, "tree: auto-learning spends personal gold")
	g_auto.level = 4
	g_auto.personal_gold = 0
	_assert(g_auto.skill_wants_gold() == true, "tree: goblin wants gold for next skill")
	_assert(g_auto._skill_gold_desire_bonus() > 0.0, "tree: gold desire bonus active when short on gold")
	var snap: Dictionary = g.make_snapshot()
	_assert((snap.get("talent_tree", {}) as Dictionary).is_empty() and int(snap.get("personal_gold", -1)) == 0, "tree: snapshot stores tree and wallet")
	# P0-аудит: desc совпадает с реальным fx, мёртвые ключи убраны.
	var TT = load("res://scripts/talent_trees.gd")
	var by_id: Dictionary = {}
	for tk: String in TT.TREES:
		for br: Dictionary in TT.TREES[tk]["branches"]:
			for nd: Dictionary in br["nodes"]:
				by_id[str(nd["id"])] = nd
	var tp: Dictionary = by_id["peon_team_player"]
	_assert(not (tp["fx"] as Dictionary).has("aura_power_mult"), "tree audit: peon_team_player no dead aura key")
	_assert(absf(float(tp["fx"].get("carry_drain_mult", 0.0)) + 0.10) < 0.001, "tree audit: peon_team_player reduces carry drain by 10%")
	_assert(str(tp["desc"]).contains("расхода мотивации"), "tree audit: peon_team_player desc matches fx")
	_assert(str(by_id["archer_suppressive"]["desc"]).contains("+10% урона"), "tree audit: archer_suppressive desc matches dmg_mult")
	_assert(absf(float(by_id["archer_suppressive"]["fx"].get("dmg_mult", 0.0)) - 0.10) < 0.001, "tree audit: archer_suppressive fx dmg_mult 0.10")
	_assert(str(by_id["archer_disengage"]["desc"]).contains("HP < 50%"), "tree audit: archer_disengage desc matches low_hp_dmg_mult")
	_assert(str(by_id["drummer_conductor"]["desc"]).contains("+10% опыта"), "tree audit: drummer_conductor desc matches exp_mult")
	_assert(str(by_id["warrior_intimidate"]["desc"]).contains("получаемого урона"), "tree audit: warrior_intimidate desc matches global dmg_taken")
	_assert(str(by_id["warrior_intercept"]["desc"]).contains("нацелились на короля"), "tree audit: warrior_intercept desc matches defend_dmg_mult")
	_assert(str(by_id["drummer_last_stand"]["desc"]).contains("при HP < 30%"), "tree audit: drummer_last_stand desc notes unconditional aura bonus")
	_assert(int(TT.gold_cost("warrior_bloodthirst")) == 32 and int(TT.gold_cost("warrior_warlord")) == 44, "tree audit: levels 8-9=32g, mastery 10+=44g+")
	g.free(); g_auto.free()



func _test_stage_a_catalog_and_sprites() -> void:
	var E = load("res://scripts/enemy.gd")
	var Cat = load("res://scripts/enemy_catalog.gd")
	var TT = load("res://scripts/talent_trees.gd")
	_assert(E.EnemyType.size() == 24 and Cat.count() == 24, "Stage A: enum and catalog have 24 enemy types")
	_assert(E.EnemyType.FIELD_HARRIER == 6 and E.EnemyType.BOG_KRAKEN == 23, "Stage A: append-only enum indexes 6-23")
	_assert(Cat.def_for(int(E.EnemyType.RAT)).get("sheet_id", "") == "enemy_rat", "Stage A: anchor sheet id kept")
	var e = E.new()
	var ok_stats: bool = true
	var ok_sprites: bool = true
	for et: int in range(E.EnemyType.size()):
		var d: Dictionary = Cat.def_for(et)
		e.enemy_type = et
		e._apply_type_stats()
		if e.strength != int(d["strength"]) or e.agility != int(d["agility"]) or e.armor != int(d["armor"]) \
				or e.armor_pen != int(d["armor_pen"]) or e.aggro_range != float(d["aggro_range"]) \
				or absf(e.attack_range - float(d["attack_range"])) > 0.01:
			ok_stats = false
		var sid: String = e._enemy_sheet_id()
		var path: String = SpriteStorage.sheet_path(sid)
		if not ResourceLoader.exists(path):
			ok_sprites = false
			continue
		var tex: Texture2D = load(path) as Texture2D
		if tex == null:
			ok_sprites = false
			continue
		var meta_txt: String = FileAccess.get_file_as_string(SpriteStorage.meta_path(sid))
		var meta: Variant = JSON.parse_string(meta_txt)
		if not (meta is Dictionary):
			ok_sprites = false
			continue
		var cell: int = int(meta.get("cell", [0])[0])
		var want_cell: int = int(d.get("cell_px_game", 64))
		if cell != want_cell and not (sid == "enemy_brute" and cell == 80):
			ok_sprites = false
		if tex.get_width() != cell * 4 or tex.get_height() != cell * 8:
			ok_sprites = false
	_assert(ok_stats, "Stage A: all 24 types apply catalog stats")
	_assert(ok_sprites, "Stage A: all 24 sprites exist with 4x8 sheet of 64/96 cells (brute anchor 80)")
	_assert(TT.total_nodes(2) == 14 and TT.total_nodes(0) == 9, "Stage A: tree totals preserved")
	e.free()

func _test_p0_p1_world_sync() -> void:
	var G = load("res://scripts/goblin.gd")
	var E = load("res://scripts/enemy.gd")
	var M = load("res://scripts/main.gd")
	var Spawner = load("res://scripts/tactical/enemy_spawner.gd")
	var TT = load("res://scripts/talent_trees.gd")
	var Exp = load("res://scripts/expedition.gd")
	# Кривая опыта: ранние уровни как раньше, после 5 — квадратичный хвост.
	_assert(G.exp_curve(1) == 20 and G.exp_curve(5) == 80, "P1 exp curve: lvl 1-5 unchanged")
	_assert(G.exp_curve(6) == 97 and G.exp_curve(10) == 205 and G.exp_curve(16) == 487, "P1 exp curve: quadratic tail after lvl 5")
	# Все цены подняты + новые тиры 10-16.
	_assert(TT.gold_cost("peon_quick_learner") == 5 and TT.gold_cost("warrior_fierce") == 5, "P0 prices: early tier 2-3 = 5")
	_assert(TT.gold_cost("warrior_reckless") == 10 and TT.gold_cost("warrior_cleave") == 16, "P0 prices: tier 4-7 = 10/16")
	_assert(TT.gold_cost("warrior_bloodthirst") == 32 and TT.gold_cost("warrior_warlord") == 44, "P1 prices: tier 8-11 = 32/44")
	_assert(TT.gold_cost("warrior_cruel") == 60 and TT.gold_cost("warrior_berserk_rage") == 80, "P1 prices: tier 12+ = 60/80")
	_assert(TT.total_nodes(G.GoblinType.WARRIOR) == 14 and TT.total_nodes(G.GoblinType.GATHERER) == 13, "P1 tree: mastery branches added")
	var gw = G.new()
	gw.goblin_type = G.GoblinType.WARRIOR
	gw._apply_type_base_stats()
	gw.alive = true
	gw.level = 10
	gw.personal_gold = 100
	gw.talent_tree["warrior_cleave"] = true
	gw.talent_tree["warrior_retaliate"] = true
	_assert(gw.can_learn_tree_talent("warrior_warlord") == true and gw.learn_tree_talent("warrior_warlord") == true, "P1 tree: lvl 10 mastery node learnable")
	gw.level = 12
	gw.personal_gold = 100
	_assert(gw.can_learn_tree_talent("warrior_cruel") == true and gw.learn_tree_talent("warrior_cruel") == true, "P1 tree: lvl 12 mastery node learnable")
	_assert(absf(gw.tree_fx("siege_dmg_mult") - 0.25) < 0.001 and gw.tree_fx("crit_chance") > 0.0, "P1 tree: mastery effects aggregated")
	gw.free()
	# Пеонские узлы после эволюции остаются в снимке, но не дают бонусов.
	var gp = G.new()
	gp.goblin_type = G.GoblinType.PEON
	gp._apply_type_base_stats()
	gp.alive = true
	gp.talent_tree["peon_quick_learner"] = true
	_assert(absf(gp.tree_fx("exp_mult") - 0.25) < 0.001 and gp.tree_learned_count() == 1, "P0 peon nodes: active for peon")
	gp.goblin_type = G.GoblinType.WARRIOR
	_assert(absf(gp.tree_fx("exp_mult")) < 0.001 and gp.tree_learned_count() == 0, "P0 peon nodes: inactive after evolution")
	_assert(gp.tree_total_learned_count() == 1, "P0 peon nodes: kept in snapshot/state")
	gp.free()
	# Опыт за убийство делится между участниками, анти-оверлевел режет долю.
	var e1 = E.new()
	e1.enemy_type = E.EnemyType.RAT
	e1.level = 2
	e1.exp_reward = 100
	var k = G.new(); k.goblin_type = G.GoblinType.WARRIOR; k._apply_type_base_stats(); k.level = 2; k.exp_to_next = 99999
	var p = G.new(); p.goblin_type = G.GoblinType.WARRIOR; p._apply_type_base_stats(); p.level = 2; p.exp_to_next = 99999
	e1.attack_participants[p.get_instance_id()] = p
	e1._grant_death_exp(k)
	_assert(k.exp_points == 65 and p.exp_points == 35, "P0 xp split: killer 65%, participant 35%")
	e1.free()
	var e2 = E.new()
	e2.enemy_type = E.EnemyType.RAT
	e2.level = 2
	e2.exp_reward = 100
	k.exp_points = 0
	k.level = 12
	e2._grant_death_exp(k)
	_assert(k.exp_points <= 25 and k.exp_points >= 20, "P0 anti-overlevel: much higher goblin gets <=25% xp")
	e2.free()
	k.free(); p.free()
	# P0: статы врага за уровень, пассивный опыт, кап волн, давление, логова, стражи.
	var e3 = E.new()
	e3.enemy_type = E.EnemyType.RAT
	e3._apply_type_stats()
	e3.level = 1
	e3._recalc_stats()
	var hp1: int = e3.max_hp
	e3.level = 7
	e3._recalc_stats()
	_assert(e3.max_hp - hp1 == 20, "P0 enemy scale: multiplicative +5% HP/level")
	var m = M.new()
	m.world_pressure_level = 0
	e3.lair_id = -1
	e3.world = m
	var amt_rat: int = e3.passive_xp_amount()
	_assert(amt_rat > 1 and amt_rat == int(ceil(float(e3.exp_to_next) / e3._passive_ticks_per_level())), "P1 passive xp: amount scales with exp_to_next and tier")
	var r0: float = e3.passive_xp_rate()
	var amt0: int = e3.passive_xp_amount()
	m.world_pressure_level = 12
	var r12: float = e3.passive_xp_rate()
	_assert(r12 < r0 and e3.passive_xp_amount() == amt0, "P0 passive xp: pressure speeds interval, not amount")
	Spawner.configure(m, e3, 20)
	_assert(e3.level_cap == 6, "P0 wave level_cap: P12 allows level 6")
	m.world_pressure_level = 20
	Spawner.configure(m, e3, 20)
	_assert(e3.level_cap == 9, "P3 wave level_cap: P20 allows level 9")
	m.world_pressure_level = 40
	Spawner.configure(m, e3, 20)
	_assert(e3.level_cap == 12, "P3 wave level_cap: P40 capped at 12")
	m.world_pressure_level = 60
	Spawner.configure(m, e3, 20)
	_assert(e3.level_cap == 12, "P3 wave level_cap: P60 capped at 12")
	_assert(Spawner.wave_level_cap(5) == 2 and Spawner.wave_level_cap(15) == 7 and Spawner.wave_level_cap(17) == 8 and Spawner.wave_level_cap(24) == 10 and Spawner.wave_level_cap(30) == 12, "P3 wave cap curve: P5=2 P15=7 P17=8 P24=10 P30=12")
	_assert(absf(m.pressure_hp_mult(5) - 1.09) < 0.001 and absf(m.pressure_hp_mult(20) - 1.45) < 0.001, "P3 pressure multipliers: P20=1.45")
	_assert(absf(m.pressure_hp_mult(60) - 2.20) < 0.001, "P3 pressure multipliers: P60=2.20")
	_assert(absf(m.pressure_hp_mult(3) - 1.054) < 0.001 and absf(Spawner._pressure_dmg_mult(4) - 1.048) < 0.001, "P3 early game P<6 unchanged")
	_assert(absf(Spawner._pressure_dmg_mult(15) - 1.24) < 0.001 and absf(Spawner._pressure_dmg_mult(30) - 1.51) < 0.001, "P3 pressure dmg 1.8%/level с P6")
	var tm_early: Dictionary = Spawner.tier_pressure_mult(3, 6)
	var tm_mid: Dictionary = Spawner.tier_pressure_mult(3, 9)
	var tm_full: Dictionary = Spawner.tier_pressure_mult(3, 12)
	var tm_boss: Dictionary = Spawner.tier_pressure_mult(9, 20)
	_assert(absf(float(tm_early.get("hp", 0.0)) - 1.0) < 0.001 and absf(float(tm_early.get("dmg", 0.0)) - 1.0) < 0.001, "P3 tier mult: weight 0 at P6")
	_assert(absf(float(tm_mid.get("hp", 0.0)) - 1.175) < 0.001 and absf(float(tm_mid.get("dmg", 0.0)) - 1.075) < 0.001, "P3 tier mult: T3 half-weight at P9")
	_assert(absf(float(tm_full.get("hp", 0.0)) - 1.35) < 0.001 and absf(float(tm_full.get("dmg", 0.0)) - 1.15) < 0.001, "P3 tier mult: T3 full at P12")
	_assert(absf(float(tm_boss.get("hp", 0.0)) - 1.0) < 0.001 and absf(float(tm_boss.get("dmg", 0.0)) - 1.0) < 0.001, "P3 tier mult: bosses T7+ untouched")
	_assert(Exp.GUARD_MAX_LEVEL == 7, "P0 guards: max level 7")
	e3.level = 1
	e3.exp_points = 0
	e3.exp_to_next = 5
	e3.level_cap = 5
	e3.lair_id = 5
	var L = load("res://scripts/lair.gd")
	var lair = L.new()
	lair.lair_id = 5
	lair.world = m
	m.enemies.append(e3)
	lair.reinforce()
	_assert(e3.level == 1, "P0 lair reinforce: first tick only HP")
	lair.reinforce()
	_assert(e3.level >= 2, "P0 lair reinforce: second tick gives guards a level")
	# Обучение кампании (from_training=true): +1 уровень охране уже с первой ступени — как новым охранникам.
	e3.level = 1
	e3.exp_points = 0
	e3.exp_to_next = 5
	e3.level_cap = 5
	lair.reinforcement = 0
	lair.reinforce(true)
	_assert(e3.level == 2, "stage2: paid training step gives +1 guard level on first step")
	m.free(); e3.free(); lair.free()


func _test_pause_and_reward_split() -> void:
	var MainScript = load("res://scripts/main.gd")
	var G = load("res://scripts/goblin.gd")
	var m = MainScript.new()
	m.phase = MainScript.GamePhase.PLAYING
	_assert(m.is_sim_active() == true, "pause: sim active when playing")
	m._toggle_pause()
	_assert(m.paused == true and m.is_sim_active() == false, "pause: world simulation stops while paused")
	_assert(m.is_command_allowed() == true, "pause: commands/menus still allowed while paused")
	m._toggle_pause()
	_assert(m.paused == false and m.is_sim_active() == true, "pause: toggle resumes simulation")
	m.phase = MainScript.GamePhase.WON
	_assert(m.is_command_allowed() == false, "pause: commands blocked after game over")
	m.phase = MainScript.GamePhase.PLAYING
	# P1: деление награды между участниками (неравные доли с остатком)
	var g1 = G.new(); g1.goblin_name = "А"; g1.alive = true; g1._apply_type_base_stats()
	var g2 = G.new(); g2.goblin_name = "Б"; g2.alive = true; g2._apply_type_base_stats()
	g1.personal_gold = 0; g2.personal_gold = 0
	m._split_reward([g1, g2], 7, 4, "kill")
	_assert(g1.personal_gold == 4 and g2.personal_gold == 3, "reward: kill gold split among participants with remainder")
	_assert(g1.exp_points == 2 and g2.exp_points == 2, "reward: exp split among participants")
	# P1: флаг разведки делит награду между гоблинами в радиусе
	var g3 = G.new(); g3.goblin_name = "В"; g3.alive = true; g3._apply_type_base_stats()
	g1.global_position = Vector2(0, 0); g2.global_position = Vector2(100, 0); g3.global_position = Vector2(600, 0)
	g1.personal_gold = 0; g2.personal_gold = 0; g3.personal_gold = 0
	m.goblins = [g1, g2, g3]
	var n_paid: int = m.split_reward_near(Vector2.ZERO, 220.0, 10, 6, "explore")
	_assert(n_paid == 2, "reward: flag shares only with goblins within radius")
	_assert(g1.personal_gold == 5 and g2.personal_gold == 5 and g3.personal_gold == 0, "reward: flag gold split among nearby goblins")
	m.goblins = []
	g1.free(); g2.free(); g3.free(); m.free()


func _test_carrier_need_antideadlock() -> void:
	var G = load("res://scripts/goblin.gd")
	var K = load("res://scripts/king_stretcher.gd")
	var MainScript = load("res://scripts/main.gd")
	var m = MainScript.new()
	var k = K.new()
	m.king = k
	var a = G.new(); a.alive = true; a.state = G.State.CARRYING
	var b = G.new(); b.alive = true; b.state = G.State.CARRYING
	var c = G.new(); c.alive = true; c.state = G.State.CARRYING
	m.goblins = [a, b, c]
	m._update_king_carriers_needed()
	_assert(int(k.carriers_needed) == 3, "carrier deadlock: 3 available goblins -> need 3")
	var d = G.new(); d.alive = true; d.state = G.State.HEALING
	m.goblins = [a, b, c, d]
	m._update_king_carriers_needed()
	_assert(int(k.carriers_needed) == 3, "carrier deadlock: healing 4th goblin does not keep need at 4")
	d.state = G.State.WANDER
	m._update_king_carriers_needed()
	_assert(int(k.carriers_needed) == 4, "carrier deadlock: 4 available goblins -> need 4")
	a.free(); b.free(); c.free(); d.free(); k.free(); m.free()

func _test_king_survivability_p0() -> void:
	var K = load("res://scripts/king_stretcher.gd")
	var CampS = load("res://scripts/camp.gd")
	var MainScript = load("res://scripts/main.gd")
	# Стартовые HP короля применяются уже в _setup_king (а не только в _regenerate).
	_assert(int(MainScript.KING_BASE_HP) == 100, "P3 king: base HP constant is 100")
	var mi = MainScript.new()
	mi.map_width = 24
	mi.map_height = 18
	mi.start_seed = 12345
	mi._setup_map()
	mi._setup_king()
	_assert(mi.king != null and int(mi.king.max_hp) == 100 and int(mi.king.hp) == 100, "P3 king: initial setup applies 100 HP")
	mi.free()
	# Регистрация улучшений P0 и аддитивные телеметрические счётчики.
	var m = MainScript.new()
	for id: String in ["iron_frame", "repair_kit", "watchtower", "guardian_plate", "guardian_arrows"]:
		_assert(m.king_upgrades.has(id), "P0 king: upgrade registered: " + id)
		_assert(m.king_upgrades_order.has(id), "P0 king: upgrade in HUD order: " + id)
	_assert(int(m.king_upgrades["padded_litter"]["cost"]) == 45, "P1 king: padded_litter costs 45")
	_assert(int(m.king_upgrades["royal_coin_purse"]["cost"]) == 40, "P1 king: royal_coin_purse costs 40")
	_assert(int(m.king_upgrades["hearty_stew_pot"]["cost"]) == 60, "P1 king: hearty_stew_pot costs 60")
	_assert(int(m.king_upgrades["reinforced_straps"]["cost"]) == 80, "P1 king: reinforced_straps costs 80")
	_assert(int(m.king_upgrades["war_drum_skin"]["cost"]) == 75, "P1 king: war_drum_skin costs 75")
	_assert(int(m.king_upgrades["royal_banner"]["cost"]) == 200, "P1 king: royal_banner costs 200")
	_assert(int(m.king_upgrades["iron_frame"]["cost"]) == 80, "P1 king: iron_frame costs 80")
	_assert(int(m.king_upgrades["repair_kit"]["cost"]) == 95, "P1 king: repair_kit costs 95")
	_assert(int(m.king_upgrades["watchtower"]["cost"]) == 180, "P1 king: watchtower costs 180")
	_assert(int(m.king_upgrades["guardian_plate"]["cost"]) == 150, "P1 king: guardian_plate costs 150")
	_assert(int(m.king_upgrades["guardian_arrows"]["cost"]) == 210, "P1 king: guardian_arrows costs 210")
	var king_base_total: int = 0
	for id: String in ["padded_litter", "royal_coin_purse", "hearty_stew_pot", "reinforced_straps", "war_drum_skin", "royal_banner", "iron_frame", "repair_kit", "watchtower", "guardian_plate", "guardian_arrows"]:
		king_base_total += int(m.king_upgrades[id]["cost"])
	_assert(king_base_total == 1215, "P1 king: base upgrade table total is 1215")
	var patents_total: int = int(m.king_upgrades["trade_charter"]["cost"]) + int(m.king_upgrades["apothecary_patent"]["cost"]) + int(m.king_upgrades["forge_patent"]["cost"]) + int(m.king_upgrades["royal_warrant"]["cost"])
	_assert(patents_total == 2550, "shop: patents base total is 2550")
	m.world_pressure_level = 0
	_assert(not m._can_buy_king_upgrade("trade_charter"), "shop: trade_charter blocked below P8 even with gold")
	m.economy.earn(1000)
	m.world_pressure_level = 8
	_assert(m._can_buy_king_upgrade("trade_charter"), "shop: trade_charter available at P8")
	m.world_pressure_level = 0
	_assert(m.king_upgrade_cost("iron_frame") == 80, "P1 king: P0 cost equals base")
	m.world_pressure_level = 10
	_assert(m.king_upgrade_cost("iron_frame") == 80, "P1 king: P10 cost equals base")
	m.world_pressure_level = 20
	_assert(m.king_upgrade_cost("iron_frame") == 112, "P1 king: P20 cost x1.4")
	m.world_pressure_level = 35
	_assert(m.king_upgrade_cost("iron_frame") == 160, "P1 king: P35 cost x2.0")
	m.world_pressure_level = 60
	_assert(m.king_upgrade_cost("iron_frame") == 200, "P1 king: P60 cost caps at x2.5")
	m.world_pressure_level = 0
	_assert((m.king_upgrades["iron_frame"]["prereq"] as Array).has("padded_litter"), "P0 king: iron_frame requires padded_litter")
	_assert((m.king_upgrades["repair_kit"]["prereq"] as Array).has("iron_frame"), "P0 king: repair_kit requires iron_frame")
	_assert((m.king_upgrades["watchtower"]["prereq"] as Array).has("iron_frame"), "P0 king: watchtower requires iron_frame")
	_assert((m.king_upgrades["guardian_plate"]["prereq"] as Array).has("watchtower"), "P0 king: guardian_plate requires watchtower")
	_assert((m.king_upgrades["guardian_arrows"]["prereq"] as Array).has("watchtower"), "P0 king: guardian_arrows requires watchtower")
	for key: String in ["iron_frame_blocked", "repair_kit_regen_under_fire", "watchtower_spawned", "watchtower_shots_fired", "watchtower_damage_dealt", "watchtower_destroyed", "watchtower_kills", "guardian_spawned", "guardian_destroyed", "guardian_respawned", "guardian_shots", "guardian_damage_dealt", "guardian_damage_taken", "guardian_teleported", "guardian_kills"]:
		_assert(m.sim_stats.has(key), "P0 king: sim_stats has additive counter " + key)
	m.free()
	# iron_frame: -25% входящего урона и счётчик предотвращённого урона.
	var stub = StubWorld.new()
	var king = K.new()
	king.max_hp = 100
	king.hp = 100
	stub.add_child(king)
	stub.king = king
	king.take_damage(8)
	_assert(king.hp == 92, "P0 king: damage without iron_frame is full")
	stub.king_upgrades.append("iron_frame")
	king.take_damage(8)
	_assert(king.hp == 86, "P0 king: iron_frame reduces incoming damage by 25% (8 -> 6)")
	_assert(int(stub.stats.get("iron_frame_blocked", 0)) == 2, "P0 king: iron_frame_blocked counts prevented damage")
	_assert(int(stub.stats.get("king_damage_taken", 0)) == 14, "P0 king: king_damage_taken counts reduced damage")
	king.take_damage(1)
	_assert(king.hp == 85, "P0 king: iron_frame never reduces hit below 1")
	# Страж короны: покупается один раз, сразу появляется у короля, не зависит от стоянки; усиления применяются.
	var MapGenTw = load("res://scripts/map_generator.gd")
	var mt = MainScript.new()
	var mt_map = MapGenTw.new()
	mt_map.map_width = 24
	mt_map.map_height = 18
	mt_map.map_seed = 4242
	mt_map.generate()
	mt.map = mt_map
	var mtk = K.new()
	mtk.global_position = mt_map.grid_to_world(mt_map.start_cell) + Vector2(16, 16)
	mtk.has_target = false
	mt.add_child(mtk)
	mt.king = mtk
	mt.owned_king_upgrades["padded_litter"] = true
	mt.owned_king_upgrades["iron_frame"] = true
	mt.gold = 1000
	mt._buy_king_upgrade("watchtower")
	_assert(mt.has_king_upgrade("watchtower"), "guardian: upgrade purchased and owned")
	_assert(mt.guardian != null and is_instance_valid(mt.guardian), "guardian: spawns immediately on purchase without camp")
	var mg = mt.guardian
	_assert(mg.is_watchtower == true and mg.is_guardian == true, "guardian: flagged for kill credit")
	_assert(mg.max_hp == 80 and mg.hp == 80 and mg.attack_damage == 5 and absf(mg.attack_range - 220.0) < 0.01 and absf(mg.attack_cooldown - 1.1) < 0.01, "guardian: base stats 80hp/5dmg/220px/1.1s")
	_assert(mg.global_position.distance_to(mtk.global_position) <= 130.0, "guardian: spawns near king")
	_assert(int(mt.sim_stats.get("guardian_spawned", 0)) == 1 and int(mt.sim_stats.get("watchtower_spawned", 0)) == 1, "guardian: spawn counters increment")
	mt._buy_king_upgrade("guardian_plate")
	_assert(mg.max_hp == 100 and mg.hp == 100 and mg.armor == 1 and absf(mg.respawn_time - 15.0) < 0.01, "guardian: plate +20 hp, +1 armor, respawn 15")
	mt._buy_king_upgrade("guardian_arrows")
	_assert(mg.attack_damage == 7 and absf(mg.attack_range - 250.0) < 0.01 and absf(mg.attack_cooldown - 0.935) < 0.01, "guardian: arrows +2 dmg, +30 range, cd x0.85")
	mt.free()
	mt_map.free()

	# repair_kit: реген под атакой на 50% скорости (интервал 2с -> 4с).
	stub.king_upgrades.append("repair_kit")
	king.hp = 50
	king.under_attack_timer = 10.0
	king._regen_timer = 2.0
	king._process(0.1)
	_assert(king.hp == 50, "P0 king: repair_kit does not heal instantly")
	for _i in range(45):
		king._process(0.1)
	_assert(king.hp == 52, "P0 king: repair_kit heals under attack at half rate")
	_assert(int(stub.stats.get("repair_kit_regen_under_fire", 0)) == 2, "P0 king: repair_kit_regen_under_fire counts healed hp")
	stub.king_upgrades.erase("repair_kit")
	king.hp = 50
	king.under_attack_timer = 10.0
	king._regen_timer = 0.0
	for _i in range(60):
		king._process(0.1)
	_assert(king.hp == 50, "P0 king: no regen under attack without repair_kit")
	king.free()
	stub.free()
	# Страж: приоритет raider/hunts_king, 5 урона, игнор крыс стоянки/карателей/жителей/нейтралов, пауза, смерть и респавн.
	var WatchS = load("res://scripts/watchtower.gd")
	var stub2 = StubWorld.new()
	stub2.king_upgrades.append("watchtower")
	var kwood = StubKing.new()
	kwood.global_position = Vector2(500, 500)
	stub2.add_child(kwood)
	stub2.king = kwood
	var tw = WatchS.new()
	stub2.add_child(tw)
	tw.setup(stub2, null, null, Vector2(500, 500))
	stub2.guardian_ref = tw
	var raider = DummyTowerEnemy.new()
	raider.name = "Рейдер"
	raider.role = "raider"
	raider.global_position = Vector2(700, 500)
	var normal_enemy = DummyTowerEnemy.new()
	normal_enemy.name = "Обычный враг"
	normal_enemy.global_position = Vector2(590, 500)
	var camp_rat = DummyTowerEnemy.new()
	camp_rat.name = "Крыса стоянки"
	camp_rat.is_camp_vermin = true
	camp_rat.global_position = Vector2(540, 500)
	var punitive = DummyTowerEnemy.new()
	punitive.name = "Каратель"
	punitive.is_punitive = true
	punitive.global_position = Vector2(530, 500)
	var villager = DummyTowerEnemy.new()
	villager.name = "Житель"
	villager.is_villager = true
	villager.global_position = Vector2(550, 500)
	var neutral = DummyTowerEnemy.new()
	neutral.name = "Кабан"
	neutral.neutral = true
	neutral.global_position = Vector2(560, 500)
	stub2.enemies_list = [raider, normal_enemy, camp_rat, punitive, villager, neutral]
	tw._process(0.1)
	_assert(raider.hp == 15, "guardian: prioritizes raider and deals 5 damage")
	_assert(raider.last_attacker == tw, "guardian: attacker reference passed to enemy")
	_assert(normal_enemy.hp == 20 and camp_rat.hp == 20 and punitive.hp == 20 and villager.hp == 20 and neutral.hp == 20, "guardian: ignores non-priority/camp rat/punitive/villager/neutral")
	_assert(int(stub2.stats.get("guardian_shots", 0)) == 1 and int(stub2.stats.get("watchtower_shots_fired", 0)) == 1, "guardian: shots counters")
	_assert(int(stub2.stats.get("guardian_damage_dealt", 0)) == 5 and int(stub2.stats.get("watchtower_damage_dealt", 0)) == 5, "guardian: damage_dealt counters")
	tw._process(0.5)
	_assert(int(stub2.stats.get("guardian_shots", 0)) == 1, "guardian: cooldown blocks early second shot")
	tw._process(0.8)
	_assert(int(stub2.stats.get("guardian_shots", 0)) == 2, "guardian: shoots again after 1.1s cooldown")
	stub2.sim_active = false
	tw._attack_cd = 0.0
	tw._process(0.1)
	_assert(int(stub2.stats.get("guardian_shots", 0)) == 2, "guardian: does not shoot while paused")
	tw._respawn_timer = 2.0
	tw.alive = false
	tw._process(30.0)
	_assert(not tw.alive, "guardian: respawn timer does not run while paused")
	tw.alive = true
	tw._respawn_timer = 0.0
	stub2.sim_active = true
	raider.hp = 1
	tw._attack_cd = 0.0
	tw._process(0.1)
	tw._attack_cd = 0.0
	tw._scan_cd = 0.0
	tw._process(0.25)
	_assert(normal_enemy.hp < 20, "guardian: switches to nearest regular enemy after raider dies")
	_assert(camp_rat.hp == 20 and punitive.hp == 20 and villager.hp == 20 and neutral.hp == 20, "guardian: never targets excluded categories")
	tw.take_damage(30)
	_assert(tw.hp == 50 and tw.alive, "guardian: takes damage")
	tw.take_damage(80)
	_assert(tw.hp == 0 and not tw.alive, "guardian: destroyed at 0 hp")
	_assert(int(stub2.stats.get("guardian_destroyed", 0)) == 1 and int(stub2.stats.get("watchtower_destroyed", 0)) == 1, "guardian: destroyed counters")
	tw._process(21.0)
	_assert(not tw.alive, "guardian: still dead before respawn time")
	tw._process(1.5)
	_assert(tw.alive and tw.hp == 80, "guardian: respawns after 22s near king")
	_assert(int(stub2.stats.get("guardian_respawned", 0)) == 1, "guardian: respawn counter")
	# Стоянка больше не создаёт башню.
	var stub3 = StubWorld.new()
	stub3.king_upgrades.append("watchtower")
	var camp2 = CampS.new()
	camp2.position = Vector2(100, 100)
	camp2.global_position = Vector2(100, 100)
	camp2.anchor = Vector2(100, 100)
	camp2.camp_id = 43
	camp2.world = stub3
	camp2.map = null
	camp2.rng.seed = 7
	camp2._place_tents()
	camp2._place_piles()
	camp2.tick(20.0)
	_assert(camp2.get("watchtower") == null, "guardian: camp no longer spawns watchtower")
	_assert(not ("watchtower" in CampS.get_config_all()), "guardian: camp config has no legacy watchtower keys")
	camp2.free()
	stub2.free(); stub3.free()
	raider.free(); normal_enemy.free(); camp_rat.free(); punitive.free(); villager.free(); neutral.free()


func _test_survival_and_waves_p0() -> void:
	var G = load("res://scripts/goblin.gd")
	var EnemyS = load("res://scripts/enemy.gd")
	var ECat = load("res://scripts/enemy_catalog.gd")
	var Exp = load("res://scripts/expedition.gd")
	var MainScript = load("res://scripts/main.gd")
	# 1) Константы выживаемости/групповой защиты.
	_assert(G.MAX_ALLY_COUNT == 6, "P0 survival: MAX_ALLY_COUNT=6")
	_assert(absf(G.ALLY_JOIN_RADIUS - 220.0) < 0.01, "P0 survival: ALLY_JOIN_RADIUS=220")
	_assert(absf(G.ALLY_MIN_HP_RATIO - 0.25) < 0.01, "P0 survival: ALLY_MIN_HP_RATIO=0.25")
	_assert(absf(G.FLEE_HP_RATIO - 0.25) < 0.01, "P0 survival: FLEE_HP_RATIO=0.25")
	_assert(absf(G.FLEE_BURST_RATIO - 0.40) < 0.01, "P0 survival: FLEE_BURST_RATIO=0.40")
	_assert(absf(G.FLEE_SPEED_MULT - 1.50) < 0.01, "P0 survival: FLEE_SPEED_MULT=1.50")
	_assert(absf(G.CHASE_SAFE_RADIUS - 160.0) < 0.01, "P0 survival: CHASE_SAFE_RADIUS=160")
	_assert(absf(G.KING_DANGER_RADIUS - 240.0) < 0.01, "P0 survival: KING_DANGER_RADIUS=240")

	# 2) Носильщик держится на носилках при 22–30% HP, пока король может ехать.
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.alive = true
	g.personality = "normal"
	g._morale = 1.0
	g._burst_damage = 0.0
	g.hp = 24
	g.max_hp = 100
	var cking = StubCarryKing.new()
	cking.global_position = Vector2(100, 100)
	var cstub = StubWorld.new()
	cstub.king = cking
	g.world = cstub
	g.king = cking
	g.state = G.State.CARRYING
	cking.can_move_ok = true
	_assert(g._should_flee() == false, "P0 carrier: holds stretcher at 24% while king can move")
	cking.can_move_ok = false
	_assert(g._should_flee() == true, "P0 carrier: flees at 24% when king cannot move")
	cking.can_move_ok = true
	# Грейс 1.5с без цели, затем DETACH no_target.
	g.state = G.State.CARRYING
	g.hp = 100
	cking.has_target = false
	g.map = StraightLineMap.new()
	g._carry_no_target_time = 0.0
	g._decide()
	_assert(int(g.state) == int(G.State.CARRYING) and cking.detached == false, "P0 carrier: 1.5s grace keeps carrier attached without target")
	g._carry_no_target_time = 4.6
	g._decide()
	_assert(cking.detached == true and int(g.state) != int(G.State.CARRYING), "P0 carrier: detaches after no-target grace expires")
	g.map = null

	# 3) no_flee_low держит только в бою/опасности, а не вне боя.
	g.goblin_type = G.GoblinType.WARRIOR
	g._apply_type_base_stats()
	g.personality = "normal"
	g.talent_tree["warrior_unbreakable"] = true
	g.state = G.State.IDLE
	g.hp = 15
	g.max_hp = 100
	g._morale = 1.0
	g._burst_damage = 0.0
	g._flee_exit_cooldown = 0.0
	cking.under_attack_timer = 0.0
	cstub.enemies_list = []
	_assert(g._should_flee() == true, "P0 no_flee_low: does not block healing-flee outside combat")
	g.state = G.State.ATTACKING
	_assert(g._should_flee() == false, "P0 no_flee_low: holds while attacking")
	g.talent_tree.clear()
	g.state = G.State.IDLE

	# 4) _free_for_self: GUARDING блокирует только при активном escort.
	g.hp = 100
	g.state = G.State.GUARDING
	cking.has_target = true
	cking.can_move_ok = true
	_assert(g._should_escort_king() == true and g._free_for_self() == false, "P0 escort: GUARDING blocks self-actions while escorting")
	cking.has_target = false
	_assert(g._should_escort_king() == false and g._free_for_self() == true, "P0 escort: GUARDING does not block when escort inactive")
	g.state = G.State.IDLE
	g.free()

	# 5) Экспедиция: _enemies_near игнорирует RETURN_HOME/RETREAT/SLEEP.
	var estub = StubWorld.new()
	var exp = Exp.new()
	exp.world = estub
	var es = StubExpEnemy.new()
	es.global_position = Vector2(10, 10)
	estub.enemies_list = [es]
	es.state = int(EnemyS.EnemyState.RETURN_HOME)
	_assert(exp._enemies_near(Vector2.ZERO, 150.0) == 0, "P0 exp: RETURN_HOME ignored by channel threat check")
	es.state = int(EnemyS.EnemyState.RETREAT)
	_assert(exp._enemies_near(Vector2.ZERO, 150.0) == 0, "P0 exp: RETREAT ignored by channel threat check")
	es.state = int(EnemyS.EnemyState.SLEEP)
	_assert(exp._enemies_near(Vector2.ZERO, 150.0) == 0, "P0 exp: SLEEP ignored by channel threat check")
	es.state = int(EnemyS.EnemyState.CHASE)
	_assert(exp._enemies_near(Vector2.ZERO, 150.0) == 1, "P0 exp: active CHASE enemy still blocks channel")
	es.state = int(EnemyS.EnemyState.SLEEP)
	es.role = "guard"
	_assert(exp._enemies_near(Vector2.ZERO, 150.0) == 1, "guards fix: sleeping cage guard still blocks channel")
	es.role = "stray"
	es.state = int(EnemyS.EnemyState.RETURN_HOME)
	es.home_pos = Vector2(40, 0)
	_assert(exp._enemies_near(Vector2.ZERO, 150.0) == 1, "guards fix: RETURN_HOME enemy whose home is near still blocks channel")
	es.home_pos = Vector2(900, 0)
	_assert(exp._enemies_near(Vector2.ZERO, 150.0) == 0, "guards fix: RETURN_HOME enemy with far home is ignored")
	estub.enemies_list = []
	es.free()

	# 5b) ИИ стражей: не спят, держат караул, громила-страж бьёт ближайшего гоблина, а не короля.
	var gbrute = EnemyS.new()
	gbrute.enemy_type = EnemyS.EnemyType.BRUTE
	gbrute.role = "guard"
	_assert(int(gbrute._default_idle_state()) == int(EnemyS.EnemyState.GUARD), "guards fix: brute guard default idle is GUARD (never SLEEP)")
	gbrute.free()
	var gexp = EnemyS.new()
	gexp.enemy_type = EnemyS.EnemyType.BRUTE
	gexp.role = "guard"
	var gmap = StraightLineMap.new()
	var gking = StubKing.new()
	gking.global_position = Vector2(104, 100)
	var gw = StubWorld.new()
	var gg = G.new()
	gg.goblin_name = "Ближний"
	gg.alive = true
	gg.level = 1
	gg.global_position = Vector2(150, 100)
	gw.goblins_list = [gg]
	gw.king = gking
	var no_patrol_g: Array[Vector2] = []
	gexp.setup(gmap, gking, gw, Vector2(100, 100), no_patrol_g)
	gexp.global_position = Vector2(100, 100)
	gexp.state = EnemyS.EnemyState.GUARD
	var sensed: Node2D = gexp._sense_target()
	_assert(sensed == gg, "guards fix: brute guard targets nearest goblin instead of king")
	gexp.role = "stray"
	var sensed2: Node2D = gexp._sense_target()
	_assert(sensed2 == gking, "guards fix: ordinary brute still prefers king")
	gexp.free(); gg.free(); gking.free(); gw.free(); gmap.free()

	# 6) Экспедиция: пачка стражей клетки сильнее среднего уровня отряда; события ключа/пленника содержат by/by_id.
	var gstub = StubWorld.new()
	gstub.make_enemy_on_spawn = true
	gstub.map = StubBiomeMap.new()
	exp.world = gstub
	var squad_lvl1 = G.new()
	squad_lvl1.alive = true
	squad_lvl1.level = 1
	var squad_lvl3 = G.new()
	squad_lvl3.alive = true
	squad_lvl3.level = 3
	gstub.goblins_list = [squad_lvl1, squad_lvl3] # средний 2.0 -> стражи 3 уровня
	exp.cages = [{"pos": Vector2(100, 100), "taken": false, "channel": 0.0, "by": null},
		{"pos": Vector2(300, 100), "taken": false, "channel": 0.0, "by": null},
		{"pos": Vector2(500, 100), "taken": false, "channel": 0.0, "by": null}]
	exp._spawn_guards()
	_assert(gstub.spawned_homes.size() == 11, "stageC guards: packs 3/4/4 guards for 3 cages by biome (11)")
	var all_guard: bool = true
	for sh: Variant in gstub.spawned_homes:
		if str((sh as Dictionary).get("role", "")) != "guard":
			all_guard = false
	_assert(all_guard, "guards fix: cage guards spawned with role=guard")
	_assert(int(gstub.spawned_homes[0]["type"]) == int(EnemyS.EnemyType.RAT) and int(gstub.spawned_homes[1]["type"]) == int(EnemyS.EnemyType.FIELD_HARRIER) and int(gstub.spawned_homes[2]["type"]) == int(EnemyS.EnemyType.ARCHER), "stageC guards: meadow cage is rat+field_harrier+archer (3)")
	_assert(int(gstub.spawned_homes[3]["type"]) == int(EnemyS.EnemyType.RAT) and int(gstub.spawned_homes[4]["type"]) == int(EnemyS.EnemyType.FOREST_SPIDER) and int(gstub.spawned_homes[5]["type"]) == int(EnemyS.EnemyType.BONE_SLIME) and int(gstub.spawned_homes[6]["type"]) == int(EnemyS.EnemyType.ARCHER), "stageC guards: dark_forest cage is rat+forest_spider+bone_slime+archer (4)")
	_assert(int(gstub.spawned_homes[7]["type"]) == int(EnemyS.EnemyType.RAT) and int(gstub.spawned_homes[8]["type"]) == int(EnemyS.EnemyType.DROWNED_ONE) and int(gstub.spawned_homes[9]["type"]) == int(EnemyS.EnemyType.FOREST_SPIDER) and int(gstub.spawned_homes[10]["type"]) == int(EnemyS.EnemyType.ARCHER), "stageC guards: bog cage is rat+drowned_one+forest_spider+archer (4)")
	var guard_lvls_ok: bool = gstub.spawned_enemies.size() == 11
	for ge9: Variant in gstub.spawned_enemies:
		if int(ge9.level) != 3 or int(ge9.hp) != int(ge9.max_hp):
			guard_lvls_ok = false
	_assert(guard_lvls_ok, "guards fix: guard pack level = ceil(squad avg level)+1 (2.0 -> 3) and full HP")
	# Динамическая подстройка: пока отряд рядом с клеткой (в 350 px), уровень не меняется (без хила в бою).
	squad_lvl1.level = 5
	squad_lvl3.level = 5
	squad_lvl1.global_position = Vector2(300, 100)
	exp._guard_scale_timer = 0.0
	exp._update_guard_pack(0.1)
	var frozen_ok: bool = gstub.spawned_enemies.size() == 11
	for ge10: Variant in gstub.spawned_enemies:
		if int(ge10.level) != 3:
			frozen_ok = false
	_assert(frozen_ok, "guards fix: no mid-fight rescale/heal while squad is within 350px of cage")
	# Отряд ушёл далеко -> стражи подтягиваются к ceil(avg)+1 с капом 7.
	squad_lvl1.global_position = Vector2(6000, 6000)
	squad_lvl3.global_position = Vector2(6200, 6000)
	exp._guard_scale_timer = 0.0
	exp._update_guard_pack(0.1)
	var scaled_ok: bool = gstub.spawned_enemies.size() == 11
	for ge11: Variant in gstub.spawned_enemies:
		if int(ge11.level) != 6:
			scaled_ok = false
	_assert(scaled_ok, "guards fix: guards rescale to ceil(avg)+1 with cap 7 when squad is away")
	squad_lvl1.level = 1
	squad_lvl3.level = 3
	squad_lvl1.global_position = Vector2.ZERO
	squad_lvl3.global_position = Vector2.ZERO
	gstub.spawned_homes.clear()
	gstub.spawned_enemies.clear()
	# Стражи ключей: состав по биому (луг/тёмный лес/топь), уровень выше среднего.
	gstub.goblins_list = [squad_lvl1, squad_lvl3]
	exp.key_points = [{"pos": Vector2(120, 320), "taken": false}, {"pos": Vector2(320, 320), "taken": false}, {"pos": Vector2(520, 320), "taken": false}]
	exp._spawn_key_guards()
	_assert(gstub.spawned_homes.size() == 11, "stageC guards: key guard packs 3/4/4 by biome (11 for 3 keys)")
	_assert(int(gstub.spawned_homes[0]["type"]) == int(EnemyS.EnemyType.RAT) and int(gstub.spawned_homes[1]["type"]) == int(EnemyS.EnemyType.FIELD_HARRIER) and int(gstub.spawned_homes[2]["type"]) == int(EnemyS.EnemyType.ARCHER), "stageC guards: meadow key guards are rat+field_harrier+archer")
	_assert(int(gstub.spawned_homes[3]["type"]) == int(EnemyS.EnemyType.RAT) and int(gstub.spawned_homes[4]["type"]) == int(EnemyS.EnemyType.MUSHROOM_SPROUT) and int(gstub.spawned_homes[5]["type"]) == int(EnemyS.EnemyType.FOREST_SPIDER) and int(gstub.spawned_homes[6]["type"]) == int(EnemyS.EnemyType.ARCHER), "stageC guards: dark_forest key guards are rat+mushroom_sprout+forest_spider+archer")
	_assert(int(gstub.spawned_homes[7]["type"]) == int(EnemyS.EnemyType.RAT) and int(gstub.spawned_homes[8]["type"]) == int(EnemyS.EnemyType.DROWNED_ONE) and int(gstub.spawned_homes[9]["type"]) == int(EnemyS.EnemyType.MUSHROOM_SPROUT) and int(gstub.spawned_homes[10]["type"]) == int(EnemyS.EnemyType.ARCHER), "stageC guards: bog key guards are rat+drowned_one+mushroom_sprout+archer")
	var key_lvl_ok: bool = gstub.spawned_enemies.size() == 11
	for ge12: Variant in gstub.spawned_enemies:
		if int(ge12.level) != 3 or str(ge12.role) != "guard":
			key_lvl_ok = false
	_assert(key_lvl_ok, "guards fix: key guards are role=guard and level ceil(avg)+1 (2 -> 3)")
	gstub.spawned_homes.clear()
	gstub.spawned_enemies.clear()
	gstub.goblins_list = [squad_lvl1]
	gstub.spawned_homes.clear()
	exp.key_points = [{"pos": Vector2(40, 40), "taken": false}]
	exp.required_keys = 3
	var kg = G.new()
	kg.goblin_name = "Ключник"
	kg._apply_type_base_stats()
	exp._collect_key(0, kg)
	var has_by: bool = false
	for ev: Variant in gstub.world_events:
		if str((ev as Dictionary).get("event", "")) == "key_fragment_collected":
			var meta: Dictionary = (ev as Dictionary).get("meta", {})
			if str(meta.get("by", "")) == "Ключник" and str(meta.get("by_id", "")) != "":
				has_by = true
	_assert(has_by, "P0 exp: key_fragment_collected event records by/by_id")
	exp._rng.seed = 4242
	exp.cages = [{"pos": Vector2(70, 70), "taken": false, "channel": 5.0, "by": kg}]
	exp.required_rescues = 2
	gstub.goblins_list = [kg]
	gstub.spawned_goblin_types.clear()
	exp._rescue_cage(0)
	var has_rby: bool = false
	for ev2: Variant in gstub.world_events:
		if str((ev2 as Dictionary).get("event", "")) == "goblin_rescued":
			var meta2: Dictionary = (ev2 as Dictionary).get("meta", {})
			if str(meta2.get("by", "")) == "Ключник" and str(meta2.get("by_id", "")) != "" and str(meta2.get("type", "")) != "":
				has_rby = true
	_assert(has_rby, "P0 exp: goblin_rescued event records by/by_id/type")
	_assert(gstub.spawned_goblin_types.size() == 1 and int(gstub.spawned_goblin_types[0]) >= 0 and int(gstub.spawned_goblin_types[0]) <= 5, "prisoner fix: rescued goblin spawned with a valid profession type")
	# Случайная профессия: за 40 освобождений встречается не только пеон.
	var seen_types: Dictionary = {}
	for ri in range(40):
		exp.cages = [{"pos": Vector2(70, 70), "taken": false, "channel": 5.0, "by": kg}]
		exp._rescue_cage(0)
		var last_t: int = int(gstub.spawned_goblin_types[gstub.spawned_goblin_types.size() - 1])
		seen_types[last_t] = true
	_assert(seen_types.size() >= 3 and not (seen_types.size() == 1 and seen_types.has(0)), "prisoner fix: rescued professions are randomized (not only peon)")
	exp.free()
	kg.free()
	squad_lvl1.free()
	squad_lvl3.free()
	if gstub.map != null and is_instance_valid(gstub.map):
		gstub.map.free()
	gstub.free()

	# 7) Страж (guard) не мигрирует/не уходит в падальщики.
	var guard = EnemyS.new()
	guard.enemy_type = EnemyS.EnemyType.ROAD_RAIDER
	guard.role = "guard"
	guard.lair_id = -1
	guard.map = StraightLineMap.new()
	guard.home_pos = Vector2(330, 330)
	guard._migrate_home()
	_assert(guard.home_pos == Vector2(330, 330), "P0 guard: does not migrate home")
	_assert(guard._pick_life_substate() == "idle_none", "P0 guard: melee guard has no scavenge/hoard life substate")
	guard.enemy_type = EnemyS.EnemyType.ARCHER
	_assert(guard._pick_life_substate() == "train", "P0 guard: archer guard trains")
	guard._start_life_substate("hoard")
	_assert(guard.life_substate != "hoard" and guard.life_substate != "scavenge", "P0 guard: hoard/scavenge life substate blocked")
	guard.free()

	# 8) Лимит активных вылазок логова: ≤2 (promote), ≤3 (revenge).
	var m = MainScript.new()
	var slair = StubSallyLair.new()
	slair.bound = 0
	var squad: Array = []
	for _i in range(8):
		var en = EnemyS.new()
		en.lair_id = 7
		en.role = "resident"
		en.alive = true
		en.enemy_type = EnemyS.EnemyType.RAT
		en.state = EnemyS.EnemyState.HOME_IDLE
		m.add_child(en)
		squad.append(en)
	m.enemies = squad
	var ok1: bool = m.promote_lair_sally(slair, 0, "promote")
	var active1: int = 0
	for en2: Variant in squad:
		if str(en2.role) == "sally":
			active1 += 1
	_assert(ok1 == true and active1 == 2, "P0 sally: promote spawns at most 2 active sallies")
	var ok2: bool = m.promote_lair_sally(slair, 0, "promote")
	_assert(ok2 == false, "P0 sally: promote blocked while 2 active sallies exist")
	slair.bound = 6
	var ok3: bool = m.promote_lair_sally(slair, 0, "revenge")
	var active2: int = 0
	for en3: Variant in squad:
		if str(en3.role) == "sally":
			active2 += 1
	_assert(ok3 == true and active2 == 3, "P0 sally: revenge may add a third active sally")
	var ok4: bool = m.promote_lair_sally(slair, 0, "revenge")
	_assert(ok4 == false, "P0 sally: revenge capped at 3 active sallies")
	m.free()
	slair.free()

	# 9) Волна давления: размер 3+уровень/2 (clamp 3..7), охотники ≤ ceil(40%) и ≤3, лучников ≤2.
	var K = load("res://scripts/king_stretcher.gd")
	var MapGen = load("res://scripts/map_generator.gd")
	var mw = MainScript.new()
	var pmap = MapGen.new()
	pmap.map_width = 24
	pmap.map_height = 18
	pmap.map_seed = 12345
	pmap.generate()
	mw.map = pmap
	var k = K.new()
	var rc0: Vector2i = pmap.route_cells[pmap.route_cells.size() / 2]
	k.global_position = pmap.grid_to_world(rc0) + Vector2(pmap.tile_size / 2.0, pmap.tile_size / 2.0)
	k.has_target = false
	mw.king = k
	mw.world_pressure_level = 0
	mw._spawn_pressure_wave()
	_assert(mw.enemies.size() == 5, "P5 wave: pressure 0 wave size is 5")
	var hun0: int = 0
	var rng0: int = 0
	var bad_role: bool = false
	for e0: Variant in mw.enemies:
		if bool(e0.hunts_king): hun0 += 1
		if ECat.is_ranged_type(int(e0.enemy_type)): rng0 += 1
		if str(e0.role) != "raider": bad_role = true
	_assert(hun0 == 5 and hun0 <= int(ceil(5.0 * 1.0)), "P5 wave: level0 all enemies are hunters")
	_assert(rng0 <= 3 and not bad_role, "P3 wave: level0 ranged <=3 and all marked raider")
	mw.free()
	k.free()
	pmap.free()
	var mw2 = MainScript.new()
	var pmap2 = MapGen.new()
	pmap2.map_width = 24
	pmap2.map_height = 18
	pmap2.map_seed = 54321
	pmap2.generate()
	mw2.map = pmap2
	var k2 = K.new()
	var rc2: Vector2i = pmap2.route_cells[pmap2.route_cells.size() / 2]
	k2.global_position = pmap2.grid_to_world(rc2) + Vector2(pmap2.tile_size / 2.0, pmap2.tile_size / 2.0)
	k2.has_target = false
	mw2.king = k2
	mw2.world_pressure_level = 6
	mw2._spawn_pressure_wave()
	_assert(mw2.enemies.size() == 9, "P5 wave: pressure 6 wave size is 9")
	var hun6: int = 0
	var rng6: int = 0
	var archers_hunt: bool = true
	for e6: Variant in mw2.enemies:
		if bool(e6.hunts_king): hun6 += 1
		# H7: кап считается по всем дальним типам, не только ARCHER.
		if ECat.is_ranged_type(int(e6.enemy_type)):
			rng6 += 1
		if int(e6.enemy_type) == int(EnemyS.EnemyType.ARCHER) and not bool(e6.hunts_king):
			archers_hunt = false
	_assert(hun6 <= 9 and hun6 <= int(ceil(9.0 * 1.0)), "P5 wave: hunters <= 9")
	_assert(rng6 <= 3 and archers_hunt, "P3 wave: ranged cap 3 and archers are hunters")
	_assert(int(mw2.sim_stats.get("pressure_wave_enemies", 0)) == 9, "P5 wave: pressure_wave_enemies counter")
	mw2.free()
	k2.free()
	pmap2.free()

	# 9b) _spawn_enemy_home не затирает is_smart (ROAD_RAIDER из setup уже умный), логова стартуют полными,
	#     а roam_radius масштабируется не более чем на x1.25.
	var MapGen2 = load("res://scripts/map_generator.gd")
	var ms = MainScript.new()
	var mmap = MapGen2.new()
	mmap.map_width = 112
	mmap.map_height = 84
	mmap.map_seed = 777
	mmap.generate()
	ms.map = mmap
	var mk = K.new()
	mk.global_position = mmap.grid_to_world(mmap.start_cell) + Vector2(16, 16)
	mk.has_target = false
	ms.king = mk
	var no_patrol9: Array[Vector2] = []
	var rr: Variant = ms._spawn_enemy_home(EnemyS.EnemyType.ROAD_RAIDER, mk.global_position + Vector2(80, 0), mk.global_position, no_patrol9, false, null, "stray")
	_assert(rr != null and bool(rr.is_smart) == true, "P3 spawn: _spawn_enemy_home preserves smart flag from enemy setup")
	var spawn_center: Vector2 = mmap.grid_to_world(mmap.route_cells[mmap.route_cells.size() / 2]) + Vector2(16, 16)
	ms._place_poi("rat_nest", spawn_center)
	var placed: Variant = ms.lairs[0] if ms.lairs.size() > 0 else null
	_assert(placed != null and int(placed.get_bound_count()) == int(placed.effective_bound_cap()), "P3 lair: lairs start at full effective bound cap")
	var exp_roam: float = float(placed.roam_radius) * 1.25
	var roam_ok: bool = true
	for e9: Variant in ms.enemies:
		if int(e9.lair_id) == int(placed.lair_id):
			if absf(float(e9.roam_radius) - exp_roam) > 0.01:
				roam_ok = false
	_assert(roam_ok and exp_roam > 0.0, "P3 lair: lair enemy roam_radius capped at x1.25 of lair radius")
	ms.free()
	mk.free()
	mmap.free()

	# 10) Дерево навыков: нормировка предпочтений и градиентный бонус золота.
	var gt = G.new()
	gt.goblin_type = G.GoblinType.PEON
	gt._apply_type_base_stats()
	gt.alive = true
	gt.level = 2
	var pref_ql: float = gt.tree_node_preference("peon_quick_learner")
	var pref_res: float = gt.tree_node_preference("peon_resilient")
	_assert(pref_ql > 0.0 and pref_res > 0.0, "P0 tree: preferences positive")
	_assert(pref_res / pref_ql < 10.0, "P0 tree: hp_flat/armor normalized (not dominating by tens of times)")
	_assert(pref_res < 4.0, "P0 tree: normalized hp node preference stays bounded")
	gt.free()
	var ga = G.new()
	ga.goblin_type = G.GoblinType.ARCHER
	ga._apply_type_base_stats()
	ga.alive = true
	ga.level = 4
	ga.aptitude["ranged"] = 3.0
	ga.personality = "normal"
	ga.talent_tree["archer_precise"] = true
	ga.personal_gold = 0
	var b0: float = ga._skill_gold_desire_bonus()
	ga.personal_gold = 4
	var b1: float = ga._skill_gold_desire_bonus()
	_assert(b0 > b1 and b1 > 0.04 and b0 <= 0.141, "P0 tree: skill gold desire is gradient by deficit")
	ga.personal_gold = 0
	var best_aff: String = ga.best_tree_node_available()
	ga.personal_gold = 7
	var best_with_gold: String = ga.best_tree_node_available()
	_assert(best_aff != "" and best_with_gold != "" and ga.can_learn_tree_talent(best_with_gold), "P0 tree: auto-pick prefers an affordable node")
	ga.free()

func _test_start_cache() -> void:
	const Cache = preload("res://tests/initial_world_cache.gd")
	const Journey = preload("res://scripts/journey.gd")
	var run := Journey.new(5, Journey.BELL)
	var key := Cache.key_for(run)
	var path := "user://test-initial-%d.bin" % OS.get_process_id()
	run.ensure_world()
	var original := run.living.snapshot()
	var parallel := Cache.generate_world(run)
	_assert(var_to_bytes(parallel.snapshot()) == var_to_bytes(original), "parallel campaign preserves all regions and their order")
	Cache.write_world(path, key, original)
	var restored := Cache.read_world(path, key, run.nodes)
	_assert(not key.is_empty() and restored != null, "cache reads initial campaign")
	if restored != null:
		_assert(var_to_bytes(restored.snapshot()) == var_to_bytes(original), "cache preserves positions, keys and order")
		restored.turn = 1
		_assert(Cache.read_world(path, key, run.nodes).turn == 0, "cache returns independent state")
		Cache.write_world(path, key, restored.snapshot())
		_assert(Cache.read_world(path, key, run.nodes) == null, "cache rejects progressed campaign")
	var writer := Thread.new()
	var started := writer.start(Cache.write_world.bind(path, key, original.duplicate(true)))
	Cache.write_world(path, key, original)
	if started == OK:
		writer.wait_to_finish()
	_assert(started == OK and Cache.read_world(path, key, run.nodes) != null, "concurrent cache writers publish complete data")
	_assert("res://scripts/world/world_save.gd" in Cache.SOURCES, "cache key covers world validator")
	run.nodes[1].map_seed += 1
	_assert(Cache.read_world(path, Cache.key_for(run), run.nodes) == null, "cache rejects changed map")
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file != null:
		file.seek_end(-1)
		var byte := file.get_8()
		file.seek_end(-1)
		file.store_8(byte ^ 1)
		file.close()
		_assert(Cache.read_world(path, key, run.nodes) == null, "cache rejects corrupted payload")
	DirAccess.remove_absolute(path)

func _test_sim_hotpaths() -> void:
	var e = load("res://scripts/enemy.gd").new()
	e.king = Node2D.new()
	for point in [650, 651, 800, 801]:
		e.position = Vector2(point, 0)
		e._update_lod()
		_assert(e._lod_level == int(point > 650) + int(point > 800), "enemy LOD boundary %d" % point)
	var world := StubWorld.new()
	e.world = world
	world.sim_active = false
	e._target_memory_timer = 1.0
	e._process(0.01)
	_assert(e.age_sec == 0.0 and e._target_memory_timer == 1.0, "paused far enemy")
	world.sim_active = true
	e.role = "defender"
	e._process(0.01)
	_assert(e.role == "stray" and is_equal_approx(e._lod2_accum, 0.01), "orphan defender released before far tick")
	_assert(is_equal_approx(e._target_memory_timer, 0.99), "target memory runs on skipped ticks")
	e.world = null
	e._process(0.01)
	_assert(is_equal_approx(e.age_sec, 0.02), "detached enemy has no stale pause gate")
	world.free()
	for active in [e.EnemyState.ALERT, e.EnemyState.CHASE]:
		e.state = active
		e._update_lod()
		_assert(e._lod_level == 0, "engaged enemy always updates")
	e.king.free()
	e.free()
	var g = load("res://scripts/goblin.gd").new()
	var radius: float = g._personal_leash()
	g.talents.append("scout_light_step")
	_assert(g._personal_leash() == radius + 80.0, "legacy leash")
	g.talents[0] = "scout_keen_eye"
	g.level += 1
	g.personality = "brave"
	g.spec_leash_bonus = 10.0
	_assert(g._personal_leash() == radius + 160.0, "leash follows level, talent, personality and specialization")
	g.free()
	var village = load("res://scripts/village.gd").new()
	var resident = load("res://scripts/villager.gd").new()
	resident.alive = false
	village.villagers.append(resident)
	village.tick(0.1)
	_assert(village.villagers.is_empty(), "village removes dead residents")
	resident.free()
	village.free()

class StubCamp extends Node:
	var active: bool = true
	var shop_open: bool = false
	var forge_open: bool = false
	var camp_id: int = 1
	var shop_p: Vector2 = Vector2(10, 0)
	var forge_p: Vector2 = Vector2(-10, 0)
	func shop_world_pos() -> Vector2: return shop_p
	func forge_world_pos() -> Vector2: return forge_p

class StubNoPathMapGen extends MapGenerator:
	func get_path_world(_from_p: Vector2, _to_p: Vector2) -> PackedVector2Array:
		return PackedVector2Array()

class StubCountingWorld extends StubWorld:
	var enemy_calls: int = 0
	var goblin_calls: int = 0
	var stimulus_calls: int = 0
	var lair_calls: int = 0
	var human_calls: int = 0
	func get_enemies() -> Array:
		enemy_calls += 1
		return enemies_list
	func get_goblins() -> Array:
		goblin_calls += 1
		return goblins_list
	func get_stimuli(kind: String = "") -> Array:
		stimulus_calls += 1
		return stimuli_list
	func get_lairs() -> Array:
		lair_calls += 1
		return lairs_list
	func get_human_combatants() -> Array:
		human_calls += 1
		return []

class StubEnemyPathMap extends Node:
	const tile_size: int = 32
	var calls: int = 0
	var reachable: bool = false
	func get_path_world(from_p: Vector2, to_p: Vector2) -> PackedVector2Array:
		calls += 1
		if reachable:
			return PackedVector2Array([from_p, to_p])
		return PackedVector2Array()
	func get_move_mult_at_world(_p: Vector2) -> float:
		return 1.0

class StubVillagerPathMap extends Node:
	var calls: int = 0
	var reachable: bool = false
	func get_path_world(from_p: Vector2, to_p: Vector2) -> PackedVector2Array:
		calls += 1
		if reachable:
			return PackedVector2Array([from_p, to_p])
		return PackedVector2Array()

class StubVillagerVillage extends Node2D:
	var map: Node = null

class StubPathKing extends Node2D:
	var has_target: bool = false
	var target_position: Vector2 = Vector2.ZERO

class StubTickingNode extends Node2D:
	var ticks: int = 0
	var total_delta: float = 0.0
	func tick(d: float) -> void:
		ticks += 1
		total_delta += d

class StubIndexNode extends Node2D:
	var alive: bool = true

class StubLootVillage extends Node2D:
	var village_id: int = 7
	var display_name_ru: String = "Тестовая деревня"

class StubShopWorld extends StubWorld:
	var camp_ref: Node = null
	var unlocked_tier: int = 1
	func get_active_camp() -> Node: return camp_ref
	func max_potion_slots() -> int: return 2
	func potion_tier_unlocked(tier: int) -> bool: return tier <= unlocked_tier
	func gear_tier_unlocked(tier: int) -> bool: return tier <= unlocked_tier
	func goblin_shop_price_mult() -> float: return 1.0

class StubCampHost extends StubWorld:
	var camp: Node = null
	var _camp_anchor_pos: Vector2 = Vector2.ZERO
	var _camp_distance_ref: float = 0.0
	var _camp_id_seq: int = 1
	func _world_scale() -> float: return 1.0
	func _show_note(_text: String) -> void: pass

func _test_review_regressions() -> void:
	var G = load("res://scripts/goblin.gd")
	var MapGen = load("res://scripts/map_generator.gd")
	# Лук в двух слотах не должен считаться дважды.
	var ar = G.new()
	ar.goblin_type = G.GoblinType.ARCHER
	ar._apply_type_base_stats()
	ar._recalc_stats()
	var base_range: float = float(ar.attack_range)
	ar.gear_slots = {"right": {"id": "bow", "tier": 3}, "left": {"id": "bow", "tier": 3}}
	ar._recalc_stats()
	_assert(absf(ar._gear_dmg_mult() - 1.12) < 0.001, "review: bow T3 damage multiplier counted once (+12%)")
	_assert(absf(ar._gear_range_bonus() - 30.0) < 0.01 and absf(ar.attack_range - base_range - 30.0) < 0.01, "review: bow T3 range bonus counted once (+30 px)")
	ar.free()
	# Коромысло: бонус складывается с базовым 1.0 (а не заменяет его).
	var car = G.new()
	car.goblin_type = G.GoblinType.CARRIER
	car.gear_slots = {"right": {"id": "yoke", "tier": 1}}
	car._recalc_stats()
	_assert(absf(car._gear_bonus_sum("carry_drain") + 0.08) < 0.001, "review: yoke T1 gives -8% carry drain bonus")
	_assert(absf(maxf(0.1, 1.0 + car._gear_bonus_sum("carry_drain")) - 0.92) < 0.001, "review: carry drain multiplier keeps base 1.0")
	car.free()
	# Апгрейд стака зелий: покупка более высокого тира оплачивает разницу за весь стак.
	var sw = StubShopWorld.new()
	sw.unlocked_tier = 2
	var fc = StubCamp.new()
	fc.shop_open = true
	sw.camp_ref = fc
	var g = G.new()
	g.goblin_type = G.GoblinType.WARRIOR
	g.world = sw
	g.potion_slots.append({"kind": "rage", "tier": 1, "count": 3})
	g.personal_gold = 25
	var pick_low: Dictionary = g._shop_pick_potion(fc)
	_assert(str(pick_low.get("kind", "")) == "potion" and int(pick_low.get("tier", 0)) == 1 and int(pick_low.get("cost", 0)) == 18, "review: insufficient gold keeps existing tier price")
	g.personal_gold = 40
	var pick_up: Dictionary = g._shop_pick_potion(fc)
	_assert(int(pick_up.get("tier", 0)) == 2 and int(pick_up.get("cost", 0)) == 38, "review: potion stack upgrade charges difference for the whole stack + new one")
	g.free(); fc.free(); sw.free()
	# Кэш связности сбрасывается при повторной генерации карты.
	var mp = MapGen.new()
	mp.map_width = 24; mp.map_height = 18; mp.map_seed = 4242
	mp.generate_data()
	var _same = mp.same_component(mp.start_cell, mp.start_cell)
	_assert(mp._walk_comp.size() == mp.map_height, "review: walk components built")
	mp.map_seed = 5353
	mp.generate_data()
	_assert(mp._walk_comp.is_empty(), "review: walk components cache reset on regenerate")
	mp.free()

func _test_camp_shop() -> void:
	var CampScript = load("res://scripts/camp.gd")
	var CampShop = load("res://scripts/camp_shop.gd")
	var G = load("res://scripts/goblin.gd")
	var MainScript = load("res://scripts/main.gd")
	# 1) Станция: магазин через 10 с, кузня через 25 с; trade_charter открывает сразу.
	var sw = StubWorld.new()
	sw.king_upgrades.append("trade_charter")
	var camp0 = CampScript.new()
	camp0.world = sw
	camp0.map = null
	camp0.setup(sw, null, Vector2(100, 100), 1)
	_assert(camp0.shop_open and camp0.forge_open, "shop: trade_charter opens shop and forge immediately")
	camp0.free()
	var sw2 = StubWorld.new()
	var camp = CampScript.new()
	camp.world = sw2
	camp.map = null
	camp.setup(sw2, null, Vector2(100, 100), 1)
	_assert(not camp.shop_open and not camp.forge_open, "shop: closed right after camp forms without charter")
	camp.tick(5.1)
	_assert(camp.shop_open and not camp.forge_open, "shop: opens after 5s")
	camp.tick(10.0)
	_assert(camp.forge_open, "shop: forge opens after 15s")
	camp.free()
	# 2) Патенты открывают тиры и слоты.
	var m = MainScript.new()
	_assert(m.max_potion_slots() == 2 and not m.potion_tier_unlocked(2) and not m.gear_tier_unlocked(2), "shop: base slots/tiers")
	m.owned_king_upgrades["trade_charter"] = true
	m.owned_king_upgrades["apothecary_patent"] = true
	m.owned_king_upgrades["forge_patent"] = true
	_assert(m.max_potion_slots() == 3 and m.potion_tier_unlocked(2) and m.gear_tier_unlocked(2) and not m.potion_tier_unlocked(3), "shop: charter/apothecary/forge patents")
	m.owned_king_upgrades["royal_warrant"] = true
	_assert(m.potion_tier_unlocked(3) and m.gear_tier_unlocked(3) and absf(m.goblin_shop_price_mult() - 0.85) < 0.001, "shop: royal warrant unlocks tier 3 and 15% discount")
	_assert(absf(float(m.get_ai_config().get("shop_tax_rate", 0.0)) - 0.30) < 0.001, "shop: shop_tax_rate 0.30 exposed in ai config")
	m.owned_king_upgrades["royal_coin_purse"] = true
	var g_before: int = m.economy.gold
	_assert(m.add_shop_tax(14) == 14 and m.economy.gold == g_before + 14 and int(m.sim_stats.get("shop_tax_gold", 0)) == 14 and int(m.sim_stats.get("shop_tax_count", 0)) == 1, "shop: add_shop_tax credits treasury without coin-purse multiplier")
	m.add_gold(10)
	_assert(m.economy.gold == g_before + 14 + 12, "shop: regular add_gold keeps coin-purse multiplier")
	m.free()
	_assert(CampShop.potion_price("rage", 1) == 18 and CampShop.item_price("sword", 1) == 45 and CampShop.item_price("bow", 1) == 55 and CampShop.item_price("shield", 1) == 35 and CampShop.item_price("armor", 3) == 150, "shop: price tables")
	# 3) Покупка зелья (стак до 10 в слоте) и снаряжения (слоты рук/брони) за личные деньги.
	var sw3 = StubShopWorld.new()
	var fake_camp = StubCamp.new()
	fake_camp.shop_open = true
	fake_camp.forge_open = true
	sw3.camp_ref = fake_camp
	var g = G.new()
	g.goblin_type = G.GoblinType.WARRIOR
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = sw3
	g.personal_gold = 300
	var base_dmg: int = g.attack_damage
	var base_hp: int = g.max_hp
	var pick = g._shop_pick_potion(fake_camp)
	_assert(not pick.is_empty() and str(pick.get("kind", "")) == "potion" and int(pick.get("tier", 0)) == 1, "shop: goblin picks tier-1 potion with personal gold")
	var gold_before_potion: int = g.personal_gold
	_assert(g._shop_complete_purchase("shop") == true and g.potion_slots.size() == 1 and int(g.potion_slots[0].get("count", 0)) == 1 and g.personal_gold < 300, "shop: potion bought into a stack slot")
	_assert(int(sw3.stats.get("potion_bought", 0)) == 1, "shop: potion_bought counter")
	_assert(int(sw3.stats.get("personal_gold_spent_shop", 0)) == gold_before_potion - g.personal_gold, "shop: potion spend counter equals gold spent once")
	var item1_cost: int = 300 - g.personal_gold
	_assert(absf(CampShop.SHOP_TAX_RATE - 0.30) < 0.001 and g._shop_tax_for(item1_cost) == 5, "shop: tax helper rounds 30% of paid price")
	_assert(int(sw3.stats.get("shop_tax_gold", 0)) == 5 and int(sw3.stats.get("shop_tax_count", 0)) == 1 and int(sw3.gold) == 5, "shop: potion purchase pays 30% tax to treasury")
	var last_ev: Dictionary = sw3.world_events[sw3.world_events.size() - 1]
	_assert(str(last_ev.get("event", "")) == "shop_purchase" and int((last_ev.get("meta", {}) as Dictionary).get("tax", -1)) == 5, "shop: shop_purchase event carries tax")
	# Пока запас ниже цели, второй слот реально заполняется другим видом зелья.
	var kind0: String = str(g.potion_slots[0].get("kind", ""))
	_assert(g._shop_complete_purchase("shop") == true and g.potion_slots.size() == 2 and str(g.potion_slots[1].get("kind", "")) != kind0 and int(g.potion_slots[1].get("count", 0)) == 1, "shop: second potion slot filled with another kind while below target")
	# При достигнутой цели запас докладывается в предпочтительный стак.
	_assert(g._shop_complete_purchase("shop") == true and g.potion_slots.size() == 2 and str(g.potion_slots[0].get("kind", "")) == kind0 and int(g.potion_slots[0].get("count", 0)) == 2, "shop: same potion stacks in one slot after target reached")
	_assert(int(sw3.stats.get("shop_tax_gold", 0)) == 15 and int(sw3.stats.get("shop_tax_count", 0)) == 3 and int(sw3.gold) == 15, "shop: tax counted on every potion purchase")
	g.potion_slots[0]["count"] = 10
	g.personal_gold = 500
	for i in range(8):
		var k2: String = str(g._shop_pick_potion(fake_camp).get("id", ""))
		_assert(k2 != kind0, "shop: full stack (10) blocks buying more of that kind")
		if i == 0:
			break
	# Использование берёт 1 шт. из стака и освобождает слот при нуле.
	var sk_kind: String = str(g.potion_slots[0].get("kind", ""))
	var before_count: int = int(g.potion_slots[0].get("count", 0))
	_assert(g._use_potion(sk_kind) and int(g.potion_slots[0].get("count", 0)) == before_count - 1, "shop: using potion decrements stack")
	g.potion_slots[0]["count"] = 1
	g.potion_cds.clear()
	g.potion_global_cd = 0.0
	_assert(g._use_potion(sk_kind) and g.potion_slots.size() == 1 and str(g.potion_slots[0].get("kind", "")) != sk_kind, "shop: empty stack frees its slot")
	# Снаряжение: классовый предмет → слот правой руки; броня → слот брони.
	g.personal_gold = 300
	_assert(not g._shop_pick_gear(fake_camp).is_empty(), "shop: gear candidate available with gold")
	var gold_before_gear: int = g.personal_gold
	_assert(g._shop_complete_purchase("forge") == true and str(g.gear_item("right").get("id", "")) == "sword" and int(g.gear_item("right").get("tier", 0)) == 1 and g.personal_gold < 300, "shop: sword T1 bought into right hand")
	_assert(int(sw3.stats.get("gear_bought", 0)) == 1 and int(sw3.stats.get("gear_upgraded", 0)) == 0, "shop: gear_bought counter increments once")
	_assert(int(sw3.stats.get("personal_gold_spent_forge", 0)) == gold_before_gear - g.personal_gold, "shop: forge spend counter equals gold spent once")
	_assert(int(sw3.stats.get("shop_tax_gold", 0)) == 29 and int(sw3.stats.get("shop_tax_count", 0)) == 4 and int(sw3.gold) == 29, "shop: gear purchase pays 30% tax on paid price")
	var last_gear_ev: Dictionary = sw3.world_events[sw3.world_events.size() - 1]
	_assert(str(last_gear_ev.get("event", "")) == "gear_equipped" and int((last_gear_ev.get("meta", {}) as Dictionary).get("tax", -1)) == 14, "shop: gear_equipped event carries tax")
	# Базовая экипировка важнее талантов: резерв не копится под талант до комплекта.
	var g_kit = G.new()
	g_kit.goblin_type = G.GoblinType.WARRIOR
	g_kit._apply_type_base_stats()
	g_kit._recalc_stats()
	g_kit.world = sw3
	_assert(g_kit._kit_gear_reserve() == 45 and g_kit._base_kit_complete() == false, "shop: kit reserve starts with class T1 cost")
	g_kit.gear_slots = {"right": {"id": "sword", "tier": 1}}
	_assert(g_kit._kit_gear_reserve() == 40, "shop: kit reserve after class item is armor T1 cost")
	g_kit.gear_slots = {"right": {"id": "sword", "tier": 1}, "armor": {"id": "armor", "tier": 1}}
	_assert(g_kit._base_kit_complete() == true and g_kit._kit_gear_reserve() == 0, "shop: kit reserve cleared after base kit complete")
	g_kit.free()
	# Приоритет похода: первый зелье → пустой слот снаряжения → добор зелий → апгрейды.
	var g_prio = G.new()
	g_prio.goblin_type = G.GoblinType.WARRIOR
	g_prio._apply_type_base_stats()
	g_prio._recalc_stats()
	g_prio.world = sw3
	g_prio.personal_gold = 200
	var c0: Dictionary = g_prio._shop_trip_candidate(fake_camp)
	_assert(str(c0.get("trip", "")) == "shop", "shop: empty potion stock goes shopping first")
	g_prio.potion_slots.clear()
	g_prio.potion_slots.append({"kind": "stoneskin", "tier": 1, "count": 1})
	var c1: Dictionary = g_prio._shop_trip_candidate(fake_camp)
	_assert(str(c1.get("trip", "")) == "forge" and str(c1.get("id", "")) == "sword" and bool(c1.get("missing", false)), "shop: missing class gear outranks second potion")
	g_prio.gear_slots = {"right": {"id": "sword", "tier": 1}, "armor": {"id": "armor", "tier": 1}, "left": {"id": "shield", "tier": 1}}
	for i in range(10):
		g_prio._shop_complete_purchase("shop")
	var c2: Dictionary = g_prio._shop_trip_candidate(fake_camp)
	_assert(not c2.is_empty(), "shop: stocked goblin still finds next need (upgrade)")
	g_prio.free()
	_assert(g.attack_damage > base_dmg, "shop: warrior sword T1 raises attack damage")
	_assert(int(g.gear_item("left").get("tier", 0)) == 0 and str(g.gear_item("armor").get("id", "")) == "", "shop: only right hand filled after first gear purchase")
	g.personal_gold = 300
	# Второй предмет — броня (пустой слот важнее апгрейда).
	_assert(g._shop_complete_purchase("forge") == true and str(g.gear_item("armor").get("id", "")) == "armor", "shop: armor T1 fills body slot")
	_assert(g.max_hp > base_hp, "shop: armor T1 raises max HP")
	# Щит занимает левую руку.
	g.personal_gold = 300
	_assert(g._shop_complete_purchase("forge") == true and str(g.gear_item("left").get("id", "")) == "shield" and int(g.gear_item("left").get("tier", 0)) == 1, "shop: shield T1 fills left hand")
	# Снимок: слоты предметов сохраняются; зелья — нет (теряются при смерти).
	g.potion_slots.append({"kind": "stoneskin", "tier": 1, "count": 3})
	var snap: Dictionary = g.make_snapshot()
	var snap_slots: Dictionary = snap.get("gear_slots", {})
	_assert(str((snap_slots.get("right", {}) as Dictionary).get("id", "")) == "sword" and str((snap_slots.get("left", {}) as Dictionary).get("id", "")) == "shield" and str((snap_slots.get("armor", {}) as Dictionary).get("id", "")) == "armor", "shop: snapshot keeps item slots right/left/armor")
	_assert(int(snap.get("gear_weapon_tier", 0)) == 1 and int(snap.get("gear_armor_tier", 0)) == 1, "shop: legacy gear tiers written for compatibility")
	_assert(not snap.has("potions") and not snap.has("potion_slots"), "shop: snapshot does not keep potions (lost on death)")
	g.free()
	# 4) Лук занимает оба слота рук; меч + щит в разных руках; несовместимость классов; миграция снимка.
	var a = G.new()
	a.goblin_type = G.GoblinType.ARCHER
	a._apply_type_base_stats()
	a._recalc_stats()
	a.world = sw3
	a.personal_gold = 300
	_assert(a._shop_complete_purchase("forge") == true and str(a.gear_item("right").get("id", "")) == "bow" and str(a.gear_item("left").get("id", "")) == "bow", "shop: bow occupies both hands")
	_assert(a.attack_range > a.base_attack_range, "shop: bow T1 raises archer range")
	a.gear_slots = {"right": {"id": "sword", "tier": 1}, "left": {"id": "shield", "tier": 1}}
	a._sync_legacy_gear_tiers(); a._recalc_stats()
	_assert(not a._gear_dmg_mult() > 1.0 and not a._gear_hp_mult() > 1.0, "shop: incompatible class items give no bonus")
	var a_snap: Dictionary = a.make_snapshot()
	var a2 = G.new()
	a2.goblin_type = G.GoblinType.ARCHER
	a2._apply_type_base_stats()
	a2.apply_snapshot(a_snap)
	_assert(str(a2.gear_item("right").get("id", "")) == "sword" and str(a2.gear_item("left").get("id", "")) == "shield", "shop: incompatible items persist in snapshot")
	a2.gear_slots = {}
	a2.goblin_type = G.GoblinType.WARRIOR
	a2._apply_type_base_stats()
	a2.apply_snapshot({"type": int(G.GoblinType.WARRIOR), "gear_weapon_tier": 2, "gear_armor_tier": 1})
	a2._sync_legacy_gear_tiers()
	_assert(str(a2.gear_item("right").get("id", "")) == "sword" and int(a2.gear_item("right").get("tier", 0)) == 2 and str(a2.gear_item("armor").get("id", "")) == "armor", "shop: legacy snapshot migrates to slots")
	a.free(); a2.free()
	# Разбор стоянки: при приказе двигаться король покидает стоянку — лавка/кузня исчезают сразу.
	var ML = load("res://scripts/main_lairs.gd")
	var host_c = StubCampHost.new()
	var hk = StubKing.new()
	hk.has_target = false
	hk.global_position = Vector2(100, 100)
	host_c.king = hk
	var camp_b = CampScript.new()
	host_c.camp = camp_b
	host_c.add_child(camp_b)
	camp_b.global_position = Vector2(100, 100)
	camp_b.setup(host_c, null, Vector2(100, 100), 2)
	camp_b.tick(16.0)
	_assert(camp_b.shop_open and camp_b.forge_open, "camp break: shop and forge opened before leaving")
	host_c._camp_anchor_pos = Vector2(100, 100)
	hk.global_position = Vector2(150, 100)
	ML.update_camp(host_c, 0.1)
	_assert(host_c.camp == camp_b and camp_b.active, "camp break: small shift without target keeps camp")
	hk.has_target = true
	ML.update_camp(host_c, 0.1)
	_assert(host_c.camp == null and not camp_b.active and not camp_b.visible,
		"camp break: move order hides/frees shop and forge immediately")
	host_c.free()
	sw2.free()
	fake_camp.free()
	sw3.free()
	sw.free()


func _test_stage5_simulation_resilience() -> void:
	var MainScript = load("res://scripts/main.gd")
	var m = MainScript.new()
	# В headless configure_simulation без флага --visuals=1 включает data-only по умолчанию.
	m.configure_simulation()
	_assert(m.headless_data_only, "stage5: headless simulation defaults to data-only")
	_assert(m.run_source == "sim", "stage5: configure_simulation marks run_source")
	m.configure_simulation(true)
	_assert(m.headless_data_only, "stage5: explicit without_ui forces data-only")
	# Счётчик отложенных решений врагов при исчерпанном бюджете 8/кадр.
	m._enemy_think_budget = 2
	_assert(m.request_enemy_think() and m.request_enemy_think(), "stage5: enemy think budget grants up to limit")
	var deferred0: int = int(m.sim_stats.get("enemy_think_deferred", -1))
	_assert(not m.request_enemy_think(), "stage5: exhausted enemy think budget defers")
	var deferred1: int = int(m.sim_stats.get("enemy_think_deferred", 0))
	_assert(deferred0 == 0 and deferred1 == 1, "stage5: deferred enemy thinks counted")
	m.queue_free()
	# Логи и перерисовка отключаются в data-only, но включаются при verbose_logs.
	var prev_data: bool = RunMetrics.data_only
	RunMetrics.data_only = true
	m = MainScript.new()
	m.headless_data_only = true
	m.verbose_logs = false
	_assert(not m._logs_enabled(), "stage5: main logs disabled in data-only")
	m.verbose_logs = true
	_assert(m._logs_enabled(), "stage5: verbose logs re-enable main logs")
	m.free()
	RunMetrics.data_only = prev_data

func _test_stage6_fixes() -> void:
	var EnemyScript = load("res://scripts/enemy.gd")
	var VillagerScript = load("res://scripts/villager.gd")
	var MainScript = load("res://scripts/main.gd")
	# 1) Враг при пустом пути не вызывает A* каждый кадр (backoff), не ест RNG и восстанавливается.
	var em = StubEnemyPathMap.new()
	var e = EnemyScript.new()
	e.map = em
	e.enemy_type = EnemyScript.EnemyType.RAT
	e.state = EnemyScript.EnemyState.CHASE
	e.alive = true
	e.global_position = Vector2.ZERO
	seed(4242)
	var expected_rand := randi()
	seed(4242)
	e._move_toward(Vector2(500, 0), 0.2)
	_assert(randi() == expected_rand, "stage6: enemy repath does not consume RNG")
	_assert(em.calls == 1 and e.path.is_empty() and e._path_fail_cd > 0.0, "stage6: first failed enemy path enters backoff")
	for _i in 3:
		e._tick_path_timers(0.2)
		e._move_toward(Vector2(500, 0), 0.2)
	_assert(em.calls == 1, "stage6: enemy does not storm A* during path backoff")
	e._tick_path_timers(0.2)
	e._move_toward(Vector2(500, 0), 0.2)
	_assert(em.calls == 2, "stage6: enemy retries path after backoff expires")
	em.reachable = true
	e._path_fail_cd = 0.0
	e._repath_timer = 0.0
	e._move_toward(Vector2(500, 0), 0.2)
	_assert(em.calls == 3 and not e.path.is_empty() and e.path_index < e.path.size(), "stage6: enemy plans path again after recovery")
	e.free(); em.free()
	# 2) Житель при пустом пути не идёт к цели по прямой сквозь стены; после backoff перестраивает маршрут.
	var vm = StubVillagerPathMap.new()
	var vv = StubVillagerVillage.new()
	vv.map = vm
	var v = VillagerScript.new()
	v.village = vv
	v.alive = true
	v.global_position = Vector2(0, 0)
	v.move_speed = 60.0
	v._go_target(Vector2(200, 0))
	_assert(vm.calls == 1 and v._path.is_empty() and v._path_failed, "stage6: villager failed route flagged")
	_assert(not v._follow_path(0.5, 8.0) and v.global_position == Vector2.ZERO, "stage6: villager waits instead of walking through walls")
	vm.reachable = true
	v._path_fail_cd = 0.0
	v._follow_path(0.1, 8.0)
	_assert(vm.calls == 2 and v.global_position.x > 0.0 and v.global_position.x <= 6.1, "stage6: villager retries route and moves along it")
	v.free(); vv.free(); vm.free()
	# 3) best_fallback в _find_pressure_spawn_pos возвращает запасную точку, если все пути не прошли.
	var pm = StubNoPathMapGen.new()
	pm.map_width = 24; pm.map_height = 18; pm.map_seed = 77; pm.tile_size = 32
	pm.generate_data()
	var m = MainScript.new()
	m.map = pm
	m.tile_size = 32
	var king = KingStretcher.new()
	king.global_position = pm.grid_to_world(pm.start_cell) + Vector2(pm.tile_size * 0.5, pm.tile_size * 0.5)
	king.has_target = false
	m.king = king
	seed(77)
	var fallback_pos: Vector2 = m._find_pressure_spawn_pos()
	_assert(fallback_pos != Vector2.ZERO and fallback_pos.distance_to(king.global_position) >= 220.0, "stage6: pressure spawn fallback is used when no path is valid")
	# 4) Провокация/успокоение нейтрального врага сразу помечает hostile-cache грязным.
	m.map = null
	var ne = EnemyScript.new()
	ne.world = m
	ne.neutral = true
	ne.provoked = false
	m.enemies = [ne]
	m._hostile_cache_dirty = false
	ne._set_provoked(true)
	_assert(m._hostile_cache_dirty and ne.provoked, "stage6: provoking neutral enemy invalidates hostile cache")
	m._hostile_cache_dirty = false
	ne._set_provoked(false)
	_assert(m._hostile_cache_dirty and not ne.provoked, "stage6: calming neutral enemy invalidates hostile cache")
	# 5) Обновление логов и деревень чистит списки на месте (без потери живых записей).
	var l1 = Node.new(); var l2 = Node.new()
	m.lairs = [l1, l2]
	m._update_lairs(0.0)
	_assert(m.lairs.size() == 2 and m.lairs[0] == l1 and m.lairs[1] == l2, "stage6: in-place lair cleanup keeps live entries")
	l2.queue_free(); l2.free()
	m._update_lairs(0.0)
	_assert(m.lairs.size() == 1 and m.lairs[0] == l1, "stage6: in-place lair cleanup removes freed entries")
	l1.free()
	ne.free(); king.free(); pm.free(); m.free()

func _test_stage7b_optimizations() -> void:
	var G = load("res://scripts/goblin.gd")
	var CP = load("res://scripts/goblin_combat_planner.gd")
	var DC = load("res://scripts/decision_context.gd")
	var MapGen = load("res://scripts/map_generator.gd")
	# 1) Кэш A*/LRU: повторный запрос тех же клеток не вызывает AStar, регенерация сбрасывает кэш.
	var map = MapGen.new()
	map.map_width = 24; map.map_height = 18; map.map_seed = 777
	map.generate_data()
	var from_w: Vector2 = map.grid_to_world(map.start_cell) + Vector2(16, 16)
	var to_w: Vector2 = map.grid_to_world(map.finish_cell) + Vector2(16, 16)
	var hits0: int = map.path_cache_hits
	var miss0: int = map.path_cache_misses
	var p1: PackedVector2Array = map.get_path_world(from_w, to_w)
	var p2: PackedVector2Array = map.get_path_world(from_w, to_w)
	_assert(p1 == p2 and map.path_cache_misses == miss0 + 1 and map.path_cache_hits == hits0 + 1, "stage7b: path cache hit without AStar recompute")
	map.map_seed = 778
	map.generate_data()
	_assert(map._path_cache.is_empty() and map._path_cache_order.is_empty(), "stage7b: map regenerate clears path cache")
	map.free()
	# 2) DecisionContext: один запрос к мирам/стимулам на решение + кэш планов атаки.
	var sw = StubCountingWorld.new()
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.WARRIOR
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = sw
	g.global_position = Vector2.ZERO
	var dummy = DummyTarget.new()
	dummy.global_position = Vector2(40, 0)
	dummy.hp = 10; dummy.max_hp = 10
	sw.enemies_list = [dummy]
	sw.goblins_list = [g]
	var ctx = DC.new()
	ctx.begin()
	var h1: Array = ctx.hostile_targets(g)
	var h2: Array = ctx.hostile_targets(g)
	_assert(h1 == h2 and sw.enemy_calls == 1, "stage7b: context caches hostile targets per decision")
	var gl1: Array = ctx.goblins(g)
	var gl2: Array = ctx.goblins(g)
	_assert(gl1 == gl2 and sw.goblin_calls == 1, "stage7b: context caches goblin list")
	var st1: Array = ctx.stimuli(g, "bounty")
	var st2: Array = ctx.stimuli(g, "bounty")
	_assert(st1 == st2 and sw.stimulus_calls == 1, "stage7b: context caches stimuli by kind")
	var ap1: Dictionary = ctx.attack_plan(g, false, CP)
	var ap2: Dictionary = ctx.attack_plan(g, false, CP)
	_assert(ap1 == ap2 and ctx.attack_plan_builds == 1, "stage7b: attack plan computed once per decision")
	var ap3: Dictionary = ctx.attack_plan(g, true, CP)
	_assert(ctx.attack_plan_builds == 2 and ap3 != null, "stage7b: defend/attack plans cached separately")
	ctx.end()
	_assert(not ctx.active, "stage7b: context ends after decision")
	# 3) Пространственные корзины пачки дают ту же сумму силы, что и полный перебор.
	var sw2 = StubWorld.new()
	var g2 = G.new()
	g2.alive = true
	g2.goblin_type = G.GoblinType.WARRIOR
	g2._apply_type_base_stats()
	g2._recalc_stats()
	g2.world = sw2
	g2.global_position = Vector2.ZERO
	var t1 = DummyTarget.new(); t1.global_position = Vector2(50, 0); t1.hp = 12; t1.max_hp = 12
	var t2 = DummyTarget.new(); t2.global_position = Vector2(75, 10); t2.hp = 18; t2.max_hp = 18
	var t3 = DummyTarget.new(); t3.global_position = Vector2(600, 0); t3.hp = 25; t3.max_hp = 25
	sw2.enemies_list = [t1, t2, t3]
	sw2.goblins_list = [g2]
	var plan_b: Dictionary = CP.best_attack_plan(g2, false)
	var expected_power: float = CP.power(g2, t1, g2) + CP.power(g2, t2, g2)
	_assert(plan_b.get("target", null) == t1 and absf(float(plan_b.get("enemy_power", 0.0)) - expected_power) < 0.001, "stage7b: pack buckets keep exact pack power")
	t1.free(); t2.free(); t3.free(); g2.free(); sw2.free()
	dummy.free(); g.free(); sw.free()

func _test_stage7a_optimizations() -> void:
	var MainScript = load("res://scripts/main.gd")
	var Nav = load("res://scripts/navigation.gd")
	var WorldIndexScript = load("res://scripts/world_index.gd")
	# 1) Navigation: _into заполняет переданный словарь тем же результатом, что и старый API.
	var path := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(20, 0)])
	for multi in [false, true]:
		for budget in [4.0, 15.0, 40.0]:
			var legacy: Dictionary = Nav.step_along_path(path, 0, Vector2.ZERO, budget, multi)
			var out: Dictionary = {"position": Vector2(99, 99), "path_index": 7, "moved": -1.0, "dir": Vector2(9, 9)}
			Nav.step_along_path_into(path, 0, Vector2.ZERO, budget, multi, out)
			_assert(out == legacy, "stage7a: nav into matches legacy for multi=%s budget=%s" % [str(multi), str(budget)])
	var empty_out: Dictionary = {"position": Vector2(1, 2), "path_index": 3, "moved": 8.0, "dir": Vector2(1, 0)}
	Nav.step_along_path_into(PackedVector2Array(), 0, Vector2(1, 2), 5.0, false, empty_out)
	_assert(empty_out["position"] == Vector2(1, 2) and int(empty_out["path_index"]) == 0 and float(empty_out["moved"]) == 0.0, "stage7a: nav into empty path")
	# 2) WorldIndex: живые срезы без filter, пересборка только при изменении состава.
	var wi = WorldIndexScript.new()
	var g1 = StubIndexNode.new()
	var e1 = StubIndexNode.new()
	var e2 = StubIndexNode.new()
	var raw_g: Array = []
	var raw_e: Array = [e1, e2]
	var raw_l: Array = []
	var raw_v: Array = []
	_assert(wi.goblins(raw_g, raw_e, raw_l, raw_v).is_empty(), "stage7a: world index empty goblins")
	var first_enemies: Array = wi.enemies(raw_g, raw_e, raw_l, raw_v)
	_assert(first_enemies.size() == 2 and wi.rebuild_count == 1, "stage7a: world index initial build")
	var again: Array = wi.enemies(raw_g, raw_e, raw_l, raw_v)
	_assert(again == first_enemies and wi.rebuild_count == 1, "stage7a: world index reuses cache without changes")
	g1.alive = true
	raw_g.append(g1)
	_assert(wi.goblins(raw_g, raw_e, raw_l, raw_v).size() == 1 and wi.rebuild_count == 2, "stage7a: world index rebuilds after append")
	_assert(first_enemies.size() == 2, "stage7a: previous cached snapshot stays valid after rebuild")
	g1.alive = false
	_assert(wi.goblins(raw_g, raw_e, raw_l, raw_v).size() == 1, "stage7a: in-place alive change needs explicit invalidate or size change")
	wi.invalidate()
	_assert(wi.goblins(raw_g, raw_e, raw_l, raw_v).is_empty(), "stage7a: invalidate refreshes alive filter")
	var raw_e2: Array = [e1]
	_assert(wi.enemies(raw_g, raw_e2, raw_l, raw_v).size() == 1, "stage7a: replaced raw array detected")
	wi.invalidate()
	g1.free(); e1.free(); e2.free()
	# 3) Троттлинг: деревни 20 Гц накопленным шагом, логова 1 Гц.
	var m = MainScript.new()
	var tv = StubTickingNode.new()
	m.villages = [tv]
	m._update_villages(0.02)
	_assert(tv.ticks == 0, "stage7a: village tick waits for 20Hz accumulator")
	m._update_villages(0.02)
	m._update_villages(0.02)
	_assert(tv.ticks == 1 and tv.total_delta >= 0.05 - 0.0001, "stage7a: village ticks once with accumulated delta")
	var tl = StubTickingNode.new()
	m.lairs = [tl]
	m._update_lairs(0.4)
	_assert(tl.ticks == 0, "stage7a: lair tick waits for 1Hz accumulator")
	m._update_lairs(0.7)
	_assert(tl.ticks == 1 and tl.total_delta >= 1.0 - 0.0001, "stage7a: lair ticks once with accumulated delta")
	tv.free(); tl.free(); m.free()

func _test_inventory_module() -> void:
	var Inv = load("res://scripts/inventory.gd")
	var Shop = load("res://scripts/camp_shop.gd")
	var G = load("res://scripts/goblin.gd")
	# --- Валидация и нормализация слотов ---
	_assert(Inv.valid_slots({}), "inventory: empty slots valid")
	_assert(Inv.valid_slots({"right": {"id": "sword", "tier": 2}, "left": {"id": "shield", "tier": 1}, "armor": {"id": "armor", "tier": 3}}), "inventory: sword+shield+armor valid")
	_assert(Inv.valid_slots({"right": {"id": "bow", "tier": 2}, "left": {"id": "bow", "tier": 2}}), "inventory: complete bow pair valid")
	_assert(not Inv.valid_slots({"right": {"id": "bow", "tier": 2}}), "inventory: incomplete bow pair invalid")
	_assert(not Inv.valid_slots({"right": {"id": "bow", "tier": 1}, "left": {"id": "bow", "tier": 2}}), "inventory: bow tier mismatch invalid")
	_assert(not Inv.valid_slots({"right": {"id": "bow", "tier": 1}, "left": {"id": "shield", "tier": 1}}), "inventory: bow with shield invalid")
	_assert(not Inv.valid_slots({"right": {"id": "unknown", "tier": 1}}), "inventory: unknown item invalid")
	_assert(not Inv.valid_slots({"right": {"id": "shield", "tier": 1}}), "inventory: item in wrong slot invalid")
	_assert(not Inv.valid_slots({"right": {"id": "sword", "tier": 0}}), "inventory: tier 0 invalid")
	_assert(not Inv.valid_slots({"right": {"id": "sword", "tier": 4}}), "inventory: tier 4 invalid")
	_assert(not Inv.valid_slots({"right": {"id": "sword", "tier": "1"}}), "inventory: non-int tier invalid")
	_assert(not Inv.valid_slots({"head": {"id": "armor", "tier": 1}}), "inventory: unknown slot invalid")
	_assert(not Inv.valid_slots([]), "inventory: non-dict slots invalid")
	# Нормализация: неизвестные предметы отбрасываются, неполная пара лука чинится/снимается.
	var norm_unknown: Dictionary = Inv.normalize_slots({"right": {"id": "mystery", "tier": 2}, "armor": {"id": "armor", "tier": 9}})
	_assert(norm_unknown.size() == 1 and int((norm_unknown.get("armor", {}) as Dictionary).get("tier", 0)) == 3, "inventory: normalize drops unknown and clamps tier")
	var norm_partial: Dictionary = Inv.normalize_slots({"right": {"id": "bow", "tier": 2}})
	_assert(str((norm_partial.get("left", {}) as Dictionary).get("id", "")) == "bow" and int((norm_partial.get("left", {}) as Dictionary).get("tier", 0)) == 2, "inventory: normalize completes partial bow")
	var norm_mismatch: Dictionary = Inv.normalize_slots({"right": {"id": "bow", "tier": 1}, "left": {"id": "bow", "tier": 3}})
	_assert(int((norm_mismatch.get("right", {}) as Dictionary).get("tier", 0)) == 3 and int((norm_mismatch.get("left", {}) as Dictionary).get("tier", 0)) == 3, "inventory: normalize equalizes bow tiers")
	var norm_conflict: Dictionary = Inv.normalize_slots({"right": {"id": "sword", "tier": 1}, "left": {"id": "bow", "tier": 2}})
	_assert(str((norm_conflict.get("right", {}) as Dictionary).get("id", "")) == "sword" and not norm_conflict.has("left"), "inventory: normalize drops conflicting bow")
	# --- Бонусы: уникальный обход, лук один раз, несовместимый класс без бонуса ---
	var bow_slots := {"right": {"id": "bow", "tier": 3}, "left": {"id": "bow", "tier": 3}}
	_assert(Inv.equipped_unique(bow_slots).size() == 1, "inventory: bow counted once in unique list")
	_assert(absf(Inv.bonus_sum(bow_slots, 4, "ranged_dmg") - 0.12) < 0.001, "inventory: bow bonus once")
	_assert(absf(Inv.range_bonus(bow_slots, 4) - 30.0) < 0.01, "inventory: bow range bonus once")
	_assert(absf(Inv.range_bonus(bow_slots, 2) - 0.0) < 0.001, "inventory: wrong class gets no bow bonus")
	var mix_slots := {"right": {"id": "sword", "tier": 2}, "left": {"id": "shield", "tier": 3}, "armor": {"id": "armor", "tier": 3}}
	_assert(absf(Inv.bonus_sum(mix_slots, 2, "melee_dmg") - 0.09) < 0.001 and absf(Inv.bonus_sum(mix_slots, 2, "hp") - 0.04) < 0.001 and Inv.armor_extra(mix_slots, 2) == 1, "inventory: sword/shield/armor bonuses independent")
	var lt: Dictionary = Inv.legacy_tiers(bow_slots)
	_assert(int(lt.get("weapon", 0)) == 3 and int(lt.get("armor", 0)) == 0, "inventory: legacy tiers from bow pair")
	# --- Покупка зелий через модуль: отказ, успех, апгрейд стака, лимит слота/стака ---
	var potions: Array = []
	var gold := 10
	var deny: Dictionary = Inv.apply_potion_purchase(potions, gold, {"kind": "potion", "id": "rage", "tier": 1, "cost": 18}, 2)
	_assert(not bool(deny.get("ok", true)) and potions.is_empty(), "inventory: potion refusal leaves state untouched")
	var buy1: Dictionary = Inv.apply_potion_purchase(potions, 100, {"kind": "potion", "id": "rage", "tier": 1, "cost": 18}, 2)
	_assert(bool(buy1.get("ok", false)) and int(buy1.get("gold_after", 0)) == 82 and potions.size() == 1 and int((potions[0] as Dictionary).get("count", 0)) == 1, "inventory: potion purchase cost 18 once")
	_assert(Inv.potion_count(potions, "rage") == 1 and Inv.potion_tier(potions, "rage") == 1 and Inv.potion_total(potions) == 1, "inventory: potion counters")
	# Стак из 2 зелий I: покупка II стоит (23-18)*2+23 = 33.
	(potions[0] as Dictionary)["count"] = 2
	_assert(Inv.potion_purchase_cost(potions, "rage", 2, 1.0) == 33, "inventory: stack upgrade cost for 2 doses")
	_assert(Inv.potion_purchase_cost(potions, "rage", 0, 1.0) == 0 and Inv.potion_purchase_cost(potions, "nope", 1, 1.0) == 0, "inventory: invalid potion cost rejected")
	var up: Dictionary = Inv.apply_potion_purchase(potions, 50, {"kind": "potion", "id": "rage", "tier": 2, "cost": 33}, 2)
	_assert(bool(up.get("ok", false)) and int(up.get("gold_after", 0)) == 17 and int((potions[0] as Dictionary).get("count", 0)) == 3 and int((potions[0] as Dictionary).get("tier", 0)) == 2, "inventory: stack upgrade applies to whole stack")
	var lower: Dictionary = Inv.apply_potion_purchase(potions, 50, {"kind": "potion", "id": "rage", "tier": 1, "cost": 18}, 2)
	_assert(not bool(lower.get("ok", true)) and int((potions[0] as Dictionary).get("count", 0)) == 3, "inventory: cannot buy lower tier into higher stack")
	(potions[0] as Dictionary)["count"] = 10
	_assert(Inv.potion_purchase_cost(potions, "rage", 2, 1.0) == 0, "inventory: full stack blocks cost")
	var full: Dictionary = Inv.apply_potion_purchase(potions, 50, {"kind": "potion", "id": "rage", "tier": 2, "cost": 23}, 2)
	_assert(not bool(full.get("ok", true)) and int((potions[0] as Dictionary).get("count", 0)) == 10, "inventory: full stack blocks purchase")
	(potions[0] as Dictionary)["count"] = 1
	var second: Dictionary = Inv.apply_potion_purchase(potions, 50, {"kind": "potion", "id": "swift", "tier": 1, "cost": 14}, 2)
	_assert(bool(second.get("ok", false)) and potions.size() == 2, "inventory: second potion slot")
	var third: Dictionary = Inv.apply_potion_purchase(potions, 50, {"kind": "potion", "id": "vigor", "tier": 1, "cost": 12}, 2)
	_assert(not bool(third.get("ok", true)) and potions.size() == 2, "inventory: third slot blocked")
	# Использование: расход 1 дозы, пустой стак освобождает слот.
	(potions[0] as Dictionary)["count"] = 1
	var use1: Dictionary = Inv.use_potion(potions, "rage")
	_assert(bool(use1.get("ok", false)) and int(use1.get("tier", 0)) == 2 and potions.size() == 1 and Inv.potion_count(potions, "rage") == 0, "inventory: use potion decrements and frees slot")
	_assert(not bool(Inv.use_potion(potions, "rage").get("ok", true)), "inventory: using absent potion fails")
	# --- Покупка/продажа снаряжения через модуль ---
	var gs: Dictionary = {}
	var gdeny: Dictionary = Inv.apply_gear_purchase(gs, 10, {"kind": "gear", "id": "sword", "tier": 1, "cost": 45}, 1.0)
	_assert(not bool(gdeny.get("ok", true)) and gs.is_empty(), "inventory: gear refusal leaves state untouched")
	var gbad: Dictionary = Inv.apply_gear_purchase(gs, 100, {"kind": "gear", "id": "mystery", "tier": 1, "cost": 1}, 1.0)
	_assert(not bool(gbad.get("ok", true)) and gs.is_empty(), "inventory: unknown gear rejected")
	var gbuy: Dictionary = Inv.apply_gear_purchase(gs, 100, {"kind": "gear", "id": "sword", "tier": 1, "cost": 45}, 1.0)
	_assert(bool(gbuy.get("ok", false)) and int(gbuy.get("gold_after", 0)) == 55 and str(Inv.slot_item(gs, "right").get("id", "")) == "sword", "inventory: sword purchase right hand")
	var gshield: Dictionary = Inv.apply_gear_purchase(gs, 55, {"kind": "gear", "id": "shield", "tier": 1, "cost": 35}, 1.0)
	_assert(bool(gshield.get("ok", false)) and int(gshield.get("gold_after", 0)) == 20 and str(Inv.slot_item(gs, "left").get("id", "")) == "shield", "inventory: shield purchase left hand")
	# Замена меча на апгрейд с зачётом: меч II стоит 95, старый меч I зачитывается 45 → 50.
	gs = {"right": {"id": "sword", "tier": 1}}
	var gup: Dictionary = Inv.apply_gear_purchase(gs, 50, {"kind": "gear", "id": "sword", "tier": 2, "cost": 50}, 1.0)
	_assert(bool(gup.get("ok", false)) and bool(gup.get("upgraded", false)) and int(gup.get("refund", 0)) == 0 and int(gup.get("gold_after", 0)) == 0 and int(Inv.slot_item(gs, "right").get("tier", 0)) == 2, "inventory: sword upgrade trade-in")
	# Замена другого предмета продаёт старый за 50%; лук занимает обе руки и продаёт меч+щит.
	gs = {"right": {"id": "sword", "tier": 1}, "left": {"id": "shield", "tier": 1}, "armor": {"id": "armor", "tier": 1}}
	var gbow: Dictionary = Inv.apply_gear_purchase(gs, 100, {"kind": "gear", "id": "bow", "tier": 1, "cost": 55}, 1.0)
	var exp_refund: int = int(round(45 * 0.5)) + int(round(35 * 0.5))
	_assert(bool(gbow.get("ok", false)) and int(gbow.get("sold_count", 0)) == 2 and int(gbow.get("refund", 0)) == exp_refund and int(gbow.get("gold_after", 0)) == 100 - 55 + exp_refund, "inventory: bow sells both hands at 50%")
	_assert(str(Inv.slot_item(gs, "right").get("id", "")) == "bow" and str(Inv.slot_item(gs, "left").get("id", "")) == "bow" and str(Inv.slot_item(gs, "armor").get("id", "")) == "armor", "inventory: bow occupies both hands, armor kept")
	var gbow2: Dictionary = Inv.apply_gear_purchase(gs, 110, {"kind": "gear", "id": "bow", "tier": 2, "cost": 110}, 1.0)
	_assert(bool(gbow2.get("ok", false)) and bool(gbow2.get("upgraded", false)) and int(gbow2.get("sold_count", 0)) == 0 and int(Inv.slot_item(gs, "left").get("tier", 0)) == 2, "inventory: bow upgrade keeps both hands")
	# Продажа слота.
	var sold: Dictionary = Inv.sell_slot(gs, "left", 1.0)
	var sell_gs: Dictionary = gs
	# (gs содержит лук; продаём armor, чтобы проверить 50%)
	var sold_armor: Dictionary = Inv.sell_slot(sell_gs, "armor", 1.0)
	_assert(bool(sold.get("sold", false)) and int(sold.get("refund", 0)) == int(round(110 * 0.5)) and int(sold_armor.get("refund", 0)) == 20 and not sell_gs.has("armor"), "inventory: sell slot refund 50% and clear")
	var sold_empty: Dictionary = Inv.sell_slot(sell_gs, "armor", 1.0)
	_assert(not bool(sold_empty.get("sold", true)) and int(sold_empty.get("refund", -1)) == 0, "inventory: sell empty slot no-op")
	# --- Интеграция с гоблином: снимок/смерть/воскрешение и лидер в кампании ---
	var a = G.new()
	a.goblin_type = G.GoblinType.ARCHER
	a._apply_type_base_stats()
	a._recalc_stats()
	var ar_base: float = float(a.attack_range)
	a.gear_slots = {"right": {"id": "bow", "tier": 2}, "left": {"id": "bow", "tier": 2}}
	a._sync_legacy_gear_tiers()
	a._recalc_stats()
	_assert(absf(a.attack_range - ar_base - 20.0) < 0.01 and a.gear_weapon_tier == 2 and a.gear_armor_tier == 0, "inventory: goblin recalc uses module for bow")
	var asnap: Dictionary = a.make_snapshot()
	var a2 = G.new()
	a2.goblin_type = G.GoblinType.ARCHER
	a2._apply_type_base_stats()
	a2.apply_snapshot(asnap)
	_assert(str(a2.gear_item("right").get("id", "")) == "bow" and str(a2.gear_item("left").get("id", "")) == "bow" and absf(a2.attack_range - a.attack_range) < 0.01, "inventory: snapshot roundtrip keeps bow and bonus")
	# Неизвестный предмет и неполная пара лука в снимке не ломают загрузку.
	asnap["gear_slots"] = {"right": {"id": "ghost", "tier": 2}, "left": {"id": "bow", "tier": 1}}
	var a3 = G.new()
	a3.goblin_type = G.GoblinType.ARCHER
	a3._apply_type_base_stats()
	a3.apply_snapshot(asnap)
	_assert(str(a3.gear_item("right").get("id", "")) == "bow" and str(a3.gear_item("left").get("id", "")) == "bow" and int(a3.gear_item("right").get("tier", 0)) == 1, "inventory: snapshot normalizes unknown and completes partial bow")
	a.free(); a2.free(); a3.free()

func _test_stage1_telemetry_fixes() -> void:
	var G = load("res://scripts/goblin.gd")
	var MainScript = load("res://scripts/main.gd")
	# 1) Событийные записи не должны подменять последнее выбранное действие (_last_choice_action).
	var g = G.new()
	var sw = StubWorld.new()
	g.world = sw
	g._last_choice_action = "explore"
	g._record_decision("attack_hit", "combat_event", 0.0, null, {})
	g._record_decision("pickup_gold", "gold_event", 0.0, null, {})
	_assert(g._last_choice_action == "explore", "stage1: event decisions keep last chosen action")
	_assert(not sw.recorded_decisions.is_empty() and str(sw.recorded_decisions[0].get("prev_action", "")) == "explore", "stage1: event decision prev_action is the chosen action")
	g._record_decision("eat_food", "utility", 1.0, null, {})
	_assert(g._last_choice_action == "explore", "stage1: _record_decision does not mutate _last_choice_action")
	_assert(str(g._last_logged_action) == "eat_food", "stage1: _last_logged_action tracks last recorded decision")
	g.free(); sw.free()
	# 2) Агрегаты набегов переживают обрезку журнала событий и сбрасываются при новом запуске.
	var main = MainScript.new()
	main.headless_data_only = true
	var v = StubLootVillage.new()
	for i in range(70):
		main.notify_village_loot(v, null, {"treasury": 2 + (i % 3), "kind": "house", "looted": false})
		main.record_world_event("filler", {"i": i})
	_assert(main.total_village_raids == 70, "stage1: total raids accumulates")
	_assert(main.total_village_raid_income == 209, "stage1: raid income accumulates")
	_assert(main.raid_thefts.size() == main.RAID_THEFTS_MAX and main.raid_thefts_truncated, "stage1: theft list capped separately")
	main.telemetry_log.reset()
	_assert(main.world_event_log.is_empty() and main.total_village_raids == 70 and main.total_village_raid_income == 209, "stage1: aggregates survive journal truncation")
	main.total_village_raids = 0
	main.total_village_raid_income = 0
	main.raid_thefts.clear()
	main.raid_thefts_truncated = false
	v.free(); main.free()

func _test_region_majority() -> void:
	var map = load("res://scripts/map_generator.gd").new()
	map.map_width = 9
	map.map_height = 9
	map.border_thickness = 1
	map.regions.assign([{}, {}, {}])
	for y in range(9):
		var row := []
		for x in range(9):
			row.append((x * x + y * x + y) % 3)
		map.region_grid.append(row)
	for pass_id in range(2):
		var expected: Array = map.region_grid.duplicate(true)
		for y in range(2, 7):
			for x in range(2, 7):
				var votes := [0, 0, 0]
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						votes[map.region_grid[y + dy][x + dx]] += 1
				if votes.max() >= 5:
					expected[y][x] = votes.find(votes.max())
		map._smooth_region_grid()
		_assert(map.region_grid == expected, "majority, edges and ties on pass %d" % pass_id)
	map.free()

func _test_lair_snap_rejection() -> void:
	var map := preload("res://scripts/map_generator.gd").new()
	map.map_width = 11
	map.map_height = 11
	map._init_grid()
	var plan := preload("res://scripts/world/world_generator.gd").new(map)
	for y in range(4, 7):
		for x in range(4, 7):
			map.grid[y][x] = 1
	# Старый поиск привязывал попытку к ближайшей клетке. У неё
	# в пределах площадки остаётся стена или край карты.
	for cell in [Vector2i(4, 4), Vector2i(5, 5), Vector2i(-1, 5), Vector2i(11, 11), Vector2i(-25, 0)]:
		var snapped := plan._snap_world_pos(map.grid_to_world(cell))
		_assert(not plan.footprint_clear(snapped), "blocked lair attempt %s" % cell)
	_assert(plan.footprint_clear(map.grid_to_world(Vector2i(2, 2))), "open lair footprint")
	map.free()

func _test_raid_filtering() -> void:
	var world := StubWorld.new()
	var king := StubKing.new()
	var g := preload("res://scripts/goblin.gd").new()
	g.world = world
	g.king = king
	g.hp = g.max_hp
	g.personality = "greedy"
	g.attack_damage = 50
	var village := preload("res://scripts/village.gd").new()
	village.village_id = 1
	village.position = Vector2(280, 0)
	world.villages_list = [village]
	_assert(g._find_raid_candidate().get("village") == village, "greedy raid includes radius boundary")
	village.position.x += 1
	_assert(g._find_raid_candidate().is_empty(), "unmarked village beyond radius")
	village.position.x = 100
	var mark := preload("res://scripts/stimulus.gd").new()
	mark.target_village = 2
	world.stimuli_list = [mark]
	_assert(g._find_raid_candidate().is_empty(), "unavailable marker blocks unrelated greedy raid")
	g.personality = "normal"
	g.drives["greed"] = 0.0
	mark.target_village = 1
	village.position.x = g.RAID_MARKED_RADIUS
	_assert(g._find_raid_candidate().get("marked", false), "marked raid ignores greed at radius boundary")
	village.position.x += 1
	_assert(g._find_raid_candidate().is_empty(), "marker respects maximum radius")
	mark.free()
	village.free()
	g.free()
	king.free()
	world.free()

func _test_stage7c_optimizations() -> void:
	var G = load("res://scripts/goblin.gd")
	var MainScript = load("res://scripts/main.gd")
	var LWR = preload("res://scripts/live_run_writer.gd")
	# 1) gzip-сжатие: поток читается стандартным распаковщиком (Python gzip), пустой вход — пустой выход.
	var sample: String = ""
	for i in range(500):
		sample += "{\"action\":\"attack\",\"reason\":\"too_risky_ratio\",\"score\":1.2345}\n"
	var raw: PackedByteArray = sample.to_utf8_buffer()
	var gz: PackedByteArray = LWR.gzip(raw)
	_assert(gz.size() > 0 and gz.size() < raw.size(), "stage7c: gzip shrinks telemetry payload")
	_assert(gz.slice(0, 2).hex_encode() == "1f8b", "stage7c: gzip stream has gzip magic header")
	var gz0: PackedByteArray = LWR.gzip(PackedByteArray())
	_assert(gz0.size() > 0 and gz0.size() < 32 and gz0.slice(0, 2).hex_encode() == "1f8b", "stage7c: empty input yields valid tiny gzip")
	# Распаковка тем же StreamPeerGZIP (обратная операция) даёт исходный текст.
	var up := StreamPeerGZIP.new()
	_assert(up.start_decompression() == OK, "stage7c: gzip decompressor starts")
	_assert(up.put_data(gz) == OK, "stage7c: gzip decompressor accepts stream")
	# finish() — только для компрессии; декомпрессор читает данные по мере поступления.
	var avail: int = up.get_available_bytes()
	_assert(avail == raw.size(), "stage7c: gzip roundtrip restores exact byte count")
	if avail > 0:
		var res: Array = up.get_data(avail)
		_assert(int(res[0]) == OK and (res[1] as PackedByteArray) == raw, "stage7c: gzip roundtrip restores exact bytes")
	# 2) Асинхронный писатель live-run: запись в фоне публикует файл, завершение дожидается.
	var tmp_dir: String = "user://test-live-7c-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(tmp_dir)
	var writer = LWR.new()
	var payload: Dictionary = {"session_id": "stage7c-test", "telemetry_schema": 2, "decisions": [{"action": "idle", "score": 0.5}]}
	var out_path: String = tmp_dir + "/stage7c.json.gz"
	_assert(writer.write_async(payload, out_path) == true, "stage7c: async live write accepted")
	_assert(writer.is_busy(), "stage7c: async live write runs in background")
	writer.wait_idle()
	_assert(FileAccess.file_exists(out_path) and not FileAccess.file_exists(out_path + ".tmp"), "stage7c: async live write publishes .json.gz atomically")
	# Синхронная запись (финализация) всегда доступна и перезаписывает файл.
	_assert(writer.write_sync(payload, out_path) == true, "stage7c: sync live write accepted")
	_assert(FileAccess.file_exists(out_path), "stage7c: sync live write publishes file")
	DirAccess.remove_absolute(out_path)
	DirAccess.remove_absolute(tmp_dir)
	# 3) LOD гоблина: полосы по расстоянию до короля + ограничение частоты перерисовки.
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	var sw = StubWorld.new()
	var king = StubKing.new()
	g.world = sw
	g.king = king
	king.global_position = Vector2.ZERO
	g.global_position = Vector2.ZERO
	g._lod_recalc_acc = 0.0
	g._update_lod(0.6)
	_assert(g._lod_level == 0, "stage7c: goblin near king stays in LOD 0")
	g.global_position = Vector2(900, 0)
	g._lod_recalc_acc = 0.0
	g._update_lod(0.6)
	_assert(g._lod_level == 2, "stage7c: goblin 900px from king drops to LOD 2")
	g.global_position = Vector2(2000, 0)
	g._lod_recalc_acc = 0.0
	g._update_lod(0.6)
	_assert(g._lod_level == 3, "stage7c: goblin 2000px from king drops to LOD 3")
	g.global_position = Vector2(600, 0)
	g._lod_recalc_acc = 0.0
	g._update_lod(0.6)
	_assert(g._lod_level == 1, "stage7c: goblin 600px from king drops to LOD 1")
	g._lod_level = 0
	var prev_data: bool = RunMetrics.data_only
	RunMetrics.data_only = false
	var frame_now: int = Engine.get_process_frames()
	_assert(g._redraw_allowed(), "stage7c: LOD 0 allows redraw every frame")
	g._lod_level = 1
	_assert(g._redraw_allowed() == (frame_now % 2 == 0), "stage7c: LOD 1 allows redraw every 2nd frame")
	g._lod_level = 2
	_assert(g._redraw_allowed() == (frame_now % 4 == 0), "stage7c: LOD 2 allows redraw every 4th frame")
	g._lod_level = 3
	_assert(g._redraw_allowed() == (frame_now % 12 == 0), "stage7c: LOD 3 allows redraw every 12th frame")
	_assert(G.LOD_REDRAW_STEP[0] < G.LOD_REDRAW_STEP[1] and G.LOD_REDRAW_STEP[1] < G.LOD_REDRAW_STEP[2] and G.LOD_REDRAW_STEP[2] < G.LOD_REDRAW_STEP[3], "stage7c: redraw steps grow with distance")
	RunMetrics.data_only = true
	g._lod_level = 0
	_assert(not g._redraw_allowed(), "stage7c: data-only disables redraw")
	RunMetrics.data_only = prev_data
	g.free(); king.free(); sw.free()
	# 3b) Враги: полосы LOD остаются как в 7B (0/1/2). Четвёртая полоса (>1400 px,
	# тик 0.2 с) отклонена на A/B: даже с накопленной дельтой сдвиг фазы тика менял
	# исходы на 12/30 сидов — поведение/RNG этапа 7C не должны меняться.
	var E = load("res://scripts/enemy.gd")
	var e = E.new()
	var sw_e = StubWorld.new()
	var king_e = StubKing.new()
	e.world = sw_e
	e.king = king_e
	king_e.global_position = Vector2.ZERO
	e.global_position = Vector2(100, 0)
	e._update_lod()
	_assert(e._lod_level == 0, "stage7c: enemy near king stays in LOD 0")
	e.global_position = Vector2(900, 0)
	e._update_lod()
	_assert(e._lod_level == 2, "stage7c: enemy 900px from king drops to LOD 2")
	e.global_position = Vector2(1500, 0)
	e._update_lod()
	_assert(e._lod_level == 2, "stage7c: enemy keeps 3 LOD bands (1500px stays LOD 2)")
	e.state = E.EnemyState.CHASE
	e._update_lod()
	_assert(e._lod_level == 0, "stage7c: chasing enemy ignores distance (LOD 0)")
	e.free(); king_e.free(); sw_e.free()
	# 4) Пул всплывающих текстов: без Label.new() на каждый удар + данные не трогаются.
	var main = MainScript.new()
	main.headless_data_only = false
	RunMetrics.data_only = false
	var labels_before: int = main._float_labels.size()
	main.spawn_float_text(Vector2(10, 10), "-5", Color(1, 0, 0))
	_assert(main._float_labels.size() > labels_before, "stage7c: float text pool allocates labels lazily")
	_assert(main._float_labels.size() <= main.FLOAT_TEXT_MAX, "stage7c: float text pool capped")
	# После спавна слот 0 занят (время жизни >= 0), а после тика до конца срока — свободен.
	var slot0: Label = main._float_labels[0]
	_assert(main._float_t[0] == 0.0 and slot0 != null and slot0.text == "-5", "stage7c: float text slot armed with content")
	main._tick_float_texts(main.FLOAT_TEXT_LIFETIME + 0.01)
	_assert(main._float_t[0] < 0.0 and not slot0.visible, "stage7c: expired float text returns to pool")
	RunMetrics.data_only = prev_data
	main.free()
	print("[TEST] stage7c done")

func _test_stage10_11_extraction() -> void:
	# Шаг 10: скоринг атаки/логова вынесен в GoblinCombatPlanner (формулы, ветки и
	# побочные эффекты перенесены побитово). Шаг 11: исполнение — в GoblinActions.
	var G = load("res://scripts/goblin.gd")
	var CP = load("res://scripts/goblin_combat_planner.gd")
	var GA = load("res://scripts/goblin_actions.gd")
	var stub = StubWorld.new()
	var sk = StubKing.new()
	sk.has_target = false
	sk.free_slot_available = false
	sk.global_position = Vector2.ZERO
	var g = G.new()
	g.alive = true
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g.personality = "normal"
	g._recalc_stats()
	g.hp = g.max_hp
	g.global_position = Vector2.ZERO
	g.world = stub
	g.king = sk
	g.map = StubSquadMap.new()
	g.state = G.State.WANDER
	g.carry_motivation = 40.0
	stub.goblins_list = [g]
	g._update_drives(0.1)

	# 10a) Активный engage-lock: план не считается, состояние выбора и кулдаун NO_ATTACK не трогаются.
	g._engage_lock_cd = 1.0
	var st1: Dictionary = {"candidates": [], "best_score": 0.5, "best_action": "gold"}
	var plan1: Dictionary = CP.evaluate_attack_candidate(g, "", st1)
	_assert(plan1.is_empty(), "stage10: engage lock yields empty attack plan")
	_assert(st1["best_score"] == 0.5 and st1["best_action"] == "gold", "stage10: engage lock keeps choice state")
	_assert(g._no_attack_log_cd == 0.0, "stage10: engage lock skips NO_ATTACK diagnostics")
	g._engage_lock_cd = 0.0

	# 10b) Ветка без цели: как раньше тикает кулдаун NO_ATTACK, кандидат не добавляется.
	g._no_attack_log_cd = 1.0
	var st2: Dictionary = {"candidates": [], "best_score": 0.5, "best_action": "gold"}
	var plan2: Dictionary = CP.evaluate_attack_candidate(g, "", st2)
	_assert(is_equal_approx(g._no_attack_log_cd, 0.7), "stage10: no-plan branch ticks NO_ATTACK cooldown")
	_assert(plan2.is_empty() and (st2["candidates"] as Array).is_empty(), "stage10: no-plan branch appends no candidate")

	# 10c) Логово: без логов и под атакой без награды — ни плана, ни кандидатов.
	var st3: Dictionary = {"candidates": [], "best_score": 0.5, "best_action": "gold"}
	var lair_plan: Dictionary = CP.evaluate_lair_candidate(g, "", false, st3)
	_assert(lair_plan.is_empty() and (st3["candidates"] as Array).is_empty(), "stage10: no lairs appends no candidate")
	var st4: Dictionary = {"candidates": [], "best_score": 0.5, "best_action": "gold"}
	var lair_plan4: Dictionary = CP.evaluate_lair_candidate(g, "", true, st4)
	_assert(lair_plan4.is_empty() and (st4["candidates"] as Array).is_empty(), "stage10: under attack without bounty appends nothing")

	# 10d) Интеграция: полный _decide() через новые вызовы выбирает золото, как до раскола.
	var S = load("res://scripts/stimulus.gd")
	stub.filter_stimuli_by_kind = true
	stub.stimuli_list = [_gold_stim(S, Vector2(120, 0), false)]
	g._current_choice = ""
	g._needs_commit_cd = 0.0
	g._decide()
	_assert(str(g._current_choice) == "gold", "stage10: _decide via extracted scoring picks gold")

	# 11) GoblinActions.execute — прежний match best_action (порядок вызовов сохранён).
	g.state = G.State.GUARDING
	g.path = PackedVector2Array()
	var before_w: int = int(g.action_history.get("wander", 0))
	GA.execute(g, {"best_action": "wander"})
	_assert(g.state == G.State.WANDER, "stage11: wander executes to WANDER state")
	_assert(int(g.action_history.get("wander", 0)) == before_w + 1, "stage11: execute records action history")
	g._attack_target = null
	g._attack_commit_cd = 0.0
	GA.execute(g, {"best_action": "attack", "plan": {"ratio": 1.5, "required": 1.0}})
	_assert(g.state == G.State.ATTACKING, "stage11: attack enters ATTACKING")
	_assert(is_equal_approx(g._attack_commit_cd, g.ATTACK_COMMIT_TIME), "stage11: attack sets commit cooldown")
	g.state = G.State.IDLE
	GA.execute(g, {"best_action": "collect_key", "chosen_cand": {"pos": Vector2(50, 60), "index": 2}})
	_assert(g._exp_goal_kind == "collect_key", "stage11: collect_key sets expedition intent")
	_assert(g._exp_goal_index == 2 and g._exp_goal_pos == Vector2(50, 60), "stage11: collect_key reads chosen candidate")
	_assert(g.state == G.State.GATHERING, "stage11: collect_key enters GATHERING")
	g.free()
	sk.free()
	stub.free()
	print("[TEST] stage10_11 done")

func _test_stage8_map_320x240() -> void:
	# Этап 8: дефолт 320×240 (×4 площади) — регионы 16, деревни 6–7, логова
	# 16–18, боссы-POI 2–3, связность маршрута и детерминизм по сиду.
	var M = load("res://scripts/map_generator.gd")
	var m = M.new()
	m.map_seed = 555
	m.generate()
	_assert(m.map_width == 320 and m.map_height == 240, "stage8: default map is 320x240")
	_assert(m.regions.size() >= 14 and m.regions.size() <= 18,
		"stage8: regions 14-18 on 76800 cells (got %d)" % m.regions.size())
	_assert(m.route_regions.size() >= 4, "stage8: route crosses several regions")
	_assert(not m.get_path_world(m.grid_to_world(m.start_cell) + Vector2(16, 16),
		m.grid_to_world(m.finish_cell) + Vector2(16, 16)).is_empty(), "stage8: AStar path exists")
	_assert(m.finish_cell.x - m.start_cell.x >= m.map_width / 2, "stage8: finish far from start")
	# Детерминизм: тот же сид на том же размере даёт ту же генерацию.
	var m2 = M.new()
	m2.map_seed = 555
	m2.generate()
	_assert(m2.start_cell == m.start_cell and m2.finish_cell == m.finish_cell
		and m2.regions.size() == m.regions.size() and m2.route_cells.size() == m.route_cells.size(),
		"stage8: same seed regenerates identically")
	m2.free()
	# Размещение контента на большой карте.
	var WG = load("res://scripts/world/world_generator.gd")
	var plan = WG.new(m)
	plan.generate()
	_assert(plan.villages.size() == 8,
		"stage8: villages 8 (got %d, skipped %d)" % [plan.villages.size(), plan.skipped.size()])
	_assert(plan.lairs.size() == 22,
		"stage8: lairs 22 (got %d)" % plan.lairs.size())
	# Этап C: новые логова по t-окнам/биомам + валидные kind.
	var LairS = load("res://scripts/lair.gd")
	var all_lair_cfg: Dictionary = LairS.get_config_all()
	var new_lair_kinds: Array = ["rot_hollow", "bog_hollow", "ogre_cave", "rot_grove", "troll_ravine"]
	var seen_new_kinds: Dictionary = {}
	var bad_lair_kind: bool = false
	for site in plan.lairs:
		if not all_lair_cfg.has(site.kind):
			bad_lair_kind = true
		if new_lair_kinds.has(site.kind):
			seen_new_kinds[site.kind] = int(seen_new_kinds.get(site.kind, 0)) + 1
	_assert(not bad_lair_kind, "stageC: все логова плана есть в Lair.CONFIG")
	_assert(not seen_new_kinds.is_empty(), "stageC: новые логова этапа C встречаются на карте 320x240")
	var early_types: Array = []
	for d: Dictionary in plan._eligible_lair_defs(0.10):
		early_types.append(d["type"])
	_assert(not early_types.has("rot_hollow") and not early_types.has("rot_grove") and not early_types.has("troll_ravine"),
		"stageC: ранний t не содержит поздних логов")
	var mid_types: Array = []
	for d: Dictionary in plan._eligible_lair_defs(0.30):
		mid_types.append(d["type"])
	_assert(mid_types.has("rot_hollow") and mid_types.has("bog_hollow"), "stageC: t=0.30 открывает rot_hollow и bog_hollow")
	var late_types: Array = []
	for d: Dictionary in plan._eligible_lair_defs(0.80):
		late_types.append(d["type"])
	_assert(late_types.has("rot_grove") and late_types.has("troll_ravine"), "stageC: t=0.80 открывает rot_grove и troll_ravine")
	_assert(plan.bosses.size() >= 2 and plan.bosses.size() <= 3,
		"stage8: bosses 2-3 (got %d)" % plan.bosses.size())
	for b: Dictionary in plan.bosses:
		var btype: int = int(b["type"])
		_assert(btype == 18 or btype == 22 or btype == 23, "stage8: boss type is T7+ POI (got %d)" % btype)
		var cell: Vector2i = m.world_to_grid(b["pos"])
		_assert(m.get_route_distance_cell(cell) >= 8, "stage8: boss stands off the route")
		_assert(m.is_walkable(cell), "stage8: boss spot walkable")
	m.free()
	print("[TEST] stage8 done")

func _test_stage9_world_facade() -> void:
	# Этап 9: фасад goblin→world — адаптация duck-typing и passthrough без
	# изменения поведения (все обращения goblin.gd идут через GWApi).
	var GWApi = preload("res://scripts/goblin_world_api.gd")
	# Адаптация: null-мир даёт false — прежний short-circuit `world != null and ...`.
	_assert(not GWApi.world_has_method(null, "inc_stat"), "stage9: world_has_method(null) is false")
	_assert(not GWApi.has_prop(null, "king"), "stage9: has_prop(null) is false")
	var stub = StubWorld.new()
	_assert(GWApi.world_has_method(stub, "inc_stat"), "stage9: stub capability detected")
	_assert(not GWApi.world_has_method(stub, "no_such_method"), "stage9: missing capability detected")
	_assert(GWApi.has_prop(stub, "stats"), "stage9: stub property detected")
	_assert(not GWApi.has_prop(stub, "no_such_prop"), "stage9: missing property detected")
	# Делегирование: вызовы фасада доходят до мира (счётчики/журнал стаба).
	GWApi.inc_stat(stub, "stage9_probe", 2)
	_assert(int(stub.stats.get("stage9_probe", 0)) == 2, "stage9: inc_stat delegates to world")
	GWApi.record_world_event(stub, "stage9_probe_event", {"x": 1})
	_assert(stub.world_events.size() > 0 and str(stub.world_events.back().get("event", "")) == "stage9_probe_event",
		"stage9: record_world_event delegates")
	_assert(GWApi.world_pressure_level(stub) == 0, "stage9: property passthrough")
	_assert(GWApi.get_goblins(stub) is Array, "stage9: query passthrough")
	stub.free()
	print("[TEST] stage9_world_facade done")

func _test_stage_b1_hooks() -> void:
	# Этап «Монстры B1»: H1 кайт, H4 режимы отступления, H6 реген, H7 ranged-кап —
	# поведение читается из данных каталога/pools.json, формулы боя не меняются.
	var EnemyS = load("res://scripts/enemy.gd")
	var ECat = load("res://scripts/enemy_catalog.gd")
	# --- H7: is_ranged_type == rules.ranged_types из pools.json (6 типов) ---
	var pools: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bestiary/pools.json"))
	var ranged_json: Array = []
	for rn: String in pools["rules"]["ranged_types"]:
		ranged_json.append(int(ECat.enum_index(rn)))
	ranged_json.sort()
	var ranged_helper: Array = []
	for ti in range(ECat.count()):
		if ECat.is_ranged_type(ti):
			ranged_helper.append(ti)
	_assert(ranged_helper == ranged_json, "stageB: is_ranged_type matches pools.json ranged_types")
	_assert(not ECat.is_ranged_type(ECat.enum_index("SICKLE_BANDIT")), "stageB: melee bandit is not ranged")
	# --- H1: кайт-режимы в CHASE ---
	var sm := StubSquadMap.new()
	var no_patrol: Array[Vector2] = []
	var sw := StubWorld.new()
	var sk := StubKing.new()
	sk.global_position = Vector2.ZERO
	var e = EnemyS.new()
	e.setup(sm, sk, sw, Vector2.ZERO, no_patrol)
	var tgt = DummyEnemy.new()
	# backoff: d=50 < kite_min_range=70 -> отход, дистанция растёт.
	e.global_position = Vector2.ZERO
	e.state = EnemyS.EnemyState.CHASE
	e._target = tgt
	e.kiting_mode = "backoff"
	e.kite_min_range = 70.0
	e.attack_range = 140.0
	tgt.global_position = Vector2(50, 0)
	var d0: float = e.global_position.distance_to(tgt.global_position)
	e._chase_and_attack(0.1)
	var d1: float = e.global_position.distance_to(tgt.global_position)
	_assert(d1 > d0, "stageB: backoff kites away when closer than kite_min_range")
	# hold: d=60 < attack_range=100 -> отход, не сближается.
	e.global_position = Vector2.ZERO
	e.state = EnemyS.EnemyState.CHASE
	e._target = tgt
	e.kiting_mode = "hold"
	e.attack_range = 100.0
	tgt.global_position = Vector2(60, 0)
	d0 = e.global_position.distance_to(tgt.global_position)
	e._chase_and_attack(0.1)
	d1 = e.global_position.distance_to(tgt.global_position)
	_assert(d1 > d0, "stageB: hold keeps attack_range distance")
	# none: d=60 < attack_range -> атака на месте, без движения (прежний non-archer путь).
	e.global_position = Vector2.ZERO
	e.state = EnemyS.EnemyState.CHASE
	e._target = tgt
	e.kiting_mode = "none"
	e.attack_range = 100.0
	tgt.global_position = Vector2(60, 0)
	d0 = e.global_position.distance_to(tgt.global_position)
	e._chase_and_attack(0.1)
	d1 = e.global_position.distance_to(tgt.global_position)
	_assert(absf(d1 - d0) < 0.001, "stageB: no kiting mode attacks without moving")
	# --- H4: never / default / ratio (stray) ---
	var lair := StubLair.new()
	lair.global_position = Vector2.ZERO
	var e2 = EnemyS.new()
	e2.setup(sm, sk, sw, Vector2.ZERO, no_patrol)
	e2.role = "resident"
	e2.lair = lair
	e2.retreat_mode_cfg = "never"
	e2.hp = int(e2.max_hp * 0.25)
	e2.take_damage(1)
	_assert(e2.state != EnemyS.EnemyState.RETREAT, "stageB: never mode blocks lair retreat")
	var e3 = EnemyS.new()
	e3.setup(sm, sk, sw, Vector2.ZERO, no_patrol)
	e3.role = "resident"
	e3.lair = lair
	e3.retreat_mode_cfg = "default"
	e3.hp = int(e3.max_hp * 0.25)
	e3.take_damage(1)
	_assert(e3.state == EnemyS.EnemyState.RETREAT, "stageB: default resident still retreats")
	var sw4 := StubWorld.new()
	var e4 = EnemyS.new()
	e4.setup(sm, sk, sw4, Vector2.ZERO, no_patrol)
	e4.role = "raider"
	e4.lair = null
	e4.retreat_mode_cfg = "ratio"
	e4.retreat_ratio_cfg = 0.35
	e4.hp = int(e4.max_hp * 0.30)
	e4.take_damage(1)
	_assert(e4.state == EnemyS.EnemyState.RETREAT, "stageB: ratio-mode stray retreats at low hp")
	var stray_events: Array = sw4.world_events.filter(func(ev): return str(ev.get("event", "")) == "stray_retreat_start")
	_assert(not stray_events.is_empty(), "stageB: stray retreat records event")
	# Прибытие stray — только по дистанции 36 px к home_pos, не мгновенно.
	e4.global_position = Vector2(220, 0)
	e4._act(0.0)
	_assert(e4.state == EnemyS.EnemyState.RETREAT, "stageB: stray does not arrive while away from home")
	e4.global_position = Vector2.ZERO
	e4._act(0.0)
	_assert(str(e4.role) == "raider", "stageB: stray arrival keeps original role")
	_assert(e4._retreat_cd > 0.0, "stageB: stray arrival sets retreat cooldown")
	# --- H6: реген только при живом логовом, вне боя, уступая лаир-хилу ---
	var e5 = EnemyS.new()
	e5.setup(sm, sk, sw, Vector2.ZERO, no_patrol)
	e5.max_hp = 100
	e5.hp = 80
	e5.regen_pct_per_sec = 1.0
	e5.lair = lair
	e5._regen_combat_timer = 0.0
	e5._lair_heal_timer = 0.0
	e5._process(10.0)
	_assert(e5.hp == 90, "stageB: H6 regens out of combat with live lair (hp=%d)" % e5.hp)
	e5.hp = 80
	e5._regen_combat_timer = 100.0
	e5._process(10.0)
	_assert(e5.hp == 80, "stageB: H6 pauses during combat window")
	e5.lair = null
	e5._regen_combat_timer = 0.0
	e5.hp = 80
	e5._process(10.0)
	_assert(e5.hp == 80, "stageB: H6 skips enemies without lair")
	var far_lair := StubLair.new()
	far_lair.global_position = Vector2(100000, 100000)
	e5.lair = far_lair
	e5._lair_heal_timer = 5.0
	e5.hp = 80
	e5._process(10.0)
	_assert(e5.hp == 80, "stageB: H6 yields to active lair healing (cap 2.5%/s)")
	# H6 + P4: боссы-стражи (lair=null) регенерируют у поста вне боя (проценты/с), не в CHASE и не сразу после урона.
	var eb = EnemyS.new()
	eb.enemy_type = ECat.enum_index("FALLEN_KNIGHT")
	eb.setup(sm, sk, sw, Vector2.ZERO, no_patrol)
	eb.role = "guard"
	eb.lair = null
	eb.max_hp = 1000
	eb.hp = 500
	eb._regen_combat_timer = 0.0
	eb.state = EnemyS.EnemyState.GUARD
	eb._process(10.0)
	_assert(eb.hp == 550, "P4 bosses: guard boss regens 0.5%%/s at post out of combat (hp=%d)" % eb.hp)
	eb.hp = 500
	eb.state = EnemyS.EnemyState.CHASE
	eb._regen_combat_timer = 0.0
	eb._process(10.0)
	_assert(eb.hp == 500, "P4 bosses: no regen in CHASE")
	eb.hp = 500
	eb.state = EnemyS.EnemyState.GUARD
	eb._regen_combat_timer = 100.0
	eb._process(10.0)
	_assert(eb.hp == 500, "P4 bosses: combat window pauses boss regen")
	eb.free()
	e.free(); e2.free(); e3.free(); e4.free(); e5.free()
	tgt.free(); lair.free(); far_lair.free(); sm.free(); sw.free(); sw4.free(); sk.free()
	print("[TEST] stage_b1_hooks done")

func _test_stage_b2_wave_pools() -> void:
	# Этап «Монстры B2»: загрузчик/валидатор tier-gated пулов волн давления.
	var WP = load("res://scripts/wave_pools.gd")
	var ECat = load("res://scripts/enemy_catalog.gd")
	var loaded: Dictionary = WP.load_pools()
	_assert(bool(loaded.get("ok", false)), "stageB2: pools.json загружается и валиден (%s)" % str(loaded.get("errors", [])))
	var rules: Dictionary = loaded.get("rules", {})
	_assert(int(rules.get("ranged_cap_total", -1)) == 3, "stageB2: ranged cap = 3")
	_assert(int(rules.get("heavy_slot_max", -1)) == 1 and int(rules.get("controller_slot_max", -1)) == 1, "stageB2: heavy/controller slot max = 1")
	var byb: Dictionary = loaded.get("by_biome", {})
	for b: String in ["meadow", "dark_forest", "bog", "rocky_ridge", "old_road"]:
		_assert(byb.has(b), "stageB2: biome %s есть в pools.json" % b)
	_assert(not byb.has("rock_cliff"), "stageB2: фантомный rock_cliff удалён")
	# --- окна по биому/давлению ---
	var w0: Dictionary = WP.pick_window(loaded, "meadow", 0)
	_assert(w0.get("types", []) == ["RAT", "FIELD_HARRIER"], "stageB2: meadow P0 — только T1 (без ROAD_RAIDER/ARCHER)")
	var w8: Dictionary = WP.pick_window(loaded, "meadow", 8)
	_assert((w8.get("types", []) as Array).has("ARCHER") and not (w8.get("types", []) as Array).has("ROAD_RAIDER"), "stageB2: meadow P8 — ARCHER без ROAD_RAIDER")
	var wb: Dictionary = WP.pick_window(loaded, "bog", 12)
	_assert((wb.get("types", []) as Array).has("MUSHROOM_SPROUT") and not (wb.get("types", []) as Array).has("ROAD_RAIDER"), "stageB2: bog — MUSHROOM_SPROUT вместо ROAD_RAIDER")
	var wr: Dictionary = WP.pick_window(loaded, "rocky_ridge", 20)
	_assert((wr.get("heavy", []) as Array).has("OGRE_FLAME"), "stageB2: rocky_ridge P20 — OGRE_FLAME в heavy")
	var wr16: Dictionary = WP.pick_window(loaded, "rocky_ridge", 16)
	_assert(not (wr16.get("types", []) as Array).has("OGRE_FLAME"), "stageB2: rocky_ridge P16 — без OGRE_FLAME")
	var wo: Dictionary = WP.pick_window(loaded, "old_road", 0)
	_assert((wo.get("types", []) as Array).has("RAT"), "stageB2: old_road P0 — раннее окно есть")
	var wunknown: Dictionary = WP.pick_window(loaded, "no_such_biome", 5)
	_assert(wunknown.get("types", []) == ["RAT", "FIELD_HARRIER"], "stageB2: неизвестный биом → meadow")
	var wbelow: Dictionary = WP.pick_window(loaded, "meadow", -5)
	_assert(not wbelow.is_empty(), "stageB2: давление ниже первого окна → самое слабое окно")
	var wabove: Dictionary = WP.pick_window(loaded, "meadow", 9999)
	_assert((wabove.get("heavy", []) as Array).has("MOSS_TROLL"), "stageB2: давление выше всех окон → последнее окно")
	# --- слоты heavy/controller и ranged-кап ---
	var slots: Dictionary = {"ranged": 0, "heavy": 0, "controller": 0}
	var wr32: Dictionary = WP.pick_window(loaded, "rocky_ridge", 32)
	seed(424242)
	var slot_fail: bool = false
	for _i in range(120):
		WP.pick_type(wr32.get("types", []), wr32, rules, slots)
		if int(slots.get("heavy", 0)) > 1 or int(slots.get("ranged", 0)) > 3 or int(slots.get("controller", 0)) > 1:
			slot_fail = true
	_assert(not slot_fail, "stageB2: heavy/ranged/controller слоты соблюдают капы в picks")
	_assert(int(slots.get("heavy", 0)) == 1, "stageB2: heavy реально выбирается в rocky_ridge P32")
	var slots2: Dictionary = {"ranged": 0, "heavy": 0, "controller": 0}
	var wdf: Dictionary = WP.pick_window(loaded, "dark_forest", 16)
	for _i in range(120):
		WP.pick_type(wdf.get("types", []), wdf, rules, slots2)
	_assert(int(slots2.get("controller", 0)) == 1, "stageB2: controller реально выбирается в dark_forest P16 и ≤1")
	# never_in_waves никогда не выбирается
	var rules_never: Dictionary = rules.duplicate(true)
	rules_never["never_in_waves"] = ["RAT"]
	var slots3: Dictionary = {"ranged": 0, "heavy": 0, "controller": 0}
	var never_fail: bool = false
	for _i in range(20):
		if WP.pick_type(w0.get("types", []), w0, rules_never, slots3) == "RAT":
			never_fail = true
	_assert(not never_fail, "stageB2: never_in_waves не попадает в волну")
	# --- fallback ---
	var fwin: Dictionary = WP.fallback_window("rocky_ridge")
	_assert((fwin.get("types", []) as Array).has("ROAD_RAIDER"), "stageB2: fallback-окно содержит прежний пул биома")
	_assert(not WP.fallback_window("nope").is_empty(), "stageB2: fallback неизвестного биома не пуст")
	var fslots: Dictionary = {"ranged": 0, "heavy": 0, "controller": 0}
	var fpick: String = WP.pick_type(fwin.get("types", []), fwin, WP.DEFAULT_RULES, fslots)
	_assert(ECat.enum_index(fpick) >= 0, "stageB2: pick_type по fallback возвращает тип")
	# --- негативная валидация ---
	var bad_status: Dictionary = loaded.duplicate(true)
	bad_status["status"] = "proposal"
	var v_status: Dictionary = WP.validate_pools(bad_status)
	_assert(not bool(v_status.get("ok", true)) and (v_status.get("errors", []) as Array).has("status_not_active"), "stageB2: proposal отвергается")
	var bad_boss: Dictionary = loaded.duplicate(true)
	(bad_boss["by_biome"]["meadow"][0]["types"] as Array).append("FALLEN_KNIGHT")
	var v_boss: Dictionary = WP.validate_pools(bad_boss)
	_assert(not bool(v_boss.get("ok", true)) and str(v_boss.get("errors", [])).contains("type_boss_in_waves"), "stageB2: босс в пуле отвергается")
	var bad_unknown: Dictionary = loaded.duplicate(true)
	(bad_unknown["by_biome"]["meadow"][0]["types"] as Array).append("NO_SUCH_MONSTER")
	var v_unknown: Dictionary = WP.validate_pools(bad_unknown)
	_assert(not bool(v_unknown.get("ok", true)) and str(v_unknown.get("errors", [])).contains("type_unknown"), "stageB2: неизвестный тип отвергается")
	var bad_gap: Dictionary = loaded.duplicate(true)
	bad_gap["by_biome"]["meadow"][1]["pressure_min"] = 9
	var v_gap: Dictionary = WP.validate_pools(bad_gap)
	_assert(not bool(v_gap.get("ok", true)) and str(v_gap.get("errors", [])).contains("window_gap"), "stageB2: дыра в окнах отвергается")
	var bad_heavy: Dictionary = loaded.duplicate(true)
	bad_heavy["by_biome"]["rocky_ridge"][2]["heavy"] = ["MOSS_TROLL"]
	var v_heavy: Dictionary = WP.validate_pools(bad_heavy)
	_assert(not bool(v_heavy.get("ok", true)) and str(v_heavy.get("errors", [])).contains("heavy_not_in_types"), "stageB2: heavy не из types отвергается")
	var bad_ranged: Dictionary = loaded.duplicate(true)
	bad_ranged["rules"]["ranged_types"] = ["ARCHER"]
	var v_ranged: Dictionary = WP.validate_pools(bad_ranged)
	_assert(not bool(v_ranged.get("ok", true)) and str(v_ranged.get("errors", [])).contains("type_ranged_not_listed"), "stageB2: ranged-тип вне ranged_types отвергается")
	_assert(WP.DEFAULT_RULES.has("ranged_cap_total"), "stageB2: DEFAULT_RULES для fallback заданы")
	print("[TEST] stage_b2_wave_pools done")

func _test_stage_c_lairs_guards_bosses() -> void:
	# Этап «Монстры C»: 5 новых логов, стражи экспедиции по биому, награда боссов-POI.
	var L = load("res://scripts/lair.gd")
	var ECat = load("res://scripts/enemy_catalog.gd")
	var Exp = load("res://scripts/expedition.gd")
	var MainScript = load("res://scripts/main.gd")
	var expected: Dictionary = {
		"rot_hollow": "BONE_SLIME",
		"bog_hollow": "DROWNED_ONE",
		"ogre_cave": "OGRE_FLAME",
		"rot_grove": "ROT_SAPLING",
		"troll_ravine": "MOSS_TROLL",
	}
	for lid: String in expected.keys():
		var cfg: Dictionary = L.get_config(lid)
		_assert(not cfg.is_empty(), "stageC: логово %s есть в Lair.CONFIG" % lid)
		var et_name: String = str(ECat.def_for(int(cfg.get("enemy_type", -1))).get("enum_name", ""))
		_assert(et_name == expected[lid], "stageC: %s -> %s (got %s)" % [lid, expected[lid], et_name])
		_assert(int(cfg.get("max_hp", 0)) >= 180 and int(cfg.get("bound_cap", 0)) >= 2, "stageC: %s hp/bound_cap разумны" % lid)
		_assert(float(cfg.get("retreat_hp_ratio", 0.0)) >= 0.24, "stageC: %s sally отступает" % lid)
		_assert(str(cfg.get("name_ru", "")) != "", "stageC: у %s есть имя_ru" % lid)
	for b: String in ["meadow", "dark_forest", "bog", "rocky_ridge", "old_road"]:
		var pack: Dictionary = Exp.GUARD_PACKS_BY_BIOME.get(b, {})
		_assert(not pack.is_empty(), "stageC: стражи биома %s заданы" % b)
		for kind: String in ["key", "cage"]:
			var types: Array = pack.get(kind, [])
			_assert(types.size() >= 2 and types.size() <= 4, "stageC: %s.%s 2-4 стража" % [b, kind])
			var bad_guard: bool = false
			for ti: Variant in types:
				if bool(ECat.def_for(int(ti)).get("is_boss", false)):
					bad_guard = true
			_assert(not bad_guard, "stageC: в стражах %s нет боссов" % b)
	_assert(Exp.GUARD_MAX_LEVEL == 7, "stageC: GUARD_MAX_LEVEL не изменён")
	_assert(int(MainScript.boss_kill_reward(18).get("gold", 0)) == 150 and int(MainScript.boss_kill_reward(18).get("exp", 0)) == 100,
		"stageC: босс T7 (18) даёт 150 зол./100 XP")
	_assert(int(MainScript.boss_kill_reward(22).get("gold", 0)) == 260 and int(MainScript.boss_kill_reward(23).get("exp", 0)) == 200,
		"stageC: боссы T9/T10 дают 260/200 награды")
	_assert(MainScript.boss_kill_reward(ECat.enum_index("RAT")).is_empty(), "stageC: обычный враг без босс-награды")
	_assert(MainScript.boss_kill_reward(-1).is_empty(), "stageC: некорректный тип без награды")
	print("[TEST] stage_c_lairs_guards_bosses done")

func _test_stage_world_balance_fixes() -> void:
	var L = load("res://scripts/lair.gd")
	var MainScript = load("res://scripts/main.gd")
	var EnemyS = load("res://scripts/enemy.gd")
	var MapGen = load("res://scripts/map_generator.gd")
	var C = load("res://scripts/world/caravan.gd")
	var MP = load("res://scripts/world/mini_poi.gd")
	var ECat = load("res://scripts/enemy_catalog.gd")
	# Логова: HP масштабируется от текущего P, оборона/укрепление усилены.
	var st = StubWorld.new()
	st.world_pressure_level = 0
	var l = L.new()
	l.setup(null, null, st, Vector2.ZERO, 1, 123)
	var hp0: int = l.max_hp
	st.world_pressure_level = 15
	l.tick(0.1)
	_assert(l.max_hp > int(round(float(hp0) * 1.5)), "balance: lair HP scales with current pressure")
	_assert(l.defense_allowance == int(L.get_config("rat_nest").get("defense_allowance", 0)) + 1,
		"balance: lair base defense allowance +1")
	l.reinforcement = 0
	for _i in range(7):
		l.reinforce()
	_assert(l.reinforcement == 5, "balance: lair reinforcement cap is 5")
	l.free()
	st.free()
	# Волны P15: размер 13, враги T6-7, дальники гарантированы.
	var pmap = MapGen.new()
	pmap.map_width = 24
	pmap.map_height = 18
	pmap.map_seed = 54321
	pmap.generate()
	var mw = MainScript.new()
	mw.map = pmap
	var KS = load("res://scripts/king_stretcher.gd")
	var k = KS.new()
	var rc: Vector2i = pmap.route_cells[pmap.route_cells.size() / 2]
	k.global_position = pmap.grid_to_world(rc) + Vector2(pmap.tile_size / 2.0, pmap.tile_size / 2.0)
	k.has_target = false
	mw.king = k
	mw.world_pressure_level = 15
	mw._spawn_pressure_wave()
	_assert(mw.enemies.size() == 13, "balance: P15 wave size 13 (got %d)" % mw.enemies.size())
	var rng15: int = 0
	var max_lv15: int = 0
	for e: Variant in mw.enemies:
		if ECat.is_ranged_type(int(e.enemy_type)):
			rng15 += 1
		max_lv15 = maxi(max_lv15, int(e.level))
	_assert(rng15 >= 1 and rng15 <= 3, "balance: P15 wave guarantees 1-3 ranged (got %d)" % rng15)
	_assert(max_lv15 >= 6, "balance: P15 wave enemy level >= 6 (got %d)" % max_lv15)
	# Респавн разрушенного логова через 240 с тем же id/типом.
	var spawn_center: Vector2 = pmap.grid_to_world(pmap.route_cells[pmap.route_cells.size() / 4]) + Vector2(16, 16)
	mw._place_poi("rat_nest", spawn_center)
	var l_resp = mw.lairs[0]
	var resp_id: int = int(l_resp.lair_id)
	l_resp.take_damage(999999)
	_assert(not l_resp.alive and mw._lair_respawns.size() == 1, "world: destroyed lair schedules respawn")
	mw._update_lair_respawns(241.0)
	var respawned_ok: bool = mw.lairs.size() == 1 and is_instance_valid(mw.lairs[0]) and bool(mw.lairs[0].alive) and int(mw.lairs[0].lair_id) == resp_id and str(mw.lairs[0].base_poi_type) == "rat_nest"
	_assert(respawned_ok and int(mw.sim_stats.get("lair_respawned", 0)) == 1, "world: lair respawns after delay with same id/type")
	mw.free(); k.free(); pmap.free()
	# Каратели: тайминги/награда и поиск до контакта.
	_assert(MainScript.PUNITIVE_WARNING_TIME == 40.0 and MainScript.PUNITIVE_REWARD_GOLD == 100 and MainScript.PUNITIVE_XP_REWARD == 40,
		"balance: punitive warning 40s, reward 100g/40xp")
	# Мирные активности: караван и мини-POI.
	var mp = MP.new()
	mp.setup("cache", Vector2(10, 20))
	_assert(mp.kind == "cache" and not mp.used, "world: mini poi setup")
	mp.free()
	var sm = StubSquadMap.new()
	var cv = C.new()
	cv.setup(sm, Vector2.ZERO, Vector2(10, 0), 1, 2)
	_assert(cv.gold >= 18 and cv.from_village == 1 and cv.to_village == 2, "world: caravan setup")
	cv.tick(1.0)
	_assert(not cv.alive, "world: caravan arrives on short route")
	cv.free(); sm.free()
	# Босс: награда по тирам уже проверена в stage C; отметим видимость боссов на миникарте (иконка не падает).
	var HudMinimap = load("res://scripts/hud_minimap.gd")
	_assert(HudMinimap.new() != null, "world: minimap script loads with bosses/punitive icons")
	var mm_tmp = HudMinimap.new(); mm_tmp.free()
	# Боссы: каждый способен одолеть 10 гоблинов 7 уровня без зелий (базовые классы, без талантов/снаряжения).
	for boss_name: String in ["FALLEN_DRUID", "FALLEN_KNIGHT", "BONE_DRAGONKIN", "GOLIATH_SNAIL", "CROWNED_SPIDER", "BOG_KRAKEN"]:
		var bt: int = ECat.enum_index(boss_name)
		_assert(_boss_beats_ten_goblins(bt), "balance: %s kills ~10 lvl7 goblins without potions" % boss_name)
		# P4: отдельный HP-бар 64×6 над спрайтом, у guard-босса шум не снимает пост.
		var be = EnemyS.new()
		be.enemy_type = bt
		be._apply_type_stats()
		var br: Rect2 = be.boss_bar_rect(0.0)
		_assert(br.size.is_equal_approx(Vector2(64, 6)) and absf(br.position.x + 32.0) < 0.001 and br.position.y < (-50.0 if be.type_tier <= 7 else -70.0),
			"P4 bosses: %s boss bar is 64x6 above sprite (y=%.1f)" % [boss_name, br.position.y])
		be.role = "guard"
		_assert(not be._try_hear_noise(), "P4 bosses: %s guard ignores noise" % boss_name)
		be.free()
	# Кривая роста монстров привязана к тиру: высокие тиры растут быстрее и сильнее за уровень.
	var tier_types: Array = ["FIELD_HARRIER", "RAT", "FOREST_SPIDER", "ARCHER", "ROAD_RAIDER", "MOSS_TROLL"]
	var prev_time_per_level: float = 1.0e9
	var prev_hp_gain: float = -1.0
	for tn: String in tier_types:
		var te = EnemyS.new()
		te.enemy_type = int(ECat.enum_index(tn))
		te._apply_type_stats()
		te.lair_id = 1
		te.exp_to_next = 16 + int(te.enemy_type) * 3
		te.level = 1
		te._recalc_stats()
		var hp_l1: int = te.max_hp
		te.level = 5
		te._recalc_stats()
		var hp_gain: float = float(te.max_hp - hp_l1) / 4.0
		var amt: int = te.passive_xp_amount()
		var time_per_level: float = te.passive_xp_rate() * float(maxi(1, int(ceil(float(te.exp_to_next) / float(amt)))))
		_assert(time_per_level < prev_time_per_level + 0.01, "balance: higher tier %s grows faster (%0.1fs <= %0.1fs)" % [tn, time_per_level, prev_time_per_level])
		if te.type_tier >= 3:
			_assert(hp_gain > prev_hp_gain, "balance: tier %d gets stronger per level (%0.1f > %0.1f)" % [te.type_tier, hp_gain, prev_hp_gain])
		prev_time_per_level = time_per_level
		prev_hp_gain = hp_gain
		te.free()
	# Биомные объекты: каталог/загрузчик ассетов (этап подготовлен, в мир пока не включён).
	var BO = load("res://scripts/biome_objects.gd")
	var bcat: Dictionary = BO.load_catalog()
	_assert(bool(bcat.get("ok", false)) and (bcat.get("order", []) as Array).size() == 75,
		"biome_objects: catalog valid with 75 objects")
	_assert((bcat.get("objects", {}) as Dictionary).has("forest_thicket") and str((bcat.get("objects", {}) as Dictionary)["forest_thicket"].get("biome", "")) == "dark_forest",
		"biome_objects: forest_thicket is dark_forest cover")
	_assert(BO.texture_for_id("forest_thicket", bcat) != null, "biome_objects: forest_thicket texture loads from assets")
	_assert(BO.missing_assets(bcat).is_empty(), "biome_objects: all 75 asset PNGs are present")
	var bo_all_ok: bool = true
	for bo_id: Variant in (bcat.get("order", []) as Array):
		if BO.texture_for_id(str(bo_id), bcat) == null:
			bo_all_ok = false
	_assert(bo_all_ok, "biome_objects: every catalog object resolves to a Texture2D")
	var bo_biomes: Dictionary = {}
	for bo_id2: Variant in (bcat.get("order", []) as Array):
		var bo_def: Dictionary = (bcat.get("objects", {}) as Dictionary).get(str(bo_id2), {})
		bo_biomes[str(bo_def.get("biome", ""))] = int(bo_biomes.get(str(bo_def.get("biome", "")), 0)) + 1
	for bo_biome: String in ["meadow", "dark_forest", "bog", "rocky_ridge", "old_road"]:
		_assert(int(bo_biomes.get(bo_biome, 0)) >= 2, "biome_objects: biome %s has >=2 objects" % bo_biome)
	_assert(int(bo_biomes.get("meadow", 0)) == 10 and int(bo_biomes.get("rocky_ridge", 0)) == 25,
		"biome_objects: expanded catalog distribution (meadow 10 / rocky 25)")
	_assert(BO.texture_for_def({"asset": "res://assets/sprites/biome_objects/__missing__.png"}) == null,
		"biome_objects: missing asset still returns null fallback")
	_assert(not bool(BO.validate_catalog({"schema_version": 1, "objects": []}).get("ok", true)),
		"biome_objects: empty catalog rejected")
	print("[TEST] stage_world_balance_fixes done")


func _boss_beats_ten_goblins(boss_type: int) -> bool:
	var EnemyS = load("res://scripts/enemy.gd")
	var G = load("res://scripts/goblin.gd")
	var b = EnemyS.new()
	b.enemy_type = boss_type
	b._apply_type_stats()
	b._recalc_stats()
	var bhp: float = float(b.max_hp)
	var barm: int = b.armor
	var bpen: int = b.armor_pen
	var bdmg: int = b.attack_damage
	var bcd: float = b.attack_cooldown
	b.free()
	# 10 гоблинов 7 уровня: 3 воина, 2 лучника, 2 собирателя, 2 носильщика, 1 барабанщик; без зелий/талантов/снаряжения.
	var defs: Array = [
		[G.GoblinType.WARRIOR, 30, 6, 5, 3, 2, 24.0],
		[G.GoblinType.WARRIOR, 30, 6, 5, 3, 2, 24.0],
		[G.GoblinType.WARRIOR, 30, 6, 5, 3, 2, 24.0],
		[G.GoblinType.ARCHER, 20, 3, 2, 5, 0, 150.0],
		[G.GoblinType.ARCHER, 20, 3, 2, 5, 0, 150.0],
		[G.GoblinType.GATHERER, 18, 2, 2, 5, 0, 20.0],
		[G.GoblinType.GATHERER, 18, 2, 2, 5, 0, 20.0],
		[G.GoblinType.CARRIER, 24, 3, 4, 3, 1, 20.0],
		[G.GoblinType.CARRIER, 24, 3, 4, 3, 1, 20.0],
		[G.GoblinType.DRUMMER, 24, 3, 2, 4, 1, 20.0],
	]
	var gs: Array = []
	for d: Array in defs:
		var g = G.new()
		g.goblin_type = int(d[0])
		g.level = 7
		g.base_max_hp = int(d[1])
		g.base_damage = int(d[2])
		g.strength = int(d[3])
		g.agility = int(d[4])
		g.armor = int(d[5])
		g.base_attack_range = float(d[6])
		g.specialization = ""
		g._recalc_stats()
		gs.append({"hp": float(g.max_hp), "dmg": int(g.attack_damage), "cd": float(g.attack_cooldown),
			"arm": int(g.armor) + int(g.armor_bonus), "pen": int(g.armor_pierce), "t": 0.0})
		g.free()
	var bt_t: float = 0.0
	var t: float = 0.0
	while bhp > 0.0 and t < 120.0:
		var any_alive: bool = false
		for g: Dictionary in gs:
			if float(g["hp"]) > 0.0:
				any_alive = true
				break
		if not any_alive:
			break
		var dt: float = 0.02
		t += dt
		bt_t -= dt
		if bt_t <= 0.0:
			for g: Dictionary in gs:
				if float(g["hp"]) > 0.0:
					g["hp"] = float(g["hp"]) - float(maxi(1, bdmg - maxi(0, int(g["arm"]) - bpen)))
					break
			bt_t = bcd
		for g: Dictionary in gs:
			if float(g["hp"]) <= 0.0:
				continue
			g["t"] = float(g["t"]) - dt
			if float(g["t"]) <= 0.0:
				bhp -= float(maxi(1, int(g["dmg"]) - maxi(0, barm - int(g["pen"]))))
				g["t"] = float(g["cd"])
	for g: Dictionary in gs:
		if float(g["hp"]) > 0.0:
			return false
	return bhp > 0.0

func _test_ai_debug_snapshot() -> void:
	var G = load("res://scripts/goblin.gd")
	var sw = StubWorld.new()
	var sk = StubKing.new()
	var sm = StubSquadMap.new()
	var g = G.new()
	g.goblin_type = G.GoblinType.WARRIOR
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = sw
	g.king = sk
	g.map = sm
	g.global_position = Vector2.ZERO
	sk.global_position = Vector2.ZERO
	sw.king = sk
	sw.goblins_list = [g]
	var snap: Dictionary = g.debug_ai_snapshot(true)
	_assert(snap.has("drives") and snap.has("intent") and snap.has("threat") and snap.has("plan") and snap.has("last_candidates"),
		"AI debug: snapshot has drives/intent/threat/plan/candidates")
	_assert((snap["drives"] as Dictionary).size() >= 8 and (snap["drives"] as Dictionary).has("fear"),
		"AI debug: snapshot exposes drives")
	var pl: Dictionary = snap["plan"]
	_assert(pl.has("state") and pl.has("choice") and pl.has("needs_commit") and pl.has("path_fail_streak"),
		"AI debug: plan exposes state/choice/commit/path_fail")
	var no_c: Dictionary = g.debug_ai_snapshot(false)
	_assert((no_c["last_candidates"] as Array).is_empty(), "AI debug: candidates can be omitted for cheap polling")
	# Снимок не должен требовать HUD/data-only и не меняет состояние/намерение.
	_assert(g.hp > 0 and int(snap.get("level", 0)) == int(g.level), "AI debug: snapshot is side-effect free")
	g.free(); sw.free(); sk.free(); sm.free()
	print("[TEST] ai_debug_snapshot done")

func _test_ai_threat_events() -> void:
	var G = load("res://scripts/goblin.gd")
	var E = load("res://scripts/enemy.gd")
	var MainScript = load("res://scripts/main.gd")
	var GWApi = load("res://scripts/goblin_world_api.gd")
	var sw = StubWorld.new()
	var sk = StubKing.new()
	var sm = StubSquadMap.new()
	sk.global_position = Vector2.ZERO
	sk.has_target = false
	sw.king = sk
	var g = G.new()
	g.goblin_type = G.GoblinType.WARRIOR
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = sw
	g.king = sk
	g.map = sm
	g.global_position = Vector2.ZERO
	sw.goblins_list = [g]
	g._update_drives(0.1)
	var fear_before: float = float(g.drives["fear"])
	var enemy = E.new()
	enemy.enemy_type = E.EnemyType.RAT
	enemy.global_position = Vector2(120, 0)
	enemy.alive = true
	sw.enemies_list = [enemy]
	g._think_timer = 0.5
	var accepted: bool = g.notify_threat_seen(enemy, g.global_position, 0.6)
	_assert(accepted and g._fear_event_boost > 0.55 and g._think_timer == 0.0,
		"AI threat: notify raises fear boost and resets think timer immediately")
	g._update_drives(0.1)
	_assert(float(g.drives["fear"]) >= fear_before + 0.35, "AI threat: event boost enters drives.fear")
	_assert(not g.notify_threat_seen(enemy, g.global_position, 0.6), "AI threat: same attacker cooldown prevents jitter")
	_assert(g._last_attacker == enemy and g._last_attacker_timer >= 3.0, "AI threat: remembers attacker for defense")
	g._tick_combat_timers(5.0)
	_assert(g._threat_event_cd.is_empty() and g._fear_event_boost <= 0.01, "AI threat: cooldown and fear boost decay")
	# Единый слой угроз мира: find_threats/find_threat и фасад goblin_world_api.
	var MapGen = load("res://scripts/map_generator.gd")
	var pmap = MapGen.new()
	pmap.map_width = 24; pmap.map_height = 18; pmap.map_seed = 77
	pmap.generate()
	var center: Vector2 = pmap.grid_to_world(pmap.start_cell) + Vector2(pmap.tile_size * 0.5, pmap.tile_size * 0.5)
	sk.global_position = center
	g.global_position = center
	enemy.global_position = center + Vector2(40, 0)
	var m = MainScript.new()
	var kk = load("res://scripts/king_stretcher.gd").new()
	kk.global_position = center
	m.map = pmap
	m.tile_size = pmap.tile_size
	m.king = kk
	m.enemies = [enemy]
	m.goblins = [g]
	var found: Array = m.find_threats(center, 200.0)
	_assert(found.size() == 1 and found[0] == enemy, "AI threat: world.find_threats returns hostile enemy in radius")
	var th: Dictionary = m.find_threat(center, 200.0)
	_assert(th.get("target") == enemy and absf(float(th.get("distance", 0.0)) - 40.0) < 0.1 and int(th.get("count", 0)) == 1,
		"AI threat: world.find_threat returns nearest target/distance/count")
	enemy.neutral = true
	enemy.provoked = false
	_assert(m.find_threats(center, 200.0).is_empty(), "AI threat: neutral unprovoked enemy is not a threat")
	_assert(m.find_threats(center, 200.0, false).size() == 1, "AI threat: hostile_only=false includes neutral")
	enemy.neutral = false
	_assert(GWApi.find_threat(m, center, 200.0).get("target") == enemy, "AI threat: facade find_threat delegates to world")
	# Событие «король под атакой» будит гоблинов рядом и учитывается счётчиком.
	g._threat_event_cd.clear()
	g._think_timer = 0.5
	m._last_king_threat_notify_t = -999.0
	var notified: int = m.on_king_attacked(enemy)
	_assert(notified >= 1 and int(m.sim_stats.get("threat_notified", 0)) >= 1 and g._think_timer == 0.0,
		"AI threat: king attack notifies nearby goblins immediately")
	m.free(); kk.free(); enemy.free(); g.free(); sw.free(); sk.free(); sm.free(); pmap.free()
	print("[TEST] ai_threat_events done")

func _test_drive_telemetry() -> void:
	# Этап0 CurvesRollout.md: аддитивная телеметрия драйвов в main.record_decision.
	var M = load("res://scripts/main.gd")
	var m = M.new()
	var d1 := {"team": "goblin", "action": "wander", "extra": {
		"personality": "brave",
		"drives": {"fear": 0.4, "hunger": 0.2, "greed": 0.6, "fatigue": 0.1, "safety": 0.5},
		"curves": {"hunger": "identity"}}}
	m.record_decision(d1)
	var st: Dictionary = m.sim_stats
	_assert(absf(float(st.get("drv_fear_sum", 0.0)) - 0.4) < 0.001 and int(st.get("drv_fear_n", 0)) == 1,
		"drive telemetry: fear sum/n accumulate")
	_assert(int(st.get("drv_fear_h4", 0)) == 1, "drive telemetry: fear histogram bin4")
	_assert(absf(float(st.get("drv_fear_sum_brave", 0.0)) - 0.4) < 0.001 and int(st.get("drv_fear_n_brave", 0)) == 1,
		"drive telemetry: per-personality split")
	_assert(absf(float(st.get("drv_safety_sum_brave", 0.0)) - 0.5) < 0.001,
		"drive telemetry: safety split accumulated")
	_assert(int(st.get("decisions_brave", 0)) == 1, "drive telemetry: decisions_brave counts")
	_assert(int(st.get("curve_identity", 0)) == 1, "drive telemetry: curve_identity counts")
	_assert(int(st.get("curve_applied_fear", 0)) == 0, "drive telemetry: curve counters preset to 0")
	var d2 := {"team": "goblin", "action": "wander", "extra": {
		"personality": "coward",
		"drives": {"fear": 0.9, "hunger": 0.95, "greed": 0.1, "fatigue": 0.9},
		"curves": {"hunger": "applied"}}}
	m.record_decision(d2)
	_assert(absf(float(st.get("drv_fear_sum", 0.0)) - 1.3) < 0.001 and int(st.get("drv_fear_h9", 0)) == 1,
		"drive telemetry: second decision accumulates and bins")
	_assert(int(st.get("curve_applied_hunger", 0)) == 1, "drive telemetry: curve_applied_hunger counts")
	_assert(int(st.get("decisions_coward", 0)) == 1 and int(st.get("drv_greed_n_coward", 0)) == 1,
		"drive telemetry: coward split counts")
	# Срезы действий/смертей по характеру (дополнение Этапа0).
	var d3 := {"team": "goblin", "action": "flee", "extra": {
		"personality": "coward",
		"drives": {"fear": 0.9, "hunger": 0.5, "greed": 0.2, "fatigue": 0.3, "safety": 0.9}}}
	m.record_decision(d3)
	_assert(int(st.get("act_flee_coward", 0)) == 1 and int(st.get("act_flee_brave", 0)) == 0,
		"drive telemetry: flee action counted per personality")
	var g_dead = load("res://scripts/goblin.gd").new()
	g_dead.personality = "brave"
	m.on_goblin_died(g_dead)
	_assert(int(st.get("goblin_died_brave", 0)) == 1, "drive telemetry: deaths counted per personality")
	g_dead.free()
	# Негативный путь: чужая команда и решения без drives не трогают счётчики.
	m.record_decision({"team": "enemy", "extra": {"drives": {"fear": 1.0}}})
	m.record_decision({"team": "goblin", "extra": {"personality": "brave"}})
	_assert(int(st.get("drv_fear_n", 0)) == 3, "drive telemetry: non-drive decisions ignored")
	m.free()
	print("[TEST] drive_telemetry done")

func _test_profile_curve_dispatch() -> void:
	# Этап1 CurvesRollout.md: диспетчер кривых — пресеты, fallback, поимённый флаг, no-op.
	var G = load("res://scripts/goblin.gd")
	var P = load("res://scripts/goblin_profile.gd")
	var C = load("res://scripts/goblin_curves.gd")
	G.curves_enabled_for = []
	# normal/brave/greedy: hunger = linear(дефицит) ≡ текущая формула → identity.
	for pname: String in ["normal", "brave", "greedy"]:
		var prof: Dictionary = P.for_personality(pname)
		var g = G.new()
		var cur: float = C.inverse(0.37)
		var got: float = g._apply_profile_curve(prof, "hunger", 1.0 - 0.37, cur)
		_assert(absf(got - cur) < 0.0000001 and str(g._curve_tags.get("hunger", "")) == "identity",
			"profile curve: %s hunger is identity (no-op)" % pname)
		g.free()
	# coward: hunger = threshold(дефицит) ≠ inverse → при выключенном драйве не применяется.
	var prof_c: Dictionary = P.for_personality("coward")
	var g2 = G.new()
	var cur2: float = C.inverse(0.37)
	var got2: float = g2._apply_profile_curve(prof_c, "hunger", 1.0 - 0.37, cur2)
	_assert(absf(got2 - cur2) < 0.0000001 and not g2._curve_tags.has("hunger"),
		"profile curve: coward hunger blocked while drive disabled")
	# Включённый драйв: coward hunger применяет threshold от дефицита (реальная дельта).
	G.curves_enabled_for = ["hunger"]
	var got3: float = g2._apply_profile_curve(prof_c, "hunger", 0.65, cur2)
	_assert(absf(got3 - C.threshold(0.65)) < 0.0000001 and str(g2._curve_tags.get("hunger", "")) == "applied",
		"profile curve: coward hunger applies threshold from deficit with drive enabled")
	# Дефицит <0.5 → трус не голоден (threshold=0), дефицит >0.55 → голод 1.
	var got_small: float = g2._apply_profile_curve(prof_c, "hunger", 0.2, cur2)
	var got_big: float = g2._apply_profile_curve(prof_c, "hunger", 0.8, cur2)
	_assert(got_small < 0.001 and got_big > 0.999,
		"profile curve: coward hunger ignores until deficit 0.5 then rises")
	# Неизвестная кривая и пустой профиль → fallback на текущее значение без тега.
	g2._curve_tags.clear()
	var got4: float = g2._apply_profile_curve({"curves": {"hunger": "__nope__"}}, "hunger", 0.63, cur2)
	var got5: float = g2._apply_profile_curve({}, "hunger", 0.63, cur2)
	_assert(absf(got4 - cur2) < 0.0000001 and absf(got5 - cur2) < 0.0000001 and g2._curve_tags.is_empty(),
		"profile curve: unknown curve and missing profile fall back")
	# Этап2: greed/fear с x = текущее значение — greedy/linear ≡ identity, fear — blocked.
	var g3 = G.new()
	var prof_g: Dictionary = P.for_personality("greedy")
	var greed_val: float = 0.6
	var got6: float = g3._apply_profile_curve(prof_g, "greed", greed_val, greed_val)
	_assert(absf(got6 - greed_val) < 0.0000001 and str(g3._curve_tags.get("greed", "")) == "identity",
		"profile curve: greedy greed linear is identity")
	# Этап5: greed = linear (identity) у всех четырёх характеров.
	for pname2: String in ["normal", "brave", "greedy", "coward"]:
		var gt: float = g3._apply_profile_curve(P.for_personality(pname2), "greed", 0.35, 0.35)
		_assert(absf(gt - 0.35) < 0.000001 and str(g3._curve_tags.get("greed", "")) == "identity",
			"profile curve: %s greed linear is identity" % pname2)
	var got7: float = g3._apply_profile_curve(prof_g, "fear", 0.5, 0.5)
	_assert(absf(got7 - 0.5) < 0.0000001 and not g3._curve_tags.has("fear"),
		"profile curve: fear exp_decay blocked while drive disabled")
	var got8: float = g3._apply_profile_curve(P.for_personality("brave"), "fear", 0.5, 0.5)
	_assert(absf(got8 - 0.5) < 0.0000001 and not g3._curve_tags.has("fear"),
		"profile curve: brave fear quadratic blocked while drive disabled")
	# Этап4: fear — калибровка (endpoints, порог 0.85, quadratic) и применение по флагу.
	G.curves_enabled_for = ["fear"]
	var f_exp: float = g3._apply_profile_curve(prof_g, "fear", 0.5, 0.5)
	_assert(absf(f_exp - 0.574) < 0.002 and str(g3._curve_tags.get("fear", "")) == "applied",
		"profile curve: fear exp_decay calibrated (0.5→0.574) applied")
	var f_zero: float = g3._apply_profile_curve(prof_g, "fear", 0.0, 0.0)
	var f_one: float = g3._apply_profile_curve(prof_g, "fear", 1.0, 1.0)
	_assert(absf(f_zero - 0.0) < 0.0001 and absf(f_one - 1.0) < 0.0001,
		"profile curve: fear exp_decay endpoints 0→0 and 1→1")
	var f_85: float = g3._apply_profile_curve(prof_g, "fear", 0.81, 0.81)
	_assert(f_85 >= 0.85, "profile curve: fear exp_decay reaches 0.85 gate at x~0.81")
	var f_q: float = g3._apply_profile_curve(P.for_personality("brave"), "fear", 0.5, 0.5)
	_assert(absf(f_q - 0.25) < 0.0001 and str(g3._curve_tags.get("fear", "")) == "applied",
		"profile curve: brave fear quadratic (0.5→0.25) applied")
	var f_q85: float = g3._apply_profile_curve(P.for_personality("brave"), "fear", 0.92, 0.92)
	_assert(f_q85 >= 0.84, "profile curve: brave fear quadratic near 0.85 gate at x~0.92")
	var f_mono: bool = true
	for k: int in range(0, 20):
		var xi: float = float(k) / 20.0
		var yi: float = g3._apply_profile_curve(prof_g, "fear", xi, xi)
		var yi2: float = g3._apply_profile_curve(prof_g, "fear", xi + 0.05, xi + 0.05)
		if yi2 < yi - 0.0001:
			f_mono = false
	_assert(f_mono, "profile curve: fear exp_decay monotonic over 0..1")
	g3.free()
	G.curves_enabled_for = ["hunger", "fear"]
	g2.free()
	print("[TEST] profile_curve_dispatch done")

func _test_profile_weights() -> void:
	# Этап6 CurvesRollout: веса кандидатов из пресета (carry/raid/loot/bravado).
	var G = load("res://scripts/goblin.gd")
	var B = load("res://scripts/goblin_brain.gd")
	var g = G.new()
	g.personality = "normal"
	_assert(absf(g._profile_weight("carry_weight") - 1.0) < 0.0001 and absf(g._profile_weight("raid_weight") - 1.0) < 0.0001
		and absf(g._profile_weight("loot_weight") - 1.0) < 0.0001 and absf(g._profile_weight("bravado_weight") - 1.0) < 0.0001,
		"profile weights: normal is 1.0 (bit-identical default)")
	g.personality = "greedy"
	_assert(absf(g._profile_weight("carry_weight") - 0.9) < 0.0001 and absf(g._profile_weight("raid_weight") - 1.15) < 0.0001
		and absf(g._profile_weight("loot_weight") - 1.2) < 0.0001 and absf(g._profile_weight("bravado_weight") - 1.0) < 0.0001,
		"profile weights: greedy presets")
	g.personality = "coward"
	_assert(absf(g._profile_weight("carry_weight") - 1.1) < 0.0001 and absf(g._profile_weight("raid_weight") - 0.7) < 0.0001
		and absf(g._profile_weight("loot_weight") - 0.8) < 0.0001 and absf(g._profile_weight("bravado_weight") - 0.8) < 0.0001,
		"profile weights: coward presets")
	_assert(absf(g._profile_weight("unknown_weight") - 1.0) < 0.0001, "profile weights: unknown key falls back to 1.0")
	# Шаг A (carry_weight) отклонён ai-tuner — вес не применяется (carry_score без множителя).
	var k = StubKing.new()
	k.has_target = true
	k.free_slot_available = true
	k.attached_carriers = 0
	k.carriers_needed = 4
	k.global_position = Vector2.ZERO
	g.king = k
	g.world = null
	g.carry_motivation = 80.0
	g.global_position = Vector2.ZERO
	g.personality = "normal"
	var s_n: float = B.carry_score_raw(g)
	g.personality = "greedy"
	var s_g: float = B.carry_score_raw(g)
	g.personality = "coward"
	var s_c: float = B.carry_score_raw(g)
	_assert(s_n > 0.1 and absf(s_g - s_n) < 0.0001 and absf(s_c - s_n) < 0.0001,
		"profile weights: carry_weight not applied (step A rejected, identical carry_score)")
	k.free()
	g.free()

	print("[TEST] profile_weights done")

func _test_ai_curves() -> void:
	var C = load("res://scripts/goblin_curves.gd")
	_assert(absf(C.linear(-1.0) - 0.0) < 0.001 and absf(C.linear(0.5) - 0.5) < 0.001 and absf(C.linear(2.0) - 1.0) < 0.001,
		"AI curves: linear clamps and maps 0..1")
	_assert(absf(C.quadratic(0.5, 2.0) - 0.25) < 0.001 and absf(C.quadratic(1.0) - 1.0) < 0.001 and C.quadratic(0.2) < C.quadratic(0.4),
		"AI curves: quadratic slow start and monotonic")
	_assert(absf(C.inverse(0.0) - 1.0) < 0.001 and absf(C.inverse(1.0) - 0.0) < 0.001 and absf(C.inverse(0.25) - 0.75) < 0.001,
		"AI curves: inverse mirrors x")
	_assert(absf(C.exp_decay(0.0, 5.0) - 1.0) < 0.001 and C.exp_decay(0.5, 5.0) < 0.2 and C.exp_decay(1.0) < C.exp_decay(0.5),
		"AI curves: exp_decay starts at 1 and fades fast")
	_assert(absf(C.bell(0.5, 0.5, 0.2) - 1.0) < 0.001 and C.bell(0.0, 0.5, 0.2) < 0.01 and C.bell(0.4, 0.5, 0.2) > 0.7,
		"AI curves: bell peaks at midpoint and decays by width")
	_assert(C.threshold(0.2, 0.5, 0.05) < 0.001 and C.threshold(0.8, 0.5, 0.05) > 0.999 and C.threshold(0.5, 0.5, 0.05) > 0.45 and C.threshold(0.5, 0.5, 0.05) < 0.55,
		"AI curves: threshold smoothstep around t")
	_assert(C.threshold(0.49, 0.5, 0.0) == 0.0 and C.threshold(0.5, 0.5, 0.0) == 1.0, "AI curves: hard threshold when softness=0")
	for v: float in [-1.0, 0.0, 0.33, 0.5, 1.0, 2.0]:
		for fn: float in [C.linear(v), C.quadratic(v), C.inverse(v), C.exp_decay(v), C.bell(v), C.threshold(v)]:
			_assert(fn >= 0.0 and fn <= 1.0, "AI curves: output stays in 0..1 for x=%s" % str(v))
	print("[TEST] ai_curves done")

func _test_ai_profiles() -> void:
	var P = load("res://scripts/goblin_profile.gd")
	var G = load("res://scripts/goblin.gd")
	for name: String in ["normal", "brave", "greedy", "coward"]:
		var prof: Dictionary = P.for_personality(name)
		_assert(P.PRESETS.has(name) and prof.has("curves") and (prof["curves"] as Dictionary).has("fear")
			and prof.has("greed_base") and prof.has("loyalty_mult") and prof.has("flee_hp_delta")
			and prof.has("flee_morale_delta") and prof.has("carry_weight") and prof.has("raid_weight")
			and prof.has("loot_weight"), "AI profile: %s preset has weights and curves" % name)
	_assert(absf(float(P.get_value("brave", "flee_hp_delta")) + 0.08) < 0.001
		and absf(float(P.get_value("coward", "flee_morale_delta")) - 0.10) < 0.001
		and absf(float(P.get_value("greedy", "greed_base")) - 0.7) < 0.001
		and absf(float(P.get_value("coward", "loyalty_mult")) - 0.8) < 0.001,
		"AI profile: presets preserve current personality thresholds")
	_assert(P.normalize("unknown") == "normal" and P.for_personality("unknown") == P.PRESETS["normal"],
		"AI profile: unknown personality falls back to normal")
	# Интеграция: _update_drives использует greed_base/loyalty_mult пресета, _should_flee — пороги.
	var sw = StubWorld.new()
	var sk = StubKing.new()
	var sm = StubSquadMap.new()
	sk.global_position = Vector2.ZERO
	sw.king = sk
	var g = G.new()
	g.goblin_type = G.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.world = sw; g.king = sk; g.map = sm
	sw.goblins_list = [g]
	g.personality = "greedy"
	g._update_drives(0.1)
	_assert(absf(float(g.drives["greed"]) - 0.7) < 0.001, "AI profile: greedy goblin gets greedy_base 0.7 in drives")
	g.personality = "normal"
	g._update_drives(0.1)
	_assert(absf(float(g.drives["greed"]) - 0.3) < 0.001, "AI profile: normal goblin keeps greedy_base 0.3")
	# Порог бегства: coward при HP 0.28 должен бежать, brave — нет (без врагов/бёрста).
	g.max_hp = 100; g.hp = 28
	g.personality = "coward"
	_assert(g._should_flee(), "AI profile: coward flees at 28% HP (flee_hp_delta +0.05)")
	g.personality = "brave"
	_assert(not g._should_flee(), "AI profile: brave holds at 28% HP (flee_hp_delta -0.08)")
	g.free(); sw.free(); sk.free(); sm.free()
	print("[TEST] ai_profiles done")
