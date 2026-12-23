extends "res://core/session/run_service.gd"

# One run owns all equipment instances. Authored content and returned models are values.
const Equipment := preload("res://gameplay/equipment/definition.gd")
const Weapon := preload("res://gameplay/equipment/melee_weapon.gd")
const Ids := preload("res://core/session/ids.gd")
const Stats := preload("res://gameplay/stats/stat_set.gd")
var _context: WeakRef
var _participants := {}
var _definitions := {}
var _closed := false
var _busy := false


func _init(context: RefCounted, participants: Array) -> void:
	_context = weakref(context)
	var config: Dictionary = context.config.snapshot()
	for track in ["weapons", "gear"]:
		for id in config.eligible_content[track]:
			var record: Dictionary = config.resolved_content.records[id]
			assert(Equipment.errors(record.kind, record.data).is_empty())
			_definitions[id] = {"track": track, "data": record.data.duplicate(true)}
	for participant in participants:
		var record := {"participant": weakref(participant), "revision": 0, "next_instance": 0, "items": {}}
		_participants[participant.id.serial] = record
		participant.loadouts = weakref(self)
		var starter: String = participant.definition.weapon
		# Start uses the same contribution/instance commit as later acquisition.
		var equipped := _commit(record, starter, 1)
		assert(equipped)


func _record(id: Ids.ParticipantId) -> Dictionary:
	var context: RefCounted = _context.get_ref()
	if _closed or context == null or context.closed or not context.has_participant(id):
		return {}
	return _participants.get(id.serial, {})


func preview(id: Ids.ParticipantId, definition_id: String) -> Dictionary:
	var record := _record(id)
	if record.is_empty():
		return {"accepted": false, "code": "unknown_participant"}
	if _busy:
		return {"accepted": false, "code": "loadout_busy"}
	if not _definitions.has(definition_id):
		return {"accepted": false, "code": "ineligible_equipment"}
	var participant: RefCounted = record.participant.get_ref()
	if participant == null or not participant.connected or participant.stats.closed or participant.stats.permanent_frozen:
		return {"accepted": false, "code": "participant_frozen"}
	var definition: Dictionary = _definitions[definition_id]
	var previous: Dictionary = record.items.get(definition_id, {})
	var level: int = previous.get("level", 0)
	if level == definition.data.maximum_level:
		return {"accepted": false, "code": "maximum_level"}
	if level == 0 and _used(record, definition.track) >= int(participant.stats.value(_capacity_stat(definition.track))):
		return {"accepted": false, "code": "slots_full"}
	var before: Dictionary = definition.data.steps[level - 1] if level else {}
	var after: Dictionary = definition.data.steps[level]
	return {"accepted": true, "code": "accepted", "id": definition_id, "track": definition.track,
		"operation": "upgrade" if level else "acquire", "from_level": level, "to_level": level + 1,
		"maximum_level": definition.data.maximum_level, "revision": record.revision,
		"stat_revision": participant.stats.snapshot().revision,
		"instance": previous.get("instance", 0), "before": before.duplicate(true),
		"after": after.duplicate(true), "effects": Equipment.describe(before, after),
		"stats": participant.stats.preview_modifiers(previous.get("source"), after.modifiers)}


func execute(command: Command) -> Result:
	if _closed:
		return Result.new(false, &"run_closed")
	if _busy:
		return Result.new(false, &"loadout_busy")
	if command.operation not in [&"acquire", &"upgrade", &"remove"]:
		return Result.new(false, &"unsupported_operation")
	var p := command.payload
	if command.entity_id != null or command.attack_id != null or p.size() != 5 or not p.get("id") is String or not p.get("revision") is int or not p.get("from_level") is int or not p.get("instance") is int or not p.get("stat_revision") is int:
		return Result.new(false, &"invalid_equipment_request")
	var record := _record(command.participant_id)
	if record.is_empty():
		return Result.new(false, &"unknown_participant")
	if p.revision != record.revision:
		return Result.new(false, &"stale_loadout")
	var previous: Dictionary = record.items.get(p.id, {})
	if p.from_level != previous.get("level", 0) or p.instance != previous.get("instance", 0):
		return Result.new(false, &"stale_equipment")
	var participant: RefCounted = record.participant.get_ref()
	if participant == null or not participant.connected or participant.stats.closed or participant.stats.permanent_frozen:
		return Result.new(false, &"participant_frozen")
	if p.stat_revision != participant.stats.snapshot().revision:
		return Result.new(false, &"stale_stats")
	if command.operation == &"remove":
		if previous.is_empty():
			return Result.new(false, &"equipment_not_owned")
		var result := _remove(record, p.id)
		_emit_change(command.participant_id, command.operation, p.id, 0)
		return result
	var offer := preview(command.participant_id, p.id)
	if not offer.accepted:
		return Result.new(false, StringName(offer.code))
	if command.operation != StringName(offer.operation):
		return Result.new(false, &"equipment_already_owned" if command.operation == &"acquire" else &"equipment_not_owned")
	if not _commit(record, p.id, offer.to_level):
		return Result.new(false, &"equipment_source_rejected")
	_emit_change(command.participant_id, command.operation, p.id, offer.to_level)
	return Result.new(true, &"accepted", offer)


func _emit_change(participant: Ids.ParticipantId, operation: StringName, id: String, level: int) -> void:
	var context: RefCounted = _context.get_ref()
	if not _closed and context and not context.closed:
		context.emit_event(&"equipment_changed", {"participant_id": participant.serial,
			"operation": operation, "id": id, "level": level})


func _commit(record: Dictionary, id: String, level: int) -> bool:
	var participant: RefCounted = record.participant.get_ref()
	var definition: Dictionary = _definitions[id]
	var step: Dictionary = definition.data.steps[level - 1]
	# Validation precedes every write, including source issuance/revision counters.
	if participant == null or participant.stats.closed or participant.stats.permanent_frozen:
		return false
	var base: Dictionary = participant.stats.snapshot().values
	for modifier in step.modifiers:
		if not base.has(modifier.stat):
			return false
	var previous: Dictionary = record.items.get(id, {})
	var source: Stats.ModifierSource = previous.get("source")
	var instance: int = previous.get("instance", record.next_instance + 1)
	var item := {"id": id, "level": level, "instance": instance, "source": source}
	_busy = true
	# Observers of the one stat notification see the committed level and revision.
	record.items[id] = item
	record.revision += 1
	if previous.is_empty():
		record.next_instance = instance
	if step.modifiers.is_empty():
		if source:
			source.remove()
		source = null
	elif source:
		var replaced := source.replace_modifiers(step.modifiers)
		assert(replaced)
	else:
		source = participant.stats.create_source("equipment:%d" % instance, {}, step.modifiers)
	item.source = source
	_busy = false
	# Reentrant shutdown may already have closed stats and cleared equipment.
	if _closed:
		if source:
			source.remove()
		return true
	assert(source != null or step.modifiers.is_empty())
	return true


func _remove(record: Dictionary, id: String) -> Result:
	var item: Dictionary = record.items[id]
	_busy = true
	record.items.erase(id)
	record.revision += 1
	var removed: bool = item.source.remove() if item.source else true
	_busy = false
	assert(removed)
	return Result.new(true, &"accepted", {"id": id, "from_level": item.level, "instance": item.instance})


func _capacity_stat(track: String) -> String:
	return "weapon_slots" if track == "weapons" else "gear_slots"


func _used(record: Dictionary, track: String) -> int:
	var count := 0
	for id in record.items:
		if _definitions[id].track == track:
			count += 1
	return count


func snapshot(id: Ids.ParticipantId) -> Dictionary:
	var record := _record(id)
	if record.is_empty():
		return {}
	var participant: RefCounted = record.participant.get_ref()
	if participant == null or participant.stats.closed:
		return {}
	var result := {"revision": record.revision, "stat_revision": participant.stats.snapshot().revision, "equipment": {}, "tracks": {}, "capacity_policy": "retain_over_capacity_block_acquisition"}
	for track in ["weapons", "gear"]:
		var capacity := int(participant.stats.value(_capacity_stat(track)))
		var used := _used(record, track)
		result.tracks[track] = {"capacity": capacity, "used": used, "over_capacity": maxi(0, used - capacity)}
	for equipment_id in record.items:
		var item: Dictionary = record.items[equipment_id]
		var definition: Dictionary = _definitions[equipment_id]
		result.equipment[equipment_id] = {"id": equipment_id, "instance": item.instance, "level": item.level,
			"maximum_level": definition.data.maximum_level, "track": definition.track,
			"step": definition.data.steps[item.level - 1].duplicate(true)}
	return result


func candidates(id: Ids.ParticipantId) -> Array[Dictionary]:
	# Deterministic eligibility projection only. No random offers or entitlement spending.
	var result: Array[Dictionary] = []
	for equipment_id in _definitions:
		var offer := preview(id, equipment_id)
		if offer.accepted:
			result.append(offer)
	return result


func starter_weapon(id: Ids.ParticipantId) -> Weapon:
	var record := _record(id)
	if record.is_empty():
		return null
	var participant: RefCounted = record.participant.get_ref()
	var starter: String = participant.definition.weapon
	if not record.items.has(starter):
		return null
	var definition: Dictionary = _definitions[starter].data
	var step: Dictionary = definition.steps[record.items[starter].level - 1]
	var weapon := Weapon.new()
	weapon.id = starter
	weapon.kind = "weapon"
	weapon.sprite = definition.sprite
	weapon.maximum_level = 1
	weapon.steps.assign([step.duplicate(true)])
	return weapon # Detached consumer projection, never another writable level store.


func weapons(id: Ids.ParticipantId) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var model := snapshot(id)
	for item: Dictionary in model.get("equipment", {}).values():
		if item.track == "weapons":
			var view := item.duplicate(true)
			view.sprite = _definitions[item.id].data.sprite
			result.append(view)
	return result


func read_model() -> Dictionary:
	var result := {}
	for record in _participants.values():
		var participant: RefCounted = record.participant.get_ref()
		if participant:
			result[participant.slot] = snapshot(participant.id)
	return result


func shutdown() -> void:
	if _closed:
		return
	_closed = true
	var records := _participants.values()
	_participants.clear()
	for record in records:
		var items: Array = record.items.values()
		record.items.clear()
		for item in items:
			if item.source:
				item.source.remove()
	_definitions.clear()
