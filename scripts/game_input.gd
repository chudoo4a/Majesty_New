extends RefCounted
## Обработка ввода, камера и полноэкранный режим, вынесенные из main.gd.
## Не меняет игровые правила: вызывает публичные методы main и обновляет камеру.


const Stimulus = preload("res://scripts/stimulus.gd")
const Goblin = preload("res://scripts/goblin.gd")
const Enemy = preload("res://scripts/enemy.gd")

# Открытое поле между панелями HUD в координатах виртуального экрана.
# Боковые панели уменьшены до 0.8 (314 -> 251.2 px), мини-карта остаётся 314 px.
const PLAY_AREA := Rect2(259.2, 62.4, 771.2, 582.4)

var play_area := PLAY_AREA
var main = null
var camera: Camera2D = null

func setup(main_ref) -> void:
	main = main_ref
	camera = Camera2D.new()
	camera.name = "Camera"
	main.add_child(camera)

func center_on_king() -> void:
	if main != null and main.king != null and camera != null:
		camera.global_position = main.king.global_position
		_clamp_camera(true)

## Перенос камеры в мировую точку (клик по миникарте) с теми же границами поля.
func focus_camera_on_world(world_pos: Vector2) -> void:
	if camera == null or main == null:
		return
	camera.global_position = world_pos
	_clamp_camera()
	camera.force_update_scroll()

func mouse_world_snapped() -> Vector2:
	if main == null or main.map == null:
		return Vector2.ZERO
	var world_pos: Vector2 = main.get_global_mouse_position()
	var cell: Vector2i = main.map.world_to_grid(world_pos)
	if main.map.is_walkable(cell):
		return world_pos
	var tc: Vector2i = main.map.find_nearest_walkable(cell)
	if tc == Vector2i(-1, -1):
		return main.king.global_position if main.king != null else world_pos
	return main.map.grid_to_world(tc) + Vector2(float(main.tile_size) / 2.0, float(main.tile_size) / 2.0)

func is_fullscreen() -> bool:
	var mode: int = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func set_fullscreen(enabled: bool) -> void:
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		if main != null:
			main._show_note("Полноэкранный режим (F11 — выйти)")
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if main != null:
			main._show_note("Оконный режим")

func exit_fullscreen() -> void:
	if is_fullscreen():
		set_fullscreen(false)

## Клик по карте при взведённом действии (вынесено для тестов). Возвращает true, если клик был обработан как действие.
func handle_map_left_click(world_pos: Vector2) -> bool:
	if main == null:
		return false
	if main.has_method("has_armed_action") and main.has_armed_action():
		if main.is_command_allowed():
			main.place_armed_action_at(world_pos)
		return true
	return false

func handle_camera_pan(delta: float) -> void:
	if camera == null:
		return
	var speed: float = 600.0 / camera.zoom.x
	var dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"): dir.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"): dir.x += 1
	if dir != Vector2.ZERO:
		camera.global_position += dir.normalized() * speed * delta
		_clamp_camera()

func layout_changed() -> void:
	play_area = main.hud.panels.map_area()
	if camera == null or not camera.is_inside_tree():
		return
	var keep_king := false
	if main.king != null:
		var point: Vector2 = main.get_canvas_transform() * main.king.global_position
		keep_king = camera.get_viewport_rect().has_point(point)
		if keep_king and not main.hud.panels.accepts_point(point):
			camera.global_position = main.king.global_position
	_clamp_camera(keep_king)
	camera.force_update_scroll()

func accepts_map_point(point: Vector2) -> bool:
	if not main.hud.panels.accepts_point(point):
		return false
	var pos: Vector2 = main.get_canvas_transform().affine_inverse() * point
	return Rect2(Vector2.ZERO, Vector2(main.map_width, main.map_height) * main.tile_size).has_point(pos)

func _clamp_camera(keep_king := false) -> void:
	if not camera.is_inside_tree():
		return
	# Края мира могут уходить под раму, но не внутрь игрового поля.
	var bounds: Vector2 = Vector2(main.map_width, main.map_height) * main.tile_size
	var center := camera.get_viewport_rect().size * 0.5
	var minimum := maxf(play_area.size.x / bounds.x, play_area.size.y / bounds.y)
	camera.zoom = Vector2.ONE * maxf(camera.zoom.x, minimum)
	var low := (center - play_area.position) / camera.zoom
	var high: Vector2 = bounds - (play_area.end - center) / camera.zoom
	var pos := camera.global_position.clamp(low, high.max(low))
	if keep_king and main.hud != null:
		var king_pos: Vector2 = main.king.global_position
		var screen_y: float = center.y + (king_pos.y - pos.y) * camera.zoom.y
		var safe: Rect2 = main.hud.panels.map_area(screen_y)
		var margin := 32.0
		pos.x = clampf(pos.x, king_pos.x + (center.x - safe.end.x + margin) / camera.zoom.x,
			king_pos.x + (center.x - safe.position.x - margin) / camera.zoom.x)
	camera.global_position = pos

func handle_unhandled_input(event: InputEvent) -> void:
	if main == null or camera == null:
		return
	if main.hud != null and event is InputEventMouse and not accepts_map_point(event.position):
		return
	if event is InputEventMouseButton:
		var mb_cancel := event as InputEventMouseButton
		if mb_cancel.pressed and mb_cancel.button_index == MOUSE_BUTTON_RIGHT \
				and main.has_method("has_armed_action") and main.has_armed_action():
			main.disarm_action()
			return
	if event.is_action_pressed("set_target"):
		if main.is_sim_active():
			main._set_target_at(main.get_global_mouse_position())

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom * 1.1).clamp(Vector2(0.4, 0.4), Vector2(3, 3))
				_clamp_camera()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom / 1.1).clamp(Vector2(0.4, 0.4), Vector2(3, 3))
				_clamp_camera()
			elif mb.button_index == MOUSE_BUTTON_LEFT and main.has_method("has_armed_action") and main.has_armed_action():
				# Взведённое действие из панели: клик по карте ставит его в эту точку.
				if main.is_command_allowed():
					main.place_armed_action_at(main.get_global_mouse_position())
			elif mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
				var world_pos: Vector2 = main.get_global_mouse_position()
				if main.is_sim_active() and main.king != null and world_pos.distance_to(main.king.global_position) < 40.0:
					main._king_rally_boost()
			elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.double_click:
				var world_pos2: Vector2 = main.get_global_mouse_position()
				if main.has_method("_open_trade_at_world") and main.is_sim_active() and main._open_trade_at_world(world_pos2):
					return
				var gob_clicked: bool = main._try_select_goblin(world_pos2)
				if not main.is_command_allowed():
					return
				if main.poi_spawn_mode != "":
					main._spawn_poi_at(world_pos2, main.poi_spawn_mode)
					main._set_poi_spawn_mode("")
				elif not gob_clicked:
					var marker: Node = main._find_reward_marker_near_point(world_pos2, 24.0)
					if marker != null:
						if mb.ctrl_pressed:
							main._cancel_reward_marker(marker)
						else:
							# Награда уже установлена: обычный клик не меняет её стоимость/цену.
							main._show_note("Награда установлена; Ctrl+ЛКМ — отменить")

	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.physical_keycode:
			KEY_R: main._regenerate()
			KEY_SPACE:
				main._toggle_debug_draw()
			KEY_F3:
				main._toggle_debug_draw()
			KEY_C:
				if main.is_sim_active(): main.king.attach_carrier()
			KEY_X:
				if main.is_sim_active(): main.king.detach_carrier()
			KEY_G:
				if main.is_command_allowed(): main._place_stimulus_at(main.get_global_mouse_position(), Stimulus.StimulusType.GOLD)
			KEY_H:
				if main.is_command_allowed(): main._place_stimulus_at(main.get_global_mouse_position(), Stimulus.StimulusType.FOOD)
			KEY_B:
				if main.is_command_allowed(): main._place_stimulus_at(main.get_global_mouse_position(), Stimulus.StimulusType.DRUM)
			KEY_V:
				if main.is_command_allowed(): main._place_stimulus_at(main.get_global_mouse_position(), Stimulus.StimulusType.WHIP)
			KEY_1:
				if main.is_sim_active(): main._try_spawn_goblin_paid(Goblin.GoblinType.PEON)
			KEY_2:
				if main.is_sim_active(): main._try_spawn_goblin_paid(Goblin.GoblinType.WARRIOR)
			KEY_3:
				if main.is_sim_active(): main._try_spawn_goblin_paid(Goblin.GoblinType.ARCHER)
			KEY_4:
				if main.is_sim_active(): main._try_spawn_goblin_paid(Goblin.GoblinType.DRUMMER)
			KEY_7:
				if main.is_sim_active(): main._spawn_enemy(Enemy.EnemyType.RAT, main._mouse_world_snapped())
			KEY_8:
				if main.is_sim_active(): main._spawn_enemy(Enemy.EnemyType.ARCHER, main._mouse_world_snapped())
			KEY_9:
				if main.is_sim_active(): main._spawn_enemy(Enemy.EnemyType.BRUTE, main._mouse_world_snapped())
			KEY_T:
				if main.is_command_allowed(): main._place_attack_bounty_at(main.get_global_mouse_position())
			KEY_E:
				if main.is_command_allowed(): main._place_explore_reward_at(main.get_global_mouse_position())
			KEY_F:
				if main.is_command_allowed():
					if main.has_method("command_village_raid_at"):
						main.command_village_raid_at(main.get_global_mouse_position())
					elif main.hud != null and main.hud.has_method("trigger_village_raid_at"):
						main.hud.trigger_village_raid_at(main.get_global_mouse_position())
			KEY_U:
				main._toggle_upgrades_panel()
			KEY_P:
				main._toggle_pause()
			KEY_Z:
				main._toggle_revive_panel()
			KEY_K:
				main._toggle_skill_tree()
			KEY_I:
				main._toggle_trade_panel()
			KEY_L:
				main._toggle_selected_leader()
			KEY_ESCAPE:
				if main.has_method("_close_top_window") and main._close_top_window():
					return
				if main.has_method("has_armed_action") and main.has_armed_action():
					main.disarm_action()
					return
				exit_fullscreen()
			KEY_F11:
				set_fullscreen(not is_fullscreen())
