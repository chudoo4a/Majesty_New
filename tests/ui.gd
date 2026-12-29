extends SceneTree

const Game = preload("res://scenes/Game.tscn")
const InputController = preload("res://scripts/game_input.gd")
const UI = preload("res://scripts/ui_style.gd")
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
	var panel_style := hud.panels.bodies.squad.get_theme_stylebox("panel") as StyleBoxTexture
	check(panel_style != null and is_equal_approx(panel_style.modulate_color.a, 0.65), "window backgrounds must be 35% transparent")
	var top_style := hud.get_node("TopBar").get_theme_stylebox("panel") as StyleBoxTexture
	check(top_style != null and is_equal_approx(top_style.modulate_color.a, 0.65), "top bar background must be 35% transparent")
	check(is_equal_approx(hud._gold_label.get_theme_color("font_color").a, 1.0), "label text must stay opaque")
	check(is_equal_approx(UI.SURFACE.a, 0.65), "shared window surface alpha")
	check(hud._insp_portrait.size == Vector2(54,54), "portrait overflow")
	for bar in [hud._carriers_bar, hud._king_hp_bar, hud._avg_mot_bar, hud._anger_bar, hud._insp_hp_bar, hud._insp_mot_bar]:
		check(bar.size.y > 0 and bar.size.y <= 7, "progress bar exceeds its row")
	check(hud._target_label("stim:0:@Node2D@185") == "Золото", "internal target id in inspector")
	world.selected_goblin = world.goblins[0]
	hud.update_goblin_info()
	check(hud._inspector_details.is_visible_in_tree() and not hud._inspector_help.visible, "missing selected unit")
	check(hud._insp_loadout != null and hud._loadout_item_cells.size() == 3 and hud._loadout_potion_cells.size() == 3, "loadout card: 3 item slots + 3 potion slots")
	check(hud._insp_scroll.visible and not hud._insp_items_scroll.visible, "inspector: overview tab visible by default")
	check(hud._insp_tab_overview.position.y >= 188 and hud._insp_tab_items.position.y >= 188 and hud._insp_loadout.get_parent() == hud._insp_items_scroll, "loadout card placed in items tab, not over header")
	hud._set_inspector_tab("items")
	check(hud._insp_items_scroll.visible and not hud._insp_scroll.visible, "inspector: items tab switches content")
	check(hud._loadout_item_cells[0].name.text == "пусто" and hud._loadout_effects_label.text == "Эффектов нет", "loadout card: empty state")
	for cc in hud._loadout_item_cells:
		check((cc.name as Label).get_theme_font_size("font_size") >= 10 and (cc.bonus as Label).get_theme_font_size("font_size") >= 10, "loadout card: readable font sizes")
	world.selected_goblin.gear_slots["right"] = {"id": "sword", "tier": 2}
	world.selected_goblin.potion_slots.append({"kind": "rage", "tier": 1, "count": 3})
	hud.update_goblin_info()
	check(hud._loadout_item_cells[0].name.text == "Стальной меч II" and hud._loadout_item_cells[0].bonus.text == "+9% урона в ближнем бою", "loadout card: item name and bonus")
	check("×3" in hud._loadout_potion_cells[0].name.text and hud._loadout_potion_cells[0].count.text == "готово" and hud._loadout_potion_cells[0].icon.texture != null and hud._loadout_item_cells[0].icon.texture != null, "loadout card: potion stack count, status and icons")
	check("занято 1/2" in hud._loadout_potions_header.text, "loadout card: occupied potion slots")
	world.selected_goblin.potion_buffs["rage"] = {"t": 9.4, "value": 0.2, "tier": 1}
	hud.update_goblin_info()
	check(hud._loadout_potion_cells[0].count.text == "• 10 с" and "Ярость 10 с" in hud._loadout_effects_label.text, "loadout card: active potion timer and effects line")
	world.selected_goblin.potion_buffs.clear()
	world.selected_goblin.gear_slots.clear()
	world.selected_goblin.potion_slots.clear()
	hud._set_inspector_tab("overview")
	hud.update_goblin_info()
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
	check(hud._event_history.slice(hud._event_history.size() - 3, hud._event_history.size()) == ["Один","Два","Три"], "lost simultaneous events")
	world.gold = 35
	world._toggle_upgrades_panel()
	var buy: Button = hud._upgrade_rows.royal_coin_purse.button
	check(buy.disabled, "upgrade too cheap")
	world.gold = 40
	hud.refresh_hud()
	check(not buy.disabled, "stale upgrade price")
	buy.pressed.emit()
	check(buy.disabled and world.gold == 0 and hud.upgrades_list.get_child_count() == world.king_upgrades_order.size() + 1, "purchase refresh")
	check(hud._upgrades_patent_header != null and hud._upgrades_patent_header.text.begins_with("ПАТЕНТЫ ЛАВКИ И КУЗНИ"), "patents section header")
	var up_scroll := hud.upgrades_list.get_parent() as ScrollContainer
	check(up_scroll != null, "upgrades list is scrollable (new king upgrades not clipped)")
	for uid: String in ["iron_frame", "repair_kit", "watchtower"]:
		check(hud._upgrade_rows.has(uid), "king upgrade row present in menu: " + uid)
	up_scroll.scroll_vertical = 9999
	await process_frame
	await process_frame
	var wt_btn: Button = hud._upgrade_rows.watchtower.button
	check(wt_btn != null and wt_btn.get_global_rect().intersects(up_scroll.get_global_rect()), "watchtower upgrade row scrolls into view")
	world._toggle_trade_panel()
	await process_frame
	check(world.trade_open and hud.trade_panel.visible and not world.upgrades_open, "trade panel opens and closes upgrades")
	check(hud.trade_panel.scale.is_equal_approx(Vector2(0.8, 0.8)), "trade panel shrunk")
	check("ЛАВКА" in hud.trade_text.text and "КУЗНЯ" in hud.trade_text.text and "Ярость" in hud.trade_text.text and "Броня" in hud.trade_text.text, "trade panel content")
	check("Купить" not in hud.trade_text.text, "trade panel is read-only")
	world._toggle_upgrades_panel()
	check(world.upgrades_open and not world.trade_open and not hud.trade_panel.visible, "upgrades closes trade panel")
	world._toggle_trade_panel()
	var esc_trade := InputEventKey.new()
	esc_trade.physical_keycode = KEY_ESCAPE
	esc_trade.pressed = true
	game._input(esc_trade)
	check(not world.trade_open and not hud.trade_panel.visible and game.page == null, "Esc closes trade panel")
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
	# P → I → Esc: верхнее окно закрывается раньше паузы, пауза остаётся.
	var kp := InputEventKey.new(); kp.physical_keycode = KEY_P; kp.pressed = true
	var ki := InputEventKey.new(); ki.physical_keycode = KEY_I; ki.pressed = true
	var kk := InputEventKey.new(); kk.physical_keycode = KEY_K; kk.pressed = true
	world.input_controller.handle_unhandled_input(kp)
	check(world.paused and not world.is_sim_active(), "P pauses simulation")
	world.input_controller.handle_unhandled_input(ki)
	check(world.trade_open and world.paused, "I opens trade while paused")
	game._input(esc)
	check(not world.trade_open and not hud.trade_panel.visible and world.paused and game.page == null, "Esc closes trade while paused and keeps pause")
	# На паузе разрешённые действия (размещение стимула) остаются доступны.
	world.gold = 60
	var food_cost: int = int(world.stim_costs.get(Stimulus.StimulusType.DRUM, 0))
	check(world._place_stimulus_at(world.king.global_position, Stimulus.StimulusType.DRUM) and world.gold == 60 - food_cost, "paused command placement still works and charges once")
	world.input_controller.handle_unhandled_input(kp)
	check(not world.paused and world.is_sim_active(), "P resumes simulation")
	# K → Esc закрывает навыки; повторный Esc открывает привал, ещё один — возвращает в игру.
	world.selected_goblin = world.goblins[0]
	hud.update_goblin_info()
	world.input_controller.handle_unhandled_input(kk)
	check(world.skill_tree_open, "K opens skill tree")
	game._input(esc)
	check(not world.skill_tree_open and game.page == null, "Esc closes skill tree before pause")
	game._input(esc)
	check(game.page != null, "second Esc opens camp when allowed")
	game._input(esc)
	check(game.page == null and world.is_sim_active(), "Esc closes camp page")
	# Одна и та же команда через HUD и прямой путь бота: стоимость проверяется и списывается один раз.
	world.gold = 80
	var food_before: int = world._count_active_stimuli(Stimulus.StimulusType.FOOD)
	var gold_before_food: int = world.gold
	var food_btn: Button = hud._action_buttons[Stimulus.StimulusType.FOOD]
	food_btn.pressed.emit()
	check(world.armed_action_type == int(Stimulus.StimulusType.FOOD), "HUD food button arms placement mode")
	check(world.gold == gold_before_food and world._count_active_stimuli(Stimulus.StimulusType.FOOD) == food_before, "arming action does not charge or place")
	check(hud._armed_action_type == int(Stimulus.StimulusType.FOOD) and hud._cursor_textures.has(Stimulus.StimulusType.FOOD), "armed action gets icon cursor texture")
	var food_place_pos: Vector2 = world.king.global_position + Vector2(60, 0)
	check(world.input_controller.handle_map_left_click(food_place_pos), "map click is handled by armed action")
	var spent_food: int = int(world.stim_costs.get(Stimulus.StimulusType.FOOD, 0))
	check(world.gold == gold_before_food - spent_food and world._count_active_stimuli(Stimulus.StimulusType.FOOD) == food_before + 1, "armed HUD food order charges once on map click")
	check(world.armed_action_type == -1 and hud._armed_action_type == -1, "armed action clears after placement")
	var gold_after_hud: int = world.gold
	check(not world._place_stimulus_at(world.king.global_position, Stimulus.StimulusType.FOOD) and world.gold == gold_after_hud and world._count_active_stimuli(Stimulus.StimulusType.FOOD) == food_before + 1, "bot repeat of same order blocked without double charge")
	# Клик по миникарте переносит камеру в выбранную точку карты.
	var mm = hud._minimap
	check(mm != null and mm.mouse_filter == Control.MOUSE_FILTER_STOP, "minimap accepts mouse clicks")
	var cam_before: Vector2 = world.camera.global_position
	check(mm.focus_camera_at(mm.size * Vector2(0.85, 0.5)), "minimap click focuses camera")
	check(world.camera.global_position.distance_to(cam_before) > 1.0, "minimap click moves camera")
	var hire_n: int = world.get_goblins().size()
	world.gold = 50
	var peon_cost: int = int(world.goblin_spawn_costs.get(Goblin.GoblinType.PEON, 0))
	check(world._try_spawn_goblin_paid(Goblin.GoblinType.PEON) and world.gold == 50 - peon_cost and world.get_goblins().size() == hire_n + 1, "hire command charges once")
	world.gold = 0
	check(not world._try_spawn_goblin_paid(Goblin.GoblinType.PEON) and world.get_goblins().size() == hire_n + 1, "hire refusal leaves roster untouched")
	hud.panels.toggle("route")
	game._menu()
	game._launch()
	check(game.world.hud.panels.tabs.route.visible, "layout lost on scene change")
	game.world._show_status("Победа")
	game.world._regenerate()
	check(game.world.goblins[0].stable_id == 0, "spawn order did not reset")
	check(not game.world.hud._status_panel.visible, "status left after restart")
	await _layout_and_resize_test(game.world, game.world.hud)
	seed(12345)
	var expected := randi()
	seed(12345)
	game.world.spawn_damage_number(Vector2.ZERO, 3)
	check(randi() == expected, "damage text consumed gameplay randomness")
	game.queue_free()
	DirAccess.remove_absolute(game.save_path)
	await process_frame
	if DisplayServer.get_name() == "headless":
		var sim = load("res://scenes/Main.tscn").instantiate()
		sim.configure_simulation(true)
		root.add_child(sim)
		await process_frame
		await process_frame
		check(not sim.visible and sim.hud.get_script() == preload("res://scripts/null_hud.gd"), "simulation renders the scene or HUD")
		check(sim.map.get_chunk_stats().built == 0, "simulation built map textures")
		check(sim._world_time > 0 and not sim.stim_cd_left.is_empty(), "simulation did not initialize")
		var stones: Array = sim.get_stimuli("stone")
		check(not stones.is_empty() and not stones[0].is_processing(), "static stones still tick in simulation")
		var wild := Stimulus.new()
		wild.stimulus_type = Stimulus.StimulusType.FOOD
		wild.food_kind = "wild"
		sim.add_child(wild)
		check(not wild.is_processing() and wild.take(), "wild food should be idle but collectible")
		var gold := Stimulus.new()
		sim.add_child(gold)
		var temporary := Stimulus.new()
		temporary.stimulus_type = Stimulus.StimulusType.STONE
		temporary.lifetime = 10.0
		sim.add_child(temporary)
		await process_frame
		check(gold._t > 0.0 and temporary.lifetime < 10.0, "gold age or resource lifetime stopped")
		var count: int = sim.goblins.size()
		var restored = sim._spawn_goblin_from_snapshot(sim.goblins[0].make_snapshot(), Vector2.ZERO)
		check(restored.stable_id == count, "restored goblin reused a formation number")
		sim.queue_free()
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

func _layout_and_resize_test(world, hud) -> void:
	var dock = hud.panels
	var insp: Control = dock.bodies.inspector
	var ev: Control = dock.bodies.events
	var map_panel: Control = dock.bodies.map
	var top_bar: Control = hud._top_bar
	var ir: Rect2 = hud._panel_visual_rect(insp)
	var er: Rect2 = hud._panel_visual_rect(ev)
	check(is_equal_approx(er.position.y, ir.end.y), "events top not aligned to inspector bottom")
	check(is_equal_approx(er.end.y, hud._field_bottom()), "events bottom not at bottom panel start")
	check(is_equal_approx(er.size.x, ir.size.x), "events width differs from inspector")
	root.size = Vector2i(1600, 720)
	await process_frame
	await process_frame
	check(is_equal_approx(root.get_visible_rect().size.x, 1600.0), "viewport did not expand to 1600")
	check(is_equal_approx(top_bar.size.x * top_bar.scale.x, 1600.0), "top bar not anchored to viewport width")
	ir = hud._panel_visual_rect(insp)
	check(is_equal_approx(ir.end.x, 1600.0 - 8.0), "inspector not anchored right")
	er = hud._panel_visual_rect(ev)
	check(is_equal_approx(er.end.x, 1600.0 - 8.0), "events not anchored right")
	check(is_equal_approx(er.end.y, hud._field_bottom()), "events not stretched after width change")
	var mr: Rect2 = hud._panel_visual_rect(map_panel)
	check(is_equal_approx(mr.position.y + mr.size.y, 720.0 - 4.0), "minimap not anchored bottom-left")
	var first: Control = hud._action_buttons.values()[0]
	var last: Control = hud._action_buttons.values()[hud._action_buttons.size() - 1]
	var center_x: float = (first.position.x + last.position.x + last.size.x * last.scale.x) * 0.5
	check(absf(center_x - 800.0) < 2.0, "action bar not centered in wider viewport")
	root.size = Vector2i(1280, 900)
	await process_frame
	await process_frame
	check(is_equal_approx(root.get_visible_rect().size.y, 900.0), "viewport did not expand vertically")
	er = hud._panel_visual_rect(ev)
	check(is_equal_approx(er.end.y, 900.0 - hud.BOTTOM_BAR_H), "events not stretched to bottom panel at 900")
	check(er.size.y > 201.6, "events did not grow with viewport height")
	ir = hud._panel_visual_rect(insp)
	check(is_equal_approx(er.position.y, ir.end.y), "events moved off inspector bottom")
	mr = hud._panel_visual_rect(map_panel)
	check(is_equal_approx(mr.position.y + mr.size.y, 900.0 - 4.0), "minimap not anchored to bottom after resize")
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	check(root.get_visible_rect().size == Vector2(1280, 720), "viewport restore failed")
	var handle = null
	for h in hud._panel_grips["events"]:
		if h.corner == 2:
			handle = h
	check(handle != null, "events bottom-left resize handle missing")
	er = hud._panel_visual_rect(ev)
	var start_size: Vector2 = er.size
	handle.begin_drag_at(Vector2.ZERO)
	handle.drag_to(Vector2(-20.0, -20.0))
	handle.end_drag()
	er = hud._panel_visual_rect(ev)
	check(absf(er.size.x - (start_size.x + 20.0)) < 0.5 and absf(er.size.y - (start_size.y - 20.0)) < 0.5, "events resize failed")
	check(absf(er.end.x - (1280.0 - 8.0)) < 0.5, "events right edge moved during resize")
	check(hud._events_custom, "events custom resize flag missing")
	check(absf(handle.position.x - er.position.x) < 0.5 and absf(handle.position.y - (er.end.y - handle.size.y)) < 0.5, "resize grip did not follow")
	hud.set_revive_open(true)
	await process_frame
	check(hud.revive_panel.visible, "revive did not open for resize test")
	var rh = null
	for h in hud._panel_grips["revive"]:
		if h.corner == 3:
			rh = h
	check(rh != null and rh.visible, "revive resize grip missing")
	var rs: Vector2 = hud.revive_panel.size
	rh.begin_drag_at(Vector2.ZERO)
	rh.drag_to(Vector2(30.0, 20.0))
	rh.end_drag()
	check(absf(hud.revive_panel.size.x - (rs.x + 30.0 / 0.8)) < 1.0 and absf(hud.revive_panel.size.y - (rs.y + 20.0 / 0.8)) < 1.0, "modal resize failed")
	hud.set_revive_open(false)
	dock.toggle("squad")
	check(not dock.bodies.squad.visible, "squad did not fold")
	for h in hud._panel_grips["squad"]:
		check(not h.visible, "folded panel grip still visible")
	dock.toggle("squad")
