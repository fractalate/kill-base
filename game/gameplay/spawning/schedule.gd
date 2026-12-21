extends RefCounted

const ContentSource := preload("res://core/content_registry/content.gd")
const EntryGeometry := preload("res://gameplay/navigation/entry_geometry.gd")
const EntryProgram := preload("res://gameplay/spawning/entry_program.gd")
var Content: ContentSource = ContentSource.prototype()
var waves: Array = Content.waves
var spawned: Array[int] = []
var rejected: Array[Dictionary] = []
var valid := false
var _dispatching := false
var _programs: Dictionary[int, EntryProgram] = {}
signal entry_rejected(details: Dictionary)


func prepare(world: Node) -> String:
	if _dispatching:
		return "cannot prepare during dispatch"
	shutdown()
	spawned.resize(waves.size())
	spawned.fill(0)
	rejected.clear()
	for i in waves.size():
		var wave: Dictionary = waves[i]
		var script_path: String = wave.get("entry_program", "")
		if not script_path.is_empty():
			var program: EntryProgram = load(script_path).new()
			program.world = world
			_programs[i] = program
			continue
		var variant: Dictionary = Content.enemies[wave.enemy]
		var start: Vector2 = Content.entries[wave.approach].start
		var error: String = world.entry_error(wave.approach, variant, start, [variant.sprite])
		if not error.is_empty():
			return error
	valid = true
	return ""


func _reject(i: int, index: int, ticks: int, reason: String) -> void:
	var wave: Dictionary = waves[i]
	var origin: String = Content.arena.id + " / " + wave.get("source", "") + ": " + wave.get("property", "wave %d" % i)
	if not wave.get("entry_program", "").is_empty():
		origin += ".entry_program (" + wave.entry_program + ")"
	var details := {"tick": ticks, "wave": i, "index": index, "reason": origin + ": " + reason}
	rejected.append(details)
	entry_rejected.emit(details.duplicate(true))


func dispatch(ticks: int, rng: RandomNumberGenerator, world: Node, emit_entry: Callable) -> void:
	if not valid or _dispatching:
		return
	_dispatching = true
	_dispatch_due(ticks, rng, world, emit_entry)
	_dispatching = false


func _dispatch_due(ticks: int, rng: RandomNumberGenerator, world: Node, emit_entry: Callable) -> void:
	for i in waves.size():
		var wave: Dictionary = waves[i]
		while valid and spawned[i] < wave.count and ticks >= wave.tick + spawned[i] * wave.spacing:
			var index := spawned[i]
			spawned[i] += 1
			var variant: Dictionary = Content.enemies[wave.enemy]
			var approach: Dictionary
			var id: String = wave.approach if not wave.approach.is_empty() else "generated_%d_%d" % [i, index]
			if _programs.has(i):
				approach = _programs[i].sample(wave.duplicate(true), index, ticks, rng).duplicate(true)
				if not valid: # A run-local callback may shut the run down.
					return
				var error := EntryGeometry.approach_error(approach)
				if not error.is_empty():
					_reject(i, index, ticks, error)
					continue
				if approach.has("id"):
					if not approach.id is String or approach.id.is_empty():
						_reject(i, index, ticks, "id: expected nonempty String")
						continue
					id = approach.id
			else:
				approach = Content.entries[id].duplicate(true)
				var offset: Vector2 = approach.direction.orthogonal() * rng.randi_range(-12, 12)
				var jitter: Vector2 = approach.start + offset
				if world.entry_error(id, variant, jitter, [variant.sprite], approach).is_empty():
					approach.start = jitter
			approach.direction = approach.direction.normalized()
			var error: String = world.entry_error(id, variant, approach.start, [variant.sprite], approach)
			if error.is_empty():
				error = emit_entry.call(id, variant, approach.start, false, approach)
			if not error.is_empty():
				_reject(i, index, ticks, error)


func shutdown() -> void:
	valid = false
	var programs := _programs.values()
	_programs.clear()
	for program in programs:
		program.shutdown()
