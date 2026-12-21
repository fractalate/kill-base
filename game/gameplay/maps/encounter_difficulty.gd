@tool
class_name EncounterDifficulty
extends Resource

## Provisional authoring data for KB-69. Index 0 means difficulty count 1.
## Empty arrays mean no override; count still comes from the encounter.
@export var count_multipliers: Array[float] = []
@export var hp_multipliers: Array[float] = []
@export var xp_multipliers: Array[float] = []
@export var bp_multipliers: Array[float] = []


func capture() -> Dictionary:
	return {"count_multipliers": count_multipliers.duplicate(), "hp_multipliers": hp_multipliers.duplicate(),
		"xp_multipliers": xp_multipliers.duplicate(), "bp_multipliers": bp_multipliers.duplicate(),
		"source": resource_path}
