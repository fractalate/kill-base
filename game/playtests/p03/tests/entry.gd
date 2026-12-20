extends SceneTree

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Run := preload("res://core/session/run.tscn")
const Street := preload("res://playtests/p03/scenario.gd")


func _initialize() -> void:
	create_timer(90).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var run := Run.instantiate()
	run.scenario_script = preload("res://playtests/p03/scenario.gd")
	root.add_child(run)
	var world := run.get_node("World")
	var street: Street = run.extension
	var image: Image = world.catalog.images[Content.default_enemy.sprite]
	var graphics := DisplayServer.get_name() != "headless"
	run.start(false)
	run.set_menu_open(false)
	await physics_frame
	# Compare against the unpadded art, including mirrored anchors and transparent margins.
	for lane_index in 4:
		var lane: String = Street.LANES[lane_index]
		var approach: Dictionary = Content.entries[lane]
		var first := -1
		for padded in [false, true]:
			street.padded_entry = padded
			street._entry(lane_index)
			var runner = run.runners[0]
			assert(not runner.revealed and runner.entry_boundary == world.boundaries[lane])
			for distance in Content.ENTRY_DISTANCE + 1:
				if distance:
					street.pending.append(Street.Action.STEP)
				await physics_frame
				await process_frame
				var point: Vector2 = approach.start + approach.direction * distance
				assert(runner.position == point, str([lane, distance, runner.position]))
				assert((runner.entry_boundary == null) == Rect2(Content.bounds).encloses(runner.ground.footprint()))
				var origin := Vector2i(point) - Vector2i(8, 12)
				var pixels := 0
				var screen: Image
				if graphics:
					await RenderingServer.frame_post_draw
					screen = root.get_texture().get_image()
				for y in 20:
					for x in 16:
						var pixel := origin + Vector2i(x, y)
						var color := image.get_pixel(15 - x if lane == "east" else x, y)
						if color.a == 0 or not Content.bounds.has_point(pixel):
							continue
						pixels += 1
						# Ignore the white debug outline drawn directly over the art.
						var local := pixel - Vector2i(point)
						var outline := local.x in [-9, -8, 7, 8] or local.y in [-9, -8, 7, 8]
						if graphics and outline and screen.get_pixelv(pixel).is_equal_approx(Color.WHITE):
							continue
						if graphics and color.a == 1:
							assert(screen.get_pixelv(pixel).is_equal_approx(color), str([lane, pixel, distance]))
				assert(runner.revealed == (pixels > 0))
				if pixels > 0 and first < 0:
					first = distance
					assert(first > 0 and (lane != "south" or runner.ground.anchor().y > 720))
				if distance == first:
					assert(run.events.back()[1] == "first_visible")
					assert(run.events.back()[0] > run.events[-2][0])
			assert(first > 0 and runner.get_collision_exceptions().is_empty())
			runner.move_and_collide(-approach.direction * 64)
			assert(Rect2(Content.bounds).encloses(runner.ground.footprint()))
		print(lane, " first visible at ", first, " px")
	street._entry(4)
	assert(run.runners.is_empty() and run.events.back()[2] == "west / runner blocked entry")
	assert(world.entry_error("south", Content.default_enemy, Vector2(640, 728), [Street.PADDED_RUNNER]).contains("visible start"))
	# A foundation can project into the lane after dispatch, before any pixel arrives.
	street._entry(0)
	var stopped = run.runners[0]
	world.add_foundation("projecting", Rect2i(-4, 340, 168, 144))
	await physics_frame
	for i in 10:
		stopped.advance_entry(1.0)
	assert(stopped.ground.footprint().end.x <= -4 and not stopped.first_visible(world.catalog))
	assert(world.entry_error("west", Content.default_enemy, Content.entries.west.start, [Content.default_enemy.sprite]).contains("blocked entry"))
	print("P03 entry slices, padded anchors, boundary restoration and projecting foundations passed")
	quit()
