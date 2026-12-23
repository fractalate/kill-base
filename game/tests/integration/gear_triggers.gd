extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Setup := preload("res://tests/support/battle_fixture.gd")
const Loadouts := preload("res://tests/support/loadout_fixture.gd")
const Drops := preload("res://gameplay/pickups/drops.gd")
var receipts: Array = []


func _initialize() -> void:
	create_timer(70).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	await _echo()
	await _ancestry()
	await _temporary()
	await _pickup_classes()
	await _shutdown()
	await _detached_echo()
	await _status_upgrade_shutdown()
	print("Gear: scoped/cooldown triggers, delayed attributed echoes, finite ancestry, owned StatusRuntime effects, all registered pickup Reach/ownership and teardown passed")
	quit()


func _echo() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	Setup.quiet(fixture)
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	var target := Setup.enemy(fixture, Vector2(235, 360), 1000)
	var other: Dictionary = b.loadout_snapshot()
	assert(Loadouts.apply(fixture, &"acquire", "gear.fixture_echo").accepted)
	a.swing_ready = 0
	run._attacks()
	assert(target.hp == 970)
	run.ticks = 42
	run._attacks()
	assert(target.hp == 940 and run.weapons.read_model().attacks.size() == 1)
	for tick in range(43, 46):
		run.ticks = tick
		run._attacks()
	assert(target.hp == 925)
	var echoes := fixture.events().filter(func(event): return event.kind == "attack_completed" and not event.data.values.trigger_ancestry.is_empty())
	assert(echoes.size() == 1 and echoes[0].data.participant_id == a.id.serial)
	assert(fixture.events().filter(func(event): return event.kind == "gear_triggered").size() == 1)
	assert(b.loadout_snapshot() == other)
	assert(Loadouts.apply(fixture, &"upgrade", "gear.fixture_echo").accepted)
	a.swing_ready = 46
	run.ticks = 46
	run._attacks()
	assert(target.hp == 895 and run.weapons.read_model().attacks.size() == 1)
	assert(Loadouts.apply(fixture, &"remove", "gear.fixture_echo").accepted)
	assert(run.weapons.read_model().attacks.is_empty())
	run.ticks = 48
	run._attacks()
	assert(target.hp == 895 and run.gear.read_model().is_empty())
	fixture.dispose()
	await physics_frame


func _ancestry() -> void:
	var first := load("res://tests/fixtures/equipment/echo.tres").duplicate(true)
	var second := first.duplicate(true)
	first.id = "gear.echo_a"
	second.id = "gear.echo_b"
	for item in [first, second]:
		item.maximum_level = 1
		item.steps.resize(1)
		item.steps[0].trigger.every = 1
		item.steps[0].trigger.max_depth = 2
	var fixture := Fixture.new(Setup.configuration(["rin", "nao"], {"fixture/a.tres": first, "fixture/b.tres": second}))
	var run := fixture.mount(root)
	Setup.quiet(fixture)
	var target := Setup.enemy(fixture, Vector2(235, 360), 1000)
	for id in [first.id, second.id]:
		assert(Loadouts.apply(fixture, &"acquire", id).accepted)
	run.participants[0].swing_ready = 0
	run._attacks()
	for tick in range(1, 10):
		run.ticks = tick
		run._attacks()
	var completed := fixture.events().filter(func(event): return event.kind == "attack_completed")
	assert(completed.size() == 5 and target.hp == 926, str([completed.size(), target.hp]))
	assert(run.weapons.read_model().attacks.is_empty() and run.combat.read_model().attacks == 0)
	fixture.dispose()
	await physics_frame


func _temporary() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	Setup.quiet(fixture)
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	assert(Loadouts.apply(fixture, &"acquire", "gear.fixture_temporary").accepted)
	a.swing_ready = 0
	run._attacks()
	assert(a.stats.value("power") == 1.5 and b.stats.value("power") == 1.0)
	fixture.step(5)
	assert(a.stats.value("power") == 1.0 and run.statuses.read_model().groups.is_empty())
	run.ticks = 20
	a.swing_ready = 20
	run._attacks()
	assert(a.stats.value("power") == 1.5)
	assert(Loadouts.apply(fixture, &"remove", "gear.fixture_temporary").accepted)
	assert(a.stats.value("power") == 1.0 and run.statuses.read_model().groups.is_empty())
	fixture.dispose()
	await physics_frame


func _receive(token: Dictionary, participant: RefCounted) -> void:
	receipts.append([token.kind, participant.id.serial])


func _pickup_classes() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	Setup.quiet(fixture)
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	b.actor.place(Vector2(900, 360))
	var point: Vector2 = a.actor.position + Vector2(48, 0)
	for kind in Drops.OPTIONAL_KINDS:
		assert(run.drops.register_kind(kind, _receive, kind == "artifact"))
		var token := {"kind": kind, "point": point, "amount": 1, "serial": 1}
		if kind == "artifact":
			token.owner_participant_id = b.id.serial
		assert(run.drops.spawn_token(token))
	for kind in ["xp", "bp"]:
		assert(run.drops.spawn_token({"kind": kind, "point": point, "amount": 1, "serial": 2}))
	assert(not run.drops.spawn_token({"kind": "artifact", "point": point, "amount": 1, "serial": 3}))
	assert(Loadouts.apply(fixture, &"acquire", "gear.portable_wifi").accepted)
	run._resolve_rewards()
	assert(receipts.is_empty() and run.drops.tokens.size() == 10)
	var geometry: float = a.weapon.reach
	assert(Loadouts.apply(fixture, &"upgrade", "gear.portable_wifi").accepted)
	run._resolve_rewards()
	assert(receipts.size() == 7 and run.drops.tokens.size() == 1 and a.xp == 1 and run.team.bp == 1)
	assert(a.weapon.reach == geometry and run.drops.tokens[0].kind == "artifact")
	b.actor.place(point)
	run._resolve_rewards()
	assert(receipts.size() == 8 and receipts.back() == ["artifact", b.id.serial] and run.drops.tokens.is_empty())
	fixture.dispose()
	await physics_frame


func _shutdown() -> void:
	for cycle in 2:
		var fixture := Fixture.new(Setup.configuration())
		var run := fixture.mount(root)
		Setup.quiet(fixture)
		assert(Loadouts.apply(fixture, &"acquire", "gear.fixture_echo").accepted)
		assert(Loadouts.apply(fixture, &"upgrade", "gear.fixture_echo").accepted)
		run.participants[0].swing_ready = 0
		run._attacks()
		assert(not run.weapons.read_model().attacks.is_empty())
		var gear: RefCounted = run.gear
		fixture.context.event_emitted.connect(func(event):
			if event.kind == &"weapon_swung":
				fixture.context.shutdown())
		run.ticks = 2
		run._attacks()
		assert(fixture.context.closed and gear.read_model().is_empty() and run.weapons.read_model().attacks.is_empty())
		fixture.dispose()
		fixture.dispose()
	await physics_frame


func _detached_echo() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	Setup.quiet(fixture)
	var participant: RefCounted = run.participants[0]
	var identity: int = participant.id.serial
	var target := Setup.enemy(fixture, Vector2(235, 360), 1000)
	assert(Loadouts.apply(fixture, &"acquire", "gear.fixture_echo").accepted)
	assert(Loadouts.apply(fixture, &"upgrade", "gear.fixture_echo").accepted)
	participant.swing_ready = 0
	run._attacks()
	assert(target.hp == 970)
	run.remove_participant_actor(participant.id, true)
	run.ticks = 2
	run._attacks()
	assert(target.hp == 948 and run.combat.read_model().attacks == 0)
	var completed := fixture.events().filter(func(event): return event.kind == "attack_completed" and not event.data.values.trigger_ancestry.is_empty())
	assert(completed.size() == 1 and completed[0].data.participant_id == identity)
	fixture.dispose()
	await physics_frame


func _status_upgrade_shutdown() -> void:
	var item := load("res://tests/fixtures/equipment/temporary_gear.tres").duplicate(true)
	item.id = "gear.fixture_status_upgrade"
	item.maximum_level = 2
	item.steps.append(item.steps[0].duplicate(true))
	var fixture := Fixture.new(Setup.configuration(["rin"], {"fixture/status_upgrade.tres": item}))
	var run := fixture.mount(root)
	Setup.quiet(fixture)
	assert(Loadouts.apply(fixture, &"acquire", item.id).accepted)
	run.participants[0].swing_ready = 0
	run._attacks()
	assert(run.player.stats.value("power") == 1.5)
	var gear: RefCounted = run.gear
	run.player.stats.changed.connect(func(): fixture.context.shutdown(), CONNECT_ONE_SHOT)
	assert(Loadouts.apply(fixture, &"upgrade", item.id).accepted)
	assert(fixture.context.closed and gear.read_model().is_empty())
	fixture.dispose()
	await physics_frame
