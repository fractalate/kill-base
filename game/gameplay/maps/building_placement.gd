@tool
extends Node2D

const Definition := preload("res://core/content_registry/definition.gd")
@export var placement_id := ""
@export_enum("core", "wall", "turret") var role := "wall"
@export var building: Definition
@export var vertical := false


func footprint_size() -> Vector2:
	var authored: Variant = building.data.get("size", Vector2.ZERO) if building else Vector2.ZERO
	var size := Vector2(authored) if authored is Vector2 or authored is Vector2i else Vector2.ZERO
	return Vector2(size.y, size.x) if vertical else size


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	var errors := PackedStringArray()
	if placement_id.is_empty():
		errors.append("Set a stable placement_id (unique in this map).")
	if building == null or building.kind != "building":
		errors.append("Assign a building Definition.")
	return errors


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var size := footprint_size()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.9, 0.8, 0.18))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.9, 0.8), false, 1.0)
	draw_circle(Vector2(size.x / 2, size.y), 3, Color.YELLOW)
	draw_string(ThemeDB.fallback_font, Vector2(0, -5), placement_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
