extends CharacterBody2D

const Ground := preload("res://scripts/ground.gd")
const Map := preload("res://content/crosswalk/p01.gd")
const INK := Color("10192b")
const GOLD := Color("ffbd51")

var ground: Ground
var aim := Vector2.RIGHT
var facing := 1


func _ready() -> void:
	ground = Ground.new(self, "defender_1", "defenders/nao", Map.NAO.size)
	place(Rect2(Map.NAO).get_center())


func place(center: Vector2) -> void:
	position = ground.bounded_center(center, Map.BOUNDS)


func walk(motion_velocity: Vector2) -> void:
	velocity = motion_velocity
	move_and_slide()
	place(position)


func displace(offset: Vector2) -> void:
	var destination := ground.bounded_center(position + offset, Map.BOUNDS)
	move_and_collide(destination - position)
	place(position)


func point_toward(direction: Vector2) -> void:
	aim = direction
	if absf(aim.x) > 0.01:
		facing = 1 if aim.x > 0 else -1
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	draw_circle(Vector2(0, 2), 13, INK)
	draw_rect(Rect2(-10, -2, 20, 11), Color("ff5367"))
	draw_rect(Rect2(-7, -12, 14, 13), INK)
	draw_rect(Rect2(-2, -7, 9, 6), Color("ffd2a3"))
	draw_rect(Rect2(4, -6, 2, 2), INK)
	draw_rect(Rect2(-6, 1, 4, 7), GOLD)
	draw_set_transform(Vector2.ZERO)
	var label_y := -20 if (aim.y > 0.45 and position.y > 36) or position.y > Map.BOUNDS.end.y - 36 else 29
	draw_rect(Rect2(-20, label_y - 15, 40, 19), INK)
	draw_string(ThemeDB.fallback_font, Vector2(-16, label_y), "NAO", HORIZONTAL_ALIGNMENT_CENTER, 32, 14)
	draw_set_transform(Vector2.ZERO, aim.angle())
	draw_colored_polygon(PackedVector2Array([Vector2(16,-8), Vector2(32,0), Vector2(16,8)]), INK)
	draw_colored_polygon(PackedVector2Array([Vector2(18,-5), Vector2(28,0), Vector2(18,5)]), GOLD)
