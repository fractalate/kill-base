extends RefCounted

const ContentSource := preload("res://core/content_registry/content.gd")
const MAP_ID := "map.giant_crosswalk"
const TITLE := "P01    /    Giant Crosswalk"
const ACTION := "Test Core loss"
const WAVES := [
	{"tick": 54, "approach": "west", "enemy": "runner", "count": 10, "spacing": 216},
	{"tick": 84, "approach": "east", "enemy": "runner", "count": 51, "spacing": 216},
	# Overwhelm the west turret once, then leave time to cross and rebuild.
	{"tick": 2214, "approach": "west", "enemy": "runner", "count": 5, "spacing": 45},
	{"tick": 3600, "approach": "west", "enemy": "runner", "count": 34, "spacing": 216},
]


static func configure(run: Node) -> void:
	var Content = run.Content
	run.schedule.waves = WAVES
	run.run_seed = 1042
	var world := run.get_node("World")
	world.set_health(Content.walls[1], 36)
	world.markers[Content.walls[2]] = "BREACH TEST"


static func available(run: Node) -> bool:
	return run.core_alive()


static func perform(run: Node) -> void:
	var Content = run.Content
	run.damage_structure(Content.core_site, Content.durability(Content.core_site), "test")
	run._update_hud()
