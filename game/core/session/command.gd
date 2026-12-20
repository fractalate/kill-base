extends RefCounted

const Ids := preload("res://core/session/ids.gd")

var run_id: int
var participant_id: Ids.ParticipantId
var entity_id: Ids.EntityId
var attack_id: Ids.AttackId
var service: StringName
var operation: StringName
var _payload: Dictionary
var payload: Dictionary:
	get: return _payload.duplicate(true)


func _init(run_key: int, participant: Ids.ParticipantId, target_service: StringName, action: StringName, values: Dictionary = {}, entity: Ids.EntityId = null, attack: Ids.AttackId = null) -> void:
	run_id = run_key
	participant_id = participant
	service = target_service
	operation = action
	_payload = values.duplicate(true)
	entity_id = entity
	attack_id = attack
