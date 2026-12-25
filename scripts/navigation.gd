extends RefCounted
## Общие примитивы движения по пути для гоблинов, врагов, короля и карателей.
## Не зависит от сцены: принимает путь, индекс, позицию и бюджет шага.

class_name Navigation

const MIN_DIR_SQ := 0.0001

## Индекс первой точки пути: если старт уже почти в первой точке — пропускаем её.
static func start_index(path: PackedVector2Array, from: Vector2, snap_dist: float) -> int:
	if path.size() > 0 and from.distance_to(path[0]) < snap_dist:
		return 1
	return 0

static func is_finished(path: PackedVector2Array, path_index: int) -> bool:
	return path_index >= path.size()

static func arrived(path: PackedVector2Array, path_index: int, from: Vector2, target: Vector2, arrive_dist: float) -> bool:
	return path_index >= path.size() or from.distance_to(target) < arrive_dist

## Продвигает позицию вдоль пути на бюджет distance (пиксели за кадр).
## multi_waypoints=false повторяет поведение одного waypoint за вызов (гоблины, враги, король);
## multi_waypoints=true добирает остаток бюджета по следующим точкам (каратели).
static func step_along_path(path: PackedVector2Array, path_index: int, pos: Vector2, distance: float, multi_waypoints: bool = false) -> Dictionary:
	var idx: int = path_index
	var cur: Vector2 = pos
	var budget: float = maxf(0.0, distance)
	var moved: float = 0.0
	var dir: Vector2 = Vector2.ZERO
	if idx >= path.size():
		return {"position": cur, "path_index": idx, "moved": 0.0, "dir": dir}
	if not multi_waypoints:
		var next: Vector2 = path[idx]
		var to_next: Vector2 = next - cur
		var dist: float = to_next.length()
		if dist <= budget:
			if to_next.length_squared() > MIN_DIR_SQ:
				dir = to_next.normalized()
			cur = next
			idx += 1
			moved = dist
		else:
			if dist > MIN_DIR_SQ:
				dir = to_next.normalized()
				cur += dir * budget
				moved = budget
		return {"position": cur, "path_index": idx, "moved": moved, "dir": dir}
	while budget > 0.0 and idx < path.size():
		var next2: Vector2 = path[idx]
		var to_next2: Vector2 = next2 - cur
		var d2: float = to_next2.length()
		if d2 <= budget:
			if to_next2.length_squared() > MIN_DIR_SQ:
				dir = to_next2.normalized()
			cur = next2
			moved += d2
			budget -= d2
			idx += 1
		else:
			if d2 > 0.001:
				dir = to_next2.normalized()
				cur += dir * budget
				moved += budget
			budget = 0.0
			break
	return {"position": cur, "path_index": idx, "moved": moved, "dir": dir}
