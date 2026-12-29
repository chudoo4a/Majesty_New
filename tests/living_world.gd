extends SceneTree

const Game = preload("res://scenes/Game.tscn")
const Journey = preload("res://scripts/journey.gd")
const Living = preload("res://scripts/living_world.gd")
var failed := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = Game.instantiate()
	game.save_path = "user://living_test_%d.save" % Time.get_ticks_usec()
	root.add_child(game)
	var start := Time.get_ticks_usec()
	game._new(Journey.BELL)
	var run: Journey = game.run
	print("survey_ms=", (Time.get_ticks_usec()-start)/1000)
	check(Journey.WorldSave.valid(run.living.snapshot(),run.nodes),"initial geography")
	var untouched := run.living.snapshot()
	game._inspect_region(7)
	check(game.selected == 1 and game.content.has_node("RegionReport"),"inspection changed route")
	await process_frame
	check(run.living.snapshot() == untouched,"atlas advanced time")
	_trade(run,game.save_path)
	_progress(run)
	_defense(run)
	game._depart()
	var world = game.world
	var mission = world.mission
	var state: Journey.State = mission.result.living
	var local: Journey.State.Region = state.regions[1]
	check(local.villages.size() == world.villages.size() and local.lairs.size() == world.lairs.size(),"survey count mismatch")
	for camp in world.lairs:
		check(local.lairs[camp.lair_id].pos == camp.global_position,"missing camp")
	for v in world.villages:
		check(local.villages[v.village_id].pos == v.global_position,"village moved")
	world.paused = true
	world._process(60.0)
	check(state.snapshot() == untouched,"paused world advanced")
	world.paused = false
	_raid(world)
	var lair = world.lairs.front()
	var defender = world.enemies.filter(func(e): return e.lair_id == lair.lair_id).front()
	var level: int = defender.level
	lair.treasure = 6
	mission.update_living_world(world,75)
	check(lair.campaign.treasure == 0 and lair.reinforcement == 1,"active camp investment")
	check(defender.level == level + 1,"active defender training applied twice")
	check(state.turn == 2 and state.elapsed == 15.0,"idle time")
	check(run.living.snapshot() == untouched,"attempt changed checkpoint")
	game._launch()
	world = game.world
	mission = world.mission
	check(mission.result.living.snapshot() == untouched,"retry did not rewind all maps")
	var village = world.villages[0]
	var grain: int = village.settlement.grain
	village.apply_loot("barn",0)
	check(village.settlement.grain == grain-4,"loot counted incorrectly")
	mission.update_living_world(world,135.0)
	check(mission.result.living.regions[7].snapshot() != untouched.regions[7],"final region frozen")
	var next: Journey.State.Region = mission.result.living.regions[mission.region.next.front()]
	for camp in next.lairs.values():
		camp.training = 2
	for farm in next.villages.values():
		farm.training = 2
	world.king.global_position = mission.finish
	world._check_win_lose()
	await process_frame
	var saved := Journey.new(1,Journey.FEAST)
	check(saved.restore(game.save_path) and saved.living.snapshot() == run.living.snapshot(),"victory save")
	check(run.living.turn == 4 and run.living.elapsed == 15,"remainder lost")
	var previous := run.living.snapshot()
	game._depart()
	world = game.world
	for v in world.villages:
		check(v.defense_training == 2,"militia training lost")
		for person in v.villagers:
			var damage := 3 if person.role == "elder" else 4
			check(person.attack_damage == damage + 2,"militia damage")
		var data: Dictionary = previous.regions[run.active].villages[v.village_id]
		check(v.barn_loot_left == int(data.grain)/4 and v.initial_peasant_count == data.families,"map ignored prior growth")
	check(not world.lairs.is_empty(),"no camps on second map")
	for camp in world.lairs:
		check(camp.reinforcement == 2 and camp.hp == camp.max_hp,"missing fortifications")
	for enemy in world.enemies:
		if enemy.lair_id >= 0:
			check(enemy.level == 3,"guard experience missing")
	world.mission.update_living_world(world,15)
	check(world.mission.result.living.turn == 5,"time across victories")
	world.king.hp = 0
	world._check_win_lose()
	await process_frame
	check(run.living.snapshot() == previous,"loss mutated campaign")
	var path: String = game.save_path
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	print("[LIVING] failures=",failed)
	quit(1 if failed else 0)

func _trade(run: Journey, path: String) -> void:
	var original := run.living
	var s: Journey.State = original.fork()
	var a := 1
	var b: int = run.nodes[a].next.front()
	var src: Journey.State.Region = s.regions[a]
	var dst: Journey.State.Region = s.regions[b]
	var sender: Journey.State.VillageData = src.villages.values().front()
	var receiver: Journey.State.VillageData = dst.villages.values().front()
	sender.grain = 12
	receiver.grain = 0
	sender.buildings = ["tower"]
	receiver.buildings = ["tower","house"]
	check(Living.Trade.dispatch(s,run.nodes,a,b,{}),"no shipment")
	check(sender.grain == 10 and receiver.grain == 0,"premature delivery")
	run.living = s
	var copy := Journey.new(10,Journey.FEAST)
	check(run.save(path) and copy.restore(path) and copy.living.snapshot() == s.snapshot(),"shipment save")
	run.living = original
	Living.advance(copy.living,run.nodes,30)
	check(copy.living.regions[b].villages[receiver.id].grain >= 2,"delivery lost")
	var invalid_ids := s.snapshot()
	var camps: Array = invalid_ids.regions[1].lairs.values()
	camps[1].id = camps[0].id
	check(not Journey.WorldSave.valid(invalid_ids,run.nodes),"duplicate lair number")
	var corrupt := s.snapshot()
	corrupt.trips[0].b = 7
	check(not Journey.WorldSave.valid(corrupt,run.nodes),"invalid road")
	s.trips.clear()
	sender.hunger = 2
	sender.grain = 0
	receiver.grain = 10
	var total: int = sender.families + receiver.families
	check(Living.Trade.dispatch(s,run.nodes,a,b,{}),"no resettlement")
	check(sender.families + receiver.families == total-1,"family remained at home")
	Living.Trade.arrive(s.trips.front(),s.regions,run.nodes,1)
	check(sender.families + receiver.families == total,"duplicated family")
	var legacy := run._read(path)
	for region in legacy.living.regions.values():
		for camp in region.lairs.values():
			camp.erase("id")
			camp.erase("training")
	var old := FileAccess.open(path,FileAccess.WRITE)
	old.store_var(legacy)
	old.close()
	check(copy.restore(path) and copy.living.snapshot() == legacy_snapshot(legacy.living),"v3 migration")
	# Порядок ключей в новом сохранении больше не определяет, кому достаётся добыча.
	var shuffled := copy.living.snapshot()
	var first: Dictionary = shuffled.regions[1].lairs
	var positions := first.keys()
	first[positions.front()].treasure = 17
	positions.reverse()
	var reversed := {}
	for pos in positions:
		reversed[pos] = first[pos]
	shuffled.regions[1].lairs = reversed
	copy.living.load_snapshot(shuffled)
	check(copy.living.regions[1].lairs[1].treasure == 17,"camp id changed after reorder")
	legacy.erase("living")
	legacy.version = 2
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_var(legacy)
	f.close()
	check(copy.restore(path) and copy.nodes == run.nodes and copy.living == null,"v2 migration")

func legacy_snapshot(data: Dictionary) -> Dictionary:
	var result := data.duplicate(true)
	for region in result.regions.values():
		var number := 0
		for camp in region.lairs.values():
			number += 1
			camp.id = number
			camp.training = 0
	return result

func _progress(run: Journey) -> void:
	var s: Journey.State = run.living.fork()
	var other: Journey.State = run.living.fork()
	var start := Time.get_ticks_usec()
	Living.advance(s,run.nodes,3600.0)
	print("120_turns_ms=",(Time.get_ticks_usec()-start)/1000.0)
	var trips := 0
	var migrants := 0
	for i in range(120):
		Living.advance(other,run.nodes,30.0)
		check(Journey.WorldSave.valid(other.snapshot(),run.nodes),"invalid state at turn %d" % i)
		for t in other.trips:
			trips += 1
			if t.family:
				migrants += 1
	print("trips=",trips," families=",migrants)
	check(trips > 0,"no autonomous trade")
	check(s.snapshot() == other.snapshot(),"time grouping changes outcome")
	for id in s.regions:
		check(not s.regions[id].news.is_empty(),"no activity in %d" % id)

func _raid(world) -> void:
	var mission = world.mission
	for v in world.villages:
		mission.patrols.send_raid(world,v.settlement)
		if mission.patrols.raids.is_empty():
			continue
		var e = mission.patrols.raids.front().actor
		# Второй боец уже в вылазке. Налёт не может использовать место для мести.
		var other = world.enemies.filter(func(unit): return unit != e and unit.lair == e.lair).front()
		var previous_role: String = other.role
		other.role = "sally"
		check(world.free_sally_slots(e.lair) == 0 and world.free_sally_slots(e.lair,"revenge") == 1,"shared sally limit")
		var candidates: Array = world.enemies
		world.enemies = candidates.filter(func(unit): return unit.lair == e.lair)
		mission.patrols.send_raid(world,v.settlement)
		check(mission.patrols.raids.size() == 1,"raid used revenge slot")
		world.enemies = candidates
		other.role = previous_role
		var stock: int = v.settlement.grain
		var gold: int = world.gold
		var anger: float = world.human_anger
		mission.update_living_world(world,0)
		check(v.settlement.grain == stock,"remote theft on loaded map")
		# Этап 8: на 320×240 путь стан→хутор до 2000 px (~36 с при 55 px/s) —
		# лимит ожидания удваивается вместе с радиусом налёта.
		for step in range(3600):
			e._act(1.0/60.0)
			mission.update_living_world(world,0)
			if mission.patrols.raids.is_empty():
				break
		check(v.settlement.grain == stock-2 and v.settlement.damage == 2,"raid failed to reach farm")
		v.settlement.damage = 0
		v.settlement.buildings = ["tower"]
		e.role = "sally"
		e._enter_state(mission.Enemy.EnemyState.ROAM)
		mission.patrols.raids.append({"actor":e,"farm":v.settlement})
		mission.update_living_world(world,0)
		check(v.settlement.grain == stock-2 and v.defense_training == 1,"active watch failed to defend")
		check(world.gold == gold and world.human_anger == anger and mission.result.anger() == 0,"player blamed for bandit")
		return
	check(false,"no reachable bandit on seed 101")

func _defense(run: Journey) -> void:
	var state: Journey.State = run.living.fork()
	var r: Journey.State.Region = state.regions[1]
	var camp: Journey.State.LairData = r.lairs.values().front()
	camp.treasure = 5
	Living.Conflicts.develop(r,101,1,true,false)
	check(camp.training == 0,"free upgrade during famine")
	camp.treasure = 6
	Living.Conflicts.develop(r,101,2,true,false)
	check(camp.training == 1 and camp.treasure == 0,"camp investment")
	var farm: Journey.State.VillageData = r.villages.values().front()
	farm.buildings = ["tower","house","barn"]
	farm.grain = farm.families
	Living.Economy.build(r,farm,2,false)
	check(farm.training == 0,"hungry village trained")
	farm.grain += 5
	Living.Economy.build(r,farm,3,false)
	check(farm.training == 1 and farm.grain == farm.families + 2,"drill cost")
	check(Journey.WorldSave.valid(state.snapshot(),run.nodes),"valid training rejected")
	var stock := farm.grain
	Living.Conflicts.resolve(r,farm,4,camp)
	check(farm.training == 2 and farm.grain == stock and r.events.back().kind == "defended","tower defense")
	camp.training = 4
	check(not Journey.WorldSave.valid(state.snapshot(),run.nodes),"invalid camp training")
	camp.training = 1
	farm.training = -1
	check(not Journey.WorldSave.valid(state.snapshot(),run.nodes),"invalid militia training")
