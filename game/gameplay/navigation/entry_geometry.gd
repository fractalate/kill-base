extends RefCounted

const ENTRY_DISTANCE := 32


# One validator for frozen-map preflight and the live world's current solids.
static func entry_error(lane: String, variant: Dictionary, start: Vector2, frames: Array,
		bounds: Rect2, entries: Dictionary, frame_geometry: RefCounted,
		foundations: Array[Rect2], structures: Array[Rect2], routes: RefCounted) -> String:
	var prefix := "%s / %s" % [lane, variant.id]
	if not entries.has(lane):
		return prefix + " unknown approach"
	var inward: Vector2 = entries[lane].direction
	var size: Vector2 = variant.size
	var feet := (start + Vector2(0, size.y / 2)).round()
	for key in frames:
		if not frame_geometry.frames.has(key):
			return prefix + " unknown entry frame " + key
		for mirror in [false, true]:
			if frame_geometry.frame_rect(key, feet, mirror).intersects(bounds):
				return prefix + " visible start for " + key
	var end := start + inward * ENTRY_DISTANCE
	var sweep := Rect2(start - size / 2, size).merge(Rect2(end - size / 2, size))
	for rect in foundations + structures:
		if sweep.intersects(rect, true):
			return prefix + " blocked entry"
	return spawn_error(lane, variant, end, entries[lane].start + inward * 104, structures, routes)


static func spawn_error(lane: String, variant: Dictionary, start: Vector2, goal: Vector2,
		structures: Array[Rect2], routes: RefCounted) -> String:
	var footprint := Rect2(start - Vector2(variant.size) / 2, variant.size)
	var prefix := "%s / %s" % [lane, variant.id]
	if not routes.clear(start, start):
		return prefix + " blocked spawn"
	for rect in structures:
		if footprint.intersects(rect):
			return prefix + " blocked spawn"
	if routes.path(start, goal).is_empty():
		return prefix + " unreachable approach"
	return ""
