extends RefCounted

# Target lifetime is independent of physics motion and cannot reroll an assignment.
var _assignment := {}
var _assigned := false
var target := {}
var spawned_at := 0


func assign(values: Dictionary) -> bool:
	if _assigned:
		return false
	_assignment = values.duplicate(true)
	_assigned = true
	return true


func assignment() -> Dictionary:
	return _assignment.duplicate(true)


func snapshot() -> Dictionary:
	return {"assignment": assignment(), "assigned": _assigned, "target": target.duplicate(true), "spawned_at": spawned_at}
