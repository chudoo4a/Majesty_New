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
	check(hud._insp_portrait.size == Vector2(54,54), "portrait overflow")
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
			check(area.grow(-30).has_point(screen), "hidden objective at zoom %s" % zoom)
	world._center_camera_on_king()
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
	var scroll := hud.revive_list.get_parent() as ScrollContainer
	check(scroll.get_v_scroll_bar().visible and hud.revive_panel.size.y <= 480, "fallen list overflow")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	game._input(esc)
	check(not world.revive_open and game.page == null, "Esc skipped dialog")
	game._menu()
	game._launch()
	game.world._show_status("Победа")
	game.world._regenerate()
	check(not game.world.hud._status_panel.visible, "status left after restart")
	game.queue_free()
	DirAccess.remove_absolute(game.save_path)
	await process_frame
	print("[UI] failures=", failures)
	quit(1 if failures else 0)
