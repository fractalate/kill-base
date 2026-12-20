extends RefCounted

const Values := preload("res://core/session/values.gd")
var accepted: bool
var code: StringName
var tick := 0
var sequence := 0
var _data: Dictionary
var data: Dictionary:
	get: return _data.duplicate(true)


func _init(success: bool, reason: StringName, values: Dictionary = {}) -> void:
	assert(Values.valid(values))
	accepted = success
	code = reason
	_data = values.duplicate(true)
