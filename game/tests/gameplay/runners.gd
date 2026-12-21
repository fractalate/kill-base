extends SceneTree

const Schedule := preload("res://gameplay/spawning/schedule.gd")

const Rules := preload("res://gameplay/combat/rules.gd")

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Runner := preload("res://gameplay/enemies/runner.gd")
const Run := preload("res://core/session/run.tscn")


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	for key in ["tick", "spacing", "count", "enemy", "lane"]:
		var bad := Content.waves.duplicate(true)
		bad[1][key] = "unknown" if key in ["enemy", "lane"] else -1
		assert(Schedule.schedule_error(bad).contains("wave 1"))
	var run := Run.instantiate()
	root.add_child(run)
	await physics_frame
	run.ticks = 500
	run.schedule.dispatch(run.ticks, run.rng, run.get_node("World"), run.spawn_entry)
	run.schedule.dispatch(run.ticks, run.rng, run.get_node("World"), run.spawn_entry)
	assert(run.schedule.spawned == [3, 2])
	run.free()

	run = Run.instantiate()
	root.add_child(run)
	await physics_frame
	var first := _add(run, run.player.position + Vector2.LEFT * 20)
	var second := _add(run, run.player.position + Vector2.RIGHT * 20)
	run._resolve_hits()
	assert(run.player.hp == 80)
	run.ticks = Rules.HIT_FLASH_TICKS - 1
	run._resolve_hits()
	assert(run.player.hp == 80)
	run.ticks += 1
	run._resolve_hits()
	assert(run.player.hp == 80)
	second.position += Vector2.RIGHT * 50
	run.ticks = Content.default_enemy.contact_interval - 1
	run._resolve_hits()
	assert(run.player.hp == 80)
	run.ticks += 1
	run._resolve_hits()
	assert(run.player.hp == 70)
	# A trailing runner cannot pass through the leading runner.
	first.position = Vector2(160, 360)
	second.position = Vector2(176, 360)
	await physics_frame
	first.advance(run.get_node("World"), run.player.position, true, 1.0 / 60)
	assert(second.position.x - first.position.x >= 15.99)
	run.free()

	run = Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	var wall: Rect2 = Content.walls[2]
	world.set_health(wall, 1)
	first = _add(run, Vector2(480, 360))
	await physics_frame
	for i in 30:
		first.advance(world, Vector2(900, 360), true, 1.0 / 60)
		run._resolve_hits()
		run.ticks += 1
		await physics_frame
	assert(world.hp[wall] == 0 and first.position.x > wall.end.x + 8)
	world.set_health(Content.core_site, 0)
	assert(not run.defeated)
	# Force pursuit around every roof after Core loss.
	for corner in Content.roof_positions():
		first.position = Vector2(corner) + Vector2(200 if corner.x in [296.0, 1000.0] else -32, 64)
		var goal := Vector2(corner) + Vector2(84, -32)
		var goal_hitbox := Rect2(goal - Vector2(Content.spawn_rect.size) / 2, Content.spawn_rect.size)
		await physics_frame
		for i in 240:
			first.advance(world, goal, false, 1.0 / 60)
			var footprint: Rect2 = first.ground.footprint()
			assert(not Rect2(corner, Content.foundation_size).intersects(footprint))
			if first.touching(goal_hitbox):
				break
			await physics_frame
		assert(first.touching(goal_hitbox), str([corner, first.position, goal]))
	run.free()
	print("Schedule, contact and routes passed")
	quit()


func _add(run: Node, at: Vector2) -> CharacterBody2D:
	var runner := Runner.new()
	runner.position = at
	runner.serial = run.runners.size()
	run.get_node("World").add_child(runner)
	run.runners.append(runner)
	return runner
