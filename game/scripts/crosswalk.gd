extends Node2D

const Ground := preload("res://scripts/ground.gd")
const Map := preload("res://content/crosswalk/p01.gd")
const INK := Color("10192b")
const MINT := Color("66e2cf")
const GOLD := Color("ffbd51")
const PAINT := Color("8394a2")


var catalog := preload("res://scripts/sprite_catalog.gd").new()
var structures := {}
var hp := {}
var placements: Dictionary[String, Ground] = {}
var foundations: Array[Rect2i] = []
var _street_grids := {}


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
		_add_solid(Rect2i(x, 0, 1, Map.BOUNDS.size.y), "limit_x_%d" % x, "")
	for y in [-1, Map.BOUNDS.end.y]:
		_add_solid(Rect2i(0, y, Map.BOUNDS.size.x, 1), "limit_y_%d" % y, "")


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
	_street_grids.clear()


func _build_streets(size: Vector2) -> Dictionary:
	var streets := AStarGrid2D.new()
	streets.region = Rect2i(Vector2i.ZERO, Map.GRID)
	streets.cell_size = Vector2.ONE * Map.TILE
	streets.offset = streets.cell_size / 2
	streets.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	streets.update()
	var obstacles: Array[AABB] = []
	for foundation in foundations:
		var clearance := Rect2(Vector2(foundation.position) - size / 2, Vector2(foundation.size) + size)
		obstacles.append(AABB(Vector3(clearance.position.x, clearance.position.y, -1),
				Vector3(clearance.size.x, clearance.size.y, 2)))
		for x in Map.GRID.x:
			for y in Map.GRID.y:
				var cell := Vector2i(x, y)
				if clearance.has_point(streets.get_point_position(cell)):
					streets.set_point_solid(cell)
	return {"grid": streets, "obstacles": obstacles}


func street_step(origin: Vector2, target: Vector2, size: Vector2) -> Vector2:
	# Share the broad route search between actors with identical ground dimensions.
	if not _street_grids.has(size):
		_street_grids[size] = _build_streets(size)
	var streets: AStarGrid2D = _street_grids[size].grid
	for volume: AABB in _street_grids[size].obstacles:
		if volume.intersects_segment(Vector3(origin.x, origin.y, 0), Vector3(target.x, target.y, 0)) != null:
			var start := Vector2i(origin / Map.TILE)
			var end := Vector2i(target / Map.TILE)
			var path := streets.get_point_path(start, end, true)
			if path.size() > 1:
				return path[1]
			break
	return target


func show_health(rect: Rect2i, value: int) -> void:
	hp[rect] = value
	structures[rect].collision_layer = 1 if value > 0 else 0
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
		if hp[rect] == 0:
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
