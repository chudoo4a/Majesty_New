extends Node2D
## Мирный караван между деревнями (этап «живой мир»): движется по дорогам,
## при контакте с гоблинами грабится (золото + рост ярости людей).
## Модуль без class_name (preload).
const NavigationScript = preload("res://scripts/navigation.gd")
const RunMetrics = preload("res://scripts/run_metrics.gd")
# р9: спрайт каравана (при отсутствии — прежняя процедурная отрисовка).
const CARAVAN_TEX := preload("res://assets/textures/props/caravan.png")

var map: Node = null
var path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var speed: float = 62.0
var goal_pos: Vector2 = Vector2.ZERO
var gold: int = 24
var from_village: int = -1
var to_village: int = -1
var alive: bool = true
var escort: bool = false
var base_speed: float = 62.0
var panic_timer: float = 0.0
var panic_cd: float = 0.0
var _nav_step: Dictionary = {"position": Vector2.ZERO, "path_index": 0, "moved": 0.0, "dir": Vector2.ZERO}

func setup(map_ref: Node, from_pos: Vector2, to_pos: Vector2, from_id: int, to_id: int, rng: RandomNumberGenerator = null) -> void:
	map = map_ref
	from_village = from_id
	to_village = to_id
	goal_pos = to_pos
	global_position = from_pos
	gold = rng.randi_range(18, 30) if rng != null else 24
	if map != null and map.has_method("get_path_world"):
		path = map.get_path_world(from_pos, to_pos)
	if path.is_empty():
		# р15: нет пути — обоз не «призрачный» (раньше шёл по прямой сквозь стены/реку).
		alive = false
		return
	path_index = NavigationScript.start_index(path, global_position, 4.0)
	z_index = 3

## р14: паника — обоз ускоряется на 3 с (раз в 5 с) и теряет часть золота.
func panic() -> int:
	if not alive:
		return 0
	panic_cd = 5.0
	panic_timer = 3.0
	var dropped: int = int(float(gold) * 0.25)
	gold = maxi(0, gold - dropped)
	queue_redraw()
	return dropped

func tick(delta: float) -> bool:
	if not alive:
		return true
	if panic_cd > 0.0:
		panic_cd = maxf(0.0, panic_cd - delta)
	if panic_timer > 0.0:
		panic_timer = maxf(0.0, panic_timer - delta)
	speed = base_speed * (1.5 if panic_timer > 0.0 else 1.0)
	if path_index >= path.size():
		alive = false
		return true
	NavigationScript.step_along_path_into(path, path_index, global_position, speed * delta, true, _nav_step)
	global_position = _nav_step["position"]
	path_index = int(_nav_step["path_index"])
	if global_position.distance_to(goal_pos) <= 24.0 or path_index >= path.size():
		alive = false
		return true
	return false

func _draw() -> void:
	if RunMetrics.data_only:
		return
	# Телега с грузом: спрайт, при его отсутствии — процедурная отрисовка.
	if CARAVAN_TEX != null:
		draw_texture_rect(CARAVAN_TEX, Rect2(-24, -23, 48, 45), false)
		return
	draw_rect(Rect2(-15, -10, 30, 17), Color(0.12, 0.08, 0.04, 0.95))
	draw_rect(Rect2(-13, -8, 26, 13), Color(0.55, 0.38, 0.18, 0.98))
	draw_circle(Vector2(-9, 7), 4.0, Color(0.14, 0.10, 0.06))
	draw_circle(Vector2(9, 7), 4.0, Color(0.14, 0.10, 0.06))
	draw_circle(Vector2(-9, 7), 1.6, Color(0.72, 0.62, 0.42))
	draw_circle(Vector2(9, 7), 1.6, Color(0.72, 0.62, 0.42))
	draw_circle(Vector2(0, -4), 3.4, Color(1.0, 0.84, 0.28))
