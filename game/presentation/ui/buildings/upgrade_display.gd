extends Node2D

@export var indicator_scene: PackedScene
@export var anchor_offset := Vector2.ZERO
var _indicators := {}


# Render the authority's current holds. The display owns no charge timer or input.
func refresh(holds: Array, bounds: Rect2) -> void:
	var present := {}
	for hold in holds:
		var id: String = hold.building_id
		present[id] = true
		if not _indicators.has(id):
			var indicator: Control = indicator_scene.instantiate()
			add_child(indicator)
			_indicators[id] = indicator
		var indicator: Control = _indicators[id]
		indicator.present(hold)
		var dimensions := indicator.get_combined_minimum_size().max(indicator.size)
		var anchor: Vector2 = Vector2(hold.site.get_center().x, hold.site.position.y) + anchor_offset
		indicator.position = (anchor - Vector2(dimensions.x / 2, dimensions.y)).clamp(bounds.position, bounds.end - dimensions)
	for id in _indicators.keys():
		if not present.has(id):
			var indicator: Control = _indicators[id]
			remove_child(indicator)
			indicator.queue_free()
			_indicators.erase(id)
