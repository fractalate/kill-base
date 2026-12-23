extends RefCounted

const Command := preload("res://core/session/command.gd")
const Result := preload("res://core/session/command_result.gd")
var _owner_run_id := 0
var owner_run_id: int:
	get: return _owner_run_id


func claim(run_id: int) -> bool:
	if _owner_run_id != 0:
		return false
	_owner_run_id = run_id
	return true

# Dependencies belong in concrete constructors. Do not retain the context:
# context -> service -> context would form a RefCounted ownership cycle.
func execute(_command: Command) -> Result:
	return Result.new(false, &"unsupported_operation")


func read_model() -> Dictionary:
	return {}


func advance_phase(_phase: StringName, _tick: int, _delta: float) -> void:
	pass


func shutdown() -> void:
	pass
