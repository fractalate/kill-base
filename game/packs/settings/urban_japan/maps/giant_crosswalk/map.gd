@tool
extends "res://gameplay/maps/map_definition.gd"

const INK := Color("10192b")
const MINT := Color("66e2cf")
const GOLD := Color("ffbd51")
const PAINT := Color("8394a2")


func draw_ground(canvas: Node2D, bounds: Rect2i) -> void:
	var center := bounds.get_center()
	var lanes := [Vector2i(center.x, 0), Vector2i(center.x, bounds.end.y - 1),
		Vector2i(0, center.y), Vector2i(bounds.end.x - 1, center.y)]
	canvas.draw_rect(bounds, Color("334157"))
	for entrance: Vector2i in lanes:
		var direction := Vector2(entrance - center)
		canvas.draw_set_transform(center, direction.angle())
		for side in [-1, 1]:
			canvas.draw_rect(Rect2(160, side * 108 - 1, direction.length() - 159, 2), GOLD)
			canvas.draw_rect(Rect2(247, side * 96, 4, -80 * side).abs(), PAINT)
			for x in range(272, int(direction.length()), 48):
				canvas.draw_rect(Rect2(x, side * 54, 24, 2), Color("61748b"))
		for x in range(264, int(direction.length()), 32):
			canvas.draw_rect(Rect2(x, -1, 16, 2), PAINT)
		for y in range(-92, 96, data.tile):
			canvas.draw_rect(Rect2(168, y, 64, 8), PAINT)
		canvas.draw_set_transform(Vector2.ZERO)
	for x in [0, 800]:
		for y in [0, 488]:
			_corner(canvas, Vector2i(x, y))


func _corner(canvas: Node2D, origin: Vector2i) -> void:
	canvas.draw_set_transform(origin)
	var west := origin.x == 0
	var north := origin.y == 0
	canvas.draw_rect(Rect2(0, 0, 480, 232), Color("263449"))
	var curb := Vector2i(96 if west else 0, 48 if north else 0)
	canvas.draw_rect(Rect2i(curb, Vector2i(384, 184)), Color("75869a"))
	for x in range(0, 384, data.tile):
		for y in range(0, 176, data.tile):
			canvas.draw_rect(Rect2i(curb + Vector2i(x, y + 4), Vector2i(15, 15)), Color("46566f"))
	for y in range(12, 232, 32):
		canvas.draw_rect(Rect2(8 if west else 408, y, 64, 2), Color("4c5f76"))
	var signal_pos := Vector2(458 if west else 22, 220 if north else 9)
	canvas.draw_rect(Rect2(signal_pos - Vector2(20, 8), Vector2(40, 16)), INK)
	for i in range(3):
		canvas.draw_circle(signal_pos + Vector2((i - 1) * 12, 0), 4, MINT if i == 2 else Color("52607a"))
	canvas.draw_set_transform(Vector2.ZERO)
