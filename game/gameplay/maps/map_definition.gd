@tool
extends "res://core/content_registry/definition.gd"

# Catalog compiles the scene into values once. Runs never retain this Resource
# or instantiate authoring nodes; encounter data remains map-local (KB-43).
const MapRoot := preload("res://gameplay/maps/map_root.gd")
@export var scene: PackedScene


func capture_layout() -> Dictionary:
	if scene == null:
		return {"errors": ["scene: missing PackedScene"]}
	var root := scene.instantiate()
	var result: Dictionary
	if root is MapRoot:
		result = root.capture_layout()
	else:
		result = {"errors": ["scene: expected MapRoot"]}
	root.free()
	return result
