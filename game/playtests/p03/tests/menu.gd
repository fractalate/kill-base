extends SceneTree

# Exercise the real UI actions without a connected controller.
func _initialize() -> void:
	create_timer(20.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _press(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _test() -> void:
	for pad in [true, false]:
		var main := preload("res://main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		var press := _press if pad else _key
		var down := int(JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN)
		var select := int(JOY_BUTTON_A if pad else KEY_ENTER)
		var menu := int(JOY_BUTTON_START if pad else KEY_ESCAPE)
		main.launcher.button_for(&"open_debug").pressed.emit()
		var index: int = main.modes.find(preload("res://playtests/p03/scenario.gd"))
		assert(index >= 0)
		for i in index:
			await press.call(down)
		await press.call(select)
		assert(main.run.extension and main.started)
		await press.call(JOY_BUTTON_A if pad else KEY_E)
		assert(main.run.extension.entry_index == 0)
		await press.call(menu)
		for i in 2:
			await press.call(down)
		assert(main.debug_pause_screen.button_for(&"scenario_action").has_focus())
		await press.call(select)
		assert(main.run.extension.scenario == "Turret" and main.run.team.bp == 24)
		await press.call(JOY_BUTTON_DPAD_UP if pad else KEY_H)
		await press.call(JOY_BUTTON_RIGHT_STICK if pad else KEY_C)
		assert(main.run.extension.scenario == "Turret")
		main.free()
	print("Turret shortcuts and menu access passed")
	quit()
