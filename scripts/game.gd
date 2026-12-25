extends Node
## Меню и переходы. Каждая вылазка получает отдельную сцену Main.
const MainScene := preload("res://scenes/Main.tscn")
const Journey = preload("res://scripts/journey.gd")
const Mission = preload("res://scripts/mission.gd")
const Atlas = preload("res://scripts/atlas_map.gd")
const ROAD = preload("res://assets/ui/backgrounds/menu_road_art.png")
const CAMP = preload("res://assets/ui/backgrounds/menu_camp_art.png")
const GOLD := Color("f7cf82")
const CREAM := Color("fff3d4")
const INK := Color("142823")
const VIEW := Vector2(1280,720)

var run: Journey
var world = null
var folded_panels: Array[String] = []
var overview := false
var overlay := CanvasLayer.new()
var page: Control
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
	overlay.layer = 50
	add_child(overlay)
	get_viewport().size_changed.connect(_resize)
	_menu()

func _resize() -> void:
	if page == null:
		return
	var viewport := get_viewport().get_visible_rect().size
	var factor := minf(viewport.x / VIEW.x, viewport.y / VIEW.y)
	page.scale = Vector2.ONE * factor
	page.position = (viewport - VIEW * factor) / 2

func _clear_page() -> void:
	atlas = null
	routes.clear()
	if page != null:
		page.hide()
		page.queue_free()
		page = null

func _page(image: Texture2D, dim: float) -> void:
	_clear_page()
	page = Control.new()
	page.size = VIEW
	overlay.add_child(page)
	_resize()
	var art := TextureRect.new()
	art.texture = image
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.size = VIEW
	page.add_child(art)
	_plate(Rect2(0,0,1280,720), Color(0.03,0.09,0.08,dim))

func _plate(rect: Rect2, color: Color) -> void:
	var plate := ColorRect.new()
	plate.color = color
	plate.position = rect.position
	plate.size = rect.size
	page.add_child(plate)

func _label(text: String, x: int, y: int, width: int, font_size: int, color := CREAM) -> Label:
	var label := Label.new()
	label.position = Vector2(x,y)
	label.size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.text = text
	page.add_child(label)
	return label

func _button(text: String, x: int, y: int, width: int, callback: Callable, primary := false) -> Button:
	var btn := Button.new()
	btn.position = Vector2(x,y)
	btn.size = Vector2(width,45)
	btn.text = text
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size",17)
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("efc074") if primary else Color("23443a")
		if state == "focus":
			style.bg_color = Color.TRANSPARENT
		elif state != "normal":
			style.bg_color = style.bg_color.lightened(0.17)
		style.border_color = GOLD if state != "normal" else Color("99845c")
		style.set_border_width_all(2 if state == "focus" else 1)
		style.set_corner_radius_all(6)
		btn.add_theme_stylebox_override(state,style)
		btn.add_theme_color_override("font_" + ("color" if state == "normal" else state + "_color"),INK if primary else CREAM)
	btn.pressed.connect(callback)
	page.add_child(btn)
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
	_plate(Rect2(48,42,500,636),Color("10241ff5"))
	_label("Король гоблинов",83,78,445,36,GOLD)
	_label("Выберите поход или сыграйте одну карту.",84,146,435,18)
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
		_button(text + "   /   " + saved.story.title,84,204,426,_continue.bind(saved),true)
		_label("Новый поход заменит сохранение при выходе на первую карту.",84,265,430,15)
	else:
		_label("Начните новый поход. Между вылазками путь сохраняется автоматически.",84,210,423,18)
	_label("Сид мира",84,342,148,18,GOLD)
	seed_edit = LineEdit.new()
	seed_edit.text = "101"
	seed_edit.max_length = 10
	seed_edit.position = Vector2(210,331)
	seed_edit.size = Vector2(175,44)
	page.add_child(seed_edit)
	_button("Случайный",393,330,117,func(): seed_edit.text = str(randi_range(1,2147483647)))
	_button(Journey.STORIES[Journey.BELL].title,84,398,426,_new.bind(Journey.BELL),true)
	_button(Journey.STORIES[Journey.FEAST].title,84,456,426,_new.bind(Journey.FEAST))
	_button("Одиночная карта",84,552,426,_launch)
	_label("Esc   Привал и выход в меню",84,621,427,16,GOLD)

func _new(arc: String) -> void:
	if not seed_edit.text.is_valid_int() or int(seed_edit.text) < 1 or int(seed_edit.text) > 2147483647:
		seed_edit.clear()
		seed_edit.placeholder_text = "1 … 2147483647"
		return
	_continue(Journey.new(int(seed_edit.text),arc))

func _continue(saved: Journey) -> void:
	run = saved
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
	page.add_child(atlas)
	_plate(Rect2(958,150,302,460),INK)
	_label("ПЕРЕХОД %d / 4" % (run.history.size() + 1),974,163,266,15,GOLD)
	for i in range(run.choices().size()):
		var option: int = run.choices()[i]
		var button := _button(run.nodes[option].title,974,194+50*i,269,_select_route.bind(option))
		button.toggle_mode = true
		var active := button.get_theme_stylebox("pressed").duplicate() as StyleBoxFlat
		active.bg_color = Color("efc074")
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
	_plate(Rect2(220,85,840,550),Color("10241ff5"))
	_label("ЭПИЛОГ    /    " + run.story.title,262,127,760,28,GOLD)
	_label(run.ending(),262,198,740,22)
	for i in range(run.history.size()):
		var step: Dictionary = run.history[i]
		var result := "мирный проход" if step.anger == 0 else ("набег" if step.anger == 15 else "разорение")
		_label("%d.  %s — %s" % [i+1,run.nodes[step.id].title,result],262,352+i*34,735,19)
	_button("Главное меню",262,532,300,_menu,true)
	_warn_save()

func _warn_save() -> void:
	if pending != null:
		_label("Не удалось записать сохранение.",32,682,850,16,Color("ff997b"))

func _pause(lost := false) -> void:
	world.process_mode = Node.PROCESS_MODE_DISABLED
	_page(CAMP,0.47)
	_plate(Rect2(340,128,600,464),Color("10241ff5"))
	_label("Король погиб" if lost else "Привал",380,165,520,34,GOLD)
	if run != null:
		_label("При повторе или загрузке вы вернётесь к началу этой вылазки. Дорога уже выбрана.",380,238,510,18)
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
		if page == null and world.is_sim_active() and world.revive_open:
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
