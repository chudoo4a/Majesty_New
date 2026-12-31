extends CanvasLayer
## Игровой интерфейс.
## Верхняя панель ресурсов, левая колонка (отряд/цели/поход/карта),
## правый инспектор и лента событий, нижняя панель действий.
## Публичные поля и методы сохранены для main.gd и тестов.

signal layout_changed

const Stimulus = preload("res://scripts/stimulus.gd")
const Goblin = preload("res://scripts/goblin.gd")
const CampaignScript = preload("res://scripts/campaign.gd")
const MeatDropsScript = preload("res://scripts/meat_drops.gd")
const HudBarScript = preload("res://scripts/hud_bar.gd")
const HudRouteScript = preload("res://scripts/hud_route.gd")
const HudMinimapScript = preload("res://scripts/hud_minimap.gd")
const HudResizeHandleScript = preload("res://scripts/hud_resize_handle.gd")

const Panels = preload("res://scripts/hud_panels.gd")
var panels := Panels.new()
const UI_SCALE := 0.8
const BASE_VIEW := Vector2(1280, 720)
const TOP_BAR_H := 78.0 * UI_SCALE
const BOTTOM_BAR_H := 94.0 * UI_SCALE
const SIDE_MARGIN := 8.0
const PANEL_GAP := 4.8
const MAP_BOTTOM_MARGIN := 4.0
const MODAL_UPGRADES_SIZE := Vector2(620, 480)
const MODAL_REVIVE_SIZE := Vector2(650, 480)
const MODAL_STATUS_SIZE := Vector2(560, 140)
const EVENT_ROWS := 16
const EVENT_ROW_H := 28.0
const SKIN := "res://assets/ui/skin/"
const ACTION_ICONS := preload("res://assets/ui/royal/actions.svg")

const UI = preload("res://scripts/ui_style.gd")
const SkillTreeViewScript = preload("res://scripts/skill_tree_view.gd")
const TalentTreesScript = preload("res://scripts/talent_trees.gd")
const CampShopScript = preload("res://scripts/camp_shop.gd")
const InventoryScript = preload("res://scripts/inventory.gd")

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
var trade_panel: PanelContainer = null
var trade_text: RichTextLabel = null
var trade_hint: Label = null
var skill_tree_panel: PanelContainer = null
var skill_tree_title: Label = null
var skill_tree_points: Label = null
var skill_tree_list: VBoxContainer = null
var skill_tree_view = null
var skill_tree_detail_title: Label = null
var skill_tree_detail_desc: Label = null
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
var _pressure_bar = null
var _carriers_bar = null
var _king_hp_bar = null
var _avg_mot_bar = null
var _anger_bar = null
var _anger_badge: Label = null
var _anger_title: Label = null
var _anger_ticks: Array = []
var _top_bar: Panel = null
var _backdrop_bg: ColorRect = null
var _top_strip: ColorRect = null
var _bottom_strip: Panel = null
var _hint_label: Label = null
var _pause_banner: Label = null

# Адаптивная раскладка и изменение размеров окон.
var view_size := BASE_VIEW
var _panel_title_labels: Dictionary = {}
var _panel_grips: Dictionary = {}
var _grip_layer: Control = null
var _events_custom := false
var _map_bottom_margin := MAP_BOTTOM_MARGIN
var _squad_tiles: Array = []
var _squad_revive_btn: Button = null
var _squad_upgrade_btn: Button = null
var _goal_titles: Array = []
var _goal_subs: Array = []
var _goal_badges: Array = []
var _goal_diamonds: Array = []
var _route_start_label: Label = null
var _route_finish_label: Label = null
var _map_caption: Label = null
var _insp_hp_caption: Label = null
var _insp_mot_caption: Label = null
var _insp_sep: ColorRect = null
var _insp_scroll: ScrollContainer = null
var _insp_help_title: Label = null
var _insp_help_sub: Label = null
var _insp_help_hint: Label = null
var _insp_help_vals: Array = []
var _event_dots: Array = []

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
var _upgrade_pressure := -1
var _upgrades_patent_header: Label = null
# Карточка снаряжения и зелий в инспекторе.
var _insp_tab_overview: Button = null
var _insp_tab_items: Button = null
var _insp_items_scroll: ScrollContainer = null
var _insp_active_tab: String = "overview"
var _insp_loadout: Control = null
var _loadout_item_cells: Array[Dictionary] = []
var _loadout_potion_cells: Array[Dictionary] = []
var _loadout_gold_label: Label = null
var _loadout_potions_header: Label = null
var _loadout_effects_label: Label = null
var _debug_controls: Control

# Панель действий.
var _action_icons: Dictionary = {}
var _action_buttons: Dictionary = {}
var _action_cd_labels: Dictionary = {}
var _last_map_mouse: Vector2 = Vector2.ZERO
var _armed_action_type: int = -1
var _cursor_textures: Dictionary = {}

func setup(main_ref) -> void:
	main = main_ref
	name = "HUD"
	view_size = _visible_viewport_size()
	panels.set_view_size(view_size)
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
	_build_pause_banner()
	_build_upgrades_panel()
	_build_revive_panel()
	_build_trade_panel()
	_build_skill_tree_panel()
	_build_status_panel()
	_build_resize_grips()
	_apply_responsive_layout()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	if main.input_controller != null:
		main.input_controller.play_area = panels.map_area()

# ---------------------------------------------------------------------------
# Адаптивная раскладка
# ---------------------------------------------------------------------------

func _visible_viewport_size() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var rect_size: Vector2 = vp.get_visible_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			return rect_size
	return BASE_VIEW

func _field_top() -> float:
	return TOP_BAR_H

func _field_bottom() -> float:
	return view_size.y - BOTTOM_BAR_H

func _field_rect() -> Rect2:
	return Rect2(0.0, TOP_BAR_H, view_size.x, maxf(0.0, view_size.y - TOP_BAR_H - BOTTOM_BAR_H))

func _panel_visual_rect(panel: Control) -> Rect2:
	return Rect2(panel.position, panel.size * panel.scale)

func _on_viewport_size_changed() -> void:
	var next_size := _visible_viewport_size()
	if next_size.is_equal_approx(view_size):
		return
	view_size = next_size
	_apply_responsive_layout()
	if main != null and main.input_controller != null:
		main.input_controller.play_area = panels.map_area()
		main.input_controller.layout_changed()

func _apply_responsive_layout() -> void:
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return
	panels.set_view_size(view_size)
	if _grip_layer != null:
		_grip_layer.size = view_size
	if _backdrop_bg != null:
		_backdrop_bg.size = view_size
	if _top_strip != null:
		_top_strip.position = Vector2.ZERO
		_top_strip.size = Vector2(view_size.x, TOP_BAR_H)
	if _bottom_strip != null:
		_bottom_strip.position = Vector2(0.0, view_size.y - BOTTOM_BAR_H)
		_bottom_strip.size = Vector2(view_size.x, BOTTOM_BAR_H)
	_layout_top_bar()
	_layout_side_panels()
	_layout_action_bar()
	_layout_hint()
	_layout_modals()
	panels.refresh_tabs()
	_sync_grips()
	layout_changed.emit()

func _layout_top_bar() -> void:
	if _top_bar == null:
		return
	var sx: float = 1.0 / UI_SCALE
	_top_bar.size = Vector2(view_size.x * sx, 78.0)
	# Блок «Злость людей» прижат к правому краю, ресурсы — к левому.
	var margin_right: float = 36.8
	var badge_vis_w: float = 104.0 * UI_SCALE
	var badge_x_vis: float = view_size.x - margin_right - badge_vis_w
	var gap_vis: float = 24.0
	var bar_vis_w: float = 250.0 * UI_SCALE
	var bar_x_vis: float = badge_x_vis - gap_vis - bar_vis_w
	if _anger_title != null:
		_anger_title.position.x = bar_x_vis * sx
	if _anger_bar != null:
		_anger_bar.position.x = bar_x_vis * sx
	if _anger_badge != null:
		_anger_badge.position.x = badge_x_vis * sx
	var ratios: Array[float] = [0.4, 0.7, 1.0]
	for i in range(mini(_anger_ticks.size(), ratios.size())):
		var tick := _anger_ticks[i] as Label
		if tick == null:
			continue
		var center_vis: float = bar_x_vis + bar_vis_w * ratios[i]
		tick.position.x = center_vis / UI_SCALE - tick.size.x * 0.5

func _layout_side_panels() -> void:
	var top: float = _field_top()
	var bottom: float = _field_bottom()
	# Левая колонка: «Отряд», «Окрестности», «Поход» стопкой от верхнего края.
	var y: float = top + 8.0
	var gaps := {"squad": 4.8, "goals": 1.6}
	for id in ["squad", "goals", "route"]:
		var p: Control = panels.bodies[id]
		p.position = Vector2(SIDE_MARGIN, y)
		y = p.position.y + p.size.y * p.scale.y + float(gaps.get(id, 4.8))
	# «Карта» с мини-картой прижата к левому нижнему углу.
	var map_panel: Control = panels.bodies.map
	map_panel.position = Vector2(SIDE_MARGIN, view_size.y - _map_bottom_margin - map_panel.size.y * map_panel.scale.y)
	# «Инспектор» — правый верхний угол.
	var insp: Control = panels.bodies.inspector
	insp.position = Vector2(view_size.x - SIDE_MARGIN - insp.size.x * insp.scale.x, top + 8.0)
	# «События» — от нижнего уровня «Инспектора» до начала нижней панели.
	_layout_events_rect()
	for id in panels.bodies:
		_layout_side_content(id)

func _layout_events_rect() -> void:
	var insp: Control = panels.bodies.inspector
	var ev: Control = panels.bodies.events
	var insp_rect := _panel_visual_rect(insp)
	var ev_w: float = ev.size.x * ev.scale.x
	var ev_top: float = insp_rect.end.y
	var target_bottom: float = _field_bottom()
	if not _events_custom:
		ev.position = Vector2(view_size.x - SIDE_MARGIN - ev_w, ev_top)
		var h: float = maxf(60.0, target_bottom - ev_top)
		ev.size.y = h / ev.scale.y
	else:
		var h: float = clampf(ev.size.y * ev.scale.y, 60.0, maxf(60.0, target_bottom - ev_top))
		ev.position = Vector2(view_size.x - SIDE_MARGIN - ev_w, ev_top)
		ev.size.y = h / ev.scale.y

func _layout_action_bar() -> void:
	if _action_buttons.is_empty():
		return
	var defs: Array = _action_defs()
	var n: int = defs.size()
	var first_btn: Control = _action_buttons.values()[0]
	var btn_w: float = first_btn.size.x
	var vis_btn_w: float = btn_w * UI_SCALE
	var gap: float = 4.0 if n > 6 else 5.0
	var vis_gap: float = gap * UI_SCALE
	var vis_total_w: float = float(n) * vis_btn_w + float(maxi(0, n - 1)) * vis_gap
	var start_x: float = (view_size.x - vis_total_w) * 0.5
	var y: float = _field_bottom() + 4.0
	for i in range(n):
		var type_id: int = int(defs[i]["type"])
		if _action_buttons.has(type_id):
			var btn: Control = _action_buttons[type_id]
			btn.position = Vector2(start_x + float(i) * (vis_btn_w + vis_gap), y)

func _layout_hint() -> void:
	if _hint_label == null:
		return
	var hint_w: float = 632.0 * UI_SCALE
	_hint_label.position = Vector2((view_size.x - hint_w) * 0.5, _field_bottom() + 60.0)
	_hint_label.size = Vector2(hint_w, 18.0 * UI_SCALE)

func _center_modal(panel: Control) -> void:
	if panel == null:
		return
	panel.position = (view_size - panel.size * panel.scale) * 0.5

func _layout_modals() -> void:
	_center_modal(upgrades_panel)
	_center_modal(revive_panel)
	_center_modal(trade_panel)
	_center_modal(skill_tree_panel)
	_center_modal(_status_panel)
	if _pause_banner != null:
		var bw: float = 420.0
		_pause_banner.position = Vector2((view_size.x - bw) * 0.5, 106.0)
		_pause_banner.size = Vector2(bw, 62.0)

func _build_pause_banner() -> void:
	_pause_banner = Label.new()
	_pause_banner.name = "PauseBanner"
	_pause_banner.text = "ПАУЗА  ·  P — продолжить\nМожно смотреть меню, вешать награды и покупать улучшения"
	_pause_banner.position = Vector2((view_size.x - 420.0) * 0.5, 106.0)
	_pause_banner.size = Vector2(420.0, 62.0)
	_pause_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pause_banner.add_theme_font_size_override("font_size", 15)
	_pause_banner.add_theme_color_override("font_color", UI.GOLD)
	_pause_banner.add_theme_stylebox_override("normal", UI.box(Color(0.06, 0.10, 0.09, 0.92), UI.GOLD, 10))
	_pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_banner.visible = false
	add_child(_pause_banner)

func set_pause_active(active: bool) -> void:
	if _pause_banner == null:
		return
	_pause_banner.visible = active
	if active:
		_layout_modals()

func _on_panel_rect_changed(id: String) -> void:
	# Боковые панели остаются привязаны к своим краям экрана:
	# левые — к левому, правые — к правому.
	if panels.bodies.has(id):
		var p: Control = panels.bodies[id]
		var rect := _panel_visual_rect(p)
		if id in ["squad", "goals", "route", "map"]:
			if not is_equal_approx(rect.position.x, SIDE_MARGIN):
				p.position.x = SIDE_MARGIN
		elif id in ["inspector", "events"]:
			var want_x: float = view_size.x - SIDE_MARGIN - rect.size.x
			if not is_equal_approx(rect.position.x, want_x):
				p.position.x = want_x
	if id == "map":
		var map_rect := _panel_visual_rect(panels.bodies.map)
		_map_bottom_margin = view_size.y - map_rect.end.y
	elif id == "events":
		_events_custom = true
	elif id == "inspector":
		_layout_events_rect()
		_layout_side_content("events")
	_layout_side_content(id)
	_sync_grips()
	if main != null and main.input_controller != null:
		main.input_controller.play_area = panels.map_area()
		main.input_controller.layout_changed()

func _layout_side_content(id: String) -> void:
	if not panels.bodies.has(id):
		return
	var bg: Panel = panels.bodies[id]
	var header := bg.get_node_or_null("Collapse") as Control
	if header != null:
		# Оставляем справа место под уголок изменения размера.
		header.size.x = maxf(40.0, bg.size.x - 26.0)
	var title := _panel_title_labels.get(id) as Label
	if title != null:
		title.size.x = maxf(40.0, bg.size.x - 70.0)
	match id:
		"squad": _layout_squad_content(bg)
		"goals": _layout_goals_content(bg)
		"route": _layout_route_content(bg)
		"map": _layout_map_content(bg)
		"inspector": _layout_inspector_content(bg)
		"events": _layout_events_content(bg)

func _layout_squad_content(bg: Panel) -> void:
	var w: float = bg.size.x
	var h: float = bg.size.y
	for lbl in [_squad_summary_1, _squad_summary_2, _squad_summary_3]:
		if lbl != null:
			(lbl as Label).size.x = maxf(40.0, w - 30.0)
	for i in range(_squad_tiles.size()):
		var tile := _squad_tiles[i] as Control
		if tile != null:
			tile.position = Vector2(16.0 + float(i) * 46.0, 84.0)
	if _squad_revive_btn != null and _squad_upgrade_btn != null:
		var inner: float = maxf(80.0, w - 32.0)
		var bw: float = maxf(38.0, (inner - 8.0) * 0.5)
		var by: float = maxf(110.0, h - 60.0)
		_squad_revive_btn.position = Vector2(16.0, by)
		_squad_revive_btn.size = Vector2(bw, 48.0)
		_squad_upgrade_btn.position = Vector2(16.0 + bw + 8.0, by)
		_squad_upgrade_btn.size = Vector2(bw, 48.0)

func _layout_goals_content(bg: Panel) -> void:
	var w: float = bg.size.x
	var h: float = bg.size.y
	var step: float = maxf(38.0, (h - 46.0) / 3.0)
	for i in range(3):
		var row_y: float = 34.0 + float(i) * step
		if i < _goal_diamonds.size():
			var diamond := _goal_diamonds[i] as Label
			if diamond != null:
				diamond.position = Vector2(16.0, row_y + 2.0)
		var badge: Control = null
		if i < _goal_badges.size():
			badge = _goal_badges[i] as Control
		if badge != null:
			badge.position = Vector2(maxf(40.0, w - 42.0), row_y + 4.0)
		var title: Label = null
		var sub: Label = null
		if i < _goal_titles.size():
			title = _goal_titles[i] as Label
		if i < _goal_subs.size():
			sub = _goal_subs[i] as Label
		var text_w: float = maxf(40.0, w - 38.0 - 58.0)
		if title != null:
			title.position = Vector2(38.0, row_y)
			title.size = Vector2(text_w, 21.0)
		if sub != null:
			sub.position = Vector2(38.0, row_y + 20.0)
			sub.size = Vector2(text_w, 19.0)

func _layout_route_content(bg: Panel) -> void:
	var w: float = bg.size.x
	var h: float = bg.size.y
	var row_y: float = maxf(8.0, h - 49.0)
	if _route_start_label != null:
		_route_start_label.position = Vector2(14.0, row_y)
	if _route_finish_label != null:
		_route_finish_label.position = Vector2(maxf(100.0, w - 72.0), row_y)
	if _campaign_route != null:
		_campaign_route.position = Vector2(66.0, row_y + 4.0)
		_campaign_route.size = Vector2(maxf(30.0, w - 132.0), 17.0)
	if _campaign_dist != null:
		_campaign_dist.position = Vector2(0.0, maxf(34.0, h - 30.0))
		_campaign_dist.size = Vector2(w, 18.0)

func _layout_map_content(bg: Panel) -> void:
	var w: float = bg.size.x
	var h: float = bg.size.y
	if _map_caption != null:
		_map_caption.position = Vector2(maxf(90.0, w - 194.0), 7.0)
		_map_caption.size = Vector2(148.0, 21.0)
	if _minimap != null:
		_minimap.position = Vector2(14.0, 30.0)
		var bottom_pad: float = 70.0 if (main != null and main.debug_draw) else 44.0
		_minimap.size = Vector2(maxf(40.0, w - 28.0), maxf(24.0, h - bottom_pad))
	if _debug_controls != null:
		_debug_controls.position = Vector2(0.0, maxf(0.0, h - 152.0))
		_debug_controls.size = Vector2(w, 152.0)

func _layout_inspector_content(bg: Panel) -> void:
	var w: float = bg.size.x
	var h: float = bg.size.y
	var text_w: float = maxf(40.0, w - 86.0 - 8.0)
	if _insp_name != null:
		_insp_name.position = Vector2(86.0, 34.0)
		_insp_name.size = Vector2(text_w, 25.0)
	if _insp_sub != null:
		_insp_sub.position = Vector2(86.0, 58.0)
		_insp_sub.size = Vector2(text_w, 20.0)
	var val_x: float = maxf(120.0, w - 16.0 - 80.0)
	var caption_w: float = maxf(50.0, w - 38.0 - 16.0 - 80.0 - 8.0)
	if _insp_hp_caption != null:
		_insp_hp_caption.position = Vector2(38.0, 97.0)
		_insp_hp_caption.size = Vector2(caption_w, 21.0)
	if _insp_hp_value != null:
		_insp_hp_value.position = Vector2(val_x, 97.0)
		_insp_hp_value.size = Vector2(80.0, 21.0)
	if _insp_mot_caption != null:
		_insp_mot_caption.position = Vector2(38.0, 138.0)
		_insp_mot_caption.size = Vector2(caption_w, 21.0)
	if _insp_mot_value != null:
		_insp_mot_value.position = Vector2(val_x, 138.0)
		_insp_mot_value.size = Vector2(80.0, 21.0)
	var bar_w: float = maxf(40.0, w - 38.0 - 16.0)
	if _insp_hp_bar != null:
		_insp_hp_bar.position = Vector2(38.0, 122.0)
		_insp_hp_bar.size = Vector2(bar_w, 7.0)
	if _insp_mot_bar != null:
		_insp_mot_bar.position = Vector2(38.0, 163.0)
		_insp_mot_bar.size = Vector2(bar_w, 7.0)
	if _insp_sep != null:
		_insp_sep.size = Vector2(maxf(40.0, w - 32.0), 1.0)
	var content_y: float = 235.0
	var content_h: float = maxf(60.0, h - 245.0)
	if _insp_tab_overview != null:
		_insp_tab_overview.position = Vector2(16.0, 188.0)
		_insp_tab_overview.size = Vector2(72.0, 24.0)
	if _insp_tab_items != null:
		_insp_tab_items.position = Vector2(92.0, 188.0)
		_insp_tab_items.size = Vector2(72.0, 24.0)
	if _loadout_gold_label != null:
		_loadout_gold_label.position = Vector2(maxf(166.0, w - 136.0), 188.0)
		_loadout_gold_label.size = Vector2(120.0, 24.0)
	if _loadout_effects_label != null:
		_loadout_effects_label.position = Vector2(16.0, 215.0)
		_loadout_effects_label.size = Vector2(maxf(60.0, w - 32.0), 17.0)
	if _insp_scroll != null:
		_insp_scroll.position = Vector2(14.0, content_y)
		_insp_scroll.size = Vector2(maxf(40.0, w - 28.0), content_h)
		if goblin_info_label != null:
			goblin_info_label.custom_minimum_size.x = maxf(40.0, _insp_scroll.size.x - 18.0)
	if _insp_items_scroll != null:
		_insp_items_scroll.position = Vector2(14.0, content_y)
		_insp_items_scroll.size = Vector2(maxf(40.0, w - 28.0), content_h)
	if _insp_loadout != null:
		var row_w: float = maxf(150.0, w - 64.0)
		var load_w: float = maxf(170.0, w - 40.0)
		_insp_loadout.position = Vector2.ZERO
		_insp_loadout.custom_minimum_size = Vector2(load_w, 221.0)
		_insp_loadout.size = Vector2(load_w, maxf(221.0, content_h - 8.0))
		for i in range(_loadout_item_cells.size()):
			var cell: Dictionary = _loadout_item_cells[i]
			var pnl: Panel = cell["panel"]
			pnl.position = Vector2(12.0, 15.0 + float(i) * 36.0)
			pnl.size = Vector2(row_w, 34.0)
			(cell["icon"] as TextureRect).position = Vector2(4.0, 4.0)
			(cell["icon"] as TextureRect).size = Vector2(26.0, 26.0)
			var nm: Label = cell["name"]
			nm.position = Vector2(34.0, 2.0)
			nm.size = Vector2(maxf(50.0, row_w - 54.0 - 40.0), 16.0)
			nm.add_theme_font_size_override("font_size", 12 if row_w >= 190.0 else 11)
			var cap: Label = cell["caption"]
			cap.position = Vector2(row_w - 52.0, 2.0)
			cap.size = Vector2(48.0, 16.0)
			var bn: Label = cell["bonus"]
			bn.position = Vector2(34.0, 18.0)
			bn.size = Vector2(maxf(50.0, row_w - 38.0), 14.0)
			bn.add_theme_font_size_override("font_size", 11 if row_w >= 190.0 else 10)
		if _loadout_potions_header != null:
			_loadout_potions_header.position = Vector2(12.0, 125.0)
			_loadout_potions_header.size = Vector2(row_w, 13.0)
		for i in range(_loadout_potion_cells.size()):
			var pcell: Dictionary = _loadout_potion_cells[i]
			var prow: Panel = pcell["panel"]
			prow.position = Vector2(12.0, 140.0 + float(i) * 27.0)
			prow.size = Vector2(row_w, 25.0)
			(pcell["icon"] as TextureRect).position = Vector2(4.0, 3.0)
			(pcell["icon"] as TextureRect).size = Vector2(19.0, 19.0)
			var pnm: Label = pcell["name"]
			pnm.position = Vector2(27.0, 3.0)
			pnm.size = Vector2(maxf(50.0, row_w - 27.0 - 88.0), 19.0)
			var pst: Label = pcell["count"]
			pst.position = Vector2(row_w - 86.0, 3.0)
			pst.size = Vector2(82.0, 19.0)
	if _insp_help_title != null:
		_insp_help_title.position = Vector2(80.0, 41.0)
		_insp_help_title.size = Vector2(maxf(40.0, w - 80.0 - 8.0), 25.0)
	if _insp_help_sub != null:
		_insp_help_sub.position = Vector2(80.0, 67.0)
		_insp_help_sub.size = Vector2(maxf(40.0, w - 80.0 - 8.0), 21.0)
	if _insp_help_hint != null:
		_insp_help_hint.position = Vector2(16.0, 103.0)
		_insp_help_hint.size = Vector2(maxf(40.0, w - 32.0), 74.0)
	for val in _insp_help_vals:
		if val is Label:
			(val as Label).size = Vector2(maxf(40.0, w - 84.0 - 12.0), 26.0)

func _layout_events_content(bg: Panel) -> void:
	var w: float = bg.size.x
	var h: float = bg.size.y
	var max_rows: int = maxi(1, int(floor((h - 30.0) / EVENT_ROW_H)))
	var first_shown: int = maxi(0, _event_labels.size() - max_rows)
	for i in range(_event_labels.size()):
		var show: bool = i >= first_shown
		var y: float = 30.0 + float(i - first_shown) * EVENT_ROW_H
		if i < _event_dots.size():
			var dot := _event_dots[i] as ColorRect
			dot.position = Vector2(16.0, y + 5.0)
			dot.size = Vector2(3.0, 16.0)
			dot.visible = show
		var lbl := _event_labels[i] as Label
		lbl.position = Vector2(28.0, y)
		lbl.size = Vector2(maxf(40.0, w - 42.0), EVENT_ROW_H - 4.0)
		lbl.visible = show

func _build_resize_grips() -> void:
	_grip_layer = Control.new()
	_grip_layer.name = "ResizeGrips"
	_grip_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grip_layer.size = view_size
	_grip_layer.z_index = 100
	add_child(_grip_layer)
	var min_sizes := {
		"squad": Vector2(225, 150),
		"goals": Vector2(170, 110),
		"route": Vector2(170, 50),
		"map": Vector2(180, 110),
		"inspector": Vector2(250, 340),
		"events": Vector2(170, 80),
	}
	for id in panels.bodies:
		var panel: Control = panels.bodies[id]
		var min_s: Vector2 = min_sizes.get(id, Vector2(160, 90))
		for corner in [0, 1, 2, 3]:
			_add_resize_grip(id, panel, corner, min_s)
	for corner in [0, 1, 2, 3]:
		_add_resize_grip("upgrades", upgrades_panel, corner, Vector2(300, 190))
		_add_resize_grip("revive", revive_panel, corner, Vector2(340, 240))
		_add_resize_grip("skill_tree", skill_tree_panel, corner, Vector2(420, 320))
		_add_resize_grip("status", _status_panel, corner, Vector2(260, 80))

func _add_resize_grip(id: String, panel: Control, corner: int, min_s: Vector2) -> void:
	var handle := HudResizeHandleScript.new()
	handle.configure(id, panel, corner, min_s, view_size, Callable(self, "_on_panel_rect_changed"))
	_grip_layer.add_child(handle)
	if not _panel_grips.has(id):
		_panel_grips[id] = []
	(_panel_grips[id] as Array).append(handle)

func _grip_target(id: String) -> Control:
	if panels.bodies.has(id):
		return panels.bodies[id]
	match id:
		"upgrades": return upgrades_panel
		"revive": return revive_panel
		"skill_tree": return skill_tree_panel
		"status": return _status_panel
	return null

func _grip_bounds(id: String) -> Vector2:
	if id == "inspector":
		return Vector2(view_size.x, maxf(TOP_BAR_H + 180.0, _field_bottom() - 80.0))
	if id == "events":
		return Vector2(view_size.x, _field_bottom())
	return view_size

func _sync_grips() -> void:
	if _grip_layer == null:
		return
	_grip_layer.size = view_size
	for id in _panel_grips:
		var target: Control = _grip_target(id)
		var show: bool = target != null and is_instance_valid(target) and target.visible
		var rect := Rect2()
		if show:
			rect = _panel_visual_rect(target)
		var bounds := _grip_bounds(id)
		for handle_v in _panel_grips[id]:
			var handle := handle_v as Control
			var h := handle as HudResizeHandleScript
			if h == null:
				continue
			h.visible = show
			if not show:
				continue
			h.target = target
			h.bounds_size = bounds
			var size: Vector2 = Vector2(HudResizeHandleScript.GRIP_SIZE, HudResizeHandleScript.GRIP_SIZE)
			var corner: int = h.corner
			if corner == HudResizeHandleScript.CORNER_TL:
				h.position = rect.position
			elif corner == HudResizeHandleScript.CORNER_TR:
				h.position = Vector2(rect.end.x - size.x, rect.position.y)
			elif corner == HudResizeHandleScript.CORNER_BL:
				h.position = Vector2(rect.position.x, rect.end.y - size.y)
			else:
				h.position = rect.end - size
			h.size = size

# ---------------------------------------------------------------------------
# Общие помощники
# ---------------------------------------------------------------------------

func _build_frame() -> void:
	# Частично свёрнутая колонка может открывать край мира за границей карты.
	var backdrop := CanvasLayer.new()
	backdrop.layer = -1
	add_child(backdrop)
	_backdrop_bg = ColorRect.new()
	_backdrop_bg.color = UI.INK
	_backdrop_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_bg.size = view_size
	backdrop.add_child(_backdrop_bg)
	# Верхняя полоса — только перехватчик кликов (фон рисует сама панель TopBar).
	_top_strip = ColorRect.new()
	_top_strip.color = Color(0, 0, 0, 0)
	_top_strip.position = Vector2.ZERO
	_top_strip.size = Vector2(view_size.x, TOP_BAR_H)
	_top_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_top_strip)
	# Нижняя полоса — фон нижней панели, тоже полупрозрачный.
	_bottom_strip = Panel.new()
	_bottom_strip.add_theme_stylebox_override("panel", UI.skin(UI.BANNER, 12, Color(Color.WHITE, UI.SURFACE.a)))
	_bottom_strip.position = Vector2(0.0, view_size.y - BOTTOM_BAR_H)
	_bottom_strip.size = Vector2(view_size.x, BOTTOM_BAR_H)
	_bottom_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bottom_strip)

func _layout_changed() -> void:
	if main.input_controller != null:
		main.input_controller.layout_changed()
	if not panels.bodies.map.visible and main.poi_spawn_mode != "":
		main._set_poi_spawn_mode("")
	_refresh_event_labels()
	refresh_hud()
	update_goblin_info()
	_sync_grips()

func _side_panel(id: String, title: String, rect: Rect2, shrink: bool = true) -> Panel:
	var bg := _panel_bg(rect.position.x, rect.position.y, rect.size.x, rect.size.y, panels)
	bg.name = id + "Panel"
	bg.clip_contents = true
	if shrink:
		bg.scale = Vector2.ONE * UI_SCALE
		bg.pivot_offset = Vector2.ZERO
	panels.register(id, title, bg)
	UI.corners(bg, 30)
	var crest := UI.ornament(bg, UI.CREST, Vector2.ZERO, 54)
	crest.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	var title_label := _label(bg, title.to_upper(), 26, 5, rect.size.x - 70, 22, 15, UI.GOLD)
	UI.heading(title_label)
	_panel_title_labels[id] = title_label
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
	var frame := UI.skin(UI.SIDEBAR, 16) if parent else UI.skin(UI.BANNER, 12)
	if parent:
		frame.texture_margin_top = 28
	frame.modulate_color = Color(Color.WHITE, UI.SURFACE.a)
	bg.add_theme_stylebox_override("panel", frame)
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
	var bg := _panel_bg(0, 0, 1600.0, 78)
	_top_bar = bg
	bg.name = "TopBar"
	bg.scale = Vector2.ONE * UI_SCALE
	bg.pivot_offset = Vector2.ZERO
	var sx: float = 1.0 / UI_SCALE
	UI.corners(bg, 30)
	var crest := UI.ornament(bg, UI.CREST, Vector2.ZERO, 74)
	crest.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	var portrait := Panel.new()
	portrait.add_theme_stylebox_override("panel", UI.box(UI.INK, Color.TRANSPARENT, 33))
	portrait.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.position = Vector2(10, 6)
	portrait.size = Vector2(66, 66)
	bg.add_child(portrait)
	_icon_rect(portrait, _tex(SKIN + "portrait_king.png"), -14, -10, 85, 85)
	UI.ornament(bg, UI.MEDALLION, Vector2(43, 39), 76)
	UI.heading(_label(bg, "КОРОЛЬ ГОБЛИНОВ", 84 * sx, 6, 240, 27, 18, UI.GOLD))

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
	# Прогресс до следующей волны давления — заполняется по мере истечения интервала.
	_pressure_bar = _make_bar(bg, UI.CORAL, 767 * sx, 52, 140, 6)
	_pressure_bar.tooltip_text = "До следующей волны давления"

	_anger_title = _label(bg, "Злость людей", 936 * sx, 10, 180, 22, 14, UI.GOLD)
	_anger_bar = _make_bar(bg, UI.CORAL, 936 * sx, 39, 250, 7)
	_anger_badge = _label(bg, "Спокойно", 1160 * sx, 9, 104, 24, 12, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_anger_ticks.append(_label(bg, "40", 1024 * sx, 49, 24, 16, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_anger_ticks.append(_label(bg, "70", 1099 * sx, 49, 24, 16, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_anger_ticks.append(_label(bg, "100", 1173 * sx, 49, 26, 16, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

# ---------------------------------------------------------------------------
# Левая колонка
# ---------------------------------------------------------------------------

func _build_squad_panel() -> void:
	var bg := _side_panel("squad", "Отряд", Rect2(SIDE_MARGIN, _field_top() + 8.0, 314, 198))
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
		_squad_tiles.append(tile)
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
	_squad_revive_btn = btn_revive

	var btn_up := Button.new()
	btn_up.text = "Улучшения  ·  U"
	btn_up.position = Vector2(160, 138)
	btn_up.size = Vector2(138, 48)
	_style_compact_button(btn_up, 12)
	btn_up.pressed.connect(func(): _on_upgrades_button())
	bg.add_child(btn_up)
	_squad_upgrade_btn = btn_up

func _build_goals_panel() -> void:
	var goals_y: float = _field_top() + 8.0 + 198.0 * UI_SCALE + 4.8
	var bg := _side_panel("goals", "Окрестности", Rect2(SIDE_MARGIN, goals_y, 314, 196))
	var rows_y: Array[float] = [34.0, 86.0, 138.0]
	for i in range(3):
		var y: float = rows_y[i]
		_goal_diamonds.append(_label(bg, "◆", 16, y + 2, 18, 22, 12, UI.CORAL, HORIZONTAL_ALIGNMENT_CENTER))
		_goal_badges.append(_add_round_badge(bg, str(i + 1), 272, y + 4, 24.0))
		if i == 0:
			_goal_village_title = _label(bg, "Деревня людей", 38, y, 224, 21, 13, UI.TEXT)
			_goal_village_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, UI.MUTED)
			_goal_titles.append(_goal_village_title)
			_goal_subs.append(_goal_village_sub)
		elif i == 1:
			_goal_lair_title = _label(bg, "Логова", 38, y, 224, 21, 13, UI.TEXT)
			_goal_lair_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, UI.MUTED)
			_goal_titles.append(_goal_lair_title)
			_goal_subs.append(_goal_lair_sub)
		else:
			_goal_punitive_title = _label(bg, "Карательный отряд", 38, y, 224, 21, 13, UI.TEXT)
			_goal_punitive_sub = _label(bg, "—", 38, y + 20, 224, 19, 11, UI.MUTED)
			_goal_titles.append(_goal_punitive_title)
			_goal_subs.append(_goal_punitive_sub)

func _build_campaign_panel() -> void:
	var route_y: float = _field_top() + 8.0 + (198.0 + 196.0) * UI_SCALE + 4.8 + 1.6
	var bg := _side_panel("route", "Поход", Rect2(SIDE_MARGIN, route_y, 314, 74))
	_route_start_label = _label(bg, "Старт", 14, 25, 52, 20, 12, UI.TEXT)
	_route_finish_label = _label(bg, "Финиш", 242, 25, 58, 20, 12, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_campaign_route = HudRouteScript.new()
	_campaign_route.position = Vector2(66, 29)
	_campaign_route.size = Vector2(174, 17)
	bg.add_child(_campaign_route)
	_campaign_dist = _label(bg, "до финиша: —", 0, 44, 314, 18, 12, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _build_minimap_panel() -> void:
	# Мини-карта — единственная панель, которая не уменьшается.
	var bg := _side_panel("map", "Карта", Rect2(SIDE_MARGIN, 564, 314, 152), false)
	if main.mission != null:
		_map_caption = _label(bg, "◎ Цель вылазки", 120, 7, 148, 21, 12, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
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
	var right_x: float = view_size.x - SIDE_MARGIN - 302.0 * UI_SCALE
	var panel := _side_panel("inspector", "Инспектор", Rect2(right_x, _field_top() + 8.0, 302, 466))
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
	UI.heading(_insp_name)
	_insp_sub = _label(bg, "гоблин не выбран", 86, 58, 198, 20, 12, UI.TEXT)

	_label(bg, "+", 16, 98, 18, 20, 14, UI.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_insp_hp_caption = _label(bg, "Здоровье", 38, 97, 150, 21, 13, UI.TEXT)
	_insp_hp_value = _label(bg, "—", 206, 97, 80, 21, 14, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_hp_bar = _make_bar(bg, UI.MINT, 38, 122, 248, 7)

	_label(bg, "★", 16, 139, 18, 20, 14, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_insp_mot_caption = _label(bg, "Мотивация", 38, 138, 150, 21, 13, UI.TEXT)
	_insp_mot_value = _label(bg, "—", 206, 138, 80, 21, 14, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_insp_mot_bar = _make_bar(bg, UI.GOLD, 38, 163, 248, 7)

	_insp_sep = ColorRect.new()
	_insp_sep.color = UI.EDGE
	_insp_sep.position = Vector2(16, 183)
	_insp_sep.size = Vector2(270, 1)
	_insp_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_insp_sep)

	_build_inspector_tabs(bg)

	_insp_scroll = ScrollContainer.new()
	_insp_scroll.position = Vector2(14, 235)
	_insp_scroll.size = Vector2(274, 221)
	_insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_insp_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bg.add_child(_insp_scroll)
	goblin_info_label = Label.new()
	goblin_info_label.text = ""
	goblin_info_label.custom_minimum_size = Vector2(256, 0)
	goblin_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goblin_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goblin_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goblin_info_label.add_theme_font_size_override("font_size", 13)
	goblin_info_label.add_theme_color_override("font_color", UI.TEXT)
	goblin_info_label.add_theme_constant_override("line_spacing", 2)
	_insp_scroll.add_child(goblin_info_label)

func _build_inspector_tabs(bg: Control) -> void:
	_insp_tab_overview = Button.new()
	_insp_tab_overview.name = "InspTabOverview"
	_insp_tab_overview.text = "Обзор"
	_insp_tab_overview.position = Vector2(16, 188)
	_insp_tab_overview.size = Vector2(72, 24)
	_style_compact_button(_insp_tab_overview, 11)
	_insp_tab_overview.focus_mode = Control.FOCUS_NONE
	_insp_tab_overview.pressed.connect(_set_inspector_tab.bind("overview"))
	bg.add_child(_insp_tab_overview)
	_insp_tab_items = Button.new()
	_insp_tab_items.name = "InspTabItems"
	_insp_tab_items.text = "Вещи"
	_insp_tab_items.position = Vector2(92, 188)
	_insp_tab_items.size = Vector2(72, 24)
	_style_compact_button(_insp_tab_items, 11)
	_insp_tab_items.focus_mode = Control.FOCUS_NONE
	_insp_tab_items.pressed.connect(_set_inspector_tab.bind("items"))
	bg.add_child(_insp_tab_items)
	_loadout_gold_label = _label(bg, "Личное золото: 0", 166, 188, 120, 24, 10, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_loadout_effects_label = _label(bg, "Эффектов нет", 16, 215, 270, 17, 11, UI.MUTED)
	_loadout_effects_label.tooltip_text = "Активные эффекты зелий выбранного гоблина"
	_insp_items_scroll = ScrollContainer.new()
	_insp_items_scroll.name = "InspectorItemsScroll"
	_insp_items_scroll.position = Vector2(14, 235)
	_insp_items_scroll.size = Vector2(274, 221)
	_insp_items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_insp_items_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_insp_items_scroll.visible = false
	bg.add_child(_insp_items_scroll)
	_build_inspector_loadout(_insp_items_scroll)
	_set_inspector_tab("overview")


func _set_inspector_tab(tab: String) -> void:
	if tab != "items":
		tab = "overview"
	_insp_active_tab = tab
	if _insp_scroll != null:
		_insp_scroll.visible = tab == "overview"
	if _insp_items_scroll != null:
		_insp_items_scroll.visible = tab == "items"
	if _insp_tab_overview != null:
		_insp_tab_overview.add_theme_color_override("font_color", UI.GOLD if tab == "overview" else UI.MUTED)
	if _insp_tab_items != null:
		_insp_tab_items.add_theme_color_override("font_color", UI.GOLD if tab == "items" else UI.MUTED)


func _build_inspector_loadout(parent: Control) -> void:
	_insp_loadout = Control.new()
	_insp_loadout.name = "InspectorLoadout"
	_insp_loadout.position = Vector2.ZERO
	_insp_loadout.custom_minimum_size = Vector2(262, 221)
	_insp_loadout.size = Vector2(262, 221)
	_insp_loadout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_insp_loadout)
	_label(_insp_loadout, "СНАРЯЖЕНИЕ", 12, 0, 160, 13, 10, UI.MUTED)
	var slot_caps := ["Пр. рука", "Лев. рука", "Броня"]
	for i in range(3):
		var row := Panel.new()
		row.name = "ItemRow" + str(i)
		row.position = Vector2(12, 15 + i * 36)
		row.size = Vector2(238, 34)
		row.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE, 6))
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		_insp_loadout.add_child(row)
		var icon := _icon_rect(row, null, 4, 4, 26, 26)
		var nm := _label(row, "пусто", 34, 2, 144, 16, 12, UI.TEXT)
		var cap := _label(row, slot_caps[i], 186, 2, 48, 16, 10, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		var bn := _label(row, "—", 34, 18, 198, 14, 11, UI.MUTED)
		_loadout_item_cells.append({"panel": row, "icon": icon, "caption": cap, "name": nm, "bonus": bn})
	_loadout_potions_header = _label(_insp_loadout, "ЗЕЛЬЯ · занято 0/2", 12, 125, 238, 13, 10, UI.MUTED)
	for i in range(3):
		var prow := Panel.new()
		prow.name = "PotionRow" + str(i)
		prow.position = Vector2(12, 140 + i * 27)
		prow.size = Vector2(238, 25)
		prow.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE, 6))
		prow.mouse_filter = Control.MOUSE_FILTER_PASS
		_insp_loadout.add_child(prow)
		var picon := _icon_rect(prow, null, 4, 3, 19, 19)
		var pnm := _label(prow, "Слот " + ["I", "II", "III"][i] + " · пусто", 27, 3, 122, 19, 11, UI.MUTED)
		var pstat := _label(prow, "—", 152, 3, 82, 19, 10, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		_loadout_potion_cells.append({"panel": prow, "icon": picon, "name": pnm, "count": pstat})


func _loadout_item_icon(id: String) -> Texture2D:
	var fname: String = {"sword": "weapon_sword/weapon_sword.png", "shield": "weapon_shield/weapon_shield.png", "bow": "weapon_bow/weapon_bow.png", "sling": "weapon_sling/weapon_sling.png", "yoke": "weapon_yoke/weapon_yoke.png", "pick": "weapon_pick/weapon_pick.png", "drum": "weapon_drum/weapon_drum.png", "armor": "armor/armor.png"}.get(id, "")
	if fname == "":
		return null
	return _tex("res://assets/sprites/items/" + fname)


func _loadout_potion_icon(kind: String) -> Texture2D:
	return _tex("res://assets/sprites/items/potion_%s/potion_%s.png" % [kind, kind])


func _update_inspector_loadout(g: Variant) -> void:
	if _insp_loadout == null or g == null or not is_instance_valid(g):
		return
	if _loadout_gold_label != null:
		_loadout_gold_label.text = "Личное золото: %d" % int(g.personal_gold) if "personal_gold" in g else "Личное золото: 0"
	var gtype: int = int(g.goblin_type) if "goblin_type" in g else 0
	var slot_caps := ["Пр. рука", "Лев. рука", "Броня"]
	# Предметы: правая рука, левая рука, броня.
	for i in range(_loadout_item_cells.size()):
		var slot: String = ["right", "left", "armor"][i]
		var cell: Dictionary = _loadout_item_cells[i]
		var it: Dictionary = InventoryScript.slot_item(g.gear_slots, slot) if ("gear_slots" in g and g.gear_slots is Dictionary) else {}
		var nm: Label = cell["name"]
		var bn: Label = cell["bonus"]
		var cap: Label = cell["caption"]
		var pnl: Panel = cell["panel"]
		var ic: TextureRect = cell["icon"]
		cap.text = slot_caps[i]
		if it.is_empty():
			ic.texture = null
			nm.text = "пусто"
			nm.add_theme_color_override("font_color", UI.MUTED)
			bn.text = "—"
			bn.add_theme_color_override("font_color", UI.MUTED)
			pnl.tooltip_text = "%s: слот пуст. Гоблин купит подходящий предмет в кузне за личное золото." % slot_caps[i]
			pnl.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE, 6))
		else:
			var iid: String = str(it.get("id", ""))
			var tier: int = int(it.get("tier", 1))
			var ok: bool = CampShopScript.item_allowed(gtype, iid)
			ic.texture = _loadout_item_icon(iid)
			nm.text = CampShopScript.item_name(iid, tier)
			nm.add_theme_color_override("font_color", UI.TEXT if ok else UI.CORAL)
			bn.text = CampShopScript.item_bonus_text(iid, tier) if ok else "не подходит классу"
			bn.add_theme_color_override("font_color", UI.MINT if ok else UI.CORAL)
			var tip: String = "%s · %s" % [CampShopScript.item_name(iid, tier), slot_caps[i]]
			if ok:
				tip += " · " + CampShopScript.item_bonus_text(iid, tier) + ". Сохраняется после смерти и возрождения."
				pnl.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.MINT, 6))
			else:
				tip += " · не подходит классу: бонус не действует. При покупке подходящего предмета продастся за 50%."
				pnl.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.CORAL, 6))
			if iid == "bow":
				tip += " Лук занимает обе руки."
			pnl.tooltip_text = tip
	# Зелья: 2 слота (+1 с trade_charter), стаки до 10.
	var max_slots: int = int(main.max_potion_slots()) if main != null and main.has_method("max_potion_slots") else 2
	var stacks: Array = g.potion_slots if "potion_slots" in g else []
	var occupied: int = stacks.size()
	if _loadout_potions_header != null:
		var gh_txt: String = "ЗЕЛЬЯ · занято %d/%d" % [occupied, max_slots]
		var gcd: float = float(g.potion_global_cd) if "potion_global_cd" in g else 0.0
		if gcd > 0.0:
			gh_txt += " · общий КД %d с" % int(ceil(gcd))
		_loadout_potions_header.text = gh_txt
	for i in range(_loadout_potion_cells.size()):
		var pcell: Dictionary = _loadout_potion_cells[i]
		var pnl2: Panel = pcell["panel"]
		var pnm2: Label = pcell["name"]
		var pstat: Label = pcell["count"]
		var pic: TextureRect = pcell["icon"]
		if i >= max_slots:
			pic.texture = null
			pnm2.text = "Слот III · закрыт"
			pnm2.add_theme_color_override("font_color", UI.MUTED)
			pstat.text = "закрыт"
			pstat.add_theme_color_override("font_color", UI.MUTED)
			pnl2.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE, 6))
			pnl2.tooltip_text = "Нужна «Торговая грамота» (250 золота из казны, давление P≥8): третий слот зелий и мгновенный доступ к лавке и кузне."
			continue
		if i < stacks.size():
			var st: Dictionary = stacks[i]
			var kind: String = str(st.get("kind", ""))
			var ptier: int = clampi(int(st.get("tier", 1)), 1, 3)
			var cnt: int = int(st.get("count", 0))
			var pd: Dictionary = CampShopScript.potion_def(kind)
			pic.texture = _loadout_potion_icon(kind)
			pnm2.text = "%s %s · ×%d" % [CampShopScript.potion_short_name(kind), ["I", "II", "III"][ptier - 1], cnt]
			pnm2.add_theme_color_override("font_color", UI.TEXT)
			var active_t: float = 0.0
			if "potion_buffs" in g and (g.potion_buffs as Dictionary).has(kind):
				active_t = float((g.potion_buffs as Dictionary)[kind].get("t", 0.0))
			var cds: Dictionary = g.potion_cds if "potion_cds" in g else {}
			var cd: float = float(cds.get(kind, 0.0))
			if active_t > 0.0:
				pstat.text = "• %d с" % int(ceil(active_t))
				pstat.add_theme_color_override("font_color", UI.MINT)
				pnl2.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.MINT, 6))
			elif cd > 0.0:
				pstat.text = "КД %d с" % int(ceil(cd))
				pstat.add_theme_color_override("font_color", UI.GOLD)
				pnl2.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE, 6))
			else:
				pstat.text = "готово"
				pstat.add_theme_color_override("font_color", UI.MUTED)
				pnl2.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE, 6))
			pnl2.tooltip_text = "%s %s, %d шт. %s. Личный КД %d с, общий КД зелий 8 с. Гоблин пьёт сам; при смерти зелья теряются." % [str(pd.get("name_ru", kind)), ["I", "II", "III"][ptier - 1], cnt, CampShopScript.potion_description(kind, ptier), int(CampShopScript.potion_cooldown(kind, ptier))]
		else:
			pic.texture = null
			pnm2.text = "Слот %s · пусто" % ["I", "II", "III"][i]
			pnm2.add_theme_color_override("font_color", UI.MUTED)
			pstat.text = "—"
			pstat.add_theme_color_override("font_color", UI.MUTED)
			pnl2.add_theme_stylebox_override("panel", UI.box(UI.RAISED, UI.EDGE, 6))
			pnl2.tooltip_text = "Слот зелий пуст. Один слот — один вид зелья, стак до 10 шт."
	if _loadout_effects_label != null:
		var etxt: Array = []
		if "potion_buffs" in g:
			for kind2: String in ["rage", "stoneskin", "swift"]:
				var b: Dictionary = (g.potion_buffs as Dictionary).get(kind2, {})
				if not b.is_empty() and float(b.get("t", 0.0)) > 0.0:
					var pd2: Dictionary = CampShopScript.potion_def(kind2)
					etxt.append("%s %d с" % [str(pd2.get("name_ru", kind2)), int(ceil(float(b.get("t", 0.0))))])
		_loadout_effects_label.text = ("Эффекты: " + " · ".join(etxt)) if not etxt.is_empty() else "Эффектов нет"
		_loadout_effects_label.tooltip_text = _loadout_effects_label.text
		_loadout_effects_label.add_theme_color_override("font_color", UI.MINT if not etxt.is_empty() else UI.MUTED)


func _build_inspector_help() -> void:
	var bg := _inspector_help
	_icon_rect(bg, _get_unit_icon(0), 16, 40, 54, 54)
	_insp_help_title = _label(bg, "Выберите гоблина", 80, 41, 212, 25, 16, UI.GOLD)
	_insp_help_sub = _label(bg, "ЛКМ по бойцу на карте", 80, 67, 212, 21, 13, UI.MUTED)
	_insp_help_hint = _label(bg, "", 16, 103, 270, 74, 13, UI.MUTED)
	_insp_help_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_help_hint.text = "Здесь появятся характеристики гоблина и объяснение его действий."
	UI.heading(_insp_help_title)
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
		_insp_help_vals.append(_label(bg, controls[i][1], 84, y, 208, 26, 13, UI.TEXT))

func _build_events_panel() -> void:
	var right_x: float = view_size.x - SIDE_MARGIN - 302.0 * UI_SCALE
	var events_y: float = _field_top() + 8.0 + 466.0 * UI_SCALE
	var bg := _side_panel("events", "События", Rect2(right_x, events_y, 302, 156))
	for i in range(EVENT_ROWS):
		var y: float = 30.0 + float(i) * EVENT_ROW_H
		var dot := ColorRect.new()
		dot.position = Vector2(16, y + 5)
		dot.size = Vector2(3, 16)
		dot.color = UI.MINT if i == EVENT_ROWS - 1 else UI.EDGE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(dot)
		_event_dots.append(dot)
		var l := _label(bg, "", 28, y, 260, EVENT_ROW_H - 4.0, 11, UI.TEXT if i == EVENT_ROWS - 1 else UI.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.clip_text = true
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
	var start_x: float = (view_size.x - vis_total_w) * 0.5
	var y: float = _field_bottom() + 4.0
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
		hk.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.EDGE, 11))
		hk.add_theme_font_size_override("font_size", 10)
		hk.add_theme_color_override("font_color", UI.GOLD)
		btn.add_child(hk)
		_action_cd_labels[type_id] = _label(btn, "", 5, 3, 38, 18, 9, UI.GOLD)

func _build_hint() -> void:
	var hint_w: float = 632.0 * UI_SCALE
	_hint_label = _label(self, "ПКМ — цель · P — пауза · H/B/V/G/T/E/F — действия · U/Z/K — окна · I — торг стоянки", (view_size.x - hint_w) * 0.5, _field_bottom() + 60.0, hint_w, 18.0 * UI_SCALE, 8, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------------------
# Модальные панели (лазарет, улучшения, статус)
# ---------------------------------------------------------------------------

func _build_upgrades_panel() -> void:
	upgrades_panel = PanelContainer.new()
	upgrades_panel.name = "UpgradesPanel"
	upgrades_panel.size = MODAL_UPGRADES_SIZE
	upgrades_panel.add_theme_stylebox_override("panel", UI.panel(16))
	upgrades_panel.scale = Vector2.ONE * UI_SCALE
	upgrades_panel.pivot_offset = Vector2.ZERO
	upgrades_panel.clip_contents = true
	upgrades_panel.visible = false
	add_child(upgrades_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	upgrades_panel.add_child(v)
	var title := _label(v, "Прокачка короля (U — закрыть)", 0, 0, 560, 24, 16, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	UI.heading(title)
	title.custom_minimum_size = Vector2(0, 24)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	upgrades_list = VBoxContainer.new()
	upgrades_list.add_theme_constant_override("separation", 10)
	upgrades_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(upgrades_list)
	refresh_upgrades_ui()

func _build_revive_panel() -> void:
	revive_panel = PanelContainer.new()
	revive_panel.name = "RevivePanel"
	revive_panel.size = MODAL_REVIVE_SIZE
	revive_panel.add_theme_stylebox_override("panel", UI.panel(16))
	revive_panel.scale = Vector2.ONE * UI_SCALE
	revive_panel.pivot_offset = Vector2.ZERO
	revive_panel.clip_contents = true
	revive_panel.visible = false
	add_child(revive_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	revive_panel.add_child(v)
	var title := _label(v, "Лазарет: оживление павших (Z — закрыть)", 0, 0, 590, 24, 16, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	UI.heading(title)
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

func _build_trade_panel() -> void:
	trade_panel = PanelContainer.new()
	trade_panel.name = "TradePanel"
	trade_panel.size = Vector2(620, 480)
	trade_panel.add_theme_stylebox_override("panel", UI.panel(16))
	trade_panel.scale = Vector2.ONE * UI_SCALE
	trade_panel.pivot_offset = Vector2.ZERO
	trade_panel.clip_contents = true
	trade_panel.visible = false
	add_child(trade_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	trade_panel.add_child(v)
	var title := _label(v, "Торг стоянки: лавка и кузня (I — закрыть)", 0, 0, 560, 24, 16, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	UI.heading(title)
	title.custom_minimum_size = Vector2(0, 24)
	trade_hint = _label(v, "", 0, 0, 580, 34, 11, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, false)
	trade_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trade_hint.custom_minimum_size = Vector2(0, 34)
	trade_text = RichTextLabel.new()
	trade_text.name = "TradeText"
	trade_text.bbcode_enabled = true
	trade_text.scroll_active = true
	trade_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trade_text.custom_minimum_size = Vector2(580, 380)
	trade_text.add_theme_font_size_override("normal_font_size", 12)
	trade_text.add_theme_font_size_override("bold_font_size", 13)
	trade_text.add_theme_color_override("default_color", UI.TEXT)
	v.add_child(trade_text)


func _slot_list_text(id: String) -> String:
	var parts: Array = []
	for sl: Variant in CampShopScript.item_slots(id):
		parts.append(str(CampShopScript.SLOT_NAMES_RU.get(str(sl), str(sl))))
	return ", ".join(parts)


func _item_classes_text(id: String) -> String:
	var def: Dictionary = CampShopScript.item_def(id)
	var names: Array = []
	for c: Variant in def.get("classes", []):
		names.append(UNIT_NAMES[clampi(int(c), 0, UNIT_NAMES.size() - 1)])
	return ", ".join(names) if not names.is_empty() else "все"


func refresh_trade_ui() -> void:
	if trade_text == null or main == null:
		return
	var camp: Node = main.get_active_camp() if main.has_method("get_active_camp") else null
	var lines: Array[String] = []
	if camp == null or not is_instance_valid(camp):
		trade_hint.text = "Стоянка не основана. Когда король простоит на месте 10 с, появятся лавка и кузня. С «Торговой грамотой» — сразу."
	else:
		var idle: float = float(camp.idle_time) if "idle_time" in camp else 0.0
		var shop_open: bool = bool(camp.shop_open) if "shop_open" in camp else false
		var forge_open: bool = bool(camp.forge_open) if "forge_open" in camp else false
		var parts: Array = ["Стоянка основана (прошло %d с)" % int(idle)]
		if shop_open:
			parts.append("Лавка открыта")
		else:
			parts.append("Лавка откроется через %d с" % int(ceil(maxf(0.0, CampShopScript.SHOP_OPEN_DELAY - idle))))
		if forge_open:
			parts.append("Кузня открыта")
		else:
			parts.append("Кузня откроется через %d с" % int(ceil(maxf(0.0, CampShopScript.FORGE_OPEN_DELAY - idle))))
		trade_hint.text = " · ".join(parts)
	var discount: bool = main.has_king_upgrade("royal_warrant") if main.has_method("has_king_upgrade") else false
	var pay: String = "Оплата: личное золото гоблинов."
	if discount:
		pay += " Действует скидка −15% («Королевский ордер»)."
	trade_hint.text += "\n" + pay
	# Сводка по отряду.
	var potion_counts: Dictionary = {}
	var gear_counts: Dictionary = {}
	if main.has_method("get_goblins"):
		for g: Variant in main.get_goblins():
			if not is_instance_valid(g):
				continue
			if "potion_slots" in g:
				for kind_i: String in CampShopScript.POTION_ORDER:
					var pn: int = InventoryScript.potion_count(g.potion_slots, kind_i)
					if pn > 0:
						potion_counts[kind_i] = int(potion_counts.get(kind_i, 0)) + pn
			if "gear_slots" in g and g.gear_slots is Dictionary:
				for eq_v: Variant in InventoryScript.equipped_unique(g.gear_slots):
					var iid: String = str((eq_v as Dictionary).get("id", ""))
					if iid != "":
						gear_counts[iid] = int(gear_counts.get(iid, 0)) + 1
	lines.append("[b]ЛАВКА · ЗЕЛЬЯ[/b]")
	var mult: float = float(main.goblin_shop_price_mult()) if main.has_method("goblin_shop_price_mult") else 1.0
	for kind: String in CampShopScript.POTION_ORDER:
		var d: Dictionary = CampShopScript.potion_def(kind)
		var row: Array = []
		for tier: int in [1, 2, 3]:
			var tag: String = ["I", "II", "III"][tier - 1]
			if main.has_method("potion_tier_unlocked") and not bool(main.potion_tier_unlocked(tier)):
				row.append("[color=#8a97a4]%s: закрыт[/color]" % tag)
				continue
			row.append("%s: %dз (%s)" % [tag, CampShopScript.potion_price(kind, tier, mult), CampShopScript.potion_description(kind, tier)])
		lines.append("[b]%s[/b] · у отряда: %d шт.\n   %s" % [str(d.get("name_ru", kind)), int(potion_counts.get(kind, 0)), " · ".join(row)])
	if not (main.has_method("potion_tier_unlocked") and bool(main.potion_tier_unlocked(2))):
		lines.append("[color=#8a97a4]Тир II зелий закрыт: нужен «Аптекарский патент» (450 зол., P≥12).[/color]")
	if not (main.has_method("potion_tier_unlocked") and bool(main.potion_tier_unlocked(3))):
		lines.append("[color=#8a97a4]Тир III зелий закрыт: нужен «Королевский ордер» (1200 зол., P≥18).[/color]")
	# Репост в выбранный слот: конец.
	lines.append("")
	lines.append("[b]КУЗНЯ · СНАРЯЖЕНИЕ[/b]")
	for iid: String in ["sword", "shield", "bow", "sling", "yoke", "pick", "drum", "armor"]:
		var def: Dictionary = CampShopScript.item_def(iid)
		if def.is_empty():
			continue
		var tiers_txt: Array = []
		for tier2: int in [1, 2, 3]:
			var tag2: String = ["I", "II", "III"][tier2 - 1]
			if main.has_method("gear_tier_unlocked") and not bool(main.gear_tier_unlocked(tier2)):
				tiers_txt.append("[color=#8a97a4]%s: закрыт[/color]" % tag2)
				continue
			tiers_txt.append("%s: %dз (%s)" % [tag2, CampShopScript.item_price(iid, tier2, mult), CampShopScript.item_bonus_text(iid, tier2)])
		lines.append("[b]%s[/b] — %s; классы: %s · надето: %d\n   %s" % [str(def.get("name_ru", iid)), _slot_list_text(iid), _item_classes_text(iid), int(gear_counts.get(iid, 0)), " · ".join(tiers_txt)])
	if not (main.has_method("gear_tier_unlocked") and bool(main.gear_tier_unlocked(2))):
		lines.append("[color=#8a97a4]Тир II снаряжения закрыт: нужен «Кузнечный патент» (650 зол., P≥12).[/color]")
	if not (main.has_method("gear_tier_unlocked") and bool(main.gear_tier_unlocked(3))):
		lines.append("[color=#8a97a4]Тир III снаряжения закрыт: нужен «Королевский ордер» (1200 зол., P≥18).[/color]")
	lines.append("")
	lines.append("[color=#8a97a4]Гоблины покупают сами за личное золото (сначала резерв на дерево навыков). Лук занимает обе руки; меч/щит и оружие при продаже возвращают 50%. Патенты — в «Улучшениях короля» (U).[/color]")
	trade_text.text = "\n".join(lines)


func set_trade_open(open: bool) -> void:
	if trade_panel != null:
		trade_panel.visible = open
	if open:
		refresh_trade_ui()
	_sync_grips()


func _build_skill_tree_panel() -> void:
	skill_tree_panel = PanelContainer.new()
	skill_tree_panel.name = "SkillTreePanel"
	skill_tree_panel.size = Vector2(800, 560)
	skill_tree_panel.add_theme_stylebox_override("panel", UI.panel(16))
	skill_tree_panel.scale = Vector2.ONE * UI_SCALE
	skill_tree_panel.pivot_offset = Vector2.ZERO
	skill_tree_panel.clip_contents = true
	skill_tree_panel.visible = false
	add_child(skill_tree_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	skill_tree_panel.add_child(v)
	skill_tree_title = _label(v, "Дерево навыков (K — закрыть)", 0, 0, 760, 24, 16, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	UI.heading(skill_tree_title)
	skill_tree_title.custom_minimum_size = Vector2(0, 24)
	skill_tree_points = _label(v, "", 0, 0, 760, 20, 12, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	v.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(545, 440)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	skill_tree_view = SkillTreeViewScript.new()
	skill_tree_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_tree_view.node_selected.connect(_on_skill_tree_node_selected)
	scroll.add_child(skill_tree_view)
	body.add_child(scroll)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size = Vector2(215, 0)
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 6)
	body.add_child(detail)
	skill_tree_detail_title = _label(detail, "Узел не выбран", 0, 0, 205, 40, 13, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, false)
	UI.heading(skill_tree_detail_title)
	skill_tree_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_tree_detail_desc = _label(detail, "Нажмите на узел, чтобы увидеть описание, требования и стоимость.\n\nГоблины изучают навыки сами, тратя личное золото.", 0, 0, 205, 380, 11, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, false)
	skill_tree_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	refresh_skill_tree_ui()

func set_skill_tree_open(open: bool) -> void:
	if skill_tree_panel == null:
		return
	skill_tree_panel.visible = open
	if open:
		refresh_skill_tree_ui()
	_sync_grips()

func _on_skill_tree_node_selected(node_id: String) -> void:
	var g: Variant = main.selected_goblin if main != null and ("selected_goblin" in main) else null
	if g == null or not is_instance_valid(g):
		return
	var n: Dictionary = TalentTreesScript.node_by_id(node_id)
	if n.is_empty():
		return
	var learned: bool = bool(g.tree_has(node_id))
	var unlocked: bool = g.tree_available_nodes().has(node_id)
	var affordable: bool = bool(g.can_learn_tree_talent(node_id))
	var status: String = "Изучен" if learned else ("Доступен — гоблин купит сам, когда накопит золото" if affordable else ("Нужно золото: %d (есть %d)" % [int(TalentTreesScript.gold_cost(node_id)), int(g.personal_gold)] if unlocked else "Закрыт: нужен уровень/предок"))
	var req_names: Array[String] = []
	for r: Variant in n.get("req", []):
		var rn: Dictionary = TalentTreesScript.node_by_id(str(r))
		req_names.append(str(rn.get("name", str(r))) if not rn.is_empty() else str(r))
	var req_txt: String = ", ".join(req_names) if not req_names.is_empty() else "—"
	if skill_tree_detail_title != null:
		skill_tree_detail_title.text = str(n.get("name", node_id))
	if skill_tree_detail_desc != null:
		skill_tree_detail_desc.text = "%s\n\nСтатус: %s\nУровень: %d\nЦена: %d зол.\nТребования: %s\n\nГоблин изучает навыки сам, исходя из роли, склонностей и характера." % [str(n.get("desc", "")), status, int(n.get("level", 1)), int(TalentTreesScript.gold_cost(node_id)), req_txt]

func refresh_skill_tree_ui() -> void:
	if skill_tree_panel == null or skill_tree_view == null:
		return
	var g: Variant = main.selected_goblin if main != null and ("selected_goblin" in main) else null
	if g == null or not is_instance_valid(g):
		if skill_tree_title != null:
			skill_tree_title.text = "Дерево навыков (K — закрыть)"
		if skill_tree_points != null:
			skill_tree_points.text = "Выберите гоблина — ЛКМ по бойцу на карте"
		if skill_tree_view != null:
			skill_tree_view.build_for(null)
		if skill_tree_detail_title != null:
			skill_tree_detail_title.text = "Узел не выбран"
		if skill_tree_detail_desc != null:
			skill_tree_detail_desc.text = "Нажмите на узел, чтобы увидеть описание, требования и стоимость."
		return
	var type_name: String = str(g.type_name_ru()) if g.has_method("type_name_ru") else "Гоблин"
	if skill_tree_title != null:
		skill_tree_title.text = "Дерево навыков: %s · %s · ур.%d (K — закрыть)" % [str(g.goblin_name), type_name, int(g.level)]
	if skill_tree_points != null:
		skill_tree_points.text = "Личное золото: %d   •   Изучено: %s   •   Доступно к покупке: %d" % [int(g.personal_gold), str(g.tree_progress_text()), g.tree_available_nodes().size()]
	skill_tree_view.build_for(g)
	if skill_tree_detail_title != null and skill_tree_detail_title.text == "Узел не выбран":
		skill_tree_detail_desc.text = "Нажмите на узел дерева, чтобы увидеть описание, требования и стоимость.\n\nГоблины изучают навыки сами, тратя личное золото."

func _build_status_panel() -> void:
	_status_panel = PanelContainer.new()
	_status_panel.name = "StatusPanel"
	_status_panel.size = MODAL_STATUS_SIZE
	_status_panel.add_theme_stylebox_override("panel", UI.panel(18))
	_status_panel.scale = Vector2.ONE * UI_SCALE
	_status_panel.pivot_offset = Vector2.ZERO
	_status_panel.clip_contents = true
	_status_panel.visible = false
	add_child(_status_panel)
	status_label = _label(_status_panel, "", 0, 0, 520, 100, 18, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, false)
	UI.heading(status_label)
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
		_layout_map_content(panels.bodies.map)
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
	if _pressure_bar != null and main.has_method("pressure_wave_progress"):
		_pressure_bar.set_values(float(main.pressure_wave_progress()) * 100.0, 100.0)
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
	if upgrades_panel.visible and (main.gold != _upgrade_gold or int(main.world_pressure_level) != _upgrade_pressure):
		refresh_upgrades_ui()
	if trade_panel != null and trade_panel.visible:
		refresh_trade_ui()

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
	var n: int = _event_labels.size()
	var offset: int = n - _event_history.size()
	for i in range(n):
		var line: Label = _event_labels[i]
		var text: String = _event_history[i - offset] if i >= offset else ""
		line.text = text
		line.tooltip_text = text
		line.add_theme_color_override("font_color", UI.TEXT if i == n - 1 else UI.MUTED)
		if i < _event_dots.size():
			var dot := _event_dots[i] as ColorRect
			dot.color = UI.MINT if i == n - 1 else UI.EDGE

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
	if main == null or not main.is_command_allowed():
		return
	if main.has_method("toggle_armed_action"):
		# Клик по иконке взводит действие: курсор меняется на иконку, следующий клик по карте ставит действие.
		main.toggle_armed_action(type_id)
		return
	var pos: Vector2 = _action_target_pos()
	if main.has_method("place_action_at"):
		main.place_action_at(pos, type_id)
		return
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

## Курсор-иконка выбранного действия (источник — тот же ACTION_ICONS, что у кнопок).
func set_armed_action_cursor(type_id: int) -> void:
	_armed_action_type = type_id
	_refresh_action_armed_visuals()
	if type_id < 0:
		if DisplayServer.get_name() != "headless":
			Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW, Vector2.ZERO)
		return
	var tex: Texture2D = _ensure_action_cursor_texture(type_id)
	if tex != null and DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, tex.get_size() * 0.5)

func _ensure_action_cursor_texture(type_id: int) -> Texture2D:
	if _cursor_textures.has(type_id):
		return _cursor_textures[type_id]
	var defs: Array = _action_defs()
	var idx: int = -1
	for i in range(defs.size()):
		if int(defs[i]["type"]) == type_id:
			idx = i
			break
	if idx < 0:
		return null
	var cell: int = maxi(1, ACTION_ICONS.get_height())
	var img: Image = ACTION_ICONS.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var region: Image = img.get_region(Rect2i(idx * cell, 0, cell, cell))
	if region.is_compressed():
		region.decompress()
	if region.get_width() != 40 or region.get_height() != 40:
		region.resize(40, 40, Image.INTERPOLATE_LANCZOS)
	var tex: ImageTexture = ImageTexture.create_from_image(region)
	_cursor_textures[type_id] = tex
	return tex

func _refresh_action_armed_visuals() -> void:
	for type_id_v: Variant in _action_buttons:
		var btn: Button = _action_buttons[type_id_v]
		if btn != null and is_instance_valid(btn):
			btn.modulate = Color(1.0, 0.95, 0.72) if int(type_id_v) == _armed_action_type else Color.WHITE

func _exit_tree() -> void:
	_armed_action_type = -1
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW, Vector2.ZERO)

func trigger_village_raid_at(pos: Vector2) -> void:
	if main == null or not main.is_command_allowed():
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
	if main.has_method("command_village_raid_at"):
		main.command_village_raid_at(pos)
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

const PATENT_IDS := ["trade_charter", "apothecary_patent", "forge_patent", "royal_warrant"]
const PATENT_TIPS := {
	"trade_charter": "Нужно давление P≥8. Лавка и кузня открываются сразу; 3-й слот зелий. Оплата из казны.",
	"apothecary_patent": "Нужно давление P≥12. Гоблины смогут покупать зелья II тира. I тир доступен всегда.",
	"forge_patent": "Нужно давление P≥12. Гоблины смогут покупать оружие и броню II тира.",
	"royal_warrant": "Нужно давление P≥18. Открывает III тир зелий и снаряжения и снижает цены для гоблинов на 15%.",
}

func refresh_upgrades_ui() -> void:
	if main == null or upgrades_list == null:
		return
	_upgrade_gold = main.gold
	_upgrade_pressure = int(main.world_pressure_level)
	for id in main.king_upgrades_order:
		if not _upgrade_rows.has(id):
			if id == PATENT_IDS[0] and _upgrades_patent_header == null:
				_upgrades_patent_header = Label.new()
				_upgrades_patent_header.text = "ПАТЕНТЫ ЛАВКИ И КУЗНИ · оплата из казны"
				_upgrades_patent_header.add_theme_font_size_override("font_size", 12)
				_upgrades_patent_header.add_theme_color_override("font_color", UI.GOLD)
				upgrades_list.add_child(_upgrades_patent_header)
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
		var req_txt: String = str(main.king_upgrade_requirement_text(id)) if main.has_method("king_upgrade_requirement_text") else ""
		if req_txt != "":
			label.text += " " + req_txt + "."
		button.text = "Куплено" if owned else "Купить · %d" % main.king_upgrade_cost(id)
		button.disabled = not main._can_buy_king_upgrade(id) or not main.is_command_allowed()
		if PATENT_TIPS.has(id):
			label.tooltip_text = str(PATENT_TIPS[id])
			button.tooltip_text = str(PATENT_TIPS[id])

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
	var queue_n: int = int(main.revive_queue_size()) if main.has_method("revive_queue_size") else 0
	var queue_txt: String = ""
	if queue_n > 0 and "revive_queue" in main and (main.revive_queue as Array).size() > 0:
		var q0: Dictionary = main.revive_queue[0]
		queue_txt = " | Очередь: %d (%s через %.1f с)" % [queue_n, str((q0.get("snap", {}) as Dictionary).get("name", "?")), float(q0.get("remaining", 0.0))]
	revive_info.text = "Отряд: %d/%d | Казна: %dg | Лидеры: %d/%d%s" % [alive_n, main.MAX_GOBLINS, main.gold, live_leaders, main.MAX_LEADERS, queue_txt]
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
		var delay_s: float = float(main.revive_duration_for(snap)) if main.has_method("revive_duration_for") else 0.0
		label.text = "%s — %s, ур.%d, талантов: %d, кошелёк: %dg%s | Оживить: %dg (%.1f с)" % [
			str(snap.get("name", "?")), _goblin_type_ru(int(snap.get("type", 0))), lvl, tal_n,
			int(snap.get("personal_gold", 0)), leader_tag, cost, delay_s
		]
		btn.disabled = main.gold < cost or (alive_n + queue_n) >= main.MAX_GOBLINS or not main.is_command_allowed()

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
		for k in ["wander","carry","attack","attack_lair","attack_rejected","attack_lair_rejected","gold","stone","explore","eat_food","rally","drummer","collect_flag","collect_key","rescue_cage","raid_village","flee","defend_king","escort","seek_ally","follow_warrior","follow_pack"]:
			why_cands = why_cands.replace(k + ":", _ru_action(k) + ":")
		if why_cands.length() > 220: why_cands = why_cands.substr(0, 220) + "..."
		for rkey: String in ["utility", "default", "carry_target", "at_stretcher", "no_target", "no_motivation", "defend_king", "attack_plan", "no_target_ratio", "too_risky_ratio", "out_of_range", "plan_rejected", "gather_stone", "village_bounty", "greedy_raid", "village_loot_start", "village_loot", "villager_interrupt", "target_lost", "food_or_motivation", "gold_nearby", "explore_reward", "reward_taken", "gold_taken", "lair_bounty", "defend_lair", "king_moving", "archer_seek_shield", "drum_support", "pack_follow", "collection_flag", "flag_muster", "flag_dangerous", "flag_unsafe_self", "flag_unsafe_goal", "no_safe_route", "arrive_unsafe_or_lost", "flag_unsafe_start", "flag_not_free", "stones_taken", "low_hp_or_burst_or_morale", "danger", "under_attack"]:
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
	_update_inspector_loadout(g)
	_set_inspector_tab(_insp_active_tab)

	var lines: Array[String] = []
	lines.append(why if why != "" else "Ожидание")
	if why_reason != "":
		lines.append("Причина: " + why_reason)
	if why_target != "":
		lines.append("Цель: " + why_target)
	if why_cands != "":
		lines.append("Почему не другое: " + why_cands)
	if main.debug_draw and g.has_method("debug_ai_snapshot"):
		var snap: Dictionary = g.debug_ai_snapshot(false)
		var drv: Dictionary = snap.get("drives", {})
		var drv_parts: Array[String] = []
		for dk: String in ["hunger", "safety", "greed", "loyalty", "pack", "bravado", "fatigue", "fear"]:
			drv_parts.append("%s %.2f" % [dk, float(drv.get(dk, 0.0))])
		lines.append("Драйвы: " + ", ".join(drv_parts))
		var thr: Dictionary = snap.get("threat", {})
		lines.append("Угроза: враг %s (%.0f px) · под атакой %s · король в опасности %s · путь-сбой x%d" % [
			str(thr.get("nearest_enemy_type", -1)), float(thr.get("nearest_enemy_dist", -1.0)),
			"да" if bool(thr.get("under_attack", false)) else "нет",
			"да" if bool(thr.get("king_in_danger", false)) else "нет",
			int((snap.get("plan", {}) as Dictionary).get("path_fail_streak", 0)),
		])
	if status_extra != "":
		lines.append(status_extra)
	lines.append("")
	lines.append("%s · %s" % [role, pers_ru])
	lines.append("Сила %d · Ловкость %d · Броня %d" % [int(g.strength), int(g.agility), eff_armor])
	lines.append("Опыт %d/%d · Урон %d · Скор %d" % [int(g.exp_points), int(g.exp_to_next), int(g.attack_damage), int(g.move_speed)])
	lines.append("Камни %d · Золото %d" % [int(g.stones), pg])
	lines.append("Аппетит: ×%.2f · еда +%d · мясо +%d..+%d" % [MeatDropsScript.appetite_mult(g_lvl), ration_gain, small_gain, large_gain])
	lines.append("Таланты: " + talents_txt)
	if g.has_method("tree_progress_text"):
		lines.append("Навыки: %s · Личное золото: %d" % [str(g.tree_progress_text()), int(g.personal_gold) if "personal_gold" in g else 0])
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
		_sync_grips()

func clear_status() -> void:
	if status_label == null:
		return
	status_label.text = ""
	if _status_panel != null:
		_status_panel.visible = false
		_sync_grips()

func set_revive_open(open: bool) -> void:
	if revive_panel != null:
		revive_panel.visible = open
	if open:
		refresh_revive_ui()
	_sync_grips()

func set_upgrades_open(open: bool) -> void:
	if upgrades_panel != null:
		upgrades_panel.visible = open
	if open:
		refresh_upgrades_ui()
	_sync_grips()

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
