extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const CombatSetup := preload("res://tests/support/combat_fixture.gd")
const StatusSetup := preload("res://tests/support/status_fixture.gd")
const Definition := preload("res://gameplay/status/definition.gd")
const Application := preload("res://gameplay/status/application_rule.gd")
const Loadouts := preload("res://tests/support/loadout_fixture.gd")
const Battle := preload("res://tests/support/battle_fixture.gd")
const UNIT := {"power": 1.0, "mind": 1.0, "luck": 0.0}


func _initialize() -> void:
	create_timer(65).timeout.connect(func(): quit(1))
	_test.call_deferred()


func burn() -> Definition:
	var definition := StatusSetup.definition("status.test_burning", [], 240)
	definition.source_kinds.assign(["fixture", "attack", "building"])
	definition.behavior = "burning"
	definition.max_stacks = -1
	definition.periodic_damage = 5.0
	definition.periodic_interval_ticks = 60
	definition.spread_chance = 0.0
	definition.spread_interval_ticks = 60
	return definition


func chill() -> Definition:
	var definition := StatusSetup.definition("status.test_chill", [{"stat": "move_speed", "op": "percent", "value": -.25}], 600)
	definition.behavior = "chill"
	definition.freeze_capabilities.assign(["move", "attack", "contact", "building_ability"])
	return definition


func rule(effect: Definition, cooldown := 0, chance := 1.0) -> Dictionary:
	return {"effect": effect.snapshot(), "chance": chance, "cooldown_ticks": cooldown}


func _mount(spread := false) -> Fixture:
	var values: Dictionary = CombatSetup.configuration(false).snapshot()
	values.modifiers.enemy_fire_spread_to_defenders = spread
	var fixture := Fixture.new(Fixture.Config.new(values))
	fixture.mount(root)
	fixture.run.set_physics_process(false)
	Battle.quiet(fixture)
	return fixture


func _source(fixture: Fixture, label := "controlled named effects") -> RefCounted:
	return fixture.run.statuses.create_source("fixture", label, fixture.run.defender_entity_id, fixture.run.participant_id, UNIT)


func _enemy(fixture: Fixture, point := Vector2(260, 360), hp := 1000, moving := 0.0) -> CharacterBody2D:
	var data: Dictionary = fixture.run.Content.default_enemy.duplicate(true)
	data.stats.max_hp = hp
	data.stats.move_speed = moving
	data.contact = 0
	data.melee = 0
	assert(fixture.actor_at(point, data).is_empty())
	var actor: CharacterBody2D = fixture.run.runners.back()
	fixture.run.enemy_status_target(actor)
	return actor


func _test() -> void:
	_validation()
	_authored_round_trip()
	_application()
	_burn_timeline()
	_removal_and_casualties()
	_chill_timeline()
	_spread()
	_producers()
	_building_contacts()
	_reentrancy_and_isolation()
	await process_frame
	print("Named effects: explicit eligibility/chance/cooldowns, independent 5/10/5 burns, captured Freeze 3–13s, ignored late Chill, physical spread/roles/options, real producers, pause, attribution and teardown passed")
	quit()


func _validation() -> void:
	assert(burn().errors().is_empty() and chill().errors().is_empty())
	assert(Definition.from_snapshot(burn().snapshot()) != null)
	var invalid := burn()
	invalid.periodic_interval_ticks = 0
	assert(not invalid.errors().is_empty())
	invalid = chill()
	invalid.freeze_capabilities.erase("contact")
	assert(not invalid.errors().is_empty())
	for value in [{}, {"effect": {}, "chance": 1.0, "cooldown_ticks": 0}, rule(burn(), -1), rule(burn(), 0, NAN)]:
		assert(not Application.errors(value).is_empty())
	assert(not Application.list_errors([rule(burn()), rule(burn())]).is_empty())


func _application() -> void:
	var fixture := _mount()
	var run: Node = fixture.run
	var target := _enemy(fixture)
	var other := _enemy(fixture, Vector2(300, 360))
	var source := _source(fixture)
	var second := _source(fixture, "second producer")
	var stream: RandomNumberGenerator = fixture.context.random.stream("combat")
	var packet: RefCounted = run.combat.form_attack(run.defender_entity_id, run.participant_id, [{"kind": "fire", "amount": 5}], 0, UNIT, 0)
	assert(run.combat.hit(packet, target.status_entity).applied == 5)
	run.combat.retire_attack(packet)
	assert(not run.statuses.has_behavior(target.status_target, "burning"))
	var definition := burn()
	definition.target_kinds.assign(["building"])
	var previous := stream.state
	assert(run.statuses.attempt(source, target.status_target, rule(definition)).code == "ineligible")
	assert(stream.state == previous and run.statuses.read_model().groups.is_empty())
	var application := rule(burn(), 120)
	assert(run.statuses.attempt(source, target.status_target, application).accepted)
	assert(stream.state != previous)
	previous = stream.state
	assert(run.statuses.attempt(source, target.status_target, application).code == "application_cooldown")
	assert(stream.state == previous)
	assert(run.statuses.attempt(second, target.status_target, application).accepted)
	assert(run.statuses.attempt(source, other.status_target, application).accepted)
	var missed := _source(fixture, "missed application")
	assert(run.statuses.attempt(missed, other.status_target, rule(burn(), 120, 0.0)).code == "application_missed")
	previous = stream.state
	assert(run.statuses.attempt(missed, other.status_target, application).code == "application_cooldown")
	assert(stream.state == previous)
	fixture.step(119)
	assert(run.statuses.attempt(source, other.status_target, application).code == "application_cooldown")
	fixture.step()
	assert(run.statuses.attempt(source, other.status_target, application).accepted)
	# Building targets use their real World HP owner, with no invented Move Speed.
	var site: Rect2 = run.Content.walls[0]
	var before: int = run.get_node("World").hp[site]
	assert(run.statuses.attempt(source, run.building_status_targets[site], rule(burn()), 0).accepted)
	fixture.step(60)
	assert(run.get_node("World").hp[site] == before - 5)
	assert(run.statuses.attempt(source, run.participants[0].status_target, rule(burn()), 0).accepted)
	fixture.dispose()


func _burn_timeline() -> void:
	var fixture := _mount()
	var actor := _enemy(fixture)
	var source := _source(fixture)
	var status: RefCounted = fixture.run.statuses
	assert(status.attempt(source, actor.status_target, rule(burn(), 120), 0).accepted)
	fixture.step(120)
	assert(actor.hp == 990)
	var result: Dictionary = status.attempt(source, actor.status_target, rule(burn(), 120), 0)
	assert(result.accepted)
	assert(status.retire_source(source))
	fixture.run.set_menu_open(true)
	var paused_tick: int = fixture.context.clock.tick
	fixture.step(180)
	assert(fixture.context.clock.tick == paused_tick and actor.hp == 990)
	fixture.run.set_menu_open(false)
	fixture.step(120)
	assert(actor.hp == 970 and status.visual_state(actor.status_target).burns == 1)
	fixture.step(120)
	assert(actor.hp == 960 and status.visual_state(actor.status_target).burns == 0)
	assert(fixture.run.combat.read_model().attacks == 0)
	fixture.step(120)
	assert(actor.hp == 960)
	fixture.dispose()


func _removal_and_casualties() -> void:
	var fixture := _mount()
	var run: Node = fixture.run
	var actor := _enemy(fixture)
	var source := _source(fixture)
	var first: Dictionary = run.statuses.apply(source, actor.status_target, burn())
	fixture.step(120)
	var second: Dictionary = run.statuses.apply(source, actor.status_target, burn())
	assert(first.handle.remove())
	fixture.step(60)
	assert(actor.hp == 985 and run.statuses.has_effect(second.handle))
	fixture.step(180)
	assert(actor.hp == 970 and not run.statuses.has_effect(second.handle))
	var producer := _enemy(fixture, Vector2(320, 360))
	var producer_id: int = producer.status_entity.serial
	var attributed: RefCounted = run.statuses.create_source("attack", "Removed producer", producer.status_entity, run.participant_id, UNIT)
	var lethal := _enemy(fixture, Vector2(360, 360), 5)
	assert(run.statuses.apply(attributed, lethal.status_target, burn()).accepted)
	assert(run.statuses.retire_source(attributed))
	var automatic: RefCounted = run.statuses.create_source("attack", "Automatically retired producer", producer.status_entity, run.participant_id, UNIT)
	assert(run.statuses.apply(automatic, lethal.status_target, burn()).accepted)
	producer.get_parent().remove_child(producer)
	producer.queue_free()
	var previous: int = run.context.random.stream("combat").state
	assert(run.statuses.attempt(automatic, actor.status_target, rule(burn())).code == "invalid_handle")
	assert(run.context.random.stream("combat").state == previous)
	fixture.step(60)
	var deaths: Array = run.casualties.read_model().deaths
	assert(deaths.size() == 1, str(deaths))
	assert(deaths[0].attribution.source_id == producer_id and deaths[0].attribution.participant_id == run.participant_id.serial)
	fixture.step(300)
	assert(run.casualties.death_count == 1 and run.combat.read_model().attacks == 0)
	fixture.dispose()


func _chill_timeline() -> void:
	var fixture := _mount()
	var run: Node = fixture.run
	var actor := _enemy(fixture, Vector2(300, 400), 1000, 32)
	var source := _source(fixture)
	var first: RefCounted
	for index in 4:
		var result: Dictionary = run.statuses.attempt(source, actor.status_target, rule(chill()), 0)
		assert(result.accepted)
		if index == 0:
			first = result.handle
		assert(actor.stats.value("move_speed") == 32 * (1 - .25 * (index + 1)))
		if index < 3:
			fixture.step(60)
	assert(run.ticks == 180 and run.statuses.has_behavior(actor.status_target, "freeze"))
	assert(first.remove()) # Removing an earlier slow must not shorten captured Freeze.
	var position_before := actor.position
	for capability in ["move", "attack", "contact"]:
		assert(not run.statuses.allows(actor.status_target, capability))
	fixture.step(540)
	assert(actor.position == position_before and run.ticks == 720)
	var stream: RandomNumberGenerator = run.context.random.stream("combat")
	var state := stream.state
	assert(run.statuses.attempt(source, actor.status_target, rule(chill(), 6000)).code == "frozen")
	assert(stream.state == state)
	fixture.step(59)
	assert(run.statuses.has_behavior(actor.status_target, "freeze"))
	fixture.step()
	assert(run.ticks == 780 and not run.statuses.has_behavior(actor.status_target, "freeze"))
	assert(actor.stats.value("move_speed") == 32 and actor.position != position_before)
	assert(run.statuses.read_model().groups.is_empty())
	assert(run.statuses.attempt(source, actor.status_target, rule(chill()), 0).accepted)
	# Actual automatic attacks and contact consumers obey a simultaneous one-second Freeze.
	run.statuses.clear_effects(actor.status_target)
	actor.position = run.player.position + Vector2(20, 0)
	actor.definition.contact = 10
	var short := chill()
	short.duration_ticks = 60
	for index in 4:
		assert(run.statuses.apply(source, actor.status_target, short).accepted)
		assert(run.statuses.apply(source, run.participants[0].status_target, short).accepted)
	run.participants[0].swing_ready = run.ticks
	var hp_before: int = run.player.hp
	var enemy_hp: int = actor.hp
	fixture.step(59)
	assert(run.player.hp == hp_before and actor.hp == enemy_hp)
	fixture.step()
	assert(actor.hp < enemy_hp and run.player.hp < hp_before)
	fixture.dispose()


func _spread() -> void:
	for enabled in [false, true]:
		var fixture := _mount(enabled)
		var run: Node = fixture.run
		var emitter := _enemy(fixture, Vector2(240, 360))
		var touching := _enemy(fixture, Vector2(256, 360))
		var gap := _enemy(fixture, Vector2(280, 360))
		run.player.place(Vector2(220, 360))
		var definition := burn()
		definition.spread_chance = 1.0
		definition.target_kinds.assign(["enemy"])
		definition.source_kinds.assign(["building"])
		var original_source: RefCounted = run.statuses.create_source("building", "Enemy-only ignition",
			run.building_entities[run.Content.walls[0]], null, UNIT)
		assert(run.statuses.apply(original_source, emitter.status_target, definition).accepted)
		run._spread_fire()
		assert(run.statuses.visual_state(touching.status_target).burns == 1)
		assert(not run.statuses.has_behavior(gap.status_target, "burning"))
		assert(run.statuses.has_behavior(run.participants[0].status_target, "burning") == enabled)
		run._spread_fire()
		assert(run.statuses.visual_state(touching.status_target).burns == 1)
		var box: Rect2 = emitter.ground.hitbox()
		var site: Rect2 = run.Content.walls[0]
		var rng_state: int = run.context.random.stream("combat").state
		assert(run.statuses.spread_contact(emitter.status_target, run.building_status_targets[site], box, box).code == "ineligible_contact")
		assert(run.statuses.spread_contact(run.participants[0].status_target, gap.status_target, box, box).code == "ineligible_contact")
		assert(run.statuses.spread_contact(run.building_status_targets[site], gap.status_target, box, box).code == "ineligible_contact")
		assert(run.context.random.stream("combat").state == rng_state)
		fixture.step(59)
		assert(run.statuses.visual_state(touching.status_target).burns == 1)
		fixture.step()
		assert(run.statuses.visual_state(touching.status_target).burns == 2)
		assert(not run.statuses.has_behavior(gap.status_target, "burning"))
		for index in 4:
			assert(run.statuses.apply(_source(fixture), emitter.status_target, chill()).accepted)
		rng_state = run.context.random.stream("combat").state
		assert(run.statuses.spread_contact(emitter.status_target, gap.status_target, box, box).code == "ineligible_contact")
		assert(run.context.random.stream("combat").state == rng_state)
		fixture.dispose()


func _producers() -> void:
	# An enemy's effect cadence continues between its independently timed damage hits.
	var fixture := _mount()
	var run: Node = fixture.run
	var actor := _enemy(fixture, run.player.position + Vector2(20, 0))
	actor.definition.contact_effects = [rule(burn(), 30)]
	actor.definition.contact_interval = 120
	actor.definition.contact = 1
	run._contact(actor)
	assert(run.statuses.visual_state(run.participants[0].status_target).burns == 1)
	fixture.step(30)
	assert(run.statuses.visual_state(run.participants[0].status_target).burns == 2)
	assert(run.player.hp == 999)
	fixture.dispose()
	# A weapon's owning Resource compiles its effect rule into the frozen configuration.
	var weapon := CombatSetup.WEAPON.duplicate(true)
	weapon.id = "weapon.fixture_burning"
	weapon.data.associated_defender = "defender.nao"
	var authored := Application.new()
	authored.effect = burn()
	authored.chance = 1.0
	authored.cooldown_ticks = 120
	weapon.steps[0].weapon.effects = [authored]
	var config: RefCounted = Loadouts.configuration(["nao"], {"fixture/burning_weapon.tres": weapon})
	fixture = Fixture.new(config)
	fixture.mount(root)
	run = fixture.run
	run.set_physics_process(false)
	Battle.quiet(fixture)
	assert(Loadouts.apply(fixture, &"acquire", weapon.id).accepted)
	assert(Loadouts.apply(fixture, &"remove", "weapon.naginata").accepted)
	actor = _enemy(fixture, run.player.position + Vector2(30, 0))
	fixture.step()
	assert(run.statuses.visual_state(actor.status_target).burns == 1)
	authored.effect.periodic_damage = 999
	var model: Dictionary = run.statuses.read_model()
	assert(model.groups[0].entries[0].periodic_damage == 5)
	fixture.dispose()


func _reentrancy_and_isolation() -> void:
	var first := _mount()
	var second := _mount()
	var actor := _enemy(first)
	var other := _enemy(second)
	var source := _source(first)
	assert(not second.run.statuses.apply(source, other.status_target, burn()).accepted)
	assert(first.run.statuses.apply(source, actor.status_target, burn()).accepted)
	first.run.combat.settled.connect(func(_result): first.context.shutdown(), CONNECT_ONE_SHOT)
	first.step(60)
	assert(first.context.closed and first.run.statuses.read_model().is_empty())
	assert(first.run.combat.read_model().attacks == 0)
	second.step(60)
	assert(other.hp == 1000 and second.run.statuses.read_model().groups.is_empty())
	first.dispose()
	second.dispose()


func _authored_round_trip() -> void:
	var authored := Application.new()
	authored.effect = burn()
	authored.effect.periodic_damage = 9.0
	authored.chance = 1.0
	authored.cooldown_ticks = 120
	var path := "user://named-effect-round-trip.tres"
	assert(ResourceSaver.save(authored, path) == OK)
	var reloaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	assert(Application.errors(reloaded.snapshot()).is_empty())
	var fixture := _mount()
	var actor := _enemy(fixture)
	assert(fixture.run.statuses.attempt(_source(fixture), actor.status_target, reloaded.snapshot(), 0).accepted)
	fixture.step(60)
	assert(actor.hp == 991)
	fixture.dispose()
	DirAccess.remove_absolute(path)


func _building_contacts() -> void:
	for includes_defender in [false, true]:
		var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
		var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
		var pit := load("res://packs/buildings/urban_japan/barricade/building.tres").duplicate(true)
		pit.id = "building.controlled_contact"
		pit.frames = {}
		pit.data.upgrades = [{"cost": 0, "hold_ticks": 1, "paths": {"burning": {"label": "Controlled fire gun", "max_hp": 96,
			"functions": ["attack"], "gun": {"reach": 160.0, "interval": 60, "damage": 1, "critical_chance": 0.0,
				"effects": [rule(burn(), 60)]}}}}]
		pit.data.contact_attack = {"damage": [{"kind": "fire", "amount": 1.0}], "critical_chance": 0.0,
			"interval_ticks": 30, "target_kinds": ["enemy", "defender"] if includes_defender else ["enemy"], "effects": [rule(burn(), 120)]}
		var scene: Node = map.scene.instantiate()
		scene.get_node("north_wall").building = pit
		var packed := PackedScene.new()
		assert(packed.pack(scene) == OK)
		scene.free()
		map.scene = packed
		map.id = "map.controlled_contact"
		map.encounters = Fixture.encounters_for([])
		setting.id = "setting.controlled_contact"
		setting.data.maps = [map.id]
		setting.data.scenario.buildings.append(pit.id)
		var catalog := Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"],
			{"fixture/contact_setting.tres": setting, "fixture/contact_map.tres": map, "fixture/contact_pit.tres": pit})
		var config: RefCounted = Fixture.resolve({"setting_id": setting.id, "map_id": map.id,
			"run_type": "endless", "eligible_content": setting.data.scenario}, catalog)
		var fixture := Fixture.new(config)
		fixture.mount(root)
		var run: Node = fixture.run
		run.set_physics_process(false)
		Battle.quiet(fixture)
		var actor := _enemy(fixture, Vector2(640, 278))
		run.player.place(Vector2(604, 264))
		var defender_hp: int = run.player.hp
		fixture.step()
		assert(run.statuses.visual_state(actor.status_target).burns == 1)
		assert(run.statuses.has_behavior(run.participants[0].status_target, "burning") == includes_defender)
		fixture.step(120)
		assert(run.statuses.visual_state(actor.status_target).burns == 2 and actor.hp == 985)
		assert(run.player.hp == (defender_hp - 15 if includes_defender else defender_hp))
		actor.position = Vector2(540, 278)
		run.player.place(Vector2(400, 400))
		fixture.step(240)
		assert(actor.hp == 955 and not run.statuses.has_behavior(actor.status_target, "burning"))
		var world: Node = run.get_node("World")
		world.buildings.apply_upgrade("north_wall", world.buildings.next_upgrade("north_wall"))
		actor.position = Vector2(640, 300)
		run.rules._attacks()
		assert(actor.hp == 954 and run.statuses.visual_state(actor.status_target).burns == 1)
		fixture.dispose()
