extends SceneTree

const Run := preload("res://scenes/run.tscn")
const Map := preload("res://content/crosswalk/p01.gd")
const Runner := preload("res://scripts/runner.gd")
const Attacks := preload("res://scripts/attacks.gd")


func _initialize() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _add(run: Node, point: Vector2) -> Runner:
	var actor := Runner.new()
	actor.position = point
	actor.serial = run.next_serial
	run.next_serial += 1
	run.get_node("World").add_child(actor)
	run.runners.append(actor)
	return actor


func _test() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	await physics_frame
	run.ticks = 1
	var west := _add(run, Vector2(420, 310))
	var east := _add(run, Vector2(890, 400))
	run._attacks()
	assert(west.hp == 15 and east.hp == 15)
	run.ticks += Map.TURRET_GUN.interval - 1
	run._attacks()
	assert(west.hp == 15 and east.hp == 15)
	world.show_health(Map.TURRETS[1], 0)
	run.ticks += 1
	run._attacks()
	assert(west.hp == 0 and east.hp == 15)
	run._resolve_rewards()
	assert(run.pickups.size() == 2 and run.xp == 0 and run.shared_bp == 0)
	run.nao.place(Vector2(420, 284))
	run._resolve_rewards()
	run._update_hud()
	assert(run.xp == 5 and run.shared_bp == 0 and run.pickups.size() == 1)
	assert(run.get_node("HUD/Rewards/XP").text == "XP  5")
	var display := world.get_node("Combat")
	assert(display.flights.size() == 1)
	var flight: Dictionary = display.flights[0]
	assert(display.flight_position(flight) == Vector2(420, 302))
	run.ticks += 7
	run.nao.place(Vector2(395, 284))
	var midway: Vector2 = display.flight_position(flight)
	assert(midway.x < 420 and midway.x > 395 and midway.y < 302)
	run.ticks += 8
	run.nao.place(Vector2(370, 284))
	assert(display.flight_position(flight) == Vector2(370, 276))
	run.nao.place(Vector2(420, 318))
	run._resolve_rewards()
	run._resolve_rewards()
	run._update_hud()
	assert(run.xp == 5 and run.shared_bp == 2 and run.pickups.is_empty())
	assert(display.flights.size() == 1 and display.flights[0].kind == "bp")
	assert(run.get_node("HUD/Rewards/BP").text == "Team BP  2")
	# Both weapons land a lethal hit on the same tick.
	run.nao.place(Vector2(850, 400))
	world.show_health(Map.TURRETS[1], 96)
	run.ticks += Map.TURRET_GUN.interval
	run._attacks()
	assert(run.events[-2][2] == "nao" and run.events[-1][2] == "east_turret")
	run._resolve_rewards()
	run._resolve_rewards()
	assert(run.pickups.size() == 2 and run.runners.is_empty())
	assert(run.events.filter(func(e): return e[0] is int and e[1] == "death").size() == 2)
	# A standing wall cuts off both attacks. Rubble does not.
	var left := Vector2(476, 360)
	var right := Vector2(518, 360)
	var box := Rect2(right - Vector2(8, 8), Vector2(16, 16))
	assert(not Attacks.swept(world, left, Vector2.RIGHT, box))
	assert(not Attacks.clear_line(world, left, right))
	world.show_health(Map.WALLS[2], 0)
	assert(Attacks.swept(world, left, Vector2.RIGHT, box))
	assert(Attacks.clear_line(world, left, right))
	assert(not Attacks.swept(world, left, Vector2.LEFT, box))
	assert(Attacks.clear_line(world, Vector2(90, 490), Vector2(220, 490)))
	assert(not Attacks.clear_line(world, Vector2(90, 540), Vector2(220, 540)))
	run.free()
	await _replay()
	await _crowd()
	await _aim()
	print("Automatic attacks, cover, simultaneous kills, credit, HUD, frames and crowd passage passed")
	quit()


func _replay() -> void:
	var baseline := []
	for frame in 3:
		var run := Run.instantiate()
		run.quiet = true
		root.add_child(run)
		run.start(false)
		run.set_test_menu_open(false)
		for i in frame:
			run.street.pending.append(2)
		run.street.pending.append(11)
		await physics_frame
		for i in 60:
			await physics_frame
		assert(run.runners.is_empty() and run.pickups.size() == 2)
		var point: Vector2 = run.pickups[0].point
		run.nao.place(point - Vector2(0, Map.PICKUP_REACH + 1))
		await physics_frame
		assert(run.xp == 0)
		run.nao.place(point - Vector2(0, Map.PICKUP_REACH))
		await physics_frame
		assert(run.xp == 5 and run.shared_bp == 0)
		if frame:
			assert(run.events == baseline)
		else:
			baseline = run.events.duplicate(true)
		run.free()


func _crowd() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	run.schedule_valid = false
	run.swing_ready = 500
	run.nao.place(Vector2(96, 360))
	for x in 4:
		for y in 3:
			_add(run, Vector2(128 + x * 17, 343 + y * 17))
	run.start(false)
	run.set_test_menu_open(false)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	root.push_input(key, true)
	await physics_frame
	var start: Vector2 = run.nao.position
	for i in 40:
		await physics_frame
	assert(absf(run.nao.position.x - start.x - 128) < 0.01)
	assert(run.player_hp < Map.NAO_HP)
	for runner in run.runners:
		assert(not runner.ground.footprint().intersects(run.nao.ground.footprint()), str(runner.position))
	run.free()


func _aim() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	run.schedule_valid = false
	run.nao.place(Vector2(200, 360))
	run.start(false)
	run.set_test_menu_open(false)
	await physics_frame
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(400, 360)
	mouse.relative = Vector2.RIGHT
	root.push_input(mouse, true)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_A
	key.pressed = true
	root.push_input(key, true)
	_add(run, Vector2(235, 342))
	_add(run, Vector2(235, 378))
	var survivor := _add(run, Vector2(155, 360))
	run.swing_ready = run.ticks + 1
	await physics_frame
	assert(run.runners.size() == 1 and run.runners[0] == survivor)
	assert(run.nao.velocity.x < 0 and run.pickups.size() == 4)
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = axis
		stick.axis_value = 1.0 if axis == JOY_AXIS_LEFT_X else -1.0
		root.push_input(stick, true)
	await physics_frame
	assert(run.nao.aim == Vector2.LEFT and run.nao.velocity.x > 0)
	var release := InputEventJoypadMotion.new()
	release.axis = JOY_AXIS_RIGHT_X
	release.axis_value = 0
	root.push_input(release, true)
	run.swing_ready = run.ticks + 1
	await physics_frame
	assert(run.nao.aim == Vector2.LEFT and run.runners.is_empty())
	run.free()
