extends RefCounted

# IDs are authority-issued values, scoped to one RunContext lifetime.
class ScopedId extends RefCounted:
	var _run: int
	var _serial: int
	var run_id: int:
		get: return _run
	var serial: int:
		get: return _serial

	func _init(run_key: int, sequence: int) -> void:
		_run = run_key
		_serial = sequence

	func same(other: ScopedId) -> bool:
		return other != null and get_script() == other.get_script() and _run == other.run_id and _serial == other.serial

class ParticipantId extends ScopedId:
	pass

class EntityId extends ScopedId:
	pass

class AttackId extends ScopedId:
	pass

class EventId extends ScopedId:
	pass
