extends CharacterBody2D

const Map := preload("res://content/crosswalk/p01.gd")
const HALF := 8

var serial: int
var hp: int = Map.RUNNER.hp
var contact_ready := 0
var melee_ready := 0
var obstacle := Rect2i()
var facing := 1
var waypoint := Vector2.INF


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 3
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2.ONE * HALF * 2
	collider.shape = box
	add_child(collider)


func advance(world: Node2D, defender: Vector2, core_alive: bool, delta: float) -> void:
	obstacle = Rect2i()
	var hunt := not core_alive or position.distance_to(defender) <= Map.RUNNER.notice
	var target := defender if hunt else Vector2(Map.CENTER)
	# Follow the street to the crossing until a nearby Defender draws pursuit.
	if not hunt and waypoint.is_finite():
		if position.distance_to(waypoint) < 4:
			waypoint = Vector2.INF
		else:
			target = waypoint
	var direction := position.direction_to(world.street_step(position, target))
	if absf(direction.x) > 0.01:
		facing = 1 if direction.x > 0 else -1
	var motion := direction * float(Map.RUNNER.speed) * delta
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
	var depth := 20.0 - maxf(absf(away.x), absf(away.y))
	if depth > 0:
		var axis := Vector2.RIGHT if absf(away.x) > absf(away.y) else Vector2.DOWN
		move_and_collide(axis * signf(away.dot(axis)) * depth)
	queue_redraw()


func touching(defender: Vector2) -> bool:
	var distance := (position - defender).abs()
	return maxf(distance.x, distance.y) <= 20.2


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	draw_rect(Rect2(-8, -6, 16, 13), Color("10192b"))
	draw_rect(Rect2(-6, -4, 12, 9), Color("95e454"))
	draw_rect(Rect2(-8, 0, 5, 3), Color("589b46"))
	draw_rect(Rect2(1, -6, 5, 3), Color("c8fc64"))
	draw_rect(Rect2(3, -2, 3, 3), Color("10192b"))
	draw_rect(Rect2(-4, 5, 3, 3), Color("589b46"))
	draw_rect(Rect2(3, 5, 3, 3), Color("589b46"))
