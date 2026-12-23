@tool
class_name MapEncounter
extends Resource

## Times use the authority's 60 Hz ticks. Continuation times are relative to its start.
@export var tick := 0
## Named EntryPoint in this map; code may instead generate each spawn approach.
@export var approach := "west"
## Stable catalog ID, not the enemy's short simulation alias.
@export var enemy_id := "enemy.runner"
@export var count := 1
## Zero emits the whole count at the arrival tick (e.g. a simultaneous ring).
@export var spacing := 60
## Optional EntryProgram subclass. Replaces named approach lookup for each spawn.
@export var entry_program: Script
## Value-only configuration for the selected program; editable in Inspector or code.
@export var entry_parameters: Dictionary = {}
@export var difficulty: EncounterDifficulty
## Hunter count follows the actual starting lineup, independently of difficulty.
@export var one_per_participant := false


func capture() -> Dictionary:
	return {"tick": tick, "approach": approach, "enemy_id": enemy_id, "count": count, "one_per_participant": one_per_participant,
		"spacing": spacing, "entry_parameters": entry_parameters.duplicate(true), "entry_program": entry_program.resource_path if entry_program else "", "difficulty": difficulty.capture() if difficulty else {},
		"source": resource_path}
