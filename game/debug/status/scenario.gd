extends RefCounted

# Controlled stat producers and restrictions, not shipped pickups/building activities/named effects.
const TITLE := "Statuses / pickup + building stacking and gates"
const ACTION := "Cycle status fixture (buff / restrict / revoke)"


static func configuration() -> RefCounted:
	return load("res://tests/support/run_fixture.gd").wave_configuration([], {"seed": 51,
		"play_mode": "multiplayer", "difficulty_count": 2,
		"starting_lineup": [{"slot": "debug.keyboard", "defender_id": "defender.nao"},
			{"slot": "debug.pad", "defender_id": "defender.rin"}]})


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves


static func available(run: Node) -> bool:
	return not run.defeated


static func perform(run: Node) -> void:
	var stage: int = run.get_meta("status_fixture_stage", 0)
	var target: RefCounted = run.participants[0].status_target
	if stage == 0:
		var pickup: RefCounted = run.statuses.create_source("pickup", "Controlled loose pickup")
		var building: RefCounted = run.statuses.create_source("building", "Controlled team activity")
		var result: Dictionary = run.statuses.apply(pickup, target, load("res://debug/status/pickup.tres"))
		assert(result.accepted)
		run.set_meta("status_fixture_buff", result.handle)
		for participant in run.participants:
			assert(run.statuses.apply(building, participant.status_target, load("res://debug/status/building.tres")).accepted)
		run.statuses.retire_source(pickup)
		run.statuses.retire_source(building)
	elif stage == 1:
		var source: RefCounted = run.statuses.create_source("fixture", "Controlled move/attack restriction")
		assert(run.statuses.apply(source, target, load("res://debug/status/restriction.tres")).accepted)
		run.statuses.retire_source(source)
	else:
		var effect: RefCounted = run.get_meta("status_fixture_buff")
		effect.remove() # Explicit group revocation, distinct from producer/actor removal.
	run.set_meta("status_fixture_stage", (stage + 1) % 3)
	run._update_hud()
	print("Status fixture P1/P2 cadence: ", run.participants[0].stats.value("attack_speed"), "/",
		run.participants[1].stats.value("attack_speed"), "; P1 can move: ", run.statuses.allows(target, "move"),
		"; active groups: ", run.statuses.read_model().groups.size())
