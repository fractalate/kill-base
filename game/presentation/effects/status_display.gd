extends Node2D

@export var burning_color := Color("ff973c")
@export var chill_color := Color("6cbcff")
@export var freeze_color := Color("b2f5ff")
@export var radius := 13.0
@onready var run: Node = get_parent().get_parent()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not run.presentation_enabled or run.statuses == null or run.context.closed:
		return
	for participant in run.participants:
		if participant.active:
			_indicator(participant.actor.position, participant.status_target)
	for actor in run.runners:
		if actor.hp > 0 and actor.status_target:
			_indicator(actor.position, actor.status_target)
	for site: Rect2 in run.building_status_targets:
		_indicator(site.get_center(), run.building_status_targets[site])


func _indicator(point: Vector2, target: RefCounted) -> void:
	var state: Dictionary = run.statuses.visual_state(target)
	if state.burns > 0:
		draw_arc(point, radius, 0, TAU, 24, burning_color, 2.0)
		for index in mini(5, state.burns):
			var tip := point + Vector2(-8 + index * 4, -radius)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-3, 0), tip + Vector2(0, -8), tip + Vector2(3, 0)]), burning_color)
	if state.frozen:
		var crystal := PackedVector2Array()
		for index in 7:
			crystal.append(point + Vector2.from_angle(index * TAU / 6) * (radius + 4))
		draw_polyline(crystal, freeze_color, 3.0)
		draw_line(point + Vector2(-8, -8), point + Vector2(8, 8), freeze_color, 2)
		draw_line(point + Vector2(-8, 8), point + Vector2(8, -8), freeze_color, 2)
	elif state.chill > 0:
		draw_arc(point, radius + 3, -PI / 2, -PI / 2 + TAU * minf(1, state.chill), 24, chill_color, 3.0)
