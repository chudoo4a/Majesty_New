extends SceneTree
const Journey = preload("res://scripts/journey.gd")
const Map = preload("res://scripts/map_generator.gd")
const Mission = preload("res://scripts/mission.gd")

func _init() -> void:
	var map := Map.new()
	var failures := 0
	for value in [101,1,2,3,4,5,6,7,8,9]:
		var run := Journey.new(value, Journey.BELL)
		for id in range(1,8):
			run.active = id
			var mission := Mission.new(run)
			map.profile = mission.profile
			mission.free()
			map.map_seed = run.nodes[id].map_seed
			map.generate()
			var ok: bool = map.generation_report.profile_valid
			ok = ok and map.get_region_at_cell(map.start_cell) != map.get_region_at_cell(map.finish_cell)
			ok = ok and map.finish_cell.x - map.start_cell.x >= map.map_width / 2
			if id in [3,4]:
				ok = ok and map.crossing in map.route_cells and map.crossing in map.river_cells and map.crossing in map.ford_cells
				ok = ok and not map.astar.get_id_path(map.start_cell, map.crossing).is_empty()
				ok = ok and not map.astar.get_id_path(map.crossing, map.finish_cell).is_empty()
			if not ok:
				push_error("route seed=%d region=%d" % [value,id])
				failures += 1
			map.profile = null
			map.generate()
			if map.crossing.x >= 0 or map.astar.get_id_path(map.start_cell, map.finish_cell).is_empty():
				failures += 1
	map.free()
	print("[MAPS] failures=", failures)
	quit(1 if failures else 0)
