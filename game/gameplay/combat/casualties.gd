extends "res://core/session/run_service.gd"

const Context := preload("res://core/session/run_context.gd")
const Ids := preload("res://core/session/ids.gd")
const Combat := preload("res://gameplay/combat/health_service.gd")
signal casualty_settled(record: Dictionary)
signal reward_ready(record: Dictionary)
var _context: WeakRef
var _combat: Combat
var _participants: Array[WeakRef] = []
var _targets := {}
var _deaths := {}
var _pending: Array[int] = []
var _effects: Array[Dictionary] = []
var _budget: int
var _spent := 0
var _budget_tick := -1
var _settling := false
var _closed := false
var death_count: int:
	get: return _deaths.size()


func _init(context: Context, combat: Combat, participants: Array, budget: int) -> void:
	assert(budget >= 1 and budget <= 10000)
	_context = weakref(context)
	_combat = combat
	_budget = budget
	for participant in participants:
		_participants.append(weakref(participant))


func claim(run_id: int) -> bool:
	var context: Context = _context.get_ref()
	if context == null or context.closed or context.id != run_id or _closed or _combat.owner_run_id != run_id or not super.claim(run_id):
		return false
	_combat.settled.connect(_on_health_settled)
	return true


func register_actor(entity: Ids.EntityId, actor: CharacterBody2D, kind: String, definition: Dictionary = {}) -> bool:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or context.id != _owner_run_id or not context.has_entity(entity) or _targets.has(entity.serial) or not is_instance_valid(actor) or kind not in ["defender", "enemy"]:
		return false
	_targets[entity.serial] = {"entity": entity, "actor": weakref(actor), "kind": kind,
		"definition": definition.duplicate(true)}
	return true


func register_building(entity: Ids.EntityId, site: Rect2) -> bool:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or context.id != _owner_run_id or not context.has_entity(entity) or _targets.has(entity.serial) or not site.has_area():
		return false
	_targets[entity.serial] = {"entity": entity, "kind": "building", "site": site}
	return true


func retire_target(entity: Ids.EntityId) -> void:
	if entity and entity.run_id == _owner_run_id:
		_targets.erase(entity.serial)


func team_luck() -> float:
	var total := 0.0
	for reference in _participants:
		var participant: RefCounted = reference.get_ref()
		if participant != null and not participant.stats.closed:
			total += participant.stats.value("luck")
	return total / _participants.size() if not _participants.is_empty() else 0.0


func _luck(owner_id: int) -> float:
	for reference in _participants:
		var participant: RefCounted = reference.get_ref()
		if participant != null and participant.id.serial == owner_id and not participant.stats.closed:
			return participant.stats.value("luck")
	return team_luck()


func _on_health_settled(result: Dictionary) -> void:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or context.id != _owner_run_id or not result.lethal or _deaths.has(result.target_id) or not _targets.has(result.target_id):
		return
	var target: Dictionary = _targets[result.target_id]
	var position: Vector2 = target.site.get_center() if target.kind == "building" else Vector2.ZERO
	var actor: CharacterBody2D = target.actor.get_ref() if target.has("actor") else null
	if actor:
		position = actor.position
		actor.collision_layer = 0
		actor.collision_mask = 0
	var definition: Dictionary = target.get("definition", {})
	var record := {"run_id": context.id, "entity_id": result.target_id, "kind": target.kind,
		"tick": context.clock.tick, "position": position.round(), "serial": actor.serial if actor and target.kind == "enemy" else result.target_id,
		"attribution": result.attribution.duplicate(true), "luck": _luck(result.attribution.participant_id),
		"luck_basis": "player" if result.attribution.participant_id != 0 else "team",
		"rewards": {"xp": definition.get("xp", 0), "bp": definition.get("bp", 0)}, "delivered": false}
	_deaths[result.target_id] = record
	_pending.append(result.target_id)
	if actor and definition.has("death_effect"):
		var effect: Dictionary = definition.death_effect
		var attack := _combat.form_attack(target.entity, null, effect.damage, effect.critical_chance, actor.stats.snapshot().values)
		if attack:
			_effects.append({"id": attack.id.serial, "attack": attack, "due": context.clock.tick + effect.delay_ticks,
				"position": position, "radius": effect.radius, "affects_enemies": effect.affects_enemies, "telegraph": effect.telegraph})
			record.effect_id = attack.id.serial
			record.effect_due = context.clock.tick + effect.delay_ticks


func _emit(kind: StringName, record: Dictionary) -> void:
	var context: Context = _context.get_ref()
	var values := record.duplicate(true)
	values.erase("run_id")
	values.erase("delivered")
	if values.has("attribution"):
		values.attribution.erase("run_id")
	context.emit_event(kind, values)


func _deliver_deaths() -> void:
	var context: Context = _context.get_ref()
	while not _pending.is_empty() and not _closed and not context.closed:
		var identity: int = _pending.pop_front()
		var record: Dictionary = _deaths[identity]
		if record.delivered:
			continue
		record.delivered = true # Commit before callbacks, including reentrant settlement.
		_emit(&"entity_died", record)
		if context.closed:
			return
		if record.kind == "enemy":
			_emit(&"enemy_died", record)
		if context.closed:
			return
		casualty_settled.emit(record.duplicate(true))
		if context.closed:
			return
		if record.kind == "enemy":
			reward_ready.emit(record.duplicate(true))
			if not context.closed:
				_emit(&"casualty_rewarded", record)


func settle() -> void:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or context.clock.paused or _settling:
		return
	_settling = true
	if _budget_tick != context.clock.tick:
		_budget_tick = context.clock.tick
		_spent = 0
	_deliver_deaths()
	while not _closed and not context.closed and not _effects.is_empty() and _spent < _budget:
		_effects.sort_custom(func(a, b): return a.id < b.id if a.due == b.due else a.due < b.due)
		if _effects[0].due > context.clock.tick:
			break
		var effect: Dictionary = _effects.pop_front()
		_spent += 1
		var requests: Array[RefCounted] = []
		for target: Dictionary in _targets.values():
			if target.kind == "enemy" and not effect.affects_enemies:
				continue
			var box: Rect2
			if target.kind == "building":
				box = target.site
			else:
				var actor: CharacterBody2D = target.actor.get_ref()
				if actor == null:
					continue
				box = actor.ground.hitbox()
			if effect.position.distance_squared_to(effect.position.clamp(box.position, box.end)) > effect.radius * effect.radius:
				continue
			var request := _combat.prepare_hit(effect.attack, target.entity)
			if request:
				requests.append(request)
		for request in requests:
			_combat.settle_hit(request)
			if context.closed:
				break
		_combat.retire_attack(effect.attack)
		if not context.closed:
			_emit(&"death_effect_detonated", {"effect_id": effect.id, "position": effect.position, "radius": effect.radius, "due_tick": effect.due})
		_deliver_deaths()
	_settling = false


func has_due_work() -> bool:
	var context: Context = _context.get_ref()
	return not _pending.is_empty() or (context != null and _effects.any(func(effect): return effect.due <= context.clock.tick))


func blocks_clear() -> bool:
	return not _pending.is_empty() or not _effects.is_empty()


func advance_phase(phase: StringName, _tick: int, _delta: float) -> void:
	if phase == &"deaths_rewards":
		settle()


func pending_effects() -> Array[Dictionary]:
	var effects: Array[Dictionary] = []
	for effect in _effects:
		effects.append({"effect_id": effect.id, "due_tick": effect.due, "position": effect.position, "radius": effect.radius, "telegraph": effect.telegraph})
	return effects


func read_model() -> Dictionary:
	var records: Array[Dictionary] = []
	for record in _deaths.values():
		records.append(record.duplicate(true))
	return {"deaths": records, "effects": pending_effects(), "pending_deaths": _pending.size(), "blocks_clear": blocks_clear(), "effects_per_tick": _budget}


func shutdown() -> void:
	if _closed:
		return
	_closed = true
	if _combat.settled.is_connected(_on_health_settled):
		_combat.settled.disconnect(_on_health_settled)
	for effect in _effects:
		_combat.retire_attack(effect.attack)
	_effects.clear()
	_pending.clear()
	_targets.clear()
	_participants.clear()
	for connection in reward_ready.get_connections():
		reward_ready.disconnect(connection.callable)
	for connection in casualty_settled.get_connections():
		casualty_settled.disconnect(connection.callable)
