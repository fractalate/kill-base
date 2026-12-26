extends Node2D

const Routes := preload("res://gameplay/navigation/street_routes.gd")
const EntryGeometry := preload("res://gameplay/navigation/entry_geometry.gd")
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
	get: return buildings.health_by_site()
var placements: Dictionary[String, Ground] = {}
var foundations: Array[Rect2] = []
var target_participants: Callable
var _routes := {}


func _ready() -> void:
	entry_frames = preload("res://core/content_registry/frame_geometry.gd").new(Content.frames)
	for entry in Content.foundations:
		add_foundation(entry.id, entry.rect, entry.sprite)
	for entry in Content.placements:
		var rect: Rect2 = entry.rect
		var body := _add_solid(rect, entry.id, entry.sprite)
		body.set_meta("footprint", rect)
		body.set_meta("id", entry.id)
		structures[rect] = body
		buildings.register(entry.id, rect, Content.building_at(rect))
	for x in [-1, Content.bounds.end.x]:
		boundaries["west" if x < 0 else "east"] = _add_solid(Rect2(x, 0, 1, Content.bounds.size.y), "limit_x_%d" % x, "")
	for y in [-1, Content.bounds.end.y]:
		boundaries["north" if y < 0 else "south"] = _add_solid(Rect2(0, y, Content.bounds.size.x, 1), "limit_y_%d" % y, "")


func _add_solid(rect: Rect2, id: String, sprite_key: String) -> StaticBody2D:
	assert(not placements.has(id))
	var body := StaticBody2D.new()
	body.position = Rect2(rect).get_center()
	var ground := Ground.new(body, id, sprite_key, rect.size)
	if not sprite_key.is_empty():
		placements[id] = ground
	add_child(body)
	return body


func add_foundation(id: String, rect: Rect2, sprite_key: String = "") -> void:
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


func _standing_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for rect: Rect2 in structures:
		if standing(rect):
			result.append(rect)
	return result


func entry_error(id: String, variant: Dictionary, start: Vector2, frames: Array, generated: Dictionary = {}) -> String:
	return EntryGeometry.entry_error(id, variant, start, frames, Content.bounds,
		Content.entries, entry_frames, foundations, _standing_rects(), routes(variant.size), generated)


func spawn_error(id: String, variant: Dictionary, start: Vector2, goal: Vector2) -> String:
	return EntryGeometry.spawn_error(id, variant, start, goal, _standing_rects(), routes(variant.size))


func street_path(origin: Vector2, target: Vector2, size: Vector2) -> PackedVector2Array:
	var path := routes(size).path(origin, target)
	# Attackable structures stop the approach at first contact. Read current
	# solidity on every query so breaches and restorations apply immediately.
	for i in range(1, path.size()):
		var a := Vector3(path[i - 1].x, path[i - 1].y, 0)
		var b := Vector3(path[i].x, path[i].y, 0)
		var stopped := false
		for rect: Rect2 in structures:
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


func standing(rect: Rect2) -> bool:
	return buildings.operational(buildings.id_at(rect))


func defender_records(hint: Vector2) -> Array:
	if target_participants.is_valid():
		return target_participants.call()
	# Unstarted geometry fixtures supply one explicit Defender position through this port.
	return [{"id": "defender:hint", "kind": "defender", "participant_id": 0, "position": hint, "eligible": true}] if hint.is_finite() else []


func building_records() -> Array:
	var records: Array = []
	for entry in Content.placements:
		var rect: Rect2 = entry.rect
		var state: Dictionary = buildings.snapshot(entry.id)
		records.append({"id": entry.id, "kind": "building", "position": rect.get_center(), "site": rect,
			"eligible": state.hp > 0, "operational": state.lifecycle == "operational", "functions": state.effect.functions,
			"level": state.level, "path": state.path,
			"pending": state.pending, "lifecycle": state.lifecycle,
			"type_id": Content.building_at(rect).definition_id, "role": "core" if rect == Content.core_site else ("turret" if rect in Content.turrets else "wall")})
	return records


func set_health(rect: Rect2, value: int) -> void:
	buildings.set_health(buildings.id_at(rect), value)
	structures[rect].collision_layer = 1 if standing(rect) else 0
	queue_redraw()


func shutdown() -> void:
	target_participants = Callable()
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
	for rect: Rect2 in structures:
		if not standing(rect):
			_rubble(rect)


func _rubble(rect: Rect2) -> void:
	var destroyed: String = Content.building_at(rect).get("destroyed", "")
	if not destroyed.is_empty():
		catalog.draw_frame(self, destroyed, remains_anchor(rect))
		return
	if rect == Content.core_site:
		# Neutral debris deliberately has no setting/vehicle-specific details.
		var point := remains_anchor(rect)
		draw_rect(Rect2(point + Vector2(-29, -12), Vector2(19, 9)), Color("727983"))
		draw_rect(Rect2(point + Vector2(-7, -18), Vector2(20, 14)), Color("444e5a"))
		draw_rect(Rect2(point + Vector2(16, -9), Vector2(13, 7)), Color("90969d"))
		return
	# Flat debris can lie along either axis of a breach.
	draw_set_transform(rect.get_center(), PI / 2 if rect.size.y > rect.size.x else 0.0)
	catalog.draw_frame(self, Content.building_at(rect).get("rubble", Content.buildings.wall.rubble), Vector2(0, 6))
	draw_set_transform(Vector2.ZERO)


func remains_anchor(site: Rect2) -> Vector2:
	return site.get_center() + Vector2(0, site.size.y / 2)


func remains_bounds(site: Rect2) -> Rect2:
	var sprite: String = Content.building_at(site).get("destroyed", "")
	return catalog.frame_rect(sprite, remains_anchor(site)) if not sprite.is_empty() else Rect2(remains_anchor(site) + Vector2(-32, -18), Vector2(64, 18))
