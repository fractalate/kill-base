extends SceneTree

const Main := preload("res://main.tscn")
const Setup := preload("res://tests/support/building_fixture.gd")
const Rules := preload("res://gameplay/combat/rules.gd")

class Scenario extends RefCounted:
	const TITLE := "Building UI controlled fixture"
	const ACTION := "Place repairers"

	static func configuration() -> RefCounted:
		return preload("res://tests/support/building_fixture.gd").configuration()

	static func configure(run: Node) -> void:
		run.schedule.waves = run.Content.waves

	static func available(_run: Node) -> bool:
		return true

	static func perform(run: Node) -> void:
		for index in 2:
			var site: Rect2 = run.Content.turrets[index]
			run.participants[index].actor.place(site.get_center() + Vector2(0, 38))
		run.team.bp = 100

var main: Node


func _initialize() -> void:
	create_timer(50).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if is_instance_valid(main.run):
		main.run.set_physics_process(false)
	await process_frame


func _key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	await _send(event)


func _button(code: JoyButton, pressed := true) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = code
	event.pressed = pressed
	await _send(event)


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	await _send(event)


func _step(count := 1) -> void:
	for tick in count:
		main.run.enqueue_local_inputs()
		main.run.context.step()
		main.run._update_hud()
	await process_frame


func _activate(button: Button) -> void:
	button.grab_focus()
	await _key(KEY_ENTER)
	await _key(KEY_ENTER, false)


func _test() -> void:
	main = Main.instantiate()
	root.add_child(main)
	main.modes.append(Scenario)
	await _activate(main.launcher.button_for(&"open_debug"))
	await _activate(main.debug_screen.button_for(&"launch_scenario", {"index": main.modes.size() - 1}))
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE, false)
	await _activate(main.debug_pause_screen.button_for(&"scenario_action"))
	var run: Node = main.run
	var world: Node = run.get_node("World")
	await _step()
	await _key(KEY_F)
	await _step(2)
	var display: Node = run.get_node("World/UpgradeDisplay")
	assert(display.get_child_count() == 1)
	var indicator: Control = display.get_child(0)
	assert(indicator.caption.text == "P1 • UPGRADING 50%")
	assert(indicator.progress.value == 2 and indicator.progress.max_value == 4)
	assert(world.buildings.snapshot("west_turret").level == 1 and run.team.bp == 100)
	await _capture("building-upgrade-half-charge")
	await _key(KEY_F, false)
	await _step()
	assert(display.get_child_count() == 0 and run.team.bp == 100)
	await _key(KEY_F)
	await _step()
	assert(display.get_child(0).progress.value == 1)
	run.player.displace(Vector2(-2, 0))
	await _step()
	assert(display.get_child_count() == 0 and run.team.bp == 100)
	await _step(4)
	assert(display.get_child_count() == 0)
	assert(main.router.screen == &"building" and main._menu_participant == run.participants[0])
	assert(not run.context.clock.paused and run.team.bp == 25)
	var focused: Control = root.gui_get_focus_owner()
	await _button(JOY_BUTTON_DPAD_DOWN)
	await _button(JOY_BUTTON_DPAD_DOWN, false)
	await _button(JOY_BUTTON_A)
	await _button(JOY_BUTTON_A, false)
	assert(root.gui_get_focus_owner() == focused and world.buildings.snapshot("west_turret").path == "base")
	var before: Vector2 = run.participants[1].actor.position
	await _stick(JOY_AXIS_LEFT_X, 1.0)
	await _step(2)
	assert(run.participants[1].actor.position.x > before.x and main.router.screen == &"building")
	await _stick(JOY_AXIS_LEFT_X, 0.0)
	await _capture("building-paid-choice")
	await _key(KEY_F, false)
	# Knockback closes the owner's popup without discarding the paid level.
	run.player.displace(Vector2(-4, 0))
	await process_frame
	assert(main.router.screen == &"playing" and world.buildings.snapshot("west_turret").level == 2)
	assert(not world.buildings.snapshot("west_turret").pending.is_empty())
	var site: Rect2 = world.buildings.snapshot("west_turret").site
	run.damage_structure(site, world.buildings.maximum_at(site), "UI fixture")
	world.set_health(site, world.buildings.maximum_at(site) - 6)
	run.remove_participant_actor(run.participants[0].id, true)
	run.participants[1].actor.place(site.get_center() + Vector2(-38, 0))
	await _step()
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	await _step(Rules.REPAIR.interval)
	await _button(JOY_BUTTON_RIGHT_SHOULDER, false)
	assert(world.standing(site) and not world.buildings.snapshot("west_turret").pending.is_empty())
	var paid_bp: int = run.team.bp
	await _button(JOY_BUTTON_LEFT_SHOULDER)
	await _step()
	assert(main.router.screen == &"building" and main._menu_participant == run.participants[1])
	await _key(KEY_ENTER)
	await _key(KEY_ENTER, false)
	assert(main.router.screen == &"building" and world.buildings.snapshot("west_turret").path == "base")
	await _button(JOY_BUTTON_DPAD_DOWN)
	await _button(JOY_BUTTON_DPAD_DOWN, false)
	await _button(JOY_BUTTON_A)
	await _button(JOY_BUTTON_A, false)
	await _step()
	assert(main.router.screen == &"playing" and world.buildings.snapshot("west_turret").path == "rapid")
	assert(run.team.bp == paid_bp and world.buildings.snapshot("west_turret").pending.is_empty())
	await _button(JOY_BUTTON_LEFT_SHOULDER, false)
	# A pending menu can also be dismissed by its authored semantic Back action.
	await _button(JOY_BUTTON_START)
	await _button(JOY_BUTTON_START, false)
	assert(main.router.screen == &"debug_pause")
	var context: RefCounted = run.context
	main.debug_pause_screen.button_for(&"open_debug").pressed.emit()
	assert(context.closed and main.run == null)
	await _debug_trials()
	main.free()
	await process_frame
	print("Building UI: visible per-building charge bars for both seats, release/knockback reset, real DEBUG entry, F/LB holds, paid popup, live combat clock, independent foreign-seat movement, owner-only GUI, knockback dismissal, pending destruction/rebuild/operator departure and pad takeover without repayment passed (simulated input)")
	quit()


func _debug_trials() -> void:
	if not ResourceLoader.exists("res://debug/buildings/scenario.gd"):
		print("Building UI: optional authored building demonstration absent; that subtest skipped")
		return
	var index := -1
	for candidate in main.modes.size():
		if main.modes[candidate].TITLE == "Buildings / shared BP, repairs and specializations":
			index = candidate
	assert(index >= 0)
	await _activate(main.debug_screen.button_for(&"launch_scenario", {"index": index}))
	for trial in 4:
		await _key(KEY_ESCAPE)
		await _key(KEY_ESCAPE, false)
		await _activate(main.debug_pause_screen.button_for(&"scenario_action"))
		await _step()
		if trial == 0:
			await _key(KEY_F)
			await _button(JOY_BUTTON_LEFT_SHOULDER)
			await _step(90)
			var display: Node = main.run.get_node("World/UpgradeDisplay")
			assert(display.get_child_count() == 2)
			assert(display.get_child(0).caption.text == "P1 • UPGRADING 50%")
			assert(display.get_child(1).caption.text == "P2 • UPGRADING 50%")
			await _capture("building-two-upgrade-charges")
			await _key(KEY_F, false)
			await _button(JOY_BUTTON_LEFT_SHOULDER, false)
			await _step()
			assert(display.get_child_count() == 0)
	assert(not main.run.core_alive() and main.run.runners.size() == 2)
	assert(main.run.get_node("World").buildings.snapshot("west_turret").lifecycle == "reconstructing")
	await _capture("building-debug-core-loss")
	main._release_run()


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	for indicator in main.run.get_node("World/UpgradeDisplay").get_children():
		var bar: ProgressBar = indicator.progress
		var rect: Rect2 = bar.get_global_rect()
		assert(root.get_visible_rect().encloses(indicator.get_global_rect()))
		var fill: Color = bar.get_theme_stylebox("fill").bg_color
		var background: Color = bar.get_theme_stylebox("background").bg_color
		var screen := root.get_texture().get_image()
		assert(screen.get_pixelv(Vector2i(rect.position + Vector2(rect.size.x * 0.25, rect.size.y / 2))).to_html() == fill.to_html())
		assert(screen.get_pixelv(Vector2i(rect.position + Vector2(rect.size.x * 0.75, rect.size.y / 2))).to_html() == background.to_html())
	if main.router.screen == &"building":
		var panel: Control = main.building_screen.panel
		assert(panel.get_global_rect().size.x > 500 and panel.get_global_rect().size.y > 150)
		var controls: Array = main.building_screen.all_buttons()
		for i in controls.size():
			assert(panel.get_global_rect().encloses(controls[i].get_global_rect()))
			for j in range(i + 1, controls.size()):
				assert(not controls[i].get_global_rect().intersects(controls[j].get_global_rect()))
		var background: Color = main.building_screen.theme.get_stylebox("panel", "PanelContainer").bg_color
		assert(root.get_texture().get_image().get_pixelv(Vector2i(panel.global_position + Vector2(8, 8))).is_equal_approx(background))
	var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		assert(root.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK)
