extends "res://core/content_registry/definition.gd"

# Each entry is the complete contribution at that level, never an implicit increment.
const Stats := preload("res://gameplay/stats/stat_set.gd")
const Values := preload("res://core/session/values.gd")
const Damage := preload("res://gameplay/combat/damage_calculator.gd")
const Pattern := preload("res://gameplay/equipment/attack_pattern.gd")
const Trigger := preload("res://gameplay/equipment/gear_trigger.gd")
const WEAPON_FIELDS := ["reach", "arc", "damage", "interval", "critical_chance"]
@export var maximum_level: int = 0
@export var steps: Array[Dictionary] = []


static func errors(kind: String, data: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var allowed: Array = ["name", "associated_defender", "maximum_level", "steps"] + (["sprite"] + WEAPON_FIELDS if kind == "weapon" else [])
	for field in data:
		if field not in allowed:
			problems.append(str(field) + ": unsupported equipment field/behavior")
	if kind == "gear" and (not data.get("name") is String or data.name.is_empty()):
		problems.append("name: expected gear display name")
	if not data.get("maximum_level") is int or data.maximum_level < 1:
		problems.append("maximum_level: expected explicit positive integer")
	if not data.get("steps") is Array or data.get("steps", []).is_empty():
		problems.append("steps: expected complete fixed level sequence")
		return problems
	if data.steps.size() != data.get("maximum_level"):
		problems.append("steps: count must equal maximum_level (includes acquisition level 1)")
	for index in data.steps.size():
		var step: Variant = data.steps[index]
		var field := "steps[%d]" % index
		if not step is Dictionary or not Values.valid(step):
			problems.append(field + ": expected finite effect record")
			continue
		var expected: Array = ["modifiers", "weapon"] if kind == "weapon" else (["modifiers", "trigger"] if step.has("trigger") else ["modifiers"])
		if step.size() != expected.size() or step.keys().any(func(key): return key not in expected) or not step.get("modifiers") is Array or (kind == "weapon" and not step.get("weapon") is Dictionary):
			problems.append(field + ": expected modifiers and (weapons only) weapon; triggers/patterns unsupported")
			continue
		for problem in Stats.modifier_errors(step.modifiers):
			problems.append(field + ".modifiers: " + problem)
		if kind == "gear" and step.has("trigger"):
			for problem in Trigger.errors(step.trigger):
				problems.append(field + "." + problem)
		if kind != "weapon":
			continue
		var weapon: Dictionary = step.weapon
		for key in weapon:
			if key not in WEAPON_FIELDS + ["pattern", "effects"]:
				problems.append(field + ".weapon: unsupported field " + str(key))
		for problem in preload("res://gameplay/status/application_rule.gd").list_errors(weapon.get("effects", [])):
			problems.append(field + ".weapon.effects: " + problem)
		if weapon.has("pattern"):
			for problem in Pattern.errors(weapon.pattern):
				problems.append(field + ".weapon." + problem)
		for key in WEAPON_FIELDS:
			var value: Variant = weapon.get(key)
			if key == "damage":
				for problem in Damage.component_errors(value):
					problems.append(field + ".weapon." + problem)
				continue
			if key == "critical_chance":
				if not Damage.number(value) or value < 0 or value > Damage.MAX_EXACT_INTEGER:
					problems.append(field + ".weapon.critical_chance: expected nonnegative representable chance ratio")
				continue
			if not Stats._is_number(value) or value <= 0 or value > 1000000:
				problems.append(field + ".weapon." + key + ": expected positive finite value <= 1000000")
			elif (key == "interval" and not value is int) or (key == "arc" and value > 360):
				problems.append(field + ".weapon." + key + ": expected whole damage/ticks or arc <= 360")

	return problems


static func describe(before: Dictionary, after: Dictionary) -> Array[Dictionary]:
	# Replacement semantics stay exact even for mixed flat/percent/multiply modifiers.
	var effects: Array[Dictionary] = [{"kind": "replace_stat_modifiers",
		"before": before.get("modifiers", []).duplicate(true), "after": after.get("modifiers", []).duplicate(true)}]
	if before.get("trigger", {}) != after.get("trigger", {}):
		effects.append({"kind": "replace_trigger", "before": before.get("trigger", {}).duplicate(true), "after": after.get("trigger", {}).duplicate(true)})
	var old_weapon: Dictionary = before.get("weapon", {})
	for field in after.get("weapon", {}):
		var value: Variant = after.weapon[field]
		if old_weapon.get(field) != value:
			var effect := {"kind": "set_weapon_property", "property": field,
				"before": old_weapon.get(field, 0), "after": value}
			if Damage.number(value) and Damage.number(old_weapon.get(field, 0)):
				effect.delta = value - old_weapon.get(field, 0)
			effects.append(effect)
	return effects
