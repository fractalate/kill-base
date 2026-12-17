extends SceneTree

# Exercise the real UI actions without a connected controller.
func _initialize() -> void:
	create_timer(5.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _press(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _test() -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	assert(main.primary.has_focus())
	await _press(JOY_BUTTON_A)
	assert(main.started)
	await physics_frame
	await physics_frame
	await _press(JOY_BUTTON_START)
	var paused_at: int = main.run.ticks
	assert(paused_at > 0 and main.primary.has_focus())
	await physics_frame
	assert(main.run.ticks == paused_at)
	await _press(JOY_BUTTON_B)
	assert(not main.get_node("Menu").visible)
	for i in 2:
		var old_id: int = main.run.get_instance_id()
		var old_seed: int = main.run.rng.seed
		await _press(JOY_BUTTON_START)
		assert(main.primary.has_focus())
		await _press(JOY_BUTTON_DPAD_DOWN)
		assert(main.restart.has_focus())
		await _press(JOY_BUTTON_A)
		assert(main.run.get_instance_id() != old_id)
		assert(main.run.rng.seed == old_seed)
		assert(main.run.get_node("HUD/ClockBackground/Clock").text == "00:00")
		assert(main.find_children("World", "", true, false).size() == 1)
		assert(main.find_children("HUD", "", true, false).size() == 1)
	main.free()
	var shared := preload("res://scenes/main.tscn").instantiate()
	shared.multiplayer_run = true
	root.add_child(shared)
	await process_frame
	assert(shared.run.ticks == 0)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_START)
	var before: int = shared.run.ticks
	var clock: Label = shared.run.get_node("HUD/ClockBackground/Clock")
	var initial := clock.text
	for tick in Engine.physics_ticks_per_second + 1:
		await physics_frame
	assert(shared.get_node("Menu").visible)
	assert(shared.run.ticks > before and clock.text != initial)
	await _press(JOY_BUTTON_B)
	assert(shared.run.is_physics_processing())
	print("Solo menu, restart and shared simulation clock passed")
	quit()
