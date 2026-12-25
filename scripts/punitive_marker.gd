extends Node2D
## Мировой маркер подхода карательного отряда (P1): пульсирующий маяк у края
## карты и стрелка внутрь, чтобы игрок видел, откуда придут каратели.

class_name PunitiveMarker

var edge: String = ""
var total_time: float = 75.0
var time_left: float = 75.0
var _t: float = 0.0

func setup(entry_pos: Vector2, entry_edge: String, warning_time: float) -> void:
	global_position = entry_pos
	edge = entry_edge
	total_time = maxf(1.0, warning_time)
	time_left = total_time
	queue_redraw()

func update_timer(delta: float, remaining: float) -> void:
	time_left = remaining
	_t += delta
	queue_redraw()

func _inward_dir() -> Vector2:
	match edge:
		"W": return Vector2(1, 0)
		"E": return Vector2(-1, 0)
		"N": return Vector2(0, 1)
		"S": return Vector2(0, -1)
	return Vector2(1, 0)

func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_t * 5.0)
	var col := Color(0.95, 0.22, 0.16, 0.55 + 0.35 * pulse)
	var inner := Color(1.0, 0.82, 0.35, 0.85)
	for r: float in [18.0, 34.0, 52.0]:
		var rr: float = r + pulse * 6.0
		draw_arc(Vector2.ZERO, rr, 0.0, TAU, 36, Color(col.r, col.g, col.b, col.a * (1.0 - r / 78.0)), 3.0)
	draw_circle(Vector2.ZERO, 7.0 + pulse * 2.0, inner)
	var d: Vector2 = _inward_dir()
	var side := Vector2(-d.y, d.x)
	var base: Vector2 = -d * 22.0
	draw_colored_polygon(PackedVector2Array([base + d * 26.0, base + side * 12.0, base - side * 12.0]), col)
	# Красная рамка края в месте входа.
	var perp: Vector2 = side * 60.0
	var line_a: Vector2 = -d * 10.0 - perp
	var line_b: Vector2 = -d * 10.0 + perp
	draw_line(line_a, line_b, col, 4.0)
