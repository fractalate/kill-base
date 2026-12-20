extends RefCounted

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()

var tokens: Array[Dictionary] = []
var reach: float = Content.data("rewards").reach


func scatter(enemy: CharacterBody2D, tick: int, events: Array) -> void:
	# Separate the two rewards even when a kill straddles a map edge.
	var margin := Vector2(6, 14)
	var center := enemy.position.round().clamp(margin, Vector2(Content.bounds.end) - margin)
	for kind in ["xp", "bp"]:
		var point := center + Vector2(0, -8 if kind == "xp" else 8)
		tokens.append({"kind": kind, "point": point, "amount": enemy.definition[kind], "serial": enemy.serial})
		events.append([tick, "drop", enemy.serial, kind, point])


func collect(position: Vector2) -> Array[Dictionary]:
	var collected: Array[Dictionary] = []
	var loose: Array[Dictionary] = []
	for token in tokens:
		if position.distance_squared_to(token.point) <= reach * reach:
			collected.append(token)
		else:
			loose.append(token)
	tokens = loose
	return collected
