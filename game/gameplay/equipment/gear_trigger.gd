extends RefCounted

const Damage := preload("res://gameplay/combat/damage_calculator.gd")
const Status := preload("res://gameplay/status/definition.gd")


static func errors(value: Variant) -> PackedStringArray:
	if not value is Dictionary or value.size() != 5 or value.get("event") != "attack_completed" or not value.get("every") is int or value.every < 1 or value.every > 1000000 or not value.get("cooldown_ticks") is int or value.cooldown_ticks < 0 or not value.get("max_depth") is int or value.max_depth < 1 or value.max_depth > 64 or not value.get("effect") is Dictionary:
		return PackedStringArray(["trigger: expected attack_completed, every, cooldown_ticks, max_depth and effect only"])
	var effect: Dictionary = value.effect
	match effect.get("kind"):
		"repeat_attack":
			if effect.size() != 4 or not effect.get("delay_ticks") is int or effect.delay_ticks < 1 or effect.delay_ticks > 1000000 or not Damage.number(effect.get("factor")) or effect.factor <= 0 or effect.factor > 1 or effect.get("critical_policy") != "inherit":
				return PackedStringArray(["trigger.effect: expected delayed reduced repeat with explicit inherit critical policy"])
		"status":
			if effect.size() != 2 or not effect.get("definition") is Dictionary or Status.from_snapshot(effect.definition) == null:
				return PackedStringArray(["trigger.effect.definition: expected complete valid StatusDefinition snapshot"])
		_: return PackedStringArray(["trigger.effect.kind: unsupported gear effect"])
	return PackedStringArray()
