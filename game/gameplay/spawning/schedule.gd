extends RefCounted

const ContentSource := preload("res://core/content_registry/content.gd")
const EntryGeometry := preload("res://gameplay/navigation/entry_geometry.gd")
const EntryProgram := preload("res://gameplay/spawning/entry_program.gd")
var Content: ContentSource = ContentSource.prototype()
var _authored_waves: Array = []
var _waves: Array = []
var waves: Array:
	get: return _waves
	set(value):
		_authored_waves = value.duplicate(true)
		_waves = value.duplicate(true)
var participant_ids: Array[int] = []
var spawned: Array[int] = []
var rejected: Array[Dictionary] = []
var valid := false
var _dispatching := false
var _programs: Dictionary[int, EntryProgram] = {}
var _stage_size := 0
var _continuation_start := -1
var _next_cycle := 0
var _last_tick := 0
var _accepted := 0
var scaling_error := ""
signal entry_rejected(details: Dictionary)


func _init() -> void:
	waves = Content.waves


func _multiplier(wave: Dictionary, field: String) -> float:
	var profile: Array = wave.get("difficulty", {}).get(field, [])
	# Explicit overflow policy: hold the last authored bucket; never invent a curve.
	return profile[mini(Content.config.difficulty_count - 1, profile.size() - 1)] if not profile.is_empty() else 1.0


func _scaled(wave: Dictionary, growth: float, offset: int, cycle: int) -> Dictionary:
	var result := wave.duplicate(true)
	var count: float = Content.config.starting_lineup.size() if wave.get("one_per_participant", false) else ceilf(snappedf(wave.count * _multiplier(wave, "count_multipliers") * growth, .000001))
	if not is_finite(count) or count < 1 or count > 9007199254740991.0:
		scaling_error = "encounter count exceeds numeric storage"
		return {}
	result.base_count = wave.count
	result.count = int(count)
	result.tick = wave.tick + offset
	result.cycle = cycle
	return result


func _prepare_group(world: Node, index: int) -> String:
	var wave: Dictionary = waves[index]
	var script_path: String = wave.get("entry_program", "")
	if not script_path.is_empty():
		var program: EntryProgram = load(script_path).new()
		program.world = world
		_programs[index] = program
		return ""
	var variant: Dictionary = Content.enemies[wave.enemy]
	var start: Vector2 = Content.entries[wave.approach].start
	return world.entry_error(wave.approach, variant, start, [variant.sprite])


func prepare(world: Node) -> String:
	if _dispatching:
		return "cannot prepare during dispatch"
	shutdown()
	_continuation_start = -1
	_next_cycle = 0
	_accepted = 0
	_last_tick = 0
	scaling_error = ""
	_waves = []
	for wave in _authored_waves:
		var scaled := _scaled(wave, 1.0, 0, -1)
		if scaled.is_empty():
			return scaling_error
		_waves.append(scaled)
	_stage_size = waves.size()
	spawned.resize(waves.size())
	spawned.fill(0)
	rejected.clear()
	for i in waves.size():
		var error := _prepare_group(world, i)
		if not error.is_empty():
			return error
	valid = true
	return ""


func stage_dispatched() -> bool:
	for index in _stage_size:
		if spawned[index] < waves[index].count:
			return false
	return true


func start_continuation(tick: int) -> bool:
	if not valid or _continuation_start >= 0 or not stage_dispatched() or Content.arena.data.encounters.continuation.is_empty():
		return false
	_continuation_start = tick
	return true


func _append_due_cycles(ticks: int, world: Node) -> void:
	var encounters: Dictionary = Content.arena.data.encounters
	while valid and _continuation_start >= 0 and ticks >= _continuation_start + _next_cycle * encounters.continuation_repeat_ticks:
		var offset: int = _continuation_start + _next_cycle * encounters.continuation_repeat_ticks
		for wave in encounters.continuation:
			var scaled := _scaled(wave, pow(encounters.continuation_count_growth, _next_cycle), offset, _next_cycle)
			if scaled.is_empty():
				valid = false
				return
			_waves.append(scaled)
			spawned.append(0)
			var error := _prepare_group(world, waves.size() - 1)
			if not error.is_empty():
				scaling_error = error
				valid = false
				return
		_next_cycle += 1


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
	_last_tick = ticks
	_append_due_cycles(ticks, world)
	_dispatch_due(ticks, rng, world, emit_entry)
	if valid and Content.config.run_type == "endless" and stage_dispatched() and _continuation_start < 0:
		start_continuation(ticks + 1)
	_dispatching = false


func _dispatch_due(ticks: int, rng: RandomNumberGenerator, world: Node, emit_entry: Callable) -> void:
	for i in waves.size():
		var wave: Dictionary = waves[i]
		while valid and spawned[i] < wave.count and ticks >= wave.tick + spawned[i] * wave.spacing:
			var index := spawned[i]
			spawned[i] += 1
			var variant: Dictionary = Content.enemies[wave.enemy].duplicate(true)
			variant.stats.max_hp = int(ceilf(snappedf(variant.stats.max_hp * _multiplier(wave, "hp_multipliers"), .000001)))
			var precise_xp: float = variant.xp * _multiplier(wave, "xp_multipliers")
			variant.xp = maxf(.01, snappedf(precise_xp, .01)) if precise_xp > 0 else 0.0
			variant.bp = int(ceilf(snappedf(variant.bp * _multiplier(wave, "bp_multipliers"), .000001)))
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
			if wave.get("one_per_participant", false):
				if participant_ids.size() != Content.config.starting_lineup.size():
					_reject(i, index, ticks, "missing frozen participant assignments")
					continue
				approach.target_assignment = {"participant_id": participant_ids[index]}
			var error: String = world.entry_error(id, variant, approach.start, [variant.sprite], approach)
			if error.is_empty():
				error = emit_entry.call(id, variant, approach.start, false, approach)
			if not error.is_empty():
				_reject(i, index, ticks, error)
			else:
				_accepted += 1


func read_model() -> Dictionary:
	var groups: Array[Dictionary] = []
	for index in waves.size():
		groups.append({"base_count": waves[index].base_count, "count": waves[index].count,
			"attempted": spawned[index], "tick": waves[index].tick, "cycle": waves[index].cycle})
	return {"difficulty_count": Content.config.difficulty_count, "actual_participants": Content.config.starting_lineup.size(),
		"groups": groups, "accepted": _accepted, "rejected": rejected.size(), "error": scaling_error,
		"stage_dispatch_complete": stage_dispatched(), "final_wave_started": Content.arena.data.encounters.stage_enabled and _last_tick >= Content.arena.data.encounters.final_wave_tick,
		"continuation_start": _continuation_start, "cycles_prepared": _next_cycle}


func shutdown() -> void:
	valid = false
	var programs := _programs.values()
	_programs.clear()
	for program in programs:
		program.shutdown()
