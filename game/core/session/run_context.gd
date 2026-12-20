extends RefCounted

const Config := preload("res://core/session/run_config.gd")
const Ids := preload("res://core/session/ids.gd")
const Command := preload("res://core/session/command.gd")
const Result := preload("res://core/session/command_result.gd")
const Service := preload("res://core/session/run_service.gd")
const Values := preload("res://core/session/values.gd")

var _config: Config
var _authority: bool
var _closed := false
var _participants := {}
var _entities := {}
var _attacks := {}
var _services: Dictionary[StringName, Service] = {}
var _next := 0
var id: int:
	get: return get_instance_id()
var config: Config:
	get: return _config
var closed: bool:
	get: return _closed


func _init(frozen_config: Config, authority := true) -> void:
	assert(frozen_config.errors().is_empty(), str(frozen_config.errors()))
	_config = Config.new(frozen_config.snapshot())
	_authority = authority
	for entry in _config.starting_lineup:
		var participant := Ids.ParticipantId.new(id, _sequence())
		_participants[participant.serial] = {"id": participant, "entry": entry}


func _sequence() -> int:
	_next += 1
	return _next


func participant_ids() -> Array[Ids.ParticipantId]:
	var result: Array[Ids.ParticipantId] = []
	for record in _participants.values():
		result.append(record.id)
	return result


func register_entity(owner: Ids.ParticipantId = null) -> Ids.EntityId:
	assert(not _closed and (owner == null or _has_participant(owner)))
	var entity := Ids.EntityId.new(id, _sequence())
	_entities[entity.serial] = owner
	return entity


func remove_entity(entity: Ids.EntityId) -> void:
	if entity != null and entity.run_id == id:
		_entities.erase(entity.serial)


func register_attack(source: Ids.EntityId) -> Ids.AttackId:
	assert(not _closed and _has_entity(source))
	var attack := Ids.AttackId.new(id, _sequence())
	_attacks[attack.serial] = source
	return attack


func remove_attack(attack: Ids.AttackId) -> void:
	if attack != null and attack.run_id == id:
		_attacks.erase(attack.serial)


func next_event_id() -> Ids.EventId:
	assert(not _closed)
	return Ids.EventId.new(id, _sequence())


func bind(name: StringName, service: Service) -> bool:
	if _closed or name.is_empty() or service == null or _services.has(name) or not service.claim(id):
		return false
	_services[name] = service
	return true


func _has_participant(participant: Ids.ParticipantId) -> bool:
	return participant != null and participant.run_id == id and _participants.has(participant.serial)


func _has_entity(entity: Ids.EntityId) -> bool:
	return entity != null and entity.run_id == id and _entities.has(entity.serial)


func submit(command: Command) -> Result:
	# Immediate bootstrap boundary. KB-40 owns queuing and tick-phase dispatch.
	if _closed:
		return Result.new(false, &"run_closed")
	if not _authority:
		return Result.new(false, &"not_authority")
	if command == null or command.run_id != id:
		return Result.new(false, &"wrong_run")
	if not _has_participant(command.participant_id):
		return Result.new(false, &"unknown_participant")
	if not Values.valid(command.payload):
		return Result.new(false, &"invalid_payload")
	if command.entity_id != null:
		if not _has_entity(command.entity_id):
			return Result.new(false, &"unknown_entity")
		var owner: Ids.ParticipantId = _entities[command.entity_id.serial]
		if owner != null and not owner.same(command.participant_id):
			return Result.new(false, &"entity_not_owned")
	if command.attack_id != null:
		if command.attack_id.run_id != id or not _attacks.has(command.attack_id.serial):
			return Result.new(false, &"unknown_attack")
		var source: Ids.EntityId = _attacks[command.attack_id.serial]
		if command.entity_id == null or not source.same(command.entity_id) or not _has_entity(source):
			return Result.new(false, &"attack_source_mismatch")
	if not _services.has(command.service):
		return Result.new(false, &"unknown_service")
	return _services[command.service].execute(command)


func read_model(service: StringName) -> Dictionary:
	if _closed or not _services.has(service):
		return {}
	var model := _services[service].read_model()
	assert(Values.valid(model))
	return model.duplicate(true)


func shutdown() -> void:
	if _closed:
		return
	_closed = true # Reentrant callbacks cannot submit new work.
	var names := _services.keys()
	names.reverse()
	for name in names:
		_services[name].shutdown()
	_services.clear()
	_attacks.clear()
	_entities.clear()
	_participants.clear()
