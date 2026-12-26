extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Setup := preload("res://tests/support/combat_fixture.gd")
const Query := preload("res://gameplay/enemies/target_query.gd")


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	var world: Node = run.get_node("World")
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	a.actor.place(Vector2(200, 360))
	b.actor.place(Vector2(300, 360))
	assert(fixture.actor_at(Vector2(220, 330)).is_empty())
	var enemy: CharacterBody2D = run.runners[0]
	assert(enemy.state.assign({"participant_id": b.id.serial, "building_id": "east_turret"}))
	assert(not enemy.state.assign({"participant_id": a.id.serial}))
	enemy.definition.priorities = ["assigned_defender", "core", "defender"]
	for rank in ["regular", "elite", "boss"]:
		enemy.definition.rank = rank
		assert(enemy.select_target(world, a.actor.position, true) == b.actor.position)
	a.actor.place(Vector2(300, 360))
	b.actor.place(Vector2(200, 360))
	assert(enemy.select_target(world, a.actor.position, true) == b.actor.position)
	run.remove_participant_actor(b.id, true)
	assert(enemy.select_target(world, a.actor.position, true) == run.Content.core_site.get_center())
	var west: Rect2 = run.Content.turrets[0]
	var east: Rect2 = run.Content.turrets[1]
	assert(world.buildings.set_functions(world.buildings.id_at(west), ["attack", "bonus"]))
	assert(world.buildings.set_functions(world.buildings.id_at(east), ["bonus"]))
	enemy.position = Vector2(800, 360)
	enemy.definition.priorities = [{"kind": "function", "tag": "attack"}, {"kind": "function", "tag": "bonus"}]
	assert(enemy.select_target(world, a.actor.position, true) == west.get_center())
	enemy.definition.priorities.reverse()
	assert(enemy.select_target(world, a.actor.position, true) == east.get_center())
	assert(world.buildings.set_functions(world.buildings.id_at(east), []))
	assert(enemy.select_target(world, a.actor.position, true) == west.get_center())
	world.set_health(west, 0)
	world.set_health(west, 10)
	enemy.definition.priorities = ["rebuild", "defender"]
	assert(enemy.select_target(world, a.actor.position, true) == west.get_center() and not world.standing(west))
	enemy.definition.priorities = ["attacking_building", "defender"]
	assert(enemy.select_target(world, a.actor.position, true) == a.actor.position)
	enemy.definition.after_core = ["assigned_building", "building", "defender"]
	world.set_health(run.Content.core_site, 0)
	assert(enemy.select_target(world, a.actor.position, false) == east.get_center())
	world.set_health(east, 0)
	assert(enemy.select_target(world, a.actor.position, false) != east.get_center())
	for site: Rect2 in world.structures:
		world.set_health(site, 0)
	assert(enemy.select_target(world, a.actor.position, false) == a.actor.position)
	# Stable IDs, not candidate array order, resolve exact distance ties.
	var players := [{"id": "a", "kind": "defender", "participant_id": 1, "eligible": true, "position": Vector2.LEFT},
		{"id": "b", "kind": "defender", "participant_id": 2, "eligible": true, "position": Vector2.RIGHT}]
	assert(Query.select(Vector2.ZERO, ["defender"], 0, {}, players, [], Vector2.INF).id == "a")
	players.reverse()
	assert(Query.select(Vector2.ZERO, ["defender"], 0, {}, players, [], Vector2.INF).id == "a")
	var snapshots: Array = world.building_records()
	snapshots[0].functions.append("fake")
	assert(not "fake" in world.building_records()[0].functions)
	var unsupported := load("res://packs/enemies/lizards/runner/enemy.tres").duplicate(true)
	unsupported.id = "enemy.unsupported_fixture"
	unsupported.data.phases = []
	assert(str(Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/unsupported.tres": unsupported}).errors()).contains("data.phases"))
	fixture.dispose()
	await _spawn_assignment()
	print("Enemy targeting: frozen assignments, first-priority/stable ties, current overlapping tags, reconstruction, post-Core fallback and rank independence passed")
	quit()


func _spawn_assignment() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	var world: Node = run.get_node("World")
	var variant: Dictionary = run.Content.default_enemy.duplicate(true)
	variant.assignment_policy = "random_building"
	variant.priorities = ["assigned_building", "building", "defender"]
	assert(run.spawn_entry("west", variant, run.Content.entries.west.start, false).is_empty())
	var enemy: CharacterBody2D = run.runners[0]
	var chosen: String = enemy.state.assignment().building_id
	assert(not chosen.is_empty())
	for entry in run.Content.placements:
		if entry.id == chosen:
			world.set_health(entry.rect, 0)
	var before: int = fixture.context.random.stream("waves").state
	for repeat in 4:
		enemy.select_target(world, Vector2.INF, true)
		assert(enemy.state.assignment().building_id == chosen and fixture.context.random.stream("waves").state == before)
	fixture.dispose()
	await physics_frame
