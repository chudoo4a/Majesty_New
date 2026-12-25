extends Node2D
## Цель одной вылазки. Состояние похода меняется только после победы.
const Profile = preload("res://scripts/map_profile.gd")
var profile := Profile.new()
const Journey = preload("res://scripts/journey.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Stimulus = preload("res://scripts/stimulus.gd")
const Goal = Journey.Definition.Goal
var result := Journey.Result.new()
var goal: int

var journey: Journey
var region: Dictionary
var destination: Vector2
var finish: Vector2
var crossed := false
var holding := 0.0
var bell_rung := false
var near_finish := false
var action: Button
var caption: Label
var marker := "Выход"

func _init(run: Journey) -> void:
	journey = run
	region = run.nodes[run.active]
	goal = run.goal(run.active)
	profile.biome = region.biome
	profile.require_crossing = goal == Goal.CROSSING

func configure(world) -> void:
	world.start_seed = region.map_seed
	seed(world.start_seed)
	world.campaign_leaders = journey.leaders.duplicate(true)
	world.gold = world.START_GOLD + journey.carry_gold

func start(world) -> void:
	z_index = 20
	finish = world.map.grid_to_world(world.map.finish_cell) + Vector2.ONE * world.tile_size * 0.5
	destination = finish
	if goal == Goal.CROSSING:
		marker = "Брод" if region.biome == "bog" else "Мост"
		destination = world.map.grid_to_world(world.map.crossing) + Vector2.ONE * world.tile_size * 0.5
		if not journey.gift():
			world._spawn_enemy(Enemy.EnemyType.ROAD_RAIDER, destination)
	elif goal in [Goal.RING, Goal.HOLD]:
		marker = "Звонница" if goal == Goal.RING else "Печь"
	if journey.gift():
		var food := Stimulus.new()
		food.stimulus_type = Stimulus.StimulusType.FOOD
		food.food_kind = "ration"
		food.is_loot = true
		food.world = world
		food.global_position = destination if goal == Goal.CROSSING else world.king.global_position
		world.add_child(food)
		world.stimuli.append(food)
	world.add_human_anger(journey.alarm, "campaign")
	if journey.alarm >= 70:
		world._spawn_enemy(Enemy.EnemyType.ARCHER, finish)
	if journey.alarm >= 100:
		world._begin_punitive_alert()
	world.record_world_event("campaign_entry", {"arc":journey.arc, "seed":journey.world_seed,
		"region":region.id, "alarm":journey.alarm, "map_seed":region.map_seed})
	_build_panel(world)

func _build_panel(world) -> void:
	var panel := PanelContainer.new()
	world.hud.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -12
	panel.offset_bottom = -12
	var box := VBoxContainer.new()
	panel.add_child(box)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 15)
	caption.add_theme_color_override("font_color", Color("ffe1a1"))
	box.add_child(caption)
	var row := HBoxContainer.new()
	box.add_child(row)
	action = Button.new()
	action.focus_mode = Control.FOCUS_NONE
	action.pressed.connect(func(): order(world))
	row.add_child(action)
	var center := Button.new()
	center.text = "К королю"
	center.focus_mode = Control.FOCUS_NONE
	center.pressed.connect(world._center_camera_on_king)
	row.add_child(center)
	_update_panel()

func order(world) -> void:
	if goal == Goal.RING and near_finish:
		bell_rung = true
		return
	world._set_target_at(destination)

func _update_panel() -> void:
	caption.text = "  %d/4   %s    •    %s  " % [region.stage, region.title, marker]
	action.text = "Направить носилки"
	if near_finish and goal in [Goal.RING, Goal.HOLD]:
		if goal == Goal.RING:
			action.text = "Ударить в колокол"
		else:
			action.text = "До хлеба %d с" % ceili(journey.story.hold_seconds - holding)

func tick(world, delta: float) -> bool:
	var pos: Vector2 = world.king.global_position
	var radius: float = world.tile_size * 1.2
	if goal == Goal.CROSSING and not crossed:
		if pos.distance_to(destination) >= radius:
			return false
		crossed = true
		world.record_world_event("crossing_reached", {"name":marker})
		world._show_note("Переправа пройдена! Направьте носилки к выходу.")
		destination = finish
		marker = "Выход"
		queue_redraw()
		_update_panel()
	var was_near := near_finish
	near_finish = pos.distance_to(finish) < radius
	if goal not in [Goal.RING, Goal.HOLD]:
		return near_finish
	if was_near != near_finish:
		_update_panel()
	if not near_finish:
		holding = 0.0
		bell_rung = false
		return false
	if goal == Goal.RING:
		return bell_rung
	var old_seconds := ceili(journey.story.hold_seconds - holding)
	holding += delta
	if ceili(journey.story.hold_seconds - holding) != old_seconds:
		_update_panel()
	return holding >= journey.story.hold_seconds

func _draw() -> void:
	var gold := Color("ffd174")
	draw_arc(destination, 37, 0, TAU, 48, gold, 3.0, true)
	draw_rect(Rect2(destination + Vector2(-63,-69), Vector2(126,28)), Color("192d2b"))
	draw_string(ThemeDB.fallback_font, destination + Vector2(-63,-49), marker, HORIZONTAL_ALIGNMENT_CENTER, 126, 17, gold)
