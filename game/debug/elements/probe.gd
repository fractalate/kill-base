extends CanvasLayer

@export var settings: Resource
@onready var run: Node = get_parent()
@onready var result: Label = $Panel/Content/Result


func _process(_delta: float) -> void:
	if run.context == null or run.context.closed or not run.has_meta("element_driver"):
		return
	var driver: RefCounted = run.get_meta("element_driver")
	if driver.stage < 0:
		return
	var details: Array[String] = []
	for reference in driver.targets:
		var actor: CharacterBody2D = reference.get_ref()
		if actor:
			var state: Dictionary = run.statuses.visual_state(actor.status_target)
			details.append("HP %d • burns %d • speed %.0f • %s" % [actor.hp, state.burns, actor.stats.value("move_speed"), "FROZEN" if state.frozen else "mobile"])
	var names := ["FIRE PIT — two independent burns, damage ends at 6s", "CHILL — Freeze at 3s, thaw at 13s", "CONTACT — touching pair and Defender; gap target stays clear"]
	result.text = "%s\nTime %.1fs • Defender spread %s • Defender burns %d\n%s\nLate Chill: %s" % [names[driver.stage], driver.elapsed / 60.0,
		"ON" if run.context.config.modifiers.enemy_fire_spread_to_defenders else "OFF",
		run.statuses.visual_state(run.participants[0].status_target).burns, "\n".join(details), driver.late_chill]
