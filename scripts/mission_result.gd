extends RefCounted
class_name MissionResult
## Игровые последствия одной попытки. Повтор создаёт новый результат.
var won := false
var gold := 0
var leaders: Array[Dictionary] = []
var looted_buildings := 0
var raided_villages: Array[int] = []

func anger() -> int:
	if not raided_villages.is_empty():
		return 35
	return 15 if looted_buildings > 0 else 0
