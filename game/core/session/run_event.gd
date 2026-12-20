extends RefCounted

const Ids := preload("res://core/session/ids.gd")
const Values := preload("res://core/session/values.gd")
var _id: Ids.EventId
var _tick: int
var _kind: StringName
var _data: Dictionary
var id: Ids.EventId:
	get: return _id
var tick: int:
	get: return _tick
var kind: StringName:
	get: return _kind
var data: Dictionary:
	get: return _data.duplicate(true)


func _init(event_id: Ids.EventId, at: int, name: StringName, values: Dictionary) -> void:
	assert(Values.valid(values))
	_id = event_id
	_tick = at
	_kind = name
	_data = values.duplicate(true)


func snapshot() -> Dictionary:
	return {"run_id": _id.run_id, "sequence": _id.serial, "tick": _tick, "kind": String(_kind), "data": data}
