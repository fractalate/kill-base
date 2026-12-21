extends SceneTree

const Main := preload("res://main.tscn")
const Fixture := preload("res://tests/support/run_fixture.gd")
const PauseScreen := preload("res://presentation/ui/menus/pause_screen.tscn")
const Action := preload("res://presentation/ui/menus/action_button.gd")
var _folder: DirAccess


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
		await process_frame


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _edited_screen() -> PackedScene:
	_folder = DirAccess.create_temp("kb72_ui")
	var screen := PauseScreen.instantiate()
	# Move existing buttons into a new horizontal row, retaining Inspector bindings.
	var row := HBoxContainer.new()
	row.name = "Rearranged"
	screen.buttons[0].get_parent().add_child(row)
	row.owner = screen
	for button in screen.buttons.slice(0, 2):
		button.owner = null
		button.reparent(row)
		button.owner = screen
	# Save/reload both theme and scene as an author would, never touching sources.
	var theme: Theme = screen.theme.duplicate(true)
	theme.set_font_size("font_size", "Button", 18)
	var panel := theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	panel.bg_color = Color("263e38")
	var theme_path := _folder.get_current_dir().path_join("edited.tres")
	assert(ResourceSaver.save(theme, theme_path) == OK)
	screen.theme = ResourceLoader.load(theme_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	screen.focus_policy = screen.focus_policy.duplicate(true)
	screen.focus_policy.initial_by_state[&"actions"] = &"request_restart"
	screen.focus_policy.order.assign([&"request_restart", &"resume", &"open_launcher", &"scenario_action", &"confirm", &"cancel"])
	var packed := PackedScene.new()
	assert(packed.pack(screen) == OK)
	screen.free()
	var path := _folder.get_current_dir().path_join("edited.tscn")
	assert(ResourceSaver.save(packed, path) == OK)
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)


func _domain_trace(run: Node) -> Array:
	var results: Array = []
	for direction in [Vector2(2, 0), Vector2.ZERO, Vector2.LEFT]:
		var command := Fixture.Command.new(run.context.id, run.participant_id, &"legacy", &"move",
			{"direction": direction}, run.defender_entity_id)
		var result: RefCounted = run.context.submit(command)
		results.append([result.accepted, result.code, result.tick, result.data])
	assert(results.map(func(result): return result[1]) == [&"invalid_direction", &"accepted", &"accepted"])
	var model: Dictionary = run.context.read_model(&"legacy")
	var events: Array = run.context.events_after()
	for event in events:
		event.erase("run_id")
	return [results, model, events]


func _test() -> void:
	var connection_count := Input.joy_connection_changed.get_connections().size()
	var edited := _edited_screen()
	var traces: Array = []
	for variant in 3:
		var main := Main.instantiate()
		if variant == 1:
			var old: Control = main.pause_screen
			var parent := old.get_parent()
			parent.remove_child(old)
			old.free()
			main.pause_screen = edited.instantiate()
			parent.add_child(main.pause_screen)
		if variant == 2:
			main.pause_policy = main.pause_policy.duplicate(true)
			main.pause_policy.confirm_restart = false
		root.add_child(main)
		await process_frame
		# Fabricated valid-shaped choice is rejected by Catalog; preview survives.
		var preview: Node = main.run
		main.launcher.action_requested.emit(&"launch_map", {"map_id": "map.missing"})
		assert(main.run == preview and main.router.screen == &"launcher" and not main.feedback.is_empty())
		main.launcher.button_for(&"launch_map", {"map_id": "map.giant_crosswalk_b"}).pressed.emit()
		main.run.set_physics_process(false)
		var context: RefCounted = main.run.context
		var frozen: Dictionary = context.config.snapshot()
		main._show_menu()
		assert(context.clock.paused)
		await _check_layout(main.pause_screen, variant)
		assert(main.pause_screen.button_for(&"request_restart" if variant == 1 else &"resume").has_focus())
		var fixture := Fixture.new(Fixture.Config.new(frozen))
		var baseline := fixture.mount(root)
		await physics_frame
		var expected := _domain_trace(baseline)
		fixture.dispose()
		# Verify focus traversal after relocation and policy changes using real UI events.
		await _key(KEY_DOWN)
		assert(main.pause_screen.button_for(&"resume" if variant == 1 else &"request_restart").has_focus())
		for repetition in 8:
			main.pause_screen.button_for(&"request_restart").pressed.emit()
			if variant < 2:
				assert(main.pause_flow.state == &"confirm_restart" and main.run.context == context)
				assert(main.pause_screen.button_for(&"cancel").has_focus())
				var tick: int = context.clock.tick
				# Context remains authoritative even if a UI action is fabricated.
				var blocked := Fixture.Command.new(context.id, main.run.participant_id, &"legacy", &"move",
					{"direction": Vector2.ZERO}, main.run.defender_entity_id)
				assert(context.submit(blocked).code == &"run_paused")
				assert(not context.step() and context.clock.tick == tick)
				if repetition % 2 == 0:
					await _key(KEY_ESCAPE)
				else:
					await _pad(JOY_BUTTON_B)
				assert(main.pause_flow.state == &"actions" and main.router.screen == &"pause")
				assert(main.pause_screen.button_for(&"request_restart").has_focus())
				assert(context.config.snapshot() == frozen)
				main._on_action(&"cancel")
			else:
				assert(context.closed and main.router.screen == &"playing")
				assert(context.command_completed.get_connections().is_empty())
				assert(context.event_emitted.get_connections().is_empty())
				context = main.run.context
				assert(context.config.snapshot() == frozen)
				main.run.set_physics_process(false)
			main._show_menu()
			assert(main.pause_screen.action_requested.get_connections().size() == 1)
			for button in main.pause_screen.all_buttons():
				assert(button.action_requested.get_connections().size() == 1)
		main._on_action(&"cancel")
		main.run.set_physics_process(false)
		traces.append(_domain_trace(main.run))
		assert(traces.back() == expected, "Menu edits changed authoritative commands/results/read models/events")
		# Confirmed restart exercises the default flow too, retaining selected identity.
		main._show_menu()
		main.pause_screen.button_for(&"request_restart").pressed.emit()
		if variant < 2:
			main.pause_screen.button_for(&"confirm").pressed.emit()
		assert(context.closed and context.command_completed.get_connections().is_empty())
		assert(main.run.context.config.snapshot() == frozen and main.selected_map_id == "map.giant_crosswalk_b")
		main.run.set_physics_process(false)
		main._show_menu()
		var old_button: Button = main.launcher.all_buttons()[0]
		main.pause_screen.button_for(&"open_launcher").pressed.emit()
		assert(old_button.action_requested.get_connections().is_empty())
		main.free()
		await process_frame
		assert(context.closed and context.event_emitted.get_connections().is_empty())
		assert(Input.joy_connection_changed.get_connections().size() == connection_count)
	assert(traces[0] == traces[1] and traces[1] == traces[2])
	await _screen_contract()
	print("UI contract: saved layout/theme/focus edits, changed transition, keyboard/pad Cancel, repeated opens/restarts, cleanup and identical domain traces passed")
	quit()


func _screen_contract() -> void:
	# Independent screen seam: copied models, no service/run dependency, hidden input ignored.
	var screen := PauseScreen.instantiate()
	root.add_child(screen)
	var requests: Array = []
	screen.action_requested.connect(func(action, payload): requests.append([action, payload]))
	var model := {"heading": "Fixture", "actions": [{"action": &"resume", "label": "Continue", "payload": {"id": "frozen"}}]}
	screen.present(model)
	model.actions[0].payload.id = "mutated"
	screen.button_for(&"resume").pressed.emit()
	assert(requests == [[&"resume", {"id": "frozen"}]])
	screen.hide()
	screen.button_for(&"resume").pressed.emit()
	assert(requests.size() == 1)
	screen.free()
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
		var sample := Vector2i(panel_rect.position + Vector2(12, 18))
		assert(capture.get_pixelv(sample).is_equal_approx(style.bg_color))
		var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
		if not folder.is_empty():
			assert(capture.save_png(folder.path_join("ui-%d.png" % variant)) == OK)
