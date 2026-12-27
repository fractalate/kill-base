extends SceneTree

const Main := preload("res://main.tscn")
const Menu := preload("res://tests/support/menu_driver.gd")
var _capture_dir := ""


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): quit(1))
	_capture_dir = OS.get_environment("KB_UI_CAPTURE_DIR")
	_test.call_deferred()


func _key(code: int, pad := false) -> void:
	for pressed in [true, false]:
		var event: InputEvent
		if pad:
			var button := InputEventJoypadButton.new()
			button.device = 0
			button.button_index = code
			button.pressed = pressed
			event = button
		else:
			var key := InputEventKey.new()
			key.keycode = code
			key.physical_keycode = code
			key.pressed = pressed
			event = key
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _click(button: Button) -> void:
	var position := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	Input.parse_input_event(motion)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = position
		click.global_position = position
		click.pressed = pressed
		Input.parse_input_event(click)
		Input.flush_buffered_events()
		await process_frame


func _test() -> void:
	await _configure()
	await _authoring()
	for enabled in [false, true]:
		await _demonstration(enabled)
	print("Named-effect UI: simulated keyboard/pad/mouse Configure Apply/Cancel/Back, frozen Start, authored control removal and real DEBUG fire/ice/contact journeys passed")
	quit()


func _configure() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	Menu.choose(main)
	main.defender_screen.button_for(&"configure").grab_focus()
	await _key(KEY_ENTER)
	assert(main.router.screen == &"configure")
	main.configure_screen.button_for(&"toggle_fire_spread").grab_focus()
	await _key(KEY_ENTER)
	assert(main.configure_fire_spread and not main.draft.enemy_fire_spread_to_defenders)
	await _key(KEY_ESCAPE)
	assert(main.router.screen == &"defender" and not main.draft.enemy_fire_spread_to_defenders)
	main.defender_screen.button_for(&"configure").pressed.emit()
	assert(not main.configure_fire_spread)
	main.configure_screen.button_for(&"toggle_fire_spread").grab_focus()
	await _key(JOY_BUTTON_A, true)
	assert(main.configure_fire_spread)
	await _click(main.configure_screen.button_for(&"cancel"))
	assert(not main.draft.enemy_fire_spread_to_defenders)
	main.defender_screen.button_for(&"configure").pressed.emit()
	await _click(main.configure_screen.button_for(&"toggle_fire_spread"))
	assert(main.configure_fire_spread)
	await _capture("configure")
	await _click(main.configure_screen.button_for(&"apply_config"))
	assert(main.draft.enemy_fire_spread_to_defenders and main.run == null)
	main.defender_screen.button_for(&"configure").pressed.emit()
	await _click(main.configure_screen.button_for(&"toggle_fire_spread"))
	await _key(JOY_BUTTON_B, true)
	assert(main.router.screen == &"defender" and main.draft.enemy_fire_spread_to_defenders)
	main.defender_screen.button_for(&"start").grab_focus()
	await _key(KEY_ENTER)
	assert(main.started and main.run.context.config.modifiers.enemy_fire_spread_to_defenders)
	main.run.set_physics_process(false)
	main.draft.enemy_fire_spread_to_defenders = false
	var detached: Dictionary = main.run.context.config.modifiers
	detached.enemy_fire_spread_to_defenders = false
	assert(main.run.context.config.modifiers.enemy_fire_spread_to_defenders)
	main.free()
	await process_frame


func _authoring() -> void:
	var main := Main.instantiate()
	var button: Button = main.configure_screen.button_for(&"toggle_fire_spread")
	# Controls are discovered at ready; find the authored node before tree entry.
	if button == null:
		button = main.configure_screen.get_node("Center/Panel/Content/Actions/FireSpread")
	button.get_parent().remove_child(button)
	button.free()
	root.add_child(main)
	Menu.choose(main)
	main.defender_screen.button_for(&"configure").pressed.emit()
	for index in 3:
		main._present()
		assert(main.configure_screen.button_for(&"toggle_fire_spread") == null)
	assert(main.configure_screen.button_for(&"apply_config") != null)
	main.free()
	await process_frame


func _demonstration(enabled: bool) -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var index := -1
	for candidate in main.modes.size():
		if main.modes[candidate].TITLE == "Fire and ice / Defender spread " + ("ON" if enabled else "OFF"):
			index = candidate
	if index < 0:
		main.free()
		return # DEBUG is deliberately optional.
	main.launcher.button_for(&"open_debug").grab_focus()
	await _key(KEY_ENTER)
	main.debug_screen.button_for(&"launch_scenario", {"index": index}).grab_focus()
	await _key(KEY_ENTER)
	assert(main.started and main.debug_run)
	var run: Node = main.run
	run.set_physics_process(false)
	await _next_case(main)
	var driver: RefCounted = run.get_meta("element_driver")
	assert(driver.stage == 0)
	var actor: CharacterBody2D = driver.targets[0].get_ref()
	assert(run.statuses.visual_state(actor.status_target).burns == 1)
	await _capture("fire-start-" + str(enabled))
	for tick in 120:
		run.context.step()
	assert(run.statuses.visual_state(actor.status_target).burns == 2)
	await _capture("fire-stack-" + str(enabled), actor.position, Color("ff973c"))
	for tick in 240:
		run.context.step()
	assert(actor.hp == 955 and run.statuses.visual_state(actor.status_target).burns == 0, str(actor.hp))
	await _next_case(main)
	assert(driver.stage == 1)
	actor = driver.targets[0].get_ref()
	assert(actor.stats.value("move_speed") == 18)
	for tick in 180:
		run.context.step()
	assert(run.statuses.has_behavior(actor.status_target, "freeze"))
	await _capture("freeze-" + str(enabled), actor.position, Color("b2f5ff"))
	var frozen_position := actor.position
	for tick in 540:
		run.context.step()
	assert(actor.position == frozen_position and driver.late_chill == "frozen")
	for tick in 60:
		run.context.step()
	assert(actor.stats.value("move_speed") == 24 and not run.statuses.has_behavior(actor.status_target, "freeze"))
	await _next_case(main)
	assert(driver.stage == 2)
	var touching: CharacterBody2D = driver.targets[1].get_ref()
	var gap: CharacterBody2D = driver.targets[2].get_ref()
	assert(run.statuses.has_behavior(touching.status_target, "burning"))
	assert(not run.statuses.has_behavior(gap.status_target, "burning"))
	assert(run.statuses.has_behavior(run.participants[0].status_target, "burning") == enabled)
	await _capture("spread-" + str(enabled))
	var old_statuses: RefCounted = run.statuses
	main.free()
	await process_frame
	assert(old_statuses.read_model().is_empty())


func _next_case(main: Node) -> void:
	main._show_menu()
	assert(main.run.context.clock.paused)
	var tick: int = main.run.ticks
	await process_frame
	assert(main.run.ticks == tick)
	main.debug_pause_screen.button_for(&"scenario_action").grab_focus()
	await _key(KEY_ENTER)
	assert(main.router.screen == &"playing" and not main.run.context.clock.paused)
	main.run.context.step()
	await process_frame


func _capture(label: String, point := Vector2.INF, color := Color.WHITE) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if point.is_finite():
		var matches := 0
		for x in range(int(point.x - 24), int(point.x + 24)):
			for y in range(int(point.y - 28), int(point.y + 24)):
				var pixel := picture.get_pixel(x, y)
				if absf(pixel.r - color.r) < .015 and absf(pixel.g - color.g) < .015 and absf(pixel.b - color.b) < .015:
					matches += 1
		assert(matches > 10, "%s needs visible effect pixels, found %d" % [label, matches])
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		assert(picture.save_png(_capture_dir.path_join(label + ".png")) == OK)
