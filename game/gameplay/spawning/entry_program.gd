class_name EntryProgram
extends RefCounted

## One instance per encounter per run. Never retained in frozen content.
var world: Node


## Return {"start": Vector2, "direction": Vector2}; optional "id" labels diagnostics.
## index is the zero-based attempt, tick is the current authority tick.
## Use the supplied named waves RNG for randomness, never global randomness.
func sample(_encounter: Dictionary, _index: int, _tick: int, _rng: RandomNumberGenerator) -> Dictionary:
	return {}


## Pure schema check, also called by Catalog before Start; no world is bound then.
func configuration_error(_encounter: Dictionary) -> String:
	return ""


func shutdown() -> void:
	world = null
