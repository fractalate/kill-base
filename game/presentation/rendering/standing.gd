extends Node2D

const Ground := preload("res://gameplay/navigation/ground.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const Defender := preload("res://gameplay/defenders/defender.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")
const World := preload("res://core/simulation/world.gd")
const PLAYER_COLOR := Color("66e2cf")
const DANGER := Color("ff735e")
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
		var footprint := ground.footprint()
		if not world.structures.has(footprint) or world.standing(footprint):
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

	_visibility(order, actors)
	for entry in Content.placements:
		var rect: Rect2 = entry.rect
		if world.standing(rect):
			var ground := world.placements[entry.id]
			var frame: Rect2 = world.catalog.frame_rect(ground.sprite_key, ground.anchor())
			_status(rect, Vector2(ground.anchor().x, frame.position.y), world.hp[rect])
		elif rect == Content.core_site:
			_label("CORE DOWN", Vector2(rect.get_center().x, world.remains_bounds(rect).position.y - 8))
		elif world.hp[rect] > 0:
			var start := Vector2(rect.position.x + rect.size.x * 0.5 - 24, rect.position.y - 10)
			for actor in actors.values():
				if actor is Runner and actor.ground.footprint().intersects(Rect2(start, Vector2(48, 6))):
					start.y = rect.end.y + 6
					break
			var progress := float(world.hp[rect]) / world.buildings.maximum_at(rect)
			draw_rect(Rect2(start - Vector2.ONE, Vector2(50, 8)), INK)
			draw_rect(Rect2(start, Vector2(roundf(48 * progress), 6)), Color("ffde55"))
		var record: Dictionary = world.buildings.snapshot(entry.id)
		if not world.standing(rect):
			_label(str(record.level), Vector2(rect.get_center().x, rect.position.y - 28), 12)
		var marker: String = "CHOICE" if not record.pending.is_empty() else (record.effect.get("label", record.path).to_upper() if record.path != "base" else "")
		if not marker.is_empty():
			_label(marker, Vector2(rect.get_center().x, rect.position.y - 57), 10)
		if world.markers.has(rect):
			_label(world.markers[rect], Vector2(rect.get_center().x, rect.position.y - 49), 11)


# A foreground structure masks only the opaque source pixels it covers.
func _covered(actor: CharacterBody2D, front: Ground, color: Color) -> bool:
	var ground: Ground = actor.ground
	var mirrored: bool = actor.facing < 0
	var catalog := world.catalog
	var frame := Rect2i(catalog.frame_rect(ground.sprite_key, ground.anchor().round(), mirrored))
	var cover := Rect2i(catalog.frame_rect(front.sprite_key, front.anchor().round()))
	var overlap := frame.intersection(cover).intersection(Content.bounds)
	if not overlap.has_area():
		return false
	var art: Image = catalog.images[ground.sprite_key]
	var roof: Image = catalog.images[front.sprite_key]
	var hidden := false
	for y in range(overlap.position.y, overlap.end.y):
		var start := -1
		for x in range(overlap.position.x, overlap.end.x + 1):
			var u := frame.end.x - 1 - x if mirrored else x - frame.position.x
			var masked: bool = x < overlap.end.x and art.get_pixel(u, y - frame.position.y).a > 0.0 \
				and roof.get_pixel(x - cover.position.x, y - cover.position.y).a > 0.0
			if masked and start < 0:
				start = x
			elif not masked and start >= 0:
				draw_rect(Rect2i(start, y, x - start, 1), color)
				hidden = true
				start = -1
	return hidden


func _visibility(order: Array[Ground], actors: Dictionary) -> void:
	var threats: Array[Vector2] = []
	var defenders: Array = actors.values().filter(func(actor): return actor is Defender)
	for ground: Ground in actors:
		var actor: CharacterBody2D = actors[ground]
		var defender := actor is Defender
		if not defender and not defenders.any(func(body): return actor.imminent(body.ground.hitbox(), world)):
			continue
		var hidden := false
		for front in order:
			if not actors.has(front) and _behind(ground, front):
				if _covered(actor, front, PLAYER_COLOR if defender else DANGER):
					hidden = true
		if hidden and not defender:
			threats.append(ground.anchor())
	for feet in threats:
		var point := (feet - Vector2(0, 33)).clamp(Vector2(10, 10), Vector2(Content.bounds.end) - Vector2(10, 10))
		draw_circle(point, 10, INK)
		draw_circle(point, 8, DANGER)
		draw_rect(Rect2(point - Vector2(1, 5), Vector2(2, 6)), INK)
		draw_rect(Rect2(point + Vector2(-1, 3), Vector2(2, 2)), INK)


func _label(text: String, at: Vector2, size := 14) -> void:
	var font := ThemeDB.fallback_font
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var start := at - Vector2(floorf(width / 2), 0)
	draw_rect(Rect2(start - Vector2(4, size + 1), Vector2(width + 8, size + 5)), INK)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)


func _status(rect: Rect2, top: Vector2, health: int) -> void:
	var maximum := world.buildings.maximum_at(rect)
	var level: int = world.buildings.snapshot(world.buildings.id_at(rect)).level
	if rect == Content.core_site:
		_label(str(level), top + Vector2(0, 4), 12)
		_label("CORE   %d/%d" % [health, maximum], top - Vector2(0, 24), 12)
		top.y -= 5
	else:
		_label(str(level), top - Vector2(0, 5), 12)
		top.y -= 18
	if health < maximum or rect == Content.core_site:
		var width := 80 if rect == Content.core_site else 40
		var start := top - Vector2(width / 2.0, 11)
		draw_rect(Rect2(start - Vector2.ONE, Vector2(width + 2, 7)), INK)
		draw_rect(Rect2(start, Vector2(roundf(width * float(health) / maximum), 5)), Color("67e68f"))


func _ready() -> void:
	Content = world.Content
