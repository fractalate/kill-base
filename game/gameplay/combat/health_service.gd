extends "res://core/session/run_service.gd"

# Transaction gateway; HealthState and BuildingState remain the only HP stores.
const Context := preload("res://core/session/run_context.gd")
const Ids := preload("res://core/session/ids.gd")
const Attack := preload("res://gameplay/combat/attack_context.gd")
const Calculator := preload("res://gameplay/combat/damage_calculator.gd")
const Hit := preload("res://gameplay/combat/hit_request.gd")
signal settled(result: Dictionary)
var _context: WeakRef
var _tuning: Dictionary
var _targets := {}
var _attacks := {}
var _closed := false


func _init(context: Context, tuning: Dictionary) -> void:
	assert(Calculator.tuning_errors(tuning).is_empty())
	_context = weakref(context)
	_tuning = tuning.duplicate(true)


func claim(run_id: int) -> bool:
	var context: Context = _context.get_ref()
	return context != null and not context.closed and context.id == run_id and not _closed and super.claim(run_id)


func _available() -> bool:
	var context: Context = _context.get_ref()
	return not _closed and context != null and not context.closed and not context.clock.paused and _owner_run_id == context.id


func register_actor(entity: Ids.EntityId, health: RefCounted, stats: RefCounted) -> bool:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or not context.has_entity(entity) or _targets.has(entity.serial) or health == null or stats == null or stats.closed:
		return false
	for target in _targets.values():
		if target.has("health") and target.health.get_ref() == health:
			return false
	_targets[entity.serial] = {"entity": entity, "health": weakref(health), "stats": weakref(stats), "protection_until": 0}
	return true


func register_building(entity: Ids.EntityId, world: Node, site: Rect2, stats: Dictionary) -> bool:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or not context.has_entity(entity) or _targets.has(entity.serial) or world == null or not world.hp.has(site) or not Calculator.stats_errors(stats, Calculator.STATS).is_empty():
		return false
	_targets[entity.serial] = {"entity": entity, "world": weakref(world), "site": site, "stats": stats.duplicate(true), "protection_until": 0}
	return true


func retire_target(entity: Ids.EntityId) -> void:
	if entity and entity.run_id == _owner_run_id:
		_targets.erase(entity.serial)


func _target(entity: Ids.EntityId) -> Dictionary:
	var context: Context = _context.get_ref()
	if not _available() or not context.has_entity(entity):
		return {}
	return _targets.get(entity.serial, {})


func form_attack(source: Ids.EntityId, owner: Ids.ParticipantId, damage: Variant, chance: float, stats: Dictionary, sample := -1.0, ancestry: Array = []) -> Attack:
	var context: Context = _context.get_ref()
	if not _available() or not context.has_entity(source) or (owner != null and not context.has_participant(owner)) or not Calculator.component_errors(damage).is_empty() or not Calculator.stats_errors(stats, ["power", "mind", "luck"]).is_empty():
		return null
	var effective_chance: float = chance * (1 + _tuning.luck_factor * stats.luck)
	if not Calculator.critical(effective_chance, 0.0 if sample == -1 else sample).accepted:
		return null
	# One integer draw gives [0,1), including an exact zero but never one.
	var critical_sample: float = context.random.stream("combat").randi() / 4294967296.0 if sample == -1 else sample
	var attack := Attack.new(context.register_attack(source), source, owner,
		{"damage": damage, "critical_chance": chance, "critical_sample": critical_sample, "stats": stats, "trigger_ancestry": ancestry.duplicate()})
	_attacks[attack.id.serial] = attack
	return attack


func retire_attack(attack: Attack) -> void:
	if attack and attack.id.run_id == _owner_run_id and _attacks.get(attack.id.serial) == attack:
		_attacks.erase(attack.id.serial)
		var context: Context = _context.get_ref()
		if context:
			context.remove_attack(attack.id)


func _state(target: Dictionary) -> Dictionary:
	if target.has("world"):
		var world: Node = target.world.get_ref()
		if world == null or not world.hp.has(target.site):
			return {}
		return {"hp": world.hp[target.site], "max_hp": world.buildings.maximum_at(target.site)}
	var health: RefCounted = target.health.get_ref()
	return health.snapshot() if health else {}


func _stats(target: Dictionary) -> Dictionary:
	if target.has("world"):
		return target.stats.duplicate(true)
	var stats: RefCounted = target.stats.get_ref()
	return stats.snapshot().get("values", {}) if stats else {}


func protect_until(entity: Ids.EntityId, tick: int) -> bool:
	var target := _target(entity)
	if target.is_empty() or tick < 0:
		return false
	target.protection_until = tick
	return true


func hit(attack: Attack, entity: Ids.EntityId, marked_bonus := 0.0) -> Dictionary:
	var request := prepare_hit(attack, entity, marked_bonus)
	return settle_hit(request) if request else {"accepted": false, "code": "invalid_hit"}


func prepare_hit(attack: Attack, entity: Ids.EntityId, marked_bonus := 0.0) -> Hit:
	if not _available():
		return null
	if attack == null or attack.id.run_id != _owner_run_id or _attacks.get(attack.id.serial) != attack:
		return null
	var target := _target(entity)
	if target.is_empty():
		return null
	var before := _state(target)
	if before.is_empty() or before.hp <= 0:
		return null
	var context: Context = _context.get_ref()
	if context.clock.tick < target.protection_until:
		return null
	var values := attack.snapshot()
	var result := Calculator.resolve(values, _stats(target), marked_bonus, _tuning)
	if not result.accepted:
		return null
	var request := Hit.new()
	request._service = weakref(self)
	request._attack = attack
	request._target = entity
	request._calculation = result
	return request


func settle_hit(request: Hit) -> Dictionary:
	if not _available() or request == null or request._service == null or request._attack == null or request._target == null or request._service.get_ref() != self or request._settled or _attacks.get(request._attack.id.serial) != request._attack:
		return {"accepted": false, "code": "invalid_hit"}
	var target := _target(request._target)
	if target.is_empty():
		return {"accepted": false, "code": "invalid_target"}
	var context: Context = _context.get_ref()
	if context.clock.tick < target.protection_until:
		return {"accepted": false, "code": "protected"}
	var before := _state(target)
	if before.is_empty():
		return {"accepted": false, "code": "invalid_target"}
	request._settled = true
	var result := request._calculation.duplicate(true)
	var transaction := _apply(target, result.damage, false)
	result.merge(transaction, true)
	result.attribution = request._attack.snapshot().attribution
	result.target_id = request._target.serial
	result.lethal = before.hp > 0 and result.hp == 0
	result.overkill = result.attempted - result.applied
	var remaining: int = result.applied
	for component in result.components:
		component.hp_loss = mini(remaining, component.applied)
		remaining -= component.hp_loss
	settled.emit(result.duplicate(true))
	return result


func _apply(target: Dictionary, amount: int, healing: bool) -> Dictionary:
	if not target.has("world"):
		var health: RefCounted = target.health.get_ref()
		return health.heal(amount) if healing else health.damage(amount)
	var before := _state(target)
	var world: Node = target.world.get_ref()
	world.set_health(target.site, clampi(before.hp + (amount if healing else -amount), 0, before.max_hp))
	return {"kind": "healing" if healing else "damage", "attempted": amount,
		"applied": absi(world.hp[target.site] - before.hp), "hp": world.hp[target.site], "max_hp": before.max_hp}


func heal(entity: Ids.EntityId, amount: int, reconstruction := false) -> Dictionary:
	var target := _target(entity)
	if target.is_empty() or amount < 0 or amount > Calculator.MAX_EXACT_INTEGER or (reconstruction and not target.has("world")):
		return {"accepted": false, "code": "invalid_target"}
	var state := _state(target)
	if state.is_empty() or (state.hp == 0 and not reconstruction):
		return {"accepted": false, "code": "target_dead"}
	var result := _apply(target, amount, true)
	result.merge({"accepted": true, "code": "accepted"})
	return result


func recover(entity: Ids.EntityId, delta: float) -> Dictionary:
	var target := _target(entity)
	if target.is_empty() or target.has("world"):
		return {}
	var health: RefCounted = target.health.get_ref()
	return health.advance_recovery(delta) if health else {}


func read_model() -> Dictionary:
	return {"policy": _tuning.duplicate(true), "targets": _targets.size(), "attacks": _attacks.size()}


func shutdown() -> void:
	if _closed:
		return
	_closed = true
	var attacks := _attacks.values()
	for attack in attacks:
		retire_attack(attack)
	_targets.clear()


func is_living(entity: Ids.EntityId) -> bool:
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or not context.has_entity(entity):
		return false
	var target: Dictionary = _targets.get(entity.serial, {})
	return not target.is_empty() and _state(target).get("hp", 0) > 0
