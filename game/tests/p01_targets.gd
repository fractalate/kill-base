extends SceneTree

const Map := preload("res://content/crosswalk/p01.gd")
const Run := preload("res://scenes/run.tscn")
const Runner := preload("res://scripts/runner.gd")
const WALL := Map.BREACH_WALL
const TOWER := Map.TURRETS[0]


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	_priorities()
	for site in [WALL, TOWER]:
		for pad in [false, true]:
			await _compare(site, pad)
	print("Passed priority order, rank parity, passing hits and focused rebuild attacks")
	quit()


func _priorities() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	var variant := Map.RUNNER.duplicate(true)
	var runner := Runner.new(variant)
	world.add_child(runner)
	run.runners.append(runner)
	runner.position = Vector2(460, 310)
	var defender := Vector2(470, 310)
	var center := Rect2(WALL).get_center()
	for site in [WALL, TOWER]:
		world.show_health(site, 0)
		world.show_health(site, 54)
	assert(runner.select_target(world, defender, true) == defender)
	variant.priorities = ["nearby_rebuild", "nearby_defender", "core"]
	for rank in ["regular", "elite", "boss"]:
		variant.rank = rank
		assert(runner.select_target(world, defender, true) == center)
	var before: float = runner.position.y
	runner.advance(world, defender, true, 1.0 / 60)
	assert(runner.position.y > before)
	runner.position = Vector2(510, 290)
	assert(runner.select_target(world, defender, true) == Rect2(TOWER).get_center())
	variant.priorities = ["attacking_building", "building"]
	assert(runner.select_target(world, defender, true) == Rect2(Map.TURRETS[1]).get_center())
	world.show_health(TOWER, Map.durability(TOWER))
	assert(runner.select_target(world, defender, true) == Rect2(TOWER).get_center())
	variant.priorities = ["rebuild", "core"]
	world.show_health(WALL, 0)
	assert(runner.select_target(world, defender, true) == Vector2(Map.CENTER))
	world.show_health(WALL, 12)
	assert(runner.select_target(world, defender, false) == defender)
	variant.after_core = ["rebuild", "defender"]
	assert(runner.select_target(world, defender, false) == center)
	# Contact with a Defender and a building in the same tick is independent.
	runner.position = center
	run.nao.place(center + Vector2(20, 0))
	run._resolve_hits()
	run._resolve_hits()
	assert(world.hp[WALL] == 0 and run.player_hp == 90)
	variant.priorities = ["unknown"]
	assert(not Map.schedule_error(Map.WAVES, {"runner": variant}).is_empty())
	run.free()


func _compare(site: Rect2i, pad: bool) -> void:
	var run := Run.instantiate()
	run.quiet = true
	root.add_child(run)
	run.start(false)
	run.set_test_menu_open(false)
	await physics_frame
	var world := run.get_node("World")
	var street = run.street
	if site == WALL:
		street._breach()
		world.show_health(site, 0)
	else:
		street.start_turret_test()
	run.nao.point_toward(Vector2.LEFT)
	run.controls.aim = Vector2.LEFT
	for focus in [false, true]:
		world.show_health(site, 48)
		var event: InputEvent
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_A if focus else JOY_BUTTON_B
		else:
			event = InputEventKey.new()
			event.physical_keycode = KEY_N if focus else KEY_SPACE
		event.pressed = true
		root.push_input(event, true)
		await physics_frame
		event.pressed = false
		root.push_input(event, true)
		var actor: Runner = run.runners[0]
		for i in 140:
			await physics_frame
		if not focus:
			assert(world.hp[site] == 36 and not actor.building_target.has_area())
			assert(actor.position.x > site.end.x if site == WALL else actor.position.y > site.end.y)
			continue
		assert(actor.building_target == site and actor.in_melee_range(site))
		assert(world.hp[site] == 24, str([site, world.hp[site], actor.position]))
		var stopped := actor.position
		for i in 30:
			await physics_frame
		assert(actor.position == stopped)
		for i in 140:
			await physics_frame
		assert(world.hp[site] == 0 and not actor.building_target.has_area())
		assert(actor.position != stopped)
	run.free()
