extends Node2D

const Routes := preload("res://gameplay/navigation/street_routes.gd")
const Ground := preload("res://gameplay/navigation/ground.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
var presentation_enabled := true
var _catalog: RefCounted
var catalog: RefCounted:
	get:
		if _catalog == null and presentation_enabled:
			_catalog = load("res://presentation/rendering/sprite_catalog.gd").new()
		return _catalog
var entry_frames: RefCounted
var boundaries := {}
var markers := {}
var structures := {}
var buildings := preload("res://gameplay/buildings/building_state.gd").new()
var hp: Dictionary:
	get: return buildings.hp
var placements: Dictionary[String, Ground] = {}
var foundations: Array[Rect2i] = []
var _routes := {}


func _ready() -> void:
	entry_frames = preload("res://core/content_registry/frame_geometry.gd").new(Content.frames)
	for point in Content.roof_positions():
		add_foundation("street_%d_%d" % [point.x, point.y], Rect2i(point, Content.foundation_size))
	for entry in Content.placements:
		var rect: Rect2i = entry.rect
		var body := _add_solid(rect, entry.id, entry.sprite)
		body.set_meta("footprint", rect)
		body.set_meta("id", entry.id)
		structures[rect] = body
		buildings.register(rect, Content.durability(rect))
	for x in [-1, Content.bounds.end.x]:
		boundaries["west" if x < 0 else "east"] = _add_solid(Rect2i(x, 0, 1, Content.bounds.size.y), "limit_x_%d" % x, "")
	for y in [-1, Content.bounds.end.y]:
		boundaries["north" if y < 0 else "south"] = _add_solid(Rect2i(0, y, Content.bounds.size.x, 1), "limit_y_%d" % y, "")


func _add_solid(rect: Rect2i, id: String, sprite_key: String) -> StaticBody2D:
	assert(not placements.has(id))
	var body := StaticBody2D.new()
	body.position = Rect2(rect).get_center()
	var ground := Ground.new(body, id, sprite_key, rect.size)
	if not sprite_key.is_empty():
		placements[id] = ground
	add_child(body)
	return body


func add_foundation(id: String, rect: Rect2i, sprite_key: String = "") -> void:
	if sprite_key.is_empty():
		sprite_key = Content.buildings.foundation.sprite
	# Keep the full foundation even when only part lies in the viewport.
	_add_solid(rect, id, sprite_key)
	foundations.append(rect)
	_routes.clear()


func routes(size: Vector2) -> Routes:
	if not _routes.has(size):
		_routes[size] = Routes.new(size, foundations, Content.bounds)
	return _routes[size]


func entry_error(lane: String, variant: Dictionary, start: Vector2, frames: Array) -> String:
	var prefix := "%s / %s" % [lane, variant.id]
	if not Content.entries.has(lane):
		return prefix + " unknown approach"
	var inward: Vector2 = Content.entries[lane].direction
	var size: Vector2 = variant.size
	var feet := (start + Vector2(0, size.y / 2)).round()
	for key in frames:
		if not entry_frames.frames.has(key):
			return prefix + " unknown entry frame " + key
		for mirror in [false, true]:
			if entry_frames.frame_rect(key, feet, mirror).intersects(Rect2(Content.bounds)):
				return prefix + " visible start for " + key
	var end := start + inward * Content.ENTRY_DISTANCE
	var sweep := Rect2(start - size / 2, size).merge(Rect2(end - size / 2, size))
	for rect in foundations:
		if sweep.intersects(Rect2(rect), true):
			return prefix + " blocked entry"
	for rect: Rect2i in structures:
		if standing(rect) and sweep.intersects(Rect2(rect), true):
			return prefix + " blocked entry"
	return spawn_error(lane, variant, end, Content.entries[lane].start + inward * 104)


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
	return buildings.solid[rect]


func set_health(rect: Rect2i, value: int) -> void:
	buildings.set_health(rect, value)
	structures[rect].collision_layer = 1 if standing(rect) else 0
	queue_redraw()


func shutdown() -> void:
	presentation_enabled = false
	for actor in get_children():
		if actor is CanvasItem:
			actor.hide()
		actor.set_process(false)
		if actor is PhysicsBody2D:
			remove_child(actor)
			actor.queue_free()
	boundaries.clear()
	markers.clear()
	structures.clear()
	placements.clear()
	foundations.clear()
	_routes.clear()
	buildings = preload("res://gameplay/buildings/building_state.gd").new()


func _draw() -> void:
	if not presentation_enabled:
		return
	if Content.arena.has_method("draw_ground"):
		Content.arena.draw_ground(self, Content.bounds)
	else:
		draw_rect(Content.bounds, Color("334157"))
	for rect: Rect2i in structures:
		if not standing(rect):
			_rubble(rect)


func _rubble(rect: Rect2i) -> void:
	# Flat debris can lie along either axis of a breach.
	draw_set_transform(rect.get_center(), PI / 2 if rect.size.y > rect.size.x else 0.0)
	catalog.draw_frame(self, Content.buildings.wall.rubble, Vector2(0, 6))
	draw_set_transform(Vector2.ZERO)
