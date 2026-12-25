extends Control
## Полоса прогресса в стиле HUD-концепта B: фоновая рамка, градиентная заливка и подпись.
## Preload-only модуль (без class_name), чтобы не менять глобальный кэш классов.

const BG_TEX := preload("res://assets/ui/skin/bar_bg.png")

var value: float = 0.0
var max_value: float = 100.0
var label_text: String = ""
var fill_tex: Texture2D = null
var fill_color: Color = Color(0.5, 0.75, 0.4)
var show_text: bool = true
var font_size: int = 10
var text_color: Color = Color(0.96, 0.92, 0.82)
var text_outline_color: Color = Color(0.08, 0.06, 0.04)
var _bg_style: StyleBoxTexture = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_style()

func _build_style() -> void:
	if _bg_style != null:
		return
	_bg_style = StyleBoxTexture.new()
	_bg_style.texture = BG_TEX
	_bg_style.texture_margin_left = 4.0
	_bg_style.texture_margin_right = 4.0
	_bg_style.texture_margin_top = 4.0
	_bg_style.texture_margin_bottom = 4.0
	_bg_style.content_margin_left = 0.0
	_bg_style.content_margin_right = 0.0
	_bg_style.content_margin_top = 0.0
	_bg_style.content_margin_bottom = 0.0

func setup(fill: Texture2D, text_visible: bool = true, size_font: int = 10) -> void:
	fill_tex = fill
	show_text = text_visible
	font_size = size_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func set_values(v: float, maxv: float, text: String = "") -> void:
	var changed: bool = absf(v - value) > 0.001 or absf(maxv - max_value) > 0.001 or text != label_text
	value = v
	max_value = maxv
	label_text = text
	if changed:
		queue_redraw()

func _draw() -> void:
	if _bg_style == null:
		_build_style()
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(_bg_style, r)
	var inner := Rect2(2.0, 2.0, maxf(0.0, size.x - 4.0), maxf(0.0, size.y - 4.0))
	var ratio: float = clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	var fw: float = inner.size.x * ratio
	if fw > 0.5 and inner.size.y > 0.0:
		if fill_tex != null:
			draw_texture_rect(fill_tex, Rect2(inner.position, Vector2(fw, inner.size.y)), false)
		else:
			draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), fill_color)
		# Тонкий блик сверху заливки.
		draw_rect(Rect2(inner.position, Vector2(fw, minf(1.0, inner.size.y))), Color(1, 1, 1, 0.18))
	if show_text and label_text != "":
		var font: Font = ThemeDB.fallback_font
		var ts: Vector2 = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var asc: float = font.get_ascent(font_size)
		var desc: float = font.get_descent(font_size)
		var pos := Vector2((size.x - ts.x) * 0.5, size.y * 0.5 + (asc - desc) * 0.5)
		draw_string_outline(font, pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, text_outline_color)
		draw_string(font, pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
