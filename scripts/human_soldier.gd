extends Node2D
## Боец карательного отряда короля людей (P1). Отдельный узел, не Enemy;
## подчиняется HumanSquad, умеет драться с гоблинами и получать урон от них.

class_name HumanSoldier

enum Role { SPEARMAN, CROSSBOWMAN, CAPTAIN, STANDARD }

const ART_CELL := 128.0
const ART_SHEETS := {
	"spearman": preload("res://assets/sprites/humans/royal_guard_swordsman/royal_guard_swordsman_sheet.png"),
	"captain": preload("res://assets/sprites/humans/royal_guard_captain/royal_guard_captain_sheet.png"),
	"crossbowman": preload("res://assets/sprites/humans/royal_guard_crossbowman/royal_guard_crossbowman_sheet.png"),
	"standard": preload("res://assets/sprites/humans/royal_guard_standard_bearer/royal_guard_standard_bearer_sheet.png"),
}

var role: int = Role.SPEARMAN
var role_key: String = "spearman"
var squad: Node = null
var alive: bool = true
var is_human_soldier: bool = true
var is_hostile_human: bool = true
var level: int = 2

var max_hp: int = 34
var hp: int = 34
var attack_damage: int = 6
var attack_range: float = 26.0
var attack_cooldown: float = 1.1
var armor: int = 2
var move_speed: float = 56.0

var formation_offset: Vector2 = Vector2.ZERO
var _attack_cd: float = 0.0
var _bob_t: float = 0.0
var _facing: Vector2 = Vector2(0, 1)
var _art_tex: Texture2D = null
var _anim_t: float = 0.0
var _moving: bool = false
var _squad_moving: bool = false
var _attack_anim_t: float = 0.0

func set_squad_moving(moving: bool) -> void:
	_squad_moving = moving

func setup(squad_ref: Node, role_name: String, unit_level: int, offset: Vector2) -> void:
	squad = squad_ref
	role_key = role_name
	_art_tex = ART_SHEETS.get(role_name, ART_SHEETS["spearman"]) as Texture2D
	_anim_t = 0.0
	_moving = false
	_squad_moving = false
	_attack_anim_t = 0.0
	level = maxi(1, unit_level)
	formation_offset = offset
	position = offset
	match role_name:
		"captain":
			role = Role.CAPTAIN
			max_hp = 55; attack_damage = 10; attack_range = 28.0; attack_cooldown = 1.0; armor = 3; move_speed = 58.0
		"spearman":
			role = Role.SPEARMAN
			max_hp = 34; attack_damage = 6; attack_range = 26.0; attack_cooldown = 1.1; armor = 2; move_speed = 56.0
		"crossbowman":
			role = Role.CROSSBOWMAN
			max_hp = 24; attack_damage = 8; attack_range = 170.0; attack_cooldown = 2.0; armor = 1; move_speed = 50.0
		"standard":
			role = Role.STANDARD
			max_hp = 32; attack_damage = 4; attack_range = 24.0; attack_cooldown = 1.2; armor = 1; move_speed = 54.0
		_:
			role = Role.SPEARMAN
	max_hp += (level - 1) * 6
	attack_damage += (level - 1)
	hp = max_hp
	queue_redraw()

func role_name_ru() -> String:
	match role_key:
		"captain": return "Капитан карателей"
		"crossbowman": return "Арбалетчик карателей"
		"standard": return "Знаменосец карателей"
		_: return "Копейщик карателей"

func tick(delta: float, target) -> void:
	if not alive or delta <= 0.0:
		return
	_bob_t += delta
	_anim_t += delta
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)
	_moving = false
	_attack_cd = maxf(0.0, _attack_cd - delta)
	var target_valid: bool = target != null and is_instance_valid(target) and (not ("alive" in target) or bool(target.alive))
	if target_valid and squad != null and is_instance_valid(squad):
		var target_pos: Vector2 = (target as Node2D).global_position
		var dist: float = global_position.distance_to(target_pos)
		if dist <= attack_range + 2.0:
			if _attack_cd <= 0.0:
				_attack_cd = attack_cooldown
				_attack_anim_t = 0.28
				if target.has_method("take_damage"):
					var dmg: int = attack_damage
					if squad.has_method("compute_damage"):
						dmg = int(squad.compute_damage(self))
					_facing = (target_pos - global_position).normalized()
					target.take_damage(dmg, self)
			queue_redraw()
			return
		_move_toward_local((squad as Node2D).to_local(target_pos), delta)
		queue_redraw()
		return
	# Нет цели — возвращаемся в строй.
	if position.distance_to(formation_offset) > 2.0:
		_move_toward_local(formation_offset, delta)
	queue_redraw()

func _move_toward_local(dest: Vector2, delta: float) -> void:
	var to: Vector2 = dest - position
	var d: float = to.length()
	if d <= 0.5:
		return
	var step: float = minf(d, move_speed * delta)
	_facing = to / d
	position += _facing * step
	_moving = true

func take_damage(amount: int, attacker: Node = null) -> void:
	if not alive:
		return
	var eff_armor: int = armor
	if squad != null and is_instance_valid(squad) and squad.has_method("get_bonus_armor"):
		eff_armor += int(squad.get_bonus_armor(self))
	var reduced: int = maxi(1, amount - eff_armor)
	hp -= reduced
	var world_ref: Variant = squad.world if squad != null and ("world" in squad) else null
	if world_ref != null and world_ref.has_method("spawn_damage_number"):
		world_ref.spawn_damage_number(global_position + Vector2(0, -22), reduced, Color(1.0, 0.35, 0.3))
	if hp <= 0:
		_die(attacker)
		return
	queue_redraw()

func _die(attacker: Node = null) -> void:
	if not alive:
		return
	alive = false
	hp = 0
	if squad != null and is_instance_valid(squad) and squad.has_method("on_unit_killed"):
		squad.on_unit_killed(self, attacker)
	queue_free()

func _draw() -> void:
	if not alive:
		return
	if _draw_art():
		return
	var bob: float = sin(_bob_t * 5.0) * 0.7
	# Тень
	var sh := PackedVector2Array()
	for i in range(12):
		var a: float = TAU * float(i) / 12.0
		sh.append(Vector2(0, 4) + Vector2(cos(a) * 9.0, sin(a) * 4.0))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.22))
	var body_col: Color = Color(0.42, 0.50, 0.62)
	var trim_col: Color = Color(0.86, 0.72, 0.30)
	match role:
		Role.CAPTAIN:
			body_col = Color(0.55, 0.20, 0.20); trim_col = Color(0.95, 0.78, 0.25)
		Role.SPEARMAN:
			body_col = Color(0.36, 0.46, 0.58); trim_col = Color(0.72, 0.74, 0.78)
		Role.CROSSBOWMAN:
			body_col = Color(0.42, 0.38, 0.26); trim_col = Color(0.85, 0.72, 0.40)
		Role.STANDARD:
			body_col = Color(0.40, 0.28, 0.50); trim_col = Color(0.95, 0.80, 0.25)
	# Тело и голова
	draw_circle(Vector2(0, -12 + bob * 0.4), 8.5, body_col)
	draw_arc(Vector2(0, -12 + bob * 0.4), 8.5, 0.0, TAU, 18, Color(0.15, 0.11, 0.08, 0.95), 1.6)
	draw_circle(Vector2(0, -26 + bob), 6.5, Color(0.87, 0.70, 0.52))
	draw_arc(Vector2(0, -26 + bob), 6.5, 0.0, TAU, 16, Color(0.15, 0.11, 0.08, 0.95), 1.5)
	# Шлем
	draw_arc(Vector2(0, -27 + bob), 7.5, PI, TAU, 12, trim_col, 3.5)
	# Оружие/атрибуты
	match role:
		Role.SPEARMAN, Role.CAPTAIN:
			draw_line(Vector2(9, -24), Vector2(9, 8), Color(0.72, 0.72, 0.74), 2.0)
			draw_colored_polygon(PackedVector2Array([Vector2(8, -26), Vector2(11, -32), Vector2(12, -25)]), Color(0.88, 0.88, 0.9))
			if role == Role.CAPTAIN:
				draw_rect(Rect2(-11, -17, 5, 13), Color(0.86, 0.72, 0.25))
		Role.CROSSBOWMAN:
			draw_line(Vector2(-2, -18), Vector2(11, -14), Color(0.40, 0.28, 0.16), 2.5)
			draw_arc(Vector2(5, -16), 7.0, -PI * 0.45, PI * 0.45, 8, Color(0.62, 0.62, 0.66), 1.8)
		Role.STANDARD:
			draw_line(Vector2(9, -36), Vector2(9, 6), Color(0.42, 0.30, 0.18), 2.2)
			draw_colored_polygon(PackedVector2Array([Vector2(9, -35), Vector2(27, -30), Vector2(9, -24)]), Color(0.78, 0.20, 0.18))
			draw_polyline(PackedVector2Array([Vector2(9, -35), Vector2(27, -30), Vector2(9, -24)]), Color(0.98, 0.86, 0.36), 1.5)
	# Полоска здоровья
	if hp < max_hp:
		var w: float = 22.0
		var r: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		draw_rect(Rect2(-w * 0.5, -48.0, w, 3.0), Color(0.08, 0.07, 0.06, 0.85))
		draw_rect(Rect2(-w * 0.5, -48.0, w * r, 3.0), Color(0.95, 0.40, 0.30, 0.95))

func _draw_art() -> bool:
	if _art_tex == null:
		return false
	var row: int = 0
	var col: int = 0
	var bob_y: float = 0.0
	var phase: float = float(get_index()) * 0.21
	if _attack_anim_t > 0.0:
		row = 2
		col = clampi(int((0.28 - _attack_anim_t) / 0.28 * 4.0), 0, 3)
	elif _moving or _squad_moving:
		row = 1
		col = int(_anim_t * 9.0 + phase) % 4
	else:
		# В покое — один кадр + лёгкое дыхание (без медленного перелистывания поз).
		row = 0
		col = 0
		bob_y = sin(_anim_t * 2.8 + phase) * 0.7
	var sz: float = 66.0 if role_key == "standard" else 58.0
	var top_y: float = 7.0 - sz
	# Тень под ногами.
	var sh := PackedVector2Array()
	for i in range(12):
		var a: float = TAU * float(i) / 12.0
		sh.append(Vector2(0, 6) + Vector2(cos(a) * 12.0, sin(a) * 5.0))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.24))
	var src := Rect2(col * ART_CELL, row * ART_CELL, ART_CELL, ART_CELL)
	var flip: bool = _facing.x < -0.15
	if flip:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect_region(_art_tex, Rect2(-sz * 0.5, top_y + bob_y, sz, sz), src)
	if flip:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if hp < max_hp:
		var w: float = 26.0
		var r: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		var by: float = top_y - 4.0
		draw_rect(Rect2(-w * 0.5, by, w, 3.0), Color(0.08, 0.07, 0.06, 0.85))
		draw_rect(Rect2(-w * 0.5, by, w * r, 3.0), Color(0.95, 0.40, 0.30, 0.95))
	return true
