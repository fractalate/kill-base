extends "res://core/simulation/run_controller.gd"

# Fixture-only timing around the same production phase implementation.
var phase_usec := {}


func advance_phase(phase: StringName, tick: int, delta: float) -> void:
	var start := Time.get_ticks_usec()
	super.advance_phase(phase, tick, delta)
	phase_usec[String(phase)] = Time.get_ticks_usec() - start
