extends Node2D

const Catalog := preload("res://scripts/sprite_catalog.gd")
const MINT := Color("66e2cf")
const MUTED := Color("b8c9da")
var catalog := Catalog.new()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("10192b"))
	_text("Kill Base   /   Sprite preview", Vector2(40, 52), 31, Color.WHITE)
	_text("Native size   •   Blank files show colored shapes", Vector2(802, 49), 19, MUTED)
	var index := 0
	for key: String in Catalog.SIZES:
		var origin := Vector2(40 if index < 7 else 652, 82 + 87 * (index % 7))
		var center := origin + Vector2(44, 39)
		draw_rect(Rect2(origin, Vector2(588, 78)), Color("1c2a41"))
		draw_rect(Rect2(origin, Vector2(88, 78)), Color("334157"))
		catalog.draw_frame(self, key, center)
		_text(key + ".png", origin + Vector2(108, 46), 19, Color.WHITE)
		var size: Vector2i = Catalog.SIZES[key]
		_text("%d × %d" % [size.x, size.y], origin + Vector2(362, 46), 18, MUTED)
		var state: String = catalog.status[key]
		var tint := MINT if state == "Painted" else Color("ffbd51")
		_text(state, origin + Vector2(469, 46), 18, tint)
		index += 1


func _text(value: String, at: Vector2, size: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
