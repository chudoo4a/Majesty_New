extends RefCounted
## Общая палитра меню, игровой панели и диалогов.

const INK := Color("0b171b")
# Окна/панели интерфейса на 35% прозрачны (alpha 0.65); текст и иконки остаются непрозрачными.
const SURFACE := Color(0.0666667, 0.1372549, 0.1568627, 0.65)
const RAISED := Color("1c3439")
const EDGE := Color("365156")
const TEXT := Color("f1f5ed")
const MUTED := Color("adc5c6")
const GOLD := Color("ffd182")
const MINT := Color("73e2bc")
const CORAL := Color("ff8772")

static func box(fill: Color, edge := Color.TRANSPARENT, radius := 8, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(0 if edge.a == 0 else 1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

static func panel(padding := 0) -> StyleBoxFlat:
	var style := box(SURFACE, EDGE, 12, padding)
	style.shadow_color = Color("00090e55")
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 2)
	return style

static func button(btn: Button, font_size: int, primary := false) -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_stylebox_override("normal", box(GOLD if primary else RAISED, GOLD if primary else EDGE))
	btn.add_theme_stylebox_override("hover", box(Color("ffe4ac") if primary else Color("24474a"), GOLD if primary else MINT))
	btn.add_theme_stylebox_override("pressed", box(Color("efb455") if primary else Color("123535"), GOLD))
	btn.add_theme_stylebox_override("disabled", box(INK, EDGE))
	var focus := box(Color.TRANSPARENT, MINT)
	focus.set_border_width_all(2)
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", INK if primary else TEXT)
	btn.add_theme_color_override("font_hover_color", INK if primary else MINT)
	btn.add_theme_color_override("font_pressed_color", INK if primary else GOLD)
	btn.add_theme_color_override("font_focus_color", INK if primary else TEXT)
	btn.add_theme_color_override("font_disabled_color", MUTED)
