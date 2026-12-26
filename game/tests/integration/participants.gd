extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Status := preload("res://gameplay/status/runtime.gd")
const StatusFixture := preload("res://tests/support/status_fixture.gd")
const Participant := preload("res://gameplay/defenders/participant.gd")
const Rules := preload("res://gameplay/combat/rules.gd")
const Main := preload("res://main.tscn")
const Menu := preload("res://tests/support/menu_driver.gd")


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): quit(1))
	_test.call_deferred()


func configuration(picks: Array = ["nao", "rin"]) -> Fixture.Config:
	var lineup: Array = []
	for pick in picks:
		lineup.append({"slot": "seat.%d" % (lineup.size() + 1), "defender_id": "defender." + pick})
	return Fixture.wave_configuration([], {"seed": 54, "play_mode": "multiplayer", "difficulty_count": picks.size(),
		"starting_lineup": lineup, "modifiers": {"allow_duplicate_defenders": true, "enemy_fire_spread_to_defenders": false}})


func mod(stat: String, value: float) -> Dictionary:
	return {"stat": stat, "op": "flat", "value": value}


func _test() -> void:
	await _independence(["nao", "nao"])
	await _independence(["nao", "rin"])
	await _controls()
	await _contact_and_targeting()
	await _work()
	await _retention()
	await _crowds()
	await _pack_authoring()
	await _solo_and_palette()
	await _mixed_view()
	await _reentrant_teardown()
	print("Participants: shipped Rin, same-world duplicate/mixed independence, commands/devices, contact pairs, targeting, pickups, work, retained Luck/XP/health, concurrent worlds, pause and teardown passed")
	quit()


func _independence(picks: Array) -> void:
	var fixture := Fixture.new(configuration(picks))
	var run := fixture.mount(root, true)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	assert(a.id.run_id == b.id.run_id and not a.id.same(b.id) and not a.entity_id.same(b.entity_id))
	assert(a.actor.get_world_2d() == b.actor.get_world_2d())
	assert(not a.actor.ground.footprint().intersects(b.actor.ground.footprint()))
	assert(a.stats != b.stats and a.health != b.health and a.stat_sources != b.stat_sources and a.weapon != b.weapon)
	assert(a.weapon.id == "weapon.naginata" and b.weapon.id == a.weapon.id)
	a.weapon.steps[0].weapon.damage = 17
	assert(a.weapon.damage == 30 and b.weapon.damage == 30 and run.Content.definition(a.weapon.id).damage == 30)
	a.health.damage(11)
	assert(a.health.current == 89 and b.health.current == b.health.maximum)
	assert(a.stats.create_source("controlled contribution", {}, [mod("reach", 10), mod("luck", 10)]) != null)
	assert(b.stats.value("reach") == 33 and run.loadouts.snapshot(b.id).tracks.gear.used == 0)
	assert(a.stat_sources.set_level(2) and b.stat_sources.snapshot().level == 1)
	assert(a.stat_sources.set_level(1))
	a.actor.place(Vector2(200, 360))
	b.actor.place(Vector2(900, 360))
	await physics_frame
	for tick in range(1, 7):
		fixture.control_at(tick, 0, Vector2.RIGHT, Vector2.LEFT)
		fixture.control_at(tick, 1, Vector2.DOWN, Vector2.UP)
		fixture.step()
		await physics_frame
	assert(absf(a.actor.position.x - 219.2) < .02)
	assert(absf(b.actor.position.y - (360 + b.stats.value("move_speed") / 10)) < .02)
	assert(a.aim == Vector2.LEFT and b.aim == Vector2.UP)
	assert(a.swing_ready == 43 and b.swing_ready == (43 if picks[1] == "nao" else 35))
	run.drops.tokens.append({"kind": "xp", "amount": 7, "point": b.actor.position, "serial": -1})
	run.drops.tokens.append({"kind": "bp", "amount": 3, "point": b.actor.position, "serial": -2})
	fixture.step(80)
	assert(a.xp == 0 and b.xp == 7 and run.team.bp == 3)
	for participant in [a, b]:
		var swings := fixture.events().filter(func(event): return event.kind == "weapon_swung" and event.data.participant_id == participant.id.serial)
		assert(swings.size() >= 3)
		for index in range(1, swings.size()):
			assert(swings[index].tick - swings[index - 1].tick == participant.stats.attack_interval_ticks(participant.weapon.interval))
	# Each actor's actual weapon damages an enemy in its own aim, with one shared combat path.
	a.actor.place(Vector2(200, 360))
	b.actor.place(Vector2(900, 360))
	a.actor.point_toward(Vector2.LEFT)
	b.actor.point_toward(Vector2.RIGHT)
	a.swing_ready = run.ticks
	b.swing_ready = run.ticks
	assert(fixture.actor_at(Vector2(156, 360)).is_empty())
	assert(fixture.actor_at(Vector2(944, 360)).is_empty())
	await physics_frame
	run._attacks()
	assert(run.runners.all(func(enemy): return enemy.hp == 0))
	var damage_events := fixture.events().filter(func(event): return event.kind == "enemy_damaged" and event.data.has("participant_id"))
	assert(damage_events.any(func(event): return event.data.participant_id == a.id.serial))
	assert(damage_events.any(func(event): return event.data.participant_id == b.id.serial))
	run._resolve_rewards()
	var model := fixture.context.read_model(&"legacy")
	var saved := model.duplicate(true)
	model.participants[0].stats.values.luck = 999
	model.participants[1].loadout.equipment.fake = {}
	assert(fixture.context.read_model(&"legacy") == saved)
	assert(saved.participants.size() == 2 and saved.participants[0].round_number == 1 and saved.participants[1].round_number == 2)
	fixture.dispose()
	fixture.dispose()
	assert(a.stats.closed and b.stats.closed)


func _key() -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_D
	event.pressed = true
	return event


func _stick(device: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


func _controls() -> void:
	var fixture := Fixture.new(configuration(["nao", "nao", "rin"]))
	var run := fixture.mount(root, true)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	var c: Participant = run.participants[2]
	a.actor.place(Vector2(180, 360))
	b.actor.place(Vector2(880, 320))
	c.actor.place(Vector2(960, 400))
	assert(run.bind_local_input(b.id, false, 3))
	assert(run.bind_local_input(c.id, false, 4))
	assert(not run.bind_local_input(c.id, true, 3))
	await physics_frame
	run._input(_key())
	run._input(_stick(3, JOY_AXIS_LEFT_Y, -1))
	run._input(_stick(3, JOY_AXIS_RIGHT_X, -1))
	run._input(_stick(4, JOY_AXIS_LEFT_Y, 1))
	fixture.step()
	assert(a.actor.velocity.x > 0 and b.actor.velocity.y < 0 and c.actor.velocity.y > 0)
	assert(a.aim == Vector2.RIGHT and b.aim == Vector2.LEFT)
	run.set_menu_open(true) # Primary local menu cannot capture other seats or pause multiplayer.
	fixture.step()
	assert(a.actor.velocity == Vector2.ZERO and b.actor.velocity.y < 0 and not fixture.context.clock.paused)
	Input.joy_connection_changed.emit(3, false)
	fixture.step()
	assert(b.actor.velocity == Vector2.ZERO and c.actor.velocity.y > 0 and b.connected)
	run._input(_stick(4, JOY_AXIS_LEFT_X, 1))
	assert(run.local_inputs[b.slot].disconnected and run.local_inputs[b.slot].movement() == Vector2.ZERO)
	run._input(_stick(3, JOY_AXIS_LEFT_Y, -1))
	fixture.step()
	assert(b.actor.velocity.y < 0 and not run.local_inputs[b.slot].disconnected)
	run.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	run.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	fixture.step()
	assert(run.actors().all(func(actor): return actor.velocity == Vector2.ZERO))
	# A controlled remote adapter uses the same ID/value command; no transport/authentication is claimed.
	run.unbind_local_input(b.id)
	fixture.step() # The released local seat has already used the previous tick's control budget.
	var forged := Fixture.Command.new(fixture.context.id, a.id, &"legacy", &"control", {
		"direction": Vector2.LEFT, "aim": Vector2.DOWN, "repair": true, "sample_tick": run.ticks}, b.entity_id)
	var before := b.snapshot()
	assert(fixture.context.submit(forged).code == &"entity_not_owned" and b.snapshot() == before)
	var tick: int = run.ticks
	var command := Fixture.Command.new(fixture.context.id, b.id, &"legacy", &"control", {
		"direction": Vector2.LEFT, "aim": Vector2.DOWN, "repair": true, "sample_tick": tick}, b.entity_id)
	assert(fixture.context.submit(command).accepted)
	assert(b.aim == Vector2.DOWN and b.repair_held and a.aim == Vector2.RIGHT)
	assert(fixture.context.submit(command).code == &"stale_input")
	fixture.step(16)
	assert(not b.repair_held and b.direction == Vector2.ZERO and b.actor.velocity == Vector2.ZERO)
	var stale := Fixture.Command.new(fixture.context.id, b.id, &"legacy", &"control", {
		"direction": Vector2.LEFT, "aim": Vector2.DOWN, "repair": false, "sample_tick": tick}, b.entity_id)
	assert(fixture.context.submit(stale).code == &"stale_input")
	var future := Fixture.Command.new(fixture.context.id, b.id, &"legacy", &"control", {
		"direction": Vector2.ZERO, "aim": Vector2.DOWN, "repair": false, "sample_tick": run.ticks + 1}, b.entity_id)
	assert(fixture.context.submit(future).code == &"stale_input")
	fixture.dispose()


func _contact_and_targeting() -> void:
	var fixture := Fixture.new(configuration(["nao", "nao"]))
	var run := fixture.mount(root)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	a.actor.place(Vector2(800, 350))
	b.actor.place(Vector2(800, 380))
	assert(fixture.actor_at(Vector2(800, 365)).is_empty())
	await physics_frame
	var enemy = run.runners[0]
	run._contact(enemy)
	assert(a.health.current == 90 and b.health.current == 90 and enemy.contact_ready.size() == 2)
	run._contact(enemy)
	assert(a.health.current == 90 and b.health.current == 90)
	assert(fixture.actor_at(Vector2(800, 365)).is_empty())
	run._contact(run.runners[1])
	assert(a.health.current == 80 and b.health.current == 80)
	a.actor.place(Vector2(500, 500))
	run.ticks = enemy.definition.contact_interval
	run._contact(enemy)
	assert(a.health.current == 80 and b.health.current == 70)
	# Give both runners Defender priority, then exercise the controller's nearest living query.
	a.actor.place(Vector2(200, 360))
	b.actor.place(Vector2(900, 360))
	for actor in run.runners:
		actor.position = Vector2(850, 360)
		actor.definition = actor.definition.duplicate(true)
		actor.definition.priorities = ["defender"]
		actor.definition.after_core = ["defender"]
		actor.melee_ready = 10000
		a.swing_ready = 10000
		b.swing_ready = 10000
	await physics_frame
	fixture.step()
	assert(enemy.pursuing and enemy.facing == 1)
	b.health.reset_for_setup(0)
	fixture.step()
	assert(enemy.pursuing and enemy.facing == -1 and not run.defeated)
	fixture.dispose()


func _work() -> void:
	var fixture := Fixture.new(configuration())
	var run := fixture.mount(root)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	var world := run.get_node("World")
	var wall: Rect2 = run.Content.walls[1]
	a.actor.place(Vector2(610, 428))
	b.actor.place(Vector2(650, 428))
	world.set_health(wall, 30)
	run.team.credit(10)
	await physics_frame
	for tick in range(1, Rules.REPAIR.interval + 2):
		fixture.control_at(tick, 0, Vector2.ZERO, Vector2.UP, true)
		fixture.control_at(tick, 1, Vector2.ZERO, Vector2.DOWN, true)
		fixture.step()
	assert(world.hp[wall] == 42 and run.team.bp == 8)
	assert(a.repair_ticks == b.repair_ticks and a.aim == Vector2.UP and b.aim == Vector2.DOWN)
	var progress: int = b.repair_ticks
	fixture.control_at(run.ticks + 1, 0, Vector2.RIGHT, Vector2.UP, true)
	fixture.control_at(run.ticks + 1, 1, Vector2.ZERO, Vector2.DOWN, true)
	fixture.step()
	assert(a.repair_ticks == 0 and b.repair_ticks == progress + 1)
	# Final rebuild plans against every Defender footprint, including a non-operator in the breach.
	world.set_health(wall, 0)
	world.set_health(wall, run.Content.durability(wall) - Rules.REPAIR.hp)
	a.actor.place(Vector2(610, 428))
	b.actor.place(wall.get_center())
	a.repair_target = wall
	a.repair_origin = a.actor.position
	a.repair_ticks = Rules.REPAIR.interval - 1
	a.direction = Vector2.ZERO
	a.repair_held = true
	b.repair_held = false
	run._maintain()
	assert(world.standing(wall) and not b.actor.ground.footprint().intersects(wall))
	assert(not a.actor.ground.footprint().intersects(b.actor.ground.footprint()))
	run.damage_structure(run.Content.core_site, run.Content.durability(run.Content.core_site), "fixture")
	assert(a.repair_ticks == 0 and b.repair_ticks == 0)
	fixture.dispose()


func _retention() -> void:
	var fixture := Fixture.new(configuration(["nao", "rin", "nao"]))
	var run := fixture.mount(root, true)
	var second := Fixture.new(configuration())
	second.mount(root, true)
	assert(fixture.viewport.world_2d != second.viewport.world_2d)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	var c: Participant = run.participants[2]
	var charm := b.stats.create_source("controlled Luck contribution", {}, [mod("luck", 50)])
	assert(charm != null)
	var status: Status = run.statuses
	var temporary = StatusFixture.apply(status, b.status_target, "temporary Luck", [mod("luck", 20)], 5)
	b.xp = 19.25
	b.health.damage(8)
	var retained_stats := b.stats
	var retained_health := b.health
	var entity := b.entity_id
	var position: Vector2 = b.actor.position
	assert(run.remove_participant_actor(b.id, true))
	assert(b.actor == null and b.stats == retained_stats and b.health == retained_health and not b.stats.closed)
	assert(b.stats.snapshot().permanent_luck == 50 and b.stats.value("luck") == 70)
	assert(not charm.remove())
	assert(b.stats.create_source("late", {}, [mod("luck", 100)]) == null)
	assert(fixture.context.config.starting_lineup.size() == 3 and c.round_number == 3 and a.round_number == 1)
	var old := Fixture.Command.new(fixture.context.id, b.id, &"legacy", &"move", {"direction": Vector2.RIGHT}, entity)
	assert(fixture.context.submit(old).code == &"unknown_entity")
	var spectator_attempt := Fixture.Command.new(fixture.context.id, b.id, &"legacy", &"move", {"direction": Vector2.RIGHT})
	assert(fixture.context.submit(spectator_attempt).code == &"participant_inactive")
	fixture.step(4)
	assert(b.stats.value("luck") == 70)
	fixture.step()
	assert(b.stats.value("luck") == 50 and not temporary.remove())
	assert(b.xp == 19.25 and b.health.current == 72 and b.last_position == position)
	assert(second.context.clock.tick == 0 and second.run.participants[1].stats.value("luck") == 0)
	# External physical removal also retires IDs without shutting retained stats down.
	var c_entity := c.entity_id
	c.actor.free()
	assert(c.actor == null and not c.stats.closed and c.connected and c.round_number == 3)
	assert(c.stat_sources.set_level(2))
	c.xp += 4.5
	assert(c.xp == 4.5 and c.stats.value("max_hp") == 105)
	assert(fixture.context.submit(Fixture.Command.new(fixture.context.id, c.id, &"legacy", &"move", {"direction": Vector2.ZERO}, c_entity)).code == &"unknown_entity")
	var model := fixture.context.read_model(&"legacy")
	assert(model.starting_count == 3 and model.play_mode == "multiplayer" and model.participants[1].entity_id == 0)
	assert(model.participants[1].round_number == 2 and not model.participants[1].connected and not model.participants[1].has_actor)
	fixture.dispose()
	fixture.dispose()
	assert(retained_stats.closed and not retained_health.damage(10).applied)
	assert(not second.context.closed)
	second.dispose()
	# Solo pause must also freeze status-owned expiry after the physical actor has disappeared.
	var solo := Fixture.new(Fixture.wave_configuration([]))
	var solo_run := solo.mount(root)
	var entrant: Participant = solo_run.participants[0]
	var timed: Status = solo_run.statuses
	StatusFixture.apply(timed, entrant.status_target, "paused Luck", [mod("luck", 20)], 2)
	solo_run.remove_participant_actor(entrant.id)
	solo_run.set_menu_open(true)
	solo.step(4)
	assert(solo.context.clock.tick == 0 and entrant.stats.value("luck") == 20)
	solo_run.set_menu_open(false)
	solo.context.step()
	solo.context.step()
	assert(entrant.stats.value("luck") == 0)
	solo.dispose()


func _crowds() -> void:
	var travel: Array[float] = []
	for crowded in [false, true]:
		var fixture := Fixture.new(configuration(["nao", "nao"]))
		var run := fixture.mount(root)
		var a: Participant = run.participants[0]
		var b: Participant = run.participants[1]
		a.actor.place(Vector2(840, 350))
		b.actor.place(Vector2(840, 410))
		for participant in [a, b]:
			assert(participant.stats.create_source("endurance").replace_modifiers([mod("max_hp", 10000)]))
			participant.health.reset_for_setup()
			participant.swing_ready = 10000
		for turret in run.Content.turrets:
			run.get_node("World").set_health(turret, 0)
		if crowded:
			var variant: Dictionary = run.Content.default_enemy.duplicate(true)
			variant.stats.move_speed = 0
			for x in 6:
				for y in 6:
					assert(fixture.actor_at(Vector2(860 + 16 * x, 330 + 16 * y), variant).is_empty())
		await physics_frame
		for tick in range(1, 31):
			fixture.control_at(tick, 0, Vector2.RIGHT, Vector2.LEFT)
			fixture.control_at(tick, 1, Vector2.RIGHT, Vector2.UP)
			fixture.step()
			await physics_frame
		travel.append(a.actor.position.x - 840)
		assert(absf(b.actor.position.x - a.actor.position.x) < .01, str([crowded, a.actor.position, b.actor.position, a.health.current, b.health.current]))
		if crowded:
			assert(a.health.current < a.health.maximum and b.health.current < b.health.maximum)
		fixture.dispose()
	assert(absf(travel[0] - 96) < .02 and absf(travel[0] - travel[1]) < .02, str(travel))


func _pack_authoring() -> void:
	# Save/reload a Rin profile edited only in its pack Resource, then drive real consumers.
	var authored := load("res://packs/rosters/idols/defenders/rin/defender.tres").duplicate(true)
	authored.id = "defender.edited_rin"
	authored.frames = {}
	authored.data.stats.merge({"move_speed": 275.0, "attack_speed": 1.5, "recovery": 1.5, "reach": 41.0}, true)
	var folder := DirAccess.create_temp("kb54_pack")
	var path := folder.get_current_dir().path_join("rin.tres")
	assert(ResourceSaver.save(authored, path) == OK)
	var edited := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var roster := load("res://packs/rosters/idols/roster.tres").duplicate(true)
	roster.id = "roster.edited_rin"
	roster.data.defenders = ["defender.nao", edited.id]
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.edited_rin"
	setting.data.preferred_roster = roster.id
	setting.data.scenario.rosters = [roster.id]
	setting.data.scenario.defenders = roster.data.defenders
	var catalog := Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"],
		{"fixture/rin.tres": edited, "fixture/roster.tres": roster, "fixture/setting.tres": setting})
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var config := Fixture.resolve({"setting_id": setting.id, "eligible_content": setting.data.scenario,
		"starting_lineup": [{"slot": "edited", "defender_id": edited.id}]}, catalog)
	var fixture := Fixture.new(config)
	var run := fixture.mount(root)
	run.schedule.shutdown()
	var participant: Participant = run.participants[0]
	var start: Vector2 = participant.actor.position
	await physics_frame
	for tick in range(1, 7):
		fixture.control_at(tick, 0, Vector2.RIGHT, Vector2.UP)
		fixture.step()
		await physics_frame
	assert(absf(participant.actor.position.x - start.x - 27.5) < .02)
	assert(participant.swing_ready == 29) # ceil(42 / 1.5), with the first swing at tick 1.
	participant.health.damage(5)
	run.drops.tokens.append({"kind": "xp", "serial": -1, "amount": 4, "point": participant.actor.position + Vector2(40, 0)})
	fixture.step(40)
	assert(participant.health.current == 76 and participant.xp == 4)
	assert(Fixture.Content.catalog().record("defender.rin").data.stats.recovery == 0)
	fixture.dispose()


func _solo_and_palette() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	Menu.choose(main, "map.giant_crosswalk_b")
	assert(main.defender_screen._choices.size() == 2 and main.run == null)
	main.defender_screen.button_for(&"pick_defender", {"defender_id": "defender.rin"}).pressed.emit()
	assert(main.run == null)
	main.defender_screen.button_for(&"start").pressed.emit()
	var run: Node = main.run
	run.set_physics_process(false)
	var rin: Participant = run.participants[0]
	assert(rin.definition_id == "defender.rin" and rin.weapon.id == "weapon.naginata")
	assert(rin.stats.value("move_speed") == 240 and rin.stats.value("attack_speed") == 1.25)
	assert(rin.stats.value("recovery") == 0 and rin.stats.value("reach") == 33)
	var catalog = run.get_node("World").catalog
	assert(catalog.status["defenders/rin"] == "Painted")
	var art: Image = catalog.images["defenders/rin"]
	assert(art.get_size() == Vector2i(24, 40) and art.get_pixel(0, 0).a == 0)
	var blue := 0
	for y in art.get_height():
		for x in art.get_width():
			var color := art.get_pixel(x, y)
			if color.a > .5 and color.b > .6 and color.b > color.r * 1.5:
				blue += 1
	assert(blue > 30)
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var screen := root.get_texture().get_image()
		var painted := 0
		var rect: Rect2 = catalog.frame_rect("defenders/rin", rin.actor.ground.anchor().round())
		for y in range(int(rect.position.y), int(rect.end.y)):
			for x in range(int(rect.position.x), int(rect.end.x)):
				var color := screen.get_pixel(x, y)
				if color.b > .6 and color.b > color.r * 1.5:
					painted += 1
		assert(painted > 20)
		var capture := OS.get_environment("KB_UI_CAPTURE_DIR")
		if not capture.is_empty():
			DirAccess.make_dir_recursive_absolute(capture)
			assert(screen.save_png(capture.path_join("rin-solo.png")) == OK)
	main._show_menu()
	main.pause_screen.button_for(&"open_launcher").pressed.emit()
	assert(main.run == null and main.draft.defender_id == "defender.rin" and main.draft.map_id == "map.giant_crosswalk_b")
	main.free()
	await process_frame


func _mixed_view() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var main := Main.instantiate()
	root.add_child(main)
	main.launcher.button_for(&"open_debug").pressed.emit()
	var index := -1
	for mode_index in main.modes.size():
		if main.modes[mode_index].TITLE == "Participants / Nao + Rin":
			index = mode_index
	assert(index >= 0)
	main.debug_screen.button_for(&"launch_scenario", {"index": index}).pressed.emit()
	var run: Node = main.run
	run.set_physics_process(false)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	a.actor.place(Vector2(900, 360))
	b.actor.place(Vector2(1000, 360))
	a.actor.point_toward(Vector2.LEFT)
	b.actor.point_toward(Vector2.RIGHT)
	run.ticks = 1
	run._attacks()
	run._update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var screen := root.get_texture().get_image()
	for participant in [a, b]:
		var rect: Rect2 = run.get_node("World").catalog.frame_rect(participant.definition.sprite, participant.actor.ground.anchor().round())
		var pixels := 0
		for y in range(int(rect.position.y), int(rect.end.y)):
			for x in range(int(rect.position.x), int(rect.end.x)):
				var color := screen.get_pixel(x, y)
				if (participant == a and color.r > .6 and color.r > color.b * 1.5) or (participant == b and color.b > .6 and color.b > color.r * 1.5):
					pixels += 1
		assert(pixels > 20)
	var capture := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not capture.is_empty():
		DirAccess.make_dir_recursive_absolute(capture)
		assert(screen.save_png(capture.path_join("nao-rin-same-world.png")) == OK)
	assert(run.remove_participant_actor(a.id, true))
	run._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	assert(run.context.read_model(&"legacy").participants[0].has_actor == false and b.actor != null)
	main.free()
	await process_frame


func _reentrant_teardown() -> void:
	var connections := Input.joy_connection_changed.get_connections().size()
	for iteration in 3:
		var fixture := Fixture.new(configuration())
		var run := fixture.mount(root, true)
		var a: Participant = run.participants[0]
		var b: Participant = run.participants[1]
		fixture.context.event_emitted.connect(func(event):
			if event.kind == &"weapon_swung":
				fixture.context.shutdown())
		fixture.step()
		assert(fixture.context.closed and a.stats.closed and b.stats.closed)
		assert(fixture.context.event_emitted.get_connections().is_empty())
		fixture.dispose()
		fixture.dispose()
	await process_frame
	assert(Input.joy_connection_changed.get_connections().size() == connections)
