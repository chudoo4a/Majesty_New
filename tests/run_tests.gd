extends SceneTree

const SpriteStorage = preload("res://scripts/sprite_storage.gd")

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
		pass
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
	_test_p0_balance_and_talents()
	_test_policy_tree()
	_test_policy_hysteresis_p0()
	_test_gold_motivation_p0()
	_test_ai_motivation_rebalance_p0()
	_test_stone_replenishment_p0()
	_test_collection_flag_replaces_whip()
	_test_world_scavenging_p0()
	_test_hostile_cache_p0()
	_test_run_metrics_helper()
	_test_economy_p0_fixes()
	_test_telemetry_review_fixes()
	_test_archer_drummer_ai_and_range()
	_test_flee_escort_and_party()
	_test_monster_life_and_passive_xp()
	_test_p1_world_automation()
	_test_p2_world_automation()
	_test_analyst_p0_fixes()
	_test_revive_and_leaders()
	_test_local_life_leash()
	_test_goblin_development()
	_test_balance_p0_p1_round()
	_test_hostile_villages_p0()
	_test_punitive_squad_p1()
	_test_nav_lifecycle_review_fixes()
	_test_architecture_modules()
	_test_lair_defense_and_damage()
	_test_all_scripts_load()
	_test_biome_idle_fallback()
	_test_enemy_multipliers_survive_levelup()
	_test_meat_drops_and_appetite()
	_test_ui_assets_layout()
	_test_kartinochki_assets()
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
	_assert(e2.max_hp - hp_l1 == 2, "enemy hp per level softened to +2")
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
	for et: int in [E.EnemyType.RAT, E.EnemyType.ARCHER, E.EnemyType.BRUTE, E.EnemyType.WILD_BOAR, E.EnemyType.FOREST_SPIDER, E.EnemyType.ROAD_RAIDER]:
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


func _test_map_and_blind_tools() -> void:
	var M = load("res://scripts/map_generator.gd")
	var m = M.new()
	_assert(m.map_width == 112, "default map width 112")
	_assert(m.map_height == 84, "default map height 84")
	_assert(m.finish_cell == Vector2i(109, 81), "default finish cell matches map size")
	m.free()
	var blind = load("res://tests/blind_playthrough.gd")
	_assert(blind != null, "blind playthrough script loads")
	_assert(FileAccess.file_exists("res://tests/blind_playthrough.gd"), "blind playthrough script exists")
	var batch = load("res://tests/blind_batch.gd")
	_assert(batch != null, "blind batch script loads")
	_assert(FileAccess.file_exists("res://tests/blind_batch.gd"), "blind batch script exists")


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
	# Таланты: выбор ветки по истории действий, стоимость, эффект
	var g = G.new()
	g.alive = true
	g.goblin_type = g.GoblinType.PEON
	g._apply_type_base_stats()
	g._recalc_stats()
	g.level = 3
	g.action_history = {"attack": 10}
	g.personal_gold = 10
	var atk_before: int = g._calc_outgoing_damage(null, 10)
	_assert(g._maybe_pick_talent() == true, "talent picked at level 3 with enough gold")
	_assert(g.talent_branch == "warrior", "talent branch selected by action history")
	_assert(g.talents.has("warrior_hard_hit"), "warrior tier 1 talent added")
	_assert(g.personal_gold == 5, "talent cost deducted from personal gold")
	_assert(g._calc_outgoing_damage(null, 10) == 12 and atk_before == 10, "warrior hard hit gives +20% damage")
	# Не хватает золота — талант не берётся
	var g2 = G.new()
	g2.alive = true
	g2.level = 3
	g2.personal_gold = 0
	g2.action_history = {"carry": 10}
	_assert(g2._maybe_pick_talent() == false, "talent not picked without enough gold")
	g2.personal_gold = 5
	_assert(g2._maybe_pick_talent() == true and g2.talent_branch == "carrier", "carrier branch picked by carry history")
	# Ветка сохраняется на следующих тирах
	g2.action_history = {"attack": 100}
	_assert(g2._pick_talent_branch() == "carrier", "chosen talent branch persists")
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
	var host: Array = m.get_hostile_targets_cached()
	_assert(host.size() == 1 and host[0] == e1, "hostile cache: only alive enemies included")
	e2.alive = true
	m._hostile_cache_dirty = true
	host = m.get_hostile_targets_cached()
	_assert(host.size() == 2 and host.has(e1) and host.has(e2), "hostile cache: dirty flag rebuilds list")
	e1.alive = false
	m._hostile_cache_dirty = true
	host = m.get_hostile_targets_cached()
	_assert(host.size() == 1 and host[0] == e2, "hostile cache: dead enemy removed on rebuild")
	m.enemies.clear()
	m._hostile_cache_dirty = true
	host = m.get_hostile_targets_cached()
	_assert(host.is_empty(), "hostile cache: empty world gives empty list")
	m.free(); e1.free(); e2.free()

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
	gd._update_drives(1.0)
	_assert(gd.drives.size() == 8, "drives: 8 drives present")
	_assert(absf(float(gd.drives.get("hunger", -1.0)) - 0.2) < 0.01, "drives: hunger = 1 - motivation")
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
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "has_lair_bounty": true, "enemy_power_ratio": 1.0}).get("action", "") == "attack_lair", "policy: lair bounty -> attack_lair")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "motivation": 0.1, "food_dist": 100.0}).get("action", "") == "eat_food", "policy: low motivation + food -> eat_food")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "gold_dist": 100.0}).get("action", "") == "gold", "policy: gold nearby -> gold")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "explore_dist": 200.0}).get("action", "") == "explore", "policy: explore nearby -> explore")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 0}).get("action", "") == "stone", "policy: stone nearby -> stone")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 4, "nearest_enemy_dist": 9999.0}).get("action", "") == "stone", "policy: peon tops up from 4 stones when stone is close and calm")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9, "stone_dist": 100.0, "stones": 5, "nearest_enemy_dist": 9999.0}).get("action", "") == "wander", "policy: no stone when stocked at cap 5 and calm")
	_assert(PT.evaluate_ctx({"hp_ratio": 0.9}).get("action", "") == "wander", "policy: default -> wander")
	var G = load("res://scripts/goblin.gd")
	var g = G.new()
	g.alive = true
	g.hp = 10
	g.max_hp = 100
	_assert(PT.evaluate(g).get("action", "") == "flee", "policy: evaluate() on goblin works (low hp -> flee)")
	g.free()


func _test_policy_hysteresis_p0() -> void:
	var PT = load("res://scripts/policy_tree.gd")
	var G = load("res://scripts/goblin.gd")
	# Policy tree: микро-инерция и бонус wander без стимулов рядом.
	var near_ctx: Dictionary = {"hp_ratio": 0.9, "gold_dist": 170.0}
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
	g._on_arrived()
	_assert(stub.gold == gold1 + 5, "economy: real gold loot still adds treasury gold")
	_assert(g.exp_points > exp1 or g.level > 1, "economy: real gold loot still gives exp")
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
	_assert(absf(m.pressure_hp_mult(20) - 1.36) < 0.001, "P1: pressure HP multiplier softened to 0.018/level")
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
	# 1) needs-слой всегда даёт хотя бы одну альтернативу (wander + idle)
	var def_res: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.9})
	_assert(def_res.get("action", "") == "wander" and (def_res.get("alternatives", []) as Array).size() > 0, "P0 fix: default wander has alternatives")
	var low_hp_res: Dictionary = PT.evaluate_ctx({"hp_ratio": 0.2})
	_assert((low_hp_res.get("alternatives", []) as Array).size() > 0, "P0 fix: safety leaf has alternatives")
	# 2) Воин в needs-слое решается на атаку при ratio >= 0.7, не-воин — нет
	var atk_ctx: Dictionary = {"hp_ratio": 0.9, "enemy_power_ratio": 0.75, "nearest_enemy_dist": 150.0, "goblin_type": 2, "drives": {"bravado": 0.2}}
	_assert(PT.evaluate_ctx(atk_ctx).get("action", "") == "attack", "P0 fix: warrior attacks at ratio 0.75 in policy needs")
	var atk_ctx2: Dictionary = atk_ctx.duplicate(true)
	atk_ctx2["goblin_type"] = 0
	_assert(PT.evaluate_ctx(atk_ctx2).get("action", "") != "attack", "P0 fix: non-warrior keeps higher attack threshold")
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
	g.hp = 10
	g.max_hp = 100
	g.personality = "normal"
	g._morale = 1.0
	g._burst_damage = 0.0
	g._flee_exit_cooldown = 8.0
	_assert(g._should_flee() == false, "P0 fix: flee exit cooldown suppresses HP-based flee cycle")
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
	_assert(c1 > 0 and c3 > c1, "revive: cost grows with level")
	_assert(c3t > c3, "revive: cost grows with talents")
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
	_assert(revived_ok == true and m2.fallen_goblins.is_empty(), "revive: revive_goblin restores goblin and clears fallen entry")
	_assert(m2.gold == 100 - cost_before, "revive: revive deducts gold cost from treasury")
	_assert(m2.get_goblins().size() == 1, "revive: revived goblin returns to roster")
	var rg: Variant = m2.get_goblins()[0] if m2.get_goblins().size() > 0 else null
	_assert(rg != null and str(rg.goblin_name) == "Павший" and int(rg.level) == 3 and int(rg.personal_gold) == 5 and rg.talents.has("warrior_hard_hit"), "revive: revived goblin keeps name, level, gold and talents")
	_assert(int(m2.sim_stats.get("goblin_revived", 0)) == 1, "revive: goblin_revived counter increments")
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

	# Мягкий потолок барабанщиков (~20% живого отряда): 2 барабанщика из 9 уже закрывают слот третьему.
	var cstub = StubWorld.new()
	var cparty: Array = []
	for i in range(9):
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
	_assert(not cdr._drummer_cap_available() and cdr.evolution_candidate() != "drummer", "dev: drummer party cap prevents >20% drummer clump")
	(cparty[1] as Node2D).goblin_type = G.GoblinType.PEON
	_assert(cdr._drummer_cap_available() and cdr.evolution_candidate() == "drummer", "dev: drummer slot reopens when party share drops below cap")
	cdr.free()
	for cp: Variant in cparty: (cp as Node).free()
	cstub.free()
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
	_assert(G.GATHER_GOLD_APTITUDE > 3.0 and G.GATHER_STONE_APTITUDE > 1.5, "P1: gather aptitude channels boosted")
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
	_assert(absf(float(eg.aptitude["support"]) - 6.0 * G.ESCORT_SUPPORT_PER_SEC) < 0.01 and absf(G.ESCORT_SUPPORT_PER_SEC - 0.65) < 0.001, "P2: escorting the king trains support aptitude (0.65/s base)")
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
	_assert(absf(float(thr.aptitude["ranged"]) - 0.7) < 0.001 and absf(G.THROW_APTITUDE - 0.35) < 0.001, "P0: thrown stone kill gives soft ranged aptitude 0.35 + 0.35 (not full bow 1.0 + 1.0)")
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
	_assert(int(res.get("treasury", 0)) == 4 and int(res.get("personal", 0)) == 2, "village P0: barn portion splits loot 50/30")
	_assert(stub.gold == 4 and g.personal_gold == 2, "village P0: treasury and goblin receive gold")
	_assert(stub.human_anger == 8 and v.barn_loot_left == 2, "village P0: barn portion gives +8 anger")
	_assert(int(stub.stats.get("village_building_looted", 0)) == 1, "village P0: loot counter increments")
	var gres = v.apply_loot("garden", 1, g)
	_assert(int(gres.get("treasury", 0)) == 3 and v.garden_ready[1] == false and stub.human_anger == 11, "village P0: garden loot gives +3 gold and +3 anger")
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
	_assert(int(rr.get("treasury", 0)) == 6 and int(rr.get("personal", 0)) == 4, "village P0: rich barn portion gives 6/4 gold")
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
	_assert(int(squad.state) == 1, "P1 squad: after search goals squad camps")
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
	# Таймаут стоянки: отряд уходит, злость должна снизиться (через notify).
	var stub3 = StubWorld.new()
	var smap3 = StubSquadMap.new()
	var sq3 = HS.new()
	sq3.auto_process = false
	sk.global_position = Vector2(2050, 1000)
	sq3.setup(stub3, smap3, sk, 1, [Vector2(2050, 1000)], Vector2(2000, 1000))
	for _i in range(10):
		sq3.tick(0.1)
	_assert(int(sq3.state) == 1, "P1 squad: short goal leads to camp")
	sq3.camp_time_left = 0.05
	sq3.tick(0.1)
	_assert(stub3.punitive_ended.has("withdrew"), "P1 squad: camp timeout ends as withdrew")
	sq3.tick(0.1)
	_assert(int(sq3.state) == 3, "P1 squad: withdraw on timeout completes")
	stub3.free()
	smap3.free()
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
	_assert(int(sq5.state) == 1, "punitive #5: unreachable goals lead to camp, not arrival")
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
	_assert(m9.revive_goblin(0) == true, "leaders #9: fallen leader can be revived even when leader cap is full")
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
	_assert(m9b.revive_goblin(0) == true, "leaders #9: fallen leader revived with free slot")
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
	_assert(m_hud.hud._event_labels.size() == 3, "hud: event feed has three lines")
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
	_assert(absf(CP.calc_required_attack_ratio(0.0, true) - 0.60) < 0.001, "combat planner: defend king lowers ratio")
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
	_assert(entries.size() == 20, "manifest lists all 20 characters")
	for cid: String in ["goblin_peon", "goblin_carrier", "goblin_warrior", "goblin_gatherer", "goblin_archer", "goblin_drummer", "enemy_rat", "enemy_archer", "enemy_brute", "enemy_wild_boar", "enemy_forest_spider", "enemy_road_raider", "king", "royal_guard_swordsman", "royal_guard_captain", "royal_guard_crossbowman", "royal_guard_standard_bearer", "villager_farmer", "villager_woman", "villager_elder"]:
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
	for f: String in ["goblin.gd", "enemy.gd", "main.gd", "lair.gd", "camp.gd", "stimulus.gd", "king_stretcher.gd", "map_generator.gd", "poi_marker.gd", "sprite_storage.gd", "village.gd", "villager.gd", "human_squad.gd", "human_soldier.gd", "punitive_marker.gd", "run_metrics.gd", "game_economy.gd", "telemetry_log.gd", "campaign.gd", "navigation.gd", "game_hud.gd", "game_input.gd", "hud_resize_handle.gd", "goblin_brain.gd", "goblin_progression.gd", "goblin_combat_planner.gd", "meat_drops.gd", "hud_bar.gd", "hud_route.gd", "hud_minimap.gd"]:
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
	_assert(bgs.size() == 2, "ui assets: 2 menu background plates")
	for bg_name: String in ["menu_road_art", "menu_camp_art"]:
		var bg: Dictionary = bgs.get(bg_name, {})
		var bp: String = "res://assets/ui/" + str(bg.get("path", ""))
		_assert(bool(bg.get("path", "") != "") and FileAccess.file_exists(bp), "ui assets: background plate exists: " + bg_name)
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
