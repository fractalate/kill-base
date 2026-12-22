extends RefCounted

# Optional visual adapter over KB-41 and the ordinary run services.
const TITLE := "Systems fixture / seeded four-way arrivals"
const ACTION := "Test Core loss"


static func configuration() -> RefCounted:
	var fixture: Script = load("res://tests/support/run_fixture.gd")
	var waves: Array = []
	for approach in ["west", "east", "north", "south"]:
		waves.append({"tick": 60, "approach": approach, "enemy": "runner", "count": 2, "spacing": 60})
	return fixture.wave_configuration(waves, {"seed": 41})


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves


static func available(run: Node) -> bool:
	return run.core_alive()


static func perform(run: Node) -> void:
	run.damage_structure(run.Content.core_site, run.Content.durability(run.Content.core_site), "fixture")
	run._update_hud()
