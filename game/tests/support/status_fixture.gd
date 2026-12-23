extends RefCounted

# Configuration builders only: all timing, stacking and ownership live in Runtime.
const Runtime := preload("res://gameplay/status/runtime.gd")
const Definition := preload("res://gameplay/status/definition.gd")


static func definition(id: String, modifiers: Array, duration: int, policy := "independent") -> Definition:
	var data := Definition.new()
	data.id = id
	data.stack_group = id
	data.target_kinds.assign(["defender", "enemy", "building"])
	data.source_kinds.assign(["fixture"])
	data.stack_policy = policy
	data.max_stacks = 16
	data.max_duration_ticks = 36000
	data.overflow_policy = "reject"
	data.differing_strength_policy = "reject" if policy == "duration" else "add"
	data.source_retirement = "retain"
	data.revocation_policy = "contribution" if policy == "independent" else "group"
	data.duration_ticks = duration
	data.modifiers.assign(modifiers)
	return data


static func apply(runtime: Runtime, target: Runtime.Handle, label: String, modifiers: Array, duration: int) -> Runtime.Handle:
	var source := runtime.create_source("fixture", label)
	var result := runtime.apply(source, target, definition(label, modifiers, duration))
	assert(result.accepted, str(result))
	assert(runtime.retire_source(source))
	return result.handle
