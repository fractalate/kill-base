@tool
extends Node2D

const Placement := preload("res://gameplay/maps/building_placement.gd")
const Foundation := preload("res://gameplay/maps/foundation.gd")
const Spawn := preload("res://gameplay/maps/defender_spawn.gd")
const Lane := preload("res://gameplay/maps/entry_lane.gd")
@export var bounds := Rect2i(0, 0, 1280, 720)
@export_range(1, 256) var tile := 16


func capture_layout() -> Dictionary:
	var result := {"bounds": bounds, "tile": tile, "placements": [], "foundations": [], "entry": {}, "errors": []}
	if bounds.position != Vector2i.ZERO or bounds.size.x <= 0 or bounds.size.y <= 0:
		result.errors.append("bounds: expected positive bounds starting at (0, 0)")
	if tile <= 0:
		result.errors.append("tile: expected positive pixel size")
	if position != Vector2.ZERO:
		result.errors.append("position: keep MapRoot at (0, 0); move its ground nodes instead")
	var ids := {}
	var nodes: Array[Node] = [self]
	var sites := {}
	var cores := 0
	var spawns := 0
	while not nodes.is_empty():
		var node: Node = nodes.pop_front()
		nodes.append_array(node.get_children())
		if node is Node2D and (node.rotation != 0 or node.scale != Vector2.ONE or node.skew != 0):
			result.errors.append("%s: use position/vertical/size; rotated, skewed or scaled ground nodes are unsupported" % get_path_to(node))
		var point := Vector2.ZERO
		var parent := node
		while parent != self and parent != null:
			if parent is Node2D:
				point += parent.position
			parent = parent.get_parent()
		var path := str(get_path_to(node))
		if node is Placement:
			var id: String = node.placement_id
			if id.is_empty() or ids.has(id):
				result.errors.append("%s.placement_id: empty or duplicate ID '%s'" % [path, id])
			ids[id] = true
			if node.building == null or node.building.kind != "building":
				result.errors.append("%s.building: missing building Definition" % path)
				continue
			var size: Vector2 = node.footprint_size()
			if not point.is_finite() or not size.is_finite() or size.x <= 0 or size.y <= 0:
				result.errors.append("%s: expected finite position and positive ground size" % path)
			var entry := {"id": id, "role": node.role, "building_id": node.building.id,
				"rect": Rect2(point, size), "vertical": node.vertical, "source": path}
			if node is Foundation:
				result.foundations.append(entry)
			else:
				if sites.has(entry.rect):
					result.errors.append("%s.position: duplicate building footprint (first: %s)" % [path, sites[entry.rect]])
				sites[entry.rect] = path
				if node.role == "core":
					cores += 1
				if not Rect2(bounds).intersects(entry.rect):
					result.errors.append("%s.position: initial building must intersect bounds" % path)
				result.placements.append(entry)
		elif node is Spawn:
			spawns += 1
			result.spawn = point
		elif node is Lane:
			if result.entry.has(node.lane):
				result.errors.append("%s.lane: duplicate lane '%s'" % [path, node.lane])
			var inward: Vector2 = {"west": Vector2.RIGHT, "east": Vector2.LEFT, "north": Vector2.DOWN, "south": Vector2.UP}.get(node.lane, Vector2.ZERO)
			if node.direction != inward or inward == Vector2.ZERO:
				result.errors.append("%s.direction: expected inward unit direction" % path)
			result.entry[node.lane] = {"start": point, "direction": node.direction}
	if cores != 1:
		result.errors.append("placements: expected exactly one Core")
	if spawns != 1:
		result.errors.append("spawn: expected exactly one DefenderSpawn")
	return result


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(capture_layout().errors)


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(bounds, Color(0.5, 0.65, 1.0), false, 2.0)
