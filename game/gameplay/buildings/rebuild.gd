extends RefCounted

const World := preload("res://core/simulation/world.gd")
const CLEARANCE := 0.1


# Plan every landing before moving anyone. Defenders get first choice in round order, followed by
# runners in spawn order. Leave the breach open if a safe exit is unavailable.
static func clear_site(world: World, site: Rect2, actors: Array) -> bool:
	var landings := {}
	var occupied: Array[Rect2] = []
	for actor in actors:
		var box: Rect2 = actor.ground.footprint()
		if not box.intersects(Rect2(site)):
			occupied.append(box)
	for actor in actors:
		var box: Rect2 = actor.ground.footprint()
		if not box.intersects(Rect2(site)):
			continue
		var point := _landing(world, site, box, occupied)
		if not point.is_finite():
			return false
		landings[actor] = point
		occupied.append(Rect2(point - box.size / 2, box.size))
	for actor in landings:
		actor.position = landings[actor]
	return true


static func _landing(world: World, site: Rect2, box: Rect2, occupied: Array[Rect2]) -> Vector2:
	var center := box.get_center()
	var half := box.size / 2
	var best := Vector2.INF
	var shortest := INF
	# Search the perimeter of the foundation expanded by this actor's footprint.
	for normal: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var side := normal.orthogonal()
		var extent := site.size / 2 + half
		var face := site.get_center() + normal * (normal.abs().dot(extent) + CLEARANCE)
		var limit := side.abs().dot(extent)
		var projected := (center - face).dot(side)
		var max_step := ceili(limit * 2)
		for step in range(-max_step, max_step + 1):
			var offset := projected + step
			if absf(offset) > limit:
				continue
			var point := face + side * offset
			var distance := center.distance_squared_to(point)
			if distance >= shortest:
				continue
			var candidate := Rect2(point - half, box.size)
			if not _free(world, center, candidate, occupied):
				continue
			shortest = distance
			best = point
	return best


static func _free(world: World, from: Vector2, box: Rect2, occupied: Array[Rect2]) -> bool:
	var point := box.get_center()
	if not world.routes(box.size).clear(from, point):
		return false
	for other in occupied:
		if box.intersects(other):
			return false
	for rect: Rect2 in world.structures:
		if not world.standing(rect):
			continue
		var solid := World.Routes.expanded(rect, box.size)
		if solid.intersects_segment(Vector3(from.x, from.y, 0), Vector3(point.x, point.y, 0)) != null:
			return false
	return true
