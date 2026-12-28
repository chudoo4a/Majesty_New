extends RefCounted
## Общие примитивы движения по пути для гоблинов, врагов, короля и карателей.
## Не зависит от сцены: принимает путь, индекс, позицию и бюджет шага.


const MIN_DIR_SQ := 0.0001

## Индекс первой точки пути: если старт уже почти в первой точке — пропускаем её.
static func start_index(path: PackedVector2Array, from: Vector2, snap_dist: float) -> int:
	if path.is_empty():
		return 0
	var idx: int = 0
	# Пропускаем стартовые точки, если они уже пройдены или лежат позади на маршруте.
	# Это предотвращает разворот назад, когда путь перестраивается от центра клетки.
	while idx < path.size() - 1:
		var p: Vector2 = path[idx]
		var next: Vector2 = path[idx + 1]
		var d: float = from.distance_to(p)
		var seg: Vector2 = next - p
		var seg_len2: float = seg.length_squared()
		var passed: bool = d < snap_dist
		if not passed and seg_len2 > 0.001:
			var t: float = clampf((from - p).dot(seg) / seg_len2, 0.0, 1.0)
			var proj: Vector2 = p + seg * t
			var perp: float = from.distance_to(proj)
			# Точка уже пройдена вдоль сегмента и агент близко к линии маршрута.
			if t > 0.05 and perp <= 18.0:
				passed = true
			# Агент уже ближе к следующей точке, чем к текущей, и находится рядом с маршрутом.
			elif from.distance_to(next) + 2.0 < d and perp <= 20.0:
				passed = true
		if passed:
			idx += 1
			continue
		break
	# Если осталась последняя точка и мы уже рядом — можно считать её пройденной.
	if idx == path.size() - 1 and from.distance_to(path[idx]) < snap_dist:
		return idx + 1
	return idx

static func is_finished(path: PackedVector2Array, path_index: int) -> bool:
	return path_index >= path.size()

static func arrived(path: PackedVector2Array, path_index: int, from: Vector2, target: Vector2, arrive_dist: float) -> bool:
	return path_index >= path.size() or from.distance_to(target) < arrive_dist

## Продвигает позицию вдоль пути на бюджет distance (пиксели за кадр).
## multi_waypoints=false повторяет поведение одного waypoint за вызов (гоблины, враги, король);
## multi_waypoints=true добирает остаток бюджета по следующим точкам (каратели).
## Вариант _into заполняет переданный словарь (без аллокации на каждый вызов в горячем цикле).
static func step_along_path_into(path: PackedVector2Array, path_index: int, pos: Vector2, distance: float, multi_waypoints: bool, out: Dictionary) -> void:
	var idx: int = path_index
	var cur: Vector2 = pos
	var budget: float = maxf(0.0, distance)
	var moved: float = 0.0
	var dir: Vector2 = Vector2.ZERO
	if idx >= path.size():
		out["position"] = cur
		out["path_index"] = idx
		out["moved"] = 0.0
		out["dir"] = dir
		return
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
		out["position"] = cur
		out["path_index"] = idx
		out["moved"] = moved
		out["dir"] = dir
		return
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
	out["position"] = cur
	out["path_index"] = idx
	out["moved"] = moved
	out["dir"] = dir


static func step_along_path(path: PackedVector2Array, path_index: int, pos: Vector2, distance: float, multi_waypoints: bool = false) -> Dictionary:
	var out: Dictionary = {"position": pos, "path_index": path_index, "moved": 0.0, "dir": Vector2.ZERO}
	step_along_path_into(path, path_index, pos, distance, multi_waypoints, out)
	return out
