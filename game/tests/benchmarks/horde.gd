extends SceneTree

# Direct CLI benchmark; tools/game-test uses only the small smoke defaults.
const Fixture := preload("res://tests/support/run_fixture.gd")
const Profiled := preload("res://tests/support/profiled_run.gd")
var fixtures: Array[Fixture] = []
var options := {"runs": 1, "enemies": 24, "pickups": 24, "warmup": 2, "ticks": 4, "seed": 41}


func _initialize() -> void:
	create_timer(110).timeout.connect(func(): quit(1))
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		assert(pair.size() == 2 and options.has(pair[0]) and pair[1].is_valid_int(), "Invalid benchmark argument")
		options[pair[0]] = int(pair[1])
	assert(options.runs in [1, 2] and options.enemies > 0 and options.pickups >= 0 and options.warmup >= 0 and options.ticks > 0)
	_measure.call_deferred()


static func distribution(samples: Array) -> Dictionary:
	assert(not samples.is_empty())
	var sorted := samples.duplicate()
	sorted.sort()
	var total := 0.0
	for sample in samples:
		total += sample
	return {"min": sorted.front(), "mean": total / samples.size(),
		"p50": sorted[ceili(samples.size() * 0.5) - 1],
		"p95": sorted[ceili(samples.size() * 0.95) - 1], "max": sorted.back(), "samples": samples.size()}


func _measure() -> void:
	var setup_start := Time.get_ticks_usec()
	var setups := []
	for index in options.runs:
		var waves := []
		for lane in ["west", "east", "north", "south"]:
			waves.append({"tick": 60, "approach": lane, "enemy": "runner", "count": 16, "spacing": 60})
		var fixture := Fixture.new(Fixture.wave_configuration(waves, {"seed": options.seed + index}))
		fixture.mount(root, false, null, Profiled)
		fixtures.append(fixture)
		setups.append(_populate(fixture))
	await physics_frame
	var setup_usec := Time.get_ticks_usec() - setup_start
	for i in options.warmup:
		_step_all()
		await physics_frame
	var batches := []
	var ticks := []
	var phases := []
	var counts := []
	for index in options.runs:
		ticks.append([])
		phases.append({})
		counts.append([])
	var memory_start := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var measured_start := Time.get_ticks_usec()
	for i in options.ticks:
		var batch_start := Time.get_ticks_usec()
		for index in fixtures.size():
			var fixture := fixtures[index]
			var start := Time.get_ticks_usec()
			_step(fixture)
			ticks[index].append(Time.get_ticks_usec() - start)
			for phase in fixture.run.phase_usec:
				if not phases[index].has(phase):
					phases[index][phase] = []
				phases[index][phase].append(fixture.run.phase_usec[phase])
		batches.append(Time.get_ticks_usec() - batch_start)
		for index in fixtures.size():
			counts[index].append(_counts(fixtures[index]))
		await physics_frame
	var elapsed_usec := Time.get_ticks_usec() - measured_start
	var reports := []
	for index in fixtures.size():
		var phase_report := {}
		for phase in phases[index]:
			phase_report[phase] = distribution(phases[index][phase])
		var count_report := {}
		for key in counts[index][0]:
			count_report[key] = distribution(counts[index].map(func(value): return value[key]))
		reports.append({"seed": options.seed + index, "setup": setups[index],
			"configuration": fixtures[index].configuration.snapshot(),
			"tick_usec": distribution(ticks[index]), "phase_usec": phase_report,
			"counts": count_report, "final": _counts(fixtures[index])})
	var report := {"schema": 1, "engine": Engine.get_version_info(), "options": options,
		"display": DisplayServer.get_name(), "setup_usec": setup_usec, "elapsed_usec": elapsed_usec,
		"batch_tick_usec": distribution(batches), "runs": reports,
		"memory": {"godot_static_start_bytes": memory_start,
			"godot_static_end_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
			"godot_static_peak_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC_MAX))},
		"method": "Sequential authority ticks in separate World2D spaces; await one physics frame per batch. Microseconds around step include commands and synchronous event subscribers. Counts sampled after each batch; nearest-rank quantiles. Warmup excluded. Phase timers cover controller callbacks; batch timer excludes count/report collection and physics-frame wait. Elapsed includes both.",
		"coverage": {"defenders_per_run": 1, "control": "scripted stationary movement command; aim rotates every 30 ticks; no hardware input",
			"enemies": "Production Runner physics/navigation/targeting/contact/building attacks; controlled nonoverlapping grid placements; initial current HP set to 1000000 to sustain the horde, ordinary scheduled entrants retain authored HP",
			"defender_hp": "Controlled runtime maximum-HP source plus 1000000 current HP for survival; authored configuration unchanged",
			"pickups": "Controlled stationary XP/BP tokens; production collection and later rewards enabled",
			"projectiles": "0: core turret hits resolve immediately; beams are presentation only; live projectile simulation unavailable",
			"unavailable": "4–8 live participants (KB-54), remote clients (KB-84), rendered horde and deployment capacity. Initial 500-enemy size is an engineering proposal, not a product capacity rule."}}
	for fixture in fixtures:
		fixture.dispose()
	await process_frame
	print("HORDE_REPORT=" + JSON.stringify(report))
	quit()


func _populate(fixture: Fixture) -> Dictionary:
	var candidates: Array[Vector2] = []
	for y in range(24, 704, 24):
		for x in range(24, 1260, 24):
			var point := Vector2(x, y)
			if point.distance_to(fixture.run.player.position) > 128:
				candidates.append(point)
	var random := RandomNumberGenerator.new()
	random.seed = fixture.configuration.snapshot().seed
	# Local Fisher-Yates avoids process-global Array.shuffle randomness.
	for i in range(candidates.size() - 1, 0, -1):
		var j := random.randi_range(0, i)
		var swap := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var rejected := {}
	var attempted := 0
	var accepted := 0
	for point in candidates:
		if accepted >= options.enemies:
			break
		attempted += 1
		var error := fixture.actor_at(point)
		if not error.is_empty():
			rejected[error] = rejected.get(error, 0) + 1
			continue
		var actor = fixture.run.runners.back()
		var endurance = actor.stats.create_source("benchmark endurance")
		endurance.replace_modifiers([{"stat": "max_hp", "op": "flat", "value": 1000000 - actor.stats.value("max_hp")}])
		actor.health.reset_for_setup(1000000)
		accepted += 1
	assert(accepted == options.enemies, "Not enough legal fixture placements")
	var endurance = fixture.run.player.stats.create_source("benchmark endurance")
	endurance.replace_modifiers([{"stat": "max_hp", "op": "flat", "value": 1000000 - fixture.run.player.stats.value("max_hp")}])
	fixture.run.player.health.reset_for_setup(1000000)
	for i in options.pickups:
		fixture.run.drops.tokens.append({"kind": "xp" if i % 2 == 0 else "bp", "amount": 1,
			"point": candidates[i % candidates.size()], "serial": -1 - i})
	return {"attempted_placements": attempted, "accepted_placements": accepted, "rejected_placements": rejected,
		"placement_backlog": options.enemies - accepted, "initial": _counts(fixture)}


func _step_all() -> void:
	for fixture in fixtures:
		_step(fixture)


func _step(fixture: Fixture) -> void:
	assert(not fixture.run.defeated and not fixture.context.closed)
	fixture.run.controls.aim = Vector2.RIGHT.rotated(floori(fixture.context.clock.tick / 30.0) * PI / 2)
	fixture.move_at(fixture.context.clock.tick + 1, Vector2.ZERO)
	fixture.step()


func _counts(fixture: Fixture) -> Dictionary:
	var run := fixture.run
	var due := 0
	var attempted := 0
	var future := 0
	for i in run.schedule.waves.size():
		var wave: Dictionary = run.schedule.waves[i]
		var arrived := mini(wave.count, maxi(0, floori((run.ticks - wave.tick) / float(wave.spacing)) + 1))
		due += arrived
		future += wave.count - arrived
		attempted += run.schedule.spawned[i]
	var rejected: int = run.events.filter(func(event): return event.size() > 1 and event[1] is String and event[1] == "rejected").size()
	return {"defenders": 1, "enemies": run.runners.size(), "actors": 1 + run.runners.size(),
		"projectiles": 0, "pickups": run.drops.tokens.size(), "tick": run.ticks,
		"scheduled_due": due, "scheduled_attempts": attempted, "rejected_entries": rejected,
		"scheduled_accepted": attempted - rejected, "due_backlog": maxi(0, due - attempted), "future_arrivals": future,
		"semantic_events": run.context.events_after().size()}
