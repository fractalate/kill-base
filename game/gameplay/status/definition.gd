extends Resource

# Zero/empty fields are deliberately invalid: authors must choose policy and tuning.
const Stats := preload("res://gameplay/stats/stat_set.gd")
const CAPABILITIES := ["move", "attack", "contact", "building_ability"]
@export var id: String
@export var target_kinds: Array[String] = []
@export var source_kinds: Array[String] = []
@export var stack_group: String
@export_enum("independent", "duration", "strength_duration") var stack_policy: String
@export var max_stacks: int
@export var max_duration_ticks: int
@export_enum("reject") var overflow_policy: String
@export_enum("add", "reject") var differing_strength_policy: String
@export_enum("retain", "revoke_group") var source_retirement: String
@export_enum("contribution", "group") var revocation_policy: String
@export var duration_ticks: int
@export var modifiers: Array[Dictionary] = []
@export var blocked_capabilities: Array[String] = []
# Pickup/building stat bonuses have a mandated shared group, independent of producer ID.
@export var defender_stat_bonus: bool = false


func errors() -> PackedStringArray:
	var result := PackedStringArray()
	if id.is_empty():
		result.append("id is required")
	if not defender_stat_bonus and stack_group.is_empty():
		result.append("stack_group is required for a general status")
	if defender_stat_bonus and not stack_group.is_empty():
		result.append("defender_stat_bonus derives its group from the stat; leave stack_group empty")
	if target_kinds.is_empty() or source_kinds.is_empty():
		result.append("explicit target_kinds and source_kinds are required")
	for kind in target_kinds:
		if kind not in ["defender", "enemy", "building"]:
			result.append("invalid target kind: " + kind)
	for kind in source_kinds:
		if kind not in ["pickup", "building", "attack", "fixture"]:
			result.append("invalid source kind: " + kind)
	if stack_policy not in ["independent", "duration", "strength_duration"]:
		result.append("explicit stack_policy is required")
	if max_stacks != -1 and (max_stacks <= 0 or max_stacks > 1000000):
		result.append("max_stacks must be -1 (unlimited) or in [1, 1000000]")
	if duration_ticks <= 0 or max_duration_ticks < duration_ticks or max_duration_ticks > 2147483647:
		result.append("duration_ticks must be positive and within explicit max_duration_ticks <= 2147483647")
	if overflow_policy != "reject":
		result.append("explicit overflow_policy=reject is required; refresh/replacement remain unimplemented")
	if differing_strength_policy != ("reject" if stack_policy == "duration" else "add"):
		result.append("duration requires differing_strength_policy=reject; additive policies require add")
	if source_retirement not in ["retain", "revoke_group"]:
		result.append("explicit source_retirement is required")
	if revocation_policy != ("contribution" if stack_policy == "independent" else "group"):
		result.append("explicit revocation_policy must be contribution for independent, group for combined timers")
	result.append_array(Stats.modifier_errors(modifiers))
	if modifiers.is_empty() and blocked_capabilities.is_empty():
		result.append("a status must contribute modifiers or block capabilities")
	for capability in blocked_capabilities:
		if capability not in CAPABILITIES:
			result.append("unknown capability: " + capability)
	if stack_policy == "strength_duration":
		for modifier in modifiers:
			if modifier.get("op") == "multiply":
				result.append("strength_duration requires additive flat/percent modifiers")
	if defender_stat_bonus:
		if target_kinds != ["defender"] or stack_policy != "strength_duration" or modifiers.size() != 1 or not blocked_capabilities.is_empty():
			result.append("defender_stat_bonus requires one additive stat, defender only, strength_duration, no capability restrictions")
		if source_kinds.size() != 2 or not source_kinds.has("pickup") or not source_kinds.has("building"):
			result.append("defender_stat_bonus must accept both pickup and building producers")
	return result


func snapshot() -> Dictionary:
	return {"id": id, "target_kinds": target_kinds.duplicate(), "source_kinds": source_kinds.duplicate(),
		"stack_group": stack_group, "stack_policy": stack_policy, "max_stacks": max_stacks,
		"max_duration_ticks": max_duration_ticks, "overflow_policy": overflow_policy,
		"differing_strength_policy": differing_strength_policy, "source_retirement": source_retirement,
		"revocation_policy": revocation_policy, "duration_ticks": duration_ticks, "modifiers": modifiers.duplicate(true),
		"blocked_capabilities": blocked_capabilities.duplicate(), "defender_stat_bonus": defender_stat_bonus}


static func from_snapshot(values: Dictionary):
	var result: Resource = load("res://gameplay/status/definition.gd").new()
	var template: Dictionary = result.snapshot()
	if values.size() != template.size():
		return null
	for field in template:
		if not values.has(field) or typeof(values[field]) != typeof(template[field]):
			return null
		if template[field] is Array:
			for item in values[field]:
				if not (item is Dictionary if field == "modifiers" else item is String):
					return null
			var target: Array = result.get(field)
			target.assign(values[field].duplicate(true))
		else:
			result.set(field, values[field])
	return result if result.errors().is_empty() else null
