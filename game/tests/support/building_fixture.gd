extends RefCounted

const Fixture := preload("res://tests/support/run_fixture.gd")
const Placement := preload("res://gameplay/maps/building_placement.gd")


static func definition() -> Resource:
	var building := load("res://packs/buildings/urban_japan/turret/building.tres").duplicate(true)
	building.id = "building.maintenance_fixture"
	building.frames = {}
	# Controlled short holds and function-only bonus metadata; bonus activities are KB-68.
	building.data.upgrades[0].hold_ticks = 4
	building.data.upgrades[1].hold_ticks = 5
	for step in building.data.upgrades:
		step.paths["bonus"] = {"label": "Bonus metadata fixture", "max_hp": 96, "functions": ["bonus"], "gun": {}}
	return building


static func configuration(count := 2, building: Resource = null, west_offset := Vector2.ZERO) -> Fixture.Config:
	if building == null:
		building = definition()
	var scene: Node = load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tscn").instantiate()
	for node in scene.get_children():
		if node is Placement and node.role == "turret":
			node.building = building
			if node.placement_id == "west_turret":
				node.position += west_offset
	var packed := PackedScene.new()
	assert(packed.pack(scene) == OK)
	scene.free()
	var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	map.id = "map.maintenance_fixture"
	map.scene = packed
	map.encounters = Fixture.encounters_for([])
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.maintenance_fixture"
	setting.data.maps = [map.id]
	setting.data.scenario.buildings.append(building.id)
	var catalog := Fixture.Catalog.new(["res://packs", "res://gameplay/pickups"], {
		"fixture/building.tres": building, "fixture/map.tres": map, "fixture/setting.tres": setting})
	assert(catalog.startup_errors().is_empty(), str(catalog.startup_errors()))
	var lineup: Array = [{"slot": "keyboard", "defender_id": "defender.nao"}]
	if count > 1:
		lineup.append({"slot": "pad", "defender_id": "defender.rin"})
	return Fixture.resolve({"setting_id": setting.id, "map_id": map.id, "run_type": "endless",
		"play_mode": "solo" if count == 1 else "multiplayer", "starting_lineup": lineup,
		"eligible_content": setting.data.scenario}, catalog)


static func beside(fixture: Fixture, index: int, id: String, offset := Vector2(0, 38)) -> void:
	var record: Dictionary = fixture.run.get_node("World").buildings.snapshot(id)
	fixture.run.participants[index].actor.place(record.site.get_center() + offset)
	fixture.run.participants[index].repair_origin = fixture.run.participants[index].actor.position


static func quiet(fixture: Fixture) -> void:
	for participant in fixture.run.participants:
		participant.swing_ready = 100000
	for id in fixture.run.get_node("World").buildings.ids():
		fixture.run.weapons.set_building_deadline(id, 100000)


static func choose(fixture: Fixture, path: String, index := 0, id := "west_turret") -> RefCounted:
	var record: Dictionary = fixture.run.get_node("World").buildings.snapshot(id)
	return fixture.context.submit(fixture.command(&"buildings", &"choose", {"building_id": id, "path": path, "level": record.level}, null, index))
