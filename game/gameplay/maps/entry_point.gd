@tool
extends Marker2D

## Arbitrary stable ID; compass names are merely example labels.
@export var entry_id := "west"
@export var direction := Vector2.RIGHT


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_line(Vector2.ZERO, direction * 32, Color.ORANGE, 2)
		draw_circle(direction * 32, 3, Color.ORANGE)
