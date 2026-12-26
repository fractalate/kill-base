extends SceneTree

const Main := preload("res://main.tscn")


class PartyScenario extends RefCounted:
	const TITLE := "Local menu input fixture"
	const ACTION := "Count action"

	static func configuration() -> RefCounted:
		return preload("res://tests/support/run_fixture.gd").wave_configuration([], {
			"play_mode": "multiplayer", "starting_lineup": [
				{"slot": "keyboard", "defender_id": "defender.nao"},
				{"slot": "first_pad", "defender_id": "defender.rin"},
				{"slot": "second_pad", "defender_id": "defender.nao"}],
			"modifiers": {"allow_duplicate_defenders": true, "enemy_fire_spread_to_defenders": false}})

	static func configure(run: Node) -> void:
		run.schedule.waves = run.Content.waves

	static func available(_run: Node) -> bool:
		return true

	static func perform(run: Node) -> void:
		run.set_meta("menu_actions", run.get_meta("menu_actions", 0) + 1)


var main: Node


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _send(event: InputEvent) -> void:
	# Enter the real input/GUI pipeline, including focus and Button activation.
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if is_instance_valid(main.run):
		main.run.set_physics_process(false)
	await process_frame


func _key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	await _send(event)


func _button(device: int, code: JoyButton, pressed := true) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = code
	event.pressed = pressed
	await _send(event)


func _stick(device: int, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	await _send(event)


func _press(seat: int, key: Key, button: JoyButton) -> void:
	for pressed in [true, false]:
		if seat == 0:
			await _key(key, pressed)
		else:
			await _button(seat - 1, button, pressed)


func _step(count := 1) -> void:
	for tick in count:
		main.run.enqueue_local_inputs()
		main.run.context.step()
		await physics_frame


func _test() -> void:
	var connections := Input.joy_connection_changed.get_connections().size()
	main = Main.instantiate()
	root.add_child(main)
	main.modes.append(PartyScenario)
	main.launcher.button_for(&"open_debug").pressed.emit()
	main.debug_screen.button_for(&"launch_scenario", {"index": main.modes.size() - 1}).pressed.emit()
	main.run.set_physics_process(false)
	await process_frame
	for owner in 3:
		await _participant_menu(owner)
	var context = main.run.context
	# Leaving through the owner's authored button clears menu state and the run.
	await _press(1, KEY_ESCAPE, JOY_BUTTON_START)
	await _press(1, KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	await _press(1, KEY_ENTER, JOY_BUTTON_A)
	assert(main.router.screen == &"debug" and main.run == null and context.closed)
	assert(main._menu_participant == null)
	main.free()
	await process_frame
	assert(Input.joy_connection_changed.get_connections().size() == connections)
	print("Local menus: actual Esc/Start/GUI routing, three owners, foreign focus/accept/cancel/mouse rejection, continued movement/aim/work, owner-only resume/return, reconnect and teardown passed (simulated input)")
	quit()


func _participant_menu(owner: int) -> void:
	var run: Node = main.run
	var seats: Array = run.participants
	run._clear_input()
	for index in seats.size():
		seats[index].actor.place(Vector2(840 + 60 * index, 360))
	await physics_frame
	await _button(9, JOY_BUTTON_START)
	await _button(9, JOY_BUTTON_START, false)
	assert(main.router.screen == &"playing")
	await _press(owner, KEY_ESCAPE, JOY_BUTTON_START)
	assert(main.router.screen == &"debug_pause" and main._menu_participant == seats[owner])
	assert(not run.context.clock.paused and main.debug_pause_screen.heading.text.begins_with("P%d " % (owner + 1)))
	for index in seats.size():
		assert(run.participant_menus[seats[index].slot] == (index == owner))
	var resume: Button = main.debug_pause_screen.button_for(&"resume")
	assert(resume.has_focus())
	var hint: String = main.debug_pause_screen.hint.text
	# Other participants' UI actions must reach gameplay and stop before GUI focus.
	for other in 3:
		if other == owner:
			continue
		for pair in [[KEY_DOWN, JOY_BUTTON_DPAD_DOWN], [KEY_ENTER, JOY_BUTTON_A], [KEY_ESCAPE, JOY_BUTTON_B], [KEY_ESCAPE, JOY_BUTTON_START]]:
			await _press(other, pair[0], pair[1])
			assert(main.router.screen == &"debug_pause" and resume.has_focus())
			assert(main.debug_pause_screen.hint.text == hint and not run.context.clock.paused)
		if other == 0:
			var button: Button = main.debug_pause_screen.button_for(&"open_debug")
			for pressed in [true, false]:
				var click := InputEventMouseButton.new()
				click.position = button.get_global_rect().get_center()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				await _send(click)
			assert(main.router.screen == &"debug_pause" and resume.has_focus())
			await _key(KEY_D)
			await _key(KEY_E)
		else:
			await _stick(other - 1, JOY_AXIS_LEFT_X, 1.0)
			await _stick(other - 1, JOY_AXIS_RIGHT_Y, 1.0)
			await _button(other - 1, JOY_BUTTON_RIGHT_SHOULDER)
		assert(resume.has_focus())
	var positions: Array = seats.map(func(seat): return seat.actor.position)
	await _step(6)
	for index in seats.size():
		var distance: float = seats[index].actor.position.x - positions[index].x
		assert(absf(distance - (0.0 if index == owner else seats[index].stats.value("move_speed") / 10.0)) < .02)
		assert(seats[index].repair_held == (index != owner))
		if index != 0 and index != owner:
			assert(seats[index].aim == Vector2.DOWN)
	await _capture(owner)
	# The owner's UI navigation still uses the authored focus order.
	await _press(owner, KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	assert(main.debug_pause_screen.button_for(&"open_debug").has_focus())
	await _press(owner, KEY_UP, JOY_BUTTON_DPAD_UP)
	assert(resume.has_focus())
	await _press(owner, KEY_ENTER, JOY_BUTTON_A)
	assert(main.router.screen == &"playing" and main._menu_participant == null)
	assert(run.participant_menus.values().all(func(open): return not open))
	assert(not run.controls.pad_enabled and not run.controls.using_pad)
	await _step()
	assert(seats[owner].actor.velocity == Vector2.ZERO)
	for index in seats.size():
		if index != owner:
			assert(seats[index].actor.velocity.x > 0 and seats[index].repair_held)
	# Back/Start resumes only its owner, also after a controller disconnect.
	await _press(owner, KEY_ESCAPE, JOY_BUTTON_START)
	if owner == 1:
		Input.joy_connection_changed.emit(0, false)
		assert(seats[1].connected and run.participant_menus[seats[1].slot])
		Input.joy_connection_changed.emit(0, true)
	await _press(owner, KEY_ESCAPE, JOY_BUTTON_B)
	assert(main.router.screen == &"playing" and main._menu_participant == null)


func _capture(owner: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var panel: Rect2 = main.debug_pause_screen.panel.get_global_rect()
	assert(root.get_visible_rect().encloses(panel) and panel.has_area())
	var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		assert(root.get_texture().get_image().save_png(folder.path_join("local-menu-p%d.png" % (owner + 1))) == OK)
