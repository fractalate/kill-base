extends RefCounted

# Optional authored view metadata. This object never reads images or textures.
var frames := {}


func _init(declarations: Dictionary) -> void:
	frames = declarations.duplicate(true)


func register(key: String, size: Vector2i, offset := Vector2.ZERO) -> void:
	frames[key] = ["", size, offset]


func frame_rect(key: String, feet: Vector2, mirrored := false) -> Rect2:
	var args: Array = frames[key]
	var size := Vector2(args[1])
	var anchor := Vector2(size.x * 0.5, size.y) + Vector2(args[2])
	if mirrored:
		anchor.x = size.x - anchor.x
	return Rect2(feet - anchor, size)
