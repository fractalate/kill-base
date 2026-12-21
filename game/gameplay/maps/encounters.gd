@tool
class_name MapEncounters
extends Resource

@export var stage: Array[MapEncounter] = []
## Disable only for controlled fixtures or content without a Stage sequence.
@export var stage_enabled := true
## Starts the final wave; never awards victory. Must match the latest stage arrival.
@export var final_wave_tick := -1
## Relative to continuation start, which KB-70 owns after settled Stage victory.
@export var continuation: Array[MapEncounter] = []
## Repetition and escalation are data for KB-69, not an automatic timed ending.
@export var continuation_repeat_ticks := 0
@export var continuation_count_growth := 1.0


func capture() -> Dictionary:
	var result := {"stage": [], "stage_enabled": stage_enabled, "final_wave_tick": final_wave_tick,
		"continuation": [], "continuation_repeat_ticks": continuation_repeat_ticks,
		"continuation_count_growth": continuation_count_growth, "source": resource_path}
	for field in ["stage", "continuation"]:
		for encounter in get(field):
			result[field].append(encounter.capture() if encounter else {})
	return result
