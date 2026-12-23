extends RefCounted

# Drawing data only. Placement and collision belong to the map and actors.
class Frame:
	var path: String
	var size: Vector2i
	var offset: Vector2

	func _init(source: String, dimensions: Vector2i, shift := Vector2.ZERO) -> void:
		path = source
		size = dimensions
		offset = shift

	func anchor() -> Vector2:
		return Vector2(size.x * 0.5, size.y) + offset


static func declarations() -> Dictionary:
	var result := {}
	var frames := preload("res://core/content_registry/content.gd").catalog().frames()
	for key in frames:
		var args: Array = frames[key]
		result[key] = Frame.new(args[0], args[1], args[2])
	return result


var frames: Dictionary[String, Frame] = {}
var textures: Dictionary[String, Texture2D] = {}
var images: Dictionary[String, Image] = {}
var status: Dictionary[String, String] = {}


func _init(entries := declarations()) -> void:
	for key: String in entries:
		register(key, entries[key])


func register(key: String, frame: Frame) -> void:
	var image: Image
	# Read the current source in the editable project, even if an older import exists.
	if frame.path.begins_with("user://") or OS.has_feature("editor"):
		if not FileAccess.file_exists(frame.path):
			_fallback(key, frame, "Missing")
			return
		var data := FileAccess.get_file_as_bytes(frame.path)
		if data.size() >= 33 and data.decode_u32(0) == 0x474e5089:
			image = Image.new()
			if image.load_png_from_buffer(data) != OK:
				image = null
		elif frame.path.get_extension().to_lower() == "svg":
			image = Image.new()
			if image.load_svg_from_string(data.get_string_from_utf8()) != OK:
				image = null
	elif ResourceLoader.exists(frame.path):
		var texture := load(frame.path) as Texture2D
		if texture:
			image = texture.get_image()
	else:
		_fallback(key, frame, "Missing")
		return
	register_image(key, frame, image)


func register_image(key: String, frame: Frame, image: Image) -> void:
	if image == null or image.is_empty():
		_fallback(key, frame, "Malformed")
	elif image.get_size() != frame.size:
		_fallback(key, frame, "Wrong size", " got %s" % image.get_size())
	elif not image.get_used_rect().has_area():
		_fallback(key, frame, "Blank")
	else:
		frames[key] = frame
		status[key] = "Painted"
		images[key] = image
		textures[key] = ImageTexture.create_from_image(image)


func _fallback(key: String, frame: Frame, reason: String, detail := "") -> void:
	push_warning("%s: %s at %s%s. Using %s fallback." % [key, reason, frame.path, detail, frame.size])
	frames[key] = frame
	status[key] = reason
	var block := Image.create(frame.size.x, frame.size.y, false, Image.FORMAT_RGBA8)
	block.fill(Color.from_hsv((key.hash() % 360) / 360.0, 0.6, 0.94))
	images[key] = block
	textures[key] = ImageTexture.create_from_image(block)


func frame_rect(key: String, feet: Vector2, mirrored := false) -> Rect2:
	var frame := frames[key]
	var origin := frame.anchor()
	if mirrored:
		origin.x = frame.size.x - origin.x
	return Rect2(feet - origin, frame.size)


func draw_frame(canvas: CanvasItem, key: String, feet: Vector2, mirrored := false, modulate := Color.WHITE) -> void:
	var rect := frame_rect(key, feet, mirrored)
	var target := rect
	if mirrored:
		target.size.x *= -1
	canvas.draw_texture_rect(textures[key], target, false, modulate)
	if status[key] != "Painted":
		var label := key.get_file()
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var at := Vector2(rect.get_center().x - width * 0.5, rect.position.y - 4).round()
		canvas.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color.BLACK)
		canvas.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)


func first_visible(actor: CharacterBody2D, bounds: Rect2i) -> bool:
	if actor.revealed or actor.entry_id.is_empty():
		return false
	var key: String = actor.ground.sprite_key
	var rect := Rect2i(frame_rect(key, actor.ground.anchor().round(), actor.facing < 0))
	var slice := rect.intersection(bounds)
	if not slice.has_area():
		return false
	var image: Image = images[key]
	for y in range(slice.position.y, slice.end.y):
		for x in range(slice.position.x, slice.end.x):
			var u := rect.end.x - 1 - x if actor.facing < 0 else x - rect.position.x
			if image.get_pixel(u, y - rect.position.y).a > 0:
				actor.revealed = true
				return true
	return false
