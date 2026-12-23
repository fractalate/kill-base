extends "res://core/session/run_service.gd"

const Context := preload("res://core/session/run_context.gd")
const Status := preload("res://gameplay/status/definition.gd")
var _context: WeakRef
var _loadouts: RefCounted
var _weapons: RefCounted
var _statuses: RefCounted
var _participants: Array[WeakRef] = []
var _records := {}
var _closed := false


func _init(context: Context, loadouts: RefCounted, weapons: RefCounted, statuses: RefCounted, participants: Array) -> void:
	_context = weakref(context)
	_loadouts = loadouts
	_weapons = weapons
	_statuses = statuses
	for participant in participants:
		_participants.append(weakref(participant))


func claim(run_id: int) -> bool:
	var context: Context = _context.get_ref()
	if context == null or context.closed or context.id != run_id or _closed or _loadouts.owner_run_id != run_id or _weapons.owner_run_id != run_id or _statuses.owner_run_id != run_id or not super.claim(run_id):
		return false
	context.event_emitted.connect(_event)
	return true


func _revoke(key: String, record: Dictionary) -> void:
	_weapons.cancel_trigger(key)
	for handle in record.effects:
		handle.remove()
	if record.source:
		record.source.remove()


func _sync() -> void:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed:
		return
	var current := {}
	for reference in _participants:
		var participant: RefCounted = reference.get_ref()
		if participant == null or participant.stats.closed:
			continue
		for item: Dictionary in _loadouts.snapshot(participant.id).get("equipment", {}).values():
			if item.track != "gear" or not item.step.has("trigger"):
				continue
			var key := "gear:%d:%d" % [participant.id.serial, item.instance]
			current[key] = true
			var record: Dictionary = _records.get(key, {})
			if record.is_empty() or record.level != item.level:
				if not record.is_empty():
					_revoke(key, record)
					if _closed or context.closed:
						return
				_records[key] = {"participant": reference, "id": item.id, "instance": item.instance, "level": item.level,
					"trigger": item.step.trigger.duplicate(true), "count": record.get("count", 0), "ready": record.get("ready", 0), "effects": [], "source": null}
	for key in _records.keys():
		if not current.has(key):
			var record: Dictionary = _records[key]
			_records.erase(key)
			_revoke(key, record)


func _event(event: RefCounted) -> void:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed:
		return
	if event.kind == &"equipment_changed":
		_sync()
		return
	if event.kind != &"attack_completed":
		return
	var data: Dictionary = event.data
	for key in _records.keys():
		if _closed or context.closed or not _records.has(key):
			return
		var record: Dictionary = _records[key]
		record.effects = record.effects.filter(func(handle): return _statuses.has_effect(handle))
		var participant: RefCounted = record.participant.get_ref()
		if participant == null or not participant.active or participant.id.serial != data.participant_id:
			continue
		var ancestry: Array = data.values.get("trigger_ancestry", [])
		if key in ancestry or ancestry.size() >= record.trigger.max_depth:
			continue
		record.count += 1
		if record.count % record.trigger.every != 0 or context.clock.tick < record.ready:
			continue
		record.ready = context.clock.tick + record.trigger.cooldown_ticks
		var effect: Dictionary = record.trigger.effect
		var accepted := false
		if effect.kind == "repeat_attack":
			accepted = _weapons.repeat_attack(data, key, effect.delay_ticks, effect.factor, record.trigger.max_depth)
		else:
			if record.source == null:
				record.source = _statuses.create_source("attack", key)
			var result: Dictionary = _statuses.apply(record.source, participant.status_target, Status.from_snapshot(effect.definition))
			if result.accepted:
				record.effects.append(result.handle)
				accepted = true
		if accepted and not context.closed:
			context.emit_event(&"gear_triggered", {"participant_id": participant.id.serial, "gear_id": record.id,
				"instance": record.instance, "source_attack_id": data.attack_id, "trigger": key})


func read_model() -> Dictionary:
	var result := {}
	for key in _records:
		var record: Dictionary = _records[key]
		result[key] = {"id": record.id, "instance": record.instance, "level": record.level, "count": record.count, "ready": record.ready}
	return result


func shutdown() -> void:
	if _closed:
		return
	_closed = true
	var context: Context = _context.get_ref()
	if context and context.event_emitted.is_connected(_event):
		context.event_emitted.disconnect(_event)
	for key in _records:
		_revoke(key, _records[key])
	_records.clear()
	_participants.clear()
