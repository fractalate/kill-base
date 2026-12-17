extends SceneTree

const Catalog := preload("res://scripts/sprite_catalog.gd")
const NAO := "defenders/nao"


func _initialize() -> void:
	create_timer(5.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var catalog := Catalog.new()
	assert(catalog.status.size() == 14)
	for key in catalog.status:
		assert(catalog.status[key] in ["Blank", "Painted"], key)
	var original := catalog.textures.duplicate()

	# In-memory cases exercise both warnings without touching artists' files.
	catalog._register(NAO, null)
	assert(catalog.status[NAO] == "Missing" and not catalog.textures.has(NAO))
	var image := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	catalog._register(NAO, ImageTexture.create_from_image(image))
	assert(catalog.status[NAO] == "Wrong size" and not catalog.textures.has(NAO))
	image = Image.create(24, 24, false, Image.FORMAT_RGBA8)
	catalog._register(NAO, ImageTexture.create_from_image(image))
	assert(catalog.status[NAO] == "Blank" and not catalog.textures.has(NAO))
	image.set_pixel(12, 12, Color.RED)
	var painted := ImageTexture.create_from_image(image)
	catalog._register(NAO, painted)
	original[NAO] = painted
	assert(catalog.status[NAO] == "Painted" and catalog.textures == original)
	print("Sprite inventory and missing, invalid-size, blank and painted cases passed")
	quit()
