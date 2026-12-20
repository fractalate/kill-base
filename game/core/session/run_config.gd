extends RefCounted

const Values := preload("res://core/session/values.gd")
const POOLS := ["rosters", "defenders", "weapons", "gear", "enemies", "buildings"]

# Copy on entry and read. Backing fields are private by convention in GDScript.
var _data: Dictionary
var setting_id: String:
	get: return _data.get("setting_id", "")
var map_id: String:
	get: return _data.get("map_id", "")
var seed: int:
	get: return _data.get("seed", 0)
var eligible_content: Dictionary:
	get: return _data.get("eligible_content", {}).duplicate(true)
var resolved_content: Dictionary:
	get: return _data.get("resolved_content", {}).duplicate(true)
var modifiers: Dictionary:
	get: return _data.get("modifiers", {}).duplicate(true)
var play_mode: String:
	get: return _data.get("play_mode", "")
var run_type: String:
	get: return _data.get("run_type", "")
var difficulty_count: int:
	get: return _data.get("difficulty_count", 0)
var starting_lineup: Array:
	get: return _data.get("starting_lineup", []).duplicate(true)


func _init(data: Dictionary) -> void:
	_data = data.duplicate(true)


func snapshot() -> Dictionary:
	return _data.duplicate(true)


func errors() -> PackedStringArray:
	var problems := PackedStringArray()
	if not Values.valid(_data):
		problems.append("RunConfig must contain only finite values, never live objects")
	if _data.get("play_mode") not in ["solo", "multiplayer"]:
		problems.append("play_mode must be solo or multiplayer")
	if _data.get("run_type") not in ["stage", "endless"]:
		problems.append("run_type must be stage or endless")
	for field in ["setting_id", "map_id", "game_version"]:
		if not _data.get(field) is String or _data[field].is_empty():
			problems.append(field + " must be a nonempty ID/version")
	if not _data.get("seed") is int:
		problems.append("seed must be an integer")
	if not _data.get("difficulty_count") is int or difficulty_count < 1:
		problems.append("difficulty_count must be a positive integer independent of lineup size")
	if not _data.get("modifiers") is Dictionary:
		problems.append("modifiers must be an explicit dictionary")
		return problems
	for flag in ["allow_duplicate_defenders", "enemy_fire_spread_to_defenders"]:
		if _data.modifiers.has(flag) and not _data.modifiers[flag] is bool:
			problems.append("modifiers." + flag + " must be boolean")
	var pools: Variant = _data.get("eligible_content")
	if not pools is Dictionary:
		problems.append("eligible_content must explicitly list every pool")
		return problems
	for pool in POOLS:
		if not pools.get(pool) is Array:
			problems.append("eligible_content." + pool + " must be an explicit ID array (possibly empty)")
			continue
		var seen := {}
		for id in pools[pool]:
			if not id is String or id.is_empty() or seen.has(id):
				problems.append("eligible_content." + pool + " contains an invalid or duplicate ID")
			seen[id] = true
	var lineup: Variant = _data.get("starting_lineup")
	if not lineup is Array or lineup.is_empty():
		problems.append("starting_lineup must be a nonempty array")
		return problems
	if play_mode == "solo" and lineup.size() != 1:
		problems.append("solo requires exactly one starting participant")
	var slots := {}
	var picks := {}
	for entry in lineup:
		if not entry is Dictionary or not entry.get("slot") is String or entry.slot.is_empty() or not entry.get("defender_id") is String:
			problems.append("each starting participant needs a slot and defender_id")
			continue
		if slots.has(entry.slot):
			problems.append("starting_lineup has duplicate slot " + entry.slot)
		slots[entry.slot] = true
		if not pools.get("defenders") is Array or entry.defender_id not in pools.defenders:
			problems.append("starting Defender is outside eligible_content.defenders: " + entry.defender_id)
		if picks.has(entry.defender_id) and not _data.modifiers.get("allow_duplicate_defenders", false):
			problems.append("duplicate Defenders require allow_duplicate_defenders")
		picks[entry.defender_id] = true
	return problems
