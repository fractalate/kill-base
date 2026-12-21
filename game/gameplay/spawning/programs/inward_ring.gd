extends "res://gameplay/spawning/entry_program.gd"

# A reusable example: no named entries or fixed set of directions.
func configuration_error(encounter: Dictionary) -> String:
	var parameters: Dictionary = encounter.get("entry_parameters", {})
	for field in ["radius", "phase", "rotation_per_tick"]:
		var value: Variant = parameters.get(field, 0.0)
		if (not value is float and not value is int) or not is_finite(float(value)):
			return "entry_parameters.%s: expected finite number" % field
	if parameters.get("radius", 1.0) <= 0:
		return "entry_parameters.radius: expected positive pixels (omit for automatic radius)"
	return ""


func sample(encounter: Dictionary, index: int, tick: int, _rng: RandomNumberGenerator) -> Dictionary:
	var bounds := Rect2(world.Content.bounds)
	var parameters: Dictionary = encounter.get("entry_parameters", {})
	var radius: float = parameters.get("radius", bounds.size.length() / 2.0 + 64.0)
	var angle := TAU * index / float(encounter.count) + float(parameters.get("phase", 0.0))
	angle += (tick - encounter.tick) * float(parameters.get("rotation_per_tick", 0.0))
	var start := bounds.get_center() + Vector2.from_angle(angle) * radius
	return {"id": "ring_%d" % index, "start": start, "direction": start.direction_to(bounds.get_center())}
