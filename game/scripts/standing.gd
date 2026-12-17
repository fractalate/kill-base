extends Node2D

const Ground := preload("res://scripts/ground.gd")
const Map := preload("res://content/crosswalk/p01.gd")
const World := preload("res://scripts/crosswalk.gd")
const INK := Color("10192b")

@onready var world: World = get_parent()


func _process(_delta: float) -> void:
	queue_redraw()


static func _behind(a: Ground, b: Ground) -> bool:
	var ay := a.anchor().y
	var by := b.anchor().y
	return a.id < b.id if ay == by else ay < by


func _draw() -> void:
	var order: Array[Ground] = []
	var actors := {}
	for ground: Ground in world.placements.values():
		if world.hp.get(Rect2i(ground.footprint()), 1) > 0:
			order.append(ground)
	for child in world.get_children():
		if child is CharacterBody2D and child.visible:
			order.append(child.ground)
			actors[child.ground] = child
	order.sort_custom(_behind)

	# Round only the painted anchor. The viewport clips the complete frame.
	for ground in order:
		var actor = actors.get(ground)
		var mirrored: bool = actor.facing < 0 if actor else ground.id == "west_turret"
		var tint: Color = actor.modulate if actor else Color.WHITE
		world.catalog.draw_frame(self, ground.sprite_key, ground.anchor().round(), mirrored, tint)

	for entry in Map.BASE:
		var rect: Rect2i = entry.rect
		if world.hp[rect] > 0:
			var ground := world.placements[entry.id]
			var frame := world.catalog.frame_rect(ground.sprite_key, ground.anchor())
			_status(rect, Vector2(ground.anchor().x, frame.position.y), world.hp[rect])
		elif rect == Map.CORE:
			_label("CORE DOWN", Vector2(rect.get_center()) + Vector2(0, 4))


func _label(text: String, at: Vector2, size := 14) -> void:
	var font := ThemeDB.fallback_font
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var start := at - Vector2(floorf(width / 2), 0)
	draw_rect(Rect2(start - Vector2(4, size + 1), Vector2(width + 8, size + 5)), INK)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)


func _status(rect: Rect2i, top: Vector2, health: int) -> void:
	var maximum := Map.durability(rect)
	if rect in Map.WALLS:
		_label("L1", top - Vector2(0, 5), 10)
		top.y -= 18
	elif rect in Map.TURRETS:
		_label("TURRET  L1", top - Vector2(0, 5), 10)
		top.y -= 18
	else:
		_label("CORE  L1   %d/%d" % [health, maximum], top - Vector2(0, 16), 12)
	if health < maximum or rect == Map.CORE:
		var width := 80 if rect == Map.CORE else 40
		var start := top - Vector2(width / 2.0, 11)
		draw_rect(Rect2(start - Vector2.ONE, Vector2(width + 2, 7)), INK)
		draw_rect(Rect2(start, Vector2(roundf(width * float(health) / maximum), 5)), Color("67e68f"))
