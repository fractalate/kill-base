extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Probe := preload("res://tests/support/phase_probe.gd")


func _initialize() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	_service_script()
	await _live_worlds()
	# Optional P03 stays optional in the production-only harness copy.
	if ResourceLoader.exists("res://playtests/p03/scenario.gd"):
		await _p03()
	print("Reusable builders, scripted commands/rolls/events, pause, world ownership and attached-view shutdown passed")
	quit()


func _service_script() -> void:
	var fixture := Fixture.new(Fixture.resolve({"seed": 41}))
	var clock := Fixture.Context.Clock.new()
	var random := Fixture.Context.RandomStreams.new(41)
	var context := fixture.create_context(clock, random)
	var probe := Probe.new(context)
	assert(context.clock == clock and context.random == random)
	assert(context.bind(&"probe", probe))
	var other := Fixture.new()
	other.create_context()
	assert(not other.context.bind(&"shared", probe))
	for name in ["combat", "drops", "offers"]:
		fixture.seed_stream(name, 2026)
	var expected := RandomNumberGenerator.new()
	expected.seed = 2026
	var state := expected.state
	var roll := expected.randi()
	var payload := {"ignored": [1]}
	fixture.at(1, &"probe", &"sample", payload)
	payload.ignored[0] = 999
	fixture.at(1, &"probe", &"unsupported")
	fixture.at(2, &"probe", &"sample")
	context.set_paused(true)
	fixture.step(10)
	assert(clock.tick == 0 and fixture.completions.is_empty())
	context.set_paused(false)
	fixture.step()
	fixture.expect_events([{"sequence": 1, "tick": 1, "kind": "sampled",
		"data": {"combat": roll, "drop": roll, "offer": roll}}])
	assert(fixture.completions[0].code == "accepted" and fixture.completions[1].code == "unsupported_operation")
	assert(fixture.completions[0].sequence < fixture.completions[1].sequence)
	for name in ["combat", "drops", "offers"]:
		fixture.roll_state(name, state)
	fixture.step()
	fixture.expect_events([{"sequence": 2, "tick": 2, "kind": "sampled",
		"data": {"combat": roll, "drop": roll, "offer": roll}}], 1)
	fixture.at(3, &"probe", &"sample")
	fixture.dispose()
	fixture.dispose()
	assert(probe.stopped and context.closed and not context.step())
	assert(context.event_emitted.get_connections().is_empty() and context.command_completed.get_connections().is_empty())
	assert(not other.context.closed)
	other.dispose()


func _live_worlds() -> void:
	var waves := [{"tick": 3, "approach": "west", "enemy": "runner", "count": 1, "spacing": 1}]
	var first := Fixture.new(Fixture.wave_configuration(waves, {"seed": 41}))
	waves[0].count = 999
	var second := Fixture.new(Fixture.wave_configuration([], {"seed": 42, "difficulty_count": 8}))
	first.mount(root, true)
	second.mount(root)
	assert(first.viewport.world_2d != second.viewport.world_2d)
	await physics_frame
	var untouched: Vector2 = second.run.player.position
	first.move_at(1, Vector2.RIGHT)
	first.move_at(2, Vector2.ZERO)
	first.step()
	assert(first.run.player.position.x > untouched.x and second.run.player.position == untouched)
	assert(second.context.clock.tick == 0 and second.context.events_after().is_empty())
	first.context.set_paused(true)
	first.step(5)
	assert(first.context.clock.tick == 1)
	first.context.set_paused(false)
	first.step(2)
	assert(first.run.runners.size() == 1 and second.run.runners.is_empty())
	assert(first.events().filter(func(event): return event.kind == "enemy_spawned").size() == 1)
	assert(first.actor_at(first.run.player.position - Vector2(20, 0)).is_empty())
	first.step()
	assert(first.run.player.hp == 90 and second.run.player.hp == 100)
	assert(second.context.events_after().is_empty())
	var context := first.context
	var old_scope := context.id
	first.context.shutdown() # Views and viewport intentionally still attached.
	await physics_frame
	await process_frame
	assert(first.run.has_node("HUD") and not first.run.get_node("HUD").visible)
	assert(first.run.get_node("World").get_children().all(func(child): return not child is PhysicsBody2D))
	assert(context.event_emitted.get_connections().is_empty())
	first.dispose()
	var restarted := Fixture.new(first.configuration)
	restarted.mount(root)
	assert(restarted.context.id != old_scope and not second.context.closed and second.context.clock.tick == 0)
	restarted.dispose()
	second.dispose()


func _p03() -> void:
	var fixture := Fixture.new(Fixture.resolve({"seed": 1042}))
	var run := fixture.mount(root, true, load("res://playtests/p03/scenario.gd"))
	var street: Node = run.extension
	street._entry(0)
	fixture.step()
	assert(run.runners.size() == 1)
	street.pending.append(street.Action.STEP)
	fixture.step()
	assert(run.runners[0].position == run.Content.entries.west.start + Vector2.RIGHT)
	street.start_turret_test()
	assert(run.get_node("World").hp[run.Content.turrets[0]] == 0)
	fixture.dispose()
	await process_frame
