extends SceneTree

const Main := preload("res://main.tscn")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()


func _initialize() -> void:
	create_timer(10).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	# Select the ordinary map, regardless of which optional scenarios are installed.
	var buttons: Array = main.launcher.all_buttons()
	var index: int = main.modes.find(null)
	assert(index >= 0 and buttons[index].visible)
	buttons[index].pressed.emit()
	var baseline := []
	var old_context: RefCounted
	for attempt in 2:
		var run: Node = main.run
		var world := run.get_node("World")
		assert(main.started and not run.extension and not run.scenario_script)
		assert(run.context != null and run.context.config.play_mode == "solo")
		assert(run.context.config.snapshot().seed == run.run_seed)
		assert(run.Content.config.snapshot() == run.context.config.snapshot())
		if old_context:
			assert(old_context.closed and old_context.id != run.context.id)
		assert(run.ticks == 0 and run.runners.is_empty() and run.drops.tokens.is_empty())
		assert(run.player.xp == 0 and run.team.bp == 0 and world.markers.is_empty())
		for site in world.structures:
			assert(world.standing(site) and world.hp[site] == Content.durability(site))
		while run.next_serial < 2:
			await physics_frame
		if attempt == 0:
			old_context = run.context
			baseline = run.events.duplicate(true)
			run.team.credit(3)
			run.player.xp = 5
			run.damage_structure(Content.core_site, Content.durability(Content.core_site), "fixture")
			assert(not run.core_alive())
			main._show_menu()
			assert(not main.pause_screen.button_for(&"scenario_action").visible)
			main.pause_screen.button_for(&"open_launcher").pressed.emit()
			assert(main.router.screen == &"launcher" and not main.started)
			main.launcher.button_for(&"launch_map", {"map_id": "map.giant_crosswalk"}).pressed.emit()
		else:
			assert(run.events == baseline)
			var lane := "west"
			var start: Vector2 = Content.entries[lane].start
			world.add_foundation("blocked", Rect2i(-4, 340, 16, 40))
			var count: int = run.next_serial
			assert(run.spawn_entry(lane, Content.default_enemy, start, false).contains("blocked entry"))
			assert(run.next_serial == count)
			assert(run.context.read_model(&"legacy").hp == run.player.hp)
			var command := preload("res://core/session/command.gd").new(run.context.id, run.participant_id, &"legacy", &"move", {"direction": Vector2(2, 0)}, run.defender_entity_id)
			assert(run.context.submit(command).code == &"invalid_direction")
			var stopped_at: int = run.ticks
			run.controls.repair_held = true
			run.context.shutdown()
			assert(not run.is_physics_processing() and not run.is_processing_input() and not run.controls.repair_held)
			assert(not Input.joy_connection_changed.is_connected(run._connection_changed))
			run.start(true)
			run.set_menu_open(false)
			run._physics_process(1.0 / 60)
			assert(run.ticks == stopped_at and run.context.config.play_mode == "solo")
	main.free()
	# Returning from defeat to map selection then selecting B creates a fresh run.
	# Exercise the local multiplayer config path too (no transport is implied).
	for multiplayer in [false, true]:
		main = Main.instantiate()
		root.add_child(main)
		await process_frame
		main.multiplayer_run = multiplayer
		var map_buttons: Array = main.launcher.all_buttons().filter(func(button): return button.payload.get("map_id", "") == "map.giant_crosswalk_b")
		assert(map_buttons.size() == 1 and map_buttons[0].text.contains("Crosswalk B"))
		map_buttons[0].pressed.emit()
		for attempt in 2:
			var run: Node = main.run
			assert(main.started and run.Content.arena.id == "map.giant_crosswalk_b")
			assert(run.context.config.play_mode == ("multiplayer" if multiplayer else "solo"))
			assert(run.context.read_model(&"legacy").map_id == "map.giant_crosswalk_b")
			assert(run.Content.waves.map(func(wave): return wave.count) == [75, 75])
			if attempt == 0:
				old_context = run.context
				main._show_defeat()
				main.pause_screen.button_for(&"open_launcher").pressed.emit()
				assert(old_context.closed and main.selected_map_id == "map.giant_crosswalk_b")
				main.launcher.button_for(&"launch_map", {"map_id": "map.giant_crosswalk_b"}).pressed.emit()
		main._select_preset()
		buttons = main.launcher.all_buttons()
		buttons[main.modes.find(null)].pressed.emit()
		assert(main.run.context.config.map_id == "map.giant_crosswalk")
		assert(main.run.Content.waves.map(func(wave): return wave.count) == [50, 50])
		main.free()
	print("Normal launch, map return/reselection, deterministic spawning and rejected lane passed")
	quit()
