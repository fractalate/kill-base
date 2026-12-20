extends SceneTree

const Config := preload("res://core/session/run_config.gd")
const Context := preload("res://core/session/run_context.gd")
const Ids := preload("res://core/session/ids.gd")
const Command := preload("res://core/session/command.gd")
const Service := preload("res://core/session/run_service.gd")
const Result := preload("res://core/session/command_result.gd")

# A contract probe, with no game-rule implementation, scene, HUD or input device.
class Probe extends Service:
	var calls := 0
	var stops := 0
	var model := {"nested": {"count": 0}}

	func execute(_command: Command) -> Result:
		calls += 1
		model.nested.count = calls
		return Result.new(true, &"accepted", model)

	func read_model() -> Dictionary:
		return model

	func shutdown() -> void:
		stops += 1


func _initialize() -> void:
	var source := {
		"game_version": "fixture", "setting_id": "setting.fixture", "map_id": "map.fixture",
		"play_mode": "multiplayer", "run_type": "endless", "difficulty_count": 8, "seed": 42,
		"starting_lineup": [{"slot": "one", "defender_id": "defender.a"}, {"slot": "two", "defender_id": "defender.b"}],
		"eligible_content": {"rosters": ["roster.fixture"], "defenders": ["defender.a", "defender.b"],
			"weapons": [], "gear": [], "enemies": [], "buildings": []}, "modifiers": {},
	}
	var config := Config.new(source)
	assert(config.errors().is_empty(), str(config.errors()))
	source.starting_lineup[0].defender_id = "changed"
	var exposed := config.snapshot()
	exposed.eligible_content.defenders.clear()
	config.starting_lineup.clear()
	assert(config.starting_lineup.size() == 2 and config.starting_lineup[0].defender_id == "defender.a")
	assert(config.difficulty_count == 8 and config.play_mode == "multiplayer" and config.run_type == "endless")
	var bad := config.snapshot()
	bad.modifiers = null
	assert(not Config.new(bad).errors().is_empty())
	bad = config.snapshot()
	bad.eligible_content.defenders = 5
	assert(not Config.new(bad).errors().is_empty())
	bad = config.snapshot()
	bad.starting_lineup[1].slot = "one"
	assert(not Config.new(bad).errors().is_empty())
	bad = config.snapshot()
	bad.play_mode = "solo"
	assert(not Config.new(bad).errors().is_empty())
	bad = config.snapshot()
	bad.starting_lineup[1].defender_id = "defender.a"
	assert(not Config.new(bad).errors().is_empty())
	bad.modifiers.allow_duplicate_defenders = true
	assert(Config.new(bad).errors().is_empty())
	var first := Context.new(config)
	bad = config.snapshot()
	bad.difficulty_count = 1
	bad.run_type = "stage"
	var second := Context.new(Config.new(bad))
	assert(first.id != second.id and first.config.difficulty_count == 8 and second.config.difficulty_count == 1)
	var a := first.participant_ids()[0]
	var other := first.participant_ids()[1]
	var b := second.participant_ids()[0]
	var entity := first.register_entity(a)
	var foreign := second.register_entity(b)
	var attack := first.register_attack(entity)
	var event := first.next_event_id()
	assert(event is Ids.EventId and event.run_id == first.id and not event.same(first.next_event_id()))
	assert(not a.same(Ids.EntityId.new(a.run_id, a.serial)))
	var probe := Probe.new()
	var other_probe := Probe.new()
	assert(first.bind(&"probe", probe))
	assert(not second.bind(&"shared", probe))
	assert(not first.bind(&"alias", probe))
	assert(second.bind(&"probe", other_probe))
	var command := Command.new(first.id, a, &"probe", &"act", {"nested": {"value": 1}}, entity, attack)
	var result := first.submit(command)
	assert(result.accepted and probe.calls == 1 and other_probe.calls == 0)
	var snapshot := result.data
	snapshot.nested.count = 500
	snapshot = first.read_model(&"probe")
	snapshot.nested.count = 500
	assert(first.read_model(&"probe").nested.count == 1)
	assert(second.submit(command).code == &"wrong_run")
	assert(first.submit(Command.new(first.id, b, &"probe", &"act")).code == &"unknown_participant")
	assert(first.submit(Command.new(first.id, a, &"probe", &"act", {}, foreign)).code == &"unknown_entity")
	assert(first.submit(Command.new(first.id, other, &"probe", &"act", {}, entity)).code == &"entity_not_owned")
	assert(first.submit(Command.new(first.id, a, &"probe", &"act", {}, entity, second.register_attack(foreign))).code == &"unknown_attack")
	assert(first.submit(Command.new(first.id, a, &"probe", &"act", {}, first.register_entity(a), attack)).code == &"attack_source_mismatch")
	assert(first.submit(Command.new(first.id, a, &"missing", &"act")).code == &"unknown_service")
	var object := Node.new()
	assert(first.submit(Command.new(first.id, a, &"probe", &"act", {"nested": [object]})).code == &"invalid_payload")
	assert(first.submit(Command.new(first.id, a, &"probe", &"act", {"target": NodePath("World/Defender")})).code == &"invalid_payload")
	assert(first.submit(Command.new(first.id, a, &"probe", &"act", {"direction": Vector2(INF, 0)})).code == &"invalid_payload")
	object.free()
	assert(probe.calls == 1)
	first.remove_attack(attack)
	assert(first.submit(command).code == &"unknown_attack")
	first.remove_entity(entity)
	assert(first.submit(command).code == &"unknown_entity")
	var client := Context.new(config, false)
	assert(client.submit(Command.new(client.id, client.participant_ids()[0], &"probe", &"act")).code == &"not_authority")
	client.shutdown()
	first.shutdown()
	first.shutdown()
	assert(probe.stops == 1 and first.closed and first.participant_ids().is_empty())
	assert(first.submit(command).code == &"run_closed" and first.read_model(&"probe").is_empty())
	assert(not second.closed and other_probe.stops == 0 and second.config.starting_lineup.size() == 2)
	assert(second.submit(Command.new(second.id, b, &"probe", &"act", {}, foreign)).accepted)
	var restarted := Context.new(config)
	assert(restarted.id != first.id and restarted.submit(command).code == &"wrong_run")
	restarted.shutdown()
	second.shutdown()
	assert(other_probe.stops == 1)
	print("Run configuration isolation, scoped IDs, command rejection, authority and teardown passed")
	quit()
