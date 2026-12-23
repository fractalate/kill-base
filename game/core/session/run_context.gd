extends RefCounted

const Config := preload("res://core/session/run_config.gd")
const Ids := preload("res://core/session/ids.gd")
const Command := preload("res://core/session/command.gd")
const Result := preload("res://core/session/command_result.gd")
const Service := preload("res://core/session/run_service.gd")
const Values := preload("res://core/session/values.gd")
const Clock := preload("res://core/session/run_clock.gd")
const RandomStreams := preload("res://core/session/random_streams.gd")
const Event := preload("res://core/session/run_event.gd")
const PHASES := [&"commands", &"expiry", &"movement_targeting", &"attacks_hits", &"deaths_rewards", &"building_work", &"outcome"]

signal event_emitted(event: Event)
signal command_completed(sequence: int, result: Result)

var _clock: Clock
var _random: RandomStreams
var clock: Clock:
	get: return _clock
var random: RandomStreams:
	get: return _random
var _queue: Array[Dictionary] = []
var _command_sequence := 0
var _event_sequence := 0
var _journal: Array[Event] = []
var _phase: StringName = &""
var _stepping := false
var _draining := false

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


func _init(frozen_config: Config, authority := true, authority_clock: Clock = null, random_streams: RandomStreams = null) -> void:
	assert(frozen_config.errors().is_empty(), str(frozen_config.errors()))
	_config = Config.new(frozen_config.snapshot())
	_authority = authority
	_clock = authority_clock if authority_clock else Clock.new()
	_random = random_streams if random_streams else RandomStreams.new(_config.snapshot().seed)
	var owns_clock := _clock.claim(id)
	var owns_random := _random.claim(id)
	assert(owns_clock and owns_random, "Clock and RNG streams must belong to one run")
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
	_event_sequence += 1
	return Ids.EventId.new(id, _event_sequence)


func emit_event(kind: StringName, data: Dictionary = {}) -> Event:
	if _closed:
		return null
	var event := Event.new(next_event_id(), clock.tick, kind, data)
	_journal.append(event)
	event_emitted.emit(event)
	return event


func events_after(sequence := 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event in _journal:
		if event.id.serial > sequence:
			result.append(event.snapshot())
	return result


func set_paused(value: bool) -> void:
	clock.set_paused(value, _config.play_mode)


func enqueue(command: Command) -> int:
	if _closed or not _authority or command == null:
		return 0
	_command_sequence += 1
	var copy := Command.new(command.run_id, command.participant_id, command.service, command.operation,
		command.payload, command.entity_id, command.attack_id)
	_queue.append({"sequence": _command_sequence, "command": copy})
	return _command_sequence


func _drain_commands() -> Dictionary:
	# Work admitted by callbacks belongs to the next tick, never this batch.
	_draining = true
	var pending := _queue
	_queue = []
	var results := {}
	for item in pending:
		var result := _dispatch(item.command)
		result.tick = clock.tick
		result.sequence = item.sequence
		results[item.sequence] = result
		command_completed.emit(item.sequence, result)
	_draining = false
	return results


func step() -> bool:
	if _closed or not _authority or _stepping or _draining or not clock.advance():
		return false
	_stepping = true
	for phase in PHASES:
		_phase = phase
		if phase == &"commands":
			_drain_commands()
		for service in _services.values():
			if _closed:
				break
			service.advance_phase(phase, clock.tick, clock.delta)
		if _closed:
			break
	_phase = &""
	_stepping = false
	return true


func bind(name: StringName, service: Service) -> bool:
	if _closed or name.is_empty() or service == null or _services.has(name) or not service.claim(id):
		return false
	_services[name] = service
	return true


func has_participant(participant: Ids.ParticipantId) -> bool:
	return not _closed and _has_participant(participant)


func has_entity(entity: Ids.EntityId) -> bool:
	return not _closed and _has_entity(entity)


func _has_participant(participant: Ids.ParticipantId) -> bool:
	return participant != null and participant.run_id == id and _participants.has(participant.serial)


func _has_entity(entity: Ids.EntityId) -> bool:
	return entity != null and entity.run_id == id and _entities.has(entity.serial)


func submit(command: Command) -> Result:
	# Synchronous tooling port. Gameplay adapters enqueue for the next command phase.
	if _closed or not _authority or clock.paused:
		var rejected := _dispatch(command)
		rejected.tick = clock.tick
		return rejected
	if _stepping or _draining:
		var rejected := Result.new(false, &"command_phase_closed")
		rejected.tick = clock.tick
		return rejected
	_command_sequence += 1
	var sequence := _command_sequence
	var copy: Command
	if command:
		copy = Command.new(command.run_id, command.participant_id, command.service,
			command.operation, command.payload, command.entity_id, command.attack_id)
	_queue.append({"sequence": sequence, "command": copy})
	return _drain_commands()[sequence]


func _dispatch(command: Command) -> Result:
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
	if clock.paused:
		return Result.new(false, &"run_paused")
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
	clock.shutdown()
	_queue.clear()
	var names := _services.keys()
	names.reverse()
	for name in names:
		_services[name].shutdown()
	_services.clear()
	_attacks.clear()
	_entities.clear()
	_participants.clear()
	_journal.clear()
	for listener in event_emitted.get_connections():
		event_emitted.disconnect(listener.callable)
	for listener in command_completed.get_connections():
		command_completed.disconnect(listener.callable)
