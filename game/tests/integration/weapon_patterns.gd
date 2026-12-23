extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Setup := preload("res://tests/support/battle_fixture.gd")
const Loadouts := preload("res://tests/support/loadout_fixture.gd")
const Weapons := preload("res://gameplay/equipment/weapon_runtime.gd")
const Casualties := preload("res://gameplay/combat/casualties.gd")
const Gear := preload("res://gameplay/equipment/gear_runtime.gd")


func _initialize() -> void:
	create_timer(70).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	await _projectile()
	await _burst_registry()
	await _sweep()
	await _independent()
	await _cover()
	await _pause_isolation()
	print("Weapons: independent timers/snapshots, progressive once-per-swing hits, ordered piercing/ground cover, area delay, fan/backward upgrades and lifecycle cleanup passed")
	quit()


func _mount() -> Fixture:
	var fixture := Fixture.new(Setup.configuration())
	fixture.mount(root)
	Setup.quiet(fixture)
	assert(Loadouts.apply(fixture, &"remove", "weapon.naginata").accepted)
	return fixture


func _projectile() -> void:
	var fixture := _mount()
	var run := fixture.run
	assert(Loadouts.apply(fixture, &"acquire", "weapon.fixture_projectile").accepted)
	var enemies: Array = []
	for point in [Vector2(235, 360), Vector2(265, 360), Vector2(295, 360), Vector2(325, 360), Vector2(265, 390)]:
		enemies.append(Setup.enemy(fixture, point))
	run._attacks()
	var detached: Dictionary = run.weapons.read_model()
	detached.attacks[0].projectiles[0].position = Vector2.ZERO
	assert(run.weapons.read_model().attacks[0].projectiles[0].position == Vector2(210, 360))
	run._attacks()
	assert(run.weapons.read_model().attacks[0].projectiles[0].position == Vector2(210, 360), "Repeated call in one tick cannot advance flight")
	assert(Loadouts.apply(fixture, &"remove", "weapon.fixture_projectile").accepted)
	for tick in range(1, 16):
		run.ticks = tick
		run._attacks()
	assert(enemies.map(func(enemy): return enemy.hp) == [90, 90, 90, 100, 100])
	assert(run.weapons.read_model().attacks.is_empty() and run.combat.read_model().attacks == 0)
	var completions := fixture.events().filter(func(event): return event.kind == "attack_completed")
	assert(completions.size() == 1 and completions[0].data.targets.size() == 3)
	fixture.dispose()
	await physics_frame


func _sweep() -> void:
	var fixture := _mount()
	var run := fixture.run
	assert(Loadouts.apply(fixture, &"acquire", "weapon.fixture_sweep").accepted)
	var enemies: Array = []
	for angle in [-70, -10, 70]:
		enemies.append(Setup.enemy(fixture, Vector2(200, 360) + Vector2.RIGHT.rotated(deg_to_rad(angle)) * 60))
	run._attacks()
	assert(enemies.map(func(enemy): return enemy.hp) == [90, 100, 100])
	for tick in range(1, 4):
		run.ticks = tick
		run._attacks()
		run._attacks()
	assert(enemies.map(func(enemy): return enemy.hp) == [90, 90, 90])
	run.ticks = 24
	run._attacks()
	assert(enemies[0].hp == 80 and enemies[1].hp == 90)
	fixture.dispose()
	await physics_frame


func _burst_registry() -> void:
	var weapon := load("res://tests/fixtures/equipment/projectile.tres").duplicate(true)
	weapon.id = "weapon.fixture_double"
	weapon.maximum_level = 1
	weapon.steps.resize(1)
	weapon.steps[0].weapon.pattern.angles = [0.0, 0.0]
	var fixture := Fixture.new(Setup.configuration(["rin"], {"fixture/double.tres": weapon}))
	var run := fixture.mount(root)
	Setup.quiet(fixture)
	assert(Loadouts.apply(fixture, &"remove", "weapon.naginata").accepted)
	assert(Loadouts.apply(fixture, &"acquire", weapon.id).accepted)
	var enemies: Array = []
	for x in [235, 265, 295, 325]:
		enemies.append(Setup.enemy(fixture, Vector2(x, 360)))
	run._attacks()
	assert(Loadouts.apply(fixture, &"remove", weapon.id).accepted)
	for tick in range(1, 16):
		run.ticks = tick
		run._attacks()
	assert(enemies.map(func(enemy): return enemy.hp) == [80, 80, 80, 100], "Each projectile owns its pierce/hit registry")
	var completed := fixture.events().filter(func(event): return event.kind == "attack_completed")
	assert(completed.size() == 1 and completed[0].data.targets.size() == 3)
	fixture.dispose()
	await physics_frame


func _independent() -> void:
	var fixture := _mount()
	var run := fixture.run
	var participant: RefCounted = run.participants[0]
	for id in ["weapon.fixture_projectile", "weapon.fixture_sweep", "weapon.fixture_area"]:
		assert(Loadouts.apply(fixture, &"acquire", id).accepted)
	var target := Setup.enemy(fixture, Vector2(200, 400), 1000)
	run._attacks()
	assert(fixture.events().filter(func(event): return event.kind == "weapon_swung").size() == 3)
	var deadlines: Dictionary = run.weapons.read_model().deadlines
	assert(Loadouts.apply(fixture, &"upgrade", "weapon.fixture_projectile").accepted)
	assert(Loadouts.apply(fixture, &"upgrade", "weapon.fixture_projectile").accepted)
	assert(run.weapons.read_model().deadlines == deadlines)
	var cadence: RefCounted = participant.stats.create_source("fixture:cadence")
	assert(cadence.replace_modifiers([{"stat": "attack_speed", "op": "percent", "value": 1.0}]))
	assert(run.weapons.read_model().deadlines == deadlines)
	run.ticks = 2
	run._attacks()
	assert(target.hp < 1000, "Delayed area includes an off-axis target")
	run.ticks = 12
	run._attacks()
	var swings := fixture.events().filter(func(event): return event.kind == "weapon_swung" and event.data.weapon_id == "weapon.fixture_projectile")
	assert(swings.size() == 2 and swings[-1].data.pattern.angles == [-5.0, 5.0, 180.0])
	var item: Dictionary = run.loadouts.snapshot(participant.id).equipment["weapon.fixture_projectile"]
	assert(run.weapons.read_model().deadlines["%d:%d" % [participant.id.serial, item.instance]] == 18)
	# Command motion and aim remain independent while all three patterns exist.
	for index in 4:
		fixture.control_at(run.ticks + 1, 0, Vector2.DOWN, Vector2.RIGHT)
		fixture.step()
		await physics_frame
	assert(participant.actor.velocity.y > 0 and participant.aim == Vector2.RIGHT)
	var owner: RefCounted = run.weapons
	fixture.context.shutdown()
	assert(owner.read_model().attacks.is_empty() and run.combat.read_model().attacks == 0)
	fixture.dispose()


func _cover() -> void:
	for breach in [false, true]:
		var fixture := _mount()
		var run := fixture.run
		run.player.place(Vector2(476, 360))
		var target := Setup.enemy(fixture, Vector2(535, 360))
		if breach:
			run.get_node("World").set_health(run.Content.walls[2], 0)
		assert(Loadouts.apply(fixture, &"acquire", "weapon.fixture_projectile").accepted)
		run._attacks()
		assert(Loadouts.apply(fixture, &"remove", "weapon.fixture_projectile").accepted)
		for tick in range(1, 9):
			run.ticks = tick
			run._attacks()
		assert(target.hp == (90 if breach else 100))
		fixture.dispose()
		await physics_frame


func _pause_isolation() -> void:
	var first := Fixture.new(Setup.configuration(["rin"]))
	var second := Fixture.new(first.configuration)
	for fixture in [first, second]:
		fixture.mount(root)
		Setup.quiet(fixture)
		assert(Loadouts.apply(fixture, &"acquire", "weapon.fixture_projectile").accepted)
		fixture.step()
	var event_connections := first.context.event_emitted.get_connections().size()
	var death_connections: int = second.run.combat.settled.get_connections().size()
	var wrong_weapons := Weapons.new(first.context, second.run.combat, first.run.loadouts, first.run.statuses,
		first.run.participants, first.run.get_node("World"), first.run.runners, first.run.enemy_status_target)
	assert(not first.context.bind(&"foreign_weapons", wrong_weapons))
	assert(first.run.participants[0].weapon_runtime.get_ref() == first.run.weapons)
	wrong_weapons.shutdown()
	var wrong_deaths := Casualties.new(first.context, second.run.combat, first.run.participants, 64)
	assert(not first.context.bind(&"foreign_casualties", wrong_deaths))
	assert(second.run.combat.settled.get_connections().size() == death_connections)
	wrong_deaths.shutdown()
	var wrong_gear := Gear.new(first.context, second.run.loadouts, first.run.weapons, first.run.statuses, first.run.participants)
	assert(not first.context.bind(&"foreign_gear", wrong_gear))
	assert(first.context.event_emitted.get_connections().size() == event_connections)
	wrong_gear.shutdown()
	var before: Dictionary = first.run.weapons.read_model()
	first.context.set_paused(true)
	first.step(10)
	second.step(5)
	assert(first.run.weapons.read_model() == before and second.run.weapons.read_model() != before)
	first.context.set_paused(false)
	first.step()
	assert(first.run.weapons.read_model() != before)
	first.dispose()
	first.dispose()
	assert(not second.context.closed)
	second.dispose()
	await physics_frame
