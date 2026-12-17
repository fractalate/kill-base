extends SceneTree

const Map := preload("res://content/crosswalk/p01.gd")
const Run := preload("res://scenes/run.tscn")


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var run := Run.instantiate()
	run.quiet = true
	root.add_child(run)
	run.start(false)
	run.set_test_menu_open(false)
	var world := run.get_node("World")
	var street = run.street
	var baseline := []
	await physics_frame
	for frame in 3:
		if frame:
			street.pending.append(2)
		street.pending.append(4)
		await physics_frame
		await physics_frame
		assert(street.frame_index == frame)
		var replay := []
		var warning := false
		for i in 150:
			if run.runners.is_empty():
				break
			var runner = run.runners[0]
			warning = warning or runner.imminent(run.nao.ground.hitbox(), world)
			replay.append([runner.position, runner.pursuing, run.nao.ground.anchor()])
			await physics_frame
		assert(warning and run.player_hp == 90 and street.scenario == "Hit")
		if frame:
			assert(replay == baseline)
		else:
			baseline = replay
	# Both endpoints clear the shop but a diagonal clips its upper right corner.
	var graph = world.routes(Vector2(24, 24))
	var a := Vector2(450, 480)
	var b := Vector2(482, 530)
	assert(graph.clear(a, a) and graph.clear(b, b) and not graph.clear(a, b))
	var detour: PackedVector2Array = graph.path(a, b)
	assert(detour.size() > 2)
	for i in range(1, detour.size()):
		assert(graph.clear(detour[i - 1], detour[i]))
	assert(not graph.clear(Vector2(11, 400), a))
	assert(graph.path(Vector2(288, 468), Vector2(288, 680)).size() > 2)
	var routes := []
	for action in [5, 6]:
		street.pending.append(action)
		await physics_frame
		await physics_frame
		assert(run.runners.size() == 2)
		assert(run.events.back()[2] == "blocked_alley / large blocked spawn")
		assert(street.paths[0].size() == 2 and street.paths[1].size() > 2)
		if routes.is_empty():
			routes = street.paths.duplicate(true)
		else:
			assert(routes == street.paths)
		for tick in 500:
			for runner in run.runners:
				for rect in world.foundations:
					assert(not runner.ground.footprint().intersects(Rect2(rect)))
			await physics_frame
		for runner in run.runners:
			assert(runner.position.distance_to(runner.destination) < 1, str(runner.position))
	street.pending.append(7)
	for i in 450:
		await physics_frame
	assert(world.hp[Map.WALLS[2]] == 0 and run.runners[0].position.x > 510)
	street.pending.append(7)
	await physics_frame
	await physics_frame
	assert(world.hp[Map.WALLS[2]] > 0 and street.paths[0][-1].x == 482)
	print("P03 frame replay, warning, routes, spawn rejection, breach and restore passed")
	quit()
