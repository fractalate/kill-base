extends RefCounted

# Authored placement IDs are identity. Rectangles are only a spatial index.
var _records := {}
var _sites := {}


func register(id: String, site: Rect2, definition: Dictionary) -> void:
	assert(not _records.has(id) and not _sites.has(site))
	_sites[site] = id
	_records[id] = {"id": id, "site": site, "hp": definition.hp, "maximum": definition.hp,
		"lifecycle": "operational", "level": 1, "path": "base", "pending": {},
		"effect": {"max_hp": definition.hp, "functions": definition.functions.duplicate(), "gun": definition.get("gun", {}).duplicate(true)},
		"definition": definition.duplicate(true)}


func id_at(site: Rect2) -> String:
	return _sites.get(site, "")


func ids() -> Array:
	return _records.keys()


func snapshot(id: String) -> Dictionary:
	return _records.get(id, {}).duplicate(true)


func health_at(site: Rect2) -> int:
	return _records[_sites[site]].hp


func maximum_at(site: Rect2) -> int:
	return _records[_sites[site]].maximum


func operational(id: String) -> bool:
	return _records.has(id) and _records[id].lifecycle == "operational"


func health_by_site() -> Dictionary:
	var result := {}
	for record in _records.values():
		result[record.site] = record.hp
	return result


func set_functions(id: String, tags: Array) -> bool:
	if not _records.has(id) or tags.any(func(tag): return not tag is String or tag.is_empty() or tags.count(tag) > 1):
		return false
	_records[id].effect.functions = tags.duplicate()
	return true


func set_health(id: String, value: int) -> void:
	var record: Dictionary = _records[id]
	record.hp = clampi(value, 0, record.maximum)
	if record.hp == 0:
		record.lifecycle = "destroyed"
	elif record.hp == record.maximum:
		record.lifecycle = "operational"
	elif record.lifecycle != "operational":
		record.lifecycle = "reconstructing"


func set_maximum(id: String, value: int) -> void:
	var record: Dictionary = _records[id]
	record.maximum = maxi(1, value)
	# Match HealthState's absolute HP clamp; stat changes never solidify rubble.
	record.hp = mini(record.hp, record.maximum if operational(id) else maxi(0, record.maximum - 1))
	if record.hp == 0:
		record.lifecycle = "destroyed"


func next_upgrade(id: String) -> Dictionary:
	var record: Dictionary = _records[id]
	var steps: Array = record.definition.get("upgrades", [])
	return steps[record.level - 1].duplicate(true) if record.pending.is_empty() and record.level <= steps.size() else {}


func apply_upgrade(id: String, step: Dictionary) -> void:
	var record: Dictionary = _records[id]
	record.level += 1
	if step.paths.has(record.path):
		_apply_path(record, record.path, step.paths[record.path])
	elif step.paths.size() == 1:
		var path: String = step.paths.keys()[0]
		_apply_path(record, path, step.paths[path])
	else:
		record.pending = step.paths.duplicate(true)


func choose(id: String, path: String) -> bool:
	if not _records.has(id) or not _records[id].pending.has(path):
		return false
	var record: Dictionary = _records[id]
	_apply_path(record, path, record.pending[path])
	record.pending = {}
	return true


func _apply_path(record: Dictionary, path: String, effect: Dictionary) -> void:
	record.path = path
	record.effect = effect.duplicate(true)
