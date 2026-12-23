extends SceneTree

const Catalog := preload("res://presentation/rendering/sprite_catalog.gd")
const NAO := "defenders/nao"
const VERTICAL := "buildings/barricade_vertical"
const FEET := Vector2(160, 192)


func _initialize() -> void:
	create_timer(5.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var catalog := Catalog.new()
	assert(catalog.frames.size() == 18 and catalog.frames.has("buildings/core_wreck"))
	for key in catalog.frames:
		assert(catalog.status[key] == "Painted", key)
		assert(catalog.frames[key].size == catalog.images[key].get_size())
	assert(catalog.frame_rect(NAO, FEET) == Rect2(148, 152, 24, 40))
	assert(catalog.frame_rect(NAO, FEET, true) == catalog.frame_rect(NAO, FEET))
	assert(catalog.frame_rect("defenders/rin", FEET) == catalog.frame_rect(NAO, FEET))

	# Pad Nao by 7 on the left, 1 on the right, 2 above, 4 below.
	var padded := Image.create(32, 46, false, Image.FORMAT_RGBA8)
	var original := catalog.images[NAO]
	padded.blit_rect(original, Rect2i(0, 0, 24, 40), Vector2i(7, 2))
	var folder := DirAccess.create_temp("kb_sprite_test")
	assert(folder != null)
	var path := folder.get_current_dir().path_join("override.png")
	assert(padded.save_png(path) == OK)
	var frame := Catalog.Frame.new(path, padded.get_size(), Vector2(3, -4))
	var variant := Catalog.new({"test/nao": frame})
	assert(variant.status["test/nao"] == "Painted")
	for mirrored in [false, true]:
		var bounds := variant.frame_rect("test/nao", FEET, mirrored)
		var offset := Vector2(1 if mirrored else 7, 2)
		assert(bounds.position + offset == catalog.frame_rect(NAO, FEET, mirrored).position)
		assert(bounds.end.y == FEET.y + 4)

	# Only this fixture catalog is changed. Expect four named fallback warnings.
	var blank := Image.create(32, 46, false, Image.FORMAT_RGBA8)
	assert(blank.save_png(path) == OK)
	variant.register("test/nao", frame)
	_expect_fallback(variant, "Blank")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("Invalid image data")
	file.close()
	variant.register("test/nao", frame)
	_expect_fallback(variant, "Malformed")
	assert(DirAccess.remove_absolute(path) == OK)
	variant.register("test/nao", frame)
	_expect_fallback(variant, "Missing")

	var wrong := Catalog.Frame.new(catalog.frames["buildings/barricade"].path, Vector2i(12, 60))
	variant.register(VERTICAL, wrong)
	assert(variant.status[VERTICAL] == "Wrong size")
	assert(variant.frame_rect(VERTICAL, FEET) == Rect2(154, 132, 12, 60))
	assert(variant.textures[VERTICAL].get_size() == Vector2(12, 60))
	print("17 sprites, asymmetric padding, mirror registration and four fallbacks passed")
	quit()


func _expect_fallback(catalog: Catalog, expected: String) -> void:
	assert(catalog.status["test/nao"] == expected)
	assert(catalog.frame_rect("test/nao", FEET) == Rect2(141, 150, 32, 46))
	assert(catalog.textures["test/nao"].get_size() == Vector2(32, 46))
