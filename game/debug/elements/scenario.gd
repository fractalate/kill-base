extends RefCounted

const TITLE := "Fire and ice / Defender spread OFF"
const ACTION := "Next case (fire pit / Chill / contact spread)"


static func configuration(spread_to_defenders := false) -> RefCounted:
	var fixture := load("res://tests/support/run_fixture.gd")
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	var pit := load("res://debug/elements/fire_pit.tres")
	setting.id = "setting.elements_fixture"
	map.id = "map.elements_fixture"
	map.scene = load("res://debug/elements/map.tscn")
	map.encounters = fixture.encounters_for([])
	setting.data.maps = [map.id]
	setting.data.scenario.buildings.append(pit.id)
	var catalog: RefCounted = fixture.Catalog.new(["res://packs", "res://gameplay/pickups"],
		{"fixture/elements_setting.tres": setting, "fixture/elements_map.tres": map, "fixture/fire_pit.tres": pit})
	return fixture.resolve({"seed": 52, "setting_id": setting.id, "map_id": map.id, "run_type": "endless", "eligible_content": setting.data.scenario,
		"modifiers": {"allow_duplicate_defenders": false, "enemy_fire_spread_to_defenders": spread_to_defenders}}, catalog)


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves
	run.add_child(load("res://debug/elements/probe.tscn").instantiate())


static func available(run: Node) -> bool:
	return not run.defeated


static func perform(run: Node) -> void:
	if not run.has_meta("element_driver"):
		var probe: Node = run.get_node("ElementProbe")
		var driver: RefCounted = load("res://debug/elements/driver.gd").new(run, probe)
		assert(run.context.bind(&"element_demonstration", driver))
		run.set_meta("element_driver", driver)
	var driver: RefCounted = run.get_meta("element_driver")
	driver.request_next_case()
