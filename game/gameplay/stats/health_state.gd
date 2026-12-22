extends RefCounted

# Owns current HP, maximum clamping and fractional Recovery for one actor.
const Stats := preload("res://gameplay/stats/stat_set.gd")
const RECOVERY_EPSILON := 0.000000001
var _stats: Stats
var _hp := 0
var _recovery_fraction := 0.0
var _closed := false
var _maximum_on_close := 0
var current: int:
	get: return _hp
var maximum: int:
	get: return _maximum_on_close if _closed else int(_stats.value("max_hp"))


func _init(stats: Stats) -> void:
	_stats = stats
	_hp = maximum
	_stats.changed.connect(_clamp_maximum)


func _clamp_maximum() -> void:
	_hp = mini(_hp, maximum) # Increases never heal; decreases clamp absolute HP.
	if _hp == maximum:
		_recovery_fraction = 0.0


func damage(amount: int) -> Dictionary:
	return _apply(-maxi(0, amount), "damage")


func heal(amount: int) -> Dictionary:
	return _apply(maxi(0, amount), "healing") # Recovery never scales external healing.


func _apply(delta: int, kind: String) -> Dictionary:
	var before := _hp
	if not _closed and (delta < 0 or _hp > 0):
		_hp = clampi(_hp + delta, 0, maximum)
	if _hp == 0 or _hp == maximum:
		_recovery_fraction = 0.0
	return {"kind": kind, "attempted": absi(delta), "applied": absi(_hp - before), "hp": _hp, "max_hp": maximum}


func advance_recovery(delta: float) -> Dictionary:
	if _closed or _hp == 0 or _hp == maximum or not is_finite(delta) or delta <= 0:
		return {}
	_recovery_fraction += minf(_stats.value("recovery") * delta, float(maximum - _hp))
	var whole := floori(_recovery_fraction + RECOVERY_EPSILON)
	_recovery_fraction = maxf(0.0, _recovery_fraction - whole)
	return _apply(whole, "recovery") if whole > 0 else {}


func reset_for_setup(value: int = -1) -> void:
	# Explicit diagnostic/initialization port, never healing or revival gameplay.
	if not _closed:
		_hp = clampi(maximum if value < 0 else value, 0, maximum)
		_recovery_fraction = 0.0


func snapshot() -> Dictionary:
	return {"hp": current, "max_hp": maximum, "recovery_fraction": _recovery_fraction}


func shutdown() -> void:
	if _closed:
		return
	_maximum_on_close = maximum
	_closed = true
	if _stats.changed.is_connected(_clamp_maximum):
		_stats.changed.disconnect(_clamp_maximum)
