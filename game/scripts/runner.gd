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
	var direction := position.direction_to(world.street_step(position, target, ground.size))
	if absf(direction.x) > 0.01:
		facing = 1 if direction.x > 0 else -1
	var motion := direction * float(definition.speed) * delta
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
	queue_redraw()


func touching(defender_hitbox: Rect2) -> bool:
	return ground.hitbox().grow(CONTACT_MARGIN).intersects(defender_hitbox, true)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	draw_rect(Rect2(-8, -6, 16, 13), Color("10192b"))
	draw_rect(Rect2(-6, -4, 12, 9), Color("95e454"))
	draw_rect(Rect2(-8, 0, 5, 3), Color("589b46"))
	draw_rect(Rect2(1, -6, 5, 3), Color("c8fc64"))
	draw_rect(Rect2(3, -2, 3, 3), Color("10192b"))
	draw_rect(Rect2(-4, 5, 3, 3), Color("589b46"))
	draw_rect(Rect2(3, 5, 3, 3), Color("589b46"))
