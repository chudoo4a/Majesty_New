extends Control
## Тонкая линия похода «Старт — точки — Финиш» с маркером короля.

var progress: float = 0.0
var _dots: int = 7

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_progress(p: float) -> void:
	var np: float = clampf(p, 0.0, 1.0)
	if absf(np - progress) > 0.002:
		progress = np
		queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var cy: float = h * 0.5
	var x0: float = 5.0
	var x1: float = w - 5.0
	if x1 <= x0:
		return
	draw_line(Vector2(x0, cy), Vector2(x1, cy), Color(0.16, 0.11, 0.07, 0.95), 5.0)
	draw_line(Vector2(x0, cy), Vector2(x1, cy), Color(0.45, 0.33, 0.19, 1.0), 2.5)
	var kx: float = lerpf(x0, x1, progress)
	# Пройденная часть — золотая.
	if kx > x0:
		draw_line(Vector2(x0, cy), Vector2(kx, cy), Color(0.86, 0.67, 0.27, 1.0), 3.0)
	# Точки маршрута.
	for i in range(_dots):
		var t: float = float(i) / float(maxi(1, _dots - 1))
		var px: float = lerpf(x0, x1, t)
		var col: Color = Color(0.94, 0.78, 0.36) if t <= progress else Color(0.36, 0.27, 0.17)
		draw_circle(Vector2(px, cy), 2.4, Color(0.10, 0.07, 0.04))
		draw_circle(Vector2(px, cy), 1.6, col)
	# Маркер короля: тёмный ромб с золотой окантовкой.
	var pts := PackedVector2Array([Vector2(kx, cy - 7), Vector2(kx + 6, cy), Vector2(kx, cy + 7), Vector2(kx - 6, cy)])
	draw_colored_polygon(pts, Color(0.96, 0.80, 0.36))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.17, 0.11, 0.06), 1.8)
	draw_circle(Vector2(kx, cy), 2.0, Color(0.48, 0.13, 0.10))
