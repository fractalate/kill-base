extends Node2D

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Catalog := preload("res://presentation/rendering/sprite_catalog.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")
const MAP_ID := "map.giant_crosswalk"
const TITLE := "P03    /    Behind the buildings"
const ACTION := "Test turret rebuild"
const SPAWN := Vector2(196, 410)
const EDGE_SHOP := Rect2i(-100, 110, 168, 144)
const PUSH_DISTANCE := 128.0
const FRAMES := ["defenders/nao", "test/tall", "test/padded"]
const LANES := ["west", "east", "north", "south", "blocked"]
const PADDED_RUNNER := "test/padded_runner"
enum Action { OUTLINES, PUSH, FRAME, WINDOW, CONTACT, ROUTES, SWAP, BREACH, ENTRY, STEP, RESET, COMBAT, REPAIR, FOCUSED }
const BINDINGS := {
	Action.OUTLINES: [KEY_G, JOY_BUTTON_X],
	Action.PUSH: [KEY_P, JOY_BUTTON_Y],
	Action.FRAME: [KEY_F, JOY_BUTTON_LEFT_SHOULDER],
	Action.WINDOW: [KEY_V, JOY_BUTTON_RIGHT_SHOULDER],
	Action.CONTACT: [KEY_H, JOY_BUTTON_DPAD_UP],
	Action.ROUTES: [KEY_R, JOY_BUTTON_DPAD_LEFT],
	Action.SWAP: [KEY_T, JOY_BUTTON_DPAD_RIGHT],
	Action.BREACH: [KEY_B, JOY_BUTTON_DPAD_DOWN],
	Action.ENTRY: [KEY_E, JOY_BUTTON_A],
	Action.STEP: [KEY_SPACE, JOY_BUTTON_B],
	Action.RESET: [KEY_C, JOY_BUTTON_RIGHT_STICK],
	Action.COMBAT: [KEY_K, JOY_BUTTON_LEFT_STICK],
	Action.REPAIR: [KEY_M, JOY_BUTTON_BACK],
}

@onready var world := get_parent()
@onready var run := world.get_parent()
@onready var player := $"../Defender"
var pending: Array[int] = []
var entry_index := -1
var steps := 0
var padded_entry := false
var frame_index := 0
var swapped := false
var scenario := "Street"
var paths: Array[PackedVector2Array] = []


static func configure(session: Node) -> void:
	session.schedule.waves = []
	session.run_seed = 1042
	session.extension = new()
	session.get_node("HUD/PromptBackground/Prompt").add_theme_font_size_override("font_size", 14)
	session.get_node("HUD/MapBackground/MapName").add_theme_font_size_override("font_size", 17)


static func available(_session: Node) -> bool:
	return true


static func perform(session: Node) -> void:
	session.extension.start_turret_test()


func combat_enabled() -> bool:
	return scenario in ["Combat", "Repair", "Turret"]


func contact_enabled() -> bool:
	return scenario != "Routes"


func clear_input() -> void:
	pending.clear()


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
	var enemy := catalog.images[Content.default_enemy.sprite]
	var padded_enemy := Image.create(24, 28, false, Image.FORMAT_RGBA8)
	padded_enemy.blit_rect(enemy, Rect2i(Vector2i.ZERO, enemy.get_size()), Vector2i(6, 4))
	catalog.register_image(PADDED_RUNNER, Catalog.Frame.new("", padded_enemy.get_size(), Vector2(2, -4)), padded_enemy)
	world.entry_frames.register(PADDED_RUNNER, padded_enemy.get_size(), Vector2(2, -4))
	for lane in Content.entries:
		var error: String = world.entry_error(lane, Content.default_enemy, Content.entries[lane].start, [Content.default_enemy.sprite, PADDED_RUNNER])
		if not error.is_empty():
			push_error(error)
	var window := catalog.images["buildings/street_building"].duplicate() as Image
	window.fill_rect(Rect2i(76, 12, 16, 38), Color.TRANSPARENT)
	catalog.register_image("test/window", Catalog.Frame.new("", window.get_size()), window)


func handle(event: InputEvent, device: int) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var action := -1
	for binding in BINDINGS:
		var pair: Array = BINDINGS[binding]
		if event is InputEventKey and event.physical_keycode == pair[0]:
			action = binding
		elif event is InputEventJoypadButton and event.device == device and event.button_index == pair[1]:
			action = binding
	if scenario in ["Breach", "Turret"]:
		if event is InputEventKey and event.physical_keycode == KEY_N:
			action = Action.FOCUSED
		elif event is InputEventJoypadButton and event.device == device and event.button_index == JOY_BUTTON_A:
			action = Action.FOCUSED
	# Maintenance fixtures use the live bindings.
	if maintenance() and action in [Action.WINDOW, Action.ENTRY]:
		return
	if action >= 0:
		pending.append(action)


func advance(nao: CharacterBody2D) -> void:
	for action in pending:
		match action:
			Action.OUTLINES: visible = not visible
			Action.PUSH: nao.displace(nao.aim * PUSH_DISTANCE)
			Action.FRAME:
				if entry_index >= 0:
					padded_entry = not padded_entry
					if scenario == "Entry":
						run.runners[0].ground.sprite_key = PADDED_RUNNER if padded_entry else Content.default_enemy.sprite
					continue
				frame_index = (frame_index + 1) % FRAMES.size()
				nao.ground.sprite_key = FRAMES[frame_index]
			Action.WINDOW:
				var shop = world.placements.street_112_504
				shop.sprite_key = "buildings/street_building" if shop.sprite_key == "test/window" else "test/window"
			Action.CONTACT: _encounter()
			Action.ROUTES: _routes()
			Action.SWAP:
				swapped = not swapped
				_routes()
			Action.BREACH: _breach()
			Action.ENTRY: _entry((entry_index + 1) % LANES.size())
			Action.STEP:
				if scenario in ["Breach", "Turret"]:
					_send_runner()
				else:
					_step()
			Action.RESET:
				if entry_index >= 0:
					_entry(entry_index)
				else:
					start_turret_test()
			Action.COMBAT: _combat()
			Action.REPAIR:
				_reset("Repair", Vector2(592, 456))
				run.team.bp = 6
				world.set_health(Content.walls[1], 36)
			Action.FOCUSED: _send_runner(true)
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
		world.set_health(Content.turrets[0], Content.durability(Content.turrets[0]))
	if scenario == "Repair":
		world.set_health(Content.walls[1], Content.durability(Content.walls[1]))
	entry_index = -1
	scenario = title
	player.place(at)
	run.reset_combat()
	run.controls.repair_held = false
	run.player.health.reset_for_setup()
	run.player.flash_until = 0
	world.set_health(Content.walls[2], Content.durability(Content.walls[2]))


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
	var start: Vector2 = Content.entries[lane].start
	if blocked:
		start.y = EDGE_SHOP.get_center().y
	var variant := Content.default_enemy.duplicate(true)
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
	if scenario != "Entry" or steps >= Content.ENTRY_DISTANCE:
		return
	var runner: Runner = run.runners[0]
	runner.advance_entry(1.0)
	steps += 1


func _combat() -> void:
	_reset("Combat", Vector2(184, 488))
	var variant := Content.default_enemy.duplicate(true)
	variant.stats.move_speed = 40.0
	variant.notice = 2000
	_spawn("roof_combat", variant, Vector2(272, 488), player.position, true)


func _encounter() -> void:
	_reset("Contact", Vector2(232, 488))
	var variant := Content.default_enemy.duplicate(true)
	variant.stats.move_speed = 40.0
	variant.notice = 2000
	_spawn("roof", variant, Vector2(132, 488), player.position, true)


func _routes() -> void:
	_reset("Swapped" if swapped else "Routes", SPAWN)
	var small := Content.default_enemy.duplicate(true)
	small.id = "small"
	small.size = Vector2(12, 12)
	var large := Content.default_enemy.duplicate(true)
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
	run.team.bp = 24
	_send_runner()


func start_turret_test() -> void:
	_reset("Turret", Vector2(514, 296))
	world.set_health(Content.turrets[0], 0)
	run.team.bp = 24
	_spawn("range", Content.default_enemy, Vector2(350, 296), Vector2(350, 296))


func _send_runner(focus := false) -> void:
	_clear_runners()
	if scenario == "Breach":
		_spawn("west", Content.default_enemy, Vector2(400, 360), Vector2(570, 360), false, focus)
	else:
		_spawn("north", Content.default_enemy, Vector2(544, 172), Vector2(544, 390), false, focus)


func after_hits() -> void:
	if scenario == "Breach":
		world.get_node("Combat").refresh()
	if scenario == "Contact" and run.player.hp < run.player.health.maximum:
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


func status() -> String:
	if entry_index >= 0:
		return entry_status()
	return "%s  /  %s  /  %d HP" % [scenario, ["Nao", "Tall", "Pad"][frame_index], run.player.hp]


func prompt_for(pad: bool, repair: String) -> String:
	var entry := entry_index >= 0
	var prompt := repair
	if not repair.is_empty():
		if scenario in ["Breach", "Turret"]:
			prompt += "\n" + rebuild_hint(pad)
		else:
			prompt += (
				"\nLB Frame    View Reset    D-pad Other tests" if pad
				else "\nF Frame    M Reset    H Contact    R Routes")
	elif scenario in ["Breach", "Turret"]:
		prompt = rebuild_hint(pad)
	elif scenario == "Repair":
		prompt = (
			"View   Reset repair    LB   Frame    D-pad   Other tests" if pad
			else "M   Reset repair    F   Frame    H   Contact    R   Routes")
	elif entry:
		prompt = (
			"A Next lane    B Step 1 px    R3 Reset    LB Padding\nX Outlines    D-pad Other tests    Start Menu" if pad
			else "E Next lane    Space Step 1 px    C Reset    F Padding\nG Outlines    H Contact    R Routes    B Breach    C Turret    Esc Menu")
	else:
		prompt = (
			"X Outlines    Y Push    LB Frame    RB Window    A Entry    L3 Combat    View Repair\nD-pad    Up Contact    Left Routes    Right Swap    Down Breach    R3 Turret    Start Menu" if pad
			else "G Outlines    P Push    F Frame    V Window    E Entry    K Combat    M Repair\nH Contact    R Routes    T Swap    B Breach    C Turret    Esc Menu")
	return prompt
