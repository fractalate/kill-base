extends SceneTree

const LoadoutFixture := preload("res://tests/support/loadout_fixture.gd")
const Fixture := preload("res://tests/support/run_fixture.gd")
const Stats := preload("res://gameplay/stats/stat_set.gd")
const DefenderStatSources := preload("res://gameplay/stats/defender_stat_sources.gd")
const Health := preload("res://gameplay/stats/health_state.gd")
const Status := preload("res://gameplay/status/runtime.gd")
const StatusFixture := preload("res://tests/support/status_fixture.gd")
const Values := preload("res://core/session/values.gd")


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func mod(stat: String, op: String, amount: float) -> Dictionary:
	return {"stat": stat, "op": op, "value": amount}


func _test() -> void:
	_pack_authoring()
	_algebra()
	_sources_and_departure()
	_health()
	await _live()
	await _profiles()
	await _debug_fixture()
	print("Stats: deterministic stages/bounds, owned sources, detached expiry, solo isolation, live travel/cadence/Recovery/clamp/Reach, pause and teardown passed")
	quit()


func _pack_authoring() -> void:
	var profile: Dictionary = Fixture.Content.prototype().defender
	assert(Stats.base_errors(profile.stats, Stats.DEFENDER_STATS).is_empty())
	assert(not profile.has("hp") and not profile.has("speed"))
	var missing: Dictionary = profile.stats.duplicate(true)
	missing.erase("move_speed")
	assert(Stats.base_errors(missing, Stats.DEFENDER_STATS).has("missing starting stat 'move_speed'"), str(Stats.base_errors(missing, Stats.DEFENDER_STATS)))
	assert(Stats.stat_values_errors({"power": .05}).is_empty()) # Growth intentionally affects a subset.
	assert(not Stats.base_errors({"max_hp": -1}).is_empty())
	assert(not Stats.base_errors({"offer_count": 1.5}).is_empty())
	assert(not Stats.base_errors({"luck": NAN}).is_empty())
	var actor := load("res://packs/rosters/idols/defenders/nao/defender.tres").duplicate(true)
	actor.id = "defender.invalid_stats"
	actor.frames = {}
	actor.data.stats.erase("move_speed")
	var invalid := Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/incomplete.tres": actor})
	assert(invalid.errors().has("fixture/incomplete.tres: data.stats: missing starting stat 'move_speed'"), str(invalid.errors()))
	actor.data.stats.move_speed = 192.0
	actor.data.speed = 300.0
	invalid = Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/legacy.tres": actor})
	assert(str(invalid.errors()).contains("fixture/legacy.tres: data.speed"))
	# A scoped calculator neither supplies unrelated defaults nor lets modifiers invent them.
	var scoped := Stats.new({"move_speed": 100})
	var boots := scoped.create_source("equipment:boots")
	assert(boots.replace_modifiers([mod("move_speed", "flat", 20)]))
	var before := scoped.snapshot()
	assert(not boots.replace_modifiers([mod("luck", "flat", 20)]))
	assert(scoped.snapshot() == before and before.values.size() == 1 and not before.has("permanent_luck"))
	assert(scoped.create_source("bad option", {"solo_only": "yes"}) == null)
	scoped.shutdown()


func _algebra() -> void:
	var inputs := [mod("move_speed", "flat", 8), mod("move_speed", "percent", .25), mod("move_speed", "percent", .25), mod("move_speed", "multiply", 2)]
	for order in [[0,1,2,3], [3,2,1,0], [1,3,0,2]]:
		var stats := Stats.new({"move_speed": 100})
		for i in order:
			assert(stats.create_source(str(i)).replace_modifiers([inputs[i]]))
		assert(stats.value("move_speed") == 324)
		var report := stats.snapshot()
		assert(report.breakdown.move_speed.flat == 8 and report.breakdown.move_speed.percent == .5)
		report.sources[0].modifiers[0].value = 999
		report.values.move_speed = -1
		assert(stats.value("move_speed") == 324 and Values.valid(stats.snapshot()))
		stats.shutdown()
	var stats := Stats.new({"offer_count": 4, "max_hp": 100, "attack_speed": 1, "move_speed": 192, "recovery": 0, "luck": 0, "reach": 33})
	var handle := stats.create_source("bounds")
	assert(handle.replace_modifiers([mod("attack_speed", "percent", -2), mod("move_speed", "flat", -999), mod("max_hp", "flat", -999), mod("offer_count", "flat", 1.9)]))
	assert(stats.value("attack_speed") == .01 and stats.attack_interval_ticks(30) == 3000)
	assert(stats.value("move_speed") == 0 and stats.value("max_hp") == 1 and stats.value("offer_count") == 5)
	assert(handle.replace_modifiers([mod("attack_speed", "flat", 1000), mod("recovery", "flat", .123456789)]))
	assert(stats.attack_interval_ticks(30) == 1 and stats.value("recovery") == .123457)
	var before := stats.snapshot()
	for invalid in [[mod("hp", "flat", 1)], [mod("luck", "flat", NAN)], [mod("luck", "multiply", -1)], [{"stat":"luck", "op":"flat"}]]:
		assert(not handle.replace_modifiers(invalid) and stats.snapshot() == before)
	assert(handle.replace_modifiers([mod("move_speed", "flat", 1.0e12), mod("luck", "percent", -1), mod("reach", "flat", -999)]))
	assert(stats.value("move_speed") == 1000000 and stats.value("reach") == 0 and stats.value("luck") == 0)
	assert(stats.create_source("bounds") == null)
	var other := Stats.new({"move_speed": 100})
	var foreign := other.create_source("foreign")
	assert(not stats._replace_source(foreign, inputs) and not stats._remove_source(foreign))
	other.shutdown()
	assert(handle.remove() and not handle.remove() and not handle.replace_modifiers(inputs))
	assert(stats.value("move_speed") == 192)
	var replacement := stats.create_source("bounds")
	assert(replacement.replace_modifiers([mod("move_speed", "flat", 1)]))
	assert(not handle.remove() and stats.value("move_speed") == 193)
	stats.shutdown()
	assert(stats.create_source("late") == null)


func _sources_and_departure() -> void:
	var profile: Dictionary = Fixture.Content.prototype().defender
	profile.stats.luck = 10
	profile.stats.power = 1
	profile.growth = {"max_hp": 5, "power": .1}
	var a := DefenderStatSources.new("fixture.profile", profile, "solo")
	var b := DefenderStatSources.new("fixture.profile", profile, "multiplayer")
	profile.stats.luck = 999
	var gear := {"id": "fixture.wifi", "modifiers": [mod("reach", "flat", 20), mod("luck", "flat", 5)]}
	var equipment_sources := []
	for sources in [a, b]:
		var handle: RefCounted = sources.stats.create_source("controlled equipment adapter", {}, gear.modifiers)
		equipment_sources.append(handle)
		assert(handle.replace_modifiers(gear.modifiers))
		assert(sources.set_level(2) and sources.set_level(3) and sources.set_level(3))
		assert(sources.set_solo_modifiers([mod("luck", "flat", 20)]))
		assert(sources.stats.value("max_hp") == 110 and sources.stats.value("reach") == 53)
	assert(a.stats.value("luck") == 35 and b.stats.value("luck") == 15)
	assert(equipment_sources[0].replace_modifiers([mod("reach", "flat", 40)]))
	assert(a.stats.value("reach") == 73 and a.stats.value("luck") == 30)
	assert(equipment_sources[0].remove() and not equipment_sources[0].remove())
	assert(a.stats.value("reach") == 33)
	# The participant owner retains stats, independent of any physical actor.
	var fixture := Fixture.new(Fixture.resolve({"play_mode": "multiplayer", "difficulty_count": 1, "starting_lineup": [{"slot":"a", "defender_id":"defender.nao"}, {"slot":"b", "defender_id":"defender.rin"}]}))
	fixture.create_context()
	var status := Status.new(fixture.context)
	assert(fixture.context.bind(&"statuses", status))
	var targets := fixture.context.participant_ids()
	var a_target := status.register_target(targets[0], "defender", a.stats)
	var b_target := status.register_target(targets[1], "defender", b.stats)
	var building := StatusFixture.apply(status, a_target, "controlled building ability", [mod("power", "percent", .2)], 2)
	assert(is_equal_approx(a.stats.value("power"), 1.44))
	var temporary := StatusFixture.apply(status, b_target, "temporary Luck", [mod("luck", "flat", 20)], 3)
	b.stats.freeze_permanent()
	assert(not equipment_sources[1].remove() and not b.set_level(4))
	assert(b.stats.value("luck") == 35 and b.stats.snapshot().permanent_luck == 15)
	fixture.step(2)
	assert(not building.remove() and is_equal_approx(a.stats.value("power"), 1.2))
	assert(b.stats.value("luck") == 35)
	fixture.step()
	assert(b.stats.value("luck") == 15 and not temporary.remove())
	assert(b.stats.snapshot().sources.filter(func(s): return s.solo_only and not s.eligible).size() == 1)
	fixture.dispose()
	a.shutdown()
	b.shutdown()
	assert(a.stats.closed and a.stats.snapshot().is_empty() and a.snapshot().is_empty())
	assert(not a.set_level(1) and not a.set_solo_modifiers([]))
	assert(a.stats.create_source("late", {}, gear.modifiers) == null)


func _health() -> void:
	var stats := Stats.new({"max_hp": 100, "recovery": 1.5})
	var health := Health.new(stats)
	assert(health.damage(20).applied == 20)
	var gear := stats.create_source("HP gear")
	assert(gear.replace_modifiers([mod("max_hp", "flat", 100)]))
	assert(health.current == 80 and health.maximum == 200)
	assert(health.heal(80).applied == 80 and health.current == 160)
	assert(gear.remove() and health.current == 100)
	health.damage(20)
	for i in 40:
		health.advance_recovery(1.0 / 60)
	assert(health.current == 81)
	assert(health.heal(5).applied == 5 and health.current == 86)
	assert(health.damage(999).applied == 86 and health.current == 0)
	assert(health.heal(50).applied == 0 and health.advance_recovery(60).is_empty())
	gear = stats.create_source("new maximum")
	gear.replace_modifiers([mod("max_hp", "flat", 100)])
	assert(health.current == 0)
	health.reset_for_setup()
	assert(health.current == 200)
	health.shutdown()
	stats.shutdown()
	assert(health.damage(10).applied == 0 and health.snapshot().max_hp == 200 and health.current == 200)


func _live() -> void:
	var first := Fixture.new(LoadoutFixture.configuration(["nao"], {"fixture/gear.tres": load("res://tests/fixtures/equipment/health_wifi.tres")}, {"seed":41, "difficulty_count":8}))
	var second := Fixture.new(Fixture.wave_configuration([], {"seed":42, "play_mode":"multiplayer", "difficulty_count":1}))
	var run := first.mount(root, true)
	var other := second.mount(root)
	await physics_frame
	assert(run.player.stat_sources.set_solo_modifiers([mod("move_speed", "percent", .25)]))
	assert(other.player.stat_sources.set_solo_modifiers([mod("move_speed", "percent", .25)]))
	assert(run.player.stats.value("move_speed") == 240 and other.player.stats.value("move_speed") == 192)
	var status: Status = run.statuses
	var speed := StatusFixture.apply(status, run.participants[0].status_target, "cadence and Recovery", [mod("attack_speed", "flat", 1), mod("recovery", "flat", 6)], 121)
	var original_weapon: Dictionary = run.Content.data(run.player.weapon.id)
	var initial: Vector2 = run.player.position
	# Open lane at the existing spawn: short travel avoids any map collision.
	first.move_at(1, Vector2.RIGHT)
	first.step()
	await physics_frame
	var distance: float = run.player.position.x - initial.x
	assert(absf(distance - 4.0) < .02, "reported speed should travel 240/60 px, got %s" % distance)
	assert(other.player.position == initial and other.ticks == 0)
	run.player.health.damage(30)
	var base_radius: float = run.player.stats.value("reach")
	assert(LoadoutFixture.apply(first, &"acquire", "gear.stats_fixture").accepted)
	assert(LoadoutFixture.apply(first, &"upgrade", "gear.stats_fixture").accepted)
	assert(run.player.hp == 70 and run.player.health.maximum == 150)
	run._update_hud()
	assert(run.get_node("HUD/MapBackground/MapName").text.ends_with("70 / 150 HP"))
	# Pickup Reach has no effect on actual weapon geometry at either side of range.
	var attacks := preload("res://gameplay/combat/attacks.gd")
	for distance_from_player in [40.0, 80.0]:
		var hitbox := Rect2(run.player.position + Vector2(distance_from_player, -4), Vector2(8, 8))
		var with_gear: bool = attacks.swept(run.get_node("World"), run.player.position, Vector2.RIGHT, hitbox, run.player.weapon)
		assert(LoadoutFixture.apply(first, &"remove", "gear.stats_fixture").accepted)
		assert(with_gear == attacks.swept(run.get_node("World"), run.player.position, Vector2.RIGHT, hitbox, run.player.weapon))
		assert(with_gear == (distance_from_player == 40.0))
		assert(LoadoutFixture.apply(first, &"acquire", "gear.stats_fixture").accepted and LoadoutFixture.apply(first, &"upgrade", "gear.stats_fixture").accepted)
	run.drops.tokens.append({"kind":"xp", "amount":7, "point":run.player.position + Vector2(base_radius + 10, 0), "serial":-1})
	run.drops.tokens.append({"kind":"bp", "amount":3, "point":run.player.position + Vector2(base_radius + 10, 0), "serial":-2})
	var equipped_stats: Dictionary = run.player.stats.snapshot()
	first.step(10)
	assert(run.player.stats.snapshot() == equipped_stats)
	assert(run.player.xp == 7 and run.team.bp == 3 and run.drops.tokens.is_empty())
	assert(run.player.hp == 71)
	var hp: int = run.player.hp
	first.context.set_paused(true)
	var paused: Dictionary = first.context.read_model(&"legacy")
	first.step(200)
	assert(run.ticks == 11 and run.player.hp == hp and first.context.read_model(&"legacy") == paused)
	first.context.set_paused(false)
	first.step(50)
	var model: Dictionary = first.context.read_model(&"legacy")
	assert(run.player.hp == 76 and model.health.max_hp == 150 and model.stats.values.recovery == 6, str([run.ticks, run.player.hp, model.health]))
	var expected_interval: int = model.weapon.effective_interval_ticks
	var swings := first.events().filter(func(event): return event.kind == "weapon_swung")
	assert(swings.size() >= 3)
	for i in range(1, swings.size()):
		assert(swings[i].tick - swings[i-1].tick == expected_interval)
	assert(model.loadout.equipment["gear.stats_fixture"].level == 2)
	assert(run.player.weapon.reach == original_weapon.reach and run.player.weapon.interval == original_weapon.interval)
	# Stat inspection and HUD rendering cannot heal or mutate the revision.
	for i in 5:
		first.context.read_model(&"legacy")
		run._update_hud()
	assert(run.player.hp == 76 and model == first.context.read_model(&"legacy"))
	model.stats.values.move_speed = -1
	model.stats.sources.clear()
	assert(run.player.stats.value("move_speed") == 240)
	run.player.health.heal(999)
	assert(run.player.hp == 150)
	assert(LoadoutFixture.apply(first, &"remove", "gear.stats_fixture").accepted and run.player.hp == 100)
	run.drops.tokens.append({"kind":"xp", "amount":7, "point":run.player.position + Vector2(base_radius + 10, 0), "serial":-3})
	first.step()
	assert(run.drops.tokens.size() == 1)
	first.step(60)
	first.step(47)
	var restored_swings := first.events().filter(func(event): return event.kind == "weapon_swung" and event.tick >= 127)
	assert(restored_swings.size() == 2 and restored_swings[1].tick - restored_swings[0].tick == 42)
	assert(not speed.remove() and run.player.stats.value("recovery") == 0)
	var saved_stats: Stats = run.player.stats
	var saved_health: Health = run.player.health
	first.dispose()
	assert(not speed.remove() and saved_stats.changed.get_connections().is_empty())
	assert(saved_health.heal(5).applied == 0 and other.ticks == 0)
	# A multiplayer menu does not stop simulation, even with one remaining/live actor.
	var other_status: Status = other.statuses
	StatusFixture.apply(other_status, other.participants[0].status_target, "multiplayer Recovery", [mod("recovery", "flat", 6)], 61)
	other.player.health.damage(10)
	other.set_menu_open(true)
	second.step(10)
	assert(other.ticks == 10 and other.player.hp == 91 and not second.context.clock.paused)
	second.dispose()
	# Repeat entry/exit with the same frozen config; contributions never survive.
	for i in 3:
		var fresh := Fixture.new(first.configuration)
		fresh.mount(root)
		assert(fresh.run.player.stats.value("move_speed") == 192 and fresh.run.player.stats.value("reach") == 33)
		assert(fresh.run.player.hp == 100 and fresh.run.loadouts.snapshot(fresh.run.participants[0].id).tracks.gear.used == 0)
		fresh.dispose()


func _profiles() -> void:
	# Alternate profile is fixture-only. These Recovery/Reach values are independent of shipped Rin tuning.
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.stats_fixture"
	setting.data.preferred_roster = "roster.stats_fixture"
	setting.data.scenario.rosters = ["roster.stats_fixture"]
	setting.data.scenario.defenders = ["defender.nao", "defender.stats_rin"]
	var roster := Fixture.Catalog.Definition.new()
	roster.id = "roster.stats_fixture"
	roster.kind = "roster"
	roster.data = {"defenders": ["defender.nao", "defender.stats_rin"]}
	var rin := load("res://packs/rosters/idols/defenders/nao/defender.tres").duplicate(true)
	rin.id = "defender.stats_rin"
	rin.frames = {}
	rin.data.name = "Controlled Rin"
	rin.data.stats.max_hp = 80
	rin.data.stats.move_speed = 240.0
	rin.data.stats.merge({"power": .9, "attack_speed": 1.25, "reach": 43.5, "recovery": 3.0}, true)
	var catalog := Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"], {
		"fixture/setting.tres": setting, "fixture/roster.tres": roster, "fixture/rin.tres": rin})
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var config := Fixture.resolve({"setting_id": setting.id, "eligible_content": setting.data.scenario,
		"starting_lineup": [{"slot":"fixture.1", "defender_id":rin.id}]}, catalog)
	var first := Fixture.new(LoadoutFixture.configuration(["nao"], {"fixture/gear.tres": load("res://tests/fixtures/equipment/health_wifi.tres")}))
	var second := Fixture.new(config)
	var nao_run := first.mount(root)
	var rin_run := second.mount(root)
	# Disable authored arrivals without editing the resolved definition.
	rin_run.schedule.shutdown()
	await physics_frame
	var nao_start: Vector2 = nao_run.player.position
	var rin_start: Vector2 = rin_run.player.position
	for tick in range(1, 7):
		first.move_at(tick, Vector2.RIGHT)
		second.move_at(tick, Vector2.RIGHT)
		first.step()
		second.step()
		await physics_frame
	var nao_model := first.context.read_model(&"legacy")
	var rin_model := second.context.read_model(&"legacy")
	assert(absf(nao_run.player.position.x - nao_start.x - 19.2) < .02)
	assert(absf(rin_run.player.position.x - rin_start.x - 24.0) < .02)
	assert(nao_model.health.max_hp == 100 and rin_model.health.max_hp == 80)
	assert(nao_model.stats.values.power > rin_model.stats.values.power)
	nao_run.player.health.damage(20)
	rin_run.player.health.damage(20)
	for fixture in [first, second]:
		fixture.run.drops.tokens.append({"kind": "xp", "amount": 7, "serial": -1,
			"point": fixture.run.player.position + Vector2(40, 0)})
	first.step(80)
	second.step(80)
	assert(nao_run.player.hp == 80 and rin_run.player.hp == 64)
	assert(nao_run.player.xp == 0 and rin_run.player.xp == 7)
	assert(rin_run.player.stats.value("reach") == 43.5 and rin_run.player.stats.value("recovery") == 3.0)
	for fixture in [first, second]:
		var model: Dictionary = fixture.context.read_model(&"legacy")
		var swings: Array = fixture.events().filter(func(event): return event.kind == "weapon_swung")
		assert(swings.size() >= 3)
		for i in range(1, swings.size()):
			assert(swings[i].tick - swings[i-1].tick == model.weapon.effective_interval_ticks)
	assert(rin_model.weapon.effective_interval_ticks < nao_model.weapon.effective_interval_ticks)
	# Run and equipment operations cannot mutate catalog or frozen profile definitions.
	assert(catalog.record(rin.id).data.stats.max_hp == 80 and config.snapshot().resolved_content.records[rin.id].data.stats.max_hp == 80)
	first.dispose()
	second.dispose()


func _debug_fixture() -> void:
	var path := "res://debug/stats/scenario.gd"
	if not ResourceLoader.exists(path):
		return
	var mode: Script = load(path)
	var fixture := Fixture.new(mode.configuration())
	var run := fixture.mount(root, true, mode)
	await physics_frame
	for cycle in 3:
		mode.perform(run)
		assert(run.player.health.maximum == 160 and run.player.stats.value("move_speed") == 240)
		assert(run.player.stats.snapshot().sources.size() == 4)
		fixture.step()
		assert(run.drops.tokens.is_empty() and run.player.xp == (cycle + 1) * 3 and run.team.bp == (cycle + 1) * 3)
		run.player.health.heal(999)
		mode.perform(run)
		assert(run.player.hp == 100 and run.player.health.maximum == 100)
		assert(run.player.stats.value("move_speed") == 192 and run.player.stats.value("recovery") == 0)
		assert(run.player.stats.snapshot().sources.is_empty())
	fixture.dispose()
