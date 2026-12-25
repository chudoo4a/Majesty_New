extends Control
## Независимые боковые панели. Их содержимое создаётся один раз вместе с HUD.

signal layout_changed

const FIELD := Rect2(0, 78, 1280, 548)
const TAB_WIDTH := 36
const GOLD := Color("ffdb87")
var bodies := {}
var tabs := {}
var folded: Array[String] = []
var overview := false

func _init() -> void:
	name = "SidePanels"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280, 720)

func register(id: String, title: String, body: Control) -> void:
	bodies[id] = body
	var left := body.position.x < FIELD.get_center().x
	var header := Button.new()
	header.name = "Collapse"
	header.flat = true
	header.focus_mode = Control.FOCUS_NONE
	header.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	header.tooltip_text = "Свернуть · " + title
	header.text = "‹" if left else "›"
	header.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.position = Vector2(10, 2)
	header.size = Vector2(body.size.x - 24, 25)
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", GOLD)
	header.add_theme_stylebox_override("hover", _style(Color("edc26b25"), Color.TRANSPARENT))
	header.pressed.connect(toggle.bind(id))
	body.add_child(header)

	var tab := Button.new()
	tab.name = id
	tab.position = Vector2(3 if left else FIELD.end.x - TAB_WIDTH - 3, body.position.y)
	tab.size = Vector2(TAB_WIDTH, minf(body.size.y, 156))
	tab.focus_mode = Control.FOCUS_NONE
	tab.tooltip_text = "Развернуть · " + title
	tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tab.add_theme_stylebox_override("normal", _style(Color("302419"), Color("a58040")))
	tab.add_theme_stylebox_override("hover", _style(Color("513821"), GOLD))
	tab.add_theme_stylebox_override("pressed", _style(Color("201810"), GOLD))
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", GOLD)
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

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	return style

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
	var left := FIELD.get_center().x
	var right := left
	for id in bodies:
		var panel: Control = bodies[id] if bodies[id].visible else tabs[id]
		var rect := panel.get_rect()
		if rect.position.x < FIELD.get_center().x:
			left = minf(left, rect.end.x)
		else:
			right = maxf(right, rect.position.x)
	if focus_y >= 0:
		for body: Control in bodies.values():
			var rect := body.get_rect()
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
		if panel.get_rect().has_point(point):
			return false
	return true
