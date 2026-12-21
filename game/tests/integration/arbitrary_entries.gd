extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Content := preload("res://core/content_registry/content.gd")
const EntryPoint := preload("res://gameplay/maps/entry_point.gd")
const Ring := preload("res://gameplay/spawning/programs/inward_ring.gd")
const Probe := preload("res://tests/support/entry_program_probe.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Scene := preload("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tscn")

func _initialize() -> void:
	create_timer(50).timeout.connect(func(): quit(1))
	_test.call_deferred()

func _clear_scene() -> PackedScene:
	var root := Scene.instantiate()
	for node in root.get_children():
		if node.name not in ["core", "DefenderSpawn"]:
			root.remove_child(node)
			node.free()
	var result := PackedScene.new()
	assert(result.pack(root) == OK)
	root.free()
	return result

func _encounters(script: Script, count := 32, spacing := 1) -> MapEncounters:
	var result := Fixture.encounters_for([{"tick": 1, "approach": "no_named_point", "enemy": "runner", "count": count, "spacing": spacing}])
	result.stage[0].entry_program = script
	# The controlled continuation shares the program, but has independent run state later.
	result.continuation[0].entry_program = script
	return result

func _test() -> void:
	await _ring()
	await _arbitrary_marker()
	await _runtime_state()
	await _rejections()
	_validate_script()
	print("Arbitrary markers, outside ring convergence, generated directions, replay, isolation, rejection and reentrant shutdown passed")
	quit()

func _ring() -> void:
	var scene := _clear_scene()
	var encounters := _encounters(Ring, 32, 0)
	encounters.stage[0].entry_parameters = {"phase": 0.1}
	var folder := DirAccess.create_temp("kb43_ring")
	var path := folder.get_current_dir().path_join("ring.tres")
	assert(ResourceSaver.save(encounters, path) == OK)
	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as MapEncounters
	assert(saved.stage[0].entry_program == Ring and saved.stage[0].entry_parameters.phase == 0.1)
	var frozen := Fixture.map_configuration(scene, saved)
	saved.stage[0].entry_parameters.phase = 999.0
	assert(preload("res://core/session/values.gd").valid(frozen.snapshot()))
	var fixture := Fixture.new(frozen)
	var run := fixture.mount(root)
	var bounds := Rect2(run.Content.bounds)
	fixture.step()
	await physics_frame
	assert(run.runners.size() == 32 and run.schedule.rejected.is_empty(), str(run.schedule.rejected))
	var spawn_events := fixture.events().filter(func(event): return event.kind == "enemy_spawned")
	assert(spawn_events.size() == 32 and spawn_events.all(func(event): return event.tick == 1))
	var initial := {}
	var diagonal := false
	for actor in run.runners:
		initial[actor.serial] = actor.position.distance_to(bounds.get_center())
		assert(not bounds.intersects(actor.ground.footprint()))
		assert(actor.entry_direction.dot(actor.position.direction_to(bounds.get_center())) > 0.9999)
		if actor.entry_boundaries.size() == 2:
			diagonal = true
	assert(diagonal)
	for i in 400:
		fixture.step()
		await physics_frame
	assert(run.runners.size() == 32)
	for actor in run.runners:
		assert(bounds.encloses(actor.ground.footprint()), str(actor.position))
		assert(actor.get_collision_exceptions().is_empty() and actor.entry_boundaries.is_empty())
		assert(actor.position.distance_to(bounds.get_center()) < initial[actor.serial] - 400)
	fixture.dispose()
	# The shipped map's real foundations also permit the ring's boundary crossings.
	for shipped_scene in [Scene, preload("res://packs/settings/urban_japan/maps/giant_crosswalk_b/map.tscn")]:
		fixture = Fixture.new(Fixture.map_configuration(shipped_scene, _encounters(Ring, 32, 0)))
		run = fixture.mount(root)
		fixture.step()
		await physics_frame
		assert(run.runners.size() == 32 and run.schedule.rejected.is_empty(), str(run.schedule.rejected))
		fixture.dispose()

func _arbitrary_marker() -> void:
	var source := _clear_scene().instantiate()
	var point := EntryPoint.new()
	point.name = "Corner"
	point.entry_id = "any_label"
	point.position = Vector2(-40, -40)
	point.direction = Vector2(1, 1) # Inspector values need not be normalized.
	source.add_child(point)
	point.owner = source
	var scene := PackedScene.new()
	assert(scene.pack(source) == OK)
	source.free()
	var encounters := Fixture.encounters_for([{"tick": 1, "approach": "any_label", "enemy": "runner", "count": 1, "spacing": 1}])
	var fixture := Fixture.new(Fixture.map_configuration(scene, encounters))
	var graphics := DisplayServer.get_name() != "headless"
	var run := fixture.mount(root, graphics)
	if graphics:
		fixture.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await physics_frame
	fixture.step()
	var actor: Node = run.runners[0]
	assert(actor.entry_boundaries.size() == 2)
	var initial: Vector2 = actor.position
	var visible_frame := -1
	for i in 80:
		fixture.step()
		await physics_frame
		if graphics:
			await RenderingServer.frame_post_draw
			if _check_corner_pixels(fixture, actor) > 0 and visible_frame < 0:
				visible_frame = i
	if graphics:
		assert(visible_frame > 0 and visible_frame < 80)
	assert(actor.position.x > initial.x and actor.position.y > initial.y)
	assert(Rect2(run.Content.bounds).encloses(actor.ground.footprint()))
	assert(actor.get_collision_exceptions().is_empty())
	fixture.dispose()

func _check_corner_pixels(fixture: Fixture, actor: Node) -> int:
	var catalog: RefCounted = fixture.run.get_node("World").catalog
	var art: Image = catalog.images[actor.ground.sprite_key]
	var screen := fixture.viewport.get_texture().get_image()
	var frame := Rect2i(catalog.frame_rect(actor.ground.sprite_key, actor.ground.anchor().round()))
	var painted := 0
	for y in art.get_height():
		for x in art.get_width():
			var point := frame.position + Vector2i(x, y)
			var pixel := art.get_pixel(x, y)
			if pixel.a != 1 or not Rect2i(0, 0, screen.get_width(), screen.get_height()).has_point(point):
				continue
			assert(screen.get_pixelv(point).is_equal_approx(pixel), str([point, screen.get_pixelv(point), pixel]))
			painted += 1
	return painted

func _runtime_state() -> void:
	var encounters := _encounters(Probe, 4)
	encounters.stage[0].entry_parameters = {"case": "reenter"}
	var frozen := Fixture.map_configuration(_clear_scene(), encounters)
	var first := Fixture.new(frozen)
	first.mount(root)
	var other := Fixture.new(frozen)
	other.mount(root)
	first.context.set_paused(true)
	first.step(8)
	assert(first.run.schedule._programs[0].calls == 0)
	first.context.set_paused(false)
	for i in 4:
		first.step()
		await physics_frame
	var trace := first.events().filter(func(event): return event.kind == "enemy_spawned")
	assert(trace.size() == 4 and first.run.schedule._programs[0].calls == 4)
	assert(other.run.schedule._programs[0].calls == 0 and other.context.clock.tick == 0)
	var source: RefCounted = first.run.schedule._programs[0]
	first.dispose()
	assert(source.world == null)
	for i in 4:
		other.step()
		await physics_frame
	assert(other.events().filter(func(event): return event.kind == "enemy_spawned") == trace)
	other.dispose()
	# Rotation changes the next spawn's angle according to current authority time.
	encounters = _encounters(Ring, 4)
	encounters.stage[0].entry_parameters = {"rotation_per_tick": 0.1}
	var fixture := Fixture.new(Fixture.map_configuration(_clear_scene(), encounters))
	var run := fixture.mount(root)
	for i in 4:
		fixture.step()
		await physics_frame
	var entries := fixture.events().filter(func(event): return event.kind == "enemy_spawned")
	var center: Vector2 = Rect2(run.Content.bounds).get_center()
	for i in entries.size():
		var expected: float = TAU * i / 4.0 + i * 0.1
		assert((entries[i].data.position - center).normalized().is_equal_approx(Vector2.from_angle(expected)))
	fixture.dispose()

func _rejections() -> void:
	var encounters := _encounters(Probe, 4)
	encounters.stage[0].entry_parameters = {"case": "invalid"}
	var fixture := Fixture.new(Fixture.map_configuration(_clear_scene(), encounters))
	var run := fixture.mount(root)
	for i in 4:
		fixture.step()
		await physics_frame
	assert(run.schedule.rejected.size() == 3 and run.runners.size() == 1, str(run.schedule.rejected))
	assert(fixture.events().filter(func(event): return event.kind == "enemy_entry_rejected").size() == 3)
	assert(str(run.schedule.rejected).contains("direction never enters bounds"))
	assert(str(run.schedule.rejected).contains("visible ground footprint"))
	fixture.dispose()
	# A live foundation added after preflight still blocks a generated approach.
	encounters.stage[0].entry_parameters = {}
	fixture = Fixture.new(Fixture.map_configuration(_clear_scene(), encounters))
	run = fixture.mount(root)
	run.get_node("World").add_foundation("live_blocker", Rect2(0, -5, 1280, 30))
	fixture.step()
	assert(run.runners.is_empty() and run.schedule.rejected.size() == 1)
	assert(str(run.schedule.rejected).contains("blocked entry"))
	fixture.dispose()
	encounters.stage[0].entry_parameters = {"case": "shutdown"}
	fixture = Fixture.new(Fixture.map_configuration(_clear_scene(), encounters))
	run = fixture.mount(root)
	fixture.step()
	assert(fixture.context.closed and run.runners.is_empty() and not run.schedule.valid)
	assert(run.schedule._programs.is_empty())
	fixture.dispose()

func _validate_script() -> void:
	var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	map.id = "map.invalid_program"
	map.encounters = _encounters(Ring, 4)
	map.encounters.stage[0].entry_program = preload("res://gameplay/maps/entry_point.gd")
	var problems := Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/program.tres": map}).errors()
	assert(str(problems).contains("entry_program: expected concrete EntryProgram"), str(problems))
	map.encounters.stage[0].entry_program = Ring
	map.encounters.stage[0].entry_parameters = {"radius": -1}
	problems = Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/program.tres": map}).errors()
	assert(str(problems).contains("entry_parameters.radius: expected positive"), str(problems))
