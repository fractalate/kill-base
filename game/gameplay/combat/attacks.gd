extends RefCounted

const Runner := preload("res://gameplay/enemies/runner.gd")
const World := preload("res://core/simulation/world.gd")


static func clear_line(world: World, start: Vector2, end: Vector2, source := Rect2()) -> bool:
	var a := Vector3(start.x, start.y, 0)
	var b := Vector3(end.x, end.y, 0)
	for rect in world.foundations:
		if World.Routes.expanded(rect, Vector2.ZERO).intersects_segment(a, b) != null:
			return false
	for rect: Rect2 in world.structures:
		if rect != source and world.standing(rect):
			if World.Routes.expanded(rect, Vector2.ZERO).intersects_segment(a, b) != null:
				return false
	return true


static func swept(world: World, origin: Vector2, aim: Vector2, box: Rect2, weapon = null) -> bool:
	if weapon == null:
		weapon = world.Content.weapon
	# A sector can catch a corner, the nearest point on a face, or either
	# radial edge can cross the box without enclosing any of its corners.
	var reach: float = weapon.reach
	var angle := deg_to_rad(weapon.arc / 2.0)
	var near := origin.clamp(box.position, box.end)
	if origin.distance_squared_to(near) > reach * reach:
		return false
	if not clear_line(world, origin, box.get_center()):
		return false
	for point: Vector2 in [near, box.position, box.end, Vector2(box.position.x, box.end.y),
			Vector2(box.end.x, box.position.y)]:
		var offset := point - origin
		if offset.length_squared() <= reach * reach and absf(aim.angle_to(offset)) <= angle:
			return true
	var volume := World.Routes.expanded(box, Vector2.ZERO)
	for edge in [-angle, angle]:
		var tip := origin + aim.rotated(edge) * reach
		if volume.intersects_segment(Vector3(origin.x, origin.y, 0), Vector3(tip.x, tip.y, 0)) != null:
			return true
	return false


static func nearest(world: World, source: Rect2, runners: Array[Runner], reach: float) -> Runner:
	var origin := Rect2(source).get_center()
	var best: Runner
	var limit := reach * reach
	for runner in runners:
		var target := runner.ground.hitbox().get_center()
		var distance := origin.distance_squared_to(target)
		if distance > limit or (distance == limit and best and runner.serial > best.serial):
			continue
		if clear_line(world, origin, target, source):
			best = runner
			limit = distance
	return best


static func segment_fraction(start: Vector2, end: Vector2, box: Rect2) -> float:
	var hit: Variant = World.Routes.expanded(box, Vector2.ZERO).intersects_segment(Vector3(start.x, start.y, 0), Vector3(end.x, end.y, 0))
	if hit == null:
		return INF
	var delta := end - start
	return clampf((Vector2(hit.x, hit.y) - start).dot(delta) / delta.length_squared(), 0.0, 1.0) if not delta.is_zero_approx() else 0.0


static func cover_fraction(world: World, start: Vector2, end: Vector2) -> float:
	var first := INF
	for box: Rect2 in world.foundations:
		first = minf(first, segment_fraction(start, end, box))
	for box: Rect2 in world.structures:
		if world.standing(box):
			first = minf(first, segment_fraction(start, end, box))
	return first
