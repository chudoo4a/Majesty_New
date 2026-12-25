extends CanvasLayer
## Игровой интерфейс.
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
const UI_SCALE := 0.8
const SKIN := "res://assets/ui/skin/"
const ACTION_ICONS := preload("res://assets/ui/icons/hud_actions.svg")

const UI = preload("res://scripts/ui_style.gd")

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
var _inspector_details := Control.new()
var _inspector_help := Control.new()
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
var _action_icons: Dictionary = {}
var _action_buttons: Dictionary = {}
var _action_cd_labels: Dictionary = {}
var _last_map_mouse: Vector2 = Vector2.ZERO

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
	if main.input_controller != null:
		main.input_controller.play_area = panels.map_area()

# ---------------------------------------------------------------------------
# Общие помощники
# ---------------------------------------------------------------------------

func _build_frame() -> void:
	# Частично свёрнутая колонка может открывать край мира за границей карты.
	var backdrop := CanvasLayer.new()
	backdrop.layer = -1
	add_child(backdrop)
	var background := ColorRect.new()
	background.color = UI.INK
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

func _side_panel(id: String, title: String, rect: Rect2, shrink: bool = true) -> Panel:
	var bg := _panel_bg(rect.position.x, rect.position.y, rect.size.x, rect.size.y, panels)
	bg.name = id + "Panel"
	if shrink:
		bg.scale = Vector2.ONE * UI_SCALE
		bg.pivot_offset = Vector2.ZERO
	panels.register(id, title, bg)
	var accent := ColorRect.new()
	accent.position = Vector2(15, 10)
	accent.size = Vector2(3, 12)
	accent.color = UI.MINT
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(accent)
	_label(bg, title.to_upper(), 26, 5, rect.size.x - 70, 22, 13, UI.TEXT)
	return bg

func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Variant = load(path)
		if res is Texture2D:
			t = res
	_tex_cache[path] = t
	return t

func _panel_bg(x: float, y: float, w: float, h: float, parent: Node = null) -> Panel:
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", UI.panel() if parent else UI.box(UI.SURFACE))
	bg.position = Vector2(x, y)
	bg.size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	if parent != null:
		parent.add_child(bg)
	else:
		add_child(bg)
	return bg

func _style_compact_button(btn: Button, font_size: int = 11) -> void:
	UI.button(btn, font_size)
	btn.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := btn.get_theme_stylebox(state)
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 2
		style.content_margin_bottom = 2

func _label(parent: Node, text: String, x: float, y: float, w: float, h: float, font_size: int = 12, color: Color = UI.TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, valign: int = VERTICAL_ALIGNMENT_CENTER, clip: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = valign
	if clip:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	l.size = Vector2(w, h)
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
	var sb := UI.box(UI.RAISED, UI.EDGE, int(diameter * 0.5))
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(diameter, diameter)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", UI.GOLD)
	l.add_theme_stylebox_override("normal", sb)
	parent.add_child(l)
	return l

func _make_bar(parent: Node, color: Color, x: float, y: float, w: float, h: float) -> Control:
	var bar = HudBarScript.new()
	bar.position = Vector2(x, y)
	bar.setup(color)
	bar.size = Vector2(w, h)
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
	# Панель на всю ширину экрана, но её содержимое и высота уменьшены на 20%:
	# локальная ширина 1600 при масштабе 0.8 даёт 1280 px, высота 78 -> 62.4 px.
	# Координаты X растянуты в 1/0.8 раза, чтобы элементы остались распределены по всей ширине.
	var bg := _panel_bg(0, 0, 1280.0 / UI_SCALE, 78)
	bg.name = "TopBar"
	bg.scale = Vector2.ONE * UI_SCALE
	bg.pivot_offset = Vector2.ZERO
	var sx: float = 1.0 / UI_SCALE
	_icon_rect(bg, _tex(SKIN + "portrait_king.png"), 9 * sx, 6, 66, 66)
	_label(bg, "КОРОЛЬ ГОБЛИНОВ", 84 * sx, 4, 240, 27, 18, UI.GOLD)

	_icon_rect(bg, _tex(SKIN + "res_coin.png"), 84 * sx, 34, 19, 19)
	_gold_label = _label(bg, "Казна: 30", 107 * sx, 30, 124, 25, 14, UI.TEXT)

	_icon_rect(bg, _tex(SKIN + "res_carriers.png"), 236 * sx, 34, 19, 19)
	_carriers_label = _label(bg, "Носильщики: 3/4", 259 * sx, 30, 136, 24, 13, UI.TEXT)
	_carriers_bar = _make_bar(bg, UI.GOLD, 259 * sx, 52, 122, 6)

	_icon_rect(bg, _tex(SKIN + "res_king.png"), 405 * sx, 34, 19, 19)
	_king_hp_label = _label(bg, "Король: 100/100", 428 * sx, 30, 150, 24, 13, UI.TEXT)
	_king_hp_bar = _make_bar(bg, UI.MINT, 428 * sx, 52, 140, 6)

	_icon_rect(bg, _tex(SKIN + "res_motivation.png"), 586 * sx, 34, 19, 19)
	_avg_mot_label = _label(bg, "Мотивация: 78%", 609 * sx, 30, 130, 24, 13, UI.TEXT)
	_avg_mot_bar = _make_bar(bg, UI.GOLD, 609 * sx, 52, 118, 6)

	_icon_rect(bg, _tex(SKIN + "res_pressure.png"), 744 * sx, 34, 19, 19)
	_pressure_label = _label(bg, "Давление: 0", 767 * sx, 30, 150, 24, 13, UI.TEXT)

	_label(bg, "Злость людей", 936 * sx, 10, 180, 22, 14, UI.GOLD)
	_anger_bar = _make_bar(bg, UI.CORAL, 936 * sx, 39, 250, 7)
	_anger_badge = _label(bg, "Спокойно", 1160 * sx, 9, 104, 24, 12, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "40", 1024 * sx, 49, 24, 16, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "70", 1099 * sx, 49, 24, 16, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "100", 1173 * sx, 49, 26, 16, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------
# Левая колонка
# ---------------------------------------------------------------------------

func _build_squad_panel() -> void:
	var bg := _side_panel("squad", "Отряд", Rect2(8, Panels.FIELD.position.y + 8.0, 314, 198))
	_squad_summary_1 = _label(bg, "", 16, 29, 284, 18, 12, UI.TEXT)
	_squad_summary_2 = _label(bg, "", 16, 46, 284, 18, 12, UI.TEXT)
	_squad_summary_3 = _label(bg, "", 16, 63, 284, 17, 11, UI.MUTED)

	for i in range(6):
		var tile := Panel.new()
		tile.position = Vector2(16 + i * 46, 84)
		tile.size = Vector2(42, 42)
		tile.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE))
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.tooltip_text = UNIT_NAMES[i]
		bg.add_child(tile)
		var icon := _icon_rect(tile, _get_unit_icon(i), 2, 1, 38, 38)
		_squad_icon_nodes.append(icon)
		var cnt := _label(tile, "0", 21, 23, 22, 19, 12, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		cnt.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.EDGE, 6))
		_squad_count_labels.append(cnt)

	var btn_revive := Button.new()
	btn_revive.text = "+ Лазарет (Z)"
	btn_revive.position = Vector2(16, 138)
	btn_revive.size = Vector2(136, 48)
	_style_compact_button(btn_revive, 12)
	btn_revive.pressed.connect(func(): _on_revive_button())
	bg.add_child(btn_revive)

	var btn_up := Button.new()
	btn_up.text = "Улучшения  ·  U"
	btn_up.position = Vector2(160, 138)
	btn_up.size = Vector2(138, 48)
	_style_compact_button(btn_up, 12)
	btn_up.pressed.connect(func(): _on_upgrades_button())
	bg.add_child(btn_up)

func _build_goals_panel() -> void:
	var goals_y: float = Panels.FIELD.position.y + 8.0 + 198.0 * UI_SCALE + 4.8
	var bg := _side_panel("goals", "Окрестности", Rect2(8, goals_y, 314, 196))
	var rows_y: Array[float] = [34.0, 86.0, 138.0]
	for i in range(3):
		var y: float = rows_y[i]
		_label(bg, "◆", 16, y + 2, 18, 22, 12, UI.CORAL, HORIZONTAL_ALIGNMENT_CENTER)
		_add_round_badge(bg, str(i + 1), 272, y + 4, 24.0)
		if i == 0:
			_goal_village_title = _label(bg, "Деревня людей", 38, y, 224, 21, 13, UI.TEXT)
			_goal_village_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, UI.MUTED)
		elif i == 1:
			_goal_lair_title = _label(bg, "Логова", 38, y, 224, 21, 13, UI.TEXT)
			_goal_lair_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, UI.MUTED)
		else:
			_goal_punitive_title = _label(bg, "Карательный отряд", 38, y, 224, 21, 13, UI.TEXT)
			_goal_punitive_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, UI.MUTED)

func _build_campaign_panel() -> void:
	var route_y: float = Panels.FIELD.position.y + 8.0 + (198.0 + 196.0) * UI_SCALE + 4.8 + 1.6
	var bg := _side_panel("route", "Поход", Rect2(8, route_y, 314, 74))
	_label(bg, "Старт", 14, 25, 52, 20, 12, UI.TEXT)
	_label(bg, "Финиш", 242, 25, 58, 20, 12, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_campaign_route = HudRouteScript.new()
	_campaign_route.position = Vector2(66, 29)
	_campaign_route.size = Vector2(174, 17)
	bg.add_child(_campaign_route)
	_campaign_dist = _label(bg, "до финиша: —", 0, 44, 314, 18, 12, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _build_minimap_panel() -> void:
	# Мини-карта — единственная панель, которая не уменьшается.
	var bg := _side_panel("map", "Карта", Rect2(8, 564, 314, 152), false)
	if main.mission != null:
		_label(bg, "◎ Цель вылазки", 120, 7, 148, 21, 12, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_minimap = HudMinimapScript.new()
	_minimap.main = main
	_minimap.position = Vector2(14, 30)
	_minimap.size = Vector2(286, 82)
	bg.add_child(_minimap)

	_debug_controls = Control.new()
	_debug_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_debug_controls)
	# Компактные отладочные кнопки спавна логова (сохранены из старого HUD).
	lair_mode_label = _label(_debug_controls, "Логова (кнопка + клик по карте):", 12, 113, 82, 28, 8, UI.MUTED, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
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
	var right_x: float = 1280.0 - 8.0 - 302.0 * UI_SCALE
	var panel := _side_panel("inspector", "Инспектор", Rect2(right_x, Panels.FIELD.position.y + 8.0, 302, 466))
	for layer in [_inspector_details, _inspector_help]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(layer)
	_build_inspector_help()
	var bg := _inspector_details
	bg.hide()

	var tile := Panel.new()
	tile.position = Vector2(16, 34)
	tile.size = Vector2(60, 60)
	tile.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE))
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(tile)
	_insp_portrait = _icon_rect(tile, _get_unit_icon(0), 3, 3, 54, 54)
	_insp_name = _label(bg, "—", 86, 34, 198, 25, 16, UI.GOLD)
	_insp_sub = _label(bg, "гоблин не выбран", 86, 58, 198, 20, 12, UI.TEXT)

	_label(bg, "+", 16, 98, 18, 20, 14, UI.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "Здоровье", 38, 97, 150, 21, 13, UI.TEXT)
	_insp_hp_value = _label(bg, "—", 206, 97, 80, 21, 14, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_hp_bar = _make_bar(bg, UI.MINT, 38, 122, 248, 7)

	_label(bg, "★", 16, 139, 18, 20, 14, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_label(bg, "Мотивация", 38, 138, 150, 21, 13, UI.TEXT)
	_insp_mot_value = _label(bg, "—", 206, 138, 80, 21, 14, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_mot_bar = _make_bar(bg, UI.GOLD, 38, 163, 248, 7)

	var sep := ColorRect.new()
	sep.color = UI.EDGE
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
	goblin_info_label.add_theme_font_size_override("font_size", 13)
	goblin_info_label.add_theme_color_override("font_color", UI.TEXT)
	goblin_info_label.add_theme_constant_override("line_spacing", 2)
	scroll.add_child(goblin_info_label)

func _build_inspector_help() -> void:
	var bg := _inspector_help
	_icon_rect(bg, _get_unit_icon(0), 16, 40, 54, 54)
	_label(bg, "Выберите гоблина", 80, 41, 212, 25, 16, UI.GOLD)
	_label(bg, "ЛКМ по бойцу на карте", 80, 67, 212, 21, 13, UI.MUTED)
	var hint := _label(bg, "", 16, 103, 270, 74, 13, UI.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Здесь появятся характеристики гоблина и объяснение его действий."
	var controls := [
		["ПКМ", "Направить носилки"],
		["WASD", "Двигать камеру"],
		["Колесо", "Изменить масштаб"],
		["C / X", "Добавить / снять носильщика"],
		["L", "Назначить / снять лидера"],
		["Tab", "Обзор карты"],
		["F11", "Полный экран"],
	]
	for i in range(controls.size()):
		var y := 191 + 37 * i
		var key := _label(bg, controls[i][0], 16, y, 58, 26, 12, UI.MINT, HORIZONTAL_ALIGNMENT_CENTER)
		key.add_theme_stylebox_override("normal", UI.box(UI.RAISED, UI.EDGE, 6))
		_label(bg, controls[i][1], 84, y, 208, 26, 13, UI.TEXT)

func _build_events_panel() -> void:
	var right_x: float = 1280.0 - 8.0 - 302.0 * UI_SCALE
	var events_y: float = 720.0 - 8.0 - 156.0 * UI_SCALE
	var bg := _side_panel("events", "События", Rect2(right_x, events_y, 302, 156))
	for i in range(3):
		var y := 33 + i * 38
		var dot := ColorRect.new()
		dot.position = Vector2(16, y + 6)
		dot.size = Vector2(3, 23)
		dot.color = UI.MINT if i == 2 else UI.EDGE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(dot)
		var l := _label(bg, "", 28, y, 260, 36, 12, UI.TEXT if i == 2 else UI.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		_event_labels.append(l)

# ---------------------------------------------------------------------------
# Нижняя панель действий и подсказка
# ---------------------------------------------------------------------------

func _action_defs() -> Array:
	return [
		{"type": Stimulus.StimulusType.FOOD, "label": "Еда", "hotkey": "H"},
		{"type": Stimulus.StimulusType.DRUM, "label": "Барабан", "hotkey": "B"},
		# id WHIP (3) сохранён; это «Флаг сбора» (механика флага в main/stimulus).
		{"type": Stimulus.StimulusType.WHIP, "label": "Флаг\nсбора", "hotkey": "V"},
		{"type": Stimulus.StimulusType.GOLD, "label": "Золото\nприманка", "hotkey": "G"},
		{"type": Stimulus.StimulusType.BOUNTY, "label": "Награда", "hotkey": "T"},
		{"type": Stimulus.StimulusType.EXPLORE, "label": "Разведка", "hotkey": "E"},
		{"type": Stimulus.StimulusType.VILLAGE_RAID, "label": "Разорить\nдеревню", "hotkey": "F"},
	]

func _action_tooltip(d: Dictionary) -> String:
	var txt: String = str(d.get("label", "")).replace("\n", " ")
	var hk: String = str(d.get("hotkey", ""))
	if hk != "":
		txt += " (" + hk + ")"
	if int(d.get("type", -1)) == int(Stimulus.StimulusType.VILLAGE_RAID):
		txt += " — наведи мышь на деревню на карте"
	return txt

func _build_action_bar() -> void:
	var defs: Array = _action_defs()
	var n: int = defs.size()
	var gap: float = 4.0 if n > 6 else 5.0
	# 7 кнопок в центральной зоне между колонками (x≈322..970): 86 px + 4 px зазор.
	var max_total: float = 628.0
	var btn_w: float = floorf(minf(101.0, (max_total - gap * float(maxi(0, n - 1))) / float(maxi(1, n))))
	var btn_h: float = 69.0
	var total_w: float = float(n) * btn_w + float(maxi(0, n - 1)) * gap
	# Визуально панель действий уменьшена на 20% и прижата к низу.
	var vis_btn_w: float = btn_w * UI_SCALE
	var vis_gap: float = gap * UI_SCALE
	var vis_total_w: float = total_w * UI_SCALE
	var start_x: float = (1280.0 - vis_total_w) * 0.5
	var y: float = Panels.FIELD.end.y + 4.0
	for i in range(n):
		var d: Dictionary = defs[i]
		var type_id: int = int(d["type"])
		var btn := Button.new()
		btn.position = Vector2(start_x + float(i) * (vis_btn_w + vis_gap), y)
		btn.size = Vector2(btn_w, btn_h)
		btn.scale = Vector2.ONE * UI_SCALE
		btn.pivot_offset = Vector2.ZERO
		btn.text = ""
		UI.button(btn, 13)
		btn.focus_mode = Control.FOCUS_NONE
		btn.tooltip_text = _action_tooltip(d)
		btn.pressed.connect(_on_action_button.bind(type_id))
		add_child(btn)
		_action_buttons[type_id] = btn
		var icon := AtlasTexture.new()
		icon.atlas = ACTION_ICONS
		var cell := ACTION_ICONS.get_height()
		icon.region = Rect2(i * cell, 0, cell, cell)
		icon.filter_clip = true
		var image := _icon_rect(btn, icon, (btn_w - 36.0) * 0.5, 1.0, 36.0, 36.0)
		_action_icons[type_id] = image
		image.pivot_offset = image.size * 0.5
		btn.mouse_entered.connect(_animate_action.bind(image, 1.12))
		btn.mouse_exited.connect(_animate_action.bind(image, 1.0))
		var label_text: String = str(d["label"])
		var label_fs: int = 9 if label_text.contains("\n") else 10
		_label(btn, label_text, 2, 37, btn_w - 4, btn_h - 39, label_fs, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		var hk := Label.new()
		hk.text = str(d["hotkey"])
		hk.position = Vector2(btn_w - 24, 3)
		hk.size = Vector2(21, 21)
		hk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hk.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.EDGE, 5))
		hk.add_theme_font_size_override("font_size", 10)
		hk.add_theme_color_override("font_color", UI.GOLD)
		btn.add_child(hk)
		_action_cd_labels[type_id] = _label(btn, "", 5, 3, 38, 18, 9, UI.GOLD)

func _build_hint() -> void:
	var hint_w: float = 632.0 * UI_SCALE
	_label(self, "ПКМ — цель · Tab — панели · H/B/V/G/T/E/F — действия · U/Z — окна", (1280.0 - hint_w) * 0.5, Panels.FIELD.end.y + 60.0, hint_w, 18.0 * UI_SCALE, 8, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------
# Модальные панели (лазарет, улучшения, статус)
# ---------------------------------------------------------------------------

func _build_upgrades_panel() -> void:
	upgrades_panel = PanelContainer.new()
	upgrades_panel.name = "UpgradesPanel"
	upgrades_panel.set_anchors_preset(Control.PRESET_CENTER)
	upgrades_panel.offset_left = -310
	upgrades_panel.offset_top = -205
	upgrades_panel.offset_right = 310
	upgrades_panel.offset_bottom = 205
	upgrades_panel.add_theme_stylebox_override("panel", UI.panel(16))
	upgrades_panel.scale = Vector2.ONE * UI_SCALE
	upgrades_panel.pivot_offset = Vector2(310, 205)
	upgrades_panel.visible = false
	add_child(upgrades_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	upgrades_panel.add_child(v)
	var title := _label(v, "Прокачка короля (U — закрыть)", 0, 0, 560, 24, 16, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	title.custom_minimum_size = Vector2(0, 24)
	upgrades_list = VBoxContainer.new()
	upgrades_list.add_theme_constant_override("separation", 12)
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
	revive_panel.add_theme_stylebox_override("panel", UI.panel(16))
	revive_panel.scale = Vector2.ONE * UI_SCALE
	revive_panel.pivot_offset = Vector2(325, 240)
	revive_panel.visible = false
	add_child(revive_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	revive_panel.add_child(v)
	var title := _label(v, "Лазарет: оживление павших (Z — закрыть)", 0, 0, 590, 24, 16, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	title.custom_minimum_size = Vector2(0, 24)
	var hint := _label(v, "Цена растёт с уровнем и талантами; возвращаются вещи, личное золото, камни и таланты.", 0, 0, 590, 20, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, false)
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
	revive_info.add_theme_color_override("font_color", UI.GOLD)
	revive_list.add_child(revive_info)
	revive_empty.add_theme_font_size_override("font_size", 12)
	revive_empty.add_theme_color_override("font_color", UI.MUTED)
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
	_status_panel.add_theme_stylebox_override("panel", UI.panel(18))
	_status_panel.scale = Vector2.ONE * UI_SCALE
	_status_panel.pivot_offset = Vector2(280, 70)
	_status_panel.visible = false
	add_child(_status_panel)
	status_label = _label(_status_panel, "", 0, 0, 520, 100, 18, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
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
	_carriers_bar.set_values(float(carrier_now), float(maxi(1, carrier_max)))
	_king_hp_label.text = "Король: %d/%d" % [int(king.hp), int(king.max_hp)]
	_king_hp_bar.set_values(float(king.hp), float(maxi(1, int(king.max_hp))))
	_avg_mot_label.text = "Мотивация: %d%%" % int(round(avg_mot))
	_avg_mot_bar.set_values(avg_mot, 100.0)
	_pressure_label.text = "Давление: %d" % int(main.world_pressure_level)
	_anger_bar.set_values(float(main.human_anger), float(main.HUMAN_ANGER_MAX))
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
	var bg: Color = Color("194339")
	var border: Color = UI.MINT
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
	_anger_badge.add_theme_stylebox_override("normal", UI.box(bg, border, 12))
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
	add_event("H/B/V/G/T/E/F — стимулы и награды (V — флаг сбора)")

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

func trigger_village_raid_at(pos: Vector2) -> void:
	if main == null or not main.is_sim_active():
		return
	_trigger_village_raid_at(pos)

func _find_village_for_raid(pos: Vector2, radius: float = 120.0) -> Node:
	if main == null:
		return null
	if main.has_method("_find_village_near_point"):
		return main._find_village_near_point(pos, radius)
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

func _animate_action(icon: TextureRect, factor: float) -> void:
	var tween := icon.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(icon, "scale", Vector2.ONE * factor, 0.12)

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
		label.add_theme_color_override("font_color", UI.TEXT if ready else UI.MUTED)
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
	label.add_theme_color_override("font_color", UI.TEXT)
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
		"raid_village":"Идёт грабить деревню","loot":"Грабит деревню","loot_abort":"Бросил грабёж","collect_flag":"Идёт к флагу сбора",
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
		"lair_bounty":"награда за логово","defend_lair":"защита логова","lair_destroyed":"логова разрушено","king_moving":"король движется","archer_seek_shield":"лучнику нужна защита","drum_support":"подбадривает воина","pack_follow":"держится вместе с группой","utility":"по полезности",
		"collection_flag":"флаг сбора","flag_muster":"сбор у флага","flag_dangerous":"флаг в опасном месте","flag_unsafe_self":"опасно идти к флагу","flag_unsafe_goal":"цель сбора опасна","no_safe_route":"нет безопасного пути к флагу","arrive_unsafe_or_lost":"сбор прерван опасностью","flag_unsafe_start":"старт к флагу опасен","flag_not_free":"занят переноской или боем","stones_taken":"камни подобраны"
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

func _stimulus_name_ru(t: int) -> String:
	return _ru_stim_name(t)

func _target_label(target: String) -> String:
	if main.debug_draw:
		return target
	var parts := target.split(":", true, 2)
	if parts.size() == 3:
		match parts[0]:
			"stim": return _ru_stim_name(int(parts[1]))
			"enemy": return "Противник"
			"lair": return parts[2]
	return "" if target.begins_with("@") else target

func update_goblin_info() -> void:
	if main == null or goblin_info_label == null or not panels.bodies.inspector.visible:
		return
	var selected := is_instance_valid(main.selected_goblin)
	_inspector_details.visible = selected
	_inspector_help.visible = not selected
	if not selected:
		goblin_info_label.text = ""
		return
	var g = main.selected_goblin
	var type_id: int = int(g.goblin_type) if "goblin_type" in g else 0
	var role: String = _goblin_type_ru(type_id)
	var pg: int = int(g.personal_gold) if "personal_gold" in g else 0
	var pers := str(g.personality) if "personality" in g else "normal"
	var pers_ru: String = str({"brave":"Храбрый","greedy":"Жадный","coward":"Трусливый"}.get(pers, "Обычный"))
	var why := _ru_action(str(g._last_logged_action)) if "_last_logged_action" in g else ""
	var why_reason := _ru_reason(str(g._last_logged_reason)) if "_last_logged_reason" in g else ""
	var why_target := _target_label(str(g._last_logged_target)) if "_last_logged_target" in g else ""
	var why_cands := ""
	if main.debug_draw and "_last_candidates_summary" in g:
		why_cands = str(g._last_candidates_summary)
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
	_insp_hp_bar.set_values(float(g.hp), float(maxi(1, int(g.max_hp))))
	_insp_mot_value.text = "%d%%" % int(g.carry_motivation)
	_insp_mot_bar.set_values(float(g.carry_motivation), 100.0)

	var lines: Array[String] = []
	lines.append(why if why != "" else "Ожидание")
	if why_reason != "":
		lines.append("Причина: " + why_reason)
	if why_target != "":
		lines.append("Цель: " + why_target)
	if why_cands != "":
		lines.append("Почему не другое: " + why_cands)
	if status_extra != "":
		lines.append(status_extra)
	lines.append("")
	lines.append("%s · %s" % [role, pers_ru])
	lines.append("Сила %d · Ловкость %d · Броня %d" % [int(g.strength), int(g.agility), eff_armor])
	lines.append("Опыт %d/%d · Урон %d · Скор %d" % [int(g.exp_points), int(g.exp_to_next), int(g.attack_damage), int(g.move_speed)])
	lines.append("Камни %d · Золото %d" % [int(g.stones), pg])
	lines.append("Аппетит: ×%.2f · еда +%d · мясо +%d..+%d" % [MeatDropsScript.appetite_mult(g_lvl), ration_gain, small_gain, large_gain])
	lines.append("Таланты: " + talents_txt)
	if dev_txt != "":
		lines.append("")
		lines.append(dev_txt)
	if not main.debug_draw:
		lines.append("\nF3 · Подробности выбора действия")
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
