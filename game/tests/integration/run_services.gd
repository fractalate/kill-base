extends SceneTree

const Context := preload("res://core/session/run_context.gd")
const Config := preload("res://core/session/run_config.gd")
const Command := preload("res://core/session/command.gd")
const Content := preload("res://core/content_registry/content.gd")
const Run := preload("res://core/session/run.tscn")

class TimedFixture extends "res://core/session/run_service.gd":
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


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var config := Content.catalog().default_configuration()
	var injected_clock := Context.Clock.new()
	var injected_random := Context.RandomStreams.new(config.snapshot().seed)
	var solo := Context.new(config, true, injected_clock, injected_random)
	assert(solo.clock == injected_clock and solo.random == injected_random)
	assert(not injected_clock.claim(123) and not injected_random.claim(123))
	var fixture := TimedFixture.new(solo)
	assert(solo.bind(&"timer", fixture))
	var participant := solo.participant_ids()[0]
	var completions := []
	solo.command_completed.connect(func(sequence, result): completions.append([sequence, result.code, result.tick]))
	var command := Command.new(solo.id, participant, &"timer", &"sample")
	var sequence := solo.enqueue(command)
	command.operation = &"mutated_after_enqueue"
	assert(fixture.repair == 0 and completions.is_empty())
	assert(solo.step())
	assert(fixture.phases == Context.PHASES)
	assert(completions == [[sequence, &"accepted", 1]])
	solo.set_paused(true)
	var frozen := solo.read_model(&"timer")
	var frozen_events := solo.events_after()
	for i in 20:
		assert(not solo.step())
	assert(solo.submit(Command.new(solo.id, participant, &"timer", &"sample")).code == &"run_paused")
	assert(solo.clock.tick == 1 and solo.read_model(&"timer") == frozen and solo.events_after() == frozen_events)
	solo.set_paused(false)
	for i in 9:
		assert(solo.step())
	assert(fixture.burn == 5 and fixture.repair == 10 and fixture.voted)
	var envelope: Dictionary = solo.events_after().back()
	assert(envelope.tick == 10 and envelope.kind == "vote_expired")
	envelope.data.burn = 999
	assert(solo.events_after().back().data.burn == 5)
	# Synchronous completion callbacks cannot advance the clock within a command.
	var reentrant := [true]
	solo.command_completed.connect(func(_sequence, _result): reentrant[0] = solo.step(), CONNECT_ONE_SHOT)
	assert(solo.submit(Command.new(solo.id, participant, &"timer", &"sample")).accepted)
	assert(not reentrant[0] and solo.clock.tick == 10)
	# Requests admitted during callbacks wait until the next tick, with fresh validation.
	var once := [false]
	solo.command_completed.connect(func(_sequence, _result):
		if not once[0]:
			once[0] = true
			solo.enqueue(Command.new(solo.id, participant, &"timer", &"sample")))
	solo.enqueue(Command.new(solo.id, participant, &"timer", &"sample"))
	solo.step()
	assert(solo.events_after().back().tick == 11)
	solo.step()
	assert(solo.events_after().back().tick == 12)
	# Retired entity is rejected at dispatch even when it was valid at admission.
	var entity := solo.register_entity(participant)
	solo.enqueue(Command.new(solo.id, participant, &"timer", &"sample", {}, entity))
	solo.remove_entity(entity)
	solo.step()
	assert(completions.back()[1] == &"unknown_entity")
	var multiplayer := Context.new(Content.catalog().default_configuration(true))
	var online_fixture := TimedFixture.new(multiplayer)
	assert(multiplayer.bind(&"timer", online_fixture))
	multiplayer.set_paused(true)
	assert(multiplayer.step() and multiplayer.clock.tick == 1 and online_fixture.repair == 1)
	# Independent named streams: cosmetics/offers never consume combat or wave draws.
	var other := Context.new(config)
	for i in 100:
		other.random.stream("cosmetic").randi()
		other.random.stream("offers").randi()
	var baseline := Context.new(config)
	assert(other.random.stream("combat").randi() == baseline.random.stream("combat").randi())
	assert(other.random.stream("waves").randi() == baseline.random.stream("waves").randi())
	solo.enqueue(Command.new(solo.id, participant, &"timer", &"sample"))
	var stopped_tick: int = solo.clock.tick
	solo.shutdown()
	assert(fixture.stopped and solo.event_emitted.get_connections().is_empty() and solo.command_completed.get_connections().is_empty())
	assert(not solo.step() and solo.clock.tick == stopped_tick and solo.events_after().is_empty())
	assert(not multiplayer.closed and online_fixture.repair == 1)
	multiplayer.shutdown()
	other.shutdown()
	baseline.shutdown()
	# Run the actual physics/combat implementation, with and without its ordinary views.
	var first: Array = await _replay(false)
	var second: Array = await _replay(false)
	var presented: Array = await _replay(true)
	assert(first == second and first == presented, "Logic events changed with replay or presentation")
	assert(first.any(func(event): return event.kind == "enemy_spawned"))
	assert(first.any(func(event): return event.kind == "enemy_damaged"))
	print("Clock phases, serial commands/results, paused burn/repair/vote, named RNG, teardown and real presentation-independent replay passed")
	quit()


func _replay(presentation: bool) -> Array:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var run := Run.instantiate()
	run.presentation_enabled = presentation
	viewport.add_child(run)
	run.start(false)
	run.set_menu_open(false)
	run.set_physics_process(false)
	await physics_frame
	for i in 420:
		# This adapter supplies deterministic input to the same command dispatcher.
		if i in [0, 100, 200]:
			for code in [KEY_A, KEY_D]:
				var input := InputEventKey.new()
				input.physical_keycode = code
				input.pressed = (i == 0 and code == KEY_A) or (i == 100 and code == KEY_D)
				run.controls.handle(input)
		run.controls.aim = Vector2.LEFT if i < 110 else Vector2.RIGHT
		if presentation:
			for j in 3:
				run.context.random.stream("cosmetic").randi()
		run._physics_process(1.0 / 60)
		await physics_frame
	assert(run.get_node("World")._catalog == null if not presentation else run.get_node("World")._catalog != null)
	assert(run.has_node("HUD") == presentation and run.has_node("World/Combat") == presentation)
	if not presentation:
		for frame in run.Content.frames.values():
			assert(not ResourceLoader.has_cached(frame[0]), "Headless simulation loaded texture " + frame[0])
	var events: Array = run.context.events_after()
	for event in events:
		event.erase("run_id") # Run scope differs; sequence/tick/kind/data must match.
	var context: RefCounted = run.context
	context.shutdown()
	await physics_frame
	await process_frame
	assert(run.get_node("World").get_children().all(func(child): return not child is PhysicsBody2D))
	viewport.free()
	assert(context.closed and context.event_emitted.get_connections().is_empty())
	return events
