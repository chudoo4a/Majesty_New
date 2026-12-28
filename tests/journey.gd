extends SceneTree
## Godot --headless --path . -s res://tests/journey.gd
const Journey = preload("res://scripts/journey.gd")
const Game = preload("res://scenes/Game.tscn")
var failures := 0
var finished := false

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var example := Journey.new(101, Journey.BELL)
	check(example.river == "Рябина" and example.nodes[1].map_seed == 811043069, "atlas seed 101")
	var forks := 0
	for value in range(1,101):
		var run := Journey.new(value, Journey.FEAST)
		var reached := [0]
		for n in run.nodes:
			check(reached.has(n.id), "unreachable region")
			check(n.id == 7 or not n.next.is_empty(), "dead end")
			for id in n.next:
				check(run.nodes[id].stage == n.stage + 1, "invalid edge")
				reached.append(id)
			if n.stage > 0 and n.next.size() > 1:
				forks += 1
	check(forks > 0, "no extra forks")
	_saves()
	await _carry()
	for arc in [Journey.BELL, Journey.FEAST]:
		await _play(arc)
		check(finished, "campaign failed to reach ending")
		finished = false
	print("[JOURNEY] failures=", failures)
	quit(1 if failures else 0)

func _carry() -> void:
	var game = Game.instantiate()
	game.save_path = "user://carry_test_%d.save" % Time.get_ticks_usec()
	root.add_child(game)
	game._new(Journey.BELL)
	game._depart()
	var world = game.world
	var start: Vector2 = world.king.global_position
	world.mission.action.pressed.emit()
	game._pause()
	await process_frame
	check(world.king.global_position == start and world._world_time == 0, "pause advanced world")
	game._resume()
	for frame in range(600):
		await process_frame
		if world.king.global_position.distance_to(start) > world.tile_size:
			break
	check(world.king.global_position.distance_to(start) > world.tile_size, "carriers failed to move")
	game._menu()
	var saved := Journey.new(1, Journey.FEAST)
	check(saved.restore(game.save_path), "checkpoint missing")
	game._continue(saved)
	check(game.world.king.global_position == start and game.run.active == 1, "resume at wrong start")
	var path: String = game.save_path
	game.save_path = path + "/invalid"
	world = game.world
	world.notify_village_loot(world.villages[0], null, {})
	world.king.global_position = world.mission.finish
	world._check_win_lose()
	await process_frame
	game._menu()
	check(game.pending != null and game.pending.alarm == 15, "unsaved win lost")
	game.save_path = path
	game._retry_save()
	check(game.pending == null and saved.restore(path) and saved.current() == 1 and saved.alarm == 15, "save retry")
	DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame

func _play(arc: String) -> void:
	var game = Game.instantiate()
	game.save_path = "user://journey_test_%d.save" % Time.get_ticks_usec()
	root.add_child(game)
	game.seed_edit.text = "101" if arc == Journey.BELL else "1"
	game._new(arc)
	var raid := arc == Journey.FEAST
	for stage in range(1,5):
		var run: Journey = game.run
		var id: int = run.choices().back() if raid else run.choices().front()
		game._select_route(id)
		game._depart()
		check(run.active == id and not run.select(0), "locked route")
		var restored := Journey.new(1, Journey.BELL)
		check(restored.restore(game.save_path), "load checkpoint")
		check(restored.active == id and restored.arc == arc and restored.nodes == run.nodes, "changed route")
		if stage == 1:
			game.world.king.hp = 0
			game.world._check_win_lose()
			await process_frame
			check(run.history.is_empty() and game.page != null, "loss changed campaign")
			game._launch()
		var world = game.world
		var mission = world.mission
		check(world.map.profile.biome == run.nodes[id].biome, "biome")
		check(world.human_anger == run.alarm, "local anger")
		check(world.gold == 30 + (8 if raid and stage > 1 else 0), "treasury")
		if stage > 1:
			check(world._live_leaders_count() == 1, "leader missing")
		else:
			world.goblins[1].is_leader = true
		var names := {}
		for goblin in world.goblins:
			check(not names.has(goblin.goblin_name), "duplicate leader name")
			names[goblin.goblin_name] = true
		if stage == 4 and raid:
			check(world._punitive_warning_timer > 0, "missing pursuit")
		if raid:
			world.notify_village_looted(world.villages[0])
		world.sim_stats.village_looted = 0 if raid else 99
		world.sim_stats.village_building_looted = 0 if raid else 99
		var start: Vector2 = world.king.global_position
		check(not world.map.get_path_world(start,mission.destination).is_empty(), "objective unreachable")
		mission.order(world)
		check(world.king.has_target, "missing target")
		if stage == 2:
			world.king.global_position = mission.finish
			world._check_win_lose()
			check(world.is_sim_active(), "bypassed river")
			world.king.global_position = mission.destination
			world._check_win_lose()
			check(mission.crossed and mission.destination == mission.finish, "crossing")
			check(not world.map.get_path_world(world.king.global_position,mission.finish).is_empty(), "exit unreachable")
		world.king.global_position = mission.finish
		if stage == 4:
			world._check_win_lose(10.0)
			check(world.is_sim_active(), "premature ending")
			if raid:
				world.king.global_position = start
				world._check_win_lose()
				world.king.global_position = mission.finish
				world._check_win_lose(6.0)
				check(world.is_sim_active(), "interrupted baking")
			else:
				mission.order(world)
		world._check_win_lose(10.0)
		await process_frame
		check(game.world == null and run.current() == id, "transition")
		check(not run.select(id) and not run.select(0), "backtracking")
		check(restored.restore(game.save_path) and restored.active == -1 and restored.current() == id, "save after victory")
	check(game.run.choices().is_empty() and game.run.alarm == (100 if raid else 0), "ending")
	game._menu()
	game._launch()
	_revive(game.world)
	check(game.world.mission == null and game.world.map.profile == null, "standalone")
	game.queue_free()
	DirAccess.remove_absolute(game.save_path)
	await process_frame
	finished = true

func _saves() -> void:
	var path := "user://version_test_%d.save" % Time.get_ticks_usec()
	var data := {"version":1, "seed":101, "arc":Journey.BELL, "history":[],
		"active":1, "leaders":[], "gold":0}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var(data)
	f.close()
	var run := Journey.new(2, Journey.FEAST)
	check(run.restore(path) and run.nodes[1].map_seed == 811043069, "legacy save")
	run.nodes[1].title = "Старый атлас"
	check(run.save(path) and run.restore(path) and run.nodes[1].title == "Старый атлас", "atlas regenerated")
	data.seed = 7
	for invalid in [[{}],[{},{},{}]]:
		data.leaders = invalid
		f = FileAccess.open(path, FileAccess.WRITE)
		f.store_var(data)
		f.close()
		check(not run.restore(path) and run.world_seed == 101 and run.active == 1, "invalid roster mutated run")
	run.nodes[1].next = [0]
	check(run.save(path) and not run.restore(path), "backward edge")
	# Валидация gear_slots вождя в сохранении.
	var lpath := "user://leader_gear_%d.save" % Time.get_ticks_usec()
	var base := {"version":1, "seed":101, "arc":Journey.BELL, "history":[], "active":1, "leaders":[], "gold":0}
	var good_leader := {"name":"Вождь", "is_leader":true, "type":2, "level":3,
		"gear_slots":{"right":{"id":"sword","tier":2}, "left":{"id":"shield","tier":1}, "armor":{"id":"armor","tier":3}},
		"gear_weapon_tier":2, "gear_armor_tier":3}
	base.leaders = [good_leader]
	var lf := FileAccess.open(lpath, FileAccess.WRITE); lf.store_var(base); lf.close()
	var lr := Journey.new(5, Journey.FEAST)
	check(lr.restore(lpath) and lr.leaders.size() == 1 and str((lr.leaders[0].gear_slots.get("right", {}) as Dictionary).get("id", "")) == "sword", "valid leader gear accepted")
	var valid_bow := {"name":"Лучник", "is_leader":true, "type":4, "level":2,
		"gear_slots":{"right":{"id":"bow","tier":3}, "left":{"id":"bow","tier":3}}}
	base.leaders = [valid_bow]
	lf = FileAccess.open(lpath, FileAccess.WRITE); lf.store_var(base); lf.close()
	lr = Journey.new(5, Journey.FEAST)
	check(lr.restore(lpath), "valid bow leader gear accepted")
	var legacy_leader := {"name":"Старик", "is_leader":true, "type":2, "level":2, "gear_weapon_tier":2, "gear_armor_tier":1}
	base.leaders = [legacy_leader]
	lf = FileAccess.open(lpath, FileAccess.WRITE); lf.store_var(base); lf.close()
	lr = Journey.new(5, Journey.FEAST)
	check(lr.restore(lpath), "legacy leader tiers accepted")
	var bad_gears := [
		{"right":{"id":"unknown","tier":1}},
		{"right":{"id":"bow","tier":1}},
		{"right":{"id":"bow","tier":1}, "left":{"id":"bow","tier":2}},
		{"right":{"id":"bow","tier":1}, "left":{"id":"shield","tier":1}},
		{"right":{"id":"sword","tier":4}},
		{"right":{"id":"sword","tier":"1"}},
		{"left":{"id":"sword","tier":1}},
		{"right":{"id":"sword","tier":1}, "head":{"id":"armor","tier":1}},
		[],
	]
	for bg in bad_gears:
		var bad_leader: Dictionary = legacy_leader.duplicate(true)
		bad_leader["gear_slots"] = bg
		base.leaders = [bad_leader]
		lf = FileAccess.open(lpath, FileAccess.WRITE); lf.store_var(base); lf.close()
		lr = Journey.new(5, Journey.FEAST)
		check(not lr.restore(lpath), "invalid leader gear rejected: %s" % str(bg))
	var bad_legacy := {"name":"Старик", "is_leader":true, "type":2, "level":2, "gear_weapon_tier":4}
	base.leaders = [bad_legacy]
	lf = FileAccess.open(lpath, FileAccess.WRITE); lf.store_var(base); lf.close()
	lr = Journey.new(5, Journey.FEAST)
	check(not lr.restore(lpath), "invalid legacy gear tier rejected")
	DirAccess.remove_absolute(lpath)
	DirAccess.remove_absolute(path)

func _revive(world) -> void:
	for title in ["Первый","Второй"]:
		var snap: Dictionary = world.goblins[0].make_snapshot()
		snap.name = title
		world.fallen_goblins.append(snap)
	world.gold = 0
	world.hud.set_revive_open(true)
	var button: Button = world.hud.revive_list.get_child(2).get_child(1)
	check(button.disabled, "revive without gold")
	world.gold = 999
	world.hud.refresh_revive_ui()
	check(button == world.hud.revive_list.get_child(2).get_child(1) and not button.disabled, "revive button rebuilt")
	button.pressed.emit()
	check(world.fallen_goblins.size() == 1 and world.goblins.back().goblin_name == "Первый", "wrong revive")
	button.pressed.emit()
	check(world.fallen_goblins.is_empty() and world.goblins.back().goblin_name == "Второй", "stale revive binding")
