extends RefCounted

# Explicitly disposed, run-local tooling. No rule calculations live here.
const Content := preload("res://core/content_registry/content.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Config := preload("res://core/session/run_config.gd")
const Context := preload("res://core/session/run_context.gd")
const Command := preload("res://core/session/command.gd")
const Run := preload("res://core/session/run.tscn")
const Encounters := preload("res://gameplay/maps/encounters.gd")
const Encounter := preload("res://gameplay/maps/encounter.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")

var configuration: Config
var context: Context
var viewport: SubViewport
var run: Node
var completions: Array[Dictionary] = []
var _script := {}


func _init(frozen: Config = null) -> void:
	configuration = frozen if frozen else resolve()
	assert(configuration != null and configuration.errors().is_empty())


static func resolve(overrides: Dictionary = {}, catalog: RefCounted = null) -> Config:
	var source: RefCounted = catalog if catalog else Content.catalog()
	var values: Dictionary = source.default_configuration().snapshot()
	values.merge(overrides, true)
	var draft := Config.new(values)
	assert(source.configuration_errors(draft).is_empty(), str(source.configuration_errors(draft)))
	return source.resolve(draft)


static func wave_configuration(waves: Array, overrides: Dictionary = {}) -> Config:
	return map_configuration(null, waves, overrides)


static func map_configuration(scene: PackedScene, waves: Variant = [], overrides: Dictionary = {}) -> Config:
	# Separate authored IDs: never alter shipped Resources or a resolved snapshot.
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	var map := load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	setting.id = "setting.system_fixture"
	map.id = "map.system_fixture"
	setting.data.maps = [map.id]
	map.encounters = waves.duplicate(true) if waves is Encounters else encounters_for(waves)
	if scene:
		map.scene = scene
	var catalog := Catalog.new(["res://packs", "res://gameplay/pickups"],
		{"fixture/setting.tres": setting, "fixture/map.tres": map})
	var values := overrides.duplicate(true)
	if not map.encounters.stage_enabled and not values.has("run_type"):
		values.run_type = "endless"
	values.setting_id = setting.id
	values.map_id = map.id
	return resolve(values, catalog)


static func encounters_for(waves: Array) -> Encounters:
	# Convenience adapter for KB-41's small controlled tick/alias fixtures.
	var result := Encounters.new()
	result.stage_enabled = not waves.is_empty()
	for wave in waves:
		var encounter := Encounter.new()
		for field in ["tick", "approach", "count", "spacing"]:
			encounter.set(field, wave[field])
		encounter.enemy_id = "enemy." + wave.enemy
		result.stage.append(encounter)
	if result.stage_enabled:
		result.final_wave_tick = result.stage.back().tick
		result.continuation.append(result.stage[0].duplicate(true))
		result.continuation_repeat_ticks = result.continuation[0].tick + 1
		result.continuation_count_growth = 1.25
	return result


func create_context(clock: Context.Clock = null, random: Context.RandomStreams = null) -> Context:
	assert(context == null)
	context = Context.new(configuration, true, clock, random)
	context.command_completed.connect(_completed)
	return context


func mount(parent: Node, presentation := false, scenario: Script = null, controller: Script = null) -> Node:
	assert(context == null and viewport == null)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.world_2d = World2D.new()
	parent.add_child(viewport)
	run = Run.instantiate()
	if controller:
		run.set_script(controller)
	# All configuration is final before _enter_tree, _ready and service binding.
	run.configuration = configuration
	run.presentation_enabled = presentation
	run.scenario_script = scenario
	viewport.add_child(run)
	run.start(configuration.play_mode == "multiplayer")
	run.set_menu_open(false)
	run.set_physics_process(false)
	context = run.context
	context.command_completed.connect(_completed)
	return run


func _completed(sequence: int, result: RefCounted) -> void:
	completions.append({"sequence": sequence, "code": String(result.code), "tick": result.tick,
		"accepted": result.accepted, "data": result.data.duplicate(true)})


func command(service: StringName, operation: StringName, payload: Dictionary = {}, entity: Context.Ids.EntityId = null, participant_index := 0) -> Command:
	return Command.new(context.id, context.participant_ids()[participant_index], service, operation, payload, entity)


func at(tick: int, service: StringName, operation: StringName, payload: Dictionary = {}, entity: Context.Ids.EntityId = null, participant_index := 0) -> void:
	assert(tick > context.clock.tick and not context.closed)
	if not _script.has(tick):
		_script[tick] = []
	_script[tick].append(command(service, operation, payload, entity, participant_index))


func move_at(tick: int, direction: Vector2, participant_index := 0) -> void:
	at(tick, &"legacy", &"move", {"direction": direction}, run.participants[participant_index].entity_id, participant_index)


func control_at(tick: int, participant_index: int, direction: Vector2, aim: Vector2, repair := false) -> void:
	at(tick, &"legacy", &"control", {"direction": direction, "aim": aim, "repair": repair, "sample_tick": tick - 1},
		run.participants[participant_index].entity_id, participant_index)


func step(count := 1) -> void:
	for i in count:
		if is_instance_valid(run) and run.defeated:
			return
		if not context.closed and not context.clock.paused:
			var tick := context.clock.tick + 1
			var requests: Array = _script.get(tick, [])
			if is_instance_valid(run):
				var supplied: Array = []
				for request in requests:
					if request.service == &"legacy" and request.operation in [&"move", &"control"]:
						supplied.append(request.participant_id.serial)
				run.enqueue_local_inputs(supplied)
			for request in requests:
				if is_instance_valid(run) and request.service == &"legacy" and request.operation == &"move":
					# Scripted travel uses the ordinary adapter's current aim/work sample.
					var participant = run.participant_for(request.participant_id)
					var input = run.local_inputs.get(participant.slot)
					if input and participant.actor:
						input.update_aim(participant.actor.position)
					request = Command.new(context.id, participant.id, &"legacy", &"control", {
						"direction": request.payload.direction, "aim": input.aim if input else participant.aim,
						"repair": input.repair_held if input else false, "sample_tick": context.clock.tick,
					}, request.entity_id)
				context.enqueue(request)
			_script.erase(tick)
		context.step()
		if is_instance_valid(run) and run.presentation_enabled and not context.closed:
			run._update_hud()


func seed_stream(name: String, seed_value: int) -> void:
	context.random.stream(name).seed = seed_value


func roll_state(name: String, state: int) -> void:
	context.random.stream(name).state = state


func events(since := 0) -> Array[Dictionary]:
	var result := context.events_after(since)
	for event in result:
		event.erase("run_id") # Only process-local scope varies between semantic replays.
	return result


func expect_events(expected: Array, since := 0) -> void:
	assert(events(since) == expected, "Expected semantic events %s, received %s" % [expected, events(since)])


func actor_at(point: Vector2, variant: Dictionary = {}) -> String:
	# Controlled in-arena setup, like P03; normal enemy movement/combat thereafter.
	var definition: Dictionary = run.Content.default_enemy if variant.is_empty() else variant
	var world := run.get_node("World")
	var error: String = world.spawn_error("fixture", definition, point, point)
	if not error.is_empty():
		return error
	var actor := Runner.new(definition)
	actor.Content = run.Content
	actor.position = point
	actor.serial = run.next_serial
	run.next_serial += 1
	world.add_child(actor)
	run.runners.append(actor)
	return ""


func dispose() -> void:
	if context:
		context.shutdown()
	_script.clear()
	if is_instance_valid(viewport):
		viewport.free()
	viewport = null
	run = null
