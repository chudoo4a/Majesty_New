extends RefCounted
const Enemy = preload("res://scripts/enemy.gd")

static func spawn(world, type: Enemy.EnemyType, pos: Vector2) -> Enemy:
	world.sim_stats["enemy_spawned"] = int(world.sim_stats.get("enemy_spawned",0)) + 1
	var e: Enemy = Enemy.new()
	e.enemy_type = type
	world.add_child(e)
	e.global_position = pos
	e.setup(world.map, world.king, world)
	configure(world, e, 16 + int(type) * 3)
	# Плавная эскалация, рассчитанная на час+: не взлетает за первые 10 минут.
	# Множители живут в Enemy и сохраняются при level-up (_recalc_stats).
	_apply_pressure_mults(world, e)
	world.enemies.append(e)
	world._mark_hostile_cache_dirty()
	return e

static func configure(world, e: Node, base_exp: int) -> void:
	var p_lvl: int = int(world.world_pressure_level)
	e.level_cap = wave_level_cap(p_lvl)
	e.exp_to_next_base = base_exp
	e.exp_to_next = base_exp

static func wave_level_cap(p_lvl: int) -> int:
	# P0/P1: до P6 — 2 (как раньше); после — P15=7, P17=8, P24=10, P30=12 (потолок 12).
	if p_lvl < 6:
		return 2
	return mini(12, 2 + mini(4, int(p_lvl / 3)) + mini(6, int(maxi(0, p_lvl - 10) / 3)))

static func _pressure_dmg_mult(p_lvl: int) -> float:
	# До P5 — прежние 1.2%/уровень; с P6 — 1.8%/уровень; после P40 — мягкий хвост.
	var early: float = 0.012 * float(mini(p_lvl, 5))
	var late: float = 0.018 * float(maxi(p_lvl - 5, 0))
	return 1.0 + minf(early + late, 0.72) + minf(0.006 * maxf(float(p_lvl - 40), 0.0), 0.36)

const TIER_HP_MULT := [1.10, 1.15, 1.35, 1.60, 1.85, 2.10]
const TIER_DMG_MULT := [1.0, 1.05, 1.15, 1.25, 1.35, 1.45]
const TIER_PRESSURE_START := 6
const TIER_PRESSURE_FULL := 12

static func tier_pressure_weight(p_lvl: int) -> float:
	return clampf(float(p_lvl - TIER_PRESSURE_START) / float(TIER_PRESSURE_FULL - TIER_PRESSURE_START), 0.0, 1.0)

static func tier_pressure_mult(tier: int, p_lvl: int) -> Dictionary:
	# Обычные монстры T1–T6 усиливаются по тиру с весом 0 при P<=6 и полным к P>=12.
	# Боссы (T7+) не затрагиваются этой таблицей (их баланс — отдельно).
	if p_lvl <= TIER_PRESSURE_START or tier < 1 or tier > 6:
		return {"hp": 1.0, "dmg": 1.0}
	var w: float = tier_pressure_weight(p_lvl)
	var idx: int = clampi(tier - 1, 0, 5)
	return {
		"hp": 1.0 + (float(TIER_HP_MULT[idx]) - 1.0) * w,
		"dmg": 1.0 + (float(TIER_DMG_MULT[idx]) - 1.0) * w,
	}

static func _pressure_hp_mult(world, p_lvl: int) -> float:
	if world != null and world.has_method("pressure_hp_mult"):
		return float(world.pressure_hp_mult(p_lvl))
	var early: float = 0.018 * float(mini(p_lvl, 5))
	var late: float = 0.024 * float(maxi(p_lvl - 5, 0))
	return 1.0 + minf(early + late, 0.96) + minf(0.012 * maxf(float(p_lvl - 40), 0.0), 0.72)

static func _apply_pressure_mults(world, e: Enemy) -> void:
	var p_lvl: int = int(world.world_pressure_level)
	if p_lvl <= 0:
		return
	e.hp_mult = _pressure_hp_mult(world, p_lvl)
	e.dmg_mult = _pressure_dmg_mult(p_lvl)
	if not e.is_boss:
		var tm: Dictionary = tier_pressure_mult(int(e.type_tier), p_lvl)
		e.hp_mult *= float(tm.get("hp", 1.0))
		e.dmg_mult *= float(tm.get("dmg", 1.0))
	e._recalc_stats()
	e.hp = e.max_hp

static func lair_level_cap_eff(lair: Node, p_lvl: int) -> int:
	return int(lair.level_cap) + mini(3, int(p_lvl / 5)) + mini(2, int(maxi(0, p_lvl - 15) / 15))

static func at_home(world, type: Enemy.EnemyType, pos: Vector2, home: Vector2, patrol: Array[Vector2], smart: bool = false, lair: Node = null, role: String = "stray") -> Enemy:
	world.sim_stats["enemy_spawned"] = int(world.sim_stats.get("enemy_spawned",0)) + 1
	var e: Enemy = Enemy.new()
	e.enemy_type = type
	world.add_child(e)
	var safe_pos: Vector2 = world._snap_world_pos(pos)
	var safe_home: Vector2 = world._snap_world_pos(home)
	e.global_position = safe_pos
	e.setup(world.map, world.king, world, safe_home, patrol)
	if lair == null:
		configure(world, e, 16 + int(type) * 3)
	e.is_smart = smart or e.is_smart
	if type == Enemy.EnemyType.ARCHER:
		e.is_smart = true
	e.lair = lair
	e.lair_id = int(lair.lair_id) if lair != null and ("lair_id" in lair) else -1
	e.role = role
	if lair == null and role == "stray":
		_apply_pressure_mults(world, e)
	world.enemies.append(e)
	world._mark_hostile_cache_dirty()
	return e

static func from_lair(world, lair: Node, type: int, role: String, is_sally: bool, attacker: Node = null) -> Node:
	if lair == null or not is_instance_valid(lair) or not lair.alive:
		return null
	if role != "defender" and not lair.can_spawn_more():
		world.inc_stat("lair_cap_blocked")
		lair.notify_cap_blocked("lair_cap_blocked")
		return null
	# Защитники по тревоге могут занимать резервные слоты (allow_reserve=true),
	# чтобы глобальный кап не обнулял тревогу логова.
	if not world._can_auto_spawn_enemy(role == "defender"):
		world.inc_stat("global_cap_blocked")
		lair.notify_cap_blocked("global_cap_blocked")
		world.record_world_event("global_cap_blocked", {"enemies": world.get_enemies().size(), "cap": world.global_auto_enemy_cap(), "source": "lair", "lair_id": lair.lair_id})
		return null
	var rng: RandomNumberGenerator = lair.rng
	var pos: Vector2 = lair.global_position + Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(-22.0, 22.0))
	var patrol: Array[Vector2] = []
	if lair.poi_type == "bandit_camp" and role == "resident":
		patrol = [
			world._snap_world_pos(lair.global_position + Vector2(80, 0)),
			world._snap_world_pos(lair.global_position + Vector2(-70, 30)),
			world._snap_world_pos(lair.global_position + Vector2(0, -70)),
		]
	var e: Enemy = at_home(world, type as Enemy.EnemyType, pos, lair.global_position, patrol, role == "defender" or type == Enemy.EnemyType.ARCHER, lair, role)
	var map_scale: float = maxf(1.0, float(world.map.map_width) / 64.0) if world.map != null and ("map_width" in world.map) else 1.0
	# Этап 8: на 320×240 (sc≥4) фланг вылазок шире (1.6 вместо пина 1.25);
	# на ≤160×120 прежнее значение без изменений.
	var roam_cap: float = 1.6 if map_scale >= 4.0 else 1.25
	e.roam_radius = float(lair.roam_radius) * minf(map_scale, roam_cap)
	e.sally_duration = float(lair.sally_duration)
	e.retreat_hp_ratio = 0.0 if role == "defender" else float(lair.retreat_hp_ratio)
	# Сначала общая прогрессия (exp-порог), затем кап уровня логова — иначе он затирается.
	configure(world, e, 14 + int(type) * 4)
	var p_lvl: int = int(world.world_pressure_level)
	var cap_eff: int = lair_level_cap_eff(lair, p_lvl)
	e.level_cap = cap_eff
	# P0: логова не «мясо», но ранняя игра (P<10) не тронута: старт с 1 уровня при P<10/r=0.
	var reinforcement_n: int = maxi(0, (int(lair.reinforcement) if "reinforcement" in lair else 0) - int(lair.training))
	var reinforcement_bonus: int = mini(maxi(0, reinforcement_n - 1), 2)
	var start_level: int = clampi(1 + reinforcement_bonus + mini(4, int(p_lvl / 8)), 1, maxi(1, cap_eff - 1))
	if role == "defender":
		start_level = mini(cap_eff, start_level + 1)
	e.level = start_level
	if p_lvl > 0 and "hp_mult" in e and "dmg_mult" in e:
		if p_lvl < 6:
			# Ранняя игра P<6: прежние лагерные множители без изменений.
			e.hp_mult = 1.0 + minf(0.010 * float(p_lvl), 0.80)
			e.dmg_mult = 1.0 + minf(0.007 * float(p_lvl), 0.50)
		else:
			# С P6 лагерные множители выровнены с волнами/бродячими + тир-множитель.
			e.hp_mult = _pressure_hp_mult(world, p_lvl)
			e.dmg_mult = _pressure_dmg_mult(p_lvl)
			if not e.is_boss:
				var tm: Dictionary = tier_pressure_mult(int(e.type_tier), p_lvl)
				e.hp_mult *= float(tm.get("hp", 1.0))
				e.dmg_mult *= float(tm.get("dmg", 1.0))
	e._recalc_stats()
	e.hp = e.max_hp
	for step in range(lair.training):
		e.gain_exp(e.exp_to_next)
	if role == "defender":
		e.leash_radius = 280.0
		e._target_memory_timer = 8.0
		if attacker != null and is_instance_valid(attacker):
			e.last_seen_pos = attacker.global_position
			e._target = attacker
		world.inc_stat("lair_defender_spawn")
		world.record_world_event("lair_defender_spawn", {"lair_id": lair.lair_id, "type": str(type), "enemy": e.name, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap()})
		if attacker != null and is_instance_valid(attacker):
			e._enter_state(Enemy.EnemyState.ALERT)
			e.search_timer = 8.0
		else:
			e._enter_state(Enemy.EnemyState.GUARD)
	elif is_sally:
		e._roam_timer = e.sally_duration
		world.inc_stat("lair_sally")
		world.record_world_event("lair_sally", {"lair_id": lair.lair_id, "type": str(type), "enemy": e.name, "bound": lair.get_bound_count(), "cap": lair.effective_bound_cap()})
		e._enter_state(Enemy.EnemyState.ROAM)
		e._pick_roam_target()
	return e
