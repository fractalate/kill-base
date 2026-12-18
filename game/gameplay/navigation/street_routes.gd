extends RefCounted

# Sweep the center against foundations expanded by half the footprint.
# A visibility graph keeps sub-tile alleys usable without snapping to tile centers.
const Content := preload("res://core/content_registry/content.gd")
const CORNER_MARGIN := 0.25

var limits: Rect2
var solids: Array[AABB] = []
var corners := AStar2D.new()


static func expanded(rect: Rect2, size: Vector2) -> AABB:
	return AABB(Vector3(rect.position.x - size.x / 2, rect.position.y - size.y / 2, -1),
		Vector3(rect.size.x + size.x, rect.size.y + size.y, 2))


func _init(size: Vector2, foundations: Array[Rect2i]) -> void:
	limits = Rect2(size / 2, Vector2(Content.bounds.size) - size)
	for rect in foundations:
		solids.append(expanded(rect, size))


func clear(a: Vector2, b: Vector2) -> bool:
	if not limits.encloses(Rect2(a, b - a).abs()):
		return false
	for solid in solids:
		if solid.intersects_segment(Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0)) != null:
			return false
	return true


func _connect_point(id: int, point: Vector2) -> void:
	corners.add_point(id, point)
	for other in corners.get_point_ids():
		if id != other and clear(point, corners.get_point_position(other)):
			corners.connect_points(id, other)


func _build_graph() -> void:
	for volume in solids:
		for x in [volume.position.x - CORNER_MARGIN, volume.end.x + CORNER_MARGIN]:
			for y in [volume.position.y - CORNER_MARGIN, volume.end.y + CORNER_MARGIN]:
				var point := Vector2(x, y)
				if clear(point, point):
					_connect_point(corners.get_point_count() + 2, point)


func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	if clear(a, b):
		return PackedVector2Array([a, b])
	if not clear(a, a) or not clear(b, b):
		return PackedVector2Array()
	if corners.get_point_count() == 0:
		_build_graph()
	_connect_point(0, a)
	_connect_point(1, b)
	var result := corners.get_point_path(0, 1)
	corners.remove_point(0)
	corners.remove_point(1)
	return result
