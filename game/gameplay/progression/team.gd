extends RefCounted

var bp := 0


func credit(amount: int) -> void:
	assert(amount >= 0)
	bp += amount


func spend(cost: int) -> bool:
	if cost < 0 or cost > bp:
		return false
	bp -= cost
	return true
