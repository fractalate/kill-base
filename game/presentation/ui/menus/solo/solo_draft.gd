extends RefCounted

# Value-only selection state. It never resolves content or constructs a run.
var setting_id := ""
var map_id := ""
var defender_id := ""
var seed := 1
var enemy_fire_spread_to_defenders := false


func initialize(catalog: RefCounted) -> void:
	var defaults: Dictionary = catalog.default_request().snapshot()
	setting_id = defaults.setting_id
	map_id = defaults.map_id
	defender_id = defaults.starting_lineup[0].defender_id
	seed = defaults.seed
	enemy_fire_spread_to_defenders = defaults.modifiers.enemy_fire_spread_to_defenders


func select_setting(id: String, catalog: RefCounted) -> bool:
	if not _contains(catalog.setting_choices(), id):
		return false
	setting_id = id
	var maps: Array = catalog.map_choices(id)
	if not _contains(maps, map_id):
		map_id = maps[0].id if not maps.is_empty() else ""
	var defenders: Array = catalog.defender_choices(id)
	if not _contains(defenders, defender_id):
		defender_id = defenders[0].id if not defenders.is_empty() else ""
	return true


func select_map(id: String, catalog: RefCounted) -> bool:
	if not _contains(catalog.map_choices(setting_id), id):
		return false
	map_id = id
	return true


func select_defender(id: String, catalog: RefCounted) -> bool:
	if not _contains(catalog.defender_choices(setting_id), id):
		return false
	defender_id = id
	return true


func request(catalog: RefCounted) -> RefCounted:
	var values: Dictionary = catalog.default_request(false, seed).snapshot()
	values.modifiers.enemy_fire_spread_to_defenders = enemy_fire_spread_to_defenders
	values.setting_id = setting_id
	values.map_id = map_id
	values.eligible_content = catalog.record(setting_id).get("data", {}).get("scenario", {})
	values.starting_lineup = [{"slot": "solo.1", "defender_id": defender_id}]
	return catalog.Config.new(values)


func _contains(choices: Array, id: String) -> bool:
	return choices.any(func(choice): return choice.id == id)
