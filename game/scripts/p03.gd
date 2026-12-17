extends Node2D

const Map := preload("res://content/crosswalk/p01.gd")
const Catalog := preload("res://scripts/sprite_catalog.gd")
const Runner := preload("res://scripts/runner.gd")
const SPAWN := Vector2(196, 410)
const EDGE_SHOP := Rect2i(-100, 110, 168, 144)
const PUSH_DISTANCE := 128.0
const FRAMES := ["defenders/nao", "test/tall", "test/padded"]
const LANES := ["west", "east", "north", "south", "blocked"]
const PADDED_RUNNER := "test/padded_runner"
const KEYS := [KEY_G, KEY_P, KEY_F, KEY_V, KEY_H, KEY_R, KEY_T, KEY_B, KEY_E, KEY_SPACE, KEY_C, KEY_K, KEY_M]
const BUTTONS := [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_BACK]

@onready var world := get_parent()
@onready var run := world.get_parent()
@onready var player := $"../Nao"
var pending: Array[int] = []
var entry_index := -1
var steps := 0
var padded_entry := false
var frame_index := 0
var swapped := false
var scenario := "Street"
var paths: Array[PackedVector2Array] = []


func _ready() -> void:
	z_index = 100
	world.add_foundation("edge_shop", EDGE_SHOP)
	player.place(SPAWN)
	var catalog: Catalog = world.catalog
	var normal := catalog.images[FRAMES[0]]
	var tall := normal.duplicate() as Image
	tall.resize(24, 64, Image.INTERPOLATE_NEAREST)
	catalog.register_image(FRAMES[1], Catalog.Frame.new("", tall.get_size()), tall)
	var padded := Image.create(36, 52, false, Image.FORMAT_RGBA8)
	padded.blit_rect(normal, normal.get_used_rect(), normal.get_used_rect().position + Vector2i(9, 4))
	catalog.register_image(FRAMES[2], Catalog.Frame.new("", padded.get_size(), Vector2(3, -8)), padded)
	var enemy := catalog.images[Map.RUNNER.sprite]
	var padded_enemy := Image.create(24, 28, false, Image.FORMAT_RGBA8)
	padded_enemy.blit_rect(enemy, Rect2i(Vector2i.ZERO, enemy.get_size()), Vector2i(6, 4))
	catalog.register_image(PADDED_RUNNER, Catalog.Frame.new("", padded_enemy.get_size(), Vector2(2, -4)), padded_enemy)
	for lane in Map.ENTRY:
		var error: String = world.entry_error(lane, Map.RUNNER, Map.ENTRY[lane].start, [Map.RUNNER.sprite, PADDED_RUNNER])
		if not error.is_empty():
			push_error(error)
	var window := catalog.images["buildings/street_building"].duplicate() as Image
	window.fill_rect(Rect2i(76, 12, 16, 38), Color.TRANSPARENT)
	catalog.register_image("test/window", Catalog.Frame.new("", window.get_size()), window)


func handle(event: InputEvent, device: int) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var action := -1
	if event is InputEventKey:
		action = KEYS.find(event.physical_keycode)
	elif event is InputEventJoypadButton and event.device == device:
		action = BUTTONS.find(event.button_index)
	if scenario in ["Breach", "Turret"]:
		if event is InputEventKey and event.physical_keycode == KEY_N:
			action = 13
		elif event is InputEventJoypadButton and event.device == device and event.button_index == JOY_BUTTON_A:
			action = 13
	# Maintenance fixtures use the live P01 bindings.
	if maintenance() and action in [3, 8]:
		return
	if action >= 0:
		pending.append(action)


func advance(nao: CharacterBody2D) -> void:
	for action in pending:
		match action:
			0: visible = not visible
			1: nao.displace(nao.aim * PUSH_DISTANCE)
			2:
				if entry_index >= 0:
					padded_entry = not padded_entry
					if scenario == "Entry":
						run.runners[0].ground.sprite_key = PADDED_RUNNER if padded_entry else Map.RUNNER.sprite
					continue
				frame_index = (frame_index + 1) % FRAMES.size()
				nao.ground.sprite_key = FRAMES[frame_index]
			3:
				var shop = world.placements.street_112_504
				shop.sprite_key = "buildings/street_building" if shop.sprite_key == "test/window" else "test/window"
			4: _encounter()
			5: _routes()
			6:
				swapped = not swapped
				_routes()
			7: _breach()
			8: _entry((entry_index + 1) % LANES.size())
			9:
				if scenario in ["Breach", "Turret"]:
					_send_runner()
				else:
					_step()
			10:
				if entry_index >= 0:
					_entry(entry_index)
				else:
					start_turret_test()
			11: _combat()
			12:
				_reset("Repair", Vector2(592, 456))
				run.setup_repair_test()
			13: _send_runner(true)
	pending.clear()
	if visible:
		queue_redraw()


func _clear_runners() -> void:
	for runner in run.runners:
		runner.free()
	run.runners.clear()
	paths.clear()


func _reset(title: String, at: Vector2) -> void:
	_clear_runners()
	if scenario == "Turret":
		world.show_health(Map.TURRETS[0], Map.durability(Map.TURRETS[0]))
	if scenario == "Repair":
		world.show_health(Map.DAMAGED_WALL, Map.durability(Map.DAMAGED_WALL))
	entry_index = -1
	scenario = title
	player.place(at)
	run.reset_combat()
	run.player_hp = Map.NAO_HP
	run.immune_until = 0
	world.show_health(Map.WALLS[2], Map.durability(Map.WALLS[2]))


func _spawn(lane: String, variant: Dictionary, at: Vector2, goal: Vector2, hunt := false, focus := false) -> void:
	var error: String = world.spawn_error(lane, variant, at, goal)
	if not error.is_empty():
		print("P03 ", error)
		run.events.append([run.ticks, "rejected", error])
		return
	if not hunt:
		variant = variant.duplicate()
		variant.priorities = ["rebuild", "destination"] if focus else ["destination", "rebuild"]
	var runner := Runner.new(variant)
	runner.serial = run.runners.size()
	runner.position = at
	if not hunt:
		runner.destination = goal
		var path: PackedVector2Array = world.street_path(at, goal, variant.size)
		paths.append(path)
		print("P03 ", lane, " / ", variant.id, " ", path)
	world.add_child(runner)
	run.runners.append(runner)


func _entry(index: int) -> void:
	_reset("Entry", SPAWN)
	entry_index = index
	steps = 0
	var lane: String = LANES[index]
	var blocked := lane == "blocked"
	if blocked:
		lane = "west"
	var start: Vector2 = Map.ENTRY[lane].start
	if blocked:
		start.y = EDGE_SHOP.get_center().y
	var variant := Map.RUNNER.duplicate()
	if padded_entry:
		variant.sprite = PADDED_RUNNER
	var error: String = run.spawn_entry(lane, variant, start, true)
	if not error.is_empty():
		scenario = "Blocked"
		print("P03 ", error)
	else:
		print("P03 ", lane, " spawn tick ", run.ticks)


func entry_status() -> String:
	if scenario == "Blocked":
		return "West  /  blocked entry"
	var lane: String = LANES[entry_index]
	return "%s   %d/32 px   %s" % [lane.capitalize(), steps, "Padded" if padded_entry else "Normal"]


func _step() -> void:
	if scenario != "Entry" or steps >= Map.ENTRY_DISTANCE:
		return
	var runner: Runner = run.runners[0]
	runner.advance_entry(1.0)
	steps += 1


func _combat() -> void:
	_reset("Combat", Vector2(184, 488))
	var variant := Map.RUNNER.duplicate()
	variant.speed = 40.0
	variant.notice = 2000
	_spawn("roof_combat", variant, Vector2(272, 488), player.position, true)


func _encounter() -> void:
	_reset("Contact", Vector2(232, 488))
	var variant := Map.RUNNER.duplicate()
	variant.speed = 40.0
	variant.notice = 2000
	_spawn("roof", variant, Vector2(132, 488), player.position, true)


func _routes() -> void:
	_reset("Swapped" if swapped else "Routes", SPAWN)
	var small := Map.RUNNER.duplicate()
	small.id = "small"
	small.size = Vector2(12, 12)
	var large := Map.RUNNER.duplicate()
	large.id = "large"
	large.size = Vector2(24, 24)
	large.sprite = "enemies/elite"
	if swapped:
		large.sprite = small.sprite
		small.sprite = "enemies/elite"
	_spawn("alley", small, Vector2(288, 468), Vector2(288, 680))
	_spawn("detour", large, Vector2(288, 416), Vector2(338, 680))
	_spawn("blocked_alley", large, Vector2(288, 548), Vector2(338, 680))


func maintenance() -> bool:
	return scenario in ["Repair", "Breach", "Turret"]


func rebuild_hint(pad: bool) -> String:
	return ("B Pass    A Focus    R3 Turret    Down Breach    Up Exit    RB Rebuild" if pad
		else "Space Pass    N Focus    C Turret    B Breach    H Exit    E Rebuild")


func _breach() -> void:
	_reset("Breach", Vector2(466, 406))
	run.shared_bp = 24
	_send_runner()


func start_turret_test() -> void:
	_reset("Turret", Vector2(514, 296))
	world.show_health(Map.TURRETS[0], 0)
	run.shared_bp = 24
	_spawn("range", Map.RUNNER, Vector2(350, 296), Vector2(350, 296))


func _send_runner(focus := false) -> void:
	_clear_runners()
	if scenario == "Breach":
		_spawn("west", Map.RUNNER, Vector2(400, 360), Vector2(570, 360), false, focus)
	else:
		_spawn("north", Map.RUNNER, Vector2(544, 172), Vector2(544, 390), false, focus)


func after_hits() -> void:
	if scenario == "Contact" and run.player_hp < Map.NAO_HP:
		_clear_runners()
		scenario = "Hit"
	elif scenario in ["Breach", "Turret"]:
		if run.runners.is_empty():
			paths.clear()
			return
		var runner: Runner = run.runners[0]
		var goal := Rect2(runner.building_target).get_center() if runner.building_target.has_area() else runner.destination
		paths[0] = world.street_path(runner.position, goal, runner.ground.size)


func _draw() -> void:
	for ground in world.placements.values():
		var rect := Rect2i(ground.footprint())
		if not world.structures.has(rect) or world.standing(rect):
			draw_rect(ground.footprint(), Color("66e2cf"), false, 2)
	for i in paths.size():
		if paths[i].size() > 1:
			draw_polyline(paths[i], Color("ffbf51") if i == 0 else Color("ff85cf"), 2)
	for runner in run.runners:
		draw_rect(runner.ground.footprint(), Color.WHITE, false, 1)
	draw_rect(player.ground.footprint(), Color("ffbd51"), false, 2)
	draw_circle(player.ground.anchor(), 3, Color.WHITE)
