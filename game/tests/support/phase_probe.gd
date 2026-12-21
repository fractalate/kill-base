extends "res://core/session/run_service.gd"

# Synthetic deadlines for testing the service port, not burn/repair/vote rules.
var clock: RefCounted
var random: RefCounted
var owner: WeakRef
var burn := 0
var repair := 0
var voted := false
var phases: Array[StringName] = []
var stopped := false


func _init(context: RefCounted) -> void:
	clock = context.clock
	random = context.random
	owner = weakref(context)


func execute(command: Command) -> Result:
	if command.operation != &"sample":
		return Result.new(false, &"unsupported_operation")
	owner.get_ref().emit_event(&"sampled", {"combat": random.stream("combat").randi(),
		"drop": random.stream("drops").randi(), "offer": random.stream("offers").randi()})
	return Result.new(true, &"accepted")


func advance_phase(phase: StringName, tick: int, _delta: float) -> void:
	phases.append(phase)
	if phase == &"expiry" and tick <= 5:
		burn += 1
	if phase == &"building_work":
		repair += 1
	if phase == &"outcome" and tick >= 10 and not voted:
		voted = true
		owner.get_ref().emit_event(&"vote_expired", {"burn": burn, "repair": repair})


func read_model() -> Dictionary:
	return {"burn": burn, "repair": repair, "voted": voted}


func shutdown() -> void:
	stopped = true
	owner = null
