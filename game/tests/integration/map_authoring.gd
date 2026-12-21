extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Content := preload("res://core/content_registry/content.gd")
const Config := preload("res://core/session/run_config.gd")
const Rebuild := preload("res://gameplay/buildings/rebuild.gd")
const MapDefinition := preload("res://gameplay/maps/map_definition.gd")
const Placement := preload("res://gameplay/maps/building_placement.gd")
const Foundation := preload("res://gameplay/maps/foundation.gd")
const Scene := preload("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tscn")


func _initialize() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _pack(scene: Node) -> PackedScene:
	var packed := PackedScene.new()
	assert(packed.pack(scene) == OK)
	return packed


func _catalog(scene: Node) -> Catalog:
	var definition := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	definition.id = "map.invalid_fixture"
	definition.scene = _pack(scene)
	definition.encounters.stage[0].approach = "west"
	return Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/map.tres": definition})


func _test() -> void:
	var scene := Scene.instantiate()
	scene.get_node("north_wall").position = Vector2(600.5, 258.25)
	var roof := scene.get_node("street_112_64")
	roof.position = Vector2(-20.25, 140.5)
	roof.size = Vector2(53.5, 66.25)
	# A per-placement building reference controls HP, geometry, rendering and role.
	var replacement := scene.get_node("west_turret")
	replacement.building = load("res://packs/buildings/urban_japan/barricade/building.tres")
	replacement.role = "wall"
	var folder := DirAccess.create_temp("kb42_map")
	var path := folder.get_current_dir().path_join("edited.tscn")
	assert(ResourceSaver.save(_pack(scene), path) == OK)
	scene.free()
	var saved := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	assert(saved != null)
	var edited := Fixture.new(Fixture.map_configuration(saved))
	var original := Fixture.new(Fixture.wave_configuration([]))
	var a := original.mount(root, true)
	var b := edited.mount(root, true)
	await physics_frame
	assert(original.viewport.world_2d != edited.viewport.world_2d)
	var world := b.get_node("World")
	var wall := Rect2(600.5, 258.25, 48, 12)
	var foundation := Rect2(-20.25, 140.5, 53.5, 66.25)
	assert(b.Content.walls[0] == wall)
	assert(world.placements.north_wall.footprint() == wall)
	assert(world.placements.north_wall.anchor() == Vector2(624.5, 270.25))
	assert(world.structures[wall].get_child(0).shape.size == wall.size)
	assert(world.placements.street_112_64.footprint() == foundation)
	assert(not world.routes(Vector2(24, 24)).clear(Vector2(40, 170), Vector2(40, 170)))
	assert(not a.get_node("World").foundations.has(foundation))
	assert(a.Content.walls[0] == Rect2(616, 258, 48, 12))
	assert(b.Content.turrets.size() == 1 and a.Content.turrets.size() == 2)
	var replaced := Rect2(532, 284, 48, 12)
	assert(world.hp[replaced] == 72 and b.Content.durability(replaced) == 72)
	assert(world.placements.west_turret.sprite_key == "buildings/barricade")
	# Saved geometry owns collision, line blocking, target selection and rebuilding.
	b.player.place(Vector2(624.5, 300))
	await physics_frame
	b.player.displace(Vector2(0, -30))
	assert(absf(b.player.position.y - (wall.end.y + 12)) < 0.25, str([b.player.position, wall, b.player.ground.size]))
	assert(edited.actor_at(Vector2(624.5, 230)).is_empty())
	var enemy: Node = b.runners.back()
	enemy.definition = enemy.definition.duplicate(true)
	enemy.definition.priorities = ["wall"]
	enemy.select_target(world, Vector2(1100, 360), true)
	assert(enemy.building_target == wall)
	assert(not preload("res://gameplay/combat/attacks.gd").clear_line(world, Vector2(624, 240), Vector2(624, 300)))
	world.set_health(wall, 0)
	b.player.position = wall.get_center()
	assert(Rebuild.clear_site(world, wall, [b.player, enemy]))
	world.set_health(wall, b.Content.durability(wall))
	assert(world.standing(wall) and not b.player.ground.footprint().intersects(wall))
	# Resolved configurations contain values only, survive source edits and restart.
	var frozen: Dictionary = edited.configuration.snapshot()
	assert(preload("res://core/session/values.gd").valid(frozen))
	var detached := saved.instantiate()
	detached.get_node("north_wall").position = Vector2.ZERO
	assert(saved.pack(detached) == OK)
	detached.free()
	assert(Content.new(edited.configuration).walls[0] == wall)
	var old_context: RefCounted = edited.context
	edited.dispose()
	edited = Fixture.new(Config.new(frozen))
	edited.mount(root)
	assert(old_context.closed and edited.run.Content.walls[0] == wall)
	assert(not original.context.closed)
	edited.dispose()
	original.dispose()
	_validate_errors()
	print("Editor map save/load, fractional ground geometry, building references, preflight and isolated restart passed")
	quit()


func _validate_errors() -> void:
	var scene := Scene.instantiate()
	scene.get_node("north_wall").placement_id = "core"
	assert(str(_catalog(scene).errors()).contains("north_wall.placement_id: empty or duplicate"))
	scene.free()
	scene = Scene.instantiate()
	scene.bounds = Rect2i(0, 0, 0, 720)
	assert(str(_catalog(scene).errors()).contains("bounds: expected positive"))
	scene.free()
	scene = Scene.instantiate()
	scene.get_node("north_wall").building = null
	assert(str(_catalog(scene).errors()).contains("north_wall.building: missing"))
	scene.free()
	scene = Scene.instantiate()
	scene.get_node("north_wall").building = scene.get_node("north_wall").building.duplicate(true)
	scene.get_node("north_wall").building.id = "building.missing"
	assert(str(_catalog(scene).errors()).contains("scene.north_wall.building: expected building ID"))
	scene.free()
	scene = Scene.instantiate()
	scene.get_node("DefenderSpawn").free()
	assert(str(_catalog(scene).errors()).contains("expected exactly one DefenderSpawn"))
	scene.free()
	scene = Scene.instantiate()
	scene.get_node("east_entry").entry_id = "west"
	assert(str(_catalog(scene).errors()).contains("east_entry.entry_id: empty or duplicate entry ID"))
	scene.free()
	scene = Scene.instantiate()
	scene.get_node("north_wall").rotation = 0.5
	assert(str(_catalog(scene).errors()).contains("rotated, skewed or scaled"))
	scene.free()
	scene = Scene.instantiate()
	scene.get_node("south_wall").position = scene.get_node("north_wall").position
	assert(str(_catalog(scene).errors()).contains("duplicate building footprint"))
	scene.free()
	var missing := MapDefinition.new()
	missing.kind = "map"
	missing.id = "map.missing_scene"
	assert(str(Catalog.new([], {"missing.tres": missing}).errors()).contains("missing PackedScene"))
	# A saved, partially off-map foundation obstructs the scheduled west approach.
	scene = Scene.instantiate()
	scene.get_node("street_112_64").position = Vector2(-4, 340)
	var catalog := _catalog(scene)
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var values := Content.catalog().default_configuration().snapshot()
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.blocked_fixture"
	setting.data.maps = ["map.invalid_fixture"]
	var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	map.id = "map.invalid_fixture"
	map.scene = _pack(scene)
	map.encounters.stage[0].approach = "west"
	catalog = Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/map.tres": map, "fixture/setting.tres": setting})
	values.setting_id = setting.id
	values.map_id = map.id
	var problems := catalog.configuration_errors(Config.new(values))
	assert(str(problems).contains("encounters.stage[0].approach / scene.entry.west: west / runner blocked entry"), str(problems))
	assert(catalog.resolve(Config.new(values)) == null)
	scene.free()
