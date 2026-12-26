extends SceneTree

const Main := preload("res://main.tscn")
const Options := preload("res://presentation/ui/menus/options/options_screen.tscn")
const Store := preload("res://core/persistence/profile_store.gd")
const Menu := preload("res://tests/support/menu_driver.gd")
var _folders: Array[DirAccess] = []


func _initialize() -> void:
	create_timer(50).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _path() -> String:
	var folder := DirAccess.create_temp("kb79_options")
	_folders.append(folder)
	return folder.get_current_dir().path_join("profile.json")


func _main(path: String) -> Node:
	var main := Main.instantiate()
	main.device_profile.save_path = path
	root.add_child(main)
	return main


func _press(code: int, pad := false, unicode := 0) -> void:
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
			key.unicode = unicode
			key.pressed = down
			event = key
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _activate(screen: Control, action: StringName, pad := false) -> void:
	screen.button_for(action).grab_focus()
	await _press(JOY_BUTTON_A if pad else KEY_ENTER, pad)


func _click(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = root.get_final_transform() * control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _text(value: String, field: LineEdit) -> void:
	field.grab_focus()
	field.select_all()
	for index in value.length():
		await _press(0, false, value.unicode_at(index))


func _test() -> void:
	var actual_exists := FileAccess.file_exists(Store.DEVICE_PATH)
	var actual_raw := FileAccess.get_file_as_string(Store.DEVICE_PATH) if actual_exists else ""
	var path := _path()
	var main := _main(path)
	await process_frame
	assert(main.device_profile.available and main.device_profile.store.snapshot().revision == 0)
	# Keyboard reaches ordinary Options through the authored main-menu focus order.
	await _press(KEY_DOWN)
	assert(main.launcher.button_for(&"options").has_focus())
	await _press(KEY_ENTER)
	assert(main.router.screen == &"options" and main.run == null)
	var screen: Control = main.options_screen
	assert(screen.name_field.has_focus())
	await _text("Rin 東京", screen.name_field)
	assert(main.options_draft.display_name == "Rin 東京" and screen.name_field.has_focus())
	# Caret movement edits text, while Tab/Enter and pad navigation leave the field.
	await _press(KEY_LEFT)
	assert(screen.name_field.has_focus())
	await _press(KEY_ENTER)
	assert(screen.button_for(&"toggle_fullscreen").has_focus())
	await _press(KEY_ENTER)
	assert(main.options_draft.fullscreen and not main.device_profile.preferences().fullscreen)
	await _layout(screen, "draft")
	await _press(KEY_DOWN)
	assert(screen.button_for(&"save_options").has_focus())
	await _press(KEY_ENTER)
	assert(main.device_profile.preferences() == main.options_draft)
	assert(screen.hint.text.contains("Settings saved"))
	await _mode(true)
	await _layout(screen, "saved-fullscreen")
	var fullscreen_path := _path()
	_write(fullscreen_path, FileAccess.get_file_as_string(path))
	# Cancel via controller B does not commit or change the actual window mode.
	await _activate(screen, &"toggle_fullscreen", true)
	await _text("Discard", screen.name_field)
	await _press(JOY_BUTTON_B, true)
	assert(main.router.screen == &"main")
	assert(main.device_profile.preferences().display_name == "Rin 東京")
	await _mode(true)
	await _activate(main.launcher, &"options", true)
	assert(screen.name_field.text == "Rin 東京" and main.options_draft.fullscreen)
	await _press(JOY_BUTTON_DPAD_DOWN, true)
	assert(screen.button_for(&"toggle_fullscreen").has_focus())
	await _press(JOY_BUTTON_A, true)
	await _click(screen.button_for(&"save_options"))
	assert(not main.device_profile.preferences().fullscreen)
	await _mode(false)
	var windowed_path := _path()
	_write(windowed_path, FileAccess.get_file_as_string(path))
	await _layout(screen, "saved-windowed")
	# Mouse text entry, Cancel button and keyboard Escape all discard edits.
	await _click(screen.name_field)
	await _text("Cancel me", screen.name_field)
	await _click(screen.button_for(&"cancel"))
	await _activate(main.launcher, &"options")
	assert(screen.name_field.text == "Rin 東京")
	await _text("Escape me", screen.name_field)
	await _press(KEY_ESCAPE)
	await _activate(main.launcher, &"options")
	assert(screen.name_field.text == "Rin 東京")
	await _validation_and_storage(main)
	# The shared owner preserves unrelated fields committed by future domain consumers.
	var store: Store = main.device_profile.store
	assert(store.apply_receipt({"run_id": "r", "participant_id": "p", "award_sequence": 1, "gems": 20}).ok)
	assert(store.remember_successful_endpoint("localhost", 7777).ok)
	assert(store.reserve_run_id().ok)
	var candidate := store.snapshot()
	candidate.generation = 3
	candidate.gems = 15
	candidate.purchase_history.append({"id": "purchase", "category": "max_hp", "level": 1, "cost": 5, "generation": 3, "refunded": false})
	assert(store.commit(candidate).ok)
	var before := store.snapshot()
	await _text("Final name", screen.name_field)
	await _activate(screen, &"save_options")
	var after := store.snapshot()
	before.erase("revision")
	before.erase("preferences")
	after.erase("revision")
	after.erase("preferences")
	assert(before == after)
	# Isolated DEBUG mutations do not touch the shared production owner or window mode.
	await _activate(screen, &"cancel")
	await _activate(main.launcher, &"open_debug")
	main.profile_demo.save_path = _path()
	await _activate(main.debug_screen, &"open_profile_demo")
	await _activate(main.profile_screen, &"profile_preferences")
	assert(store.snapshot().preferences.display_name == "Final name")
	await _mode(false)
	main.free()
	await process_frame
	await _load_failures()
	await _authoring()
	# Spawn after GUI journeys so native focus changes cannot consume their clicks.
	await _fresh_process(fullscreen_path, true)
	await _fresh_process(windowed_path, false)
	assert(FileAccess.file_exists(Store.DEVICE_PATH) == actual_exists)
	if actual_exists:
		assert(FileAccess.get_file_as_string(Store.DEVICE_PATH) == actual_raw)
	print("Options: GUI text/keyboard/pad/mouse, save/cancel/back, shared owner, failures/recovery, fresh processes, authoring and isolation passed")
	quit()


func _validation_and_storage(main: Node) -> void:
	var screen: Control = main.options_screen
	var before: Dictionary = main.device_profile.store.snapshot()
	await _activate(screen, &"toggle_fullscreen")
	await _text("x".repeat(65), screen.name_field)
	await _activate(screen, &"save_options")
	assert(screen.hint.text.contains("64 characters"))
	assert(main.device_profile.store.snapshot() == before)
	await _mode(false)
	await _text("Retry me", screen.name_field)
	# An actual filesystem failure: the staging filename is an existing directory.
	var stage: String = main.device_profile.store.path + ".next"
	assert(DirAccess.make_dir_absolute(stage) == OK)
	await _activate(screen, &"save_options")
	assert(screen.hint.text.contains("write_open_failed"))
	assert(main.device_profile.store.snapshot() == before)
	await _mode(false)
	assert(DirAccess.remove_absolute(stage) == OK)
	await _activate(screen, &"save_options")
	assert(main.device_profile.preferences().display_name == "Retry me")
	await _mode(true)
	await _activate(screen, &"toggle_fullscreen")
	await _activate(screen, &"save_options")
	await _mode(false)
	# An uncertain acknowledgement disables saving until an explicit reload.
	main.device_profile.store.files.fail_at = &"after_primary_replace"
	await _text("Committed despite lost acknowledgement", screen.name_field)
	await _activate(screen, &"save_options")
	assert(screen.hint.text.contains("commit_uncertain") and screen.button_for(&"save_options").disabled)
	await _activate(screen, &"reload_options")
	assert(screen.name_field.text == "Committed despite lost acknowledgement")
	assert(not screen.button_for(&"save_options").disabled)


func _write(path: String, raw: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file)
	file.store_string(raw)
	file.close()


func _load_failures() -> void:
	for raw in ["{broken", '{"schema_version":999}']:
		var path := _path()
		_write(path, raw)
		var main := _main(path)
		await process_frame
		assert(main.launcher.hint.text.contains("could not be loaded"))
		await _activate(main.launcher, &"options")
		assert(not main.device_profile.available and main.options_screen.button_for(&"save_options").disabled)
		assert(not main.options_screen.name_field.editable)
		await _activate(main.options_screen, &"reload_options")
		assert(FileAccess.get_file_as_string(path) == raw)
		# Profile errors do not prevent the accepted ordinary solo journey.
		await _press(KEY_ESCAPE)
		Menu.start(main)
		assert(main.run.context != null)
		main.free()
		await process_frame
	var path := _path()
	var store := Store.new(path)
	assert(store.open().ok)
	assert(store.set_preferences({"display_name": "Backup name", "fullscreen": false}).ok)
	assert(store.commit(store.snapshot()).ok)
	_write(path, "broken")
	var main := _main(path)
	await process_frame
	assert(main.launcher.hint.text.contains("Recovered the previous saved profile"))
	await _activate(main.launcher, &"options")
	assert(main.options_screen.name_field.text == "Backup name")
	await _layout(main.options_screen, "recovered")
	main.free()
	await process_frame


func _mode(fullscreen: bool) -> void:
	await process_frame
	if DisplayServer.get_name() != "headless":
		assert(root.mode == (Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED))
		assert(DisplayServer.window_get_mode() == (DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED))


func _fresh_process(path: String, fullscreen: bool) -> void:
	var args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--audio-driver", "Dummy"])
	if DisplayServer.get_name() == "headless":
		args.append("--headless")
	else:
		args.append_array(["--display-driver", "x11", "--rendering-method", "gl_compatibility"])
	args.append_array(["--script", "res://tests/support/options_process.gd", "--", path, str(fullscreen)])
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	assert(code == 0 and str(output).contains("Fresh application restored"), str(output))


func _authoring() -> void:
	var screen := Options.instantiate()
	screen.button_for(&"save_options").free()
	var button: Button = screen.button_for(&"cancel")
	var row := HBoxContainer.new()
	button.get_parent().add_child(row)
	row.owner = screen
	button.owner = null
	button.reparent(row)
	button.owner = screen
	screen.theme = screen.theme.duplicate(true)
	screen.theme.set_font_size("font_size", "Button", 18)
	screen.focus_policy = screen.focus_policy.duplicate(true)
	screen.focus_policy.initial = &"cancel"
	screen.focus_policy.order.assign([&"cancel", &"display_name", &"toggle_fullscreen"])
	var packed := PackedScene.new()
	assert(packed.pack(screen) == OK)
	screen.free()
	var scene_path := _path() + ".tscn"
	assert(ResourceSaver.save(packed, scene_path) == OK)
	packed = ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var main := Main.instantiate()
	var old: Control = main.options_screen
	var parent := old.get_parent()
	parent.remove_child(old)
	old.free()
	main.options_screen = packed.instantiate()
	parent.add_child(main.options_screen)
	main.device_profile.save_path = _path()
	root.add_child(main)
	await process_frame
	await _activate(main.launcher, &"options")
	assert(main.options_screen.button_for(&"cancel").has_focus())
	assert(main.options_screen.button_for(&"save_options") == null)
	await _press(KEY_TAB)
	assert(main.options_screen.name_field.has_focus())
	await _text("Unsaved", main.options_screen.name_field)
	main._present()
	main._present()
	assert(main.device_profile.preferences().display_name == "")
	assert(main.options_screen.button_for(&"save_options") == null)
	await _layout(main.options_screen, "authored")
	await _press(KEY_ESCAPE)
	assert(main.router.screen == &"main")
	main.free()
	await process_frame


func _layout(screen: Control, label: String) -> void:
	await process_frame
	await process_frame
	var panel: Rect2 = screen.panel.get_global_rect()
	assert(root.get_visible_rect().encloses(panel), "%s panel outside viewport: %s" % [label, panel])
	var controls: Array = screen.focus_controls().filter(func(control): return control.is_visible_in_tree())
	for index in controls.size():
		var rect: Rect2 = controls[index].get_global_rect()
		assert(panel.encloses(rect))
		for other in range(index + 1, controls.size()):
			assert(not rect.intersects(controls[other].get_global_rect()))
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var point := Vector2i(panel.position + Vector2(12, 12))
	assert(image.get_pixelv(point).is_equal_approx(screen.theme.get_stylebox("panel", "PanelContainer").bg_color))
	var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		assert(image.save_png(folder.path_join("options-%s.png" % label)) == OK)
