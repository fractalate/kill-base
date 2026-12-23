extends Node2D

const Rules := preload("res://gameplay/combat/rules.gd")

const Catalog := preload("res://presentation/rendering/sprite_catalog.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const GOLD := Color("ffbd51")
const MINT := Color("66e2cf")
const INK := Color("10192b")
const SWING_TICKS := 14
const FLASH_TICKS := 9
const FLIGHT_TICKS := 15

@onready var run := get_parent().get_parent()
@onready var catalog: Catalog = $"..".catalog
var swings := {}
var flights: Array[Dictionary] = []
var beams: Array[Dictionary] = []


func attach(context: RefCounted) -> void:
	Content = run.Content
	context.event_emitted.connect(_event)


func _event(event: RefCounted) -> void:
	match event.kind:
		&"weapon_swung":
			swings[event.data.participant_id] = {"tick": event.tick, "aim": event.data.aim}
		&"turret_fired":
			fire(event.tick, event.data.origin, event.data.target)
		&"pickup_collected":
			collect(event.tick, event.data)


func reset() -> void:
	beams.clear()
	flights.clear()
	swings.clear()
	refresh()


func collect(tick: int, token: Dictionary) -> void:
	var participant = run.participants.filter(func(entrant): return entrant.id.serial == token.participant_id)[0]
	flights.append({"tick": tick, "start": token.point, "kind": token.kind,
		"participant_id": token.participant_id, "target": participant.actor.position + Vector2(0, -8)})


func flight_position(flight: Dictionary) -> Vector2:
	var t := clampf((run.ticks - flight.tick) / float(FLIGHT_TICKS), 0.0, 1.0)
	var target: Vector2 = flight.target
	for participant in run.participants:
		if participant.id.serial == flight.participant_id and participant.actor:
			target = participant.actor.position + Vector2(0, -8)
	var start: Vector2 = flight.start
	var arc := Vector2(-4 if flight.kind == "xp" else 4, -9)
	return start.lerp(target, t * t) + arc * (4.0 * t * (1.0 - t))


func refresh() -> void:
	while not flights.is_empty() and run.ticks - flights.front().tick >= FLIGHT_TICKS:
		flights.pop_front()
	queue_redraw()


func _draw() -> void:
	for participant in run.participants:
		if not participant.repair_target.has_area():
			continue
		var rect := Rect2(participant.repair_target).grow(4)
		var tint := MINT if participant.repair_ticks else GOLD
		draw_rect(rect, INK, false, 4)
		draw_rect(rect, tint, false, 2)
		if participant.repair_ticks:
			var progress: float = float(participant.repair_ticks) / Rules.REPAIR.interval
			draw_rect(Rect2(rect.position.x, rect.end.y + 2, rect.size.x * progress, 3), MINT)
	for token in run.drops.tokens:
		var center: Vector2 = token.point.round()
		draw_circle(center, 6, INK)
		catalog.draw_frame(self, "pickups/" + token.kind, center + Vector2(0, 4))
	for flight in flights:
		var point := flight_position(flight).round()
		var glow := MINT if flight.kind == "xp" else GOLD
		draw_circle(point, 7, Color(glow, 0.35))
		catalog.draw_frame(self, "pickups/" + flight.kind, point + Vector2(0, 4))
	for beam in beams:
		var life: float = 1.0 - (run.ticks - beam.tick) / float(FLASH_TICKS)
		if life > 0:
			draw_line(beam.start, beam.end, Color(MINT, life * 0.45), 5)
			draw_line(beam.start, beam.end, Color(Color.WHITE, life), 1.5)
			draw_circle(beam.start, 5 * life, MINT)
			draw_circle(beam.end, 6 * life, Color.WHITE)
	for participant in run.participants:
		if participant.id == null or not participant.actor or not swings.has(participant.id.serial):
			continue
		var weapon: Resource = participant.weapon
		if weapon == null:
			continue
		var swing: Dictionary = swings[participant.id.serial]
		var age: int = run.ticks - swing.tick
		if age >= SWING_TICKS:
			continue
		var phase := age / float(SWING_TICKS - 1)
		var start: float = swing.aim.angle() - deg_to_rad(weapon.arc / 2.0)
		var angle: float = start + deg_to_rad(weapon.arc) * phase
		var center: Vector2 = participant.actor.position.round()
		var fade := 1.0 - phase * phase
		draw_arc(center, weapon.reach, start, angle, 28, Color(GOLD, fade), 2)
		draw_arc(center, weapon.reach - 4, maxf(start, angle - 0.65), angle, 12, Color(Color.WHITE, fade), 3)
		draw_set_transform(center, angle)
		catalog.draw_frame(self, weapon.sprite, Vector2(22, 4))
		draw_set_transform(Vector2.ZERO)


func fire(tick: int, origin: Vector2, target: Vector2) -> void:
	beams.assign(beams.filter(func(beam): return tick - beam.tick < FLASH_TICKS))
	beams.append({"tick": tick, "start": origin + Vector2(0, -12), "end": target})
