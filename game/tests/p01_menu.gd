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


func _street_test(pad: bool) -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var press := _press if pad else _key
	var down : int = JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN
	var select : int = JOY_BUTTON_A if pad else KEY_ENTER
	var menu : int = JOY_BUTTON_START if pad else KEY_ESCAPE
	await press.call(down)
	assert(main.street.has_focus())
	await press.call(select)
	assert(main.run.quiet and main.started)
	var spawn: Vector2 = main.run.nao.position
	await press.call(JOY_BUTTON_RIGHT_STICK if pad else KEY_C)
	assert(main.run.street.scenario == "Turret" and main.run.shared_bp == 24)
	await press.call(JOY_BUTTON_DPAD_UP if pad else KEY_H)
	await press.call(JOY_BUTTON_LEFT_STICK if pad else KEY_K)
	assert(main.run.street.scenario == "Combat")
	await press.call(JOY_BUTTON_A if pad else KEY_E)
	assert(main.run.street.entry_index == 0)
	await press.call(JOY_BUTTON_B if pad else KEY_SPACE)
	assert(main.run.street.steps == 1)
	await press.call(JOY_BUTTON_LEFT_SHOULDER if pad else KEY_F)
	assert(main.run.runners[0].ground.sprite_key == "test/padded_runner")
	await press.call(JOY_BUTTON_RIGHT_STICK if pad else KEY_C)
	assert(main.run.street.steps == 0 and main.run.street.scenario == "Entry")
	await press.call(menu)
	for i in 3:
		await press.call(down)
	assert(main.turret_test.has_focus())
	await press.call(select)
	assert(main.run.street.scenario == "Turret" and main.run.shared_bp == 24)
	assert(main.run.repair_target == main.Preset.TURRETS[0])
	assert(not main.run.get_node("World").standing(main.run.repair_target))
	await press.call(JOY_BUTTON_DPAD_UP if pad else KEY_H)
	await press.call(JOY_BUTTON_LEFT_SHOULDER if pad else KEY_F)
	assert(main.run.street.frame_index == 1)
	await press.call(JOY_BUTTON_RIGHT_SHOULDER if pad else KEY_V)
	assert(main.run.get_node("World").placements.street_112_504.sprite_key == "test/window")
	await press.call(JOY_BUTTON_DPAD_UP if pad else KEY_H)
	assert(main.run.street.scenario == "Contact")
	await press.call(JOY_BUTTON_DPAD_LEFT if pad else KEY_R)
	assert(main.run.street.scenario == "Routes")
	await press.call(JOY_BUTTON_DPAD_RIGHT if pad else KEY_T)
	assert(main.run.street.swapped)
	await press.call(JOY_BUTTON_DPAD_DOWN if pad else KEY_B)
	assert(main.run.street.scenario == "Breach")
	var seed_value: int = main.run.rng.seed
	for i in 2:
		assert(main.run.street.visible)
		assert(main.run.get_node("World").placements.has("edge_shop"))
		await press.call(JOY_BUTTON_X if pad else KEY_G)
		assert(not main.run.street.visible)
		main.run.nao.place(Vector2(1240, 410))
		await press.call(JOY_BUTTON_Y if pad else KEY_P)
		await physics_frame
		assert(absf(main.run.nao.ground.footprint().end.x - 1280) < 0.1)
		await press.call(menu)
		await press.call(down)
		assert(main.restart.has_focus())
		await press.call(select)
		assert(main.run.nao.position == spawn and main.run.rng.seed == seed_value)
	main.run.ticks = 3600
	await physics_frame
	await physics_frame
	assert(main.run.runners.is_empty() and not main.run.defeated)
	await press.call(menu)
	await press.call(down)
	await press.call(down)
	assert(main.presets.has_focus())
	await press.call(select)
	assert(main.primary.has_focus() and not main.started)
	await press.call(select)
	assert(main.started and not main.run.street)
	assert(not main.run.get_node("World").placements.has("edge_shop"))
	assert(main.run.get_node("HUD/MapBackground/MapName").text.begins_with("NAO"))
	main.run.ticks = 3600
	await physics_frame
	await physics_frame
	assert(not main.run.runners.is_empty())
	main.free()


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
	await _street_test(true)
	await _street_test(false)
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
	print("P01/P03 keyboard and pad transitions, restart and shared simulation clock passed")
	quit()
