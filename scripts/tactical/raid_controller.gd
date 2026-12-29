extends RefCounted
const Enemy = preload("res://scripts/enemy.gd")
const Conflicts = preload("res://scripts/systems/conflicts.gd")
const State = preload("res://scripts/world/world_state.gd")
var raids: Array[Dictionary] = []

func send_raid(world, farm: State.VillageData) -> void:
	# Этап 8: радиус и срок налёта масштабируются с картой (sc/2.5 при sc≥4 → ×2),
	# иначе на 320×240 станы и хутора разъезжаются дальше старого порога 1000 px
	# и механика налётов не срабатывает вовсе. На ≤160×120 — прежние значения.
	var sc: float = 1.0
	if world != null and world.has_method("_world_scale"):
		sc = float(world._world_scale())
	var raid_range: float = 1000.0 * (sc / 2.5 if sc >= 4.0 else 1.0)
	for e in world.enemies:
		if not is_instance_valid(e) or not e.alive or e.role != "resident" or not is_instance_valid(e.lair) or e.lair.poi_type != "bandit_camp":
			continue
		if e.lair.campaign == null or not e.lair.alive or e.state not in [Enemy.EnemyState.HOME_IDLE,Enemy.EnemyState.WANDER_HOME,Enemy.EnemyState.GUARD,Enemy.EnemyState.PATROL]:
			continue
		if e.global_position.distance_to(farm.pos) > raid_range:
			continue
		if world.free_sally_slots(e.lair) == 0:
			continue
		var path: PackedVector2Array = world.map.get_path_world(e.global_position, farm.pos)
		if path.is_empty() or path[-1].distance_to(farm.pos) > 48:
			continue
		e.role = "sally"
		e._roam_timer = 28.0 * (raid_range / 1000.0)
		e._enter_state(Enemy.EnemyState.ROAM)
		e.path = path
		e.path_index = Enemy.NavigationScript.start_index(path,e.global_position,4.0)
		raids.append({"actor":e,"farm":farm})
		world.mission.local.record(world.mission.result.living.turn,"raid_started","Разбойник направился в " + farm.name)
		return

func update(world) -> void:
	for i in range(raids.size()-1,-1,-1):
		var e = raids[i].actor
		var farm: State.VillageData = raids[i].farm
		if not is_instance_valid(e) or not e.alive or e.role != "sally" or e.state != Enemy.EnemyState.ROAM \
				or not is_instance_valid(e.lair) or not e.lair.alive:
			raids.remove_at(i)
			continue
		if e.global_position.distance_to(farm.pos) > 48:
			continue
		raids.remove_at(i)
		e._finish_sally()
		for village in world.villages:
			if village.village_id == farm.id and village.recovery_timer <= 0:
				village.capture_farm()
				Conflicts.resolve(world.mission.local, farm, world.mission.result.living.turn, e.lair.campaign)
				village.apply_harvest()
				world._show_note(world.mission.local.news.front())
