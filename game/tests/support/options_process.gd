extends SceneTree

# Launch the real application in a fresh process against an isolated profile.
const Main := preload("res://main.tscn")


func _initialize() -> void:
	create_timer(10).timeout.connect(func(): quit(1))
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var main := Main.instantiate()
	main.device_profile.save_path = args[0]
	root.add_child(main)
	await process_frame
	main.launcher.button_for(&"options").pressed.emit()
	await process_frame
	var preferences: Dictionary = main.options_draft
	assert(preferences == {"display_name": "Rin 東京", "fullscreen": args[1] == "true"})
	assert(main.options_screen.name_field.text == preferences.display_name)
	if DisplayServer.get_name() != "headless":
		assert(root.mode == (Window.MODE_FULLSCREEN if preferences.fullscreen else Window.MODE_WINDOWED))
		assert(DisplayServer.window_get_mode() == (DisplayServer.WINDOW_MODE_FULLSCREEN if preferences.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED))
	main.free()
	print("Fresh application restored preferences and window mode")
	quit()
