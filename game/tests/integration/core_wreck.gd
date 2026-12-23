extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")


func _initialize() -> void:
	create_timer(70).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _configuration(choice: String) -> Fixture.Config:
	var core := load("res://packs/buildings/urban_japan/command_vehicle/building.tres").duplicate(true)
	core.id = "building.wreck_fixture"
	core.frames = {}
	if choice == "alternate":
		core.data.destroyed = "buildings/barricade"
	elif choice == "none":
		core.data.erase("destroyed")
	var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	map.id = "map.wreck_fixture"
	map.encounters = Fixture.encounters_for([])
	var scene: Node = map.scene.instantiate()
	scene.get_node("core").building = core
	map.scene = PackedScene.new()
	assert(map.scene.pack(scene) == OK)
	scene.free()
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.wreck_fixture"
	setting.data.maps = [map.id]
	setting.data.buildings.core = core.id
	setting.data.scenario.buildings.append(core.id)
	var catalog := Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/core.tres": core, "fixture/map.tres": map, "fixture/setting.tres": setting})
	return Fixture.resolve({"setting_id": setting.id, "map_id": map.id, "eligible_content": setting.data.scenario, "run_type": "endless"}, catalog)


func _test() -> void:
	for choice in ["wreck", "alternate", "none"]:
		var config := _configuration(choice)
		var fixture := Fixture.new(config)
		var run := fixture.mount(root, true)
		var world: Node = run.get_node("World")
		var site: Rect2 = run.Content.core_site
		var anchor: Vector2 = world.remains_anchor(site)
		assert(anchor == world.placements.core.anchor())
		run.damage_structure(site, run.Content.durability(site), "fixture")
		assert(not world.standing(site) and world.structures[site].collision_layer == 0 and not run.core_alive())
		if choice != "none":
			assert(world.catalog.status[run.Content.building_at(site).destroyed] == "Painted")
		for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			await _capture(fixture, choice, size)
		if choice == "wreck":
			run.player.place(Vector2(site.position.x - 24, site.get_center().y))
			await physics_frame
			for tick in 50:
				fixture.move_at(run.ticks + 1, Vector2.RIGHT)
				fixture.step()
				await physics_frame
			assert(run.player.position.x > site.end.x + 16)
			assert(fixture.actor_at(Vector2(site.position.x - 20, site.get_center().y)).is_empty())
			var runner: CharacterBody2D = run.runners[0]
			for tick in 120:
				runner.advance(world, run.player.position, false, 1.0 / 60)
				await physics_frame
			assert(runner.position.x > site.end.x + 8)
			var wall: Rect2 = run.Content.walls[0]
			world.set_health(wall, 30)
			run.team.bp = 100
			run.participants[0].repair_held = true
			for step in 30:
				run._maintain()
			assert(world.hp[wall] == 30 and run.team.bp == 100)
		fixture.dispose()
		var fresh := Fixture.new(config)
		fresh.mount(root)
		assert(fresh.run.core_alive() and fresh.run.get_node("World").standing(site))
		fresh.dispose()
	print("Core wreck: authored vehicle/alternate/neutral artwork, anchor/label separation at two resolutions, passability, repair shutdown and clean restart passed")
	quit()


func _capture(fixture: Fixture, choice: String, size: Vector2i) -> void:
	if DisplayServer.get_name() == "headless":
		return
	fixture.viewport.size = size
	fixture.viewport.size_2d_override = Vector2i(1280, 720)
	fixture.viewport.size_2d_override_stretch = true
	fixture.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	fixture.run._update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = fixture.viewport.get_texture().get_image()
	var world: Node = fixture.run.get_node("World")
	var site: Rect2 = fixture.run.Content.core_site
	var bounds: Rect2 = world.remains_bounds(site)
	var scale := float(size.x) / 1280.0
	var pixels := 0
	for y in range(int(bounds.position.y * scale), int(bounds.end.y * scale)):
		for x in range(int(bounds.position.x * scale), int(bounds.end.x * scale)):
			var color := image.get_pixel(x, y)
			if color.r > .25 and color.r > color.b * 1.15:
				pixels += 1
	if choice == "wreck":
		assert(pixels > 5, "Visible warm wreck details must remain below the CORE DOWN label")
	var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		image.save_png(folder.path_join("core-%s-%d.png" % [choice, size.x]))
