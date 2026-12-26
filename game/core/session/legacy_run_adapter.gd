extends "res://core/session/run_service.gd"

const INPUT_MAX_AGE_TICKS := 15
var _run: WeakRef


func _init(run: Node) -> void:
	_run = weakref(run)


func execute(command: Command) -> Result:
	var run: Node = _run.get_ref() if _run else null
	if run == null:
		return Result.new(false, &"run_closed")
	if command.operation not in [&"move", &"control"]:
		return Result.new(false, &"unsupported_operation")
	var participant = run.participant_for(command.participant_id)
	if participant == null or not participant.active:
		return Result.new(false, &"participant_inactive")
	if command.entity_id == null or not command.entity_id.same(participant.entity_id):
		return Result.new(false, &"invalid_target")
	var payload := command.payload
	if not payload.get("direction") is Vector2 or payload.direction.length_squared() > 1.00001:
		return Result.new(false, &"invalid_direction")
	if command.operation == &"control":
		if payload.size() not in [4, 5] or not payload.get("aim") is Vector2 or not is_equal_approx(payload.aim.length(), 1.0) or not payload.get("repair") is bool or not payload.get("sample_tick") is int or (payload.has("upgrade") and not payload.upgrade is bool):
			return Result.new(false, &"invalid_control")
		if payload.sample_tick > run.ticks or payload.sample_tick < run.ticks - INPUT_MAX_AGE_TICKS or payload.sample_tick <= participant.last_sample_tick:
			return Result.new(false, &"stale_input")
	elif payload.size() != 1:
		return Result.new(false, &"invalid_direction")
	# A packet batch cannot buy extra simulation time, including through the tooling port.
	if participant.last_control_tick == run.ticks:
		return Result.new(false, &"input_already_applied")
	participant.last_control_tick = run.ticks
	if command.operation == &"control":
		participant.last_sample_tick = payload.sample_tick
		participant.actor.point_toward(payload.aim)
		participant.repair_held = payload.repair
		participant.upgrade_held = payload.get("upgrade", false)
	participant.direction = payload.direction.limit_length()
	var before: Vector2 = participant.actor.position
	var can_move: bool = run.statuses.allows(participant.status_target, "move")
	participant.actor.walk(participant.direction * participant.stats.value("move_speed") if can_move else Vector2.ZERO)
	participant.movement += participant.actor.position - before
	return Result.new(true, &"accepted")


func advance_phase(phase: StringName, tick: int, delta: float) -> void:
	var run: Node = _run.get_ref() if _run else null
	if run:
		if phase == &"commands":
			for participant in run.participants:
				if tick - participant.last_sample_tick > INPUT_MAX_AGE_TICKS:
					participant.direction = Vector2.ZERO
					participant.repair_held = false
					participant.upgrade_held = false
					if participant.actor:
						participant.actor.velocity = Vector2.ZERO
		run.advance_phase(phase, tick, delta)


func read_model() -> Dictionary:
	var run: Node = _run.get_ref() if _run else null
	if run == null:
		return {}
	var participants: Array[Dictionary] = []
	for participant in run.participants:
		participants.append(participant.snapshot())
	# Keep the existing primary-seat projection for the accepted solo consumers.
	var primary: Dictionary = participants[0]
	return {
		"ticks": run.ticks, "hp": primary.health.hp, "xp": primary.xp, "bp": run.team.bp,
		"defeated": run.defeated, "position": primary.position, "aim": primary.aim,
		"map_id": run.Content.arena.id, "paused": run.context.clock.paused,
		"stats": primary.stats, "health": primary.health, "loadout": primary.loadout, "weapon": primary.weapon,
		"play_mode": run.context.config.play_mode, "starting_count": participants.size(),
		"participants": participants, "statuses": run.statuses.read_model(),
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
		run.rules.clear_pending_hits()
		run.loadouts.shutdown()
		run.statuses.shutdown() # Revoke temporary sources before their stat/health owners close.
		for participant in run.participants:
			participant.shutdown()
		for runner in run.runners:
			runner.shutdown_stats()
		run.get_node("World").shutdown()
		if run.has_node("HUD"):
			run.get_node("HUD").hide()
		run.runners.clear()
		run.drops.shutdown()
	_run = null
