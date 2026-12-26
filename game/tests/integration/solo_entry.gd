extends SceneTree

const Main := preload("res://main.tscn")
const Menu := preload("res://tests/support/menu_driver.gd")
const Fixture := preload("res://tests/support/run_fixture.gd")
var captures := 0


class CountingCatalog:
	extends "res://core/content_registry/catalog.gd"
	var resolutions := 0

	func resolve(config: Config) -> Config:
		resolutions += 1
		return super.resolve(config)


func _initialize() -> void:
	create_timer(35).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _press(code: int, pad := false) -> void:
	for down in [true, false]:
		var event: InputEvent
		if pad:
			var button := InputEventJoypadButton.new()
			button.device = 2
			button.button_index = code
			button.pressed = down
			event = button
		else:
			var key := InputEventKey.new()
			key.keycode = code
			key.physical_keycode = code
			key.pressed = down
			event = key
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _test() -> void:
	var connections := Input.joy_connection_changed.get_connections().size()
	for pad in [false, true]:
		var main := Main.instantiate()
		var catalog := CountingCatalog.new()
		main.catalog = catalog
		root.add_child(main)
		await process_frame
		assert(main.router.screen == &"main" and main.run == null)
		assert(catalog.resolutions == 0)
		assert(main.launcher.button_for(&"launch_scenario") == null)
		assert(not main.launcher.button_for(&"options").disabled)
		for action in [&"store", &"multiplayer"]:
			assert(main.launcher.button_for(action).disabled)
		await _layout(main.launcher, "main")
		# Accept on fresh launch selects Single Player, then the real two-map chooser.
		await _press(JOY_BUTTON_A if pad else KEY_ENTER, pad)
		assert(main.router.screen == &"map" and main.router.history == [&"main"])
		await _layout(main.map_screen, "maps")
		await _press(JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN, pad)
		await _press(JOY_BUTTON_A if pad else KEY_ENTER, pad)
		assert(main.selected_map_id == "map.giant_crosswalk_b" and main.router.screen == &"defender")
		assert(main.run == null and catalog.resolutions == 0)
		assert(main.pause_screen.button_for(&"scenario_action") == null)
		await _layout(main.defender_screen, "defender")
		# Configure is a separate edit transaction: Cancel discards and Apply retains.
		main.defender_screen.button_for(&"configure").pressed.emit()
		main.configure_screen.button_for(&"adjust_seed", {"delta": 1}).pressed.emit()
		assert(main.configure_seed == 2 and main.draft.seed == 1)
		await _layout(main.configure_screen, "configure")
		await _press(JOY_BUTTON_B if pad else KEY_ESCAPE, pad)
		assert(main.router.screen == &"defender" and main.draft.seed == 1)
		main.defender_screen.button_for(&"configure").pressed.emit()
		main.configure_screen.button_for(&"adjust_seed", {"delta": 1}).pressed.emit()
		main.configure_screen.button_for(&"apply_config").pressed.emit()
		assert(main.draft.seed == 2 and main.run == null)
		# Back retraces only screens visited, with no actors or live subscriptions.
		for target in [&"map", &"main"]:
			await _press(JOY_BUTTON_B if pad else KEY_ESCAPE, pad)
			assert(main.router.screen == target and main.run == null)
		assert(catalog.resolutions == 0 and Input.joy_connection_changed.get_connections().size() == connections)
		main.launcher.button_for(&"single_player").pressed.emit()
		assert(main.map_screen.button_for(&"pick_map", {"map_id": "map.giant_crosswalk_b"}).has_focus())
		Menu.choose(main, "map.giant_crosswalk_b")
		assert(main.draft.seed == 2)
		# Stale/broken payloads and invalid config cannot create a run.
		var pick: String = main.draft.defender_id
		main._on_action(&"pick_defender", {"defender_id": "missing"})
		assert(main.draft.defender_id == pick and main.run == null)
		main.draft.defender_id = "missing"
		main.defender_screen.button_for(&"start").pressed.emit()
		assert(main.run == null and main.router.screen == &"defender" and not main.feedback.is_empty())
		main.draft.defender_id = pick
		for attempt in 3:
			main.defender_screen.button_for(&"start").pressed.emit()
			var run: Node = main.run
			run.set_physics_process(false)
			var context: RefCounted = run.context
			assert(context.config.seed == 2 and context.config.map_id == "map.giant_crosswalk_b")
			assert(context.config.starting_lineup[0].defender_id == pick)
			assert(catalog.resolutions == attempt + 1)
			assert(run.configuration.snapshot() == context.config.snapshot())
			if attempt == 1:
				run.player.health.reset_for_setup(0)
				run.rules.evaluate_outcome()
				assert(main.router.screen == &"defeat")
			else:
				await _press(JOY_BUTTON_START if pad else KEY_ESCAPE, pad)
				assert(main.router.screen == &"pause" and context.clock.paused)
			main.pause_screen.button_for(&"open_launcher").pressed.emit()
			assert(context.closed and main.run == null and not main.started)
			assert(not run.defeat.is_connected(main._show_defeat))
			assert(context.event_emitted.get_connections().is_empty())
			await process_frame
			assert(Input.joy_connection_changed.get_connections().size() == connections)
			Menu.choose(main, "map.giant_crosswalk_b")
			assert(main.draft.seed == 2 and main.draft.defender_id == pick)
		main.free()
		await process_frame
	await _entry_authoring()
	await _catalog_paths()
	await _debug_isolation()
	print("Solo entry: Start-only resolution, Back/Cancel, retained choices, catalog cardinalities, simulated keyboard/pad, repeated cleanup and DEBUG isolation passed")
	quit()


func _entry_authoring() -> void:
	# Save/reload a scene-only Start deletion and independent action rearrangement.
	var original := load("res://presentation/ui/menus/solo/defender_screen.tscn") as PackedScene
	var screen := original.instantiate()
	screen.button_for(&"start").free()
	var row := HBoxContainer.new()
	row.name = "Rearranged"
	var configure: Button = screen.button_for(&"configure")
	configure.get_parent().add_child(row)
	row.owner = screen
	for action in [&"configure", &"cancel"]:
		var button: Button = screen.button_for(action)
		button.owner = null
		button.reparent(row)
		button.owner = screen
	var packed := PackedScene.new()
	assert(packed.pack(screen) == OK)
	screen.free()
	var folder := DirAccess.create_temp("kb79_ui")
	var path := folder.get_current_dir().path_join("defender.tscn")
	assert(ResourceSaver.save(packed, path) == OK)
	var main := Main.instantiate()
	var old: Control = main.defender_screen
	var parent := old.get_parent()
	parent.remove_child(old)
	old.free()
	main.defender_screen = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP).instantiate()
	parent.add_child(main.defender_screen)
	root.add_child(main)
	Menu.choose(main)
	for repetition in 4:
		main._present()
	assert(main.defender_screen.button_for(&"start") == null)
	assert(main.defender_screen._choices.size() == 2 and main.run == null)
	assert(main.defender_screen._warnings.size() == 1)
	await _layout(main.defender_screen, "deleted-start")
	main.defender_screen.button_for(&"configure").pressed.emit()
	main.configure_screen.button_for(&"cancel").pressed.emit()
	assert(main.router.screen == &"defender" and main.run == null)
	main.free()
	await process_frame


func _catalog_paths() -> void:
	# Controlled extra setting/Defender: verify list membership alongside shipped Nao/Rin.
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.selection_fixture"
	setting.data.name = "Selection fixture"
	setting.data.maps = ["map.giant_crosswalk"]
	var alternate := load("res://packs/rosters/idols/defenders/nao/defender.tres").duplicate(true)
	alternate.id = "defender.selection_fixture"
	alternate.data.name = "Fixture alternate"
	alternate.frames = {}
	var roster := load("res://packs/rosters/idols/roster.tres").duplicate(true)
	roster.id = "roster.selection_fixture"
	roster.data.defenders = ["defender.nao", alternate.id]
	setting.data.scenario.rosters = [roster.id]
	setting.data.scenario.defenders = roster.data.defenders.duplicate()
	var catalog := CountingCatalog.new(["res://packs", "res://gameplay/pickups"],
		{"fixture/setting": setting, "fixture/alternate": alternate, "fixture/roster": roster})
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var main := Main.instantiate()
	main.catalog = catalog
	root.add_child(main)
	main.launcher.button_for(&"single_player").pressed.emit()
	assert(main.router.screen == &"setting")
	main.setting_screen.button_for(&"pick_setting", {"setting_id": setting.id}).pressed.emit()
	assert(main.router.screen == &"defender" and main.router.history == [&"main", &"setting"])
	assert(main.defender_screen._choices.size() == 2)
	main.defender_screen.button_for(&"pick_defender", {"defender_id": alternate.id}).pressed.emit()
	main.defender_screen.button_for(&"cancel").pressed.emit()
	assert(main.router.screen == &"setting" and main.run == null)
	main.setting_screen.button_for(&"pick_setting", {"setting_id": setting.id}).pressed.emit()
	assert(main.draft.defender_id == alternate.id and catalog.resolutions == 0)
	main.defender_screen.button_for(&"start").pressed.emit()
	assert(main.run.context.config.starting_lineup[0].defender_id == alternate.id)
	assert(main.run.Content.defender.name == "Fixture alternate" and catalog.resolutions == 1)
	main.free()
	await process_frame
	# One available setting/map skips both chooser screens, including Back history.
	var one := CountingCatalog.new()
	one._records["setting.urban_japan"].data.maps = ["map.giant_crosswalk"]
	main = Main.instantiate()
	main.catalog = one
	root.add_child(main)
	main.launcher.button_for(&"single_player").pressed.emit()
	assert(main.router.screen == &"defender" and main.router.history == [&"main"])
	main.defender_screen.button_for(&"cancel").pressed.emit()
	assert(main.router.screen == &"main" and main.run == null and one.resolutions == 0)
	main.free()
	await process_frame


func _debug_isolation() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	Menu.choose(main, "map.giant_crosswalk_b")
	main.draft.seed = 23
	main._on_action(&"cancel")
	main._on_action(&"cancel")
	main.launcher.button_for(&"open_debug").pressed.emit()
	assert(main.router.screen == &"debug" and main.run == null)
	await _layout(main.debug_screen, "debug")
	for index in main.modes.size():
		var mode: Script = main.modes[index]
		main.debug_screen.button_for(&"launch_scenario", {"index": index}).pressed.emit()
		assert(main.debug_run and main.started and main.run.scenario_script == mode)
		main.run.set_physics_process(false)
		if mode.TITLE.begins_with("Systems"):
			assert(main.run.context.config.seed == 41 and main.run.schedule.waves.size() == 4)
		main._show_menu()
		await _layout(main.debug_pause_screen, "debug-pause")
		main.debug_pause_screen.button_for(&"scenario_action").pressed.emit()
		assert(main.router.screen == &"playing")
		main._show_menu()
		var context: RefCounted = main.run.context
		main.debug_pause_screen.button_for(&"open_debug").pressed.emit()
		assert(main.router.screen == &"debug" and main.run == null and context.closed)
		assert(main.draft.map_id == "map.giant_crosswalk_b" and main.draft.seed == 23)
	main.debug_screen.button_for(&"cancel").pressed.emit()
	Menu.start(main, "map.giant_crosswalk_b")
	assert(main.run.context.config.seed == 23 and not main.run.scenario_script and not main.run.extension)
	assert(main.run.Content.waves.map(func(wave): return wave.count) == [75, 75])
	assert(main.run.team.bp == 0 and main.run.get_node("World").markers.is_empty())
	main.free()
	await process_frame


func _layout(screen: Control, label: String) -> void:
	await process_frame
	await process_frame
	var panel: Rect2 = screen.panel.get_global_rect()
	assert(root.get_visible_rect().encloses(panel), "%s panel outside viewport: %s" % [label, panel])
	var buttons: Array = screen.all_buttons().filter(func(button): return button.is_visible_in_tree())
	for i in buttons.size():
		var rect: Rect2 = buttons[i].get_global_rect()
		assert(root.get_visible_rect().encloses(rect))
		for j in range(i + 1, buttons.size()):
			assert(not rect.intersects(buttons[j].get_global_rect()), label)
	if label == "main":
		assert(not panel.intersects(screen.button_for(&"open_debug").get_global_rect()))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var capture := root.get_texture().get_image()
		var style: StyleBoxFlat = screen.theme.get_stylebox("panel", "PanelContainer")
		assert(capture.get_pixelv(Vector2i(panel.position + Vector2(12, 18))).is_equal_approx(style.bg_color))
		var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
		if not folder.is_empty():
			assert(capture.save_png(folder.path_join("entry-%s-%d.png" % [label, captures])) == OK)
		captures += 1
