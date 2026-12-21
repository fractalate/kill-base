extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Config := preload("res://core/session/run_config.gd")
const Content := preload("res://core/content_registry/content.gd")
const Values := preload("res://core/session/values.gd")
const Scene := preload("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tscn")
const MAP := "res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres"
var _folder: DirAccess


func _initialize() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _sources(encounters: MapEncounters, scene: PackedScene = Scene) -> Dictionary:
	var map := load(MAP).duplicate(true)
	map.id = "map.encounter_fixture"
	map.encounters = encounters
	map.scene = scene
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.encounter_fixture"
	setting.data.maps = [map.id]
	return {"fixture/map.tres": map, "fixture/setting.tres": setting}


func _catalog(sources: Dictionary) -> Catalog:
	return Catalog.new(["res://packs", "res://gameplay/pickups"], sources)


func _draft() -> Config:
	var values := Content.catalog().default_configuration().snapshot()
	values.setting_id = "setting.encounter_fixture"
	values.map_id = "map.encounter_fixture"
	return Config.new(values)


func _test() -> void:
	_folder = DirAccess.create_temp("kb43_encounters")
	# Save/reload the same typed properties an Inspector edit writes.
	var original_count: int = load(MAP).encounters.stage[0].count
	var authored: MapEncounters = load(MAP).encounters.duplicate(true)
	authored.stage[0].tick = 5
	authored.stage[0].count = 3
	authored.stage[0].spacing = 2
	authored.stage[0].approach = "north"
	authored.stage[1].tick = 6
	authored.stage[1].count = 2
	authored.stage[1].spacing = 3
	authored.final_wave_tick = 6
	var path := _folder.get_current_dir().path_join("encounters.tres")
	assert(ResourceSaver.save(authored, path) == OK)
	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as MapEncounters
	assert(saved != null and saved.stage[0].difficulty.count_multipliers == [1.0, 1.6])
	saved.stage[0].approach = "missing"
	var bad_source := str(_catalog(_sources(saved)).errors())
	assert(bad_source.contains(path) and bad_source.contains("map.encounter_fixture") and bad_source.contains("encounters.stage[0].approach"), bad_source)
	saved.stage[0].approach = "north"
	var sources := _sources(saved)
	var map_path := _folder.get_current_dir().path_join("map.tres")
	assert(ResourceSaver.save(sources["fixture/map.tres"], map_path) == OK)
	var reloaded := ResourceLoader.load(map_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	assert(reloaded.encounters.stage[0].count == 3 and reloaded.encounters.final_wave_tick == 6)
	var catalog := _catalog(sources)
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var frozen := catalog.resolve(_draft())
	assert(frozen != null, str(catalog.configuration_errors(_draft())))
	assert(Values.valid(frozen.snapshot()))
	var built := Content.new(Fixture.map_configuration(Scene, saved))
	for field in ["tick", "count", "spacing", "approach", "enemy_id"]:
		assert(built.waves[0][field] == Content.new(frozen).waves[0][field])
	# Copying a map's encounters, mutating source/read models cannot alter frozen runs.
	saved.stage[0].count = 999
	var exposed := catalog.record("map.encounter_fixture")
	exposed.data.encounters.stage[0].tick = 999
	assert(Content.new(frozen).waves[0].count == 3)
	assert(load(MAP).encounters.stage[0].count == original_count)
	var fixture := Fixture.new(frozen)
	var run := fixture.mount(root)
	await physics_frame
	fixture.step(4)
	assert(not fixture.events().any(func(event): return event.kind == "enemy_spawned"))
	fixture.context.set_paused(true)
	fixture.step(10)
	assert(run.ticks == 4 and run.schedule.spawned == [0, 0])
	fixture.context.set_paused(false)
	for i in 5:
		fixture.step()
		await physics_frame
	var entries := fixture.events().filter(func(event): return event.kind == "enemy_spawned")
	assert(entries.map(func(event): return event.tick) == [5, 6, 7, 9, 9], str(entries))
	assert(entries.map(func(event): return event.data.approach) == ["north", "east", "north", "north", "east"])
	assert(run.schedule.spawned == [3, 2] and run.runners.size() == 5)
	assert(not run.defeated and not fixture.context.closed)
	# The final-wave start did not remove earlier enemies or signal a stage win.
	assert(not fixture.events().any(func(event): return event.kind == "stage_won"))
	var replay := entries.duplicate(true)
	fixture.dispose()
	fixture = Fixture.new(Config.new(frozen.snapshot()))
	fixture.mount(root)
	for i in 9:
		fixture.step()
		await physics_frame
	assert(fixture.events().filter(func(event): return event.kind == "enemy_spawned") == replay)
	fixture.dispose()
	_validate_errors()
	await _boss_and_geometry()
	print("Encounter/MapDefinition save-load, exact dispatch, pause/restart, frozen copies, finale and approach validation passed")
	quit()


func _validate_errors() -> void:
	for case in [
		["tick", -1], ["tick", 10], ["spacing", -1], ["count", 0],
		["enemy_id", "enemy.missing"], ["approach", "missing"],
	]:
		var authored := load(MAP).encounters.duplicate(true) as MapEncounters
		var index: int = 0 if case[0] == "tick" and case[1] == -1 else 1
		authored.stage[index].set(case[0], case[1])
		var problems := str(_catalog(_sources(authored)).errors())
		assert(problems.contains("map.encounter_fixture") and problems.contains("encounters.stage[%d].%s" % [index, case[0]]), problems)
	for sequence in ["stage", "continuation"]:
		var authored := load(MAP).encounters.duplicate(true) as MapEncounters
		authored.get(sequence)[0] = null
		assert(str(_catalog(_sources(authored)).errors()).contains("encounters.%s[0]: missing" % sequence))
	for field in ["final_wave_tick", "continuation", "continuation_repeat_ticks", "continuation_count_growth"]:
		var authored := load(MAP).encounters.duplicate(true) as MapEncounters
		if field == "continuation":
			authored.continuation.clear()
		else:
			authored.set(field, -1)
		assert(str(_catalog(_sources(authored)).errors()).contains("encounters." + field))
	var authored := load(MAP).encounters.duplicate(true) as MapEncounters
	authored.stage[0].difficulty.hp_multipliers[1] = NAN
	assert(str(_catalog(_sources(authored)).errors()).contains("difficulty.hp_multipliers[1]"))
	authored = load(MAP).encounters.duplicate(true)
	authored.stage[0].difficulty.count_multipliers.append(2.0)
	assert(str(_catalog(_sources(authored)).errors()).contains("must cover the same player counts"))
	authored = load(MAP).encounters.duplicate(true)
	authored.continuation[0].enemy_id = "enemy.missing"
	assert(str(_catalog(_sources(authored)).errors()).contains("encounters.continuation[0].enemy_id"))
	var sources := _sources(authored)
	sources["fixture/map.tres"].encounters = null
	assert(str(_catalog(sources).errors()).contains("missing MapEncounters"))
	sources = _sources(Fixture.encounters_for([]))
	var catalog := _catalog(sources)
	assert(str(catalog.configuration_errors(_draft())).contains("Stage requires finale and continuation data"))
	var values := _draft().snapshot()
	values.run_type = "endless"
	assert(catalog.resolve(Config.new(values)) != null)
	sources = _sources(load(MAP).encounters.duplicate(true))
	sources["fixture/map.tres"].data.waves = []
	assert(str(_catalog(sources).errors()).contains("move authored schedules to MapDefinition.encounters"))
	# Invalid referenced enemy data must report errors without crashing compilation.
	sources = _sources(load(MAP).encounters.duplicate(true))
	var invalid_enemy := load("res://packs/enemies/lizards/runner/enemy.tres").duplicate(true)
	invalid_enemy.id = "enemy.invalid_fixture"
	invalid_enemy.frames = {}
	invalid_enemy.data.erase("id")
	sources["fixture/enemy.tres"] = invalid_enemy
	sources["fixture/map.tres"].encounters.stage[0].enemy_id = invalid_enemy.id
	assert(str(_catalog(sources).errors()).contains("fixture/enemy.tres: data.id"))



func _boss_and_geometry() -> void:
	var authored := Fixture.encounters_for([
		{"tick": 3, "approach": "west", "enemy": "runner", "count": 2, "spacing": 10},
		{"tick": 5, "approach": "east", "enemy": "boss_fixture", "count": 1, "spacing": 1}])
	var sources := _sources(authored)
	# Controlled boss uses an existing registered frame, not new shipped boss content.
	var boss := load("res://packs/enemies/lizards/runner/enemy.tres").duplicate(true)
	boss.id = "enemy.boss_fixture"
	boss.frames = {}
	boss.data.id = "boss_fixture"
	boss.data.rank = "boss"
	sources["fixture/boss.tres"] = boss
	sources["fixture/setting.tres"].data.scenario.enemies.append(boss.id)
	var catalog := _catalog(sources)
	var values := _draft().snapshot()
	values.eligible_content.enemies.append(boss.id)
	var frozen := catalog.resolve(Config.new(values))
	assert(frozen != null, str(catalog.configuration_errors(Config.new(values))))
	var fixture := Fixture.new(frozen)
	var run := fixture.mount(root)
	for i in 5:
		fixture.step()
		await physics_frame
	assert(run.runners.size() == 2 and run.runners.back().definition.rank == "boss")
	assert(run.schedule.spawned == [1, 1] and not run.defeated and not fixture.context.closed)
	fixture.dispose()
	# Only a larger continuation enemy is blocked; the ordinary Stage lane is viable.
	authored.stage[1].enemy_id = "enemy.runner"
	authored.continuation[0].enemy_id = boss.id
	boss.data.size = Vector2(64, 64)
	var scene := Scene.instantiate()
	scene.get_node("west_entry").position.x = -40
	var blocker := scene.get_node("street_112_64")
	blocker.position = Vector2(-30, 380)
	blocker.size = Vector2(24, 16)
	var packed := PackedScene.new()
	assert(packed.pack(scene) == OK)
	scene.free()
	sources["fixture/map.tres"].scene = packed
	catalog = _catalog(sources)
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var problems := catalog.configuration_errors(Config.new(values))
	assert(str(problems).contains("encounters.continuation[0].approach / scene.entry.west: west / boss_fixture blocked entry"), str(problems))
	assert(catalog.resolve(Config.new(values)) == null)
	# A small sprite cannot hide a large on-screen ground footprint.
	sources["fixture/map.tres"].scene = Scene
	catalog = _catalog(sources)
	assert(str(catalog.configuration_errors(Config.new(values))).contains("encounters.continuation[0].approach / scene.entry.west: west / boss_fixture visible ground footprint at start"))
	# Ineligible continuation content is rejected independently of Stage content.
	values.eligible_content.enemies.erase(boss.id)
	assert(str(catalog.configuration_errors(Config.new(values))).contains("outside eligible_content.enemies"))
