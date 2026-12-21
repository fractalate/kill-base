extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Content := preload("res://core/content_registry/content.gd")
const Config := preload("res://core/session/run_config.gd")
const MapDefinition := preload("res://gameplay/maps/map_definition.gd")
const Values := preload("res://core/session/values.gd")
const A := "res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres"
const B := "res://packs/settings/urban_japan/maps/giant_crosswalk_b/map.tres"
var _folder: DirAccess


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var catalog := Catalog.new()
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var choices := catalog.map_choices("setting.urban_japan")
	assert(choices.map(func(choice): return choice.id) == ["map.giant_crosswalk", "map.giant_crosswalk_b"])
	assert(choices[0].name != choices[1].name)
	choices[1].name = "Detached edit"
	assert(catalog.map_choices("setting.urban_japan")[1].name != "Detached edit")
	var a: MapDefinition = load(A)
	var b: MapDefinition = load(B)
	assert(a.encounters.stage.map(func(wave): return wave.count) == [50, 50])
	assert(a.encounters.stage.map(func(wave): return wave.tick) == [54, 84])
	assert(a.encounters.stage.map(func(wave): return wave.spacing) == [216, 216])
	assert(a.scene != b.scene and a.encounters != b.encounters)
	assert(a.capture_layout() == b.capture_layout())
	for sequence in ["stage", "continuation"]:
		assert(a.encounters.get(sequence).size() == b.encounters.get(sequence).size())
		for i in a.encounters.get(sequence).size():
			var left: MapEncounter = a.encounters.get(sequence)[i]
			var right: MapEncounter = b.encounters.get(sequence)[i]
			assert(left != right and right.count > left.count)
			assert(left.tick == right.tick and left.spacing == right.spacing and left.approach == right.approach)
			if left.difficulty:
				assert(left.difficulty != right.difficulty)
				assert(left.difficulty.count_multipliers == right.difficulty.count_multipliers)
	# Both IDs resolve at equal difficulty in solo and the multiplayer config seam.
	for difficulty in [1, 2, 8]:
		for mode in ["solo", "multiplayer"]:
			for id in [a.id, b.id]:
				var frozen := Fixture.resolve({"map_id": id, "play_mode": mode, "difficulty_count": difficulty}, catalog)
				assert(frozen.map_id == id and frozen.difficulty_count == difficulty)
				assert(Values.valid(frozen.snapshot()))
	# Real authority steps through both first arrivals, in isolated physical worlds.
	var first := Fixture.new(Fixture.resolve({"map_id": a.id, "seed": 44}, catalog))
	var second := Fixture.new(Fixture.resolve({"map_id": b.id, "seed": 44}, catalog))
	first.mount(root)
	second.mount(root)
	assert(first.viewport.world_2d != second.viewport.world_2d)
	for i in 84:
		first.step()
		second.step()
		await physics_frame
	for fixture in [first, second]:
		assert(fixture.run.schedule.spawned == [1, 1])
		assert(fixture.context.read_model(&"legacy").map_id == fixture.configuration.map_id)
	first.dispose()
	second.dispose()
	# Drain the complete authored Stage through production expiry/spawn code. Jump
	# diagnostic time between arrivals; omit combat so survival cannot censor counts.
	for id in [a.id, b.id]:
		var frozen := Fixture.resolve({"map_id": id, "seed": 44}, catalog)
		var trace := _spawn_schedule(frozen)
		var expected: int = 100 if id == a.id else 150
		assert(trace.size() == expected)
		assert(trace == _spawn_schedule(Config.new(frozen.snapshot())))
	await _independent_edits(a, b, catalog)
	print("Two shipped Crosswalks: independent saved edits/profiles, frozen identity, 100/150 Stage spawns, restart and replay passed")
	quit()


func _spawn_schedule(frozen: Config) -> Array:
	var fixture := Fixture.new(frozen)
	var run := fixture.mount(root)
	var due: Array[int] = []
	for wave in run.Content.waves:
		for i in wave.count:
			due.append(wave.tick + i * wave.spacing)
	due.sort()
	for tick in due:
		run.ticks = tick # Existing diagnostic clock seam; gameplay uses step().
		run.advance_phase(&"expiry", tick, 1.0 / 60)
	assert(run.schedule.rejected.is_empty(), str(run.schedule.rejected))
	var trace := fixture.events().filter(func(event): return event.kind == "enemy_spawned")
	assert(run.runners.size() == due.size() and trace.map(func(event): return event.tick) == due)
	assert(run.schedule.spawned == run.Content.waves.map(func(wave): return wave.count))
	var context: RefCounted = fixture.context
	fixture.dispose()
	assert(context.closed)
	return trace


func _independent_edits(a: MapDefinition, b: MapDefinition, catalog: Catalog) -> void:
	_folder = DirAccess.create_temp("kb44_crosswalk")
	var frozen := Fixture.resolve({"map_id": b.id}, catalog)
	# Save an independently edited B exactly as code/Inspector scene/resource edits do.
	var edited: MapDefinition = b.duplicate(true)
	# MapDefinition's external encounter file must be copied explicitly; duplicating
	# only the definition can retain that external Resource in Godot.
	edited.encounters = b.encounters.duplicate(true)
	var scene := b.scene.instantiate()
	scene.get_node("north_wall").position = Vector2(600.5, 258.25)
	var packed := PackedScene.new()
	assert(packed.pack(scene) == OK)
	scene.free()
	var scene_path := _folder.get_current_dir().path_join("map.tscn")
	assert(ResourceSaver.save(packed, scene_path) == OK)
	edited.scene = ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	edited.encounters.stage[0].count = 76
	edited.encounters.stage[0].difficulty.count_multipliers[1] = 2.0
	edited.encounters.continuation[0].count = 91
	var encounter_path := _folder.get_current_dir().path_join("encounters.tres")
	assert(ResourceSaver.save(edited.encounters, encounter_path) == OK)
	edited.encounters = ResourceLoader.load(encounter_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var path := _folder.get_current_dir().path_join("map.tres")
	assert(ResourceSaver.save(edited, path) == OK)
	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as MapDefinition
	assert(saved.id == b.id and saved.scene.resource_path != a.scene.resource_path)
	assert(saved.encounters.stage[0].count == 76 and saved.encounters.continuation[0].count == 91)
	assert(saved.encounters.stage[0].difficulty.count_multipliers[1] == 2.0)
	assert(a.encounters.stage[0].count == 50 and b.encounters.stage[0].count == 75)
	assert(a.encounters.continuation[0].count == 60 and b.encounters.continuation[0].count == 90)
	assert(a.encounters.stage[0].difficulty.count_multipliers == [1.0, 1.6])
	assert(b.encounters.stage[0].difficulty.count_multipliers == [1.0, 1.6])
	assert(a.capture_layout() == b.capture_layout())
	# KB-41 builder exercises the same shared compiler/validator on the edited copy.
	var edited_config := Fixture.map_configuration(saved.scene, saved.encounters)
	var fixture := Fixture.new(edited_config)
	fixture.mount(root)
	assert(fixture.run.Content.walls[0].position == Vector2(600.5, 258.25))
	assert(fixture.run.schedule.waves[0].count == 76)
	fixture.dispose()
	# Source and detached read-model mutations cannot rewrite Start or a replay.
	var exposed := catalog.record(b.id)
	exposed.data.encounters.stage[0].count = 999
	var restarted := Fixture.new(Config.new(frozen.snapshot()))
	restarted.mount(root)
	assert(restarted.context.config.map_id == b.id)
	assert(restarted.run.Content.walls[0].position == Vector2(616, 258))
	assert(restarted.run.Content.waves[0].count == 75)
	restarted.dispose()
