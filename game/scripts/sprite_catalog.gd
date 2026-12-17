extends RefCounted

# Keys are extensionless paths relative to res://art. Sizes are frame sizes, not hitboxes.
const SIZES := {
	"defenders/nao": Vector2i(24, 24),
	"weapons/naginata": Vector2i(32, 8),
	"weapons/shuriken": Vector2i(8, 8),
	"buildings/core": Vector2i(64, 40),
	"buildings/barricade": Vector2i(48, 12),
	"buildings/turret": Vector2i(24, 24),
	"buildings/rubble": Vector2i(48, 12),
	"enemies/runner": Vector2i(16, 16),
	"enemies/shooter": Vector2i(20, 20),
	"enemies/elite": Vector2i(32, 32),
	"enemies/android": Vector2i(20, 20),
	"enemies/boss": Vector2i(64, 64),
	"pickups/xp": Vector2i(8, 8),
	"pickups/bp": Vector2i(8, 8),
}

var textures: Dictionary[String, Texture2D] = {}
var status: Dictionary[String, String] = {}


func _init() -> void:
	for key: String in SIZES:
		var path := "res://art/%s.png" % key
		var texture: Texture2D
		# A deleted source can still have a cached import in the editor.
		var source_present := not OS.has_feature("editor") or FileAccess.file_exists(path)
		if source_present and ResourceLoader.exists(path):
			texture = load(path) as Texture2D
		_register(key, texture)


func _register(key: String, texture: Texture2D) -> void:
	textures.erase(key)
	if texture == null:
		status[key] = "Missing"
		push_warning("Missing or unreadable art/%s.png. Using fallback." % key)
		return
	if Vector2i(texture.get_size()) != SIZES[key]:
		status[key] = "Wrong size"
		push_warning("art/%s.png is %s, expected %s. Using fallback." % [
			key, texture.get_size(), SIZES[key]])
		return
	var image := texture.get_image()
	if image == null or image.is_empty():
		status[key] = "Invalid"
		push_warning("Invalid art/%s.png. Using fallback." % key)
	elif image.get_used_rect().has_area():
		status[key] = "Painted"
		textures[key] = texture
	else:
		status[key] = "Blank"


func draw_frame(canvas: CanvasItem, key: String, center: Vector2) -> void:
	var half := Vector2(SIZES[key]) / 2
	if textures.has(key):
		canvas.draw_texture(textures[key], center - half)
		return
	var tint := Color.from_hsv(fmod(SIZES.keys().find(key) * 0.618, 1.0), 0.55, 0.98)
	match key:
		"pickups/xp", "weapons/shuriken":
			canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2.UP * half, center + Vector2.RIGHT * half,
				center + Vector2.DOWN * half, center + Vector2.LEFT * half]), tint)
		"buildings/turret", "enemies/elite", "enemies/boss":
			canvas.draw_circle(center, half.x, tint)
			canvas.draw_circle(center, half.x * 0.55, tint.darkened(0.5))
		"buildings/rubble":
			for x in [-20, -8, 4, 16]:
				canvas.draw_rect(Rect2(center + Vector2(x, -5), Vector2(7, 10)), tint)
		_:
			canvas.draw_rect(Rect2(center - half, half * 2), tint)
			canvas.draw_rect(Rect2(center - half, Vector2(half.x * 2, 2)), tint.lightened(0.5))
