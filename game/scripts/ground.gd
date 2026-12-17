extends RefCounted

# Simulation positions are footprint centers. All measurements are in world pixels.
var id: String
var sprite_key: String
var size: Vector2
var _body: PhysicsBody2D
var _local_hitbox: Rect2


func _init(body: PhysicsBody2D, entity_id: String, sprite: String, dimensions: Vector2,
		hitbox := Rect2()) -> void:
	assert(dimensions.x > 0 and dimensions.y > 0)
	_body = body
	id = entity_id
	sprite_key = sprite
	size = dimensions
	_local_hitbox = hitbox if hitbox.has_area() else Rect2(-size / 2, size)
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)


func footprint() -> Rect2:
	return Rect2(_body.position - size / 2, size)


func hitbox() -> Rect2:
	return Rect2(_body.position + _local_hitbox.position, _local_hitbox.size)


func anchor() -> Vector2:
	return _body.position + Vector2(0, size.y / 2)


func bounded_center(center: Vector2, bounds: Rect2) -> Vector2:
	return center.clamp(bounds.position + size / 2, bounds.end - size / 2)
