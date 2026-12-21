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
		assert(main.pause_screen.button_for(&"scenario_action").has_focus())
		await press.call(select)
		assert(main.run.extension.scenario == "Turret" and main.run.team.bp == 24)
		await press.call(JOY_BUTTON_DPAD_UP if pad else KEY_H)
		await press.call(JOY_BUTTON_RIGHT_STICK if pad else KEY_C)
		assert(main.run.extension.scenario == "Turret")
		main.free()
		# Navigate to a catalog map, return to selection, then launch it again.
		main = preload("res://main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		var buttons: Array = main.launcher.all_buttons()
		var map_button: Button
		for button in buttons:
			if button.payload.get("map_id", "") == "map.giant_crosswalk_b":
				map_button = button
		assert(map_button != null and map_button.visible)
		assert(main.launcher.panel.get_global_rect().encloses(map_button.get_global_rect()))
		for i in buttons.find(map_button):
			await press.call(down)
		assert(map_button.has_focus())
		await press.call(select)
		assert(main.started and main.run.context.config.map_id == "map.giant_crosswalk_b")
		await press.call(menu)
		await press.call(down)
		assert(main.pause_screen.button_for(&"open_launcher").has_focus())
		var old_context: RefCounted = main.run.context
		await press.call(select)
		assert(main.router.screen == &"launcher" and not main.started and old_context.closed)
		assert(main.selected_map_id == "map.giant_crosswalk_b")
		buttons = main.launcher.all_buttons()
		map_button = main.launcher.button_for(&"launch_map", {"map_id": "map.giant_crosswalk_b"})
		for i in buttons.find(map_button):
			await press.call(down)
		await press.call(select)
		assert(main.run.context.config.map_id == "map.giant_crosswalk_b")
		main.free()
	print("Turret shortcuts and menu access passed")
	quit()
