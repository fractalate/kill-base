extends "res://gameplay/equipment/definition.gd"

@export var sprite: String
# Legacy sweep consumers read a detached single-level projection through these properties.
# Authored numbers live only in steps; malformed/missing data fails Catalog preflight.
var reach: float:
	get: return _property("reach")
var arc: float:
	get: return _property("arc")
var damage: int:
	get: return int(_property("damage"))
var interval: int:
	get: return int(_property("interval"))


func _property(field: String) -> float:
	if steps.is_empty() or not steps[0].get("weapon") is Dictionary:
		return 0.0
	var value: Variant = steps[0].weapon.get(field)
	return float(value) if (value is float or value is int) and is_finite(float(value)) else 0.0
