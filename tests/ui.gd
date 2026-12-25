extends SceneTree

const Game = preload("res://scenes/Game.tscn")
const InputController = preload("res://scripts/game_input.gd")
var failures := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = Game.instantiate()
	game.save_path = "user://hud_%d.save" % Time.get_ticks_usec()
	root.add_child(game)
	game._new("bell")
	check(game.content != null and game.content.scale.is_equal_approx(Vector2(0.8, 0.8)), "menu screens not shrunk by 20%")
	var atlas = game.atlas
	game.routes[2].pressed.emit()
	check(game.atlas == atlas and game.selected == 2 and game.routes[2].button_pressed, "route selection rebuilt atlas")
	game.atlas.chosen.emit(1)
	check(game.selected == 1 and not game.routes[2].button_pressed, "atlas selection out of sync")
	game._depart()
	var world = game.world
	var hud = world.hud
	await process_frame
	await process_frame
	var top_bar: Control = hud.get_node("TopBar")
	check(top_bar.scale.is_equal_approx(Vector2(0.8, 0.8)) and is_equal_approx(top_bar.size.y * top_bar.scale.y, 62.4), "top bar not shrunk to 80%")
	for id in ["squad", "goals", "route", "inspector", "events"]:
		check(hud.panels.bodies[id].scale.is_equal_approx(Vector2(0.8, 0.8)), "side panel not shrunk: " + id)
	check(hud.panels.bodies.map.scale == Vector2.ONE, "minimap must keep its size")
	check((hud._action_buttons.values()[0] as Control).scale.is_equal_approx(Vector2(0.8, 0.8)), "action bar not shrunk")
	check(hud._insp_portrait.size == Vector2(54,54), "portrait overflow")
	for bar in [hud._carriers_bar, hud._king_hp_bar, hud._avg_mot_bar, hud._anger_bar, hud._insp_hp_bar, hud._insp_mot_bar]:
		check(bar.size.y > 0 and bar.size.y <= 7, "progress bar exceeds its row")
	check(hud._target_label("stim:0:@Node2D@185") == "Золото", "internal target id in inspector")
	world.selected_goblin = world.goblins[0]
	hud.update_goblin_info()
	check(hud._inspector_details.is_visible_in_tree() and not hud._inspector_help.visible, "missing selected unit")
	world.selected_goblin = null
	hud.update_goblin_info()
	check(hud._inspector_help.is_visible_in_tree() and not hud._inspector_details.visible, "missing inspector shortcuts")
	var regions := []
	for image in hud._action_icons.values():
		var icon := image.texture as AtlasTexture
		check(Rect2(Vector2.ZERO, icon.atlas.get_size()).encloses(icon.region), "action outside sprite sheet")
		check(not regions.has(icon.region), "duplicate action icon")
		regions.append(icon.region)
	for icon in hud._squad_icon_nodes:
		check(icon.size == Vector2(38,38), "squad icon overflow")
	var area := InputController.PLAY_AREA
	check(world.mission.action.get_global_rect().end.y <= area.position.y, "mission overlaps map")
	for zoom in [0.4, 1.0, 3.0]:
		world.camera.zoom = Vector2.ONE * zoom
		for point in [world.king.global_position, world.mission.finish]:
			world.camera.global_position = point
			world.input_controller._clamp_camera()
			world.camera.force_update_scroll()
			var screen: Vector2 = world.get_canvas_transform() * point
			check(area.grow(-30).has_point(screen), "hidden objective at zoom %s point %s screen %s area %s" % [zoom, point, screen, area])
	world._center_camera_on_king()
	await _panels(world)
	var mouse := InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.position = Vector2(150,400)
	world._unhandled_input(mouse)
	check(not world.king.has_target, "command through HUD")
	world._show_note("Один")
	world._show_note("Два")
	world._show_note("Три")
	check(hud._event_history == ["Один","Два","Три"], "lost simultaneous events")
	world.gold = 30
	world._toggle_upgrades_panel()
	var buy: Button = hud._upgrade_rows.royal_coin_purse.button
	check(buy.disabled, "upgrade too cheap")
	world.gold = 35
	hud.refresh_hud()
	check(not buy.disabled, "stale upgrade price")
	buy.pressed.emit()
	check(buy.disabled and world.gold == 0 and hud.upgrades_list.get_child_count() == 6, "purchase refresh")
	for i in range(25):
		world.fallen_goblins.append(world.goblins[0].make_snapshot())
	world._toggle_revive_panel()
	await process_frame
	await process_frame
	check(not world.upgrades_open and hud.revive_panel.visible, "two dialogs")
	check(hud.revive_panel.scale.is_equal_approx(Vector2(0.8, 0.8)) and hud.upgrades_panel.scale.is_equal_approx(Vector2(0.8, 0.8)), "modal screens not shrunk")
	var scroll := hud.revive_list.get_parent() as ScrollContainer
	check(scroll.get_v_scroll_bar().visible and hud.revive_panel.size.y <= 480, "fallen list overflow")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	game._input(esc)
	check(not world.revive_open and game.page == null, "Esc skipped dialog")
	hud.panels.toggle("route")
	game._menu()
	game._launch()
	check(game.world.hud.panels.tabs.route.visible, "layout lost on scene change")
	game.world._show_status("Победа")
	game.world._regenerate()
	check(not game.world.hud._status_panel.visible, "status left after restart")
	game.queue_free()
	DirAccess.remove_absolute(game.save_path)
	await process_frame
	print("[UI] failures=", failures)
	quit(1 if failures else 0)

func _click(point: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = down
		root.push_input(click, true)

func _tab() -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_TAB
		key.physical_keycode = KEY_TAB
		key.pressed = down
		root.push_input(key, true)

func _panels(world) -> void:
	var dock = world.hud.panels
	var controls = world.input_controller
	var normal: Rect2 = controls.play_area
	check(dock.bodies.size() == 6, "missing side panel")
	world.camera.global_position = Vector2(1400, 1100)
	world.camera.force_update_scroll()
	await process_frame
	for id in dock.bodies:
		var body: Control = dock.bodies[id]
		var point := body.get_global_rect().get_center()
		if point.y >= 626:
			point.y = 601
		check(not controls.accepts_map_point(point), "input through " + id)
		var header: Button = body.get_node("Collapse")
		_click(header.get_global_rect().get_center())
		await process_frame
		check(not body.visible and dock.tabs[id].visible, "collapse " + id)
		check(controls.accepts_map_point(point), "blocked after collapse " + id)
		var tab: Control = dock.tabs[id]
		check(not controls.accepts_map_point(tab.get_global_rect().get_center()), "input through tab")
		_click(tab.get_global_rect().get_center())
		await process_frame
		check(body.visible and not tab.visible, "expand " + id)
	dock.toggle("goals")
	_tab()
	await process_frame
	check(dock.overview and controls.play_area.size.x > 1200, "Tab did not expand map")
	world._show_note("Событие в обзоре")
	_tab()
	await process_frame
	check(not dock.overview and dock.folded == ["goals"], "Tab changed preferences")
	check(world.hud._event_labels.back().text == "Событие в обзоре", "hidden events lost")
	dock.toggle("goals")
	check(controls.play_area == normal, "camera bounds not restored")
	world.camera.zoom = Vector2.ONE
	world._center_camera_on_king()
	world.camera.force_update_scroll()
	for id in dock.bodies:
		dock.toggle(id)
		check(controls.play_area.size.x > normal.size.x, "viewport did not grow for " + id)
		check(controls.accepts_map_point(world.get_canvas_transform() * world.king.global_position), "hidden king after folding " + id)
		dock.toggle(id)
		check(controls.accepts_map_point(world.get_canvas_transform() * world.king.global_position), "hidden king after restoring " + id)
	dock.toggle_all()
	dock.toggle("map")
	check(dock.folded.size() == 5 and dock.bodies.map.visible, "restore one panel from overview")
	dock.toggle("map")
	dock.toggle_all()
	check(dock.folded.is_empty() and not dock.overview, "restore manually folded panels")
