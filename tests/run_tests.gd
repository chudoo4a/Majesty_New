extends SceneTree

# Minimal GDScript tests for Goblin King prototype.
# Run (Godot 4): godot4 --headless --path . -s tests/run_tests.gd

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
	_test_goblin_warrior_ai_assets()
	_test_goblin_peon_ai_assets()
	_test_map_and_blind_tools()
	_test_all_scripts_load()
	_test_biome_idle_fallback()
	_test_enemy_multipliers_survive_levelup()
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
		var path: String = "res://assets/sprites/%s/%s_sheet.png" % [cid, cid]
		var tex: Variant = load(path) if ResourceLoader.exists(path) else null
		_assert(tex is Texture2D, "sprite sheet loads: " + cid)
		if tex is Texture2D:
			_assert(tex.get_width() == int(sheets[cid][0]) and tex.get_height() == int(sheets[cid][1]), "sprite sheet size: " + cid)
	var g = load("res://scripts/goblin.gd").new()
	for gt: int in [g.GoblinType.PEON, g.GoblinType.CARRIER, g.GoblinType.WARRIOR, g.GoblinType.GATHERER, g.GoblinType.ARCHER, g.GoblinType.DRUMMER]:
		g.goblin_type = gt
		var sid: String = g._goblin_sheet_id()
		_assert(ResourceLoader.exists("res://assets/sprites/%s/%s_sheet.png" % [sid, sid]), "goblin type sheet mapped: " + sid)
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
		_assert(ResourceLoader.exists("res://assets/sprites/%s/%s_sheet.png" % [eid, eid]), "enemy type sheet mapped: " + eid)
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


func _test_goblin_peon_ai_assets() -> void:
	var anims: Array = ["idle", "walk", "attack", "rest"]
	for anim: String in anims:
		for i in range(4):
			var path: String = "res://assets/sprites/goblin_peon_ai/frames/%s_%d.png" % [anim, i]
			var tex: Variant = load(path) if ResourceLoader.exists(path) else null
			_assert(tex is Texture2D, "peon AI frame loads: %s_%d" % [anim, i])
			if tex is Texture2D:
				_assert(tex.get_width() == 232 and tex.get_height() == 272, "peon AI frame size: %s_%d" % [anim, i])
	_assert(FileAccess.file_exists("res://assets/sprites/goblin_peon_ai/goblin_peon_ai.json"), "peon AI metadata exists")
	var g = load("res://scripts/goblin.gd").new()
	g.goblin_type = g.GoblinType.PEON
	_assert(g._load_ai_frames() == true, "peon AI frames load into goblin")
	for anim: String in anims:
		_assert(g._warrior_ai_frames.has(anim) and g._warrior_ai_frames[anim].size() == 4, "peon AI anim loaded: " + anim)
	g.alive = true
	g.state = g.State.IDLE
	_assert(g._warrior_ai_desired_anim(false, false) == "idle", "peon AI idle mapping")
	_assert(g._warrior_ai_desired_anim(true, false) == "walk", "peon AI walk mapping")
	_assert(g._warrior_ai_desired_anim(false, true) == "attack", "peon AI attack mapping")
	g.state = g.State.HEALING
	_assert(g._warrior_ai_desired_anim(false, false) == "rest", "peon AI rest mapping")
	g.free()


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


func _test_all_scripts_load() -> void:
	for f: String in ["goblin.gd", "enemy.gd", "main.gd", "lair.gd", "camp.gd", "stimulus.gd", "king_stretcher.gd", "map_generator.gd", "poi_marker.gd"]:
		var sc: Variant = load("res://scripts/" + f)
		_assert(sc != null, "script loads: " + f)

func _test_biome_idle_fallback() -> void:
	var E = load("res://scripts/enemy.gd")
	for t: int in [E.EnemyType.WILD_BOAR, E.EnemyType.FOREST_SPIDER, E.EnemyType.ROAD_RAIDER]:
		var e = E.new()
		e.enemy_type = t
		e.state = E.EnemyState.HOME_IDLE
		e._next_idle_state()
		_assert(e.state == E.EnemyState.WANDER_HOME, "biome inhabitant leaves HOME_IDLE: type %d" % t)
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
