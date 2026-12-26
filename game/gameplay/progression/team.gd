extends RefCounted

var bp := 0
var _committing := false
var transactions: Array[Dictionary] = []


func credit(amount: int) -> void:
	assert(amount >= 0)
	bp += amount


func spend(cost: int) -> bool:
	if _committing or cost < 0 or cost > bp:
		return false
	bp -= cost
	return true


# One serial debit + mutation boundary; callbacks must be synchronous and emit no events.
# Failed safe-clear/heal operations refund, and reentrant transactions cannot enter.
func commit(cost: int, apply: Callable, metadata: Dictionary) -> bool:
	if _committing or cost < 0 or cost > bp:
		return false
	_committing = true
	bp -= cost
	var accepted: bool = apply.call()
	if not accepted:
		bp += cost
	else:
		var transaction := metadata.duplicate(true)
		transaction.merge({"sequence": transactions.size() + 1, "cost": cost, "bp": bp})
		transactions.append(transaction)
	_committing = false
	return accepted
