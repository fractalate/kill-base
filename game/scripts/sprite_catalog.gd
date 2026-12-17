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


static func crosswalk() -> Dictionary:
	return {
		"defenders/nao": Frame.new("res://art/defenders/nao.png", Vector2i(24, 40)),
		"weapons/naginata": Frame.new("res://art/weapons/naginata.png", Vector2i(32, 8)),
		"weapons/shuriken": Frame.new("res://art/weapons/shuriken.png", Vector2i(8, 8)),
		"buildings/core": Frame.new("res://art/buildings/core.png", Vector2i(64, 64)),
		"buildings/street_building": Frame.new("res://art/buildings/street_building.png", Vector2i(168, 208)),
		"buildings/barricade": Frame.new("res://art/buildings/barricade.png", Vector2i(48, 24)),
		"buildings/barricade_vertical": Frame.new("res://art/buildings/barricade_vertical.png", Vector2i(12, 60)),
		"buildings/turret": Frame.new("res://art/buildings/turret.png", Vector2i(24, 40)),
		"buildings/rubble": Frame.new("res://art/buildings/rubble.png", Vector2i(48, 12)),
		"enemies/runner": Frame.new("res://art/enemies/runner.png", Vector2i(16, 20)),
		"enemies/shooter": Frame.new("res://art/enemies/shooter.png", Vector2i(20, 32)),
		"enemies/elite": Frame.new("res://art/enemies/elite.png", Vector2i(32, 48)),
		"enemies/android": Frame.new("res://art/enemies/android.png", Vector2i(20, 36)),
		"enemies/boss": Frame.new("res://art/enemies/boss.png", Vector2i(64, 96)),
		"pickups/xp": Frame.new("res://art/pickups/xp.png", Vector2i(8, 8)),
		"pickups/bp": Frame.new("res://art/pickups/bp.png", Vector2i(8, 8)),
	}


var frames: Dictionary[String, Frame] = {}
var textures: Dictionary[String, Texture2D] = {}
var images: Dictionary[String, Image] = {}
var status: Dictionary[String, String] = {}


func _init(declarations := crosswalk()) -> void:
	for key: String in declarations:
		register(key, declarations[key])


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
