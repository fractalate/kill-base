extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")


func _initialize() -> void:
	create_timer(70).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var path := "res://debug/battle/scenario.gd"
	if not ResourceLoader.exists(path):
		print("Optional battle DEBUG omitted")
		quit()
		return
	var mode: Script = load(path)
	var fixture := Fixture.new(mode.configuration())
	var run := fixture.mount(root, true, mode)
	fixture.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mode.perform(run)
	fixture.step(10)
	assert(run.weapons.read_model().attacks.size() > 0 and not run.gear.read_model().is_empty())
	await _capture(fixture, "battle-weapons.png")
	mode.perform(run)
	assert(run.casualties.read_model().effects.size() == 1)
	fixture.step(60)
	assert(run.casualties.read_model().deaths.filter(func(record): return record.kind == "enemy").size() >= 2)
	await _capture(fixture, "battle-chain.png")
	mode.perform(run)
	assert(not run.core_alive() and not run.defeated)
	await _capture(fixture, "battle-core.png")
	fixture.dispose()
	fixture.dispose()
	await physics_frame
	print("Optional battle DEBUG uses actual weapon/gear/chain/wave/Core owners and visible live results")
	quit()


func _capture(fixture: Fixture, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = fixture.viewport.get_texture().get_image()
	assert(not image.is_empty())
	var panel: Control = fixture.run.get_node("BattleProbe/Panel")
	assert(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(panel.get_global_rect()))
	assert(image.get_pixel(310, 105).b > .05)
	var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		image.save_png(folder.path_join(name))
