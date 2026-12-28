extends Node

# Release templates start a scene and ignore the editor's -s option.
func _ready() -> void:
	_start.call_deferred()

func _start() -> void:
	var tree := get_tree()
	var player := load("res://tests/campaign_player.gd") as Script
	if player == null or not player.can_instantiate():
		tree.quit(1)
		return
	tree.set_script(player)
	queue_free()
