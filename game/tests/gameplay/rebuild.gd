extends SceneTree

const Rules := preload("res://gameplay/combat/rules.gd")

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Runner := preload("res://gameplay/enemies/runner.gd")
const Fixture := preload("res://tests/support/run_fixture.gd")
const Rebuild := preload("res://gameplay/buildings/rebuild.gd")
var WALL := Content.walls[2]
var TOWER := Content.turrets[0]
const PERIOD: int = Rules.REPAIR.interval


func _initialize() -> void:
	create_timer(90).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	_displace()
	_turret()
	_blocked()
	print("Reconstruction, displacement, cost and Core loss passed")
	quit()


func _finish(run: Node) -> void:
	run.repair_target = WALL
	run.repair_ticks = PERIOD - 1
	run.repair_origin = run.player.position
	run.team.bp = 1
	run.participants[0].repair_held = true
	run._maintain()


func _displace() -> void:
	var fixture := Fixture.new()
	var run := fixture.mount(root)
	var world := run.get_node("World")
	var actor := Runner.new()
	world.add_child(actor)
	run.runners.append(actor)
	for mode in ["normal", "flashing", "cooldown", "both"]:
		world.set_health(WALL, 0)
		world.set_health(WALL, 66)
		run.player.health.reset_for_setup(100)
		run.player.flash_until = 60 if mode == "flashing" else 0
		actor.contact_ready = {run.defender_entity_id.serial: 60} if mode == "cooldown" else {}
		actor.position = Vector2(492, 360)
		run.player.place(Vector2(496, 380) if mode == "both" else Vector2(462, 340))
		_finish(run)
		assert(world.standing(WALL) and actor.hp == 30)
		assert(not actor.ground.footprint().intersects(Rect2(WALL)))
		assert(not run.player.ground.footprint().intersects(Rect2(WALL)))
		assert(not actor.ground.footprint().intersects(run.player.ground.footprint()))
		assert(run.player.hp == (90 if mode in ["normal", "flashing"] else 100), str([mode, run.player.position, actor.position]))
	# At the viewport boundary the shorter outward push would leave the arena.
	run.player.place(Vector2(12, 360))
	var edge := Rect2(0, 336, 30, 48)
	assert(Rebuild.clear_site(world, edge, [run.player]))
	assert(Rect2(Content.bounds).encloses(run.player.ground.footprint()))
	assert(not Rect2(edge).intersects(run.player.ground.footprint()))
	fixture.dispose()


func _turret() -> void:
	var fixture := Fixture.new()
	var run := fixture.mount(root)
	var world := run.get_node("World")
	var body = world.structures[TOWER]
	body.set_meta("level", 3)
	body.set_meta("specialization", "rapid")
	world.set_health(TOWER, 0)
	world.set_health(TOWER, 60)
	var actor := Runner.new()
	actor.position = Rect2(TOWER).get_center()
	world.add_child(actor)
	run.runners.append(actor)
	run._resolve_hits()
	assert(world.hp[TOWER] == 48 and not world.standing(TOWER))
	actor.position = Vector2(370, 296)
	run.player.place(Vector2(514, 296))
	run.team.bp = 10
	run.repair_target = TOWER
	run.repair_origin = run.player.position
	run.participants[0].repair_held = true
	for i in 8 * PERIOD:
		run._maintain()
	assert(world.standing(TOWER) and world.structures[TOWER] == body)
	assert(body.get_meta("level") == 3 and body.get_meta("specialization") == "rapid")
	world.set_health(TOWER, 0)
	world.set_health(TOWER, 90)
	run.repair_target = TOWER
	run.repair_ticks = PERIOD - 1
	run.damage_structure(Content.core_site, Content.durability(Content.core_site), "test")
	run._maintain()
	assert(not world.standing(TOWER) and world.hp[TOWER] == 90 and run.team.bp == 2)
	fixture.dispose()


func _blocked() -> void:
	var fixture := Fixture.new()
	var run := fixture.mount(root)
	var world := run.get_node("World")
	world.set_health(WALL, 0)
	world.set_health(WALL, 66)
	run.player.place(Vector2(496, 360))
	# Leave room for Nao at the center but no legal exit on any face.
	world.add_foundation("left", Rect2i(470, 320, 10, 80))
	world.add_foundation("right", Rect2i(512, 320, 10, 80))
	world.add_foundation("above", Rect2i(480, 320, 32, 10))
	world.add_foundation("below", Rect2i(480, 390, 32, 10))
	_finish(run)
	assert(run.site_blocked and run.team.bp == 1)
	assert(world.hp[WALL] == 66 and not world.standing(WALL))
	assert(run.player.position == Vector2(496, 360))
	fixture.dispose()
