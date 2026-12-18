extends "res://core/content_registry/definition.gd"

@export var sprite: String
@export_range(1.0, 1024.0, 1.0) var reach: float
@export_range(1.0, 360.0, 1.0) var arc: float
@export_range(1, 10000) var damage: int
@export_range(1, 3600) var interval: int
