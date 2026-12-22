extends RefCounted

# Invoke authored controls, keeping test setup out of production routing.
static func choose(main: Node, map_id := "map.giant_crosswalk") -> void:
	if main.router.screen == &"main":
		main.launcher.button_for(&"single_player").pressed.emit()
	assert(main.router.screen == &"map")
	main.map_screen.button_for(&"pick_map", {"map_id": map_id}).pressed.emit()
	assert(main.router.screen == &"defender" and main.run == null)


static func start(main: Node, map_id := "map.giant_crosswalk") -> void:
	choose(main, map_id)
	main.defender_screen.button_for(&"start").pressed.emit()
	assert(main.router.screen == &"playing" and main.started)
