extends RefCounted

# Binds Defender-owned growth, equipment and solo contributions to one calculation set.
const StatSet := preload("res://gameplay/stats/stat_set.gd")
var stats: StatSet
var _profile_id: String
var _growth: Dictionary
var _level := 1
var _growth_source: StatSet.ModifierSource
var _solo_source: StatSet.ModifierSource
var _equipment := {}


func _init(profile_id: String, profile: Dictionary, play_mode: String) -> void:
	assert(not profile_id.is_empty())
	assert(StatSet.base_errors(profile.stats, StatSet.DEFENDER_STATS).is_empty())
	_profile_id = profile_id
	stats = StatSet.new(profile.stats, play_mode)
	_growth = profile.get("growth", {}).duplicate(true)
	assert(StatSet.stat_values_errors(_growth).is_empty())


func set_level(level: int) -> bool:
	if stats.closed or level < 1:
		return false
	var modifiers: Array = []
	for stat in _growth:
		var amount: float = _growth[stat] * (level - 1)
		if amount != 0:
			modifiers.append({"stat": stat, "op": "flat", "value": amount})
	if not StatSet.modifier_errors(modifiers).is_empty():
		return false
	if modifiers.is_empty():
		if _growth_source and not _growth_source.remove():
			return false
		_growth_source = null
	else:
		if _growth_source == null:
			_growth_source = stats.create_source("level growth")
		if _growth_source == null or not _growth_source.replace_modifiers(modifiers):
			return false
	_level = level
	return true


func set_equipment(slot: String, definition_id: String, level: int, modifiers: Array) -> bool:
	if stats.closed or slot.is_empty() or definition_id.is_empty() or level < 1 or not StatSet.modifier_errors(modifiers).is_empty():
		return false
	var source: StatSet.ModifierSource
	if _equipment.has(slot):
		source = _equipment[slot].source
	else:
		source = stats.create_source("equipment:" + slot)
	if source == null or not source.replace_modifiers(modifiers):
		return false
	_equipment[slot] = {"source": source, "id": definition_id, "level": level}
	return true


func remove_equipment(slot: String) -> bool:
	if not _equipment.has(slot) or not _equipment[slot].source.remove():
		return false
	_equipment.erase(slot)
	return true


func set_solo_modifiers(modifiers: Array) -> bool:
	if stats.closed or not StatSet.modifier_errors(modifiers).is_empty():
		return false
	if modifiers.is_empty():
		if _solo_source and not _solo_source.remove():
			return false
		_solo_source = null
		return true
	if _solo_source == null:
		_solo_source = stats.create_source("solo profile", {"solo_only": true})
	return _solo_source.replace_modifiers(modifiers) if _solo_source else false


func snapshot() -> Dictionary:
	if stats.closed:
		return {}
	var equipment := {}
	for slot in _equipment:
		var item: Dictionary = _equipment[slot]
		equipment[slot] = {"id": item.id, "level": item.level}
	return {"profile_id": _profile_id, "level": _level, "equipment": equipment}


func shutdown() -> void:
	_equipment.clear()
	_growth_source = null
	_solo_source = null
	stats.shutdown()
