extends SceneTree

const Main := preload("res://main.tscn")
const Screen := preload("res://presentation/ui/menus/debug/profile_screen.tscn")
const Store := preload("res://core/persistence/profile_store.gd")
const Menu := preload("res://tests/support/menu_driver.gd")
const Fixture := preload("res://tests/support/run_fixture.gd")
var _folders: Array[DirAccess] = []


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _folder() -> String:
	var folder := DirAccess.create_temp("kb76_ui")
	_folders.append(folder)
	return folder.get_current_dir()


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


func _activate(screen: Control, action: StringName, pad := false) -> void:
	screen.button_for(action).grab_focus()
	await _press(JOY_BUTTON_A if pad else KEY_ENTER, pad)


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _edited_screen() -> PackedScene:
	var screen := Screen.instantiate()
	# A saved scene-only deletion/rearrangement and independent focus/theme edits.
	screen.button_for(&"profile_reset").free()
	var button: Button = screen.button_for(&"profile_reload")
	var row := HBoxContainer.new()
	row.name = "Rearranged"
	button.get_parent().add_child(row)
	row.owner = screen
	button.owner = null
	button.reparent(row)
	button.owner = screen
	screen.theme = screen.theme.duplicate(true)
	screen.theme.set_font_size("font_size", "Button", 18)
	screen.focus_policy = screen.focus_policy.duplicate(true)
	screen.focus_policy.initial = &"profile_award_a"
	var packed := PackedScene.new()
	assert(packed.pack(screen) == OK)
	screen.free()
	var path := _folder().path_join("edited.tscn")
	assert(ResourceSaver.save(packed, path) == OK)
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)


func _test() -> void:
	var device_exists := FileAccess.file_exists(Store.DEVICE_PATH)
	var device_raw := FileAccess.get_file_as_string(Store.DEVICE_PATH) if device_exists else ""
	var connections := Input.joy_connection_changed.get_connections().size()
	var path := _folder().path_join("demo.json")
	for pad in [false, true]:
		var main := Main.instantiate()
		main.device_profile.save_path = _folder().path_join("production.json")
		root.add_child(main)
		main.profile_demo.save_path = path
		await process_frame
		assert(main.profile_demo.store == null and main.run == null)
		# Reach the side DEBUG control through actual authored focus navigation.
		await _press(JOY_BUTTON_DPAD_UP if pad else KEY_UP, pad)
		assert(main.launcher.button_for(&"open_debug").has_focus())
		await _press(JOY_BUTTON_A if pad else KEY_ENTER, pad)
		assert(main.router.screen == &"debug" and main.run == null)
		await _layout(main.debug_screen, "debug")
		await _activate(main.debug_screen, &"open_profile_demo", pad)
		assert(main.router.screen == &"profile_demo")
		var demo: Resource = main.profile_demo
		var screen: Control = main.profile_screen
		assert(screen.button_for(&"profile_new_pair").has_focus())
		if not pad:
			await _activate(screen, &"profile_reset", pad)
		else:
			# A fresh main scene reopens the same committed isolated profile.
			assert(demo.store.snapshot().gems == 31)
			await _activate(screen, &"profile_retry", pad)
			assert(demo.status == "duplicate" and demo.store.snapshot().gems == 31)
			await _activate(screen, &"profile_reset", pad)
		await _activate(screen, &"profile_new_pair", pad)
		await _press(JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN, pad)
		assert(screen.button_for(&"profile_award_a").has_focus())
		await _press(JOY_BUTTON_A if pad else KEY_ENTER, pad)
		assert(demo.store.snapshot().gems == 12)
		await _activate(screen, &"profile_award_b", pad)
		assert(demo.store.snapshot().gems == 19 and demo.store.snapshot().receipts.size() == 2)
		await _activate(screen, &"profile_retry", pad)
		assert(demo.status == "duplicate" and demo.store.snapshot().gems == 19)
		await _activate(screen, &"profile_preferences", pad)
		await _activate(screen, &"profile_reload", pad)
		assert(demo.store.snapshot().preferences.display_name == "Demo only")
		assert(demo.store.snapshot().last_endpoint == {"address": "127.0.0.1", "port": 12345})
		await _activate(screen, &"profile_interrupt", pad)
		assert(demo.store.snapshot().gems == 19 and demo.store.snapshot().receipts.size() == 2)
		assert(demo.status.begins_with("Interrupted before commit"))
		await _layout(screen, "interrupted")
		await _activate(screen, &"profile_retry", pad)
		assert(demo.store.snapshot().gems == 31 and demo.store.snapshot().receipts.size() == 3)
		await _activate(screen, &"profile_retry", pad)
		assert(demo.status == "duplicate" and demo.store.snapshot().gems == 31)
		await _activate(screen, &"profile_recover", pad)
		assert(demo.status == "recovered_backup" and demo.store.snapshot().gems == 31)
		await _press(JOY_BUTTON_DPAD_DOWN if pad else KEY_DOWN, pad)
		assert(screen.hint.text.contains("recovered_backup"))
		await _layout(screen, "recovered")
		for button in screen.all_buttons():
			assert(button.action_requested.get_connections().size() == 1)
		assert(screen.action_requested.get_connections().size() == 1)
		await _press(JOY_BUTTON_B if pad else KEY_ESCAPE, pad)
		assert(main.router.screen == &"debug" and main.run == null)
		# Mouse entry is tested separately from the keyboard/controller journeys.
		await _click(main.debug_screen.button_for(&"open_profile_demo"))
		assert(main.router.screen == &"profile_demo" and demo.store.snapshot().gems == 31)
		await _click(screen.button_for(&"profile_retry"))
		assert(demo.status == "duplicate" and demo.store.snapshot().gems == 31)
		await _click(screen.button_for(&"cancel"))
		assert(main.router.screen == &"debug")
		await _press(KEY_ESCAPE)
		assert(main.router.screen == &"main" and main.run == null)
		# Persistent fixture values are never consumed as gameplay stat inputs.
		var candidate: Dictionary = demo.store.snapshot()
		candidate.generation = 9
		assert(demo.store.commit(candidate).ok)
		Menu.start(main)
		main.run.set_physics_process(false)
		assert(not main.debug_run and main.run.context.config.play_mode == "solo")
		assert(main.run.team.bp == 0 and main.run.extension == null)
		var context: RefCounted = main.run.context
		main._show_menu()
		main.pause_screen.button_for(&"open_launcher").pressed.emit()
		assert(context.closed)
		main.free()
		await process_frame
		assert(Input.joy_connection_changed.get_connections().size() == connections)
	await _authoring()
	_multiplayer_isolation()
	assert(FileAccess.file_exists(Store.DEVICE_PATH) == device_exists)
	if device_exists:
		assert(FileAccess.get_file_as_string(Store.DEVICE_PATH) == device_raw)
	print("Profile UI: real entry/GUI, simulated keyboard/controller/mouse, saved scene/focus/Theme edits, receipt/reload/recovery journey, gameplay isolation and cleanup passed")
	quit()


func _multiplayer_isolation() -> void:
	var fixture := Fixture.new(Fixture.resolve({"play_mode": "multiplayer"}))
	var run := fixture.mount(root)
	var before: Dictionary = run.participants[0].stats.snapshot()
	var configuration: Dictionary = run.context.config.snapshot()
	var store := Store.new(_folder().path_join("stats-isolation.json"))
	assert(store.open().ok)
	assert(store.apply_receipt({"run_id": "fixture", "participant_id": "seat-1", "award_sequence": 1, "gems": 100}).ok)
	var candidate := store.snapshot()
	candidate.gems = 90
	candidate.generation = 7
	candidate.purchase_history.append({"id": "fixture-purchase", "category": "max_hp", "level": 1,
		"cost": 10, "generation": 7, "refunded": false})
	assert(store.commit(candidate).ok)
	assert(run.participants[0].stats.snapshot() == before and run.context.config.snapshot() == configuration)
	fixture.dispose()
	fixture = Fixture.new(Fixture.Config.new(configuration))
	run = fixture.mount(root)
	assert(run.participants[0].stats.snapshot() == before)
	fixture.dispose()


func _authoring() -> void:
	var main := Main.instantiate()
	var old: Control = main.profile_screen
	var parent := old.get_parent()
	parent.remove_child(old)
	old.free()
	main.profile_screen = _edited_screen().instantiate()
	parent.add_child(main.profile_screen)
	main.device_profile.save_path = _folder().path_join("production.json")
	root.add_child(main)
	main.profile_demo.save_path = _folder().path_join("authoring.json")
	# An authored fixture change reaches the display and the actual commit.
	main.profile_demo.first_award = 23
	await process_frame
	await _activate(main.launcher, &"open_debug")
	await _activate(main.debug_screen, &"open_profile_demo")
	assert(main.profile_screen.button_for(&"profile_award_a").has_focus())
	assert(main.profile_screen.button_for(&"profile_reset") == null)
	await _press(KEY_ENTER)
	assert(main.profile_demo.store.snapshot().gems == 23)
	assert(main.profile_screen.details.text.contains("P1 +23 Gems"))
	await _activate(main.profile_screen, &"profile_reload")
	assert(main.profile_demo.store.snapshot().gems == 23)
	await _layout(main.profile_screen, "authored")
	assert(main.profile_screen.button_for(&"profile_reset") == null)
	await _press(KEY_ESCAPE)
	main.free()
	await process_frame


func _layout(screen: Control, label: String) -> void:
	await process_frame
	await process_frame
	var panel: Rect2 = screen.panel.get_global_rect()
	assert(root.get_visible_rect().encloses(panel), "%s panel outside viewport: %s" % [label, panel])
	var buttons: Array = screen.all_buttons().filter(func(button): return button.is_visible_in_tree())
	for index in buttons.size():
		var rect: Rect2 = buttons[index].get_global_rect()
		assert(panel.encloses(rect))
		for other in range(index + 1, buttons.size()):
			assert(not rect.intersects(buttons[other].get_global_rect()))
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var point := Vector2i(panel.position + Vector2(12, 12))
	assert(image.get_pixelv(point).is_equal_approx(screen.theme.get_stylebox("panel", "PanelContainer").bg_color))
	var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		assert(image.save_png(folder.path_join("profile-%s.png" % label)) == OK)
