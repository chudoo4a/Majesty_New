extends PoiMarker

class_name Lair
const LairRunMetrics = preload("res://scripts/run_metrics.gd")

## Живое логово: здоровье, пул привязанных монстров, периодические вылазки,
## тревожная защита и награда за разрушение.
## Тайминги рассчитаны на долгий прогон (час и более) и крупные карты.

const CONFIG := {
	"rat_nest": {
		"name_ru": "Гнездо крыс",
		"strength": 2,
		"enemy_type": Enemy.EnemyType.RAT,
		"base_bound": 3,
		"bound_cap": 5,
		"defense_allowance": 3,
		"exit_interval": 120.0,
		"roam_radius": 620.0,
		"sally_duration": 110.0,
		"retreat_hp_ratio": 0.25,
		"level_cap": 5,
		"max_hp": 120,
		"destroy_gold": 40,
		"destroy_exp": 20,
	},
	"bandit_camp": {
		"name_ru": "Лагерь лучников",
		"strength": 4,
		"enemy_type": Enemy.EnemyType.ARCHER,
		"base_bound": 2,
		"bound_cap": 4,
		"defense_allowance": 3,
		"exit_interval": 160.0,
		"roam_radius": 760.0,
		"sally_duration": 130.0,
		"retreat_hp_ratio": 0.30,
		"level_cap": 6,
		"max_hp": 170,
		"destroy_gold": 65,
		"destroy_exp": 35,
	},
	"brute_den": {
		"name_ru": "Логово громилы",
		"strength": 7,
		"enemy_type": Enemy.EnemyType.BRUTE,
		"base_bound": 1,
		"bound_cap": 3,
		"defense_allowance": 2,
		"exit_interval": 210.0,
		"roam_radius": 540.0,
		"sally_duration": 95.0,
		"retreat_hp_ratio": 0.40,
		"level_cap": 8,
		"max_hp": 240,
		"destroy_gold": 100,
		"destroy_exp": 55,
	},
	# Этап C (Монстры): 5 новых логов по биомам, t-окно ≈ pressure_min/50.
	"rot_hollow": {
		"name_ru": "Гнилая лощина",
		"strength": 3,
		"enemy_type": Enemy.EnemyType.BONE_SLIME,
		"base_bound": 2,
		"bound_cap": 4,
		"defense_allowance": 2,
		"exit_interval": 150.0,
		"roam_radius": 600.0,
		"sally_duration": 100.0,
		"retreat_hp_ratio": 0.28,
		"level_cap": 5,
		"max_hp": 180,
		"destroy_gold": 80,
		"destroy_exp": 40,
	},
	"bog_hollow": {
		"name_ru": "Топяная низина",
		"strength": 3,
		"enemy_type": Enemy.EnemyType.DROWNED_ONE,
		"base_bound": 2,
		"bound_cap": 4,
		"defense_allowance": 2,
		"exit_interval": 160.0,
		"roam_radius": 620.0,
		"sally_duration": 110.0,
		"retreat_hp_ratio": 0.30,
		"level_cap": 5,
		"max_hp": 200,
		"destroy_gold": 90,
		"destroy_exp": 45,
	},
	"ogre_cave": {
		"name_ru": "Пещера огров",
		"strength": 5,
		"enemy_type": Enemy.EnemyType.OGRE_FLAME,
		"base_bound": 1,
		"bound_cap": 2,
		"defense_allowance": 2,
		"exit_interval": 200.0,
		"roam_radius": 540.0,
		"sally_duration": 95.0,
		"retreat_hp_ratio": 0.40,
		"level_cap": 7,
		"max_hp": 280,
		"destroy_gold": 115,
		"destroy_exp": 60,
	},
	"rot_grove": {
		"name_ru": "Гнилая роща",
		"strength": 6,
		"enemy_type": Enemy.EnemyType.ROT_SAPLING,
		"base_bound": 2,
		"bound_cap": 3,
		"defense_allowance": 2,
		"exit_interval": 180.0,
		"roam_radius": 580.0,
		"sally_duration": 100.0,
		"retreat_hp_ratio": 0.30,
		"level_cap": 7,
		"max_hp": 240,
		"destroy_gold": 105,
		"destroy_exp": 55,
	},
	"troll_ravine": {
		"name_ru": "Ущелье троллей",
		"strength": 6,
		"enemy_type": Enemy.EnemyType.MOSS_TROLL,
		"base_bound": 1,
		"bound_cap": 2,
		"defense_allowance": 2,
		"exit_interval": 190.0,
		"roam_radius": 560.0,
		"sally_duration": 100.0,
		"retreat_hp_ratio": 0.25,
		"level_cap": 7,
		"max_hp": 260,
		"destroy_gold": 120,
		"destroy_exp": 60,
	},
}

var lair_id: int = -1
var base_poi_type: String = "rat_nest"
var lair_name_ru: String = "Логово"
var strength: int = 2
var max_hp: int = 80
var hp: int = 80
var base_max_hp: int = 80
var _scaled_pressure: int = -1
var alive: bool = true
var destroyed_rewarded: bool = false

var base_bound: int = 1
var bound_cap: int = 3
var defense_allowance: int = 1
var exit_interval: float = 120.0
var exit_enemy_type: int = Enemy.EnemyType.RAT
var roam_radius: float = 600.0
var sally_duration: float = 110.0
var retreat_hp_ratio: float = 0.2
var level_cap: int = 5
var destroy_gold: int = 25
var destroy_exp: int = 20
var attack_participants: Dictionary = {}

var map: Node = null
var king: Node = null
var world: Node = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var last_attacker: Node = null

var _exit_timer: float = 120.0
var _alarm_cd: float = 0.0
var _cap_log_cd: float = 0.0
var leader_id: int = -1
const State = preload("res://scripts/world/world_state.gd")
var campaign: State.LairData
var treasure: int = 0:
	get:
		return campaign.treasure if campaign != null else treasure
	set(value):
		if campaign != null:
			campaign.treasure = value
		else:
			treasure = value
var training := 0
var reinforcement: int = 0
var _leader_timer: float = 0.0
var _peace_timer: float = 0.0
var _revenge_cd: float = 0.0
var _social_cd: float = 0.0
var _alarm_flash: float = 0.0
var _bound_label_cache: String = ""
var _bound_label_t: float = -1.0
var _alarm_anim_t: float = 0.0


static func get_config(poi_type: String) -> Dictionary:
	return CONFIG.get(poi_type, {})


static func get_config_all() -> Dictionary:
	return CONFIG.duplicate(true)


func setup(_map: Node, _king: Node, _world: Node, center: Vector2, id: int, seed_val: int) -> void:
	base_poi_type = poi_type
	map = _map
	king = _king
	world = _world
	lair_id = id
	global_position = center
	rng.seed = seed_val
	var cfg: Dictionary = CONFIG.get(poi_type, CONFIG["rat_nest"])
	lair_name_ru = str(cfg.get("name_ru", "Логово"))
	strength = int(cfg.get("strength", 2))
	base_bound = int(cfg.get("base_bound", 1))
	bound_cap = int(cfg.get("bound_cap", 3))
	defense_allowance = int(cfg.get("defense_allowance", 1)) + 1
	exit_interval = float(cfg.get("exit_interval", 120.0))
	exit_enemy_type = int(cfg.get("enemy_type", Enemy.EnemyType.RAT))
	roam_radius = float(cfg.get("roam_radius", 600.0))
	sally_duration = float(cfg.get("sally_duration", 110.0))
	retreat_hp_ratio = float(cfg.get("retreat_hp_ratio", 0.2))
	level_cap = int(cfg.get("level_cap", 5))
	destroy_gold = int(cfg.get("destroy_gold", 25))
	destroy_exp = int(cfg.get("destroy_exp", 20))
	# HP логова масштабируется от ТЕКУЩЕГО давления (см. _sync_pressure_scale),
	# а не только в момент создания; ранняя игра P<6 почти не меняется.
	base_max_hp = int(cfg.get("max_hp", 80))
	var pressure: int = int(world.world_pressure_level) if world != null and ("world_pressure_level" in world) else 0
	_scaled_pressure = pressure
	max_hp = _calc_max_hp(pressure)
	hp = max_hp
	# P1: ранний первый выход логова (не меняя CONFIG.exit_interval для длинных прогонов).
	match poi_type:
		"rat_nest":
			_exit_timer = rng.randf_range(36.0, 64.0) * _sally_pace()
		"bandit_camp":
			_exit_timer = rng.randf_range(50.0, 85.0) * _sally_pace()
		"brute_den":
			_exit_timer = rng.randf_range(75.0, 115.0) * _sally_pace()
		_:
			_exit_timer = exit_interval * rng.randf_range(0.55, 1.0) * _sally_pace()
	leader_id = -1
	treasure = 0
	reinforcement = 0
	attack_participants.clear()
	_leader_timer = 0.0
	_peace_timer = 0.0
	_revenge_cd = 0.0
	_social_cd = 0.0
	name = "Lair_%d_%s" % [lair_id, poi_type]
	if world != null and world.has_method("record_world_event"):
		world.record_world_event("lair_created", {
			"lair_id": lair_id, "type": poi_type, "name": lair_name_ru,
			"hp": hp, "base_bound": base_bound, "bound_cap": bound_cap,
			"x": global_position.x, "y": global_position.y,
		})


func _calc_max_hp(pressure: int) -> int:
	var p_factor: float = 1.0 + 0.04 * float(mini(maxi(pressure, 0), 30))
	var r_factor: float = pow(1.15, float(maxi(0, reinforcement)))
	return maxi(1, int(round(float(base_max_hp) * p_factor * r_factor)))


func _sync_pressure_scale() -> void:
	if base_max_hp <= 0:
		return
	var p: int = int(world.world_pressure_level) if world != null and ("world_pressure_level" in world) else 0
	if p == _scaled_pressure:
		return
	var new_max: int = _calc_max_hp(p)
	var delta: int = new_max - max_hp
	_scaled_pressure = p
	if delta != 0:
		max_hp = new_max
		if delta > 0:
			hp = mini(max_hp, hp + delta)
		else:
			hp = mini(hp, max_hp)


func effective_bound_cap() -> int:
	var pressure: int = int(world.world_pressure_level) if world != null and ("world_pressure_level" in world) else 0
	# Поселения усиливаются постепенно за часовой прогон, но не бесконечно.
	return bound_cap + mini(2, int(pressure / 4)) + (1 if reinforcement >= 3 else 0)


func effective_defense_allowance() -> int:
	var pressure: int = int(world.world_pressure_level) if world != null and ("world_pressure_level" in world) else 0
	return defense_allowance + (1 if reinforcement >= 2 else 0) + mini(3, int(pressure / 10))


func get_leader() -> Node:
	if world == null or not world.has_method("get_enemies"):
		return null
	var best: Node = null
	var best_score: float = -1.0
	for e: Variant in world.get_enemies():
		if not is_instance_valid(e):
			continue
		if not ("lair_id" in e) or int(e.lair_id) != lair_id:
			continue
		if "alive" in e and not e.alive:
			continue
		var sc: float = float(e.level) * 10.0 + float(e.hp) / float(maxi(1, int(e.max_hp)))
		if sc > best_score:
			best_score = sc
			best = e
	return best


func is_leader(e: Node) -> bool:
	return e != null and is_instance_valid(e) and int(e.get_instance_id()) == leader_id


func can_revenge() -> bool:
	return alive and reinforcement >= 2 and treasure >= 10 and get_bound_count() >= 2


func revenge_sally_size() -> int:
	var n: int = 2
	if reinforcement >= 3:
		n += 1
	if treasure >= 40:
		n += 1
	return mini(4, n)


func can_social() -> bool:
	return alive and reinforcement >= 1 and treasure >= 3 and get_bound_count() >= 2


func _update_leader() -> void:
	var l: Node = get_leader()
	leader_id = int(l.get_instance_id()) if l != null else -1


func add_treasure(amount: int) -> void:
	if not alive or amount <= 0:
		return
	var before: int = treasure
	treasure = mini(50, treasure + amount)
	var added: int = treasure - before
	if added > 0:
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("lair_treasure_added", added)
		if world != null and world.has_method("record_world_event"):
			world.record_world_event("lair_treasure_change", {"lair_id": lair_id, "treasure": treasure, "added": added})


func get_bound_count() -> int:
	if world == null or not world.has_method("get_enemies"):
		return 0
	var n: int = 0
	for e: Variant in world.get_enemies():
		if not is_instance_valid(e): continue
		if "lair_id" in e and int(e.lair_id) == lair_id:
			n += 1
	return n


func bind_campaign(data: State.LairData) -> void:
	campaign = data
	if campaign != null:
		training = campaign.training
		for step in range(training):
			reinforce(true)

func apply_training() -> void:
	# Платное обучение кампании: каждый уровень даёт +1 уровень охране (включая первый), в пределах лимита.
	if campaign == null or not alive:
		return
	while training < campaign.training:
		training += 1
		reinforce(true)

func reinforce(from_training: bool = false) -> void:
	if reinforcement >= 5:
		return
	reinforcement += 1
	var p_now: int = int(world.world_pressure_level) if world != null and ("world_pressure_level" in world) else 0
	_scaled_pressure = p_now
	max_hp = _calc_max_hp(p_now)
	hp = max_hp
	# Укрепление поднимает ровно +1 уровень каждому живому монстру логова:
	# платное обучение кампании — с первого шага (from_training), мирное время — со второго (reinforcement >= 2).
	if (from_training or reinforcement >= 2) and world != null and world.has_method("get_enemies"):
		var p_lvl: int = int(world.world_pressure_level) if "world_pressure_level" in world else 0
		var cap_eff: int = level_cap + mini(3, int(p_lvl / 5)) + mini(2, int(maxi(0, p_lvl - 15) / 15))
		for e in world.get_enemies():
			if not is_instance_valid(e) or not ("lair_id" in e) or int(e.lair_id) != lair_id:
				continue
			if ("alive" in e) and not bool(e.alive):
				continue
			if not e.has_method("gain_exp"):
				continue
			if "level_cap" in e:
				e.level_cap = maxi(int(e.level_cap), cap_eff)
			if not ("level" in e) or int(e.level) >= cap_eff:
				continue
			var need: int = maxi(1, int(e.exp_to_next) - int(e.exp_points))
			e.gain_exp(need)
			if world.has_method("inc_stat"):
				world.inc_stat("lair_reinforce_levelup")

func _sally_pace() -> float:
	# P0: на большой карте первые вылазки всех логов не должны схлопываться в одно окно.
	if world == null:
		return 1.0
	var sc: float = 1.0
	if world.has_method("_world_scale"):
		sc = float(world._world_scale())
	elif "map" in world and world.map != null and "map_width" in world.map:
		sc = maxf(float(world.map.map_width) / 64.0, float(world.map.map_height) / 48.0)
	return clampf(sc / 1.75, 1.0, 1.35)

func tick(delta: float) -> void:
	if not alive:
		return
	if world != null and world.has_method("is_sim_active") and not world.is_sim_active():
		return
	_sync_pressure_scale()
	_alarm_cd = maxf(0.0, _alarm_cd - delta)
	if _alarm_flash > 0.0:
		_alarm_flash = maxf(0.0, _alarm_flash - delta)
		_alarm_anim_t += delta
		queue_redraw()
	_cap_log_cd = maxf(0.0, _cap_log_cd - delta)
	_revenge_cd = maxf(0.0, _revenge_cd - delta)
	_social_cd = maxf(0.0, _social_cd - delta)
	_leader_timer -= delta
	if _leader_timer <= 0.0:
		_leader_timer = 2.0
		_update_leader()
	# Укрепление логова: +1 уровень за 2 минуты без боя (до 3), +10% HP за уровень.
	if campaign != null or _alarm_cd > 0.0:
		_peace_timer = 0.0
	else:
		_peace_timer += delta
		if _peace_timer >= 120.0 and reinforcement < 5:
			_peace_timer = 0.0
			reinforce()
			if world != null and world.has_method("inc_stat"):
				world.inc_stat("lair_reinforcement_up")
			if world != null and world.has_method("record_world_event"):
				world.record_world_event("lair_reinforcement_up", {"lair_id": lair_id, "reinforcement": reinforcement, "max_hp": max_hp})
	# Месть логова: укреплённое логово с кладом само устраивает парную/групповую вылазку.
	if _revenge_cd <= 0.0 and can_revenge() and world != null and world.has_method("promote_lair_sally"):
		if world.promote_lair_sally(self, revenge_sally_size(), "revenge"):
			_revenge_cd = 120.0
			if world.has_method("inc_stat"):
				world.inc_stat("lair_revenge_sally")
		else:
			_revenge_cd = 5.0
	# Социальная жизнь логова: раз в 2 минуты двое спокойных жителей общаются.
	if _social_cd <= 0.0 and can_social() and world != null and world.has_method("get_enemies"):
		var social_count: int = 0
		for e: Variant in world.get_enemies():
			if social_count >= 2:
				break
			if not is_instance_valid(e) or not ("lair_id" in e) or int(e.lair_id) != lair_id:
				continue
			if ("role" in e) and str(e.role) != "resident":
				continue
			if not ("state" in e) or not ("life_substate" in e):
				continue
			if int(e.state) in [Enemy.EnemyState.HOME_IDLE, Enemy.EnemyState.WANDER_HOME, Enemy.EnemyState.GUARD, Enemy.EnemyState.PATROL]:
				if e.has_method("_start_life_substate"):
					e._start_life_substate("socialize")
					social_count += 1
		if social_count > 0:
			_social_cd = 120.0
			if world.has_method("inc_stat"):
				world.inc_stat("lair_social_event")
			if world.has_method("record_world_event"):
				world.record_world_event("lair_social", {"lair_id": lair_id, "count": social_count, "treasure": treasure, "reinforcement": reinforcement})
		else:
			_social_cd = 10.0
	_exit_timer -= delta
	if _exit_timer > 0.0:
		return
	_exit_timer = exit_interval * _sally_pace() * 0.78
	# P1: под давлением вылазки чаще, но не быстрее 0.5× базового интервала (P>=8 замедляем прирост).
	if world != null and ("world_pressure_level" in world):
		var p_raw: int = int(world.world_pressure_level)
		var factor: float = clampf(1.0 - 0.05 * float(mini(p_raw, 8)) - 0.005 * float(clampi(p_raw - 8, 0, 40)), 0.5, 1.0)
		_exit_timer *= factor
	if world == null:
		return
	# Сначала пополняем лимит (монстр появляется рядом с логовом).
	if can_spawn_more() and world.has_method("spawn_lair_enemy"):
		var spawned: Variant = world.spawn_lair_enemy(self, exit_enemy_type, "resident", false)
		if spawned != null:
			return
		# Глобальный кап не дал спавна — пробуем снова через 12 с, а не через весь интервал.
		_exit_timer = minf(_exit_timer, 12.0)
		return
	# Если лимит полный, один житель может выйти в вылазку (без превышения капа).
	if world.has_method("promote_lair_sally"):
		if world.promote_lair_sally(self):
			return
	# Все жители заняты (бой/тревога) — короткая повторная попытка.
	_exit_timer = minf(_exit_timer, 15.0)


func can_spawn_more() -> bool:
	return alive and get_bound_count() < effective_bound_cap()


func notify_cap_blocked(reason: String) -> void:
	if _cap_log_cd > 0.0:
		return
	_cap_log_cd = 10.0
	if world != null and world.has_method("record_world_event"):
		world.record_world_event(reason, {"lair_id": lair_id, "type": poi_type, "bound": get_bound_count(), "cap": effective_bound_cap()})


func on_enemy_unbind(_e: Node) -> void:
	# Счётчик привязки вычисляется по живым врагам, кэш не нужен
	pass


func trigger_alarm_visual() -> void:
	# Визуальный сигнал тревоги: пульсирующее кольцо и «!» над логовом
	_alarm_flash = 3.5
	_alarm_anim_t = 0.0
	queue_redraw()


func take_damage(amount: int, attacker: Node = null) -> void:
	if not alive:
		return
	_peace_timer = 0.0
	var reduced: int = maxi(1, amount)
	hp = maxi(0, hp - reduced)
	last_attacker = attacker
	if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker):
		attack_participants[attacker.get_instance_id()] = attacker
	queue_redraw()
	var main_node := get_parent()
	if main_node != null and main_node.has_method("spawn_damage_number"):
		main_node.spawn_damage_number(global_position + Vector2(0, -22), reduced, Color(1.0, 0.55, 0.25))
	if world != null and world.has_method("record_decision"):
		world.record_decision({
			"unit_name": lair_name_ru,
			"unit_type": str(lair_id),
			"unit_id": str(get_instance_id()),
			"team": "lair",
			"action": "lair_hit",
			"prev_action": "",
			"target": str(attacker.goblin_name) if attacker != null and is_instance_valid(attacker) and ("goblin_name" in attacker) else "",
			"reason": "hit",
			"score": float(reduced),
			"hp": hp,
			"hp_max": max_hp,
			"motivation": 0.0,
			"danger": 0.0,
			"dist_target": 0.0,
			"extra": {"lair_id": lair_id, "type": poi_type, "hp_before": hp + reduced, "hp_after": hp},
		})
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("lair_hit")
	if world != null and world.has_method("on_lair_alarm"):
		world.on_lair_alarm(self, attacker)
	if hp <= 0:
		alive = false
		poi_type = "destroyed"
		if world != null and world.has_method("on_lair_destroyed"):
			world.on_lair_destroyed(self, attacker)
		queue_redraw()


func _draw() -> void:
	if LairRunMetrics.data_only:
		return
	super._draw()
	if not alive:
		return
	var w: float = 34.0
	var hp_ratio: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var bar_y: float = -62.0
	draw_rect(Rect2(-w / 2.0, bar_y, w, 4.0), Color(0.1, 0.08, 0.08, 0.85))
	draw_rect(Rect2(-w / 2.0, bar_y, w * hp_ratio, 4.0), Color(0.85, 0.25, 0.2, 0.95))
	var f := ThemeDB.fallback_font
	if f != null:
		# р15: get_bound_count() сканирует всех врагов — кэшируем подпись на 0.5с.
		var now_t: float = float(world._world_time) if world != null and ("_world_time" in world) else 0.0
		if _bound_label_cache == "" or now_t - _bound_label_t >= 0.5 or now_t < _bound_label_t:
			_bound_label_t = now_t
			_bound_label_cache = "%s %d/%d" % [lair_name_ru, get_bound_count(), effective_bound_cap()]
		var bound_txt: String = _bound_label_cache
		draw_string(f, Vector2(-36.0, bar_y - 5.0), bound_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.92, 0.75, 0.9))
	var dbg: bool = bool(world.debug_draw) if world != null and ("debug_draw" in world) else false
	if dbg:
		var scale_f: float = maxf(1.0, float(map.map_width) / 64.0) if map != null and ("map_width" in map) else 1.0
		draw_arc(Vector2.ZERO, roam_radius * scale_f, 0, TAU, 48, Color(0.9, 0.35, 0.35, 0.10), 1.0)
	if _alarm_flash > 0.0:
		var pulse: float = 0.5 + 0.5 * sin(_alarm_anim_t * 10.0)
		var alpha: float = clampf(_alarm_flash / 1.0, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 24.0 + pulse * 8.0, 0, TAU, 32, Color(1.0, 0.2, 0.15, 0.85 * alpha), 2.5)
		draw_arc(Vector2.ZERO, 32.0 + pulse * 6.0, 0, TAU, 32, Color(1.0, 0.45, 0.2, 0.35 * alpha), 1.5)
		var f2 := ThemeDB.fallback_font
		if f2 != null:
			var mark_col := Color(1.0, 0.85 + 0.15 * pulse, 0.2, alpha)
			draw_circle(Vector2(0.0, -44.0 - pulse * 3.0), 9.0, Color(0.55, 0.05, 0.05, 0.85 * alpha))
			draw_string(f2, Vector2(-3.0, -39.5 - pulse * 3.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, mark_col)
