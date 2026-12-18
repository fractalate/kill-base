extends CharacterBody2D

const Rules := preload("res://gameplay/combat/rules.gd")

const Content := preload("res://core/content_registry/content.gd")
const Catalog := preload("res://presentation/rendering/sprite_catalog.gd")
const Ground := preload("res://gameplay/navigation/ground.gd")
const CONTACT_MARGIN := 0.2

var entry_lane := ""
var entry_boundary: StaticBody2D
var manual_entry := false
var revealed := false
var serial: int
var definition: Dictionary
var ground: Ground
var hp: int
var contact_ready := 0
var melee_ready := 0
var building_target := Rect2i()
var obstacle := Rect2i()
var facing := 1
var destination := Vector2.INF
var pushed_contact := false
var pursuing := false
var waypoint := Vector2.INF


func _init(variant := Content.default_enemy) -> void:
	definition = variant
	hp = definition.hp


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 3
	ground = Ground.new(self, "enemy_%d" % serial, definition.sprite, definition.size,
			definition.get("hitbox", Rect2()))


func begin_entry(world: Node2D, lane: String, stepped: bool) -> void:
	entry_lane = lane
	manual_entry = stepped
	var direction: Vector2 = Content.entries[lane].direction
	facing = -1 if direction.x < 0 else 1
	waypoint = Content.entries[lane].start + direction * 104
	entry_boundary = world.boundaries[lane]
	add_collision_exception_with(entry_boundary)


func advance_entry(distance: float) -> void:
	var inward: Vector2 = Content.entries[entry_lane].direction
	var goal := position + inward * distance
	var hit := move_and_collide(inward * distance, false, 0.0)
	# Discard subpixel recovery from the restored edge on an unobstructed test step.
	if manual_entry and not hit and position.distance_to(goal) < 0.001:
		position = goal
	if entry_boundary and Rect2(Content.bounds).encloses(ground.footprint()):
		remove_collision_exception_with(entry_boundary)
		entry_boundary = null


func first_visible(catalog: Catalog) -> bool:
	if revealed or entry_lane.is_empty():
		return false
	var key := ground.sprite_key
	var rect := Rect2i(catalog.frame_rect(key, ground.anchor().round(), facing < 0))
	var slice := rect.intersection(Content.bounds)
	if not slice.has_area():
		return false
	var image := catalog.images[key]
	for y in range(slice.position.y, slice.end.y):
		for x in range(slice.position.x, slice.end.x):
			var u := rect.end.x - 1 - x if facing < 0 else x - rect.position.x
			if image.get_pixel(u, y - rect.position.y).a > 0:
				revealed = true
				return true
	return false


func _matches(rule: String, rect: Rect2i, standing: bool) -> bool:
	match rule:
		"core": return rect == Content.core_site
		"building": return true
		"wall": return rect in Content.walls
		"turret": return rect in Content.turrets
		"attacking_building": return standing and rect in Content.turrets
		"rebuild", "nearby_rebuild": return not standing
	return false


func select_target(world: Node2D, defender: Vector2, core_alive: bool) -> Vector2:
	pursuing = false
	building_target = Rect2i()
	var priorities: Array = definition.priorities
	if not core_alive:
		priorities = definition.get("after_core", priorities)
	for rule in priorities:
		if rule == "destination":
			if destination.is_finite():
				return destination
			continue
		if rule in ["defender", "nearby_defender"]:
			if rule == "defender" or position.distance_to(defender) <= definition.notice:
				pursuing = true
				return defender
			continue
		var nearest := INF
		for entry in Content.placements:
			var rect: Rect2i = entry.rect
			if world.hp[rect] <= 0 or (rect == Content.core_site and not core_alive):
				continue
			if not _matches(rule, rect, world.standing(rect)):
				continue
			var distance := position.distance_to(Rect2(rect).get_center())
			if rule == "nearby_rebuild" and distance > definition.notice:
				continue
			# Authored placement order breaks ties within a priority.
			if distance < nearest:
				nearest = distance
				building_target = rect
		if building_target.has_area():
			return Rect2(building_target).get_center()
	return position


func in_melee_range(site: Rect2i) -> bool:
	return ground.footprint().grow(CONTACT_MARGIN).intersects(Rect2(site), true)


func advance(world: Node2D, defender: Vector2, core_alive: bool, delta: float,
		defender_size := Vector2(Content.spawn_rect.size)) -> void:
	obstacle = Rect2i()
	if manual_entry:
		return
	if entry_boundary:
		advance_entry(float(definition.speed) * delta)
		return
	var target := select_target(world, defender, core_alive)
	if building_target == Content.core_site and waypoint.is_finite():
		if position.distance_to(waypoint) < 4:
			waypoint = Vector2.INF
		else:
			target = waypoint
	# A runner can stop to attack passable rubble without blocking the lane for others.
	if building_target.has_area() and not world.standing(building_target) and in_melee_range(building_target):
		target = position
	var path: PackedVector2Array = world.street_path(position, target, ground.size)
	var step := path[1] if path.size() > 1 else position
	var direction := position.direction_to(step)
	if absf(direction.x) > 0.01:
		facing = 1 if direction.x > 0 else -1
	var motion := direction * float(definition.speed) * delta
	# Land on turn points before sweeping the next segment.
	if (path.size() > 2 or step == target) and step.distance_to(position) < motion.length():
		motion = step - position
	var hit := move_and_collide(motion)
	if hit:
		var body := hit.get_collider()
		if body.has_meta("footprint"):
			obstacle = body.get_meta("footprint")
		else:
			# Slide past queues without walking through other runners.
			var slide := hit.get_remainder().slide(hit.get_normal())
			if body is CharacterBody2D and slide.length() < motion.length() * 0.4:
				slide = direction.orthogonal() * motion.length() * (1 if serial % 2 else -1)
			move_and_collide(slide)
	var away := position - defender
	var overlap := (ground.size + defender_size) / 2 - away.abs()
	if overlap.x > 0 and overlap.y > 0:
		var axis := Vector2.RIGHT if overlap.x < overlap.y else Vector2.DOWN
		if away.dot(axis) < 0:
			axis = -axis
		move_and_collide(axis * overlap)


func yield_to_player(movement: Vector2, defender: Vector2) -> void:
	if movement.is_zero_approx() or manual_entry or entry_boundary:
		return
	var away := position - defender
	if away.dot(movement) <= 0:
		return
	var side := movement.normalized().orthogonal()
	var offset := away.dot(side)
	if offset < 0 or (is_zero_approx(offset) and serial % 2 == 1):
		side = -side
	# Nao ignores the runner layer. Move the runner sideways against the
	# other bodies, trying the opposite side if the queue blocks the first.
	var push := side * movement.length() * 1.5
	var hit := move_and_collide(push)
	if hit and hit.get_travel().length() < 0.1:
		move_and_collide(-push)


func touching(defender_hitbox: Rect2) -> bool:
	return ground.hitbox().grow(CONTACT_MARGIN).intersects(defender_hitbox, true)


func imminent(defender: Rect2, world: Node2D) -> bool:
	if not pursuing or obstacle.has_area():
		return false
	var box := ground.hitbox()
	var gap := ((box.get_center() - defender.get_center()).abs() - (box.size + defender.size) / 2).max(Vector2.ZERO)
	if gap.length() > Rules.WARNING_GAP:
		return false
	var path: PackedVector2Array = world.street_path(position, defender.get_center(), ground.size)
	return path.size() == 2 and path[1].is_equal_approx(defender.get_center())
