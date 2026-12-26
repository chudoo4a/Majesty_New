extends RefCounted
## «Малахитовая корона». Поля текстур сохраняют узор на углах при растяжении.

const INK := Color("02130d")
const SURFACE := Color(0.01, 0.08, 0.05, 0.65)
const RAISED := Color("063c28")
const EDGE := Color("a87825")
const TEXT := Color("fff7dd")
const MUTED := Color("d2d6bc")
const GOLD := Color("ffdb74")
const MINT := Color("75f5aa")
const CORAL := Color("ff8752")

const FRAME := preload("res://assets/ui/royal/panel.png")
const SIDEBAR := preload("res://assets/ui/royal/sidebar.png")
const BANNER := preload("res://assets/ui/royal/banner.png")
const BUTTON := preload("res://assets/ui/royal/button.png")
const PRIMARY := preload("res://assets/ui/royal/primary.png")
const LEAF := preload("res://assets/ui/royal/leaf.svg")
const CREST := preload("res://assets/ui/royal/crest.svg")
const MEDALLION := preload("res://assets/ui/royal/medallion.svg")

static var _serif: SystemFont

static func heading(label: Label) -> void:
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "DejaVu Serif", "Liberation Serif"])
		_serif.font_weight = 700
	label.add_theme_font_override("font", _serif)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_shadow_color", Color("1e0c00"))
	label.add_theme_constant_override("shadow_offset_y", 1)

static func box(fill: Color, edge := Color.TRANSPARENT, radius := 8, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(0 if edge.a == 0 else 1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

static func skin(texture: Texture2D, margin: int, tint := Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(margin)
	style.set_content_margin_all(0)
	style.modulate_color = tint
	return style

static func panel(padding := 0) -> StyleBoxTexture:
	var style := skin(FRAME, 18, Color(Color.WHITE, SURFACE.a))
	style.set_content_margin_all(padding)
	return style

static func ornament(parent: Control, texture: Texture2D, center: Vector2, width: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = texture.get_size() * (width / texture.get_width())
	art.position = (center - art.size / 2).round()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

static func corners(parent: Control, width: float) -> void:
	for right in [false, true]:
		for bottom in [false, true]:
			var leaf := ornament(parent, LEAF, Vector2.ZERO, width)
			leaf.flip_h = right
			leaf.flip_v = bottom
			leaf.set_anchors_and_offsets_preset(
				(Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT) if bottom
				else (Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT),
				Control.PRESET_MODE_KEEP_SIZE
			)

static func button(btn: Button, font_size: int, primary := false) -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_size)
	var texture := PRIMARY if primary else BUTTON
	btn.add_theme_stylebox_override("normal", skin(texture, 13))
	btn.add_theme_stylebox_override("hover", skin(texture, 13, Color(1.22, 1.35, 1.18)))
	btn.add_theme_stylebox_override("pressed", skin(texture, 13, Color(0.87, 0.83, 0.75)))
	btn.add_theme_stylebox_override("disabled", skin(BUTTON, 13, Color("786f67")))
	var focus := box(Color.TRANSPARENT, GOLD, 12)
	focus.set_border_width_all(2)
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", INK if primary else TEXT)
	btn.add_theme_color_override("font_hover_color", INK if primary else GOLD)
	btn.add_theme_color_override("font_pressed_color", INK if primary else GOLD)
	btn.add_theme_color_override("font_focus_color", INK if primary else TEXT)
	btn.add_theme_color_override("font_disabled_color", MUTED)
