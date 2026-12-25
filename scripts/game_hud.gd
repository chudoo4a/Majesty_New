extends CanvasLayer
## HUD в стиле концепта ingame_variant_b («Военный планшет»).
## Верхняя панель ресурсов, левая колонка (отряд/цели/поход/карта),
## правый инспектор и лента событий, нижняя панель действий.
## Публичные поля и методы сохранены для main.gd и тестов.

const Stimulus = preload("res://scripts/stimulus.gd")
const Goblin = preload("res://scripts/goblin.gd")
const CampaignScript = preload("res://scripts/campaign.gd")
const MeatDropsScript = preload("res://scripts/meat_drops.gd")
const HudBarScript = preload("res://scripts/hud_bar.gd")
const HudRouteScript = preload("res://scripts/hud_route.gd")
const HudMinimapScript = preload("res://scripts/hud_minimap.gd")

const Panels = preload("res://scripts/hud_panels.gd")
var panels := Panels.new()
const SKIN := "res://assets/ui/skin/"
const ICONS := "res://assets/ui/icons/"
const ANIM := "res://assets/ui/anim/"
const ANIM_CELL_PX := 64
const ACTION_ICON_PX := 40.0

const COL_GOLD := Color(0.90, 0.78, 0.47)
const COL_GOLD_BRIGHT := Color(0.98, 0.88, 0.58)
const COL_CREAM := Color(0.95, 0.91, 0.82)
const COL_MUTED := Color(0.78, 0.73, 0.62)
const COL_RED := Color(0.82, 0.31, 0.22)
const COL_ORANGE := Color(0.95, 0.67, 0.28)
const COL_INK := Color(0.09, 0.06, 0.04)
const COL_INK_SOFT := Color(0.12, 0.09, 0.06)
const COL_PAPER_TEXT := Color(0.22, 0.15, 0.08)

const UNIT_NAMES: Array[String] = ["Пеон", "Носильщик", "Воин", "Собиратель", "Лучник", "Барабанщик"]
const UNIT_ICON_FILES: Array[String] = ["unit_peon", "unit_carrier", "unit_warrior", "unit_gatherer", "unit_archer", "unit_drummer"]
const UNIT_PREVIEW_PATHS: Array[String] = [
	"res://assets/sprites/goblin_peon_ai/frames/idle_0.png",
	"res://assets/sprites/goblin_peon_ai/frames/idle_0.png",
	"res://assets/sprites/goblin_warrior_ai/frames/idle_0.png",
	"res://assets/sprites/goblin_gatherer_ai/frames/idle_0.png",
	"res://assets/sprites/goblin_archer_ai/frames/idle_0.png",
	"res://assets/sprites/goblin_drummer_ai/frames/idle_0.png",
]

# Public (используются main.gd и тестами).
var main = null
var info_label: Label = null
var goblin_info_label: Label = null
var status_label: Label = null
var lair_mode_label: Label = null
var revive_panel: PanelContainer = null
var revive_info := Label.new()
var revive_empty := Label.new()
var revive_list: VBoxContainer = null
var upgrades_panel: PanelContainer = null
var upgrades_list: VBoxContainer = null

var _status_panel: PanelContainer = null
var _tex_cache: Dictionary = {}
var _unit_icons: Dictionary = {}

# Верхняя панель.
var _gold_label: Label = null
var _carriers_label: Label = null
var _king_hp_label: Label = null
var _avg_mot_label: Label = null
var _pressure_label: Label = null
var _carriers_bar = null
var _king_hp_bar = null
var _avg_mot_bar = null
var _anger_bar = null
var _anger_badge: Label = null

# Отряд.
var _squad_summary_1: Label = null
var _squad_summary_2: Label = null
var _squad_summary_3: Label = null
var _squad_count_labels: Array = []
var _squad_icon_nodes: Array = []

# Цели.
var _goal_village_title: Label = null
var _goal_village_sub: Label = null
var _goal_lair_title: Label = null
var _goal_lair_sub: Label = null
var _goal_punitive_title: Label = null
var _goal_punitive_sub: Label = null

# Поход и карта.
var _campaign_route = null
var _campaign_dist: Label = null
var _minimap = null

# Инспектор.
var _insp_portrait: TextureRect = null
var _insp_name: Label = null
var _insp_sub: Label = null
var _insp_hp_value: Label = null
var _insp_hp_bar = null
var _insp_mot_value: Label = null
var _insp_mot_bar = null

# События.
var _event_labels: Array = []
var _event_history: Array[String] = []
var _upgrade_rows := {}
var _upgrade_gold := -1
var _debug_controls: Control

# Панель действий.
var _action_icon_atlases: Dictionary = {}
var _action_anim_fps: Dictionary = {}
var _action_anim_frames: Dictionary = {}
var _last_anim_frame: Dictionary = {}
var _action_cd_labels: Dictionary = {}
var _action_buttons: Dictionary = {}
var _anim_time: float = 0.0
var _last_map_mouse: Vector2 = Vector2.ZERO

## Процедурный значок-фолбэк для кнопки действия, если нет ни полосы анимации,
## ни статичной иконки (чтобы кнопка никогда не оставалась «пустой»).
class ActionGlyph extends Control:
	var kind: String = "flag"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var s: float = maxf(1.0, minf(size.x, size.y))
		var c: Vector2 = size * 0.5
		# Тёмная подложка с золотой окантовкой — читаемость на кнопке.
		draw_circle(c, s * 0.44, Color(0.10, 0.07, 0.04, 0.85))
		draw_arc(c, s * 0.44, 0.0, TAU, 28, Color(0.72, 0.55, 0.25, 0.9), 1.6)
		match kind:
			"food":
				draw_line(c + Vector2(-s * 0.24, s * 0.22), c + Vector2(s * 0.18, -s * 0.18), Color(0.93, 0.88, 0.76), s * 0.08)
				draw_circle(c + Vector2(-s * 0.26, s * 0.24), s * 0.06, Color(0.93, 0.88, 0.76))
				draw_circle(c + Vector2(-s * 0.06, -s * 0.06), s * 0.22, Color(0.72, 0.36, 0.25))
				draw_arc(c + Vector2(-s * 0.06, -s * 0.06), s * 0.22, 0.0, TAU, 24, Color(0.45, 0.20, 0.14), 1.6)
			"drum":
				draw_circle(c, s * 0.22, Color(0.62, 0.40, 0.24))
				draw_arc(c, s * 0.22, 0.0, TAU, 24, Color(0.35, 0.20, 0.10), 2.0)
				draw_line(c + Vector2(-s * 0.14, -s * 0.14), c + Vector2(s * 0.14, s * 0.14), Color(0.90, 0.82, 0.62), 2.0)
				draw_line(c + Vector2(s * 0.14, -s * 0.14), c + Vector2(-s * 0.14, s * 0.14), Color(0.90, 0.82, 0.62), 2.0)
			"gold":
				draw_circle(c, s * 0.24, Color(0.95, 0.78, 0.25))
				draw_arc(c, s * 0.24, 0.0, TAU, 24, Color(0.62, 0.42, 0.08), 2.0)
				draw_circle(c, s * 0.13, Color(0.99, 0.88, 0.45))
			"bounty":
				var pts := PackedVector2Array()
				for i in range(10):
					var r: float = s * (0.27 if i % 2 == 0 else 0.12)
					var a: float = -PI * 0.5 + float(i) * PI / 5.0
					pts.append(c + Vector2(cos(a), sin(a)) * r)
				draw_colored_polygon(pts, Color(0.97, 0.80, 0.28))
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], pts[7], pts[8], pts[9], pts[0]]), Color(0.55, 0.36, 0.08), 1.5)
			"explore":
				draw_line(c + Vector2(-s * 0.12, s * 0.32), c + Vector2(-s * 0.12, -s * 0.32), Color(0.80, 0.74, 0.58), 2.5)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.12, -s * 0.32), c + Vector2(s * 0.30, -s * 0.20), c + Vector2(-s * 0.12, -s * 0.06)]), Color(0.32, 0.66, 1.0))
				draw_circle(c + Vector2(-s * 0.12, s * 0.32), s * 0.06, Color(0.56, 0.46, 0.34))
			"raid":
				draw_rect(Rect2(c + Vector2(-s * 0.20, -s * 0.04), Vector2(s * 0.40, s * 0.30)), Color(0.84, 0.72, 0.52))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.30, -s * 0.04), c + Vector2(0.0, -s * 0.30), c + Vector2(s * 0.30, -s * 0.04)]), Color(0.82, 0.28, 0.20))
				draw_rect(Rect2(c + Vector2(-s * 0.06, s * 0.08), Vector2(s * 0.12, s * 0.18)), Color(0.24, 0.14, 0.08))
				draw_line(c + Vector2(-s * 0.28, s * 0.30), c + Vector2(s * 0.28, s * 0.30), Color(0.95, 0.78, 0.32), 2.0)
			_:  # "flag" — флаг сбора
				draw_line(c + Vector2(-s * 0.10, s * 0.32), c + Vector2(-s * 0.10, -s * 0.32), Color(0.82, 0.70, 0.48), 2.5)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.10, -s * 0.32), c + Vector2(s * 0.32, -s * 0.20), c + Vector2(-s * 0.10, -s * 0.06)]), Color(0.30, 0.82, 0.36))
				draw_circle(c + Vector2(-s * 0.10, s * 0.32), s * 0.06, Color(0.56, 0.46, 0.34))

func setup(main_ref) -> void:
	main = main_ref
	name = "HUD"
	_build_frame()
	_build_hidden_info()
	_build_top_bar()
	add_child(panels)
	panels.layout_changed.connect(_layout_changed)
	_build_squad_panel()
	_build_goals_panel()
	_build_campaign_panel()
	_build_minimap_panel()
	_build_goblin_panel()
	_build_events_panel()
	reset_events()
	_build_action_bar()
	_build_hint()
	_build_upgrades_panel()
	_build_revive_panel()
	_build_status_panel()

# ---------------------------------------------------------------------------
# Общие помощники
# ---------------------------------------------------------------------------

func _build_frame() -> void:
	# Частично свёрнутая колонка может открывать край мира за границей карты.
	var backdrop := CanvasLayer.new()
	backdrop.layer = -1
	add_child(backdrop)
	var background := ColorRect.new()
	background.color = Color("191912")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.size = Vector2(1280, 720)
	backdrop.add_child(background)
	for rect in [Rect2(0, 0, 1280, Panels.FIELD.position.y), Rect2(0, Panels.FIELD.end.y, 1280, 720 - Panels.FIELD.end.y)]:
		var strip := ColorRect.new()
		strip.color = background.color
		strip.position = rect.position
		strip.size = rect.size
		strip.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(strip)

func _layout_changed() -> void:
	if main.input_controller != null:
		main.input_controller.layout_changed()
	if not panels.bodies.map.visible and main.poi_spawn_mode != "":
		main._set_poi_spawn_mode("")
	_refresh_event_labels()
	refresh_hud()
	update_goblin_info()

func _side_panel(id: String, title: String, rect: Rect2) -> NinePatchRect:
	var bg := _panel_bg(rect.position.x, rect.position.y, rect.size.x, rect.size.y, panels)
	bg.name = id + "Panel"
	panels.register(id, title, bg)
	_label(bg, title, 16, 5, rect.size.x - 60, 22, 15, COL_GOLD_BRIGHT, 2)
	return bg

func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Variant = load(path)
		if res is Texture2D:
			t = res
	if t == null and path.to_lower().ends_with(".png") and FileAccess.file_exists(path):
		# Фолбэк для запуска без предварительного импорта Godot: читаем PNG напрямую.
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if bytes.size() > 0:
			var img := Image.new()
			if img.load_png_from_buffer(bytes) == OK:
				t = ImageTexture.create_from_image(img)
	_tex_cache[path] = t
	return t

func _panel_bg(x: float, y: float, w: float, h: float, parent: Node = null) -> NinePatchRect:
	var bg := NinePatchRect.new()
	var panel_tex: Texture2D = _tex(SKIN + "panel.png")
	if panel_tex == null:
		# Фолбэк, если текстура скина недоступна: тёмная панель с золотой рамкой.
		var fb := Panel.new()
		var fb_sb := StyleBoxFlat.new()
		fb_sb.bg_color = Color(0.10, 0.075, 0.05, 0.94)
		fb_sb.border_color = Color(0.55, 0.42, 0.20)
		fb_sb.set_border_width_all(2)
		fb_sb.set_corner_radius_all(4)
		fb.add_theme_stylebox_override("panel", fb_sb)
		fb.position = Vector2(x, y)
		fb.size = Vector2(w, h)
		fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if parent != null:
			parent.add_child(fb)
		else:
			add_child(fb)
	bg.texture = panel_tex
	bg.patch_margin_left = 28
	bg.patch_margin_right = 28
	bg.patch_margin_top = 28
	bg.patch_margin_bottom = 28
	bg.position = Vector2(x, y)
	bg.size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	if parent != null:
		parent.add_child(bg)
	else:
		add_child(bg)
	return bg

func _make_panel_style(content_margin: float = 14.0) -> StyleBox:
	var tex: Texture2D = _tex(SKIN + "panel.png")
	if tex == null:
		var fb := StyleBoxFlat.new()
		fb.bg_color = Color(0.10, 0.075, 0.05, 0.96)
		fb.border_color = Color(0.55, 0.42, 0.20)
		fb.set_border_width_all(2)
		fb.set_corner_radius_all(4)
		fb.set_content_margin_all(content_margin)
		return fb
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 28.0
	sb.texture_margin_right = 28.0
	sb.texture_margin_top = 28.0
	sb.texture_margin_bottom = 28.0
	sb.content_margin_left = content_margin
	sb.content_margin_right = content_margin
	sb.content_margin_top = content_margin
	sb.content_margin_bottom = content_margin
	return sb

func _make_button_style(tex_name: String, content_h: float = 6.0) -> StyleBox:
	var tex: Texture2D = _tex(SKIN + tex_name)
	if tex == null:
		var fb := StyleBoxFlat.new()
		fb.bg_color = Color(0.27, 0.19, 0.10) if tex_name != "button_disabled.png" else Color(0.16, 0.13, 0.10)
		fb.border_color = Color(0.62, 0.47, 0.23)
		fb.set_border_width_all(2)
		fb.set_corner_radius_all(4)
		fb.content_margin_left = 10.0
		fb.content_margin_right = 10.0
		fb.content_margin_top = content_h
		fb.content_margin_bottom = content_h
		return fb
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 24.0
	sb.texture_margin_right = 24.0
	sb.texture_margin_top = 24.0
	sb.texture_margin_bottom = 24.0
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = content_h
	sb.content_margin_bottom = content_h
	return sb

func _style_action_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", _make_button_style("button.png", 0.0))
	btn.add_theme_stylebox_override("hover", _make_button_style("button_hover.png", 0.0))
	btn.add_theme_stylebox_override("pressed", _make_button_style("button_pressed.png", 0.0))
	btn.add_theme_stylebox_override("disabled", _make_button_style("button_disabled.png", 0.0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _style_compact_button(btn: Button, font_size: int = 11) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.22, 0.15, 0.09)
	normal.border_color = Color(0.62, 0.47, 0.23)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 6.0
	normal.content_margin_right = 6.0
	normal.content_margin_top = 2.0
	normal.content_margin_bottom = 2.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.31, 0.22, 0.13)
	hover.border_color = Color(0.86, 0.67, 0.29)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.14, 0.09, 0.05)
	pressed.border_color = Color(0.52, 0.39, 0.19)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.16, 0.13, 0.10)
	disabled.border_color = Color(0.35, 0.31, 0.25)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", COL_CREAM)
	btn.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.54, 0.46))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _label(parent: Node, text: String, x: float, y: float, w: float, h: float, font_size: int = 12, color: Color = COL_CREAM, outline: int = 1, align: int = HORIZONTAL_ALIGNMENT_LEFT, valign: int = VERTICAL_ALIGNMENT_CENTER, clip: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", COL_INK)
		l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = align
	l.vertical_alignment = valign
	if clip:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l

func _icon_rect(parent: Node, tex: Texture2D, x: float, y: float, w: float, h: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture = tex
	tr.position = Vector2(x, y)
	tr.size = Vector2(w, h)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr

func _add_round_badge(parent: Node, text: String, x: float, y: float, diameter: float = 22.0) -> Label:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.10, 0.06)
	sb.border_color = Color(0.72, 0.55, 0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(diameter * 0.5))
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(diameter, diameter)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	l.add_theme_stylebox_override("normal", sb)
	parent.add_child(l)
	return l

func _make_bar(parent: Node, fill_file: String, x: float, y: float, w: float, h: float, show_text: bool = true, font_size: int = 9) -> Control:
	var bar = HudBarScript.new()
	bar.position = Vector2(x, y)
	bar.size = Vector2(w, h)
	bar.setup(_tex(SKIN + fill_file), show_text, font_size)
	parent.add_child(bar)
	return bar

# ---------------------------------------------------------------------------
# Верхняя панель ресурсов
# ---------------------------------------------------------------------------

func _build_hidden_info() -> void:
	# Совместимость: старый многострочный info_label больше не показывается,
	# но остаётся доступным как скрытый диагностический Label.
	info_label = Label.new()
	info_label.name = "InfoLabelLegacy"
	info_label.visible = false
	info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(info_label)

func _build_top_bar() -> void:
	var bg := _panel_bg(0, 0, 1280, 78)
	_icon_rect(bg, _tex(SKIN + "portrait_king.png"), 9, 6, 66, 66)
	_label(bg, "КОРОЛЬ ГОБЛИНОВ", 84, 3, 330, 27, 20, COL_GOLD_BRIGHT, 3)

	_icon_rect(bg, _tex(SKIN + "res_coin.png"), 84, 34, 19, 19)
	_gold_label = _label(bg, "Казна: 30", 107, 30, 124, 25, 14, COL_CREAM, 2)

	_icon_rect(bg, _tex(SKIN + "res_carriers.png"), 236, 34, 19, 19)
	_carriers_label = _label(bg, "Носильщики: 3/4", 259, 30, 136, 24, 13, COL_CREAM, 2)
	_carriers_bar = _make_bar(bg, "bar_gold.png", 259, 52, 122, 10, false)

	_icon_rect(bg, _tex(SKIN + "res_king.png"), 405, 34, 19, 19)
	_king_hp_label = _label(bg, "Король: 100/100", 428, 30, 150, 24, 13, COL_CREAM, 2)
	_king_hp_bar = _make_bar(bg, "bar_green.png", 428, 52, 140, 10, false)

	_icon_rect(bg, _tex(SKIN + "res_motivation.png"), 586, 34, 19, 19)
	_avg_mot_label = _label(bg, "Мотивация: 78%", 609, 30, 130, 24, 13, COL_CREAM, 2)
	_avg_mot_bar = _make_bar(bg, "bar_gold.png", 609, 52, 118, 10, false)

	_icon_rect(bg, _tex(SKIN + "res_pressure.png"), 744, 34, 19, 19)
	_pressure_label = _label(bg, "Давление: 0", 767, 30, 150, 24, 13, COL_CREAM, 2)

	_label(bg, "Злость людей", 936, 5, 180, 18, 11, COL_GOLD, 1)
	_anger_bar = _make_bar(bg, "bar_anger.png", 936, 23, 250, 21, false)
	_anger_badge = _label(bg, "Спокойно", 1192, 23, 76, 21, 11, COL_CREAM, 2, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "40", 1031, 46, 24, 14, 9, COL_MUTED, 1, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "70", 1106, 46, 24, 14, 9, COL_MUTED, 1, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "100", 1176, 46, 26, 14, 9, COL_MUTED, 1, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------
# Левая колонка
# ---------------------------------------------------------------------------

func _build_squad_panel() -> void:
	var bg := _side_panel("squad", "Отряд", Rect2(8, 86, 314, 198))
	_squad_summary_1 = _label(bg, "", 16, 29, 284, 18, 12, COL_CREAM, 1)
	_squad_summary_2 = _label(bg, "", 16, 46, 284, 18, 12, COL_CREAM, 1)
	_squad_summary_3 = _label(bg, "", 16, 63, 284, 17, 11, COL_MUTED, 1)

	for i in range(6):
		var tile := Panel.new()
		tile.position = Vector2(16 + i * 46, 84)
		tile.size = Vector2(42, 42)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.19, 0.16)
		sb.border_color = Color(0.55, 0.42, 0.20)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(2)
		tile.add_theme_stylebox_override("panel", sb)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.tooltip_text = UNIT_NAMES[i]
		bg.add_child(tile)
		var icon := _icon_rect(tile, _get_unit_icon(i), 2, 1, 38, 38)
		_squad_icon_nodes.append(icon)
		var cnt := _label(tile, "0", 18, 21, 21, 19, 12, COL_GOLD_BRIGHT, 2, HORIZONTAL_ALIGNMENT_RIGHT)
		_squad_count_labels.append(cnt)

	var btn_revive := Button.new()
	btn_revive.text = "Лазарет (Z)"
	btn_revive.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn_revive.position = Vector2(16, 138)
	btn_revive.size = Vector2(136, 48)
	_style_action_button(btn_revive)
	btn_revive.add_theme_font_size_override("font_size", 10)
	btn_revive.add_theme_color_override("font_color", COL_CREAM)
	btn_revive.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	btn_revive.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn_revive.add_theme_color_override("font_outline_color", COL_INK)
	btn_revive.add_theme_constant_override("outline_size", 2)
	btn_revive.tooltip_text = "Лазарет: оживление павших (Z)"
	btn_revive.pressed.connect(func(): _on_revive_button())
	bg.add_child(btn_revive)
	var camp_tex: Texture2D = _tex(ICONS + "campfire.png")
	if camp_tex != null:
		_icon_rect(btn_revive, camp_tex, 4, 4, 40, 40)

	var btn_up := Button.new()
	btn_up.text = "Улучшения (U)"
	btn_up.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn_up.position = Vector2(160, 138)
	btn_up.size = Vector2(138, 48)
	_style_action_button(btn_up)
	btn_up.add_theme_font_size_override("font_size", 10)
	btn_up.add_theme_color_override("font_color", COL_CREAM)
	btn_up.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	btn_up.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn_up.add_theme_color_override("font_outline_color", COL_INK)
	btn_up.add_theme_constant_override("outline_size", 2)
	btn_up.tooltip_text = "Прокачка короля (U)"
	btn_up.pressed.connect(func(): _on_upgrades_button())
	bg.add_child(btn_up)
	var crown_tex: Texture2D = _tex(ICONS + "crown_emblem.png")
	if crown_tex != null:
		_icon_rect(btn_up, crown_tex, 4, 8, 32, 32)

func _build_goals_panel() -> void:
	var bg := _side_panel("goals", "Окрестности", Rect2(8, 290, 314, 196))
	var rows_y: Array[float] = [34.0, 86.0, 138.0]
	for i in range(3):
		var y: float = rows_y[i]
		_label(bg, "▲", 16, y + 2, 18, 22, 14, COL_RED, 2, HORIZONTAL_ALIGNMENT_CENTER)
		_add_round_badge(bg, str(i + 1), 272, y + 4, 24.0)
		if i == 0:
			_goal_village_title = _label(bg, "Деревня людей", 38, y, 224, 21, 13, COL_CREAM, 2)
			_goal_village_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, COL_MUTED, 1)
		elif i == 1:
			_goal_lair_title = _label(bg, "Логова", 38, y, 224, 21, 13, COL_CREAM, 2)
			_goal_lair_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, COL_MUTED, 1)
		else:
			_goal_punitive_title = _label(bg, "Карательный отряд", 38, y, 224, 21, 13, COL_CREAM, 2)
			_goal_punitive_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, COL_MUTED, 1)

func _build_campaign_panel() -> void:
	var bg := _side_panel("route", "Поход", Rect2(8, 488, 314, 74))
	_label(bg, "Старт", 14, 25, 52, 20, 12, COL_CREAM, 1)
	_label(bg, "Финиш", 242, 25, 58, 20, 12, COL_CREAM, 1, HORIZONTAL_ALIGNMENT_RIGHT)
	_campaign_route = HudRouteScript.new()
	_campaign_route.position = Vector2(66, 29)
	_campaign_route.size = Vector2(174, 17)
	bg.add_child(_campaign_route)
	_campaign_dist = _label(bg, "до финиша: —", 0, 44, 314, 18, 12, COL_MUTED, 1, HORIZONTAL_ALIGNMENT_CENTER)

func _build_minimap_panel() -> void:
	var bg := _side_panel("map", "Карта", Rect2(8, 564, 314, 152))
	if main.mission != null:
		_label(bg, "◎ Цель вылазки", 120, 7, 148, 21, 12, COL_GOLD, 1, HORIZONTAL_ALIGNMENT_RIGHT)
	_minimap = HudMinimapScript.new()
	_minimap.main = main
	_minimap.position = Vector2(14, 30)
	_minimap.size = Vector2(286, 82)
	bg.add_child(_minimap)

	_debug_controls = Control.new()
	_debug_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_debug_controls)
	# Компактные отладочные кнопки спавна логова (сохранены из старого HUD).
	lair_mode_label = _label(_debug_controls, "Логова (кнопка + клик по карте):", 12, 113, 82, 28, 8, COL_MUTED, 1, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_add_lair_button(_debug_controls, "Крысы", "rat_nest", 96, 44)
	_add_lair_button(_debug_controls, "Брут", "brute_den", 143, 38)
	_add_lair_button(_debug_controls, "Лучн.", "bandit_camp", 184, 42)
	_add_lair_button(_debug_controls, "Отм.", "", 229, 42)

func _add_lair_button(parent: Node, text: String, mode: String, x: float, w: float) -> void:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x, 118)
	b.size = Vector2(w, 22)
	_style_compact_button(b, 8)
	b.pressed.connect(func(): _on_lair_button(mode))
	parent.add_child(b)

func _on_lair_button(mode: String) -> void:
	if main != null and main.has_method("_set_poi_spawn_mode"):
		main._set_poi_spawn_mode(mode)

# ---------------------------------------------------------------------------
# Правая колонка
# ---------------------------------------------------------------------------

func _build_goblin_panel() -> void:
	var bg := _side_panel("inspector", "Инспектор", Rect2(970, 86, 302, 466))

	var tile := Panel.new()
	tile.position = Vector2(16, 34)
	tile.size = Vector2(60, 60)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.19, 0.16)
	sb.border_color = Color(0.55, 0.42, 0.20)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	tile.add_theme_stylebox_override("panel", sb)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(tile)
	_insp_portrait = _icon_rect(tile, _get_unit_icon(0), 3, 3, 54, 54)
	_insp_name = _label(bg, "—", 86, 34, 198, 25, 16, COL_GOLD_BRIGHT, 2)
	_insp_sub = _label(bg, "гоблин не выбран", 86, 58, 198, 20, 12, COL_CREAM, 1)

	_label(bg, "▲", 16, 98, 18, 20, 14, COL_ORANGE, 2, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "Здоровье", 38, 97, 150, 21, 13, COL_CREAM, 2)
	_insp_hp_value = _label(bg, "—", 206, 97, 80, 21, 14, COL_GOLD_BRIGHT, 2, HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_hp_bar = _make_bar(bg, "bar_green.png", 38, 120, 248, 15, true, 9)

	_label(bg, "★", 16, 139, 18, 20, 14, COL_GOLD_BRIGHT, 2, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "Мотивация", 38, 138, 150, 21, 13, COL_CREAM, 2)
	_insp_mot_value = _label(bg, "—", 206, 138, 80, 21, 14, COL_GOLD_BRIGHT, 2, HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_mot_bar = _make_bar(bg, "bar_gold.png", 38, 161, 248, 15, true, 9)

	var sep := ColorRect.new()
	sep.color = Color(0.42, 0.33, 0.18, 0.8)
	sep.position = Vector2(16, 183)
	sep.size = Vector2(270, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 188)
	scroll.size = Vector2(274, 268)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bg.add_child(scroll)
	goblin_info_label = Label.new()
	goblin_info_label.text = ""
	goblin_info_label.custom_minimum_size = Vector2(256, 0)
	goblin_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goblin_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goblin_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goblin_info_label.add_theme_font_size_override("font_size", 11)
	goblin_info_label.add_theme_color_override("font_color", COL_CREAM)
	goblin_info_label.add_theme_constant_override("line_spacing", 2)
	scroll.add_child(goblin_info_label)
	goblin_info_label.text = "Выбери гоблина на карте (ЛКМ), чтобы увидеть действие, причину и варианты.\n\nZ — лазарет, U — улучшения короля, L — назначить лидера."

func _build_events_panel() -> void:
	var bg := _side_panel("events", "События", Rect2(970, 560, 302, 156))
	var paper := TextureRect.new()
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.texture = _tex(SKIN + "parchment.png")
	paper.position = Vector2(16, 35)
	paper.size = Vector2(270, 108)
	paper.stretch_mode = TextureRect.STRETCH_TILE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(paper)
	for i in range(3):
		var y: float = 39.0 + float(i) * 33.0
		_label(bg, "●", 26, y, 16, 22, 11, Color(0.65, 0.25, 0.16), 0, HORIZONTAL_ALIGNMENT_CENTER)
		var l := _label(bg, "", 44, y, 232, 32, 11, COL_PAPER_TEXT, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		_event_labels.append(l)

# ---------------------------------------------------------------------------
# Нижняя панель действий и подсказка
# ---------------------------------------------------------------------------

func _action_defs() -> Array:
	return [
		{
			"type": Stimulus.StimulusType.FOOD, "label": "Еда", "hotkey": "H",
			"icon": "action_food", "anim": "action_food_idle", "fps": 6.0,
			"fallback_textures": ["res://assets/textures/items/ration.png"], "glyph": "food",
		},
		{
			"type": Stimulus.StimulusType.DRUM, "label": "Барабан", "hotkey": "B",
			"icon": "action_drum", "anim": "action_drum_idle", "fps": 10.0,
			"fallback_textures": ["res://assets/textures/items/drum.png"], "glyph": "drum",
		},
		# id WHIP (3) сохранён; UI-подпись — «Флаг сбора» (механика флага в main/stimulus).
		{
			"type": Stimulus.StimulusType.WHIP, "label": "Флаг сбора", "hotkey": "V",
			"icon": "action_collect_flag", "anim": "action_collect_flag_idle", "fps": 8.0,
			"fallback_textures": [
				"res://assets/textures/items/explore_flag.png",
				"res://assets/ui/icons/action_whip.png",
			],
			"glyph": "flag",
		},
		{
			"type": Stimulus.StimulusType.GOLD, "label": "Золото\nприманка", "hotkey": "G",
			"icon": "action_gold_lure", "anim": "action_gold_lure_idle", "fps": 6.0,
			"fallback_textures": ["res://assets/textures/items/gold_coin.png"], "glyph": "gold",
		},
		{
			"type": Stimulus.StimulusType.BOUNTY, "label": "Награда", "hotkey": "T",
			"icon": "action_bounty", "anim": "action_bounty_idle", "fps": 6.0,
			"fallback_textures": ["res://assets/textures/items/bounty.png"], "glyph": "bounty",
		},
		{
			"type": Stimulus.StimulusType.EXPLORE, "label": "Разведка", "hotkey": "E",
			"icon": "action_explore", "anim": "action_explore_idle", "fps": 6.0,
			"fallback_textures": ["res://assets/textures/items/explore_flag.png"], "glyph": "explore",
		},
		{
			"type": Stimulus.StimulusType.VILLAGE_RAID, "label": "Разорить\nдеревню", "hotkey": "F",
			"icon": "action_village_raid", "anim": "action_village_raid_idle", "fps": 6.0,
			"fallback_textures": ["res://assets/textures/items/village_raid.png"], "glyph": "raid",
		},
	]

func _action_tooltip(d: Dictionary) -> String:
	var txt: String = str(d.get("label", "")).replace("\n", " ")
	var hk: String = str(d.get("hotkey", ""))
	if hk != "":
		txt += " (" + hk + ")"
	if int(d.get("type", -1)) == int(Stimulus.StimulusType.VILLAGE_RAID):
		txt += " — наведи мышь на деревню на карте"
	return txt

func _action_static_texture(d: Dictionary) -> Texture2D:
	var icon_name: String = str(d.get("icon", ""))
	if icon_name != "":
		var t: Texture2D = _tex(ICONS + icon_name + ".png")
		if t != null:
			return t
	var fallbacks: Array = d.get("fallback_textures", [])
	for p: Variant in fallbacks:
		var ft: Texture2D = _tex(str(p))
		if ft != null:
			return ft
	return null

func _build_action_icon(btn: Button, d: Dictionary, type_id: int, btn_w: float) -> void:
	var icon_px: float = ACTION_ICON_PX
	var icon_pos := Vector2((btn_w - icon_px) * 0.5, 0.0)
	var anim_name: String = str(d.get("anim", ""))
	var strip_tex: Texture2D = _tex(ANIM + anim_name + "_strip.png") if anim_name != "" else null
	if strip_tex != null and strip_tex.get_width() >= ANIM_CELL_PX and strip_tex.get_height() >= ANIM_CELL_PX:
		# Анимированная иконка: AtlasTexture по кадрам 64×64 из горизонтальной полосы.
		var icon_node := TextureRect.new()
		icon_node.position = icon_pos
		icon_node.size = Vector2(icon_px, icon_px)
		icon_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var at := AtlasTexture.new()
		at.atlas = strip_tex
		at.region = Rect2(0, 0, ANIM_CELL_PX, ANIM_CELL_PX)
		at.filter_clip = true
		icon_node.texture = at
		btn.add_child(icon_node)
		_action_icon_atlases[type_id] = at
		_action_anim_fps[type_id] = float(d.get("fps", 6.0))
		_action_anim_frames[type_id] = maxi(1, int(strip_tex.get_width() / ANIM_CELL_PX))
		_last_anim_frame[type_id] = 0
		return
	var static_tex: Texture2D = _action_static_texture(d)
	if static_tex != null:
		_icon_rect(btn, static_tex, icon_pos.x, icon_pos.y, icon_px, icon_px)
		return
	# Последний фолбэк: процедурный значок, чтобы на кнопке всегда была читаемая иконка.
	var glyph := ActionGlyph.new()
	glyph.kind = str(d.get("glyph", "flag"))
	glyph.position = icon_pos
	glyph.size = Vector2(icon_px, icon_px)
	btn.add_child(glyph)

func _build_action_bar() -> void:
	var defs: Array = _action_defs()
	var n: int = defs.size()
	var btn_h: float = 69.0
	var gap: float = 4.0 if n > 6 else 5.0
	# Держим панель в центральной зоне между боковыми колонками (x≈322..970):
	# 7 кнопок по 86 px + 6 зазоров по 4 px = 626 px → x=327..953.
	var max_total: float = 628.0
	var btn_w: float = floorf(minf(101.0, (max_total - gap * float(maxi(0, n - 1))) / float(maxi(1, n))))
	var total_w: float = float(n) * btn_w + float(maxi(0, n - 1)) * gap
	var start_x: float = (1280.0 - total_w) * 0.5
	var y: float = 631.0
	for i in range(n):
		var d: Dictionary = defs[i]
		var type_id: int = int(d["type"])
		var btn := Button.new()
		btn.position = Vector2(start_x + float(i) * (btn_w + gap), y)
		btn.size = Vector2(btn_w, btn_h)
		btn.text = ""
		_style_action_button(btn)
		btn.tooltip_text = _action_tooltip(d)
		btn.pressed.connect(_on_action_button.bind(type_id))
		add_child(btn)
		_action_buttons[type_id] = btn
		_build_action_icon(btn, d, type_id, btn_w)
		var label_text: String = str(d["label"])
		var label_fs: int = 9 if label_text.contains("\n") else 10
		_label(btn, label_text, 2, 40, btn_w - 4, btn_h - 42, label_fs, COL_CREAM, 2, HORIZONTAL_ALIGNMENT_CENTER)
		var hk := Label.new()
		hk.text = str(d["hotkey"])
		hk.position = Vector2(btn_w - 25, 3)
		hk.size = Vector2(21, 21)
		hk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var hk_sb := StyleBoxFlat.new()
		hk_sb.bg_color = Color(0.11, 0.08, 0.05)
		hk_sb.border_color = Color(0.62, 0.48, 0.24)
		hk_sb.set_border_width_all(2)
		hk_sb.set_corner_radius_all(10)
		hk.add_theme_stylebox_override("normal", hk_sb)
		hk.add_theme_font_size_override("font_size", 10)
		hk.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		btn.add_child(hk)
		_action_cd_labels[type_id] = _label(btn, "", 5, 3, 38, 18, 9, COL_GOLD_BRIGHT, 2)

func _build_hint() -> void:
	_label(self, "ПКМ — цель · Tab — панели · H/B/V/G/T/E/F — действия · U/Z — окна", 324, 701, 632, 18, 10, COL_CREAM, 2, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------
# Модальные панели (лазарет, улучшения, статус)
# ---------------------------------------------------------------------------

func _build_upgrades_panel() -> void:
	upgrades_panel = PanelContainer.new()
	upgrades_panel.name = "UpgradesPanel"
	upgrades_panel.set_anchors_preset(Control.PRESET_CENTER)
	upgrades_panel.offset_left = -310
	upgrades_panel.offset_top = -235
	upgrades_panel.offset_right = 310
	upgrades_panel.offset_bottom = 235
	upgrades_panel.add_theme_stylebox_override("panel", _make_panel_style(16.0))
	upgrades_panel.visible = false
	add_child(upgrades_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	upgrades_panel.add_child(v)
	var title := _label(v, "Прокачка короля (U — закрыть)", 0, 0, 560, 24, 16, COL_GOLD_BRIGHT, 2, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	title.custom_minimum_size = Vector2(0, 24)
	upgrades_list = VBoxContainer.new()
	upgrades_list.add_theme_constant_override("separation", 4)
	v.add_child(upgrades_list)
	refresh_upgrades_ui()

func _build_revive_panel() -> void:
	revive_panel = PanelContainer.new()
	revive_panel.name = "RevivePanel"
	revive_panel.set_anchors_preset(Control.PRESET_CENTER)
	revive_panel.offset_left = -325
	revive_panel.offset_top = -240
	revive_panel.offset_right = 325
	revive_panel.offset_bottom = 240
	revive_panel.add_theme_stylebox_override("panel", _make_panel_style(16.0))
	revive_panel.visible = false
	add_child(revive_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	revive_panel.add_child(v)
	var title := _label(v, "Лазарет: оживление павших (Z — закрыть)", 0, 0, 590, 24, 16, COL_GOLD_BRIGHT, 2, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	title.custom_minimum_size = Vector2(0, 24)
	var hint := _label(v, "Цена растёт с уровнем и талантами; возвращаются вещи, личное золото, камни и таланты.", 0, 0, 590, 20, 11, COL_MUTED, 1, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, false)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	revive_list = VBoxContainer.new()
	revive_list.add_theme_constant_override("separation", 4)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	revive_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(revive_list)
	revive_info.add_theme_font_size_override("font_size", 12)
	revive_info.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	revive_list.add_child(revive_info)
	revive_empty.add_theme_font_size_override("font_size", 12)
	revive_empty.add_theme_color_override("font_color", COL_MUTED)
	revive_empty.text = "Пока никто не погиб."
	revive_list.add_child(revive_empty)
	refresh_revive_ui()

func _build_status_panel() -> void:
	_status_panel = PanelContainer.new()
	_status_panel.name = "StatusPanel"
	_status_panel.set_anchors_preset(Control.PRESET_CENTER)
	_status_panel.offset_left = -280
	_status_panel.offset_top = -70
	_status_panel.offset_right = 280
	_status_panel.offset_bottom = 70
	_status_panel.add_theme_stylebox_override("panel", _make_panel_style(18.0))
	_status_panel.visible = false
	add_child(_status_panel)
	status_label = _label(_status_panel, "", 0, 0, 520, 100, 18, COL_GOLD_BRIGHT, 3, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.size_flags_vertical = Control.SIZE_EXPAND_FILL

# ---------------------------------------------------------------------------
# Обновление HUD
# ---------------------------------------------------------------------------

func refresh_hud() -> void:
	if main == null or main.king == null or main.map == null:
		return
	var king = main.king
	var map = main.map
	if panels.bodies.map.visible:
		_debug_controls.visible = main.debug_draw
		_minimap.size.y = 82 if main.debug_draw else 108
		_minimap.refresh()

	var avg_mot: float = main._avg_carry_motivation()
	var carrier_max: int = int(king.max_carriers) if "max_carriers" in king else 4
	var carrier_now: int = int(king.attached_carriers) if "attached_carriers" in king else 0

	_gold_label.text = "Казна: %d" % int(main.gold)
	_carriers_label.text = "Носильщики: %d/%d" % [carrier_now, carrier_max]
	_carriers_bar.set_values(float(carrier_now), float(maxi(1, carrier_max)), "")
	_king_hp_label.text = "Король: %d/%d" % [int(king.hp), int(king.max_hp)]
	_king_hp_bar.set_values(float(king.hp), float(maxi(1, int(king.max_hp))), "")
	_avg_mot_label.text = "Мотивация: %d%%" % int(round(avg_mot))
	_avg_mot_bar.set_values(avg_mot, 100.0, "")
	_pressure_label.text = "Давление: %d" % int(main.world_pressure_level)
	_anger_bar.set_values(float(main.human_anger), float(main.HUMAN_ANGER_MAX), "")
	_update_anger_badge()

	if panels.bodies.squad.visible or revive_panel.visible:
		var squad: Array = main.get_goblins()
		var leaders := CampaignScript.live_leaders_count(squad)
		if panels.bodies.squad.visible:
			_refresh_squad(squad, leaders)
		if revive_panel.visible:
			refresh_revive_ui(squad.size(), leaders)
	if panels.bodies.goals.visible:
		_update_goals(king, map)
	if panels.bodies.route.visible:
		_update_campaign(king, map)
	_update_action_cooldowns()

	if info_label != null:
		info_label.text = "seed=%d hp=%d/%d gold=%d enemies=%d lairs=%d debug=%s" % [int(map.map_seed), int(king.hp), int(king.max_hp), int(main.gold), main.get_enemies().size(), main.lairs.size(), "on" if main.debug_draw else "off"]
	if upgrades_panel.visible and main.gold != _upgrade_gold:
		refresh_upgrades_ui()

func _refresh_squad(squad: Array, leaders: int) -> void:
	var counts := _goblin_counts_all(squad)
	var alive := squad.size()
	var fallen: int = main.fallen_goblins.size()
	_squad_summary_1.text = "Пеоны %d · Носильщики %d · Воины %d" % [counts[0], counts[1], counts[2]]
	_squad_summary_2.text = "Собиратели %d · Лучники %d · Барабанщики %d" % [counts[3], counts[4], counts[5]]
	_squad_summary_3.text = "Всего %d/%d · Павшие %d · Лидеры %d/%d" % [alive, main.MAX_GOBLINS, fallen, leaders, main.MAX_LEADERS]
	for i in range(_squad_count_labels.size()):
		(_squad_count_labels[i] as Label).text = str(counts[i]) if i < counts.size() else "0"
		if i < _squad_icon_nodes.size():
			(_squad_icon_nodes[i] as TextureRect).modulate = Color(1, 1, 1, 1.0 if int(counts[i]) > 0 else 0.42)

func _update_anger_badge() -> void:
	if _anger_badge == null:
		return
	var a: int = int(main.human_anger)
	var txt: String
	var bg: Color = Color(0.22, 0.32, 0.20)
	var border: Color = Color(0.62, 0.55, 0.30)
	if a >= main.HUMAN_ANGER_MAX:
		txt = "Ярость"
		bg = Color(0.48, 0.13, 0.10)
		border = Color(0.95, 0.48, 0.36)
	elif a >= 70:
		txt = "Тревога"
		bg = Color(0.45, 0.15, 0.11)
		border = Color(0.86, 0.42, 0.32)
	elif a >= 40:
		txt = "Напряжение"
		bg = Color(0.39, 0.31, 0.11)
		border = Color(0.84, 0.68, 0.30)
	else:
		txt = "Спокойно"
	if _anger_badge.text == txt and _anger_badge.has_theme_stylebox_override("normal"):
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	_anger_badge.add_theme_stylebox_override("normal", sb)
	_anger_badge.text = txt

func _update_goals(king, map) -> void:
	var cell_size: float = float(maxi(1, int(main.tile_size))) if "tile_size" in main else 32.0
	# 1) Ближайшая деревня.
	var best_v: Node = null
	var best_vd: float = 1e18
	for v: Variant in main.get_villages():
		if not is_instance_valid(v) or not (v is Node2D):
			continue
		var dv: float = king.global_position.distance_to((v as Node2D).global_position)
		if dv < best_vd:
			best_vd = dv
			best_v = v
	if best_v != null:
		_goal_village_title.text = "Деревня людей"
		_goal_village_sub.text = "%d кл." % int(round(best_vd / cell_size))
	else:
		_goal_village_title.text = "Деревня людей"
		_goal_village_sub.text = "нет на карте"
	# 2) Ближайшее живое логово.
	var best_l: Node = null
	var best_ld: float = 1e18
	for l: Variant in main.lairs:
		if not is_instance_valid(l) or not ("alive" in l) or not bool(l.alive) or not (l is Node2D):
			continue
		var dl: float = king.global_position.distance_to((l as Node2D).global_position)
		if dl < best_ld:
			best_ld = dl
			best_l = l
	if best_l != null:
		_goal_lair_title.text = str(best_l.get("lair_name_ru")) if "lair_name_ru" in best_l else "Логово"
		_goal_lair_sub.text = "%d кл. · врагов: %d" % [int(round(best_ld / cell_size)), int(best_l.get_bound_count()) if best_l.has_method("get_bound_count") else 0]
	else:
		_goal_lair_title.text = "Логова"
		_goal_lair_sub.text = "живых логов нет"
	# 3) Карательный отряд.
	_goal_punitive_title.text = "Карательный отряд"
	var squad: Variant = main._punitive_squad if "_punitive_squad" in main else null
	if squad != null and is_instance_valid(squad) and (squad is Node2D):
		_goal_punitive_sub.text = "%d кл. · %s" % [int(round(king.global_position.distance_to((squad as Node2D).global_position) / cell_size)), main._punitive_status_text()]
	elif "_punitive_warning_timer" in main and float(main._punitive_warning_timer) > 0.0:
		_goal_punitive_sub.text = main._punitive_status_text()
	else:
		var anger_txt: String = "злость %d/100" % int(main.human_anger)
		_goal_punitive_sub.text = "— · " + anger_txt

func _update_campaign(king, map) -> void:
	var route_pts: PackedVector2Array = PackedVector2Array()
	if "route_world" in map and (map.route_world as PackedVector2Array).size() >= 2:
		route_pts = map.route_world
	var kp: Vector2 = king.global_position
	var progress: float = 0.0
	if route_pts.size() >= 2:
		var best_i: int = 0
		var best_d: float = 1e18
		for i in range(route_pts.size()):
			var d: float = kp.distance_squared_to(route_pts[i])
			if d < best_d:
				best_d = d
				best_i = i
		progress = float(best_i) / float(route_pts.size() - 1)
		# Уточняем по проекции на соседний сегмент.
		if best_i + 1 < route_pts.size():
			var a: Vector2 = route_pts[best_i]
			var b: Vector2 = route_pts[best_i + 1]
			var ab: Vector2 = b - a
			var t: float = clampf((kp - a).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
			progress = (float(best_i) + t) / float(route_pts.size() - 1)
	else:
		var start_c: Vector2 = map.grid_to_world(map.start_cell)
		var finish_c: Vector2 = map.grid_to_world(map.finish_cell)
		var total: float = maxf(1.0, start_c.distance_to(finish_c))
		progress = clampf(start_c.distance_to(kp) / total, 0.0, 1.0)
	_campaign_route.set_progress(progress)
	var finish_w: Vector2 = map.grid_to_world(map.finish_cell) + Vector2.ONE * main.tile_size * 0.5
	var cell_size: float = float(maxi(1, int(main.tile_size))) if "tile_size" in main else 32.0
	var target_name := "Финиш"
	if main.mission != null and main.mission.is_inside_tree():
		finish_w = main.mission.destination
		target_name = main.mission.marker
	_campaign_dist.text = "%s · %d кл.   /   Пройдено %d%%" % [target_name, roundi(kp.distance_to(finish_w) / cell_size), roundi(progress * 100.0)]

func _update_action_cooldowns() -> void:
	for type_id: Variant in _action_cd_labels:
		var lbl: Label = _action_cd_labels[type_id]
		var cd: float = float(main.stim_cd_left.get(int(type_id), 0.0))
		lbl.text = ("%dс" % int(ceil(cd))) if cd > 0.05 else ""

# ---------------------------------------------------------------------------
# События
# ---------------------------------------------------------------------------

func reset_events() -> void:
	_last_map_mouse = Vector2.ZERO
	_event_history.clear()
	add_event("Отряд готов к походу!")
	add_event("ПКМ — укажите цель носилкам")
	add_event("H/B/V/G/T/E/F — действия и награды")

func add_event(message: String) -> void:
	_event_history.append(message)
	if _event_history.size() > _event_labels.size():
		_event_history.pop_front()
	_refresh_event_labels()

func _refresh_event_labels() -> void:
	if not panels.bodies.events.visible:
		return
	for i in range(_event_history.size()):
		var line: Label = _event_labels[i]
		line.text = _event_history[i]
		line.tooltip_text = line.text

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		panels.toggle_all()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and main != null and main.is_inside_tree():
		# Запоминаем только позицию над открытой центральной областью карты,
		# чтобы клик по кнопке HUD не ставил стимул под самой панелью.
		var vp: Viewport = get_viewport()
		if vp != null:
			var mp: Vector2 = vp.get_mouse_position()
			if main.input_controller.accepts_map_point(mp):
				_last_map_mouse = main.get_global_mouse_position()

func _action_target_pos() -> Vector2:
	if main == null:
		return Vector2.ZERO
	if _last_map_mouse != Vector2.ZERO:
		return _last_map_mouse
	if main.king != null and is_instance_valid(main.king):
		return main.king.global_position
	return Vector2.ZERO

func _on_action_button(type_id: int) -> void:
	if main == null or not main.is_sim_active():
		return
	var pos: Vector2 = _action_target_pos()
	match type_id:
		Stimulus.StimulusType.FOOD:
			main._place_stimulus_at(pos, Stimulus.StimulusType.FOOD)
		Stimulus.StimulusType.DRUM:
			main._place_stimulus_at(pos, Stimulus.StimulusType.DRUM)
		Stimulus.StimulusType.WHIP:
			# id WHIP (3) — UI-кнопка «Флаг сбора»; поведение определяет main/stimulus.
			main._place_stimulus_at(pos, Stimulus.StimulusType.WHIP)
		Stimulus.StimulusType.GOLD:
			main._place_stimulus_at(pos, Stimulus.StimulusType.GOLD)
		Stimulus.StimulusType.BOUNTY:
			if main.has_method("_place_attack_bounty_at"):
				main._place_attack_bounty_at(pos)
		Stimulus.StimulusType.EXPLORE:
			if main.has_method("_place_explore_reward_at"):
				main._place_explore_reward_at(pos)
		Stimulus.StimulusType.VILLAGE_RAID:
			_trigger_village_raid_at(pos)

## Публичная точка входа для хоткея F (game_input.gd) и кнопки «Разорить деревню».
func trigger_village_raid_at(pos: Vector2) -> void:
	if main == null or not main.is_sim_active():
		return
	_trigger_village_raid_at(pos)

func _find_village_for_raid(pos: Vector2, radius: float = 120.0) -> Node:
	if main == null:
		return null
	if main.has_method("_find_village_near_point"):
		return main._find_village_near_point(pos, radius)
	# Фолбэк, если в main нет helper-метода: перебор деревень в радиусе.
	var best: Node = null
	var best_d: float = radius
	if main.has_method("get_villages"):
		for v: Variant in main.get_villages():
			if not is_instance_valid(v) or not (v is Node2D):
				continue
			var d: float = pos.distance_to((v as Node2D).global_position)
			if d <= best_d:
				best_d = d
				best = v
	return best

func _trigger_village_raid_at(pos: Vector2) -> void:
	if main == null:
		return
	var village: Node = _find_village_for_raid(pos, 120.0)
	if village != null:
		if main.has_method("_place_village_raid_marker"):
			main._place_village_raid_marker(village)
		elif main.has_method("_show_note"):
			main._show_note("Механика разорения деревни недоступна")
		return
	if main.has_method("_show_note"):
		main._show_note("Рядом с курсором нет деревни — наведи мышь на деревню и нажми «Разорить деревню» (F)")

func _on_revive_button() -> void:
	if main != null and main.has_method("_toggle_revive_panel"):
		main._toggle_revive_panel()

func _on_upgrades_button() -> void:
	main._toggle_upgrades_panel()

func _process(delta: float) -> void:
	if _action_icon_atlases.is_empty():
		return
	_anim_time += delta
	for type_id: Variant in _action_icon_atlases:
		var at: AtlasTexture = _action_icon_atlases[type_id]
		var fps: float = float(_action_anim_fps.get(type_id, 6.0))
		var frames: int = maxi(1, int(_action_anim_frames.get(type_id, 8)))
		var frame: int = int(floor(_anim_time * fps)) % frames
		if frame != int(_last_anim_frame.get(type_id, -1)):
			_last_anim_frame[type_id] = frame
			at.region = Rect2(frame * ANIM_CELL_PX, 0, ANIM_CELL_PX, ANIM_CELL_PX)

# ---------------------------------------------------------------------------
# Публичные методы/совместимость
# ---------------------------------------------------------------------------

func _human_anger_label() -> String:
	if main == null:
		return ""
	var a: int = main.human_anger
	if a >= main.HUMAN_ANGER_MAX: return "ярость"
	if a >= 70: return "тревога"
	if a >= 40: return "напряжение"
	return "спокойно"

func _goblin_counts_all(squad: Array) -> Array:
	var counts: Array = [0, 0, 0, 0, 0, 0]
	for g: Variant in squad:
		var t: int = int(g.goblin_type)
		if t >= 0 and t < counts.size():
			counts[t] = int(counts[t]) + 1
	return counts

func _get_unit_icon(type_id: int) -> Texture2D:
	if _unit_icons.has(type_id):
		return _unit_icons[type_id]
	var idx: int = clampi(type_id, 0, UNIT_ICON_FILES.size() - 1)
	var t: Texture2D = _tex(SKIN + "units/" + UNIT_ICON_FILES[idx] + ".png")
	if t == null:
		# Фолбэк: уменьшенный AI-кадр, если скин-ассеты ещё не импортированы.
		t = _tex(UNIT_PREVIEW_PATHS[idx])
	_unit_icons[type_id] = t
	return t

func _add_upgrade_row(id: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	upgrades_list.add_child(row)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(0, 30)
	label.add_theme_font_size_override("font_size", 13)
	row.add_child(label)
	var button := Button.new()
	button.custom_minimum_size = Vector2(98, 32)
	_style_compact_button(button, 12)
	button.pressed.connect(main._buy_king_upgrade.bind(id))
	row.add_child(button)
	_upgrade_rows[id] = {"label":label, "button":button}

func refresh_upgrades_ui() -> void:
	if main == null or upgrades_list == null:
		return
	_upgrade_gold = main.gold
	for id in main.king_upgrades_order:
		if not _upgrade_rows.has(id):
			_add_upgrade_row(id)
		var up: Dictionary = main.king_upgrades[id]
		var label: Label = _upgrade_rows[id].label
		var button: Button = _upgrade_rows[id].button
		var owned: bool = main.owned_king_upgrades.has(id)
		var ready: bool = main._prereqs_ok(id)
		label.text = "%s — %s" % [up.name, up.desc]
		label.add_theme_color_override("font_color", COL_CREAM if ready else COL_MUTED)
		if not ready:
			for required in up.prereq:
				if not main.owned_king_upgrades.has(required):
					label.text += " Требуется «%s»." % main.king_upgrades[required].name
		button.text = "Куплено" if owned else "Купить · %d" % up.cost
		button.disabled = not main._can_buy_king_upgrade(id) or not main.is_sim_active()

func _goblin_type_ru(t: int) -> String:
	match t:
		0: return "Пеон"
		1: return "Носильщик"
		2: return "Воин"
		3: return "Собиратель"
		4: return "Лучник"
		5: return "Барабанщик"
	return "Гоблин"

func refresh_revive_ui(alive_n := -1, live_leaders := -1) -> void:
	if main == null or revive_list == null:
		return
	if alive_n < 0:
		var squad: Array = main.get_goblins()
		alive_n = squad.size()
		live_leaders = CampaignScript.live_leaders_count(squad)
	revive_info.text = "Отряд: %d/%d | Казна: %dg | Лидеры: %d/%d" % [alive_n, main.MAX_GOBLINS, main.gold, live_leaders, main.MAX_LEADERS]
	var count: int = main.fallen_goblins.size()
	revive_empty.visible = count == 0
	# Первые два элемента — сведения об отряде и сообщение о пустом списке.
	while revive_list.get_child_count() > count + 2:
		var removed := revive_list.get_child(-1)
		revive_list.remove_child(removed)
		removed.queue_free()
	for i in range(count):
		if revive_list.get_child_count() == i + 2:
			_add_revive_row(i)
		var row := revive_list.get_child(i + 2)
		var label := row.get_child(0) as Label
		var btn := row.get_child(1) as Button
		var snap: Dictionary = main.fallen_goblins[i]
		var lvl: int = int(snap.get("level", 1))
		var tal_src: Variant = snap.get("talents", [])
		var tal_n: int = (tal_src as Array).size() if tal_src is Array else 0
		var cost: int = main.revive_cost_for(snap)
		var leader_status: String = CampaignScript.revive_leader_status(snap, live_leaders, main.MAX_LEADERS)
		var leader_tag: String = ""
		if leader_status == CampaignScript.LEADER_DEMOTED:
			leader_tag = " ★лидер (оживёт без статуса: лимит лидеров %d/%d)" % [live_leaders, main.MAX_LEADERS]
		elif leader_status == CampaignScript.LEADER_ACTIVE:
			leader_tag = " ★лидер"
		label.text = "%s — %s, ур.%d, талантов: %d, кошелёк: %dg%s | Оживить: %dg" % [
			str(snap.get("name", "?")), _goblin_type_ru(int(snap.get("type", 0))), lvl, tal_n,
			int(snap.get("personal_gold", 0)), leader_tag, cost
		]
		btn.disabled = main.gold < cost or alive_n >= main.MAX_GOBLINS or not main.is_sim_active()

func _add_revive_row(index: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	revive_list.add_child(row)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(0, 26)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", COL_CREAM)
	row.add_child(label)
	var btn := Button.new()
	btn.text = "Оживить"
	btn.custom_minimum_size = Vector2(84, 30)
	_style_compact_button(btn, 11)
	btn.pressed.connect(main.revive_goblin.bind(index))
	row.add_child(btn)

func _ru_action(a: String) -> String:
	return {
		"wander":"Бродит","carry":"Идёт к носилкам","carry_attach":"Взялся за носилки","detach":"Бросил носилки",
		"attack":"Атакует","attack_hit":"Удар/выстрел","no_attack":"Не атакует","flee":"Бежит","heal":"Лечится/отходит",
		"eat_food":"Идёт за едой","gold":"Идёт за золотом","stone":"Ищет камни","pickup_gold":"Подобрал золото",
		"explore":"Идёт к флагу разведки","claim_explore":"Забрал награду разведки","rally":"К барабану","drummer":"Поднимает мораль",
		"raid_village":"Идёт грабить деревню","loot":"Грабит деревню","loot_abort":"Бросил грабёж",
		"defend_king":"Защищает короля","attack_lair":"Атакует логово","lair_hit":"Удар по логову","defend_self":"Отбивается от угрозы","attack_rejected":"Атака отклонена","attack_lair_rejected":"Штурм логова отклонён","camp_tent_heal":"Лечится в палатке","path_fail":"Нет пути","stuck":"Застрял","damage_taken":"Получил урон","dead":"Погиб","escort":"Сопровождает короля","seek_ally":"Идёт к союзнику","follow_warrior":"Следует за воином","follow_pack":"Держится стаи"
	}.get(a, a)

func _ru_reason(r: String) -> String:
	return {
		"default":"обычное блуждание","carry_target":"есть цель переноски","at_stretcher":"дошёл до носилок","no_target":"нет цели",
		"no_motivation":"нет мотивации","defend_king":"король под угрозой","attack_plan":"выгодная цель","no_target_ratio":"нет выгодной цели",
		"camp_heal":"рядом палатка стоянки",
		"under_attack":"под атакой — переключился на угрозу",
		"low_hp_or_burst_or_morale":"мало HP / сильный урон / упала мораль",
		"danger":"рядом опасность",
		"attack_rejected":"атака отклонена",
		"attack_lair_rejected":"штурм логова отклонён",
		"too_risky_ratio":"слишком рискованно","out_of_range":"вне радиуса","plan_rejected":"план атаки отклонён",
		"gather_stone":"нужны камни","village_bounty":"метка грабежа деревни","greedy_raid":"жадность: можно пограбить","village_loot_start":"начал грабить","village_loot":"добыча из деревни","villager_interrupt":"жители помешали","target_lost":"цель грабежа потеряна","food_or_motivation":"нужна еда/мотивация","gold_nearby":"видит золото","explore_reward":"видит флаг разведки",
		"reward_taken":"награда получена","gold_taken":"золото подобрано","empty_path":"путь не найден","no_progress":"нет прогресса",
		"melee_hit":"удар в ближнем бою","throw_hit":"бросок камня","hit":"получил удар","killed":"погиб","state_transition":"смена состояния",
		"lair_bounty":"награда за логово","defend_lair":"защита логова","lair_destroyed":"логова разрушено","king_moving":"король движется","archer_seek_shield":"лучнику нужна защита","drum_support":"подбадривает воина","pack_follow":"держится вместе с группой","utility":"по полезности"
	}.get(r, r)

func _ru_stim_name(t: int) -> String:
	match t:
		Stimulus.StimulusType.GOLD: return "Золото"
		Stimulus.StimulusType.FOOD: return "Еда"
		Stimulus.StimulusType.DRUM: return "Барабан"
		Stimulus.StimulusType.WHIP: return "Флаг сбора"
		Stimulus.StimulusType.FLAG: return "Флаг"
		Stimulus.StimulusType.BOUNTY: return "Награда за врага или логово"
		Stimulus.StimulusType.STONE: return "Камни"
		Stimulus.StimulusType.EXPLORE: return "Флаг разведки"
		Stimulus.StimulusType.VILLAGE_RAID: return "Метка грабежа деревни"
		_: return "Стимул"

## Совместимый алиас (в задаче упоминалось имя _stimulus_name_ru).
func _stimulus_name_ru(t: int) -> String:
	return _ru_stim_name(t)

func update_goblin_info() -> void:
	if main == null or goblin_info_label == null or not panels.bodies.inspector.visible:
		return
	if main.selected_goblin == null or not is_instance_valid(main.selected_goblin):
		_insp_name.text = "—"
		_insp_sub.text = "гоблин не выбран"
		_insp_portrait.texture = _get_unit_icon(0)
		_insp_hp_value.text = "—"
		_insp_hp_bar.set_values(0.0, 1.0, "")
		_insp_mot_value.text = "—"
		_insp_mot_bar.set_values(0.0, 1.0, "")
		goblin_info_label.text = "Выбери гоблина на карте (ЛКМ), чтобы увидеть действие, причину и варианты.\n\nZ — лазарет, U — улучшения короля, L — назначить лидера."
		return
	var g = main.selected_goblin
	var type_id: int = int(g.goblin_type) if "goblin_type" in g else 0
	var role: String = _goblin_type_ru(type_id)
	var pg: int = int(g.personal_gold) if "personal_gold" in g else 0
	var pers := str(g.personality) if "personality" in g else "normal"
	var pers_ru: String = str({"brave":"Храбрый","greedy":"Жадный","coward":"Трусливый"}.get(pers, "Обычный"))
	var why := _ru_action(str(g._last_logged_action)) if "_last_logged_action" in g else ""
	var why_reason := _ru_reason(str(g._last_logged_reason)) if "_last_logged_reason" in g else ""
	var why_target := str(g._last_logged_target) if "_last_logged_target" in g else ""
	var why_cands_raw := str(g._last_candidates_summary) if "_last_candidates_summary" in g else ""
	var why_cands := why_cands_raw
	for k in ["wander","carry","attack","attack_lair","gold","stone","explore","eat_food","rally","drummer"]:
		why_cands = why_cands.replace(k + ":", _ru_action(k) + ":")
	if why_cands.length() > 220: why_cands = why_cands.substr(0, 220) + "..."
	for rkey: String in ["utility", "default", "carry_target", "at_stretcher", "no_target", "no_motivation", "defend_king", "attack_plan", "no_target_ratio", "too_risky_ratio", "out_of_range", "plan_rejected", "gather_stone", "village_bounty", "greedy_raid", "village_loot_start", "village_loot", "villager_interrupt", "target_lost", "food_or_motivation", "gold_nearby", "explore_reward", "reward_taken", "gold_taken", "lair_bounty", "defend_lair", "king_moving", "archer_seek_shield", "drum_support", "pack_follow"]:
		why_cands = why_cands.replace("(" + rkey + ")", "(" + _ru_reason(rkey) + ")")
	var status_extra := ""
	if "slow_timer" in g and float(g.slow_timer) > 0.0:
		status_extra = "Статус: ЗАМЕДЛЕН (%.1fс)" % float(g.slow_timer)
	var talents_txt: String = str(g._talent_names_ru()) if g.has_method("_talent_names_ru") else "нет"
	if main.policy_tree_enabled and "policy_path" in g and str(g.policy_path) != "":
		status_extra += ("\n" if status_extra != "" else "") + "Политика: " + str(g.policy_path)
	var eff_armor: int = int(g.armor) + int(g.armor_bonus) if "armor_bonus" in g else int(g.armor)
	var leader_tag: String = " ★" if ("is_leader" in g and bool(g.is_leader)) else ""
	var dev_txt: String = ""
	if g.has_method("development_summary_ru"):
		dev_txt = str(g.development_summary_ru())
	var food_mult: float = 1.0
	if main != null and main.has_method("get_food_upgrade_multiplier"):
		food_mult = float(main.get_food_upgrade_multiplier())
	var g_lvl: int = int(g.level)
	var ration_gain: int = int(round(MeatDropsScript.food_gain(MeatDropsScript.FOOD_DEFAULT_NUTRITION, g_lvl, food_mult)))
	var small_gain: int = int(round(MeatDropsScript.food_gain(float(MeatDropsScript.source_config("rat").get("nutrition", 12.0)), g_lvl, food_mult)))
	var large_gain: int = int(round(MeatDropsScript.food_gain(float(MeatDropsScript.source_config("wild_boar").get("nutrition", 35.0)), g_lvl, food_mult)))

	_insp_name.text = str(g.goblin_name) + leader_tag
	_insp_sub.text = "%s · ур. %d" % [role, g_lvl]
	_insp_portrait.texture = _get_unit_icon(type_id)
	_insp_hp_value.text = "%d/%d" % [int(g.hp), int(g.max_hp)]
	_insp_hp_bar.set_values(float(g.hp), float(maxi(1, int(g.max_hp))), "%d/%d" % [int(g.hp), int(g.max_hp)])
	_insp_mot_value.text = "%d%%" % int(g.carry_motivation)
	_insp_mot_bar.set_values(float(g.carry_motivation), 100.0, "%d%%" % int(g.carry_motivation))

	var lines: Array[String] = []
	lines.append("Действие:")
	lines.append(why if why != "" else "—")
	lines.append("Причина:")
	lines.append(why_reason if why_reason != "" else "—")
	if why_target != "":
		lines.append("Цель: " + why_target)
	if why_cands != "":
		lines.append("Почему не другое: " + why_cands)
	if status_extra != "":
		lines.append(status_extra)
	lines.append("")
	lines.append("%s · %s" % [role, pers_ru])
	lines.append("HP %d/%d · СИЛ %d · ЛОВ %d · БРОН %d" % [int(g.hp), int(g.max_hp), int(g.strength), int(g.agility), eff_armor])
	lines.append("Опыт %d/%d · Урон %d · Скор %d" % [int(g.exp_points), int(g.exp_to_next), int(g.attack_damage), int(g.move_speed)])
	lines.append("Мотивация %d%% · Камни %d · Кошелёк %dg" % [int(g.carry_motivation), int(g.stones), pg])
	lines.append("Аппетит: ×%.2f · еда +%d · мясо +%d..+%d" % [MeatDropsScript.appetite_mult(g_lvl), ration_gain, small_gain, large_gain])
	lines.append("Таланты: " + talents_txt)
	if dev_txt != "":
		lines.append("")
		lines.append(dev_txt)
	goblin_info_label.text = "\n".join(lines)

func show_status(text: String) -> void:
	if status_label == null:
		return
	status_label.text = text
	if _status_panel != null:
		_status_panel.visible = true

func clear_status() -> void:
	if status_label == null:
		return
	status_label.text = ""
	if _status_panel != null:
		_status_panel.visible = false

func set_revive_open(open: bool) -> void:
	if revive_panel != null:
		revive_panel.visible = open
	if open:
		refresh_revive_ui()

func set_upgrades_open(open: bool) -> void:
	if upgrades_panel != null:
		upgrades_panel.visible = open
	if open:
		refresh_upgrades_ui()

func reset_lair_mode_label() -> void:
	if lair_mode_label != null:
		lair_mode_label.text = "Логова (кнопка + клик по карте):"

func set_lair_mode_label(mode: String) -> void:
	if lair_mode_label == null:
		return
	if mode == "":
		lair_mode_label.text = "Спавн логова (клик по карте):"
	else:
		lair_mode_label.text = "Режим: " + mode + " (кликни по карте)"
