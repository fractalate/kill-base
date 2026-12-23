extends RefCounted

const Ids := preload("res://core/session/ids.gd")
var _id: Ids.AttackId
var _source: Ids.EntityId
var _owner: Ids.ParticipantId
var _values: Dictionary
var id: Ids.AttackId:
	get: return _id
var source: Ids.EntityId:
	get: return _source
var owner: Ids.ParticipantId:
	get: return _owner


func _init(identity: Ids.AttackId, source_id: Ids.EntityId, owner_id: Ids.ParticipantId, values: Dictionary) -> void:
	_id = identity
	_source = source_id
	_owner = owner_id
	_values = values.duplicate(true)


func snapshot() -> Dictionary:
	var result := _values.duplicate(true)
	result.attribution = {"run_id": _id.run_id, "attack_id": _id.serial,
		"source_id": _source.serial, "participant_id": _owner.serial if _owner else 0,
		"trigger_ancestry": _values.get("trigger_ancestry", []).duplicate()}
	return result
