extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const LocalInput := preload("res://core/input/local_input.gd")


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func key(code: Key, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event


func stick(device: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


func shoulder(device: int) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = JOY_BUTTON_RIGHT_SHOULDER
	event.pressed = true
	return event


func config(count: int) -> Fixture.Config:
	var lineup := []
	for index in count:
		lineup.append({"slot": "input.%d" % index, "defender_id": "defender.nao"})
	return Fixture.wave_configuration([], {"play_mode": "multiplayer", "starting_lineup": lineup,
		"modifiers": {"allow_duplicate_defenders": true, "enemy_fire_spread_to_defenders": false}})


func control(fixture: Fixture, index: int, sample_tick: int, direction := Vector2.RIGHT, repair := true) -> Fixture.Command:
	var participant = fixture.run.participants[index]
	return Fixture.Command.new(fixture.context.id, participant.id, &"legacy", &"control", {
		"direction": direction, "aim": Vector2.UP, "repair": repair, "sample_tick": sample_tick,
	}, participant.entity_id)


func _test() -> void:
	_device_switches()
	await _seats_and_remote_focus()
	await _packet_batches()
	await _expiry()
	print("Input authority: device switching, keyboard/two pads/two remote participants, focus/menu isolation, packet budgets, invalid ownership, exact expiry and shutdown passed (simulated input)")
	quit()


func _device_switches() -> void:
	var input := LocalInput.new(1)
	input.handle(key(KEY_D))
	input.handle(key(KEY_E))
	assert(input.movement() == Vector2.RIGHT and input.repair_held)
	input.handle(stick(3, JOY_AXIS_LEFT_Y, -1))
	assert(input.using_pad and input.movement() == Vector2.UP and not input.repair_held)
	# Switching to mouse must not resurrect keys held before the pad became active.
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(100, 0)
	mouse.relative = Vector2.ONE
	input.handle(mouse)
	assert(not input.using_pad and input.movement() == Vector2.ZERO)
	input.handle(key(KEY_D))
	input.handle(key(KEY_E))
	input.disconnect_pad(3)
	assert(input.movement() == Vector2.RIGHT and input.repair_held)
	# Reclaiming the pad by a button cannot resurrect an old stick position.
	input.handle(shoulder(3))
	assert(input.using_pad and input.movement() == Vector2.ZERO and input.repair_held)
	input.disconnect_pad(3)
	assert(input.disconnected and input.movement() == Vector2.ZERO and not input.repair_held)


func _seats_and_remote_focus() -> void:
	var fixture := Fixture.new(config(5))
	var run := fixture.mount(root, true)
	var seats: Array = run.participants
	run.unbind_local_input(seats[3].id)
	run.unbind_local_input(seats[4].id)
	assert(run.bind_local_input(seats[1].id, false, 3))
	assert(run.bind_local_input(seats[2].id, false, 4))
	for index in seats.size():
		seats[index].actor.place(Vector2(840 + 60 * index, 360))
	await physics_frame
	run._input(key(KEY_D))
	run._input(stick(3, JOY_AXIS_LEFT_Y, -1))
	run._input(stick(4, JOY_AXIS_LEFT_Y, 1))
	run._input(shoulder(3))
	run._input(shoulder(4))
	fixture.context.enqueue(control(fixture, 3, 0))
	fixture.context.enqueue(control(fixture, 4, 0, Vector2.LEFT))
	fixture.step()
	assert(seats[0].actor.velocity.x > 0 and seats[1].actor.velocity.y < 0 and seats[2].actor.velocity.y > 0)
	assert(seats[3].direction == Vector2.RIGHT and seats[4].direction == Vector2.LEFT)
	run.set_participant_menu_open(seats[1].id, true)
	assert(seats[1].actor.velocity == Vector2.ZERO and not seats[1].repair_held)
	fixture.step()
	assert(seats[0].actor.velocity.x > 0 and seats[2].actor.velocity.y > 0 and not fixture.context.clock.paused)
	assert(seats[3].repair_held and seats[4].repair_held)
	Input.joy_connection_changed.emit(4, false)
	assert(seats[2].actor.velocity == Vector2.ZERO and not seats[2].repair_held and seats[2].connected)
	var remote_before: Dictionary = seats[3].snapshot()
	run.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	for index in 3:
		assert(seats[index].actor.velocity == Vector2.ZERO and not seats[index].repair_held)
	assert(seats[3].snapshot() == remote_before and seats[3].repair_held and seats[4].repair_held)
	# New remote commands continue while this authority's window lacks focus.
	fixture.context.enqueue(control(fixture, 3, run.ticks))
	fixture.context.enqueue(control(fixture, 4, run.ticks, Vector2.LEFT))
	fixture.step()
	assert(seats[3].actor.velocity.x > 0 and seats[4].actor.velocity.x < 0)
	run.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	run.set_participant_menu_open(seats[1].id, false)
	fixture.step()
	for index in 3:
		assert(seats[index].actor.velocity == Vector2.ZERO)
	# The same pad reclaims the same round entrant; another pad cannot claim it.
	run._input(stick(9, JOY_AXIS_LEFT_Y, -1))
	assert(run.local_inputs[seats[2].slot].disconnected)
	run._input(stick(4, JOY_AXIS_LEFT_Y, 1))
	fixture.step()
	assert(seats[2].actor.velocity.y > 0 and not run.local_inputs[seats[2].slot].disconnected)
	assert(run.bind_local_input(seats[0].id, true, 5))
	run._input(stick(5, JOY_AXIS_LEFT_X, -1))
	run._input(key(KEY_D))
	run._input(key(KEY_E))
	Input.joy_connection_changed.emit(5, false)
	fixture.step()
	assert(seats[0].actor.velocity.x > 0 and seats[0].repair_held)
	fixture.dispose()
	fixture.dispose()


func _packet_batches() -> void:
	var fixture := Fixture.new(config(2))
	var run := fixture.mount(root)
	for participant in run.participants:
		run.unbind_local_input(participant.id)
	run.participants[0].actor.place(Vector2(840, 340))
	run.participants[1].actor.place(Vector2(840, 400))
	await physics_frame
	fixture.step(3)
	var a = run.participants[0]
	var b = run.participants[1]
	var before: Vector2 = a.actor.position
	# Several individually fresh samples share one authority tick's movement budget.
	for sample in [1, 2, 3]:
		fixture.context.enqueue(control(fixture, 0, sample))
	fixture.context.enqueue(control(fixture, 1, 3))
	fixture.step()
	assert(fixture.completions.map(func(result): return result.code) == ["accepted", "input_already_applied", "input_already_applied", "accepted"])
	assert(absf(a.actor.position.x - before.x - a.stats.value("move_speed") / 60.0) < .01)
	assert(a.last_sample_tick == 1 and b.last_sample_tick == 3)
	var snapshot: Dictionary = a.snapshot()
	var bypass := Fixture.Command.new(fixture.context.id, a.id, &"legacy", &"move", {"direction": Vector2.LEFT}, a.entity_id)
	assert(fixture.context.submit(bypass).code == &"input_already_applied" and a.snapshot() == snapshot)
	# Rejected packets do not consume their sample numbers or affect another owner.
	fixture.context.enqueue(control(fixture, 0, 2))
	var forged := Fixture.Command.new(fixture.context.id, a.id, &"legacy", &"control", control(fixture, 1, 4).payload, b.entity_id)
	fixture.context.enqueue(forged)
	fixture.context.enqueue(control(fixture, 1, 4))
	fixture.step()
	assert(fixture.completions[-3].code == "accepted" and fixture.completions[-2].code == "entity_not_owned" and fixture.completions[-1].code == "accepted")
	assert(a.last_sample_tick == 2 and b.last_sample_tick == 4)
	fixture.context.enqueue(control(fixture, 0, run.ticks + 2))
	fixture.context.enqueue(Fixture.Command.new(fixture.context.id, a.id, &"legacy", &"control", {
		"direction": Vector2(NAN, 0), "aim": Vector2.UP, "repair": true, "sample_tick": run.ticks,
	}, a.entity_id))
	fixture.context.enqueue(control(fixture, 0, run.ticks))
	fixture.step()
	assert(fixture.completions[-3].code == "stale_input" and fixture.completions[-2].code == "invalid_payload" and fixture.completions[-1].code == "accepted")
	fixture.dispose()
	assert(fixture.context.closed and fixture.context.enqueue(bypass) == 0)


func _expiry() -> void:
	var fixture := Fixture.new(config(2))
	var run := fixture.mount(root)
	for participant in run.participants:
		run.unbind_local_input(participant.id)
	await physics_frame
	fixture.context.enqueue(control(fixture, 0, 0))
	fixture.context.enqueue(control(fixture, 1, 0))
	fixture.step()
	var a = run.participants[0]
	var b = run.participants[1]
	var position: Vector2 = a.actor.position
	fixture.step(14)
	assert(run.ticks == 15 and a.repair_held and a.direction == Vector2.RIGHT and a.actor.position == position)
	fixture.context.enqueue(control(fixture, 1, 15))
	fixture.step()
	assert(a.actor.velocity == Vector2.ZERO and a.direction == Vector2.ZERO and not a.repair_held)
	assert(b.repair_held and b.direction == Vector2.RIGHT)
	fixture.dispose()
