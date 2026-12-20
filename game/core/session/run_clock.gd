extends RefCounted

# All gameplay deadlines use these ticks. No wall time or SceneTreeTimer.
const RATE := 60
var _tick := 0
var _paused := false
var _closed := false
var _owner_run := 0
var tick: int:
	get: return _tick
var paused: bool:
	get: return _paused
var delta: float:
	get: return 1.0 / RATE
var elapsed: float:
	get: return _tick / float(RATE)


func claim(run_id: int) -> bool:
	if _owner_run != 0:
		return false
	_owner_run = run_id
	return true


func set_paused(value: bool, play_mode: String) -> void:
	_paused = value and play_mode == "solo"


func advance() -> bool:
	if _closed or _paused:
		return false
	_tick += 1
	return true


func shutdown() -> void:
	_closed = true
