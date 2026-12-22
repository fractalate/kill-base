extends SceneTree

const ContentCatalog := preload("res://core/content_registry/catalog.gd")

const Catalog := preload("res://presentation/rendering/sprite_catalog.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Run := preload("res://core/session/run.tscn")
const Runner := preload("res://gameplay/enemies/runner.gd")


func _initialize() -> void:
	create_timer(5.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	await physics_frame
	var world := run.get_node("World")
	var nao := run.get_node("World/Defender")
	assert(nao.ground.footprint() == Rect2(Content.spawn_rect))
	for item in Content.placements:
		var ground = world.placements[item.id]
		assert(ground.id == item.id and ground.sprite_key == item.sprite)
		assert(ground.footprint() == Rect2(item.rect))
		assert(ground.anchor() == Vector2(item.rect.get_center().x, item.rect.end.y))
	assert(world.foundations.size() == 8)
	assert(world.placements.size() == Content.placements.size() + 8)

	# Only the visual's registration changes. Keep the same physics body and inputs.
	var folder := DirAccess.create_temp("kb_geometry")
	var path := folder.get_current_dir().path_join("nao.png")
	var stops := []
	for height in [40, 64]:
		nao.ground.sprite_key = "fixture/nao_%d" % height
		var image := Image.create(24, height, false, Image.FORMAT_RGBA8)
		image.fill(Color.RED)
		assert(image.save_png(path) == OK)
		world.catalog.register(nao.ground.sprite_key, Catalog.Frame.new(path, image.get_size()))
		var frame_stops := []
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				if x == 0 and y == 0:
					continue
				var direction := Vector2(x, y)
				var expected := Vector2(640 + x * 628, 372 + y * 348)
				nao.place(Vector2(Content.bounds.get_center()) + direction * 2000)
				assert(nao.ground.anchor() == expected)
				assert(Rect2(Content.bounds).encloses(nao.ground.footprint()))
				if y == -1:
					var frame: Rect2 = world.catalog.frame_rect(nao.ground.sprite_key, expected)
					assert(frame.position.y == 24 - height)
				nao.place(nao.position - direction * 22)
				await physics_frame
				nao.displace(direction * 1000)
				assert(Rect2(Content.bounds).encloses(nao.ground.footprint()))
				assert(nao.ground.anchor().distance_to(expected) < 0.5)
				frame_stops.append(nao.ground.anchor())
				nao.walk(direction.normalized() * Content.defender.stats.move_speed)
				assert(Rect2(Content.bounds).encloses(nao.ground.footprint()))
		if height == 40:
			stops = frame_stops
		else:
			assert(stops == frame_stops)

	# The foundation extends into the left margin. Its upper floors have no collider.
	var partial := Rect2i(-20, 140, 53, 66)
	world.add_foundation("edge_shop", partial)
	assert(world.placements.edge_shop.hitbox() == Rect2(partial))
	nao.place(Vector2(80, 170))
	await physics_frame
	nao.displace(Vector2(-100, 0))
	assert(absf(nao.position.x - 45) < 0.25)
	nao.place(Vector2(80, 120))
	nao.displace(Vector2(-100, 0))
	assert(absf(nao.position.x - 12) < 0.25)

	_test_variant(world)
	print("Ground anchors, frame swaps, edges, forced movement, partial foundation and variant passed")
	quit()


func _test_variant(world: Node) -> void:
	var variant := Content.default_enemy.duplicate()
	variant.merge({
		"id": "small_boss", "sprite": "enemies/boss", "size": Vector2(19, 11),
		"hitbox": Rect2(-8, -4, 16, 8), "rank": "boss",
	}, true)
	assert(_variant_errors(variant).is_empty())
	var enemy := Runner.new(variant)
	enemy.serial = 17
	enemy.position = Vector2(150, 360)
	world.add_child(enemy)
	assert(enemy.ground.id == "enemy_17")
	assert(enemy.ground.sprite_key == "enemies/boss")
	assert(enemy.ground.anchor() == Vector2(150, 365.5))
	assert(enemy.ground.footprint() == Rect2(140.5, 354.5, 19, 11))
	assert(enemy.ground.hitbox() == Rect2(142, 356, 16, 8))
	assert(not enemy.touching(Rect2(159, 360, 12, 12)))
	assert(enemy.touching(Rect2(158, 360, 12, 12)))
	assert(not enemy.touching(Rect2(150, 365, 12, 12)))
	assert(enemy.touching(Rect2(150, 364, 12, 12)))
	variant.size = Vector2.ZERO
	assert(str(_variant_errors(variant)).contains("data.size"))


func _variant_errors(variant: Dictionary) -> PackedStringArray:
	var definition := preload("res://core/content_registry/definition.gd").new()
	definition.id = "enemy.variant_fixture"
	definition.kind = "enemy"
	definition.data = variant
	return ContentCatalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/variant.tres": definition}).errors()
