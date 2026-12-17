extends Node2D

const SPAWN := Vector2(196, 410)
const EDGE_SHOP := Rect2i(-100, 110, 168, 144)
const PUSH_DISTANCE := 128.0

var push_pending := false


func _ready() -> void:
	z_index = 100
	get_parent().add_foundation("edge_shop", EDGE_SHOP)
	$"../Nao".place(SPAWN)


func handle(event: InputEvent, device: int) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		if event.physical_keycode == KEY_G:
			visible = not visible
		elif event.physical_keycode == KEY_P:
			push_pending = true
	elif event is InputEventJoypadButton and event.device == device:
		if event.button_index == JOY_BUTTON_X:
			visible = not visible
		elif event.button_index == JOY_BUTTON_Y:
			push_pending = true


func advance(nao: CharacterBody2D) -> void:
	if push_pending:
		nao.displace(nao.aim * PUSH_DISTANCE)
		push_pending = false
	if visible:
		queue_redraw()


func _draw() -> void:
	for ground in get_parent().placements.values():
		draw_rect(ground.footprint(), Color("66e2cf"), false, 2)
	var player = $"../Nao".ground
	draw_rect(player.footprint(), Color("ffbd51"), false, 2)
	draw_circle(player.anchor(), 3, Color.WHITE)
