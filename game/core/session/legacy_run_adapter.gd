extends "res://core/session/run_service.gd"

var _run: WeakRef


func _init(run: Node) -> void:
	_run = weakref(run)


func execute(command: Command) -> Result:
	var run: Node = _run.get_ref() if _run else null
	if run == null:
		return Result.new(false, &"run_closed")
	if command.operation != &"move":
		return Result.new(false, &"unsupported_operation")
	if command.entity_id == null or not command.entity_id.same(run.defender_entity_id):
		return Result.new(false, &"invalid_target")
	var payload := command.payload
	if payload.size() != 1 or not payload.get("direction") is Vector2 or payload.direction.length_squared() > 1.00001:
		return Result.new(false, &"invalid_direction")
	run._before_move = run.player.position
	run.player.walk(payload.direction.limit_length() * run.player.stats.value("move_speed"))
	return Result.new(true, &"accepted")


func advance_phase(phase: StringName, tick: int, delta: float) -> void:
	var run: Node = _run.get_ref() if _run else null
	if run:
		run.advance_phase(phase, tick, delta)


func read_model() -> Dictionary:
	var run: Node = _run.get_ref() if _run else null
	if run == null:
		return {}
	return {
		"ticks": run.ticks,
		"hp": run.player.hp,
		"xp": run.player.xp,
		"bp": run.team.bp,
		"defeated": run.defeated,
		"position": run.player.position,
		"aim": run.player.aim,
		"map_id": run.Content.arena.id,
		"paused": run.context.clock.paused,
		"stats": run.player.stats.snapshot(),
		"health": run.player.health.snapshot(),
		"loadout": run.player.stat_sources.snapshot(),
		"weapon": {
			"id": run.player.weapon.id,
			"range": run.player.weapon.reach,
			"base_interval_ticks": run.player.weapon.interval,
			"effective_interval_ticks": run.player.stats.attack_interval_ticks(run.player.weapon.interval),
			"next_attack_tick": run.player.swing_ready,
		},
	}


func shutdown() -> void:
	var run: Node = _run.get_ref() if _run else null
	if run != null:
		run.set_physics_process(false)
		run.set_process_input(false)
		run._clear_input()
		if Input.joy_connection_changed.is_connected(run._connection_changed):
			Input.joy_connection_changed.disconnect(run._connection_changed)
		run.schedule.shutdown()
		run.player.shutdown_stats()
		for runner in run.runners:
			runner.shutdown_stats()
		run.get_node("World").shutdown()
		if run.has_node("HUD"):
			run.get_node("HUD").hide()
		run.runners.clear()
		run.drops.tokens.clear()
		run.turret_ready.clear()
	_run = null
