extends SceneTree

const Map := preload("res://content/crosswalk/p01.gd")
const Runner := preload("res://scripts/runner.gd")
const Run := preload("res://scenes/run.tscn")
const Attacks := preload("res://scripts/attacks.gd")
const Rebuild := preload("res://scripts/rebuild.gd")
const WALL := Map.BREACH_WALL
const TOWER := Map.TURRETS[0]
const PERIOD: int = Map.REPAIR.interval


func _initialize() -> void:
	create_timer(90).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _wait(count: int) -> void:
	for i in count:
		await physics_frame


func _press(pad: bool, key: Key, button: JoyButton, down := true) -> void:
	var event: InputEvent
	if pad:
		event = InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button
	else:
		event = InputEventKey.new()
		event.physical_keycode = key
	event.pressed = down
	root.push_input(event, true)


func _test() -> void:
	await physics_frame
	for pad in [false, true]:
		await _fixture(pad)
	_displace()
	_turret()
	_blocked()
	print("Rebuild passability, attacks, displacement, contact cooldowns, turret and Core loss passed")
	quit()


func _fixture(pad: bool) -> void:
	var run := Run.instantiate()
	run.quiet = true
	root.add_child(run)
	run.start(false)
	run.set_test_menu_open(false)
	var world := run.get_node("World")
	_press(pad, KEY_B, JOY_BUTTON_DPAD_DOWN)
	await _wait(450)
	assert(not world.standing(WALL) and run.runners[0].position.x > WALL.end.x)
	assert(run.repair_target == WALL)
	_press(pad, KEY_E, JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(PERIOD * 12 - 1)
	assert(world.hp[WALL] == 66 and not world.standing(WALL) and run.shared_bp == 13)
	_press(pad, KEY_E, JOY_BUTTON_RIGHT_SHOULDER, false)
	await _wait(2)
	assert(run.repair_ticks == 0 and world.hp[WALL] == 66)
	var a := Vector2(440, 360)
	var b := Vector2(548, 360)
	assert(Attacks.clear_line(world, a, b))
	for size in [Vector2(12, 12), Vector2(24, 24)]:
		assert(world.street_path(a, b, size)[-1] == b)
	run.nao.place(a)
	run.nao.displace(b - a)
	assert(run.nao.position == b)
	run.nao.place(Vector2(466, 406))
	_press(pad, KEY_SPACE, JOY_BUTTON_B)
	await _wait(130)
	assert(run.runners[0].position.x > WALL.end.x and world.hp[WALL] == 54)
	run.nao.place(Rect2(WALL).get_center())
	await physics_frame
	_press(pad, KEY_E, JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(3 * PERIOD)
	assert(world.standing(WALL) and world.hp[WALL] == 72 and run.shared_bp == 10)
	assert(run.player_hp == 100 and not run.nao.ground.footprint().intersects(Rect2(WALL)))
	assert(not Attacks.clear_line(world, a, b))
	for size in [Vector2(12, 12), Vector2(24, 24)]:
		assert(world.street_path(a, b, size)[-1].x == WALL.position.x - size.x / 2)
	run.nao.place(a)
	run.nao.displace(b - a)
	assert(run.nao.ground.footprint().end.x <= WALL.position.x)
	_press(pad, KEY_E, JOY_BUTTON_RIGHT_SHOULDER, false)
	_press(pad, KEY_C, JOY_BUTTON_RIGHT_STICK)
	await _wait(2)
	assert(run.street.scenario == "Turret")
	_press(pad, KEY_E, JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(16 * PERIOD - 1)
	assert(world.hp[TOWER] == 90 and not world.standing(TOWER) and run.runners[0].hp == 30)
	await _wait(2)
	assert(world.standing(TOWER) and run.runners[0].hp == 15)
	_press(pad, KEY_E, JOY_BUTTON_RIGHT_SHOULDER, false)
	run.free()


func _finish(run: Node) -> void:
	run.repair_target = WALL
	run.repair_ticks = PERIOD - 1
	run.repair_origin = run.nao.position
	run.shared_bp = 1
	run.controls.repair_held = true
	run._maintain()


func _displace() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	var actor := Runner.new()
	world.add_child(actor)
	run.runners.append(actor)
	for mode in ["normal", "immune", "cooldown", "both"]:
		world.show_health(WALL, 0)
		world.show_health(WALL, 66)
		run.player_hp = 100
		run.immune_until = 60 if mode == "immune" else 0
		actor.contact_ready = 60 if mode == "cooldown" else 0
		actor.position = Vector2(492, 360)
		run.nao.place(Vector2(496, 380) if mode == "both" else Vector2(462, 340))
		_finish(run)
		assert(world.standing(WALL) and actor.hp == 30)
		assert(not actor.ground.footprint().intersects(Rect2(WALL)))
		assert(not run.nao.ground.footprint().intersects(Rect2(WALL)))
		assert(not actor.ground.footprint().intersects(run.nao.ground.footprint()))
		assert(run.player_hp == (90 if mode == "normal" else 100), str([mode, run.nao.position, actor.position]))
	# At the viewport boundary the shorter outward push would leave the arena.
	run.nao.place(Vector2(12, 360))
	var edge := Rect2i(0, 336, 30, 48)
	assert(Rebuild.clear_site(world, edge, [run.nao]))
	assert(Rect2(Map.BOUNDS).encloses(run.nao.ground.footprint()))
	assert(not Rect2(edge).intersects(run.nao.ground.footprint()))
	run.free()


func _turret() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	var body = world.structures[TOWER]
	body.set_meta("level", 3)
	body.set_meta("specialization", "rapid")
	world.show_health(TOWER, 0)
	world.show_health(TOWER, 60)
	var actor := Runner.new()
	actor.position = Rect2(TOWER).get_center()
	world.add_child(actor)
	run.runners.append(actor)
	run._resolve_hits()
	assert(world.hp[TOWER] == 48 and not world.standing(TOWER))
	actor.position = Vector2(370, 296)
	run.nao.place(Vector2(514, 296))
	run.shared_bp = 10
	run.repair_target = TOWER
	run.repair_origin = run.nao.position
	run.controls.repair_held = true
	for i in 8 * PERIOD:
		run._maintain()
	assert(world.standing(TOWER) and world.structures[TOWER] == body)
	assert(body.get_meta("level") == 3 and body.get_meta("specialization") == "rapid")
	world.show_health(TOWER, 0)
	world.show_health(TOWER, 90)
	run.repair_target = TOWER
	run.repair_ticks = PERIOD - 1
	run.test_core_loss()
	run._maintain()
	assert(not world.standing(TOWER) and world.hp[TOWER] == 90 and run.shared_bp == 2)
	run.free()


func _blocked() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	world.show_health(WALL, 0)
	world.show_health(WALL, 66)
	run.nao.place(Vector2(496, 360))
	# Leave room for Nao at the center but no legal exit on any face.
	world.add_foundation("left", Rect2i(470, 320, 10, 80))
	world.add_foundation("right", Rect2i(512, 320, 10, 80))
	world.add_foundation("above", Rect2i(480, 320, 32, 10))
	world.add_foundation("below", Rect2i(480, 390, 32, 10))
	_finish(run)
	assert(run.site_blocked and run.shared_bp == 1)
	assert(world.hp[WALL] == 66 and not world.standing(WALL))
	assert(run.nao.position == Vector2(496, 360))
	run.free()
