extends Control
## Независимые боковые панели. Их содержимое создаётся один раз вместе с HUD.
## Панели привязаны к фактическому размеру видимой области (view_size),
## а не к жёстким 1280×720.

signal layout_changed

const UI_SCALE := 0.8
const BASE_VIEW := Vector2(1280, 720)
const TOP_BAR_H := 78.0 * UI_SCALE
const BOTTOM_BAR_H := 94.0 * UI_SCALE
const TAB_WIDTH := 36.0 * UI_SCALE
const UI = preload("res://scripts/ui_style.gd")
var view_size := BASE_VIEW
var bodies := {}
var tabs := {}
var left_sides := {}
var folded: Array[String] = []
var overview := false

func _init() -> void:
	name = "SidePanels"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = BASE_VIEW

func set_view_size(new_size: Vector2) -> void:
	view_size = Vector2(maxf(1.0, new_size.x), maxf(1.0, new_size.y))
	size = view_size
	refresh_tabs()

func field_rect() -> Rect2:
	return Rect2(0.0, TOP_BAR_H, view_size.x, maxf(0.0, view_size.y - TOP_BAR_H - BOTTOM_BAR_H))

## Визуальный прямоугольник панели/вкладки в координатах HUD (родитель — этот Control без масштаба).
func _visual_rect(control: Control) -> Rect2:
	return Rect2(control.position, control.size * control.scale)

func _update_tab(id: String) -> void:
	if not bodies.has(id) or not tabs.has(id):
		return
	var body: Control = bodies[id]
	var tab: Button = tabs[id]
	var left: bool = bool(left_sides.get(id, true))
	var rect := _visual_rect(body)
	var tw: float = TAB_WIDTH
	tab.size = Vector2(tw, clampf(rect.size.y, 28.0, 156.0 * UI_SCALE))
	tab.position = Vector2(3.0 if left else view_size.x - tw - 3.0, maxf(TOP_BAR_H, rect.position.y))
	if tab.get_child_count() > 0:
		var label := tab.get_child(0) as Label
		if label != null:
			label.size = Vector2(tab.size.y, tab.size.x)
			label.position = Vector2(0, tab.size.y) if left else Vector2(tab.size.x, 0)
			label.rotation = -PI / 2 if left else PI / 2

func refresh_tabs() -> void:
	for id in bodies:
		_update_tab(id)

func register(id: String, title: String, body: Control) -> void:
	bodies[id] = body
	var body_rect := _visual_rect(body)
	var left := body_rect.position.x < view_size.x * 0.5
	left_sides[id] = left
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
	tab.add_child(label)
	tab.pressed.connect(toggle.bind(id))
	tab.hide()
	add_child(tab)
	tabs[id] = tab
	_update_tab(id)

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
	refresh_tabs()
	layout_changed.emit()

# Прямоугольник охватывает все открытые части карты. При центрировании
# учитываем также панели, перекрывающие строку с королём.
func map_area(focus_y := -1.0) -> Rect2:
	var field := field_rect()
	var center_x: float = field.get_center().x
	# Как и раньше, свёрнутая панель (вкладка) расширяет доступную область карты до края вкладки;
	# открытые панели по-прежнему перехватывают ввод в accepts_point().
	var left := center_x
	var right := center_x
	for id in bodies:
		var panel: Control = bodies[id] if bodies[id].visible else tabs[id]
		var rect := _visual_rect(panel)
		if rect.position.x < center_x:
			left = minf(left, rect.end.x)
		else:
			right = maxf(right, rect.position.x)
	if focus_y >= 0:
		for body: Control in bodies.values():
			var rect := _visual_rect(body)
			if not body.visible or focus_y < rect.position.y - 32 or focus_y > rect.end.y + 32:
				continue
			if rect.position.x < center_x:
				left = maxf(left, rect.end.x)
			else:
				right = minf(right, rect.position.x)
	return Rect2(left, field.position.y, maxf(1.0, right - left), field.size.y)

func accepts_point(point: Vector2) -> bool:
	if not field_rect().has_point(point):
		return false
	for id in bodies:
		var panel: Control = bodies[id] if bodies[id].visible else tabs[id]
		if _visual_rect(panel).has_point(point):
			return false
	return true
