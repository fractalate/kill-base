extends Node2D

const Map := preload("res://content/crosswalk/p01.gd")
const INK := Color("10192b")
const MINT := Color("66e2cf")
const GOLD := Color("ffbd51")
const PAINT := Color("8394a2")


func _ready() -> void:
	var solids := [Map.CORE] + Map.WALLS + Map.TURRETS
	for point in Map.roof_positions():
		solids.append(Rect2i(point, Map.ROOF_SIZE))
	var bounds := Map.BOUNDS
	for x in [-1, bounds.end.x]:
		solids.append(Rect2i(x, 0, 1, bounds.size.y))
	for y in [-1, bounds.end.y]:
		solids.append(Rect2i(0, y, bounds.size.x, 1))
	for rect: Rect2i in solids:
		var body := StaticBody2D.new()
		var collider := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		collider.shape = box
		body.position = Rect2(rect).get_center()
		body.add_child(collider)
		add_child(body)


func _draw() -> void:
	draw_rect(Map.BOUNDS, Color("334157"))
	for entrance: Vector2i in Map.LANES.values():
		var direction := Vector2(entrance - Map.CENTER)
		draw_set_transform(Map.CENTER, direction.angle())
		for side in [-1, 1]:
			draw_rect(Rect2(160, side * 108 - 1, direction.length() - 159, 2), GOLD)
			draw_rect(Rect2(247, side * 96, 4, -80 * side).abs(), PAINT)
			for x in range(272, int(direction.length()), 48):
				draw_rect(Rect2(x, side * 54, 24, 2), Color("61748b"))
		for x in range(264, int(direction.length()), 32):
			draw_rect(Rect2(x, -1, 16, 2), PAINT)
		for y in range(-92, 96, Map.TILE):
			draw_rect(Rect2(168, y, 64, 8), PAINT)
		draw_set_transform(Vector2.ZERO)
	for x in [0, 800]:
		for y in [0, 488]:
			_corner(Vector2i(x, y))
	for wall: Rect2i in Map.WALLS:
		_wall(wall)
	for turret: Rect2i in Map.TURRETS:
		_turret(turret)
	_vehicle(Map.CORE)
	for point in Map.roof_positions():
		_roof(point, MINT if point.x < Map.CENTER.x else Color("f27d88"))


func _corner(origin: Vector2i) -> void:
	draw_set_transform(origin)
	var west := origin.x == 0
	var north := origin.y == 0
	draw_rect(Rect2(0, 0, 480, 232), Color("263449"))
	var curb := Vector2i(96 if west else 0, 48 if north else 0)
	draw_rect(Rect2i(curb, Vector2i(384, 184)), Color("75869a"))
	for x in range(0, 384, Map.TILE):
		for y in range(0, 176, Map.TILE):
			draw_rect(Rect2i(curb + Vector2i(x, y + 4), Vector2i(15, 15)), Color("46566f"))
	for y in range(12, 232, 32):
		draw_rect(Rect2(8 if west else 408, y, 64, 2), Color("4c5f76"))
	var signal_pos := Vector2(458 if west else 22, 220 if north else 9)
	draw_rect(Rect2(signal_pos - Vector2(20, 8), Vector2(40, 16)), INK)
	for i in range(3):
		draw_circle(signal_pos + Vector2((i - 1) * 12, 0), 4, MINT if i == 2 else Color("52607a"))
	draw_set_transform(Vector2.ZERO)


func _roof(origin: Vector2i, accent: Color) -> void:
	draw_set_transform(origin)
	draw_rect(Rect2(0, 0, 168, 144), INK)
	draw_rect(Rect2(3, 3, 162, 109), Color("64748c"))
	draw_rect(Rect2(6, 6, 156, 103), Color("354760"))
	for x in [16, 56]:
		draw_rect(Rect2(x, 18, 34, 36), INK)
		draw_rect(Rect2(x + 2, 20, 30, 30), Color("536983"))
		var hub := Vector2(x + 17, 35)
		draw_circle(hub, 13, INK)
		for blade in 6:
			var angle := blade * TAU / 6.0
			draw_line(hub, hub + (Vector2.RIGHT.rotated(angle) * 10).round(), PAINT, 3)
		draw_circle(hub, 4, Color("354760"))
		draw_rect(Rect2(x + 15, 54, 4, 24), PAINT)
	draw_rect(Rect2(31, 78, 100, 4), PAINT)
	draw_rect(Rect2(124, 18, 24, 78), INK)
	for y in range(24, 92, 9):
		draw_rect(Rect2(128, y, 16, 4), accent)
	for x in range(10, 160, 14):
		draw_rect(Rect2(x, 119, 10, 15), accent if x % 3 else PAINT)
		draw_rect(Rect2(x, 123, 10, 1), INK)
	draw_set_transform(Vector2.ZERO)


func _wall(rect: Rect2i) -> void:
	draw_set_transform(rect.get_center(), PI / 2 if rect.size.y > rect.size.x else 0.0)
	draw_rect(Rect2(-25, -7, 50, 15), INK)
	draw_rect(Rect2(-24, -6, 48, 12), GOLD)
	for x in range(-20, 21, 10):
		draw_line(Vector2(x + 2, -5), Vector2(x - 2, 5), INK, 5)
	draw_set_transform(Vector2.ZERO)


func _turret(rect: Rect2i) -> void:
	var center := Vector2(rect.get_center())
	var side := -1 if center.x < Map.CENTER.x else 1
	draw_rect(rect.grow(2), INK)
	draw_rect(rect, MINT)
	draw_circle(center, 10, INK)
	draw_line(center, center + Vector2(22 * side, 0), MINT, 6)
	draw_circle(center, 6, Color("398788"))
	_label("TURRET", center + Vector2(0, -18))


func _vehicle(rect: Rect2i) -> void:
	draw_rect(rect.grow(2), INK)
	draw_rect(rect, Color("418b91"))
	draw_rect(rect.grow(-3), MINT)
	for x in [rect.position.x + 6, rect.end.x - 19]:
		for y in [rect.position.y - 4, rect.end.y - 4]:
			draw_rect(Rect2(x, y, 13, 8), INK)
	draw_rect(Rect2(rect.end.x - 16, rect.position.y + 6, 7, 28), INK)
	_label("CORE", Vector2(rect.get_center()) + Vector2(-5, 4), 12)


func _label(text: String, at: Vector2, size := 14) -> void:
	var font := ThemeDB.fallback_font
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var start := at - Vector2(floorf(width / 2), 0)
	draw_rect(Rect2(start - Vector2(4, size + 1), Vector2(width + 8, size + 5)), INK)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
