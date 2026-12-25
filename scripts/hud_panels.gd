extends Control
## Независимые боковые панели. Их содержимое создаётся один раз вместе с HUD.

signal layout_changed

const UI_SCALE := 0.8
const VIEW := Vector2(1280, 720)
const TOP_BAR_H := 78.0 * UI_SCALE
const BOTTOM_BAR_H := 94.0 * UI_SCALE
const FIELD := Rect2(0, TOP_BAR_H, VIEW.x, VIEW.y - TOP_BAR_H - BOTTOM_BAR_H)
const TAB_WIDTH := 36.0 * UI_SCALE
const UI = preload("res://scripts/ui_style.gd")
var bodies := {}
var tabs := {}
var folded: Array[String] = []
var overview := false

func _init() -> void:
	name = "SidePanels"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280, 720)

## Визуальный прямоугольник панели/вкладки в координатах HUD (родитель — этот Control без масштаба).
func _visual_rect(control: Control) -> Rect2:
	return Rect2(control.position, control.size * control.scale)

func register(id: String, title: String, body: Control) -> void:
	bodies[id] = body
	var body_rect := _visual_rect(body)
	var left := body_rect.position.x < FIELD.get_center().x
	var header := Button.new()
	header.name = "Collapse"
	header.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	header.add_theme_stylebox_override("pressed", UI.box(UI.INK))
	header.focus_mode = Control.FOCUS_NONE
	header.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	header.tooltip_text = "Свернуть · " + title
	header.text = "‹" if left else "›"
	header.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.position = Vector2(6, 3)
	header.size = Vector2(body.size.x - 18, 25)
	header.add_theme_font_size_override("font_size", 20)
	header.add_theme_color_override("font_color", UI.MINT)
	header.add_theme_stylebox_override("hover", UI.box(UI.RAISED))
	header.pressed.connect(toggle.bind(id))
	body.add_child(header)

	var tab := Button.new()
	tab.name = id
	tab.position = Vector2(3.0 if left else FIELD.end.x - TAB_WIDTH - 3.0, body_rect.position.y)
	tab.size = Vector2(TAB_WIDTH, minf(body_rect.size.y, 156.0 * UI_SCALE))
	tab.focus_mode = Control.FOCUS_NONE
	tab.tooltip_text = "Развернуть · " + title
	tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tab.add_theme_stylebox_override("normal", UI.panel())
	tab.add_theme_stylebox_override("hover", UI.box(UI.RAISED, UI.MINT))
	tab.add_theme_stylebox_override("pressed", UI.box(UI.INK, UI.GOLD))
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", maxi(9, roundi(14.0 * UI_SCALE)))
	label.add_theme_color_override("font_color", UI.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(tab.size.y, tab.size.x)
	label.position = Vector2(0, tab.size.y) if left else Vector2(tab.size.x, 0)
	label.rotation = -PI / 2 if left else PI / 2
	tab.add_child(label)
	tab.pressed.connect(toggle.bind(id))
	tab.hide()
	add_child(tab)
	tabs[id] = tab

func toggle(id: String) -> void:
	if overview:
		# Открывая одну вкладку из обзора, оставляем остальные свёрнутыми.
		folded.assign(bodies.keys())
		overview = false
	if id in folded:
		folded.erase(id)
	else:
		folded.append(id)
	_apply()

func toggle_all() -> void:
	if folded.size() == bodies.size():
		folded.clear()
	else:
		overview = not overview
	_apply()

func restore(ids: Array[String], compact: bool) -> void:
	folded = ids.duplicate()
	overview = compact
	_apply()

func _apply() -> void:
	for id in bodies:
		var closed: bool = overview or id in folded
		bodies[id].visible = not closed
		tabs[id].visible = closed
	layout_changed.emit()

# Прямоугольник охватывает все открытые части карты. При центрировании
# учитываем также панели, перекрывающие строку с королём.
func map_area(focus_y := -1.0) -> Rect2:
	# Как и раньше, свёрнутая панель (вкладка) расширяет доступную область карты до края вкладки;
	# открытые панели по-прежнему перехватывают ввод в accepts_point().
	var left := FIELD.get_center().x
	var right := left
	for id in bodies:
		var panel: Control = bodies[id] if bodies[id].visible else tabs[id]
		var rect := _visual_rect(panel)
		if rect.position.x < FIELD.get_center().x:
			left = minf(left, rect.end.x)
		else:
			right = maxf(right, rect.position.x)
	if focus_y >= 0:
		for body: Control in bodies.values():
			var rect := _visual_rect(body)
			if not body.visible or focus_y < rect.position.y - 32 or focus_y > rect.end.y + 32:
				continue
			if rect.position.x < FIELD.get_center().x:
				left = maxf(left, rect.end.x)
			else:
				right = minf(right, rect.position.x)
	return Rect2(left, FIELD.position.y, right - left, FIELD.size.y)

func accepts_point(point: Vector2) -> bool:
	if not FIELD.has_point(point):
		return false
	for id in bodies:
		var panel: Control = bodies[id] if bodies[id].visible else tabs[id]
		if _visual_rect(panel).has_point(point):
			return false
	return true
