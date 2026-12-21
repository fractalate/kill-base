@tool
extends "res://gameplay/maps/building_placement.gd"

# Zero uses the shared building size. An override affects ground geometry only.
@export var size := Vector2.ZERO


func footprint_size() -> Vector2:
	return size if size != Vector2.ZERO else super.footprint_size()
