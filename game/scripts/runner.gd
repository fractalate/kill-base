extends CharacterBody2D

const Map := preload("res://content/crosswalk/p01.gd")
const Ground := preload("res://scripts/ground.gd")
const CONTACT_MARGIN := 0.2

var serial: int
var definition: Dictionary
var ground: Ground
var hp: int
var contact_ready := 0
var melee_ready := 0
var obstacle := Rect2i()
var facing := 1
var destination := Vector2.INF
var pursuing := false
var waypoint := Vector2.INF


func _init(variant := Map.RUNNER) -> void:
	definition = variant
	hp = definition.hp


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 3
	ground = Ground.new(self, "enemy_%d" % serial, definition.sprite, definition.size,
			definition.get("hitbox", Rect2()))


func advance(world: Node2D, defender: Vector2, core_alive: bool, delta: float,
		defender_size := Vector2(Map.NAO.size)) -> void:
	obstacle = Rect2i()
	var hunt: bool = not core_alive or position.distance_to(defender) <= definition.notice
	var target := defender if hunt else Vector2(Map.CENTER)
	# Follow the street to the crossing until a nearby Defender draws pursuit.
	if not hunt and waypoint.is_finite():
		if position.distance_to(waypoint) < 4:
			waypoint = Vector2.INF
		else:
			target = waypoint
	if destination.is_finite():
		target = destination
	pursuing = hunt and not destination.is_finite()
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


func touching(defender_hitbox: Rect2) -> bool:
	return ground.hitbox().grow(CONTACT_MARGIN).intersects(defender_hitbox, true)


func imminent(defender: Rect2, world: Node2D) -> bool:
	if not pursuing or obstacle.has_area():
		return false
	var box := ground.hitbox()
	var gap := ((box.get_center() - defender.get_center()).abs() - (box.size + defender.size) / 2).max(Vector2.ZERO)
	if gap.length() > Map.WARNING_GAP:
		return false
	var path: PackedVector2Array = world.street_path(position, defender.get_center(), ground.size)
	return path.size() == 2 and path[1].is_equal_approx(defender.get_center())
