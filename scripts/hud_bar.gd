extends Control
## Тонкая шкала без минимальной высоты текстового ProgressBar.

const UI = preload("res://scripts/ui_style.gd")
var _track := UI.box(UI.EDGE, Color.TRANSPARENT, 4)
var _fill: StyleBoxFlat
var _ratio := 0.0

func setup(color: Color) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill = UI.box(color, Color.TRANSPARENT, 4)

func set_values(current: float, maximum: float) -> void:
	var ratio := clampf(current / maxf(maximum, 0.001), 0.0, 1.0)
	if not is_equal_approx(_ratio, ratio):
		_ratio = ratio
		queue_redraw()

func _draw() -> void:
	draw_style_box(_track, Rect2(Vector2.ZERO, size))
	if _ratio > 0:
		draw_style_box(_fill, Rect2(0, 0, size.x * _ratio, size.y))
