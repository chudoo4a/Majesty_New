extends Control
## Уголок-захват для изменения размера окна HUD мышью.
## Живёт в отдельном слое поверх панелей, поэтому не масштабируется вместе с ними
## и работает одинаково для боковых панелей и модальных окон.

const UI = preload("res://scripts/ui_style.gd")
const GRIP_SIZE := 13.0
const CORNER_TL := 0
const CORNER_TR := 1
const CORNER_BL := 2
const CORNER_BR := 3

var target: Control = null
var target_id: String = ""
var corner: int = CORNER_BR
var min_size := Vector2(160, 80)
var bounds_size := Vector2(1280, 720)
var on_resize: Callable = Callable()
var dragging: bool = false
var _start_mouse := Vector2.ZERO
var _start_rect := Rect2()
var _hovered := false
var _moved := false

func configure(id_ref: String, target_ref: Control, corner_ref: int, min_ref: Vector2, bounds_ref: Vector2, callback: Callable) -> void:
	target_id = id_ref
	target = target_ref
	corner = corner_ref
	min_size = min_ref
	bounds_size = bounds_ref
	on_resize = callback
	size = Vector2(GRIP_SIZE, GRIP_SIZE)
	_apply_cursor()

func _apply_cursor() -> void:
	var diagonal_a: bool = corner == CORNER_TL or corner == CORNER_BR
	mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE if diagonal_a else Control.CURSOR_BDIAGSIZE

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_cursor()
	size = Vector2(GRIP_SIZE, GRIP_SIZE)
	mouse_entered.connect(func() -> void:
		_hovered = true
		queue_redraw()
	)
	mouse_exited.connect(func() -> void:
		_hovered = false
		queue_redraw()
	)
	set_process_input(true)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var active: bool = dragging or _hovered
	var fill := Color(UI.INK, 0.72 if active else 0.44)
	var col: Color = UI.GOLD if active else Color(UI.MINT, 0.9)
	var x0: float = 0.0 if corner in [CORNER_TL, CORNER_BL] else w - GRIP_SIZE
	var y0: float = 0.0 if corner in [CORNER_TL, CORNER_TR] else h - GRIP_SIZE
	draw_rect(Rect2(x0, y0, GRIP_SIZE, GRIP_SIZE), fill)
	for i in range(3):
		var off := 3.0 + float(i) * 3.2
		if corner == CORNER_BR:
			draw_line(Vector2(w - off, h - 2.0), Vector2(w - 2.0, h - off), col, 1.5)
		elif corner == CORNER_BL:
			draw_line(Vector2(off, h - 2.0), Vector2(2.0, h - off), col, 1.5)
		elif corner == CORNER_TR:
			draw_line(Vector2(w - off, 2.0), Vector2(w - 2.0, off), col, 1.5)
		else:
			draw_line(Vector2(off, 2.0), Vector2(2.0, off), col, 1.5)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				begin_drag_at(mb.global_position)
				accept_event()
			elif dragging:
				end_drag()
				accept_event()

func _input(event: InputEvent) -> void:
	if not dragging:
		return
	if event is InputEventMouseMotion:
		drag_to((event as InputEventMouseMotion).position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			end_drag()
			get_viewport().set_input_as_handled()

func begin_drag_at(mouse_pos: Vector2) -> void:
	if target == null or not is_instance_valid(target):
		return
	dragging = true
	_moved = false
	_start_mouse = mouse_pos
	_start_rect = Rect2(target.position, target.size * target.scale)
	queue_redraw()

func drag_to(mouse_pos: Vector2) -> void:
	if not dragging or target == null or not is_instance_valid(target):
		return
	var delta: Vector2 = mouse_pos - _start_mouse
	if delta.length_squared() < 0.0001 and not _moved:
		return
	_moved = true
	var left: float = _start_rect.position.x
	var top: float = _start_rect.position.y
	var right: float = _start_rect.end.x
	var bottom: float = _start_rect.end.y
	if corner in [CORNER_TL, CORNER_BL]:
		left = clampf(left + delta.x, 0.0, maxf(0.0, right - min_size.x))
	else:
		right = clampf(right + delta.x, left + min_size.x, maxf(left + min_size.x, bounds_size.x))
	if corner in [CORNER_TL, CORNER_TR]:
		top = clampf(top + delta.y, 0.0, maxf(0.0, bottom - min_size.y))
	else:
		bottom = clampf(bottom + delta.y, top + min_size.y, maxf(top + min_size.y, bounds_size.y))
	var rect := Rect2(left, top, right - left, bottom - top)
	target.position = rect.position
	target.size = rect.size / target.scale
	if on_resize.is_valid():
		on_resize.call(target_id)

func end_drag() -> void:
	if not dragging:
		return
	dragging = false
	_moved = false
	queue_redraw()
