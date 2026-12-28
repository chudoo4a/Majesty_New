extends Node
## Заглушка HUD для headless data-only прогонов (симуляторы/бот):
## интерфейс не строится, все вызовы — no-op. Полевые свойства совпадают
## с GameHud, чтобы null-проверки в main.gd/mission.gd работали без изменений.

signal layout_changed

class Panels:
	func map_area(_screen_y: float = 0.0) -> Rect2:
		return Rect2(0.0, 0.0, 1280.0, 720.0)
	func accepts_point(_p: Vector2) -> bool:
		return true

var main = null
var panels = Panels.new()
var info_label = null
var goblin_info_label = null
var status_label = null
var lair_mode_label = null
var revive_panel = null
var revive_list = null
var upgrades_panel = null
var trade_panel = null
var upgrades_list = null

func setup(main_ref) -> void:
	main = main_ref
	name = "HUD"

func refresh_hud() -> void:
	pass

func refresh_upgrades_ui() -> void:
	pass

func refresh_revive_ui(_squad_size: int = -1, _leaders: int = -1) -> void:
	pass

func refresh_skill_tree_ui() -> void:
	pass

func set_trade_open(_open: bool) -> void:
	pass

func refresh_trade_ui() -> void:
	pass

func update_goblin_info() -> void:
	pass

func add_event(_msg: String) -> void:
	pass

func reset_events() -> void:
	pass

func show_status(_text: String) -> void:
	pass

func clear_status() -> void:
	pass

func set_pause_active(_active: bool) -> void:
	pass

func set_upgrades_open(_open: bool) -> void:
	pass

func set_revive_open(_open: bool) -> void:
	pass

func set_skill_tree_open(_open: bool) -> void:
	pass

func _style_compact_button(_node: Variant = null, _font_size: int = 0) -> void:
	pass

func trigger_village_raid_at(_pos: Variant = null) -> void:
	pass
