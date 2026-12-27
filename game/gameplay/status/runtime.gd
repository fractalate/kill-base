extends "res://core/session/run_service.gd"

const Definition := preload("res://gameplay/status/definition.gd")
const Stats := preload("res://gameplay/stats/stat_set.gd")
const Context := preload("res://core/session/run_context.gd")
const Damage := preload("res://gameplay/combat/damage_calculator.gd")
const Application := preload("res://gameplay/status/application_rule.gd")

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
var _combat: RefCounted
var _cooldowns := {}
var _producers := {}
var _periodic_due: Array[Dictionary] = []
var _retired_packets: Array[RefCounted] = []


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
		"stats": weakref(stats) if stats else null, "entity": identity if kind != "defender" else null}
	return handle


func create_source(kind: String, label: String, entity: RefCounted = null, owner: RefCounted = null, stats: Dictionary = {}) -> Handle:
	if not _available() or kind not in ["pickup", "building", "attack", "fixture"] or label.is_empty():
		return null
	var context: Context = _context.get_ref()
	if entity != null and (not context.has_entity(entity) or (owner != null and not context.has_participant(owner)) or not Damage.stats_errors(stats, ["power", "mind", "luck"]).is_empty()):
		return null
	var handle := _handle("source")
	_sources[handle._serial] = {"handle": handle, "kind": kind, "label": label, "entity": entity, "owner": owner, "stats": stats.duplicate(true)}
	return handle


func _key(target: Handle, definition: Dictionary) -> String:
	if definition.defender_stat_bonus:
		return "%d:defender_stat:%s" % [target._serial, definition.modifiers[0].stat]
	return "%d:status:%s" % [target._serial, definition.stack_group]


func _compatible(a: Dictionary, b: Dictionary) -> bool:
	# Same group cannot smuggle in different limits or removal/strength policies.
	for field in ["stack_policy", "max_stacks", "max_duration_ticks", "overflow_policy",
		"differing_strength_policy", "source_retirement", "revocation_policy", "blocked_capabilities", "defender_stat_bonus", "behavior", "freeze_capabilities"]:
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


func _admission(source: Handle, target: Handle, definition: Definition) -> Dictionary:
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
	if data.behavior == "chill" and has_behavior(target, "freeze"):
		return {"accepted": false, "code": "frozen"}
	if data.behavior == "burning" and (_combat == null or recipient.entity == null or _sources[source._serial].entity == null or not _context.get_ref().has_entity(_sources[source._serial].entity)):
		return {"accepted": false, "code": "missing_combat_binding"}
	if data.behavior != "generic" and _combat != null and recipient.entity != null and not _combat.is_living(recipient.entity):
		return {"accepted": false, "code": "target_unavailable"}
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
	return {"accepted": true, "code": "eligible", "data": data, "stats": stats,
		"key": key, "group": group, "expiry": expiry, "proposed": proposed, "source_owner": source_owner}


func apply(source: Handle, target: Handle, definition: Definition) -> Dictionary:
	var admission := _admission(source, target, definition)
	if not admission.accepted:
		return admission
	var data: Dictionary = admission.data
	var stats: Stats = admission.stats
	var key: String = admission.key
	var group: Dictionary = admission.group
	var expiry: int = admission.expiry
	var proposed: Array = admission.proposed
	var source_owner: String = admission.source_owner
	var packet: RefCounted
	if data.behavior == "burning":
		var producer: Dictionary = _sources[source._serial]
		packet = _combat.form_attack(producer.entity, producer.owner, [{"kind": "fire", "amount": data.periodic_damage}], 0.0, producer.stats, 0.0)
		if packet == null:
			return {"accepted": false, "code": "unavailable_producer"}
	_mutating = true
	var handle := _handle("status")
	var entry := {"handle": handle, "source": source._serial, "definition_id": data.id,
		"expiry": expiry, "modifiers": data.modifiers.duplicate(true),
		"source_kind": _sources[source._serial].kind, "source_label": _sources[source._serial].label, "modifier_source": null, "packet": packet,
		"data": data, "next_periodic": expiry - data.duration_ticks + data.periodic_interval_ticks}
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
	if not _closed and data.behavior == "chill":
		_transform_chill(source, target, data)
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
		_release_entry(entry)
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
					_release_entry(entry)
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
	_clear_cooldowns(source._serial, "source")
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
	var recipient: Dictionary = _targets[target._serial]
	if recipient.has("spread_source"):
		_pending_retirements.append(recipient.spread_source)
	_targets.erase(target._serial)
	_clear_cooldowns(target._serial, "target")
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
		for entry in group.entries:
			if entry.packet and tick >= entry.next_periodic and tick <= entry.expiry:
				_periodic_due.append({"packet": entry.packet, "target": _targets[group.target].entity,
					"effect": entry.definition_id, "target_id": group.target})
				entry.next_periodic += entry.data.periodic_interval_ticks
		if group.definition.stack_policy != "independent":
			if tick >= group.expiry:
				_remove_group(key)
		else:
			for entry in group.entries.duplicate():
				if tick >= entry.expiry:
					group.entries.erase(entry)
					_release_entry(entry, true)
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
				"modifiers": entry.modifiers.duplicate(true), "behavior": entry.data.behavior, "periodic_damage": entry.data.periodic_damage, "expiry_tick": expiry,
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
	finish_periodic()
	_periodic_due.clear()
	_cooldowns.clear()
	_producers.clear()
	_targets.clear()
	_sources.clear()


func bind_combat(combat: RefCounted) -> bool:
	if not _available() or _combat != null or combat == null or combat.owner_run_id != _owner_run_id:
		return false
	_combat = combat
	return true


func bind_entity(target: Handle, entity: RefCounted) -> bool:
	var context: Context = _context.get_ref()
	if not _available() or not _owns(target, "target", _targets) or not context.has_entity(entity):
		return false
	if _targets[target._serial].entity != null:
		return _targets[target._serial].entity == entity
	_targets[target._serial].entity = entity
	return true


func has_behavior(target: Handle, behavior: String) -> bool:
	if not _owns(target, "target", _targets):
		return false
	for group in _groups.values():
		if group.target == target._serial and group.definition.behavior == behavior:
			return true
	return false


func attempt(source: Handle, target: Handle, rule: Dictionary, sample := -1.0) -> Dictionary:
	var errors := Application.errors(rule)
	if not errors.is_empty():
		return {"accepted": false, "code": "invalid_application", "errors": errors}
	var definition: Definition = Definition.from_snapshot(rule.effect)
	var admission := _admission(source, target, definition)
	if not admission.accepted:
		return {"accepted": false, "code": admission.code}
	var context: Context = _context.get_ref()
	if context.clock.paused or (sample != -1 and (not is_finite(sample) or sample < 0 or sample >= 1)):
		return {"accepted": false, "code": "paused_or_invalid_sample"}
	var key := "%d:%d:%s" % [source._serial, target._serial, definition.id]
	if context.clock.tick < _cooldowns.get(key, {}).get("ready", 0):
		return {"accepted": false, "code": "application_cooldown"}
	var roll: float = context.random.stream("combat").randi() / 4294967296.0 if sample == -1 else sample
	_cooldowns[key] = {"source": source._serial, "target": target._serial, "ready": context.clock.tick + rule.cooldown_ticks}
	if roll >= rule.chance:
		return {"accepted": false, "code": "application_missed"}
	return apply(source, target, definition)


func _clear_cooldowns(serial: int, field: String) -> void:
	for key in _cooldowns.keys():
		if _cooldowns[key][field] == serial:
			_cooldowns.erase(key)


func _transform_chill(source: Handle, target: Handle, definition: Dictionary) -> void:
	if not _available() or not _owns(target, "target", _targets) or not _owns(source, "source", _sources) or has_behavior(target, "freeze"):
		return
	var reduction := 0.0
	var remaining := 0
	var context: Context = _context.get_ref()
	for group in _groups.values():
		if group.target == target._serial and group.definition.behavior == "chill":
			for entry in group.entries:
				reduction -= entry.modifiers[0].value
				remaining = maxi(remaining, entry.expiry - context.clock.tick)
	if reduction < 1.0 - 0.000001:
		return
	var freeze := Definition.new()
	freeze.id = "status.freeze"
	freeze.stack_group = "status.freeze"
	freeze.behavior = "freeze"
	freeze.target_kinds.assign([_targets[target._serial].kind])
	freeze.source_kinds.assign([_sources[source._serial].kind])
	freeze.stack_policy = "independent"
	freeze.max_stacks = 1
	freeze.max_duration_ticks = remaining
	freeze.duration_ticks = remaining
	freeze.overflow_policy = "reject"
	freeze.differing_strength_policy = "add"
	freeze.source_retirement = "retain"
	freeze.revocation_policy = "contribution"
	freeze.blocked_capabilities.assign(definition.freeze_capabilities)
	apply(source, target, freeze)


func _release_entry(entry: Dictionary, preserve_due := false) -> void:
	if entry.packet == null or _combat == null:
		return
	if not preserve_due:
		_periodic_due = _periodic_due.filter(func(due): return due.packet != entry.packet)
	if _periodic_due.any(func(due): return due.packet == entry.packet):
		_retired_packets.append(entry.packet)
	else:
		_combat.retire_attack(entry.packet)


func form_periodic_hits() -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	if not _available() or _combat == null:
		return hits
	for due in _periodic_due:
		var request: RefCounted = _combat.prepare_hit(due.packet, due.target)
		if request:
			hits.append({"kind": "periodic", "target": due.target, "source": due.effect,
				"attack": due.packet, "request": request, "status_owned": true})
	_periodic_due.clear()
	return hits


func finish_periodic() -> void:
	if _combat:
		for packet in _retired_packets:
			_combat.retire_attack(packet)
	_retired_packets.clear()


# Callers supply the same authority ground hitboxes used by movement/contact.
# Geometry and roles are rechecked here before creating any producer or rolling.
func spread_contact(emitter: Handle, recipient: Handle, emitter_box: Rect2, recipient_box: Rect2, sample := -1.0) -> Dictionary:
	if not _available() or not _owns(emitter, "target", _targets) or not _owns(recipient, "target", _targets) or emitter == recipient:
		return {"accepted": false, "code": "invalid_contact"}
	var context: Context = _context.get_ref()
	var origin: Dictionary = _targets[emitter._serial]
	var target: Dictionary = _targets[recipient._serial]
	if context.clock.paused or origin.kind != "enemy" or target.kind == "building" or (target.kind == "defender" and not context.config.modifiers.enemy_fire_spread_to_defenders) or not allows(emitter, "contact"):
		return {"accepted": false, "code": "ineligible_contact"}
	if not emitter_box.position.is_finite() or not emitter_box.size.is_finite() or not recipient_box.position.is_finite() or not recipient_box.size.is_finite() or emitter_box.size.x <= 0 or emitter_box.size.y <= 0 or recipient_box.size.x <= 0 or recipient_box.size.y <= 0 or not emitter_box.grow(0.2).intersects(recipient_box, true):
		return {"accepted": false, "code": "separated"}
	for group in _groups.values():
		if group.target != emitter._serial or group.definition.behavior != "burning":
			continue
		if _combat == null or not _combat.is_living(origin.entity) or not _combat.is_living(target.entity):
			return {"accepted": false, "code": "ineligible"}
		# Spread has its own role policy, independent of the original ignition rule.
		var data: Dictionary = group.entries[0].data.duplicate(true)
		data.target_kinds = ["enemy", "defender"]
		data.source_kinds = ["attack"]
		var stats: Stats = origin.stats.get_ref() if origin.stats else null
		if stats == null or stats.closed:
			return {"accepted": false, "code": "missing_stats"}
		if not origin.has("spread_source"):
			origin.spread_source = create_source("attack", "Enemy contact fire", origin.entity, null, stats.snapshot().values)
		_sources[origin.spread_source._serial].stats = stats.snapshot().values
		return attempt(origin.spread_source, recipient, {"effect": data, "chance": data.spread_chance, "cooldown_ticks": data.spread_interval_ticks}, sample)
	return {"accepted": false, "code": "not_burning"}


func attempt_rules(key: String, kind: String, label: String, entity: RefCounted, owner: RefCounted, stats: Dictionary, target: Handle, rules: Array) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if rules.is_empty() or not _available():
		return results
	var context: Context = _context.get_ref()
	if key.is_empty() or not context.has_entity(entity) or (owner != null and not context.has_participant(owner)) or not Damage.stats_errors(stats, ["power", "mind", "luck"]).is_empty():
		return [{"accepted": false, "code": "invalid_producer"}]
	if not Application.list_errors(rules).is_empty():
		return [{"accepted": false, "code": "invalid_application"}]
	if not _producers.has(key):
		var source := create_source(kind, label, entity, owner, stats)
		if source == null:
			return [{"accepted": false, "code": "invalid_producer"}]
		_producers[key] = source
	var source: Handle = _producers[key]
	if not _owns(source, "source", _sources) or _sources[source._serial].entity != entity or _sources[source._serial].owner != owner or _sources[source._serial].kind != kind:
		return [{"accepted": false, "code": "invalid_producer"}]
	_sources[source._serial].stats = stats.duplicate(true)
	for rule in rules:
		results.append(attempt(source, target, rule))
	return results


func retire_producer(key: String) -> void:
	if _producers.has(key):
		retire_source(_producers[key])
		_producers.erase(key)


func retire_entity_sources(entity: RefCounted) -> void:
	var retiring: Array[Handle] = []
	for record in _sources.values():
		if record.entity == entity:
			retiring.append(record.handle)
	for key in _producers.keys():
		if _producers[key] in retiring:
			_producers.erase(key)
	for source in retiring:
		retire_source(source)


func visual_state(target: Handle) -> Dictionary:
	var result := {"burns": 0, "chill": 0.0, "frozen": false}
	if not _lifetime_open() or not _owns(target, "target", _targets):
		return result
	for group in _groups.values():
		if group.target != target._serial:
			continue
		match group.definition.behavior:
			"burning": result.burns += group.entries.size()
			"chill":
				for entry in group.entries:
					result.chill -= entry.modifiers[0].value
			"freeze": result.frozen = true
	return result


func clear_effects(target: Handle) -> bool:
	if not _available() or not _owns(target, "target", _targets):
		return false
	_mutating = true
	for key in _groups.keys():
		if _closed:
			break
		if _groups[key].target == target._serial:
			_remove_group(key)
	_finish_mutation()
	return true
