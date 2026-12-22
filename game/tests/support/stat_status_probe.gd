extends "res://core/session/run_service.gd"

# Controlled missing KB-51 owner. Deadlines live only here, never in Stats.
const Stats := preload("res://gameplay/stats/stat_set.gd")
var _stopped := false
var _effects: Array[Dictionary] = []


func apply(stats: Stats, owner: String, modifiers: Array, expiry_tick: int) -> Stats.ModifierSource:
	if _stopped:
		return null
	var handle := stats.create_source(owner, {"temporary": true})
	assert(handle != null and handle.replace_modifiers(modifiers))
	_effects.append({"handle": handle, "expiry": expiry_tick})
	return handle


func advance_phase(phase: StringName, tick: int, _delta: float) -> void:
	if phase != &"expiry":
		return
	for effect in _effects.duplicate():
		if tick >= effect.expiry:
			effect.handle.remove()
			_effects.erase(effect)


func clear() -> void:
	for effect in _effects:
		effect.handle.remove()
	_effects.clear()


func shutdown() -> void:
	_stopped = true
	clear()
