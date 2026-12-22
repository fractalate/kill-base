extends Node

signal defeat

const Schedule := preload("res://gameplay/spawning/schedule.gd")

const Runner := preload("res://gameplay/enemies/runner.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const RunContext := preload("res://core/session/run_context.gd")
const RunCommand := preload("res://core/session/command.gd")
const Ids := preload("res://core/session/ids.gd")
const LegacyAdapter := preload("res://core/session/legacy_run_adapter.gd")

var configuration: RunContext.Config
var presentation_enabled := true
var rules: RefCounted
var _movement := Vector2.ZERO
var _before_move := Vector2.ZERO
var context: RunContext
var participant_id: Ids.ParticipantId
var defender_entity_id: Ids.EntityId

@onready var player := $World/Defender
var scenario_script: Script
var extension: Node
var run_seed := 1
var schedule := Schedule.new()
var controls := preload("res://core/input/local_input.gd").new(1)
var _menu_open := true
var _focused := true
var _fixture_ticks := 0
var ticks: int:
	get: return context.clock.tick if context else _fixture_ticks
	set(value):
		if context:
			context.clock._tick = value # Legacy diagnostic fixtures only. Gameplay advances via step().
		else:
			_fixture_ticks = value
var runners: Array[Runner] = []
var events: Array = []
var next_serial := 0
var team := preload("res://gameplay/progression/team.gd").new()
var drops := preload("res://gameplay/pickups/drops.gd").new()
var repair_target := Rect2()
var repair_ticks := 0
var site_blocked := false
var repair_origin := Vector2.INF
var turret_ready := {}
var defeated := false
var _multiplayer_run := false
var rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	if configuration:
		Content = ContentSource.new(configuration)
	var world := get_node("World")
	world.Content = Content
	world.presentation_enabled = presentation_enabled
	var defender := get_node("World/Defender")
	defender.Content = Content
	defender.configure_stats(Content.config.play_mode)
	defender.weapon = Content.weapon
	defender.presentation_enabled = presentation_enabled
	schedule.Content = Content
	schedule.entry_rejected.connect(_entry_rejected)
	if not scenario_script:
		schedule.waves = Content.waves
	drops.Content = Content
	if not presentation_enabled:
		for path in ["HUD", "World/Standing", "World/Combat"]:
			var view := get_node(path)
			view.get_parent().remove_child(view)
			view.free()


func _ready() -> void:
	if presentation_enabled:
		Input.joy_connection_changed.connect(_connection_changed)
	set_physics_process(false)
	# Setting defaults, then map-specific behavior, then optional overrides.
	for source in [Content.setting, Content.arena]:
		if source.has_method("configure_run"):
			source.configure_run(self)
	if scenario_script:
		scenario_script.configure(self)
	if extension:
		$World.add_child(extension)
	if configuration:
		run_seed = configuration.snapshot().seed
	rng.seed = run_seed
	events.append(["seed", rng.seed])
	rules = preload("res://core/simulation/prototype_rules.gd").new(self)
	var error := schedule.prepare($World)
	if not error.is_empty():
		push_error(error)


func start(is_multiplayer_run: bool) -> void:
	# Session mode stays fixed even if a player disconnects.
	_ensure_context(is_multiplayer_run)
	if context.closed:
		return
	if presentation_enabled:
		$HUD.visible = true
	set_physics_process(true)


func _ensure_context(is_multiplayer_run: bool) -> void:
	if context != null:
		return
	_multiplayer_run = is_multiplayer_run
	var frozen := configuration
	if frozen == null:
		var values := Content.config.snapshot()
		values.play_mode = "multiplayer" if is_multiplayer_run else "solo"
		values.seed = run_seed
		frozen = RunContext.Config.new(values)
	context = RunContext.new(frozen)
	Content.config = context.config
	_multiplayer_run = context.config.play_mode == "multiplayer"
	# Diagnostics without an explicit config establish their final mode at Start.
	if configuration == null and is_multiplayer_run:
		player.configure_stats(context.config.play_mode)
	context.clock._tick = _fixture_ticks
	rng = context.random.stream("waves")
	if presentation_enabled:
		$World/Combat.attach(context)
	participant_id = context.participant_ids().front()
	defender_entity_id = context.register_entity(participant_id)
	var bound := context.bind(&"legacy", LegacyAdapter.new(self))
	assert(bound)


func _exit_tree() -> void:
	schedule.shutdown()
	if context:
		context.shutdown()


func set_menu_open(open: bool) -> void:
	if context and context.closed:
		return
	_menu_open = open
	if context:
		context.set_paused(open)
	_clear_input(_multiplayer_run)
	if not _multiplayer_run:
		set_physics_process(not open and not defeated)


func _clear_input(cancel_work := true) -> void:
	controls.clear_held()
	if cancel_work:
		_cancel_repair()
	if extension:
		extension.clear_input()


func _connection_changed(id: int, connected: bool) -> void:
	if not connected:
		if controls.device == id:
			_cancel_repair()
		controls.disconnect_pad(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_clear_input()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _input(event: InputEvent) -> void:
	if _focused and not _menu_open:
		controls.handle(event)
		if not controls.repair_held:
			repair_ticks = 0
		if extension:
			extension.handle(event, controls.device)


func _physics_process(_delta: float) -> void:
	_ensure_context(_multiplayer_run)
	if context.closed or context.clock.paused or defeated:
		return
	context.enqueue(RunCommand.new(context.id, participant_id, &"legacy", &"move", {"direction": controls.movement()}, defender_entity_id))
	context.step()
	if presentation_enabled:
		_update_hud()


func advance_phase(phase: StringName, _tick: int, delta: float) -> void:
	match phase:
		&"commands":
			_movement = player.position - _before_move
		&"expiry":
			schedule.dispatch(ticks, rng, $World, spawn_entry)
		&"movement_targeting":
			var recovered: Dictionary = player.health.advance_recovery(delta)
			if not recovered.is_empty() and recovered.applied > 0:
				semantic(&"defender_recovered", recovered)
			controls.update_aim(player.position)
			player.point_toward(controls.aim)
			if extension:
				extension.advance(player)
			for runner in runners:
				runner.health.advance_recovery(delta)
				runner.pushed_contact = runner.touching(player.ground.hitbox())
				if runner.pushed_contact:
					runner.yield_to_player(_movement, player.position)
				runner.advance($World, player.position, core_alive(), delta, player.ground.size)
		&"attacks_hits":
			if not extension or extension.combat_enabled():
				rules._attacks()
			rules._resolve_hits()
		&"deaths_rewards":
			if not extension or extension.combat_enabled():
				rules._resolve_rewards()
		&"building_work":
			rules._maintain()
		&"outcome":
			if extension:
				extension.after_hits()
			rules.evaluate_outcome()


func _update_hud() -> void:
	player.modulate = Color("ff9494") if ticks < player.flash_until else Color.WHITE
	$World/Combat.refresh()
	for runner in runners:
		if $World.catalog.first_visible(runner, Content.bounds):
			events.append([ticks, "first_visible", runner.serial, runner.entry_id, runner.position])
	$HUD.refresh(self)


func semantic(kind: StringName, data: Dictionary) -> void:
	_ensure_context(_multiplayer_run)
	context.emit_event(kind, data)


func core_alive() -> bool:
	return $World.hp[Content.core_site] > 0


func damage_structure(rect: Rect2, amount: int, source: Variant) -> void:
	rules.damage_structure(rect, amount, source)


func _cancel_repair() -> void:
	if rules:
		rules._cancel_repair()


func _nearest_damage() -> Rect2:
	return rules._nearest_damage()


func _maintain() -> void:
	rules._maintain()


func _entry_rejected(details: Dictionary) -> void:
	events.append([ticks, "rejected", details.reason])
	semantic(&"enemy_entry_rejected", details)


func spawn_entry(id: String, variant: Dictionary, spawn: Vector2, stepped: bool, generated: Dictionary = {}) -> String:
	var error: String = $World.entry_error(id, variant, spawn, [variant.sprite], generated)
	if not error.is_empty():
		events.append([ticks, "rejected", error])
		return error
	var runner := Runner.new(variant)
	runner.Content = Content
	runner.serial = next_serial
	next_serial += 1
	runner.position = spawn
	$World.add_child(runner)
	runner.begin_entry($World, id, stepped, generated)
	runners.append(runner)
	events.append([ticks, "spawn", runner.serial, id, spawn])
	semantic(&"enemy_spawned", {"serial": runner.serial, "approach": id, "position": spawn})
	return ""


func reset_combat() -> void:
	_cancel_repair()
	player.xp = 0
	team.bp = 0
	drops.tokens.clear()
	turret_ready.clear()
	player.swing_ready = ticks
	if presentation_enabled:
		$World/Combat.reset()


func _attacks() -> void:
	rules._attacks()


func _resolve_rewards() -> void:
	rules._resolve_rewards()


func _resolve_hits() -> void:
	rules._resolve_hits()


func _contact(runner: Runner) -> void:
	rules._contact(runner)
