extends CanvasLayer

@onready var run: Node = get_parent()
@onready var result: Label = $Panel/Content/Result


func _process(_delta: float) -> void:
	if run.context == null or run.context.closed:
		return
	var weapons: Dictionary = run.weapons.read_model()
	var effects: Array = run.casualties.pending_effects()
	var waves: Dictionary = run.schedule.read_model()
	result.text = "Enemies %d • active attacks %d • gear triggers %d\nDeaths %d • pending blasts %d • loose pickups %d\nDifficulty %d / actual participants %d • accepted arrivals %d\nEnemy HP: %s" % [run.runners.size(), weapons.attacks.size(), run.get_meta("battle_trigger_count", 0), run.casualties.death_count, effects.size(), run.drops.tokens.size(), waves.difficulty_count, waves.actual_participants, waves.accepted, str(run.runners.slice(0, 6).map(func(actor): return actor.hp))]
