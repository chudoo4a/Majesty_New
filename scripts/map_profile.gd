extends Resource
class_name MapProfile
## Условия вылазки. Без профиля генератор сохраняет поведение одиночной игры.

@export_enum("meadow", "dark_forest", "bog", "rocky_ridge") var biome := "meadow"
@export var require_crossing := false

func accepts(start: Vector2i, finish: Vector2i, width: int, route: Array, ford: Vector2i) -> bool:
	if route.size() < 2 or route.front() == route.back() or finish.x - start.x < width * 0.5:
		return false
	return not require_crossing or (start.x < ford.x and ford.x < finish.x)
