extends RefCounted

const Damage := preload("res://gameplay/combat/damage_calculator.gd")


static func errors(steps: Variant) -> PackedStringArray:
	var problems := PackedStringArray()
	if not steps is Array:
		return PackedStringArray(["expected upgrade step array"])
	var previous: Array = []
	for step in steps:
		if (not step is Dictionary or step.size() != 3
				or not step.get("cost") is int or step.cost < 0 or step.cost > 1000000000
				or not step.get("hold_ticks") is int or step.hold_ticks < 1 or step.hold_ticks > 1000000
				or not step.get("paths") is Dictionary or step.paths.is_empty()):
			return PackedStringArray(["each step requires cost 0..1000000000, hold_ticks 1..1000000 and nonempty paths only"])
		for path in previous:
			if not step.paths.has(path):
				problems.append("later steps must continue every existing path: " + path)
		for path in step.paths:
			if not path is String or path.is_empty() or path == "base":
				problems.append("path IDs must be nonempty and cannot be base")
			var effect: Variant = step.paths[path]
			if (not effect is Dictionary or effect.size() != 4
					or not effect.get("label") is String or effect.label.is_empty()
					or not effect.get("max_hp") is int or effect.max_hp < 1 or effect.max_hp > 1000000000
					or not effect.get("functions") is Array or not effect.get("gun") is Dictionary):
				return PackedStringArray(["each path requires label, positive integer max_hp, functions and gun only"])
			if effect.functions.any(func(tag): return not tag is String or tag.is_empty() or effect.functions.count(tag) > 1):
				problems.append("functions must be unique nonempty tags")
			if effect.gun.is_empty():
				if "attack" in effect.functions:
					problems.append("attack function requires a gun")
			else:
				var gun: Dictionary = effect.gun
				for problem in preload("res://gameplay/status/application_rule.gd").list_errors(gun.get("effects", [])):
					problems.append("gun.effects: " + problem)
				if (gun.size() != (5 if gun.has("effects") else 4) or not Damage.number(gun.get("reach")) or gun.reach <= 0 or gun.reach > 1000000
						or not gun.get("interval") is int or gun.interval < 1 or gun.interval > 1000000
						or not Damage.component_errors(gun.get("damage")).is_empty()
						or not Damage.number(gun.get("critical_chance")) or gun.critical_chance < 0 or gun.critical_chance > 1
						or "attack" not in effect.functions):
					problems.append("gun requires attack function, positive reach/interval, valid damage and critical_chance 0..1")
		previous = step.paths.keys()
	return problems
