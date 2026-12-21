extends SceneTree

const Context := preload("res://core/session/run_context.gd")
const Command := preload("res://core/session/command.gd")
const Content := preload("res://core/content_registry/content.gd")

const Fixture := preload("res://tests/support/run_fixture.gd")
const TimedFixture := preload("res://tests/support/phase_probe.gd")


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var config := Content.catalog().default_configuration()
	var injected_clock := Context.Clock.new()
	var injected_random := Context.RandomStreams.new(config.snapshot().seed)
	var system := Fixture.new(config)
	var solo := system.create_context(injected_clock, injected_random)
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
	var fixture := Fixture.new()
	var run := fixture.mount(root, presentation)
	await physics_frame
	for i in 420:
		fixture.move_at(i + 1, Vector2.LEFT if i < 100 else (Vector2.RIGHT if i < 200 else Vector2.ZERO))
		run.controls.aim = Vector2.LEFT if i < 110 else Vector2.RIGHT
		if presentation:
			for j in 3:
				run.context.random.stream("cosmetic").randi()
		fixture.step()
		await physics_frame
	assert(run.get_node("World")._catalog == null if not presentation else run.get_node("World")._catalog != null)
	assert(run.has_node("HUD") == presentation and run.has_node("World/Combat") == presentation)
	if not presentation:
		for frame in run.Content.frames.values():
			assert(not ResourceLoader.has_cached(frame[0]), "Headless simulation loaded texture " + frame[0])
	var events: Array = fixture.events()
	var context: RefCounted = run.context
	context.shutdown()
	await physics_frame
	await process_frame
	assert(run.get_node("World").get_children().all(func(child): return not child is PhysicsBody2D))
	fixture.dispose()
	assert(context.closed and context.event_emitted.get_connections().is_empty())
	return events
