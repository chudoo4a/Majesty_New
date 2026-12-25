extends RefCounted
## Казна и единые правила движения золота.
## Не зависит от сцены: Main хранит экземпляр и делегирует публичное свойство gold.

class_name GameEconomy

var gold: int = 0

func _init(initial_gold: int = 0) -> void:
	gold = maxi(0, initial_gold)

func reset(amount: int = 0) -> void:
	gold = maxi(0, amount)

func can_afford(cost: int) -> bool:
	return cost <= 0 or gold >= cost

## Списывает стоимость, если средств достаточно. Возвращает true при успехе.
func spend(cost: int) -> bool:
	var amount: int = maxi(0, cost)
	if gold < amount:
		return false
	gold -= amount
	return true

## Пополняет казну на неотрицательную сумму и возвращает фактическое начисление.
func earn(amount: int) -> int:
	var gain: int = maxi(0, amount)
	gold += gain
	return gain

## Возврат ранее уплаченного (не может уменьшить казну).
func refund(amount: int) -> int:
	return earn(amount)
