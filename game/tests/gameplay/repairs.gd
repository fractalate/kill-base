extends SceneTree

const Rules := preload("res://gameplay/combat/rules.gd")

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Fixture := preload("res://tests/support/run_fixture.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")
var WALL := Content.walls[1]
const PERIOD: int = Rules.REPAIR.interval


func _initialize() -> void:
	create_timer(30).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _wait(count: int) -> void:
	for i in count:
		await physics_frame


func _test() -> void:
	var fixture := Fixture.new()
	var run := fixture.mount(root, true)
	var world := run.get_node("World")
	world.set_health(WALL, 36)
	run.start(false)
	run.set_menu_open(false)
	run.schedule.valid = false
	run.player.place(Vector2(640, 428))
	await _wait(2)
	run.controls.repair_held = true
	await _wait(PERIOD + 1)
	assert(run.repair_ticks == 0 and world.hp[WALL] == 36)
	assert(run.get_node("HUD/PromptBackground/Prompt").text.contains("Need"))
	run.drops.tokens.append({"kind":"bp", "amount":4, "point":run.player.position, "serial":0})
	await _wait(PERIOD - 1)
	assert(run.repair_ticks == PERIOD - 1 and run.team.bp == 4)
	# The real solo menu freezes the repair increment and every gameplay deadline.
	var frozen_tick: int = run.ticks
	var frozen_swing: int = run.player.swing_ready
	run.set_menu_open(true)
	await _wait(10)
	assert(run.ticks == frozen_tick and run.repair_ticks == PERIOD - 1)
	assert(world.hp[WALL] == 36 and run.team.bp == 4 and run.player.swing_ready == frozen_swing)
	run.set_menu_open(false)
	run.controls.repair_held = true
	var actor := Runner.new()
	actor.position = run.player.position - Vector2(20, 0)
	world.add_child(actor)
	run.runners.append(actor)
	# Both turrets kill the contacting runner. Credit its 2 BP before charging 1 BP.
	await physics_frame
	assert(run.player.hp == 90 and world.hp[WALL] == 42 and run.team.bp == 5)
	assert(run.get_node("HUD/Rewards/BP").text == "Team BP  5")
	await _wait(PERIOD - 1)
	run.player.displace(Vector2(4, 0))
	await physics_frame
	assert(run.team.bp == 5 and run.repair_ticks == 0)
	world.set_health(WALL, 70)
	await _wait(PERIOD * 2)
	assert(world.hp[WALL] == 72 and run.team.bp == 4 and run.player.swing_ready > run.ticks)
	world.set_health(WALL, 0)
	await _wait(PERIOD)
	assert(world.hp[WALL] == 6 and not world.standing(WALL) and run.team.bp == 3)
	world.set_health(WALL, 20)
	await _wait(PERIOD - 1)
	run.damage_structure(Content.core_site, 240, 5)
	await physics_frame
	assert(run.team.bp == 3 and world.hp[WALL] == 20 and run.repair_ticks == 0)
	fixture.dispose()
	print("Repair timing, same-tick credit and interruption passed")
	quit()
