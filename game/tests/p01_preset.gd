extends SceneTree

const Map := preload("res://content/crosswalk/p01.gd")
var run: Node
var pad := false


func _initialize() -> void:
	create_timer(400).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _hold(key: Key, frames: int) -> void:
	for down in [true, false]:
		if not pad:
			var event := InputEventKey.new()
			event.physical_keycode = key
			event.pressed = down
			root.push_input(event, true)
		elif key == KEY_E:
			var button := InputEventJoypadButton.new()
			button.button_index = JOY_BUTTON_RIGHT_SHOULDER
			button.pressed = down
			root.push_input(button, true)
		else:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_X if key in [KEY_A, KEY_D] else JOY_AXIS_LEFT_Y
			stick.axis_value = (-1.0 if key in [KEY_A, KEY_W] else 1.0) if down else 0.0
			root.push_input(stick, true)
		if down:
			await _wait(frames)


func _test() -> void:
	for use_pad in [true, false]:
		pad = use_pad
		await _pass()
	print("P01 three-minute collection, repairs, breach, survival and restart passed")
	quit()


func _pass() -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._resume()
	run = main.run
	var world := run.get_node("World")
	# Walk to the west turret's drops after eight kills, then around the wall.
	await _wait(1980)
	await _hold(KEY_A, 43)
	await _hold(KEY_W, 15)
	assert(run.shared_bp >= 15 and run.xp >= 40)
	await _hold(KEY_S, 21)
	await _hold(KEY_D, 63)
	await _wait(2)
	await _hold(KEY_E, 72)
	await _wait(2)
	assert(world.hp[Map.DAMAGED_WALL] == 54 and run.repair_ticks == 0)
	await _wait(60 * 60 - run.ticks)
	assert(run.core_alive() and not world.standing(Map.BREACH_WALL))
	await _hold(KEY_A, 36)
	await _hold(KEY_W, 21)
	await _hold(KEY_A, 15)
	await _wait(2)
	assert(run.nao.position.x < Map.BREACH_WALL.position.x - 12)
	await _hold(KEY_E, 264)
	assert(world.hp[Map.BREACH_WALL] == 66 and not world.standing(Map.BREACH_WALL))
	await _hold(KEY_E, 24)
	assert(world.standing(Map.BREACH_WALL))
	await _wait(10800 - run.ticks)
	assert(run.core_alive() and not run.defeated and run.next_serial >= 99)
	main._break_core()
	assert(not run.core_alive())
	main._restart()
	run = main.run
	assert(run.ticks == 0 and run.next_serial == 0 and run.core_alive())
	assert(run.swing_ready == 1 and run.turret_ready.is_empty() and run.immune_until == 0)
	assert(run.spawned == [0, 0, 0, 0] and run.runners.is_empty() and run.pickups.is_empty())
	assert(run.shared_bp == 0 and run.xp == 0 and run.repair_ticks == 0)
	assert(run.controls.movement().is_zero_approx() and not run.controls.repair_held)
	assert(run.get_node("World").hp[Map.DAMAGED_WALL] == Map.STARTING_WALL_HP)
	main.free()
