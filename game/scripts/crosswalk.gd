extends Node2D

const Routes := preload("res://scripts/street_routes.gd")
const Ground := preload("res://scripts/ground.gd")
const Map := preload("res://content/crosswalk/p01.gd")
const INK := Color("10192b")
const MINT := Color("66e2cf")
const GOLD := Color("ffbd51")
const PAINT := Color("8394a2")


var catalog := preload("res://scripts/sprite_catalog.gd").new()
var boundaries := {}
var mark_breach := false
var structures := {}
var hp := {}
var placements: Dictionary[String, Ground] = {}
var foundations: Array[Rect2i] = []
var _routes := {}


func _ready() -> void:
	for point in Map.roof_positions():
		add_foundation("street_%d_%d" % [point.x, point.y], Rect2i(point, Map.ROOF_SIZE))
	for entry in Map.BASE:
		var rect: Rect2i = entry.rect
		var body := _add_solid(rect, entry.id, entry.sprite)
		body.set_meta("footprint", rect)
		structures[rect] = body
		hp[rect] = Map.durability(rect)
	for x in [-1, Map.BOUNDS.end.x]:
		boundaries["west" if x < 0 else "east"] = _add_solid(Rect2i(x, 0, 1, Map.BOUNDS.size.y), "limit_x_%d" % x, "")
	for y in [-1, Map.BOUNDS.end.y]:
		boundaries["north" if y < 0 else "south"] = _add_solid(Rect2i(0, y, Map.BOUNDS.size.x, 1), "limit_y_%d" % y, "")


func _add_solid(rect: Rect2i, id: String, sprite_key: String) -> StaticBody2D:
	assert(not placements.has(id))
	var body := StaticBody2D.new()
	body.position = Rect2(rect).get_center()
	var ground := Ground.new(body, id, sprite_key, rect.size)
	if not sprite_key.is_empty():
		placements[id] = ground
	add_child(body)
	return body


func add_foundation(id: String, rect: Rect2i, sprite_key := "buildings/street_building") -> void:
	# Keep the full foundation even when only part lies in the viewport.
	_add_solid(rect, id, sprite_key)
	foundations.append(rect)
	_routes.clear()


func routes(size: Vector2) -> Routes:
	if not _routes.has(size):
		_routes[size] = Routes.new(size, foundations)
	return _routes[size]


func entry_error(lane: String, variant: Dictionary, start: Vector2, frames: Array) -> String:
	var prefix := "%s / %s" % [lane, variant.id]
	if not Map.ENTRY.has(lane):
		return prefix + " unknown approach"
	var inward: Vector2 = Map.ENTRY[lane].direction
	var size: Vector2 = variant.size
	var feet := (start + Vector2(0, size.y / 2)).round()
	for key in frames:
		if not catalog.frames.has(key):
			return prefix + " unknown entry frame " + key
		for mirror in [false, true]:
			if catalog.frame_rect(key, feet, mirror).intersects(Rect2(Map.BOUNDS)):
				return prefix + " visible start for " + key
	var end := start + inward * Map.ENTRY_DISTANCE
	var sweep := Rect2(start - size / 2, size).merge(Rect2(end - size / 2, size))
	for rect in foundations:
		if sweep.intersects(Rect2(rect), true):
			return prefix + " blocked entry"
	for rect: Rect2i in structures:
		if standing(rect) and sweep.intersects(Rect2(rect), true):
			return prefix + " blocked entry"
	return spawn_error(lane, variant, end, Map.ENTRY[lane].start + inward * 104)


func spawn_error(lane: String, variant: Dictionary, start: Vector2, goal: Vector2) -> String:
	var size: Vector2 = variant.size
	var footprint := Rect2(start - size / 2, size)
	var prefix := "%s / %s" % [lane, variant.id]
	if not routes(size).clear(start, start):
		return prefix + " blocked spawn"
	for rect: Rect2i in structures:
		if standing(rect) and footprint.intersects(Rect2(rect)):
			return prefix + " blocked spawn"
	if routes(size).path(start, goal).is_empty():
		return prefix + " unreachable approach"
	return ""


func street_path(origin: Vector2, target: Vector2, size: Vector2) -> PackedVector2Array:
	var path := routes(size).path(origin, target)
	# Attackable structures stop the approach at first contact. Read current
	# solidity on every query so breaches and restorations apply immediately.
	for i in range(1, path.size()):
		var a := Vector3(path[i - 1].x, path[i - 1].y, 0)
		var b := Vector3(path[i].x, path[i].y, 0)
		var stopped := false
		for rect: Rect2i in structures:
			if not standing(rect):
				continue
			var hit = Routes.expanded(rect, size).intersects_segment(a, b)
			if hit != null:
				b = hit
				stopped = true
		if stopped:
			path.resize(i + 1)
			path[i] = Vector2(b.x, b.y)
			break
	return path


func standing(rect: Rect2i) -> bool:
	return structures[rect].collision_layer != 0


func show_health(rect: Rect2i, value: int) -> void:
	# A damaged building and a partially rebuilt ruin can have identical HP.
	hp[rect] = value
	if value == 0:
		structures[rect].collision_layer = 0
	elif value == Map.durability(rect):
		structures[rect].collision_layer = 1
	queue_redraw()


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
	for rect: Rect2i in structures:
		if not standing(rect):
			_rubble(rect)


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


func _rubble(rect: Rect2i) -> void:
	# Flat debris can lie along either axis of a breach.
	draw_set_transform(rect.get_center(), PI / 2 if rect.size.y > rect.size.x else 0.0)
	catalog.draw_frame(self, "buildings/rubble", Vector2(0, 6))
	draw_set_transform(Vector2.ZERO)
