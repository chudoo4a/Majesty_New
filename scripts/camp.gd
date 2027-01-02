extends Node2D

class_name Camp
const RunMetrics = preload("res://scripts/run_metrics.gd")

## Стоянка короля: палатки лечения, кучи мусора и крысы лагеря (анти-AFK).
## Возникает при долгой неподвижности, разбирается при возобновлении пути.
## Тайминги рассчитаны на часовой прогон: лечение ограничено порогом HP,
## а крысы не дают золота, только 1 опыт.

const SHOP_TEX := preload("res://assets/sprites/buildings/camp_shop/camp_shop.png")
const FORGE_TEX := preload("res://assets/sprites/buildings/camp_forge/camp_forge.png")

const CONFIG := {
	"idle_to_form": 25.0,
	"max_tents": 3,
	"tent_radius": 110.0,
	"heal_per_sec": 0.14, # доля max_hp в секунду
	"heal_stop_min": 0.35,
	"heal_stop_max": 0.70,
	"break_dist": 96.0,
	"pile_level_times": [40.0, 120.0, 240.0],
	"max_piles": 3,
	"rat_first": 40.0,
	"rat_interval": 24.0,
	"max_rats_per_pile": 2,
	"max_rats_total": 6,
	"rat_level_cap": 2,
	"shop_open_delay": 5.0,
	"forge_open_delay": 15.0,
	"shop_interact_radius": 70.0,
}

var camp_id: int = 1
var world: Node = null
var map: Node = null
var anchor: Vector2 = Vector2.ZERO
var idle_time: float = 0.0
var active: bool = true
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var tents: Array[Vector2] = []
var piles: Array[Dictionary] = [] # {pos: Vector2, level: int, rats: int (computed)}
var shop_open: bool = false
var forge_open: bool = false
var shop_pos: Vector2 = Vector2.ZERO
var forge_pos: Vector2 = Vector2.ZERO
var _heal_log_cd: float = 0.0
var _rat_timer: float = 24.0


static func get_config_all() -> Dictionary:
	return CONFIG.duplicate(true)


func setup(_world: Node, _map: Node, _anchor: Vector2, id: int) -> void:
	world = _world
	map = _map
	anchor = _anchor
	camp_id = id
	rng.seed = int(map.map_seed) if map != null and ("map_seed" in map) else 1
	rng.seed = rng.seed + int(anchor.x) * 31 + int(anchor.y) * 17 + id * 97
	_rat_timer = float(CONFIG["rat_first"])
	_place_tents()
	_place_piles()
	shop_pos = _snap_spot(anchor + Vector2(-70.0, 30.0))
	forge_pos = _snap_spot(anchor + Vector2(70.0, -30.0))
	_update_buildings()
	_log_event("camp_formed", {"camp_id": camp_id, "tents": tents.size(), "piles": piles.size(), "x": anchor.x, "y": anchor.y})


func _snap_spot(p: Vector2) -> Vector2:
	if map != null and map.has_method("world_to_grid"):
		var cell: Vector2i = map.world_to_grid(p)
		if not map.is_walkable(cell):
			cell = map.find_nearest_walkable(cell)
		if cell.x >= 0:
			return map.grid_to_world(cell) + Vector2(float(map.tile_size) / 2.0, float(map.tile_size) / 2.0)
	return p


func _has_trade_charter() -> bool:
	return world != null and world.has_method("has_king_upgrade") and bool(world.has_king_upgrade("trade_charter"))


func _update_buildings() -> void:
	var charter: bool = _has_trade_charter()
	if not shop_open and (charter or idle_time >= float(CONFIG["shop_open_delay"])):
		shop_open = true
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("camp_shop_opened")
		_log_event("camp_shop_opened", {"camp_id": camp_id, "idle_time": idle_time, "x": shop_pos.x, "y": shop_pos.y})
		if world != null and world.has_method("_show_note"):
			world._show_note("На стоянке открылась лавка: зелья за личное золото гоблинов")
	if not forge_open and (charter or idle_time >= float(CONFIG["forge_open_delay"])):
		forge_open = true
		if world != null and world.has_method("inc_stat"):
			world.inc_stat("camp_forge_opened")
		_log_event("camp_forge_opened", {"camp_id": camp_id, "idle_time": idle_time, "x": forge_pos.x, "y": forge_pos.y})
		if world != null and world.has_method("_show_note"):
			world._show_note("На стоянке открылась кузня: оружие и броня по классам")
	if shop_open or forge_open:
		queue_redraw()


func is_shop_open() -> bool:
	return active and shop_open


func is_forge_open() -> bool:
	return active and forge_open


func shop_world_pos() -> Vector2:
	return shop_pos


func forge_world_pos() -> Vector2:
	return forge_pos


func _place_tents() -> void:
	tents.clear()
	var max_t: int = int(CONFIG["max_tents"])
	for i in range(max_t):
		var ang: float = TAU * (float(i) / float(max_t)) + rng.randf_range(-0.25, 0.25)
		var dist: float = rng.randf_range(74.0, 112.0)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * dist
		if map != null and map.has_method("world_to_grid"):
			var cell: Vector2i = map.world_to_grid(p)
			if not map.is_walkable(cell):
				cell = map.find_nearest_walkable(cell)
			if cell.x >= 0:
				p = map.grid_to_world(cell) + Vector2(float(map.tile_size) / 2.0, float(map.tile_size) / 2.0)
		tents.append(p)


func _place_piles() -> void:
	piles.clear()
	var max_p: int = int(CONFIG["max_piles"])
	for i in range(max_p):
		var ang: float = TAU * (float(i) / float(max_p)) + 0.7 + rng.randf_range(-0.3, 0.3)
		var dist: float = rng.randf_range(145.0, 205.0)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * dist
		if map != null and map.has_method("world_to_grid"):
			var cell: Vector2i = map.world_to_grid(p)
			if not map.is_walkable(cell):
				cell = map.find_nearest_walkable(cell)
			if cell.x >= 0:
				p = map.grid_to_world(cell) + Vector2(float(map.tile_size) / 2.0, float(map.tile_size) / 2.0)
		piles.append({"pos": p, "level": 0})


## Этап 8: радиусы стоянки масштабируются только на больших картах
## (sc≥3.5 → ×1.3); на ≤160×120 (sc=2.5) — прежние значения без изменений.
static func radius_cfg(w: Node, key: String) -> float:
	var v: float = float(CONFIG[key])
	if w != null and w.has_method("_world_scale") and float(w._world_scale()) >= 3.5:
		v *= 1.3
	return v


func is_near_tent(pos: Vector2) -> bool:
	var r: float = radius_cfg(world, "tent_radius")
	for t: Vector2 in tents:
		if pos.distance_to(t) <= r:
			return true
	return false


func get_level() -> int:
	var lv: int = 0
	for p: Dictionary in piles:
		lv = maxi(lv, int(p.get("level", 0)))
	return lv


func get_vermin_count() -> int:
	if world == null or not world.has_method("get_enemies"):
		return 0
	var n: int = 0
	for e: Variant in world.get_enemies():
		if not is_instance_valid(e): continue
		if "is_camp_vermin" in e and bool(e.is_camp_vermin) and ("camp_id" in e) and int(e.camp_id) == camp_id:
			n += 1
	return n


func rats_at_pile(pile_pos: Vector2) -> int:
	if world == null or not world.has_method("get_enemies"):
		return 0
	var n: int = 0
	for e: Variant in world.get_enemies():
		if not is_instance_valid(e): continue
		if "is_camp_vermin" in e and bool(e.is_camp_vermin) and e.global_position.distance_to(pile_pos) <= 180.0:
			n += 1
	return n


func tick(delta: float) -> void:
	if not active:
		return
	idle_time += delta
	_update_buildings()
	_heal_log_cd = maxf(0.0, _heal_log_cd - delta)
	_update_pile_levels()
	_heal_goblins(delta)
	_update_rats(delta)
	# Страж короны теперь всегда следует за королём (main.gd), стоянка его не создаёт.


func _update_pile_levels() -> void:
	var times: Array = CONFIG["pile_level_times"]
	var changed: bool = false
	for p: Dictionary in piles:
		var lv: int = int(p.get("level", 0))
		var target_lv: int = 0
		for i in range(times.size()):
			if idle_time >= float(times[i]):
				target_lv = i + 1
		if target_lv > lv:
			p["level"] = target_lv
			changed = true
			_log_event("camp_pile_level", {"camp_id": camp_id, "level": target_lv, "idle_time": idle_time, "x": p["pos"].x, "y": p["pos"].y})
			if world != null and world.has_method("inc_stat"):
				world.inc_stat("camp_pile_level")
	if changed:
		queue_redraw()


func _heal_goblins(delta: float) -> void:
	if world == null or not world.has_method("get_goblins"):
		return
	var rate: float = float(CONFIG["heal_per_sec"])
	var stop_min: float = float(CONFIG["heal_stop_min"])
	var stop_max: float = float(CONFIG["heal_stop_max"])
	var healed_now: int = 0
	# Горизонт 3/B: король тоже лечится у палаток стоянки (до stop_max).
	if "king" in world:
		var king_node = world.king
		if king_node != null and is_instance_valid(king_node) and ("hp" in king_node) and int(king_node.hp) > 0:
			var kmax: int = int(king_node.max_hp)
			var kstop: int = int(ceil(float(kmax) * stop_max))
			if int(king_node.hp) < kstop and is_near_tent(king_node.global_position) and ("camp_heal_acc" in king_node):
				king_node.camp_heal_acc = float(king_node.camp_heal_acc) + float(kmax) * rate * delta
				var ksteps: int = int(king_node.camp_heal_acc)
				if ksteps > 0:
					king_node.camp_heal_acc = float(king_node.camp_heal_acc) - float(ksteps)
					king_node.hp = mini(kmax, int(king_node.hp) + ksteps)
					healed_now += ksteps
					if world.has_method("inc_stat"):
						world.inc_stat("camp_king_heal", ksteps)
	for g: Variant in world.get_goblins():
		if not is_instance_valid(g): continue
		if not ("alive" in g) or not g.alive: continue
		# Палатки не отрывают носильщиков и не лечат активно воюющих/бегущих
		var g_state: int = int(g.state) if "state" in g else 0
		if g_state == int(Goblin.State.CARRYING) or g_state == int(Goblin.State.ATTACKING) or g_state == int(Goblin.State.FLEEING):
			continue
		var stop_ratio: float = clampf(float(g.camp_heal_stop) if "camp_heal_stop" in g else stop_max, stop_min, stop_max)
		var hp_max: int = int(g.max_hp) if "max_hp" in g else 1
		if int(g.hp) >= int(ceil(float(hp_max) * stop_ratio)):
			continue
		if not is_near_tent(g.global_position):
			continue
		g.camp_heal_acc = float(g.camp_heal_acc) if "camp_heal_acc" in g else 0.0
		g.camp_heal_acc += float(hp_max) * rate * delta
		var steps: int = int(g.camp_heal_acc)
		if steps > 0:
			g.camp_heal_acc -= float(steps)
			g.hp = mini(hp_max, int(g.hp) + steps)
			healed_now += steps
			if world.has_method("record_decision"):
				world.record_decision({
					"unit_name": str(g.goblin_name) if "goblin_name" in g else str(g.name),
					"unit_type": str(int(g.goblin_type)) if "goblin_type" in g else "0",
					"unit_id": str(g.get_instance_id()),
					"team": "goblin",
					"action": "camp_tent_heal",
					"prev_action": str(g_state),
					"target": "camp:%d" % camp_id,
					"reason": "camp_heal",
					"score": float(steps),
					"hp": int(g.hp),
					"hp_max": hp_max,
					"motivation": float(g.carry_motivation) if "carry_motivation" in g else 0.0,
					"danger": 0.0,
					"dist_target": 0.0,
					"extra": {"camp_id": camp_id, "heal": steps, "stop_ratio": stop_ratio},
				})
	if healed_now > 0 and world.has_method("inc_stat") and _heal_log_cd <= 0.0:
		_heal_log_cd = 2.0
		world.inc_stat("camp_tent_heal")
		_log_event("camp_tent_heal", {"camp_id": camp_id, "healed": healed_now})


func _rat_pressure_mult() -> float:
	if world == null or not ("world_pressure_level" in world):
		return 1.0
	var p: int = int(world.world_pressure_level)
	if p > 0 and p % 5 == 0:
		return 1.25
	return 1.0


func _effective_rat_first() -> float:
	var base: float = float(CONFIG["rat_first"])
	if _rat_pressure_mult() > 1.0:
		return maxf(10.0, base - 10.0)
	return base


func _update_rats(delta: float) -> void:
	if idle_time < _effective_rat_first():
		return
	if world == null or not world.has_method("spawn_camp_rat"):
		return
	# Сначала таймер: сканируем врагов только в момент реальной попытки спавна.
	_rat_timer -= delta * _rat_pressure_mult()
	if _rat_timer > 0.0:
		return
	if get_vermin_count() >= int(CONFIG["max_rats_total"]):
		_rat_timer = minf(5.0, float(CONFIG["rat_interval"]))
		return
	_rat_timer = float(CONFIG["rat_interval"])
	var active_piles: Array[Dictionary] = piles.filter(func(p): return int(p.get("level", 0)) > 0)
	if active_piles.is_empty():
		return
	active_piles.sort_custom(func(a, b): return rats_at_pile(a["pos"]) < rats_at_pile(b["pos"]))
	var pile: Dictionary = active_piles[0]
	if rats_at_pile(pile["pos"]) >= int(CONFIG["max_rats_per_pile"]):
		return
	world.spawn_camp_rat(self, pile["pos"])


func break_camp(reason: String) -> void:
	if not active:
		return
	active = false
	visible = false
	_log_event("camp_broken", {"camp_id": camp_id, "reason": reason, "idle_time": idle_time})
	if world != null and world.has_method("inc_stat"):
		world.inc_stat("camp_broken")
	# Крысы остаются бродячими одиночками, но сохраняют флаг анти-AFK (0 зол. / 1 опыт).
	if world != null and world.has_method("get_enemies"):
		for e: Variant in world.get_enemies():
			if is_instance_valid(e) and ("camp_id" in e) and int(e.camp_id) == camp_id:
				e.home_pos = e.global_position
				e.leash_radius = 300.0
				e.roam_radius = 0.0
				e._roam_timer = 0.0
				e.role = "stray"
				if e.has_method("_enter_state"):
					e._enter_state(Enemy.EnemyState.HOME_IDLE)
	if is_inside_tree():
		queue_free()


func _log_event(event: String, meta: Dictionary) -> void:
	if world != null and world.has_method("record_world_event"):
		world.record_world_event(event, meta)


const TENT_TEX := preload("res://assets/textures/props/camp_tent.png")
const PILE_TEX := preload("res://assets/textures/props/camp_pile.png")

func _draw() -> void:
	if RunMetrics.data_only:
		return
	var dbg: bool = bool(world.debug_draw) if world != null and ("debug_draw" in world) else false
	if dbg:
		draw_arc(Vector2.ZERO, radius_cfg(world, "break_dist"), 0, TAU, 48, Color(0.4, 0.9, 0.9, 0.14), 1.0)
		draw_arc(Vector2.ZERO, 205.0, 0, TAU, 48, Color(0.8, 0.6, 0.3, 0.10), 1.0)
	var f := ThemeDB.fallback_font
	for t: Vector2 in tents:
		var local_t: Vector2 = to_local(t)
		draw_circle(local_t, radius_cfg(world, "tent_radius"), Color(0.25, 0.65, 0.75, 0.06))
		if TENT_TEX != null:
			draw_texture_rect(TENT_TEX, Rect2(local_t.x - 24, local_t.y - 34, 48, 48), false)
		else:
			draw_colored_polygon(PackedVector2Array([
				local_t + Vector2(-12, 8), local_t + Vector2(0, -10), local_t + Vector2(12, 8)
			]), Color(0.72, 0.62, 0.42, 0.95))
			draw_line(local_t + Vector2(-12, 8), local_t + Vector2(12, 8), Color(0.35, 0.25, 0.18, 0.9), 2.0)
	for p: Dictionary in piles:
		var lv: int = int(p.get("level", 0))
		if lv <= 0:
			continue
		var lp: Vector2 = to_local(p["pos"])
		if PILE_TEX != null:
			var ps: float = 30.0 + float(lv) * 7.0
			draw_texture_rect(PILE_TEX, Rect2(lp.x - ps * 0.5, lp.y - ps * 0.72, ps, ps), false)
		else:
			draw_circle(lp, 7.0 + float(lv) * 2.0, Color(0.35, 0.28, 0.20, 0.9))
			draw_circle(lp + Vector2(2, -2), 3.0, Color(0.48, 0.40, 0.28, 0.9))
		if f != null:
			draw_string(f, lp + Vector2(-8, -13 - float(lv) * 2.0), "Мусор L%d" % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.9, 0.8, 0.6, 0.9))
	if shop_open:
		var sp: Vector2 = to_local(shop_pos)
		if SHOP_TEX != null:
			draw_texture_rect(SHOP_TEX, Rect2(sp.x - 34, sp.y - 46, 68, 68), false)
		else:
			draw_rect(Rect2(sp.x - 15, sp.y - 10, 30, 16), Color(0.55, 0.42, 0.25, 0.95))
			draw_line(sp + Vector2(-15, 6), sp + Vector2(-15, 14), Color(0.3, 0.22, 0.14, 0.95), 2.0)
			draw_line(sp + Vector2(-15, 6), sp + Vector2(15, 6), Color(0.3, 0.22, 0.14, 0.95), 2.0)
			draw_circle(sp + Vector2(15, 6), 5.0, Color(0.3, 0.22, 0.14, 0.95))
		if f != null:
			draw_string(f, sp + Vector2(-18, -50), "Лавка", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.9, 0.55, 0.95))
	if forge_open:
		var fp: Vector2 = to_local(forge_pos)
		if FORGE_TEX != null:
			draw_texture_rect(FORGE_TEX, Rect2(fp.x - 30, fp.y - 40, 60, 60), false)
		else:
			draw_rect(Rect2(fp.x - 13, fp.y - 12, 26, 8), Color(0.35, 0.37, 0.42, 0.95))
			draw_rect(Rect2(fp.x - 5, fp.y - 10, 10, 16), Color(0.28, 0.30, 0.34, 0.95))
			draw_circle(fp + Vector2(0, -14), 4.0, Color(1.0, 0.55, 0.2, 0.85))
		if f != null:
			draw_string(f, fp + Vector2(-22, -44), "Кузня", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.8, 0.55, 0.95))
	if f != null:
		draw_string(f, Vector2(-32, -30), "Стоянка (палаток: %d, крыс: %d/%d)" % [tents.size(), get_vermin_count(), int(CONFIG["max_rats_total"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7, 0.95, 0.9, 0.9))
