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
const StatusRuntime := preload("res://gameplay/status/runtime.gd")
const Loadouts := preload("res://gameplay/equipment/loadouts.gd")
const Combat := preload("res://gameplay/combat/health_service.gd")
const Casualties := preload("res://gameplay/combat/casualties.gd")
const Weapons := preload("res://gameplay/equipment/weapon_runtime.gd")
const Gear := preload("res://gameplay/equipment/gear_runtime.gd")
var building_work: RefCounted
var gear: Gear
var weapons: Weapons
var casualties: Casualties
var combat: Combat
var building_entities := {}
var loadouts: Loadouts
var statuses: StatusRuntime
var building_status_targets := {}
var context: RunContext
var participant_id: Ids.ParticipantId
var defender_entity_id: Ids.EntityId

const Participant := preload("res://gameplay/defenders/participant.gd")
const Defender := preload("res://gameplay/defenders/defender.gd")
const LocalInput := preload("res://core/input/local_input.gd")
var participants: Array[Participant] = []
# Primary local-seat conveniences for the existing solo HUD and diagnostic scenarios.
var player: CharacterBody2D:
	get: return participants[0].actor if not participants.is_empty() else null
var local_inputs := {}
var participant_menus := {}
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
var repair_target: Rect2:
	get: return participants[0].repair_target
	set(value): participants[0].repair_target = value
var repair_ticks: int:
	get: return participants[0].repair_ticks
	set(value): participants[0].repair_ticks = value
var site_blocked: bool:
	get: return participants[0].site_blocked
	set(value): participants[0].site_blocked = value
var repair_origin: Vector2:
	get: return participants[0].repair_origin
	set(value): participants[0].repair_origin = value
var defeated := false
var _multiplayer_run := false
var rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	if configuration:
		Content = ContentSource.new(configuration)
	var world := get_node("World")
	world.Content = Content
	world.presentation_enabled = presentation_enabled
	for entry in Content.config.starting_lineup:
		var profile := Content.data(entry.defender_id)
		var participant := Participant.new(entry, profile, Content.config.play_mode)
		participants.append(participant)
		var defender: CharacterBody2D
		if participants.size() == 1:
			defender = get_node("World/Defender")
		else:
			defender = CharacterBody2D.new()
			defender.set_script(Defender)
			defender.name = "Defender%d" % participants.size()
			defender.z_index = 3
		defender.Content = Content
		defender.participant = participant
		defender.presentation_enabled = presentation_enabled
		participant.attach(defender)
		defender.tree_exiting.connect(_actor_exiting.bind(participant))
		if defender.get_parent() == null:
			world.add_child(defender)
		var input := controls if participants.size() == 1 else LocalInput.new(participants.size())
		if Content.config.starting_lineup.size() > 1:
			input.keyboard_mouse_enabled = participants.size() == 1
			input.pad_enabled = participants.size() > 1
			input.assigned_device = participants.size() - 2
		local_inputs[participant.slot] = input
		participant_menus[participant.slot] = false
	schedule.Content = Content
	schedule.entry_rejected.connect(_entry_rejected)
	if not scenario_script:
		schedule.waves = Content.waves
	drops.Content = Content
	if not presentation_enabled:
		for path in ["HUD", "World/Standing", "World/Combat", "World/StatusDisplay"]:
			var view := get_node(path)
			view.get_parent().remove_child(view)
			view.free()


func _ready() -> void:
	_place_additional_defenders()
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


func _place_additional_defenders() -> void:
	var occupied: Array[Rect2] = [player.ground.footprint()]
	for participant in participants.slice(1):
		var placed := false
		# Preserve the authored first spawn; find nearby clear footprints for extra DEBUG seats.
		for radius in range(1, 32):
			for offset in [Vector2(-radius, 0), Vector2(radius, 0), Vector2(0, radius), Vector2(0, -radius)]:
				var point: Vector2 = Vector2(Content.spawn_rect.get_center()) + offset * (Vector2(participant.definition.size) + Vector2(8, 8))
				var box := Rect2(point - Vector2(participant.definition.size) / 2, participant.definition.size)
				if not Rect2(Content.bounds).encloses(box) or occupied.any(func(other): return box.intersects(other)):
					continue
				var variant := {"id": participant.definition_id, "size": participant.definition.size}
				if not $World.spawn_error(participant.slot, variant, point, point).is_empty():
					continue
				participant.actor.place(point)
				occupied.append(box)
				placed = true
				break
			if placed:
				break
		assert(placed, "No clear starting footprint for " + participant.slot)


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
		for participant in participants:
			participant.shutdown()
			participant.stat_sources = Participant.Sources.new(participant.definition_id, participant.definition, context.config.play_mode)
			participant.stats = participant.stat_sources.stats
			participant.health = Participant.Health.new(participant.stats)
	context.clock._tick = _fixture_ticks
	rng = context.random.stream("waves")
	if presentation_enabled:
		$World/Combat.attach(context)
	statuses = StatusRuntime.new(context)
	assert(context.bind(&"statuses", statuses))
	combat = Combat.new(context, Content.setting.data.combat)
	assert(context.bind(&"combat", combat))
	assert(statuses.bind_combat(combat))
	casualties = Casualties.new(context, combat, participants, Content.setting.data.settlement.effects_per_tick)
	assert(context.bind(&"casualties", casualties))
	casualties.casualty_settled.connect(_casualty_settled)
	drops.diagnostics = events
	casualties.reward_ready.connect(drops.record_death)
	var ids := context.participant_ids()
	schedule.participant_ids.assign(ids.map(func(identity): return identity.serial))
	for index in participants.size():
		var participant := participants[index]
		participant.id = ids[index]
		participant.round_number = index + 1
		participant.status_target = statuses.register_target(participant.id, "defender", participant.stats)
		assert(participant.status_target != null)
		if participant.actor:
			participant.entity_id = context.register_entity(participant.id)
			assert(combat.register_actor(participant.entity_id, participant.health, participant.stats))
			assert(statuses.bind_entity(participant.status_target, participant.entity_id))
			casualties.register_actor(participant.entity_id, participant.actor, "defender")
	loadouts = Loadouts.new(context, participants)
	var loadouts_bound := context.bind(&"loadouts", loadouts)
	assert(loadouts_bound)
	weapons = Weapons.new(context, combat, loadouts, statuses, participants, $World, runners, enemy_status_target)
	assert(context.bind(&"weapons", weapons))
	gear = Gear.new(context, loadouts, weapons, statuses, participants)
	assert(context.bind(&"gear", gear))
	for site: Rect2 in $World.structures:
		var entity := context.register_entity()
		building_entities[site] = entity
		building_status_targets[site] = statuses.register_target(entity, "building")
		assert(combat.register_building(entity, $World, site, Content.building_at(site).stats))
		casualties.register_building(entity, site)
	building_work = preload("res://gameplay/buildings/action_service.gd").new(context, $World, participants,
		team, combat, building_entities, _rebuild_actors, maintenance_allowed, _rebuild_contacts, events)
	assert(context.bind(&"buildings", building_work))
	participant_id = participants[0].id
	defender_entity_id = participants[0].entity_id
	$World.target_participants = _target_participants
	var bound := context.bind(&"legacy", LegacyAdapter.new(self))
	assert(bound)


func maintenance_allowed() -> bool:
	return not defeated and core_alive() and (not extension or extension.maintenance())


func _rebuild_actors() -> Array:
	return actors() + runners.filter(func(runner): return runner.hp > 0)


func _rebuild_contacts() -> void:
	for runner in runners:
		rules._contact(runner)
		if context.closed:
			return


func _exit_tree() -> void:
	schedule.shutdown()
	if context:
		context.shutdown()
	else:
		for participant in participants:
			participant.shutdown()


func set_menu_open(open: bool, id: Ids.ParticipantId = null) -> void:
	if context and context.closed:
		return
	var participant := participant_for(id) if id else participants[0]
	if participant == null:
		return
	_menu_open = open
	if context:
		context.set_paused(open)
	if _multiplayer_run:
		set_participant_menu_open(participant.id, open)
	else:
		participant_menus[participants[0].slot] = open
		_clear_input(false)
	if not _multiplayer_run:
		set_physics_process(not open and not defeated)


func participant_for(id: Ids.ParticipantId) -> Participant:
	for participant in participants:
		if participant.id and participant.id.same(id):
			return participant
	return null


func local_participant_for_event(event: InputEvent) -> Participant:
	for participant in participants:
		if participant.connected and local_inputs.has(participant.slot) and local_inputs[participant.slot].owns_event(event):
			return participant
	return null


func actors() -> Array[CharacterBody2D]:
	var result: Array[CharacterBody2D] = []
	for participant in participants:
		if participant.active:
			result.append(participant.actor)
	return result


func _target_participants() -> Array:
	var result: Array = []
	for participant in participants:
		if participant.active:
			result.append({"id": "participant:%020d" % participant.id.serial, "kind": "defender",
				"participant_id": participant.id.serial, "entity_id": participant.entity_id.serial,
				"position": participant.actor.position, "eligible": true})
	return result


func _actor_exiting(participant: Participant) -> void:
	if context and participant.entity_id:
		casualties.retire_target(participant.entity_id)
		statuses.retire_entity_sources(participant.entity_id)
		combat.retire_target(participant.entity_id)
		context.remove_entity(participant.entity_id)
	participant.detach()
	if local_inputs.has(participant.slot):
		local_inputs[participant.slot].clear_held()


func remove_participant_actor(id: Ids.ParticipantId, disconnected := false) -> bool:
	var participant := participant_for(id)
	if participant == null or context.closed:
		return false
	if disconnected:
		participant.mark_disconnected()
	var body := participant.actor
	if body:
		body.get_parent().remove_child(body)
		body.queue_free()
	return true


func set_participant_menu_open(id: Ids.ParticipantId, open: bool) -> void:
	var participant := participant_for(id)
	if participant == null:
		return
	participant_menus[participant.slot] = open
	participant.clear_intent()
	if local_inputs.has(participant.slot):
		local_inputs[participant.slot].clear_held()


func bind_local_input(id: Ids.ParticipantId, keyboard_mouse: bool, pad_device := -1) -> bool:
	var participant := participant_for(id)
	if participant == null or not participant.active or pad_device < -1:
		return false
	for slot in local_inputs:
		if slot == participant.slot:
			continue
		var other: LocalInput = local_inputs[slot]
		if (keyboard_mouse and other.keyboard_mouse_enabled) or (pad_device >= 0 and other.pad_enabled and (other.assigned_device == -1 or other.assigned_device == pad_device)):
			return false
	var input := LocalInput.new(participant.round_number)
	input.keyboard_mouse_enabled = keyboard_mouse
	input.pad_enabled = pad_device >= 0
	input.assigned_device = pad_device
	local_inputs[participant.slot] = input
	if participant == participants[0]:
		controls = input
	participant.clear_intent()
	return true


func unbind_local_input(id: Ids.ParticipantId) -> void:
	var participant := participant_for(id)
	if participant == null:
		return
	if local_inputs.has(participant.slot):
		local_inputs[participant.slot].clear_held()
	local_inputs.erase(participant.slot)
	participant.clear_intent()


func _clear_input(cancel_work := true) -> void:
	for input in local_inputs.values():
		input.clear_held()
	for participant in participants:
		participant.direction = Vector2.ZERO
		participant.movement = Vector2.ZERO
		participant.repair_held = false
		participant.upgrade_held = false
		if participant.actor:
			participant.actor.velocity = Vector2.ZERO
		if cancel_work:
			participant.cancel_work()
	if extension:
		extension.clear_input()


func _clear_local_input() -> void:
	for participant in participants:
		if local_inputs.has(participant.slot):
			local_inputs[participant.slot].clear_held()
			participant.clear_intent()
	if extension:
		extension.clear_input()


func _connection_changed(id: int, connected: bool) -> void:
	if connected:
		return
	for participant in participants:
		if local_inputs.has(participant.slot):
			var input: LocalInput = local_inputs[participant.slot]
			if input.device == id and input.using_pad:
				participant.clear_intent()
			input.disconnect_pad(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_clear_local_input()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _input(event: InputEvent) -> void:
	if not _focused:
		return
	for participant in participants:
		if participant.active and not participant_menus[participant.slot] and local_inputs.has(participant.slot):
			local_inputs[participant.slot].handle(event)
	if extension and not _menu_open:
		extension.handle(event, controls.device)


func enqueue_local_inputs(excluded: Array = []) -> void:
	for participant in participants:
		if not participant.active or participant.id.serial in excluded or not local_inputs.has(participant.slot):
			continue
		var input: LocalInput = local_inputs[participant.slot]
		var blocked: bool = not _focused or participant_menus[participant.slot]
		if not blocked:
			input.update_aim(participant.actor.position)
		context.enqueue(RunCommand.new(context.id, participant.id, &"legacy", &"control", {
			"direction": Vector2.ZERO if blocked else input.movement(),
			"aim": participant.aim if blocked else input.aim,
			"repair": false if blocked else input.repair_held, "upgrade": false if blocked else input.upgrade_held, "sample_tick": ticks,
		}, participant.entity_id))


func _physics_process(_delta: float) -> void:
	_ensure_context(_multiplayer_run)
	if context.closed or context.clock.paused or defeated:
		return
	enqueue_local_inputs()
	context.step()
	if presentation_enabled and not context.closed:
		_update_hud()


func advance_phase(phase: StringName, _tick: int, delta: float) -> void:
	match phase:
		&"commands":
			pass
		&"expiry":
			schedule.dispatch(ticks, rng, $World, spawn_entry)
		&"movement_targeting":
			for participant in participants:
				if not participant.active:
					continue
				var recovered := combat.recover(participant.entity_id, delta)
				if not recovered.is_empty() and recovered.applied > 0:
					recovered.participant_id = participant.id.serial
					semantic(&"defender_recovered", recovered)
					if context.closed:
						return
				if not participant.active:
					continue
				participant.actor.point_toward(participant.aim)
			if extension and player:
				extension.advance(player)
			var defenders := actors()
			for runner in runners:
				enemy_status_target(runner)
				combat.recover(runner.status_entity, delta)
				runner.pushed_contacts.clear()
				var nearest: CharacterBody2D
				for defender in defenders:
					if runner.touching(defender.ground.hitbox()):
						runner.pushed_contacts[defender.participant.id.serial] = true
						runner.yield_to_player(defender.participant.movement, defender.position)
					if nearest == null or runner.position.distance_squared_to(defender.position) < runner.position.distance_squared_to(nearest.position):
						nearest = defender
				if not statuses.allows(enemy_status_target(runner), "move"):
					continue
				runner.advance($World, nearest.position if nearest else Vector2.INF, core_alive(), delta,
					nearest.ground.size if nearest else Vector2.ZERO)
			for participant in participants:
				participant.movement = Vector2.ZERO
		&"attacks_hits":
			rules.form_status_hits()
			_spread_fire()
			if not extension or extension.combat_enabled():
				rules._attacks(false)
			if not context.closed:
				rules._resolve_hits(false)
			if not context.closed:
				rules.settle_hits()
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
	for defender in actors():
		defender.modulate = Color("ff9494") if ticks < defender.flash_until else Color.WHITE
	$World/Combat.refresh()
	for runner in runners:
		if $World.catalog.first_visible(runner, Content.bounds):
			events.append([ticks, "first_visible", runner.serial, runner.entry_id, runner.position])
	$HUD.refresh(self)
	$World/UpgradeDisplay.refresh(building_work.upgrade_holds(), Rect2(Content.bounds))


func semantic(kind: StringName, data: Dictionary) -> void:
	_ensure_context(_multiplayer_run)
	context.emit_event(kind, data)


func core_alive() -> bool:
	return $World.hp[Content.core_site] > 0


func damage_structure(rect: Rect2, amount: Variant, source: Variant) -> void:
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


func enemy_status_target(runner: Runner) -> StatusRuntime.Handle:
	if runner.status_target == null and not context.closed:
		runner.status_entity = context.register_entity()
		runner.status_target = statuses.register_target(runner.status_entity, "enemy", runner.stats)
		assert(combat.register_actor(runner.status_entity, runner.health, runner.stats))
		casualties.register_actor(runner.status_entity, runner, "enemy", runner.definition)
		runner.tree_exiting.connect(_enemy_exiting.bind(runner.status_target, runner.status_entity))
	return runner.status_target


func _enemy_exiting(target: StatusRuntime.Handle, entity: Ids.EntityId) -> void:
	casualties.retire_target(entity)
	combat.retire_target(entity)
	statuses.retire_entity_sources(entity)
	statuses.retire_target(target)
	context.remove_entity(entity)
	for actor in runners.duplicate():
		if not is_instance_valid(actor) or (actor.status_entity and actor.status_entity.same(entity)):
			runners.erase(actor)


func _casualty_settled(record: Dictionary) -> void:
	if record.kind != "enemy":
		return
	for runner in runners.duplicate():
		if is_instance_valid(runner) and runner.status_entity and runner.status_entity.serial == record.entity_id:
			events.append([ticks, "death", runner.serial, record.position])
			runners.erase(runner)
			if runner.get_parent():
				runner.get_parent().remove_child(runner)
			runner.queue_free()
			return


func spawn_entry(id: String, variant: Dictionary, spawn: Vector2, stepped: bool, generated: Dictionary = {}) -> String:
	if context and context.closed:
		return "run_closed"
	var error: String = $World.entry_error(id, variant, spawn, [variant.sprite], generated)
	if not error.is_empty():
		events.append([ticks, "rejected", error])
		return error
	_ensure_context(_multiplayer_run)
	var runner := Runner.new(variant)
	var assignment: Dictionary = generated.get("target_assignment", {}).duplicate(true)
	var policy: String = variant.get("assignment_policy", "none")
	if assignment.is_empty() and policy != "none":
		var records: Array = $World.building_records().filter(func(record): return record.eligible) if policy == "random_building" else _target_participants()
		if not records.is_empty():
			var chosen: Dictionary = records[rng.randi_range(0, records.size() - 1)]
			assignment["building_id" if policy == "random_building" else "participant_id"] = chosen.id if policy == "random_building" else chosen.participant_id
	runner.state.assign(assignment)
	runner.state.spawned_at = ticks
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
	if weapons:
		weapons.cancel_attacks()
	for participant in participants:
		participant.xp = 0
		participant.swing_ready = ticks
	team.bp = 0
	drops.tokens.clear()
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


func _spread_fire() -> void:
	for runner in runners:
		if runner.hp <= 0 or runner.manual_entry or not statuses.has_behavior(enemy_status_target(runner), "burning"):
			continue
		var source: RefCounted = runner.status_target
		for other in runners:
			if other != runner and other.hp > 0 and not other.manual_entry:
				statuses.spread_contact(source, enemy_status_target(other), runner.ground.hitbox(), other.ground.hitbox())
		for participant in participants:
			if participant.active:
				statuses.spread_contact(source, participant.status_target, runner.ground.hitbox(), participant.actor.ground.hitbox())
