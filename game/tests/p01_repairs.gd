extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Map := preload("res://content/crosswalk/p01.gd")
const Runner := preload("res://scripts/runner.gd")
const WALL := Map.DAMAGED_WALL
const PERIOD: int = Map.REPAIR.interval


func _initialize() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _input_event(pad: bool, code: int, down: bool) -> void:
	var event: InputEvent
	if pad:
		event = InputEventJoypadButton.new()
		event.device = 3
		event.button_index = code
	else:
		event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)


func _tap(pad: bool, code: int) -> void:
	for down in [true, false]:
		_input_event(pad, code, down)
		await process_frame


func _wait(count: int) -> void:
	for i in count:
		await physics_frame


func _test() -> void:
	await physics_frame
	for pad in [false, true]:
		await _street(pad)
		await _core_loss(pad)
	await _increments()
	print("Repair reach, BP, interruptions, damage, Core loss, pursuit, restart and both bindings passed")
	quit()


func _street(pad: bool) -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	await _tap(pad, JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN)
	await _tap(pad, JOY_BUTTON_A if pad else KEY_ENTER)
	var run = main.run
	var world = run.get_node("World")
	var repair := int(JOY_BUTTON_RIGHT_SHOULDER) if pad else int(KEY_E)
	for frame in 3:
		await _tap(pad, JOY_BUTTON_BACK if pad else KEY_M)
		assert(run.street.scenario == "Repair" and run.shared_bp == 6)
		if frame:
			await _tap(pad, JOY_BUTTON_LEFT_SHOULDER if pad else KEY_F)
		assert(run.street.frame_index == frame)
		var edge := Vector2(640, WALL.position.y - 12 - Map.REPAIR.reach)
		run.nao.place(edge - Vector2.DOWN)
		await _wait(2)
		assert(not run.repair_target.has_area())
		run.nao.place(edge)
		await _wait(2)
		assert(run.repair_target == WALL)
		_input_event(pad, repair, true)
		await _wait(PERIOD)
		assert(world.hp[WALL] == 42 and run.shared_bp == 5)
		assert(run.street.scenario == "Repair")
		await _wait(PERIOD - 1)
		_input_event(pad, repair, false)
		await _wait(2)
		assert(world.hp[WALL] == 42 and run.shared_bp == 5 and run.repair_ticks == 0)
		_input_event(pad, repair, true)
		await _wait(3)
		if pad:
			Input.joy_connection_changed.emit(3, false)
		else:
			_input_event(false, KEY_A, true)
		await _wait(PERIOD)
		assert(run.shared_bp == 5 and run.repair_ticks == 0)
		if not pad:
			_input_event(false, KEY_A, false)
		_input_event(pad, repair, false)
	main.free()


func _core_loss(pad: bool) -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var accept := int(JOY_BUTTON_A) if pad else int(KEY_ENTER)
	var menu := int(JOY_BUTTON_START) if pad else int(KEY_ESCAPE)
	var down := int(JOY_BUTTON_DPAD_DOWN) if pad else int(KEY_DOWN)
	await _tap(pad, accept)
	var run = main.run
	var world = run.get_node("World")
	run.nao.place(Vector2(640, 428))
	run.shared_bp = 4
	await _wait(2)
	var repair := int(JOY_BUTTON_RIGHT_SHOULDER) if pad else int(KEY_E)
	_input_event(pad, repair, true)
	await _wait(PERIOD + 3)
	assert(run.shared_bp == 3 and run.repair_ticks == 3)
	await _tap(pad, menu)
	assert(run.repair_ticks == 0 and main.core_loss.visible)
	for i in 3:
		await _tap(pad, down)
	assert(main.core_loss.has_focus())
	await _tap(pad, accept)
	assert(not run.core_alive() and not run.defeated and not main.get_node("Menu").visible)
	assert(world.structures[Map.CORE].collision_layer == 0 and world.hp[WALL] == 42)
	_input_event(pad, repair, false)
	_input_event(pad, repair, true)
	var actor := Runner.new()
	actor.position = Vector2(420, 310)
	world.add_child(actor)
	run.runners.append(actor)
	await _wait(PERIOD + 2)
	assert(run.shared_bp == 3 and not run.repair_target.has_area())
	assert(actor.pursuing and actor.hp < Map.RUNNER.hp)
	assert(run.get_node("HUD/PromptBackground/Prompt").text.contains("offline"))
	_input_event(pad, repair, false)
	await _tap(pad, menu)
	assert(not main.core_loss.visible)
	await _tap(pad, down)
	await _tap(pad, accept)
	assert(main.run.core_alive() and main.run.shared_bp == 0)
	assert(main.run.get_node("World").hp[WALL] == Map.STARTING_WALL_HP)
	main.free()


func _increments() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	main._resume()
	var run = main.run
	var world = run.get_node("World")
	run.schedule_valid = false
	run.nao.place(Vector2(640, 428))
	await _wait(2)
	_input_event(false, KEY_E, true)
	await _wait(PERIOD + 1)
	assert(run.repair_ticks == 0 and world.hp[WALL] == 36)
	assert(run.get_node("HUD/PromptBackground/Prompt").text.contains("Need"))
	run.pickups.append({"kind":"bp", "amount":4, "point":run.nao.position, "serial":0})
	await _wait(PERIOD - 1)
	assert(run.repair_ticks == PERIOD - 1 and run.shared_bp == 4)
	var actor := Runner.new()
	actor.position = run.nao.position - Vector2(20, 0)
	world.add_child(actor)
	run.runners.append(actor)
	# Both turrets kill the contacting runner. Credit its 2 BP before charging 1 BP.
	await physics_frame
	assert(run.player_hp == 90 and world.hp[WALL] == 42 and run.shared_bp == 5)
	assert(run.get_node("HUD/Rewards/BP").text == "Team BP  5")
	await _wait(PERIOD - 1)
	run.nao.displace(Vector2(4, 0))
	await physics_frame
	assert(run.shared_bp == 5 and run.repair_ticks == 0)
	world.show_health(WALL, 70)
	await _wait(PERIOD * 2)
	assert(world.hp[WALL] == 72 and run.shared_bp == 4 and run.swing_ready > run.ticks)
	world.show_health(WALL, 0)
	await _wait(PERIOD)
	assert(world.hp[WALL] == 6 and not world.standing(WALL) and run.shared_bp == 3)
	world.show_health(WALL, 20)
	await _wait(PERIOD - 1)
	run._damage_structure(Map.CORE, 240, 5)
	await physics_frame
	assert(run.shared_bp == 3 and world.hp[WALL] == 20 and run.repair_ticks == 0)
	main.free()
