extends Node
## Меню и переходы. Каждая вылазка получает отдельную сцену Main.
const MainScene := preload("res://scenes/Main.tscn")
const Journey = preload("res://scripts/journey.gd")
const Mission = preload("res://scripts/mission.gd")
const Atlas = preload("res://scripts/atlas_map.gd")
const ROAD = preload("res://assets/ui/backgrounds/menu_road_art.png")
const CAMP = preload("res://assets/ui/backgrounds/menu_camp_art.png")
const UI = preload("res://scripts/ui_style.gd")
const GOLD := UI.GOLD
const CREAM := UI.TEXT
const INK := UI.INK
const VIEW := Vector2(1280,720)
const UI_SCALE := 0.8

var run: Journey
var world = null
var folded_panels: Array[String] = []
var overview := false
var overlay := CanvasLayer.new()
var page: Control
var content: Control
var _page_art: TextureRect = null
var _page_shade: ColorRect = null
var seed_edit: LineEdit
var selected := -1
var atlas: Atlas
var routes := {}
var biome_label: Label
var encounter_label: Label
var objective_label: Label
var save_path := Journey.SAVE_PATH
var pending: Journey

func _ready() -> void:
	if DisplayServer.get_name() == "headless" and is_inside_tree():
		var root_vp := get_viewport()
		if root_vp != null and root_vp.size != Vector2i(1280, 720):
			root_vp.size = Vector2i(1280, 720)
	overlay.layer = 50
	add_child(overlay)
	get_viewport().size_changed.connect(_resize)
	_menu()

func _resize() -> void:
	var viewport := get_viewport().get_visible_rect().size
	if page != null:
		page.position = Vector2.ZERO
		page.scale = Vector2.ONE
		page.size = viewport
	if _page_art != null:
		_page_art.position = Vector2.ZERO
		_page_art.size = viewport
	if _page_shade != null:
		_page_shade.position = Vector2.ZERO
		_page_shade.size = viewport
	if content != null:
		content.size = VIEW
		content.scale = Vector2.ONE * UI_SCALE
		content.position = (viewport - VIEW * UI_SCALE) * 0.5

func _clear_page() -> void:
	atlas = null
	routes.clear()
	content = null
	_page_art = null
	_page_shade = null
	if page != null:
		page.hide()
		page.queue_free()
		page = null

func _page(image: Texture2D, dim: float) -> void:
	_clear_page()
	var viewport := get_viewport().get_visible_rect().size
	page = Control.new()
	page.size = viewport
	overlay.add_child(page)
	_page_art = TextureRect.new()
	_page_art.texture = image
	_page_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_page_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_page_art.size = viewport
	page.add_child(_page_art)
	_page_shade = ColorRect.new()
	_page_shade.color = Color(UI.INK, dim)
	_page_shade.size = viewport
	page.add_child(_page_shade)
	# Содержимое экрана (пластины, текст, кнопки) уменьшено на 20% и центрировано
	# относительно фактического размера экрана; фоновая иллюстрация остаётся на весь экран.
	content = Control.new()
	content.name = "PageContent"
	content.size = VIEW
	content.scale = Vector2.ONE * UI_SCALE
	content.position = (viewport - VIEW * UI_SCALE) * 0.5
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(content)
	_resize()

func _plate(rect: Rect2) -> void:
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", UI.panel())
	plate.position = rect.position
	plate.size = rect.size
	content.add_child(plate)
	UI.corners(plate, 44)
	UI.ornament(plate, UI.CREST, Vector2(rect.size.x / 2, 3), 86)
	UI.ornament(plate, UI.CREST, Vector2(rect.size.x / 2, rect.size.y - 3), 70)

func _label(text: String, x: int, y: int, width: int, font_size: int, color := CREAM) -> Label:
	var label := Label.new()
	label.position = Vector2(x,y)
	label.size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	if font_size >= 28:
		UI.heading(label)
	label.text = text
	content.add_child(label)
	return label

func _button(text: String, x: int, y: int, width: int, callback: Callable, primary := false) -> Button:
	var btn := Button.new()
	btn.position = Vector2(x,y)
	btn.size = Vector2(width,45)
	btn.text = text
	UI.button(btn, 17, primary)
	btn.pressed.connect(callback)
	content.add_child(btn)
	return btn

func _drop_world() -> void:
	if world != null:
		folded_panels = world.hud.panels.folded.duplicate()
		overview = world.hud.panels.overview
		world.process_mode = Node.PROCESS_MODE_DISABLED
		remove_child(world)
		world.queue_free()
		world = null

func _menu() -> void:
	_drop_world()
	run = null
	_page(ROAD,0.18)
	_plate(Rect2(48,42,500,636))
	_label("КОРОЛЬ ГОБЛИНОВ",84,73,426,14,UI.TEXT)
	_label("Выбор похода",82,94,440,37)

	var saved := Journey.new(101, Journey.BELL)
	if pending != null:
		_label("Поход только в памяти. При выходе из игры прогресс пропадёт.",84,196,426,16)
		_button("Продолжить",84,260,200,_continue.bind(pending),true)
		_button("Сохранить снова",292,260,218,_retry_save)
		_button("Отказаться от несохранённых изменений",84,350,426,_discard_pending)
		_button("Одиночная карта",84,552,426,_launch)
		return
	if saved.restore(save_path):
		var text := "Продолжить" if saved.current() != 7 else "Эпилог"
		_button(text + "   /   " + saved.story.title,84,185,426,_continue.bind(saved),true)
		_label("Новый поход заменит сохранение при выходе на первую карту.",84,259,430,15,UI.MUTED)
	else:
		_label("Начните новый поход. Между вылазками путь сохраняется автоматически.",84,197,423,18,UI.MUTED)
	_label("Сид мира",84,342,148,18,GOLD)
	seed_edit = LineEdit.new()
	seed_edit.text = "101"
	seed_edit.max_length = 10
	seed_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_edit.add_theme_stylebox_override("normal", UI.box(INK, UI.EDGE))
	seed_edit.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, UI.MINT))
	seed_edit.add_theme_color_override("font_color", CREAM)
	seed_edit.add_theme_color_override("caret_color", UI.MINT)
	seed_edit.position = Vector2(210,331)
	seed_edit.size = Vector2(175,44)
	content.add_child(seed_edit)
	_button("Случайный",393,330,117,func(): seed_edit.text = str(randi_range(1,2147483647)))
	_button(Journey.STORIES[Journey.BELL].title,84,398,426,_new.bind(Journey.BELL),true)
	_button(Journey.STORIES[Journey.FEAST].title,84,456,426,_new.bind(Journey.FEAST))
	_button("Одиночная карта",84,552,426,_launch)
	_label("Esc во время игры открывает привал",84,621,427,15,UI.MUTED)

func _new(arc: String) -> void:
	if not seed_edit.text.is_valid_int() or int(seed_edit.text) < 1 or int(seed_edit.text) > 2147483647:
		seed_edit.clear()
		seed_edit.placeholder_text = "1 … 2147483647"
		return
	_continue(Journey.new(int(seed_edit.text),arc))

func _continue(saved: Journey) -> void:
	run = saved
	run.ensure_world()
	if run.active >= 0:
		_launch()
	else:
		_atlas()

func _select_route(id: int) -> void:
	if not routes.has(id):
		return
	selected = id
	atlas.selected = id
	atlas.queue_redraw()
	for option in routes:
		routes[option].set_pressed_no_signal(option == id)
	biome_label.text = Journey.BIOMES[run.nodes[id].biome][1]
	encounter_label.text = run.encounter(id)
	objective_label.text = run.objective(id)

func _atlas() -> void:
	_drop_world()
	if run.current() == 7:
		_epilogue()
		return
	_page(CAMP,0.86)
	_label(run.story.title,32,15,840,33,GOLD)
	_label("Сид %d    /    р. %s    /    Тревога %d из 100" % [run.world_seed,run.river,run.alarm],686,26,566,18)
	_label(run.story.intro,32,72,1200,18)
	atlas = Atlas.new()
	atlas.position = Vector2(24,150)
	atlas.size = Vector2(920,460)
	atlas.run = run
	atlas.chosen.connect(_select_route)
	atlas.inspected.connect(_inspect_region)
	_label("Ход %d  ·  ПКМ — осмотр  ·  ! — разбойники  ·  → — обоз или семья" % run.living.turn,32,115,620,16,GOLD)
	_label("Пока идёт вылазка, логова укрепляются, а деревни обучают ополчение.",632,115,630,16,GOLD)
	content.add_child(atlas)
	_plate(Rect2(958,150,302,460))
	_label("ПЕРЕХОД %d / 4" % (run.history.size() + 1),974,163,266,15,GOLD)
	for i in range(run.choices().size()):
		var option: int = run.choices()[i]
		var button := _button(run.nodes[option].title,974,194+50*i,269,_select_route.bind(option))
		button.toggle_mode = true
		var active := UI.skin(UI.PRIMARY, 13)
		for state in ["pressed","hover_pressed"]:
			button.add_theme_stylebox_override(state, active)
			button.add_theme_color_override("font_" + state + "_color", INK)
		routes[option] = button
	biome_label = _label("",974,301,269,16,GOLD)
	encounter_label = _label("",974,380,269,16)
	objective_label = _label("",974,466,269,16,GOLD)
	_select_route(run.choices()[0])
	_button("В путь без возврата",974,551,269,_depart,true)
	var note := "Нажмите на область с дорогой. На следующей карте вас ждёт новый отряд."
	if not run.history.is_empty():
		note = "В походе с вами лидеров — %d. " % run.leaders.size()
		note += "Жители оставили еду." if run.gift() else "Из добычи осталось %d зол." % run.carry_gold
		if run.alarm >= 100:
			note += " Каратели уже в пути!"
		elif run.alarm >= 70:
			note += " У выхода дозор."
	_label(note,32,635,920,18)
	_button("Главное меню",974,635,269,_menu)
	_warn_save()

func _depart() -> void:
	if run.select(selected):
		_checkpoint()
		_launch()

func _launch() -> void:
	_clear_page()
	_drop_world()
	world = MainScene.instantiate()
	if run != null:
		world.mission = Mission.new(run)
		world.mission_finished.connect(_finished,CONNECT_DEFERRED)
	add_child(world)
	if overview or not folded_panels.is_empty():
		world.hud.panels.restore(folded_panels, overview)
	if pending != null and run == pending:
		world._show_note("Ошибка сохранения похода. Прогресс только в памяти.")

func _finished(result: Journey.Result) -> void:
	if not result.won:
		_pause(true)
		return
	run.complete(result)
	_checkpoint()
	_atlas()

func _checkpoint() -> void:
	pending = null if run.save(save_path) else run

func _discard_pending() -> void:
	pending = null
	_menu()

func _retry_save() -> void:
	if pending.save(save_path):
		pending = null
	_menu()

func _epilogue() -> void:
	_page(CAMP,0.35)
	_plate(Rect2(220,85,840,550))
	_label("ЭПИЛОГ    /    " + run.story.title,262,127,760,28,GOLD)
	_label(run.ending(),262,198,740,22)
	for i in range(run.history.size()):
		var step: Dictionary = run.history[i]
		var result := "мирный проход" if step.anger == 0 else ("набег" if step.anger == 15 else "разорение")
		_label("%d.  %s — %s" % [i+1,run.nodes[step.id].title,result],262,352+i*34,735,19)
	var lines := PackedStringArray()
	var visited := run.history.map(func(step): return step.id)
	for played in [true,false]:
		for id in range(1,run.nodes.size()):
			var events: Array = run.living.regions[id].news
			if (id in visited) == played and not events.is_empty():
				lines.append(("На пути" if played else "В стороне") + " · " + run.nodes[id].title + " · " + events.front())
				break
	_label("\n".join(lines),262,490,760,15,GOLD)
	_button("Главное меню",262,568,300,_menu,true)
	_warn_save()

func _warn_save() -> void:
	if pending != null:
		_label("Не удалось записать сохранение.",32,682,850,16,Color("ff997b"))

func _pause(lost := false) -> void:
	world.process_mode = Node.PROCESS_MODE_DISABLED
	_page(CAMP,0.47)
	_plate(Rect2(340,128,600,464))
	_label("Король погиб" if lost else "Привал",380,165,520,34,GOLD)
	if run != null:
		_label("При повторе или загрузке весь мир вернётся к началу вылазки. Дорога уже выбрана.",380,238,510,18)
	else:
		_label("Одиночная карта. При выходе прогресс этой партии будет потерян.",380,238,510,18)
	if not lost:
		_button("Продолжить",380,344,520,_resume,true)
	if run != null:
		_button("Повторить вылазку",380,409,520,_launch,lost)
	_button("Главное меню",380,474,520,_menu)
	_warn_save()

func _resume() -> void:
	_clear_page()
	world.process_mode = Node.PROCESS_MODE_INHERIT

func _input(event: InputEvent) -> void:
	if world == null or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		if page == null and world.is_sim_active() and world.trade_open:
			world._toggle_trade_panel()
		elif page == null and world.is_sim_active() and world.revive_open:
			world._toggle_revive_panel()
		elif page == null and world.is_sim_active() and world.upgrades_open:
			world._toggle_upgrades_panel()
		elif page == null and (run == null or world.is_sim_active()):
			_pause()
		elif page != null and (run == null or world.is_sim_active()):
			_resume()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_R and run != null:
		if page == null and world.is_sim_active():
			_pause()
		get_viewport().set_input_as_handled()

func _inspect_region(id: int) -> void:
	var r: Journey.State.Region = run.living.regions[id]
	var panel := Panel.new()
	panel.name = "RegionReport"
	panel.add_theme_stylebox_override("panel",UI.panel())
	panel.position = atlas.position
	panel.size = atlas.size
	content.add_child(panel)
	var report := RichTextLabel.new()
	report.position = Vector2(26,20)
	report.size = Vector2(865,360)
	report.add_theme_color_override("default_color",CREAM)
	report.add_theme_font_size_override("normal_font_size",18)
	panel.add_child(report)
	var risk := "На дороге разбойники" if r.dangerous() else "Дорога под контролем"
	var lines := PackedStringArray(["%s    ·    Ход %d    ·    %s" % [run.nodes[id].title,run.living.turn,risk],""])
	for v in r.villages.values():
		var details := PackedStringArray()
		if v.training > 0:
			details.append("ополчение +%d" % v.training)
		for kind in v.buildings:
			details.append(Journey.State.BUILDINGS[kind])
		if v.work > 0:
			details.append("строится %s, осталось ходов %d" % [Journey.State.BUILDINGS[v.project],v.work])
		if v.recovery > 0:
			details.append("восстановление %d с" % ceili(v.recovery))
		elif v.damage > 0:
			details.append("ремонт")
		elif v.grain < v.families:
			details.append("нехватка зерна")
		lines.append("%s    ·    Семьи %d/%d    ·    Зерно %d/%d" % [v.name,v.families,v.homes(),v.grain,v.capacity()])
		lines.append("    " + " · ".join(details))
	if r.villages.is_empty():
		lines.append("В этой области нет поселений.")
	for camp in r.lairs.values():
		if camp.alive and camp.training > 0:
			lines.append("%s · укрепления и опыт охраны +%d" % [Journey.State.CAMP_NAMES[camp.kind],camp.training])
	lines.append("Известия")
	lines.append_array(PackedStringArray(r.news))
	if r.news.is_empty():
		lines.append("Пока без перемен.")
	report.text = "\n".join(lines)
	var close := _button("Вернуться к атласу",26,394,270,panel.queue_free,true)
	close.reparent(panel,false)
