extends RefCounted

const TITLE := "Participants / two Naos"
const ACTION := "Disconnect P2 (retain participant state)"


static func configuration() -> RefCounted:
	return load("res://tests/support/run_fixture.gd").resolve({
		"seed": 54, "play_mode": "multiplayer", "difficulty_count": 2,
		"modifiers": {"allow_duplicate_defenders": true, "enemy_fire_spread_to_defenders": false},
		"starting_lineup": [{"slot": "debug.keyboard", "defender_id": "defender.nao"},
			{"slot": "debug.pad", "defender_id": "defender.nao"}],
	})


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves


static func available(run: Node) -> bool:
	return not run.defeated and run.participants[1].connected


static func perform(run: Node) -> void:
	run.remove_participant_actor(run.participants[1].id, true)
	print("Retained participant model: ", run.context.read_model(&"legacy").participants)
