extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Setup := preload("res://tests/support/building_fixture.gd")
const Rules := preload("res://gameplay/combat/rules.gd")
const Rebuild := preload("res://gameplay/buildings/rebuild.gd")
const Upgrade := preload("res://gameplay/buildings/upgrade_definition.gd")


func _initialize() -> void:
	create_timer(70).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	_authoring()
	_race()
	_repairs_during_hold()
	_exclusive_interruptions()
	_pending_and_operation()
	_multi_actor_completion()
	_stats_and_safety()
	_reentrancy()
	print("Building maintenance: authored stable IDs, serial BP finishes/repairs, exclusive holds, interruptions, persistent choice/takeover, real turret/tag consumers, stats, reconstruction safety, pause/isolation/teardown passed")
	quit()


func _mount(count := 2) -> Fixture:
	var fixture := Fixture.new(Setup.configuration(count))
	fixture.mount(root)
	Setup.quiet(fixture)
	fixture.run.team.bp = 100
	Setup.beside(fixture, 0, "west_turret")
	if count > 1:
		Setup.beside(fixture, 1, "east_turret")
	return fixture


func _hold(fixture: Fixture, count: int, indices: Array = [0]) -> void:
	for index in indices:
		fixture.run.local_inputs[fixture.run.participants[index].slot].upgrade_held = true
	fixture.step(count)


func _authoring() -> void:
	var building := Setup.definition()
	assert(ResourceSaver.save(building, "user://maintenance-authoring.tres") == OK)
	var saved := ResourceLoader.load("user://maintenance-authoring.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	assert(saved.data == building.data)
	var a := Fixture.new(Setup.configuration(1, saved))
	var b := Fixture.new(Setup.configuration(1, saved, Vector2(-16, 0)))
	a.mount(root)
	b.mount(root)
	var state: RefCounted = a.run.get_node("World").buildings
	var other: RefCounted = b.run.get_node("World").buildings
	assert(state.snapshot("west_turret").site != other.snapshot("west_turret").site)
	assert(state.snapshot("west_turret").id == other.snapshot("west_turret").id)
	var snapshot: Dictionary = state.snapshot("west_turret")
	snapshot.effect.functions.clear()
	assert(state.snapshot("west_turret").effect.functions == ["attack"])
	building.data.upgrades[0].hold_ticks = 0
	assert(not Upgrade.errors(building.data.upgrades).is_empty())
	assert(str(Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/invalid.tres": building}).errors()).contains("data.upgrades"))
	a.dispose()
	b.dispose()


func _race() -> void:
	for earlier in [-1, 0, 1]:
		var fixture := _mount()
		var run := fixture.run
		if earlier >= 0:
			_hold(fixture, 1, [earlier])
		_hold(fixture, 4, [0, 1])
		var winner := "east_turret" if earlier == 1 else "west_turret"
		var loser := "west_turret" if earlier == 1 else "east_turret"
		var state: RefCounted = run.get_node("World").buildings
		assert(run.team.bp == 25 and run.team.transactions.size() == 1)
		assert(run.team.transactions[0].building_id == winner)
		assert(state.snapshot(winner).level == 2 and state.snapshot(loser).level == 1)
		assert(state.snapshot(loser).pending.is_empty())
		assert(run.building_work.choice_requests.size() == 1)
		fixture.step(10) # Holding after failure never buys another attempt automatically.
		assert(run.team.bp == 25 and run.team.transactions.size() == 1)
		fixture.dispose()


func _repairs_during_hold() -> void:
	var fixture := _mount()
	var run := fixture.run
	var world: Node = run.get_node("World")
	var site: Rect2 = world.buildings.snapshot("east_turret").site
	world.set_health(site, 40)
	run.team.bp = 75
	_hold(fixture, 1)
	run.local_inputs[run.participants[1].slot].repair_held = true
	run.participants[1].repair_target = site
	run.participants[1].repair_ticks = Rules.REPAIR.interval - 3
	fixture.step(3)
	assert(run.team.bp == 74 and world.hp[site] == 46)
	assert(world.buildings.snapshot("west_turret").level == 1 and run.building_work.choice_requests.is_empty())
	assert(run.team.transactions[0].kind == "repair")
	fixture.dispose()
	# Independent repairers, one release, then insufficient BP for the later increment.
	fixture = _mount()
	run = fixture.run
	world = run.get_node("World")
	site = world.buildings.snapshot("west_turret").site
	world.set_health(site, 40)
	Setup.beside(fixture, 1, "west_turret", Vector2(-38, 0))
	run.team.bp = 3
	for participant in run.participants:
		participant.repair_target = site
		participant.repair_ticks = Rules.REPAIR.interval - 1
		run.local_inputs[participant.slot].repair_held = true
	fixture.step()
	assert(world.hp[site] == 52 and run.team.bp == 1)
	run.controls.repair_held = false
	fixture.step(Rules.REPAIR.interval)
	assert(world.hp[site] == 58 and run.team.bp == 0)
	assert(run.participants[0].repair_ticks == 0)
	fixture.step(Rules.REPAIR.interval)
	assert(world.hp[site] == 58)
	fixture.dispose()


func _exclusive_interruptions() -> void:
	var fixture := _mount()
	var run := fixture.run
	Setup.beside(fixture, 1, "west_turret", Vector2(-38, 0))
	_hold(fixture, 2, [0, 1])
	assert(run.participants[0].upgrade_ticks == 2 and run.participants[1].upgrade_ticks == 0)
	# A real damage packet does not cancel work.
	var packet: RefCounted = run.combat.form_attack(run.participants[1].entity_id, run.participants[1].id, 1, 0.0, run.participants[1].stats.snapshot().values, 0.5)
	assert(run.combat.hit(packet, run.participants[0].entity_id).accepted)
	run.combat.retire_attack(packet)
	fixture.step()
	assert(run.participants[0].upgrade_ticks == 3)
	run.controls.upgrade_held = false
	fixture.step()
	assert(run.team.bp == 100 and run.participants[1].upgrade_ticks == 1)
	fixture.step(2)
	run.participants[1].actor.displace(Vector2(-4, 0))
	fixture.step()
	assert(run.team.bp == 100 and run.participants[1].upgrade_ticks == 0)
	Setup.beside(fixture, 1, "west_turret", Vector2(-38, 0))
	fixture.step(4)
	assert(run.team.bp == 25 and run.get_node("World").buildings.snapshot("west_turret").level == 2)
	fixture.dispose()
	fixture = _mount()
	run = fixture.run
	_hold(fixture, 2)
	run.damage_structure(run.Content.core_site, run.Content.durability(run.Content.core_site), "fixture")
	fixture.step()
	assert(run.team.bp == 100 and run.participants[0].upgrade_ticks == 0)
	fixture.dispose()


func _pending_and_operation() -> void:
	var fixture := _mount()
	var run := fixture.run
	var world: Node = run.get_node("World")
	var site: Rect2 = world.buildings.snapshot("west_turret").site
	_hold(fixture, 4)
	var paid: Dictionary = world.buildings.snapshot("west_turret")
	assert(paid.level == 2 and paid.path == "base" and paid.effect.gun.damage == 15)
	assert(run.building_work.attack_sources()[0].gun.damage == 15)
	run.player.displace(Vector2(-2, 0))
	assert(not Setup.choose(fixture, "heavy").accepted)
	fixture.step()
	world.set_health(site, 0)
	assert(world.buildings.snapshot("west_turret").pending == paid.pending)
	run.remove_participant_actor(run.participants[0].id, true)
	Setup.beside(fixture, 1, "west_turret", Vector2(-38, 0))
	fixture.step()
	assert(Setup.choose(fixture, "heavy", 1).accepted)
	assert(run.team.bp == 25 and world.buildings.snapshot("west_turret").path == "heavy")
	assert(not Setup.choose(fixture, "rapid", 1).accepted)
	world.set_health(site, 6)
	assert(world.buildings.snapshot("west_turret").lifecycle == "reconstructing")
	assert(not run.building_work.attack_sources().any(func(source): return source.id == "west_turret"))
	var maximum: int = world.buildings.maximum_at(site)
	world.set_health(site, maximum - 6)
	run.participants[1].repair_target = site
	run.participants[1].repair_ticks = Rules.REPAIR.interval - 1
	run.local_inputs[run.participants[1].slot].repair_held = true
	fixture.step()
	assert(world.standing(site) and world.buildings.snapshot("west_turret").path == "heavy" and run.team.bp == 24)
	# Real shared attack hits at the applied 45 damage and 140-tick cadence.
	var variant: Dictionary = run.Content.default_enemy.duplicate(true)
	variant.stats.max_hp = 200
	variant.stats.move_speed = 0.0
	variant.contact = 0
	assert(fixture.actor_at(site.get_center() + Vector2(-100, 0), variant).is_empty())
	var enemy: CharacterBody2D = run.runners.back()
	run.weapons.set_building_deadline("west_turret", 0)
	run._attacks()
	assert(enemy.hp == 155 and run.weapons.building_deadline("west_turret") == run.ticks + 140)
	# Routine next level follows heavy without another popup or per-effect choices.
	run.team.bp = 120
	run.local_inputs[run.participants[1].slot].repair_held = false
	_hold(fixture, 5, [1])
	assert(world.buildings.snapshot("west_turret").level == 3 and world.buildings.snapshot("west_turret").pending.is_empty())
	assert(world.buildings.snapshot("west_turret").effect.gun.damage == 60 and run.team.bp == 0)
	# Core loss prevents maintenance, but independent surviving guns continue firing.
	world.set_health(run.Content.core_site, 0)
	run.weapons.set_building_deadline("west_turret", 0)
	run._attacks()
	assert(enemy.hp == 95)
	fixture.step()
	assert(run.participants[1].upgrade_ticks == 0)
	fixture.dispose()
	# Function-category changes come from an applied choice, including removal of attack.
	fixture = _mount()
	run = fixture.run
	world = run.get_node("World")
	_hold(fixture, 4)
	assert(Setup.choose(fixture, "bonus").accepted)
	assert(world.buildings.snapshot("west_turret").effect.functions == ["bonus"])
	assert(fixture.actor_at(Vector2(450, 296)).is_empty())
	enemy = run.runners.back()
	enemy.definition.priorities = [{"kind": "function", "tag": "bonus"}, "defender"]
	assert(enemy.select_target(world, run.player.position, true) == world.buildings.snapshot("west_turret").site.get_center())
	enemy.definition.priorities = ["attacking_building", "defender"]
	assert(enemy.select_target(world, run.player.position, true) == world.buildings.snapshot("east_turret").site.get_center())
	assert(not run.building_work.attack_sources().any(func(source): return source.id == "west_turret"))
	fixture.dispose()


func _multi_actor_completion() -> void:
	var fixture := _mount()
	var run := fixture.run
	var world: Node = run.get_node("World")
	var site: Rect2 = run.Content.walls[2]
	world.set_health(site, 0)
	world.set_health(site, world.buildings.maximum_at(site) - 6)
	for participant in run.participants:
		participant.actor.place(site.get_center())
		participant.repair_origin = participant.actor.position
		participant.repair_target = site
	for size in [Vector2(16, 18), Vector2(28, 30)]:
		var variant: Dictionary = run.Content.default_enemy.duplicate(true)
		variant.size = size
		variant.stats.move_speed = 0.0
		variant.contact = 0
		assert(fixture.actor_at(site.get_center(), variant).is_empty())
	run.participants[0].repair_ticks = Rules.REPAIR.interval - 1
	run.participants[0].repair_held = true
	run._maintain() # Complete before ordinary movement separates the controlled overlaps.
	assert(world.standing(site) and run.team.bp == 99)
	var actors: Array = run.actors() + run.runners
	for index in actors.size():
		assert(not actors[index].ground.footprint().intersects(site))
		for other in range(index + 1, actors.size()):
			assert(not actors[index].ground.footprint().intersects(actors[other].ground.footprint()))
	assert(run.participants.all(func(participant): return participant.health.current == participant.health.maximum))
	fixture.dispose()


func _stats_and_safety() -> void:
	var fixture := _mount(1)
	var run := fixture.run
	var world: Node = run.get_node("World")
	var site: Rect2 = world.buildings.snapshot("west_turret").site
	world.set_health(site, 0)
	world.set_health(site, 90)
	var source: RefCounted = run.participants[0].stats.create_source("maintenance fixture", {}, [
		{"stat": "building_strength", "op": "multiply", "value": 0.5},
		{"stat": "repair_effectiveness", "op": "multiply", "value": 2.0}])
	assert(world.buildings.maximum_at(site) == 48 and world.hp[site] == 47 and not world.standing(site))
	run.participants[0].repair_target = site
	run.participants[0].repair_ticks = Rules.REPAIR.interval - 1
	run.controls.repair_held = true
	fixture.step()
	assert(world.standing(site) and world.hp[site] == 48 and run.team.bp == 99)
	source.remove()
	assert(world.hp[site] == 48 and world.buildings.maximum_at(site) == 96)
	# Standalone clear planning is atomic for several Defenders and differently sized enemies.
	world.set_health(site, 0)
	world.set_health(site, 90)
	run.player.place(site.get_center())
	assert(Rebuild.clear_site(world, site, run.actors()))
	assert(not run.player.ground.footprint().intersects(site))
	fixture.dispose()


func _reentrancy() -> void:
	var fixture := _mount()
	var run := fixture.run
	var other := _mount()
	_hold(fixture, 2)
	run.set_menu_open(true, run.participants[0].id)
	fixture.step(4)
	assert(run.participants[0].upgrade_ticks == 0 and other.run.team.bp == 100)
	run.set_menu_open(false, run.participants[0].id)
	fixture.step()
	_hold(fixture, 4)
	assert(run.team.bp == 25)
	fixture.dispose()
	other.dispose()
	fixture = _mount()
	run = fixture.run
	run.context.event_emitted.connect(func(event):
		if event.kind == &"building_upgrade_finished":
			run.context.shutdown())
	_hold(fixture, 4)
	assert(fixture.context.closed and run.team.bp == 25)
	fixture.context.shutdown()
	fixture.dispose()
