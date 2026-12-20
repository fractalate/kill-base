extends SceneTree

const Catalog := preload("res://presentation/rendering/sprite_catalog.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Run := preload("res://core/session/run.tscn")
const Runner := preload("res://gameplay/enemies/runner.gd")
const Standing := preload("res://presentation/rendering/standing.gd")


func _initialize() -> void:
	create_timer(8.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	var nao := world.get_node("Defender")
	var catalog: Catalog = world.catalog
	var original := catalog.images["defenders/nao"]
	if DisplayServer.get_name() != "headless":
		nao.place(Vector2(200, 360))
		for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.RIGHT]:
			nao.point_toward(direction)
			await RenderingServer.frame_post_draw
			_check_pixels(root.get_texture().get_image(), original, Vector2i(188, 332), direction.x < 0)
	nao.place(Vector2(550, 12))
	nao.point_toward(Vector2.LEFT)
	var padded := Image.create(32, 46, false, Image.FORMAT_RGBA8)
	padded.blit_rect(original, Rect2i(0, 0, 24, 40), Vector2i(7, 2))
	var folder := DirAccess.create_temp("kb_render")
	var path := folder.get_current_dir().path_join("nao.png")
	assert(padded.save_png(path) == OK)
	catalog.register("padded", Catalog.Frame.new(path, padded.get_size(), Vector2(3, -4)))
	nao.ground.sprite_key = "padded"
	assert(nao.ground.anchor() == Vector2(550, 24))
	assert(catalog.frame_rect("padded", nao.ground.anchor(), true).position == Vector2(537, -18))

	world.add_foundation("edge", Rect2i(-100, 110, 168, 144))
	assert(world.placements.edge.anchor().x < 0)
	for wall in Content.walls:
		var key := "buildings/barricade" if wall.size.x == 48 else "buildings/barricade_vertical"
		var feet := Vector2(wall.get_center().x, wall.end.y)
		assert(catalog.frame_rect(key, feet) == Rect2(wall).grow_side(SIDE_TOP, 12))

	for ids in [[1, 2], [2, 1]]:
		var actors := []
		for id in ids:
			var actor := Runner.new()
			actor.serial = id
			actor.position = Vector2(900, 360)
			actor.modulate = Color.RED if id == 1 else Color.GREEN
			world.add_child(actor)
			actors.append(actor)
		actors.sort_custom(func(a, b): return Standing._behind(a.ground, b.ground))
		assert(actors[0].serial == 1)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var screen := root.get_texture().get_image()
			_check_pixels(screen, original, Vector2i(538, -16), true)
			_check_pixels(screen, catalog.images["buildings/street_building"], Vector2i(-100, 46))
			_check_pixels(screen, catalog.images["enemies/runner"], Vector2i(892, 348), false, Color.GREEN)
			_check_pixels(screen, catalog.images["buildings/barricade_vertical"], Vector2i(490, 324))
		actors[0].position.y += 0.1
		assert(Standing._behind(actors[1].ground, actors[0].ground))
		for actor in actors:
			actor.free()

	if DisplayServer.get_name() != "headless":
		var runner := Runner.new()
		world.add_child(runner)
		runner.position = Vector2(196, 488)
		await RenderingServer.frame_post_draw
		_check_pixels(root.get_texture().get_image(), catalog.images["buildings/street_building"], Vector2i(112, 440))
		runner.position = Vector2(196, 656)
		await RenderingServer.frame_post_draw
		_check_pixels(root.get_texture().get_image(), catalog.images["enemies/runner"], Vector2i(188, 644))

	world.set_health(Content.walls[0], 0)
	assert(world.structures[Content.walls[0]].collision_layer == 0)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check_pixels(root.get_texture().get_image(), catalog.images["buildings/rubble"], Vector2i(616, 258))
		print("P01 viewport pixels passed")
		run.free()
		await _check_masks()
	print("P01 depth ties, padded anchor, clipping geometry, wall orientations and breach passed")
	quit()


func _check_pixels(screen: Image, frame: Image, origin: Vector2i, mirrored := false, tint := Color.WHITE) -> void:
	var checked := 0
	for y in frame.get_height():
		for x in frame.get_width():
			var pixel := origin + Vector2i(x, y)
			var expected := frame.get_pixel(frame.get_width() - 1 - x if mirrored else x, y) * tint
			if expected.a == 1 and Content.bounds.has_point(pixel):
				var actual := screen.get_pixelv(pixel)
				assert(actual.is_equal_approx(expected), "%s expected %s got %s" % [pixel, expected, actual])
				checked += 1
	assert(checked > 0)


func _check_masks() -> void:
	var run := Run.instantiate()
	run.scenario_script = preload("res://playtests/p03/scenario.gd")
	root.add_child(run)
	var world := run.get_node("World")
	var catalog: Catalog = world.catalog
	var nao = run.player
	run.extension.hide()
	world.placements.street_112_504.sprite_key = "test/window"
	var art := catalog.images["defenders/nao"]
	var window := catalog.images["test/window"]
	for phase in 3:
		if phase == 2:
			world.add_foundation("second", Rect2i(120, 504, 168, 144))
		nao.place(Vector2(196, 488 if phase else 454))
		nao.point_toward(Vector2.LEFT if phase else Vector2.RIGHT)
		nao.ground.sprite_key = "test/padded" if phase else "defenders/nao"
		await RenderingServer.frame_post_draw
		var screen := root.get_texture().get_image()
		var origin := Vector2i(nao.ground.anchor()) - Vector2i(12, 40)
		var tinted := 0
		for x in 24:
			for y in 40:
				var point := origin + Vector2i(x, y)
				var pixel := art.get_pixel(23 - x if phase else x, y)
				var local := point - Vector2i(112, 440)
				var covered := phase == 2 or (local.y >= 0 and window.get_pixelv(local).a > 0)
				var actual := screen.get_pixelv(point)
				if covered and pixel.a > 0:
					assert(actual.is_equal_approx(Standing.PLAYER_COLOR), str(point))
					tinted += 1
				elif pixel.a == 1:
					assert(actual.is_equal_approx(pixel), str(point))
				else:
					assert(not actual.is_equal_approx(Standing.PLAYER_COLOR))
		assert(tinted > 0)
	nao.place(Vector2(196, 660))
	await RenderingServer.frame_post_draw
	_check_pixels(root.get_texture().get_image(), art, Vector2i(184, 632), true)
	run.extension._encounter()
	var threat = run.runners[0]
	threat.pursuing = true
	threat.position = Vector2(165, 488)
	await RenderingServer.frame_post_draw
	var marker := Vector2i(169, 463)
	assert(root.get_texture().get_image().get_pixelv(marker).is_equal_approx(Standing.DANGER))
	threat.position.x -= 2
	await RenderingServer.frame_post_draw
	assert(not root.get_texture().get_image().get_pixelv(marker).is_equal_approx(Standing.DANGER))
	run.free()
	print("Partial, mirrored, padded, transparent and overlapping roof masks passed")
