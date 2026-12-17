extends SceneTree

const Map := preload("res://content/crosswalk/p01.gd")
const Runner := preload("res://scripts/runner.gd")
const Run := preload("res://scenes/run.tscn")


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	for key in ["tick", "spacing", "count", "enemy", "lane"]:
		var bad := Map.WAVES.duplicate(true)
		bad[1][key] = "unknown" if key in ["enemy", "lane"] else -1
		assert(Map.schedule_error(bad).contains("wave 1"))
	var run := Run.instantiate()
	root.add_child(run)
	await physics_frame
	run.ticks = 500
	run._dispatch()
	run._dispatch()
	assert(run.spawned == [3, 2, 0, 0])
	run.free()

	run = Run.instantiate()
	root.add_child(run)
	await physics_frame
	var first := _add(run, run.nao.position + Vector2.LEFT * 20)
	var second := _add(run, run.nao.position + Vector2.RIGHT * 20)
	run._resolve_hits()
	assert(run.player_hp == 90)
	run.ticks = Map.IMMUNITY - 1
	run._resolve_hits()
	assert(run.player_hp == 90)
	run.ticks += 1
	run._resolve_hits()
	assert(run.player_hp == 80)
	second.position += Vector2.RIGHT * 50
	run.ticks = Map.RUNNER.contact_interval - 1
	run._resolve_hits()
	assert(run.player_hp == 80)
	run.ticks += 1
	run._resolve_hits()
	assert(run.player_hp == 70)
	# A trailing runner cannot pass through the leading runner.
	first.position = Vector2(160, 360)
	second.position = Vector2(176, 360)
	await physics_frame
	first.advance(run.get_node("World"), run.nao.position, true, 1.0 / 60)
	assert(second.position.x - first.position.x >= 15.99)
	run.free()

	run = Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	var wall: Rect2i = Map.WALLS[2]
	world.show_health(wall, 1)
	first = _add(run, Vector2(480, 360))
	await physics_frame
	for i in 30:
		first.advance(world, Vector2(900, 360), true, 1.0 / 60)
		run._resolve_hits()
		run.ticks += 1
		await physics_frame
	assert(world.hp[wall] == 0 and first.position.x > wall.end.x + 8)
	world.show_health(Map.CORE, 0)
	assert(not run.defeated)
	# Force pursuit around every roof after Core loss.
	for corner in Map.roof_positions():
		first.position = Vector2(corner) + Vector2(200 if corner.x in [296, 1000] else -32, 64)
		var goal := Vector2(corner) + Vector2(84, -32)
		var goal_hitbox := Rect2(goal - Vector2(Map.NAO.size) / 2, Map.NAO.size)
		await physics_frame
		for i in 240:
			first.advance(world, goal, false, 1.0 / 60)
			var footprint: Rect2 = first.ground.footprint()
			assert(not Rect2(corner, Map.ROOF_SIZE).intersects(footprint))
			if first.touching(goal_hitbox):
				break
			await physics_frame
		assert(first.touching(goal_hitbox), str([corner, first.position, goal]))
	run.free()
	await _replay()
	print("Runner schedule, contact, blockage, breach, routes, replay and restart passed")
	quit()


func _add(run: Node, at: Vector2) -> CharacterBody2D:
	var runner := Runner.new()
	runner.position = at
	runner.serial = run.runners.size()
	run.get_node("World").add_child(runner)
	run.runners.append(runner)
	return runner


func _replay() -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._resume()
	var baseline := []
	for pass_index in 2:
		var run: Node = main.run
		for frame in 6000:
			# Remove cover after the scripted breach to exercise defeat and restart.
			if frame == 3300:
				assert(run.core_alive() and not run.get_node("World").standing(Map.BREACH_WALL))
				for tower in Map.TURRETS:
					run.get_node("World").show_health(tower, 0)
			await physics_frame
			if run.defeated:
				break
		assert(run.defeated and main.restart.has_focus())
		assert(run.get_node("World").hp[Map.WALLS[2]] == 0)
		assert(run.get_node("World").hp[Map.CORE] < Map.durability(Map.CORE))
		var arrivals := {}
		for event in run.events:
			if event[0] is String:
				continue
			if event[1] == "spawn":
				assert(not Map.BOUNDS.has_point(Vector2i(event[4])))
				arrivals[event[2]] = event[0]
			elif event[1] == "first_visible":
				assert(arrivals.has(event[2]) and event[0] > arrivals[event[2]])
				if event[2] < 2:
					assert(absi(event[0] - (60 if event[2] == 0 else 90)) <= 2)
				arrivals.erase(event[2])
		assert(arrivals.is_empty(), str(arrivals))
		print("Replay ", pass_index, " to tick ", run.ticks, " with ", run.next_serial, " arrivals")
		if pass_index == 0:
			baseline = run.events.duplicate(true)
		else:
			assert(baseline == run.events)
		var event: InputEvent
		if pass_index == 0:
			event = InputEventKey.new()
			event.keycode = KEY_ENTER
		else:
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_A
		for down in [true, false]:
			event.pressed = down
			root.push_input(event, true)
		await process_frame
		assert(main.run != run and main.run.player_hp == Map.NAO_HP)
		assert(main.run.runners.is_empty() and not main.run.defeated)
		assert(main.run.pickups.is_empty() and main.run.xp == 0 and main.run.shared_bp == 0)
		assert(main.run.get_node("World").hp[Map.WALLS[2]] == Map.durability(Map.WALLS[2]))
	main.free()
