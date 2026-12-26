extends CanvasLayer

@onready var run: Node = get_parent()
@onready var result: Label = $Panel/Content/Result


func _process(_delta: float) -> void:
	if run.context == null or run.context.closed:
		return
	var rows: Array[String] = [run.get_meta("maintenance_trial", "Pause → Next trial to place both Defenders.")]
	for id in ["west_turret", "east_turret"]:
		var record: Dictionary = run.get_node("World").buildings.snapshot(id)
		rows.append("%s • %d • %s • %s\nHP %d/%d • %s" % [id, record.level,
			"CHOICE" if not record.pending.is_empty() else record.path, record.lifecycle,
			record.hp, record.maximum, str(record.effect.functions)])
	for participant in run.participants:
		rows.append("P%d repair %d • upgrade %d" % [participant.round_number, participant.repair_ticks, participant.upgrade_ticks])
	result.text = "\n".join(rows)
