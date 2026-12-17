extends Node2D

const Map := preload("res://content/crosswalk/p01.gd")
const Catalog := preload("res://scripts/sprite_catalog.gd")
const Runner := preload("res://scripts/runner.gd")
const SPAWN := Vector2(196, 410)
const EDGE_SHOP := Rect2i(-100, 110, 168, 144)
const PUSH_DISTANCE := 128.0
const FRAMES := ["defenders/nao", "test/tall", "test/padded"]
const KEYS := [KEY_G, KEY_P, KEY_F, KEY_V, KEY_H, KEY_R, KEY_T, KEY_B]
const BUTTONS := [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]

@onready var world := get_parent()
@onready var run := world.get_parent()
@onready var player := $"../Nao"
var pending: Array[int] = []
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
	if action >= 0:
		pending.append(action)


func advance(nao: CharacterBody2D) -> void:
	for action in pending:
		match action:
			0: visible = not visible
			1: nao.displace(nao.aim * PUSH_DISTANCE)
			2:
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
	scenario = title
	player.place(at)
	run.player_hp = Map.NAO_HP
	run.immune_until = 0
	world.show_health(Map.WALLS[2], Map.durability(Map.WALLS[2]))


func _spawn(lane: String, variant: Dictionary, at: Vector2, goal: Vector2, hunt := false) -> void:
	var error: String = world.spawn_error(lane, variant, at, goal)
	if not error.is_empty():
		print("P03 ", error)
		run.events.append([run.ticks, "rejected", error])
		return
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


func _breach() -> void:
	_reset("Breach", SPAWN)
	_spawn("west", Map.RUNNER, Vector2(400, 360), Vector2(526, 360))


func after_hits() -> void:
	if scenario == "Contact" and run.player_hp < Map.NAO_HP:
		_clear_runners()
		scenario = "Hit"
	elif scenario == "Breach" and world.hp[Map.WALLS[2]] == 0:
		paths[0] = world.street_path(run.runners[0].position, run.runners[0].destination, run.runners[0].ground.size)


func _draw() -> void:
	for ground in world.placements.values():
		if world.hp.get(Rect2i(ground.footprint()), 1) > 0:
			draw_rect(ground.footprint(), Color("66e2cf"), false, 2)
	for i in paths.size():
		if paths[i].size() > 1:
			draw_polyline(paths[i], Color("ffbf51") if i == 0 else Color("ff85cf"), 2)
	for runner in run.runners:
		draw_rect(runner.ground.footprint(), Color.WHITE, false, 1)
	draw_rect(player.ground.footprint(), Color("ffbd51"), false, 2)
	draw_circle(player.ground.anchor(), 3, Color.WHITE)
