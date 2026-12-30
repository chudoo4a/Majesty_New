extends Node2D
const RunMetrics = preload("res://scripts/run_metrics.gd")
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
const Living = preload("res://scripts/living_world.gd")
const RaidController = preload("res://scripts/tactical/raid_controller.gd")
var local := Journey.State.Region.new()
var patrols := RaidController.new()
var region: Dictionary
var destination: Vector2
var finish: Vector2
var crossed := false
var holding := 0.0
var bell_rung := false
var expedition = null
var near_finish := false
var action: Button
var caption: Label
var marker := "Выход"
var _panel_row: Control = null
var _panel_world: Node = null
var _panel_cd: float = 0.0

func _init(run: Journey) -> void:
	journey = run
	region = run.nodes[run.active]
	if run.living != null:
		result.living = run.living.fork()
		local = result.living.regions[run.active]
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
	elif goal in [Goal.PORTAL, Goal.RITUAL]:
		marker = "Портал" if goal == Goal.PORTAL else "Обряд"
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
	var row := HBoxContainer.new()
	row.name = "MissionControls"
	row.position = Vector2(404.8, 4.0)
	row.size = Vector2(588, 26)
	row.scale = Vector2.ONE * 0.8
	row.pivot_offset = Vector2.ZERO
	row.add_theme_constant_override("separation", 8)
	world.hud.add_child(row)
	_panel_row = row
	_panel_world = world
	_layout_row()
	if not world.hud.layout_changed.is_connected(_layout_row):
		world.hud.layout_changed.connect(_layout_row)
	caption = Label.new()
	caption.clip_text = true
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", Color("ffe1a1"))
	row.add_child(caption)
	action = Button.new()
	world.hud._style_compact_button(action, 13)
	action.custom_minimum_size.x = 166
	action.pressed.connect(order.bind(world))
	row.add_child(action)
	var center := Button.new()
	center.text = "К королю"
	world.hud._style_compact_button(center, 13)
	center.pressed.connect(world._center_camera_on_king)
	row.add_child(center)
	_update_panel()

func _layout_row() -> void:
	if _panel_row == null or not is_instance_valid(_panel_row) or _panel_world == null or not is_instance_valid(_panel_world):
		return
	var vp := _panel_world.get_viewport()
	if vp == null:
		return
	var view: Vector2 = vp.get_visible_rect().size
	_panel_row.position = Vector2((view.x - _panel_row.size.x * _panel_row.scale.x) * 0.5, 4.0)

func order(world) -> void:
	if goal == Goal.RING and near_finish:
		bell_rung = true
		return
	world._set_target_at(destination)

func _update_panel() -> void:
	caption.text = "  %d/4   %s    •    %s  " % [region.stage, region.title, marker]
	if expedition != null and goal in [Goal.PORTAL, Goal.RITUAL] and expedition.has_method("progress_text"):
		caption.text = "  %d/4   %s    •    %s  " % [region.stage, region.title, expedition.progress_text()]
	action.text = "Направить носилки"
	action.disabled = false
	if near_finish and goal in [Goal.RING, Goal.HOLD]:
		if goal == Goal.RING:
			action.text = "Ударить в колокол"
		else:
			action.disabled = true
			action.text = "До хлеба %d с" % maxi(0, ceili(journey.story.hold_seconds - holding))

func tick(world, delta: float) -> bool:
	if goal in [Goal.PORTAL, Goal.RITUAL]:
		if expedition != null:
			# Панель обновляется 5 раз/с, а не каждый кадр (иначе layout каждый тик).
			_panel_cd -= delta
			if _panel_cd <= 0.0:
				_panel_cd = 0.2
				_update_panel()
			return expedition.is_won()
		return false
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
	if RunMetrics.data_only:
		return
	var gold := Color("ffd174")
	draw_arc(destination, 37, 0, TAU, 48, gold, 3.0, true)
	draw_rect(Rect2(destination + Vector2(-63,-69), Vector2(126,28)), Color("192d2b"))
	draw_string(ThemeDB.fallback_font, destination + Vector2(-63,-49), marker, HORIZONTAL_ALIGNMENT_CENTER, 126, 17, gold)

func capture(world) -> void:
	for village in world.villages:
		village.capture_farm()

func update_living_world(world, delta: float) -> void:
	if result.living == null or not world.is_sim_active():
		return
	patrols.update(world)
	var state := result.living
	if state.elapsed + delta + 0.00000001 < Living.PERIOD:
		state.elapsed += delta
		return
	capture(world)
	Living.advance(state, journey.nodes, delta, region.id, _apply_turn.bind(world))

func _apply_turn(world) -> void:
	var state := result.living
	for village in world.villages:
		village.apply_harvest()
	for camp in world.lairs:
		camp.apply_training()
	for event in local.events.duplicate():
		if event.kind == "raid_order":
			patrols.send_raid(world, local.villages[event.subject])
	for id in [region.id] + region.next:
		var events: Array = state.regions[id].events
		for i in range(events.size()-1,-1,-1):
			if not events[i].text.is_empty():
				world._show_note(journey.nodes[id].title + " · " + events[i].text)
				return
