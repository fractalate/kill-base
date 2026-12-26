extends PanelContainer

@export var caption: Label
@export var progress: ProgressBar
@export var hint: Label


func present(hold: Dictionary) -> void:
	var percent := floori(100.0 * hold.ticks / hold.total_ticks)
	caption.text = "P%d • UPGRADING %d%%" % [hold.participant_number, percent]
	progress.max_value = hold.total_ticks
	progress.value = hold.ticks
	hint.text = "Keep holding • %.1fs remaining" % [(hold.total_ticks - hold.ticks) / 60.0]
