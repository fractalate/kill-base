extends Resource

const Effect := preload("res://gameplay/status/definition.gd")
const Values := preload("res://core/session/values.gd")
@export var effect: Effect
@export var chance: float = -1.0
@export var cooldown_ticks: int = -1


func snapshot() -> Dictionary:
	return {"effect": effect.snapshot() if effect else {}, "chance": chance, "cooldown_ticks": cooldown_ticks}


static func errors(value: Variant) -> PackedStringArray:
	var result := PackedStringArray()
	if not value is Dictionary or not Values.valid(value) or value.size() != 3 or not value.get("effect") is Dictionary:
		return PackedStringArray(["expected effect, chance and cooldown_ticks"])
	if Effect.from_snapshot(value.effect) == null:
		result.append("invalid effect definition")
	var chance_value: Variant = value.get("chance")
	if (not chance_value is float and not chance_value is int) or not is_finite(chance_value) or chance_value < 0 or chance_value > 1:
		result.append("chance must be an explicit ratio in [0,1]")
	if not value.get("cooldown_ticks") is int or value.cooldown_ticks < 0 or value.cooldown_ticks > 2147483647:
		result.append("cooldown_ticks must be an explicit nonnegative authority interval")
	return result


static func list_errors(value: Variant) -> PackedStringArray:
	if not value is Array:
		return PackedStringArray(["effects must be an array"])
	var result := PackedStringArray()
	var ids := {}
	for rule in value:
		result.append_array(errors(rule))
		if rule is Dictionary and rule.get("effect") is Dictionary:
			var id: String = rule.effect.get("id", "")
			if ids.has(id):
				result.append("duplicate effect in one producer: " + id)
			ids[id] = true
	return result
