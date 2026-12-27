extends "res://core/session/run_service.gd"

# This producer schedules authored applications on authority phases. Effect timers,
# damage, expiry and spread all belong to the production services.
var _run: WeakRef
var _probe: WeakRef
var stage := -1
var elapsed := 0
var late_chill := "pending"
var _pending := false
var _started := 0
var _source: RefCounted
var targets: Array[WeakRef] = []


func _init(run: Node, probe: Node) -> void:
	_run = weakref(run)
	_probe = weakref(probe)


func request_next_case() -> void:
	_pending = true


func _spawn(point: Vector2, moving := false) -> CharacterBody2D:
	var run: Node = _run.get_ref()
	var probe: Node = _probe.get_ref()
	var variant: Dictionary = run.Content.default_enemy.duplicate(true)
	variant.stats.max_hp = probe.settings.target_hp
	variant.stats.move_speed = probe.settings.moving_speed if moving else 0.0
	variant.contact = 0
	variant.melee = 0
	var actor := preload("res://gameplay/enemies/runner.gd").new(variant)
	actor.Content = run.Content
	actor.position = point
	actor.serial = run.next_serial
	run.next_serial += 1
	run.get_node("World").add_child(actor)
	run.runners.append(actor)
	run.enemy_status_target(actor)
	targets.append(weakref(actor))
	return actor


func _start() -> void:
	var run: Node = _run.get_ref()
	var probe: Node = _probe.get_ref()
	if _source:
		run.statuses.retire_source(_source)
	for actor in run.runners.duplicate():
		actor.get_parent().remove_child(actor)
		actor.queue_free()
	targets.clear()
	stage = (stage + 1) % 3
	_started = run.ticks
	elapsed = 0
	late_chill = "pending"
	for site in run.Content.turrets:
		run.weapons.set_building_deadline(run.get_node("World").buildings.id_at(site), run.ticks + 100000)
	for participant in run.participants:
		participant.swing_ready = run.ticks + 100000
		run.statuses.clear_effects(participant.status_target)
	run.player.place(probe.get_node("SafeDefender").position)
	_source = run.statuses.create_source("fixture", "Controlled fire and ice source", run.defender_entity_id,
		run.participant_id, {"power": 1.0, "mind": 1.0, "luck": 0.0})
	match stage:
		0:
			_spawn(probe.get_node("FireTarget").position)
		1:
			_spawn(probe.get_node("ChillTarget").position, true)
		2:
			var source := _spawn(probe.get_node("SpreadSource").position)
			_spawn(probe.get_node("TouchTarget").position)
			_spawn(probe.get_node("GapTarget").position)
			run.player.place(probe.get_node("TouchDefender").position)
			assert(run.statuses.apply(_source, source.status_target, probe.settings.spread).accepted)


func advance_phase(phase: StringName, _tick: int, _delta: float) -> void:
	if phase != &"commands" or _run.get_ref() == null or _probe.get_ref() == null:
		return
	if _pending:
		_pending = false
		_start()
	if stage < 0:
		return
	var run: Node = _run.get_ref()
	var probe: Node = _probe.get_ref()
	elapsed = run.ticks - _started
	if targets.is_empty() or targets[0].get_ref() == null:
		return
	var actor: CharacterBody2D = targets[0].get_ref()
	if stage == 0 and elapsed == probe.settings.pit_contact_ticks:
		actor.position = probe.get_node("FireExit").position
	if stage == 1 and elapsed in probe.settings.chill_application_ticks:
		var result: Dictionary = run.statuses.attempt(_source, actor.status_target,
			{"effect": probe.settings.chill.snapshot(), "chance": 1.0, "cooldown_ticks": 0}, 0.0)
		if elapsed == probe.settings.chill_application_ticks.back():
			late_chill = result.code


func shutdown() -> void:
	targets.clear()
	_pending = false
	_run = null
	_probe = null
