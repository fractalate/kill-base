extends SceneTree

const Menu := preload("res://tests/support/menu_driver.gd")
const Main := preload("res://main.tscn")
const Fixture := preload("res://tests/support/run_fixture.gd")
const PauseScreen := preload("res://presentation/ui/menus/pause/pause_screen.tscn")
var _folders: Array[DirAccess] = []
var _controlled_run: Node


class FlowProbe:
	extends "res://presentation/ui/menus/pause/pause_flow.gd"
	var activations := 0

	func handle(action: StringName) -> StringName:
		if action == &"local_example":
			activations += 1
			return &"" # Handled locally; no domain effect or navigation.
		return super.handle(action)


func _initialize() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		_freeze()
		await process_frame


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		_freeze()
		await process_frame


func _freeze() -> void:
	if is_instance_valid(_controlled_run):
		_controlled_run.set_physics_process(false)


func _edited_screen(remove_button: bool) -> PackedScene:
	var folder := DirAccess.create_temp("kb72_ui")
	_folders.append(folder)
	var screen := PauseScreen.instantiate()
	if remove_button:
		# The only authoring edit: delete a button. Leave flow, model and focus untouched.
		screen.button_for(&"resume").free()
	else:
		var row := HBoxContainer.new()
		row.name = "Rearranged"
		var moved: Array = [screen.button_for(&"resume"), screen.button_for(&"open_launcher")]
		moved[0].get_parent().add_child(row)
		row.owner = screen
		for button in moved:
			button.owner = null
			button.reparent(row)
			button.owner = screen
		var theme: Theme = screen.theme.duplicate(true)
		theme.set_font_size("font_size", "Button", 18)
		var panel := theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
		panel.bg_color = Color("263e38")
		var theme_path := folder.get_current_dir().path_join("edited.tres")
		assert(ResourceSaver.save(theme, theme_path) == OK)
		screen.theme = ResourceLoader.load(theme_path, "", ResourceLoader.CACHE_MODE_IGNORE)
		screen.focus_policy = screen.focus_policy.duplicate(true)
		screen.focus_policy.initial_by_state[&"pause"] = &"open_launcher"
		screen.focus_policy.order.assign([&"open_launcher", &"resume", &"scenario_action"])
	var packed := PackedScene.new()
	assert(packed.pack(screen) == OK)
	screen.free()
	var path := folder.get_current_dir().path_join("edited.tscn")
	assert(ResourceSaver.save(packed, path) == OK)
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)


func _domain_trace(run: Node) -> Array:
	var results: Array = []
	for direction in [Vector2(2, 0), Vector2.ZERO, Vector2.LEFT]:
		var command := Fixture.Command.new(run.context.id, run.participant_id, &"legacy", &"move",
			{"direction": direction}, run.defender_entity_id)
		var result: RefCounted = run.context.submit(command)
		results.append([result.accepted, result.code, result.tick, result.data])
	assert(results.map(func(result): return result[1]) == [&"invalid_direction", &"accepted", &"input_already_applied"])
	var model: Dictionary = run.context.read_model(&"legacy")
	assert(model.statuses.run_id == run.context.id)
	model.statuses.erase("run_id") # Compare behavior across independent scopes, like EventId below.
	var events: Array = run.context.events_after()
	for event in events:
		event.erase("run_id")
	return [results, model, events]


func _launch_b(main: Node) -> void:
	Menu.start(main, "map.giant_crosswalk_b")
	_controlled_run = main.run
	_freeze()


func _test() -> void:
	var connection_count := Input.joy_connection_changed.get_connections().size()
	var scenes := [PauseScreen, _edited_screen(false), _edited_screen(true)]
	var traces: Array = []
	for variant in scenes.size():
		var main := Main.instantiate()
		var old: Control = main.pause_screen
		var parent := old.get_parent()
		parent.remove_child(old)
		old.free()
		main.pause_screen = scenes[variant].instantiate()
		parent.add_child(main.pause_screen)
		root.add_child(main)
		await process_frame
		var preview: Node = main.run
		main.launcher.button_for(&"single_player").pressed.emit()
		main.map_screen.action_requested.emit(&"pick_map", {"map_id": "map.missing"})
		assert(main.run == preview and main.router.screen == &"map" and not main.feedback.is_empty())
		_launch_b(main)
		var context: RefCounted = main.run.context
		var frozen: Dictionary = context.config.snapshot()
		main._show_menu()
		await _check_layout(main.pause_screen, variant)
		var initial := &"resume" if variant == 0 else &"open_launcher"
		assert(main.pause_screen.button_for(initial).has_focus())
		if variant == 2:
			assert(main.pause_screen.button_for(&"resume") == null)
			assert(main.pause_screen.choices_container == null)
		var fixture := Fixture.new(Fixture.Config.new(frozen))
		var baseline := fixture.mount(root)
		await physics_frame
		var expected := _domain_trace(baseline)
		fixture.dispose()
		var focused: Control = root.gui_get_focus_owner()
		var following: Control = focused.get_node(focused.focus_neighbor_bottom)
		await _key(KEY_DOWN)
		assert(following.has_focus())
		for repetition in 8:
			assert(context.clock.paused)
			var tick: int = context.clock.tick
			var blocked := Fixture.Command.new(context.id, main.run.participant_id, &"legacy", &"move",
				{"direction": Vector2.ZERO}, main.run.defender_entity_id)
			assert(context.submit(blocked).code == &"run_paused")
			assert(not context.step() and context.clock.tick == tick)
			if repetition % 2 == 0:
				await _key(KEY_ESCAPE)
			else:
				await _pad(JOY_BUTTON_B)
			assert(main.router.screen == &"playing" and not context.clock.paused)
			assert(main.run.context == context and context.config.snapshot() == frozen)
			main._show_menu()
			assert(main.pause_screen.action_requested.get_connections().size() == 1)
			for button in main.pause_screen.all_buttons():
				assert(button.action_requested.get_connections().size() == 1)
		main._on_action(&"cancel")
		_freeze()
		traces.append(_domain_trace(main.run))
		assert(traces.back() == expected, "Authored UI changed authoritative trace: %s expected %s" % [traces.back(), expected])
		# A changed Back destination is purely flow policy, without any scene edit.
		main.pause_flow.back_action = &"open_launcher"
		main._show_menu()
		var old_button: Button = main.map_screen.all_buttons().back()
		await _pad(JOY_BUTTON_B)
		assert(main.router.screen == &"map" and not main.started and context.closed)
		assert(main.selected_map_id == "map.giant_crosswalk_b")
		# The retained model is separate from the live run; choosing B again creates fresh authority.
		_launch_b(main)
		assert(main.run.context.config.snapshot() == frozen and main.run.context != context)
		assert(old_button == null or not is_instance_valid(old_button) or old_button.action_requested.get_connections().is_empty())
		var current: RefCounted = main.run.context
		main._show_defeat()
		assert(not main.pause_screen.button_for(&"open_launcher").disabled)
		main.pause_screen.button_for(&"open_launcher").pressed.emit()
		assert(current.closed and main.router.screen == &"map")
		main.free()
		await process_frame
		assert(context.command_completed.get_connections().is_empty())
		assert(context.event_emitted.get_connections().is_empty())
		assert(Input.joy_connection_changed.get_connections().size() == connection_count)
	assert(traces[0] == traces[1] and traces[1] == traces[2])
	await _screen_contract()
	await _flow_contract()
	print("UI contract: scene-only deletion, saved layout/theme/focus, changed Back, keyboard/pad, cleanup, warnings and identical domain traces passed")
	quit()


func _screen_contract() -> void:
	var screen := PauseScreen.instantiate()
	screen.button_for(&"resume").text = "Authored continue"
	root.add_child(screen)
	var requests: Array = []
	screen.action_requested.connect(func(action, payload): requests.append([action, payload]))
	var model := {"heading": "Fixture", "action_states": {&"resume": {"payload": {"id": "frozen"}}}}
	screen.present(model)
	model.action_states[&"resume"].payload.id = "mutated"
	assert(screen.button_for(&"resume").text == "Authored continue")
	screen.button_for(&"resume").pressed.emit()
	assert(requests == [[&"resume", {"id": "frozen"}]])
	screen.hide()
	screen.button_for(&"resume").pressed.emit()
	assert(requests.size() == 1)
	screen.show()
	# Unknown state targets warn once and never create a control.
	model.action_states[&"missing_example"] = {"visible": true}
	for repeat in 3:
		screen.present(model)
	assert(screen.button_for(&"missing_example") == null and screen._warnings.size() == 1)
	screen.free()
	await process_frame


func _flow_contract() -> void:
	var main := Main.instantiate()
	var button := preload("res://presentation/ui/menus/shared/action_button.tscn").instantiate()
	button.action = &"local_example"
	button.text = "Local action"
	main.pause_screen.button_for(&"resume").get_parent().add_child(button)
	main.pause_policy = FlowProbe.new()
	root.add_child(main)
	await process_frame
	_launch_b(main)
	for repeat in 4:
		main._show_menu()
		main._present()
		assert(main.pause_flow.activations == 0, "Rendering invoked an action handler")
		main._on_action(&"cancel")
		_freeze()
	main._show_menu()
	button.pressed.emit()
	assert(main.pause_flow.activations == 1 and main.router.screen == &"pause")
	assert(not main.pause_screen._warnings.has("handler:local_example"))
	for repeat in 3:
		main._on_action(&"unhandled_example")
		main._present()
	assert(main.pause_flow.activations == 1)
	assert(main.pause_screen._warnings.has("handler:unhandled_example"))
	main.free()
	await process_frame


func _check_layout(screen: Control, variant: int) -> void:
	await process_frame
	await process_frame
	var panel_rect: Rect2 = screen.panel.get_global_rect()
	assert(root.get_visible_rect().encloses(panel_rect))
	var visible: Array = screen.all_buttons().filter(func(button): return button.is_visible_in_tree())
	for button in visible:
		assert(panel_rect.encloses(button.get_global_rect()))
	for i in visible.size():
		for j in range(i + 1, visible.size()):
			assert(not visible[i].get_global_rect().intersects(visible[j].get_global_rect()))
	if variant == 1:
		assert(screen.theme.get_font_size("font_size", "Button") == 18)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var capture := root.get_texture().get_image()
		var style: StyleBoxFlat = screen.theme.get_stylebox("panel", "PanelContainer")
		assert(capture.get_pixelv(Vector2i(panel_rect.position + Vector2(12, 18))).is_equal_approx(style.bg_color))
		var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
		if not folder.is_empty():
			assert(capture.save_png(folder.path_join("ui-%d.png" % variant)) == OK)
