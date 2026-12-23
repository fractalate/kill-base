extends "res://core/session/run_service.gd"

const Definition := preload("res://gameplay/status/definition.gd")
const Stats := preload("res://gameplay/stats/stat_set.gd")
const Context := preload("res://core/session/run_context.gd")

class Handle extends RefCounted:
	var _runtime: WeakRef
	var _serial: int
	var _domain: String

	func remove() -> bool:
		var runtime: RefCounted = _runtime.get_ref() if _runtime else null
		return runtime.revoke(self) if runtime else false

var _context: WeakRef
var _closed := false
# StatSet.changed can call back into teardown. Close admission during every mutation.
var _mutating := false
var _pending_retirements: Array[Handle] = []
var _next := 0
var _targets := {}
var _sources := {}
var _groups := {}


func _init(context: Context) -> void:
	_context = weakref(context)


func claim(run_id: int) -> bool:
	var context: Context = _context.get_ref()
	return context != null and context.id == run_id and not _closed and super.claim(run_id)


func _lifetime_open() -> bool:
	var context: Context = _context.get_ref()
	return not _closed and context != null and not context.closed and _owner_run_id == context.id


func _available() -> bool:
	return _lifetime_open() and not _mutating


func _finish_mutation() -> void:
	_mutating = false
	# Physical removal may occur inside StatSet.changed. Defer that retirement until
	# the current transaction commits, rather than dropping its one tree-exit callback.
	var pending := _pending_retirements
	_pending_retirements = []
	for handle in pending:
		if handle._domain == "target":
			retire_target(handle)
		else:
			retire_source(handle)


func _handle(domain: String) -> Handle:
	_next += 1
	var handle := Handle.new()
	handle._runtime = weakref(self)
	handle._serial = _next
	handle._domain = domain
	return handle


func _owns(handle: Handle, domain: String, records: Dictionary) -> bool:
	return handle != null and handle._runtime != null and handle._runtime.get_ref() == self and handle._domain == domain and records.has(handle._serial) and records[handle._serial].handle == handle


func register_target(identity: RefCounted, kind: String, stats: Stats = null) -> Handle:
	if not _available() or kind not in ["defender", "enemy", "building"] or (stats != null and stats.closed):
		return null
	var context: Context = _context.get_ref()
	if (kind == "defender" and not identity is Context.Ids.ParticipantId) or (kind != "defender" and not identity is Context.Ids.EntityId):
		return null
	if not (context.has_participant(identity) if kind == "defender" else context.has_entity(identity)):
		return null
	for target in _targets.values():
		if target.identity.same(identity) or (stats != null and target.stats != null and target.stats.get_ref() == stats):
			return null
	var handle := _handle("target")
	_targets[handle._serial] = {"handle": handle, "identity": identity, "kind": kind,
		"stats": weakref(stats) if stats else null}
	return handle


func create_source(kind: String, label: String) -> Handle:
	if not _available() or kind not in ["pickup", "building", "attack", "fixture"] or label.is_empty():
		return null
	var handle := _handle("source")
	_sources[handle._serial] = {"handle": handle, "kind": kind, "label": label}
	return handle


func _key(target: Handle, definition: Dictionary) -> String:
	if definition.defender_stat_bonus:
		return "%d:defender_stat:%s" % [target._serial, definition.modifiers[0].stat]
	return "%d:status:%s" % [target._serial, definition.stack_group]


func _compatible(a: Dictionary, b: Dictionary) -> bool:
	# Same group cannot smuggle in different limits or removal/strength policies.
	for field in ["stack_policy", "max_stacks", "max_duration_ticks", "overflow_policy",
		"differing_strength_policy", "source_retirement", "revocation_policy", "blocked_capabilities", "defender_stat_bonus"]:
		if a[field] != b[field]:
			return false
	if a.stack_policy == "duration":
		return a.modifiers == b.modifiers
	if a.stack_policy == "strength_duration" and not a.defender_stat_bonus:
		if a.modifiers.size() != b.modifiers.size():
			return false
		for i in a.modifiers.size():
			if a.modifiers[i].stat != b.modifiers[i].stat or a.modifiers[i].op != b.modifiers[i].op:
				return false
	return true


func apply(source: Handle, target: Handle, definition: Definition) -> Dictionary:
	if not _available():
		return {"accepted": false, "code": "status_closed_or_busy"}
	if not _owns(source, "source", _sources) or not _owns(target, "target", _targets):
		return {"accepted": false, "code": "invalid_handle"}
	if definition == null:
		return {"accepted": false, "code": "invalid_definition", "errors": ["definition is required"]}
	var errors := definition.errors()
	if not errors.is_empty():
		return {"accepted": false, "code": "invalid_definition", "errors": errors}
	var data := definition.snapshot()
	var recipient: Dictionary = _targets[target._serial]
	if recipient.kind not in data.target_kinds or _sources[source._serial].kind not in data.source_kinds:
		return {"accepted": false, "code": "ineligible"}
	var stats: Stats = recipient.stats.get_ref() if recipient.stats else null
	if not data.modifiers.is_empty():
		if stats == null or stats.closed:
			return {"accepted": false, "code": "missing_stats"}
		for modifier in data.modifiers:
			if not stats.snapshot().values.has(modifier.stat):
				return {"accepted": false, "code": "unsupported_stat"}
	var key := _key(target, data)
	var group: Dictionary = _groups.get(key, {})
	if not group.is_empty() and not _compatible(group.definition, data):
		return {"accepted": false, "code": "incompatible_stack"}
	var count: int = group.entries.size() if not group.is_empty() else 0
	if data.max_stacks != -1 and count >= data.max_stacks:
		return {"accepted": false, "code": "stack_overflow"}
	var context: Context = _context.get_ref()
	var expiry: int = context.clock.tick + data.duration_ticks
	if count > 0 and data.stack_policy != "independent":
		expiry = maxi(context.clock.tick, group.expiry) + data.duration_ticks
	if expiry - context.clock.tick > data.max_duration_ticks:
		return {"accepted": false, "code": "duration_overflow"}
	var proposed: Array = data.modifiers.duplicate(true)
	if count > 0 and data.stack_policy == "strength_duration":
		proposed = group.modifiers.duplicate(true)
		for incoming in data.modifiers:
			var index := -1
			for i in proposed.size():
				if proposed[i].stat == incoming.stat and proposed[i].op == incoming.op:
					index = i
					break
			if index >= 0:
				proposed[index].value += incoming.value
			else:
				proposed.append(incoming.duplicate(true))
		if not Stats.modifier_errors(proposed).is_empty():
			return {"accepted": false, "code": "strength_overflow"}
	var source_owner := "status:%d:%d" % [_owner_run_id, _next + 1]
	if stats != null and stats.snapshot().sources.any(func(existing): return existing.owner == source_owner):
		return {"accepted": false, "code": "stat_source_conflict"}
	_mutating = true
	var handle := _handle("status")
	var entry := {"handle": handle, "source": source._serial, "definition_id": data.id,
		"expiry": expiry, "modifiers": data.modifiers.duplicate(true),
		"source_kind": _sources[source._serial].kind, "source_label": _sources[source._serial].label, "modifier_source": null}
	if group.is_empty():
		group = {"target": target._serial, "definition": data, "entries": [], "expiry": expiry,
			"modifiers": proposed, "modifier_source": null}
		_groups[key] = group
	group.entries.append(entry)
	group.expiry = expiry
	group.modifiers = proposed
	if stats != null and not data.modifiers.is_empty():
		var stat_source: Stats.ModifierSource
		if data.stack_policy == "independent" or group.modifier_source == null:
			stat_source = stats.create_source(source_owner, {"temporary": true})
			# Creation emits changed before returning its handle. A subscriber can remove
			# the actor/StatSet or shut down the run here, so release that local handle too.
			if _closed or stats.closed or stat_source == null:
				if stat_source:
					stat_source.remove()
				if _groups.has(key):
					_remove_group(key)
				_finish_mutation()
				return {"accepted": false, "code": "target_unavailable"}
			if data.stack_policy == "independent":
				entry.modifier_source = stat_source
			else:
				group.modifier_source = stat_source
		else:
			stat_source = group.modifier_source
		if not stat_source.replace_modifiers(proposed):
			if _groups.has(key):
				_remove_group(key)
			_finish_mutation()
			return {"accepted": false, "code": "target_unavailable"}
	_finish_mutation()
	return {"accepted": not _closed, "code": "applied" if not _closed else "status_closed_or_busy", "handle": handle}


func allows(target: Handle, capability: String) -> bool:
	if _closed or not _owns(target, "target", _targets) or capability not in Definition.CAPABILITIES:
		return false
	for group in _groups.values():
		if group.target == target._serial and capability in group.definition.blocked_capabilities:
			return false
	return true


func _remove_group(key: String) -> void:
	var group: Dictionary = _groups[key]
	_groups.erase(key) # Observers must see the committed removal before StatSet.changed.
	if group.modifier_source:
		group.modifier_source.remove()
	for entry in group.entries:
		if entry.modifier_source:
			entry.modifier_source.remove()


func has_effect(handle: Handle) -> bool:
	if not _lifetime_open() or handle == null or handle._runtime == null or handle._runtime.get_ref() != self or handle._domain != "status":
		return false
	for group: Dictionary in _groups.values():
		if group.entries.any(func(entry): return entry.handle == handle):
			return true
	return false


func revoke(handle: Handle) -> bool:
	if not _available() or handle == null or handle._runtime == null or handle._runtime.get_ref() != self or handle._domain != "status":
		return false
	for key in _groups.keys():
		var group: Dictionary = _groups[key]
		for entry in group.entries:
			if entry.handle == handle:
				_mutating = true
				if group.definition.stack_policy == "independent":
					group.entries.erase(entry)
					if group.entries.is_empty():
						_groups.erase(key)
					if entry.modifier_source:
						entry.modifier_source.remove()
				else:
					# Explicit contract: revocation of any combined contribution revokes its group.
					_remove_group(key)
				_finish_mutation()
				return true
	return false


func retire_source(source: Handle) -> bool:
	if not _lifetime_open() or not _owns(source, "source", _sources) or source in _pending_retirements:
		return false
	if _mutating:
		_pending_retirements.append(source)
		return true
	_mutating = true
	_sources.erase(source._serial)
	for key in _groups.keys():
		if _closed:
			break
		var group: Dictionary = _groups[key]
		if group.definition.source_retirement == "revoke_group" and group.entries.any(func(e): return e.source == source._serial):
			_remove_group(key)
	_finish_mutation()
	return true


func retire_target(target: Handle) -> bool:
	if not _lifetime_open() or not _owns(target, "target", _targets) or target in _pending_retirements:
		return false
	if _mutating:
		_pending_retirements.append(target)
		return true
	_mutating = true
	_targets.erase(target._serial)
	for key in _groups.keys():
		if _closed:
			break
		if _groups[key].target == target._serial:
			_remove_group(key)
	_finish_mutation()
	return true


func advance_phase(phase: StringName, tick: int, _delta: float) -> void:
	if phase != &"expiry" or not _available():
		return
	_mutating = true
	for key in _groups.keys():
		if _closed:
			break
		var group: Dictionary = _groups[key]
		if group.definition.stack_policy != "independent":
			if tick >= group.expiry:
				_remove_group(key)
		else:
			for entry in group.entries.duplicate():
				if tick >= entry.expiry:
					group.entries.erase(entry)
					if entry.modifier_source:
						entry.modifier_source.remove()
					if _closed:
						break
			if group.entries.is_empty():
				_groups.erase(key)
	_finish_mutation()


func read_model() -> Dictionary:
	var context: Context = _context.get_ref()
	if _closed or context == null:
		return {}
	var groups: Array[Dictionary] = []
	for group in _groups.values():
		var entries: Array[Dictionary] = []
		for entry in group.entries:
			var expiry: int = entry.expiry if group.definition.stack_policy == "independent" else group.expiry
			entries.append({"id": entry.handle._serial, "source_id": entry.source,
				"definition_id": entry.definition_id, "source_kind": entry.source_kind, "source_label": entry.source_label,
				"modifiers": entry.modifiers.duplicate(true), "expiry_tick": expiry,
				"remaining_ticks": maxi(0, expiry - context.clock.tick)})
		groups.append({"target_id": group.target, "definition": group.definition.duplicate(true),
			"modifiers": group.modifiers.duplicate(true) if group.definition.stack_policy != "independent" else [], "entries": entries})
	var targets: Array[Dictionary] = []
	for target in _targets.values():
		var capabilities := {}
		for capability in Definition.CAPABILITIES:
			capabilities[capability] = allows(target.handle, capability)
		targets.append({"id": target.handle._serial, "kind": target.kind, "identity": target.identity.serial,
			"capabilities": capabilities})
	return {"run_id": _owner_run_id, "tick": context.clock.tick, "groups": groups, "targets": targets}


func shutdown() -> void:
	if _closed:
		return
	_closed = true
	_pending_retirements.clear()
	for key in _groups.keys():
		_remove_group(key)
	_targets.clear()
	_sources.clear()
