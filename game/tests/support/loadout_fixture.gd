extends RefCounted

# Controlled authoring only. All validation, equipment mutation and combat are production.
const Fixture := preload("res://tests/support/run_fixture.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Equipment := preload("res://gameplay/equipment/definition.gd")


static func configuration(picks: Array = ["nao"], extra: Dictionary = {}, overrides: Dictionary = {}, encounters: Resource = null) -> Fixture.Config:
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.loadout_fixture"
	var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	map.id = "map.loadout_fixture"
	map.encounters = encounters if encounters else Fixture.encounters_for([])
	setting.data.maps = [map.id]
	var authored := {"fixture/setting.tres": setting, "fixture/map.tres": map}
	authored.merge(extra)
	var lineup: Array = []
	for pick in picks:
		lineup.append({"slot": "seat.%d" % (lineup.size() + 1), "defender_id": "defender." + pick})
	for resource in extra.values():
		if resource.kind in ["weapon", "gear"]:
			setting.data.scenario["weapons" if resource.kind == "weapon" else "gear"].append(resource.id)
		elif resource.kind == "enemy":
			setting.data.scenario.enemies.append(resource.id)
	var rosters: Array = extra.values().filter(func(resource): return resource.kind == "roster")
	if not rosters.is_empty():
		setting.data.scenario.rosters = []
		setting.data.scenario.defenders = []
		for roster in rosters:
			setting.data.scenario.rosters.append(roster.id)
			setting.data.scenario.defenders.append_array(roster.data.defenders)
	var catalog := Catalog.new(["res://packs", "res://gameplay/pickups"], authored)
	var values := {"seed": 57, "setting_id": setting.id, "map_id": map.id, "run_type": "endless",
		"play_mode": "multiplayer" if picks.size() > 1 else "solo", "starting_lineup": lineup,
		"difficulty_count": picks.size(), "eligible_content": setting.data.scenario,
		"modifiers": {"allow_duplicate_defenders": true, "enemy_fire_spread_to_defenders": false}}
	values.merge(overrides, true)
	return Fixture.resolve(values, catalog)


static func request(fixture: Fixture, operation: StringName, id: String, index := 0) -> RefCounted:
	var participant: RefCounted = fixture.run.participants[index]
	var model: Dictionary = fixture.run.loadouts.snapshot(participant.id)
	var item: Dictionary = model.equipment.get(id, {})
	return fixture.command(&"loadouts", operation, {"id": id, "revision": model.revision, "stat_revision": model.stat_revision,
		"from_level": item.get("level", 0), "instance": item.get("instance", 0)}, null, index)


static func apply(fixture: Fixture, operation: StringName, id: String, index := 0) -> RefCounted:
	return fixture.context.submit(request(fixture, operation, id, index))
