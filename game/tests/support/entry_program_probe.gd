extends "res://gameplay/spawning/entry_program.gd"

var calls := 0

func sample(encounter: Dictionary, index: int, _tick: int, rng: RandomNumberGenerator) -> Dictionary:
	calls += 1
	var x := float(rng.randi_range(400, 700))
	match encounter.entry_parameters.get("case", ""):
		"reenter":
			var run := world.get_parent()
			run.schedule.dispatch(_tick, rng, world, run.spawn_entry)
		"shutdown":
			world.get_parent().context.shutdown()
			return {"start": Vector2(x, -40), "direction": Vector2.DOWN}
		"invalid":
			if index == 0:
				return {"start": Vector2(x, -40), "direction": Vector2.ZERO}
			if index == 1:
				return {"start": Vector2(x, -40), "direction": Vector2.UP}
			if index == 2:
				return {"start": Vector2(x, 50), "direction": Vector2.DOWN}
			return {"start": Vector2(x, -40), "direction": Vector2.DOWN}
	return {"id": "programmed_%d" % index, "start": Vector2(x, -40), "direction": Vector2.DOWN}
