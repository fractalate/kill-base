extends RefCounted

const Routes := preload("res://gameplay/navigation/street_routes.gd")
const ENTRY_DISTANCE := 32
const INSIDE_MARGIN := 0.25


static func approach_error(approach: Dictionary) -> String:
	if not approach.get("start") is Vector2 or not approach.start.is_finite():
		return "start: expected finite Vector2"
	if not approach.get("direction") is Vector2 or not approach.direction.is_finite() or approach.direction.is_zero_approx():
		return "direction: expected finite nonzero Vector2"
	return ""


# Ray/slab intersection with the map inset by the actor's half footprint.
# No distance cap: a ring may begin far beyond the viewport and enter diagonally.
static func ingress(start: Vector2, direction: Vector2, size: Vector2, bounds: Rect2) -> Dictionary:
	var limits := Rect2(bounds.position + size / 2, bounds.size - size)
	if limits.size.x <= 0 or limits.size.y <= 0:
		return {}
	var near := 0.0
	var far := INF
	for axis in 2:
		if is_zero_approx(direction[axis]):
			if start[axis] < limits.position[axis] or start[axis] > limits.end[axis]:
				return {}
			continue
		var a: float = (limits.position[axis] - start[axis]) / direction[axis]
		var b: float = (limits.end[axis] - start[axis]) / direction[axis]
		near = maxf(near, minf(a, b))
		far = minf(far, maxf(a, b))
	if far <= near + INSIDE_MARGIN:
		return {}
	var distance := minf(maxf(ENTRY_DISTANCE, near + INSIDE_MARGIN), far - INSIDE_MARGIN)
	return {"end": start + direction * distance,
		"goal": start + direction * minf(maxf(104, distance), far - INSIDE_MARGIN)}


# Same validator for authored-map preflight, generated attempts and live solids.
static func entry_error(id: String, variant: Dictionary, start: Vector2, frames: Array,
		bounds: Rect2, entries: Dictionary, frame_geometry: RefCounted,
		foundations: Array[Rect2], structures: Array[Rect2], routes: RefCounted,
		generated: Dictionary = {}) -> String:
	var prefix := "%s / %s" % [id, variant.id]
	if generated.is_empty() and not entries.has(id):
		return prefix + " unknown approach"
	var approach: Dictionary = generated if not generated.is_empty() else entries[id]
	var error := approach_error(approach)
	if not error.is_empty():
		return prefix + " " + error
	if not start.is_finite():
		return prefix + " start: expected finite Vector2"
	var inward: Vector2 = approach.direction.normalized()
	var size: Vector2 = variant.size
	if Rect2(start - size / 2, size).intersects(bounds):
		return prefix + " visible ground footprint at start"
	var feet := (start + Vector2(0, size.y / 2)).round()
	for key in frames:
		if not frame_geometry.frames.has(key):
			return prefix + " unknown entry frame " + key
		for mirror in [false, true]:
			if frame_geometry.frame_rect(key, feet, mirror).intersects(bounds):
				return prefix + " visible start for " + key
	var crossing := ingress(start, inward, size, bounds)
	if crossing.is_empty():
		return prefix + " direction never enters bounds"
	# Exact swept footprint, not the diagonal's enclosing rectangle.
	for rect in foundations + structures:
		if Routes.expanded(rect, size).intersects_segment(Vector3(start.x, start.y, 0), Vector3(crossing.end.x, crossing.end.y, 0)) != null:
			return prefix + " blocked entry"
	return spawn_error(id, variant, crossing.end, crossing.goal, structures, routes)


static func spawn_error(id: String, variant: Dictionary, start: Vector2, goal: Vector2,
		structures: Array[Rect2], routes: RefCounted) -> String:
	var footprint := Rect2(start - Vector2(variant.size) / 2, variant.size)
	var prefix := "%s / %s" % [id, variant.id]
	if not routes.clear(start, start):
		return prefix + " blocked spawn"
	for rect in structures:
		if footprint.intersects(rect):
			return prefix + " blocked spawn"
	if routes.path(start, goal).is_empty():
		return prefix + " unreachable approach"
	return ""
