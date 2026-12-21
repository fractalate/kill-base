extends SceneTree

const ContentCatalog := preload("res://core/content_registry/catalog.gd")

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Run := preload("res://core/session/run.tscn")
const Runner := preload("res://gameplay/enemies/runner.gd")
var WALL := Content.walls[2]
var TOWER := Content.turrets[0]


func _initialize() -> void:
	create_timer(40).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var run := Run.instantiate()
	root.add_child(run)
	var world := run.get_node("World")
	var variant := Content.default_enemy.duplicate(true)
	var runner := Runner.new(variant)
	world.add_child(runner)
	run.runners.append(runner)
	runner.position = Vector2(460, 310)
	var defender := Vector2(470, 310)
	var center := Rect2(WALL).get_center()
	for site in [WALL, TOWER]:
		world.set_health(site, 0)
		world.set_health(site, 54)
	assert(runner.select_target(world, defender, true) == defender)
	variant.priorities = ["nearby_rebuild", "nearby_defender", "core"]
	for rank in ["regular", "elite", "boss"]:
		variant.rank = rank
		assert(runner.select_target(world, defender, true) == center)
	var before: float = runner.position.y
	runner.advance(world, defender, true, 1.0 / 60)
	assert(runner.position.y > before)
	runner.position = Vector2(510, 290)
	assert(runner.select_target(world, defender, true) == Rect2(TOWER).get_center())
	variant.priorities = ["attacking_building", "building"]
	assert(runner.select_target(world, defender, true) == Rect2(Content.turrets[1]).get_center())
	world.set_health(TOWER, Content.durability(TOWER))
	assert(runner.select_target(world, defender, true) == Rect2(TOWER).get_center())
	variant.priorities = ["rebuild", "core"]
	world.set_health(WALL, 0)
	assert(runner.select_target(world, defender, true) == Vector2(Content.bounds.get_center()))
	world.set_health(WALL, 12)
	assert(runner.select_target(world, defender, false) == defender)
	variant.after_core = ["rebuild", "defender"]
	assert(runner.select_target(world, defender, false) == center)
	# Contact with a Defender and a building in the same tick is independent.
	runner.position = center
	run.player.place(center + Vector2(20, 0))
	run._resolve_hits()
	run._resolve_hits()
	assert(world.hp[WALL] == 0 and run.player.hp == 90)
	variant.priorities = ["unknown"]
	assert(str(_variant_errors(variant)).contains("data.priorities"))
	run.free()
	print("Enemy priorities and contact passed")
	quit()


func _variant_errors(variant: Dictionary) -> PackedStringArray:
	var definition := preload("res://core/content_registry/definition.gd").new()
	definition.id = "enemy.variant_fixture"
	definition.kind = "enemy"
	definition.data = variant
	return ContentCatalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/variant.tres": definition}).errors()
