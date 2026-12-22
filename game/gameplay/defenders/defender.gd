extends CharacterBody2D

const Ground := preload("res://gameplay/navigation/ground.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
const Participant := preload("res://gameplay/defenders/participant.gd")
const INK := Color("10192b")
const GOLD := Color("ffbd51")
var Content: ContentSource
var presentation_enabled := true
var participant: Participant
var stat_sources: Participant.Sources:
	get: return participant.stat_sources
var stats: Participant.Sources.StatSet:
	get: return participant.stats
var health: Participant.Health:
	get: return participant.health
var hp: int:
	get: return health.current
var xp: float:
	get: return participant.xp
	set(value): participant.xp = value
var flash_until: int:
	get: return participant.flash_until
	set(value): participant.flash_until = value
var swing_ready: int:
	get: return participant.swing_ready
	set(value): participant.swing_ready = value
var weapon: Resource:
	get: return participant.weapon
var ground: Ground
var aim: Vector2:
	get: return participant.aim
	set(value): participant.aim = value
var facing: int:
	get: return participant.facing
	set(value): participant.facing = value


func _ready() -> void:
	assert(participant != null and Content != null)
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1 # Defenders retain full speed through crowds; enemies yield in the run phase.
	ground = Ground.new(self, "defender_" + participant.slot, participant.definition.sprite, participant.definition.size)
	place(Rect2(Content.spawn_rect).get_center())


func place(center: Vector2) -> void:
	position = ground.bounded_center(center, Content.bounds)


func walk(motion_velocity: Vector2) -> void:
	velocity = motion_velocity
	move_and_slide()
	place(position)


func displace(offset: Vector2) -> void:
	var destination := ground.bounded_center(position + offset, Content.bounds)
	move_and_collide(destination - position)
	place(position)


func point_toward(direction: Vector2) -> void:
	aim = direction
	# Straight up or down keeps the last side, even while strafing.
	if aim.x != 0.0:
		facing = int(signf(aim.x))
	queue_redraw()


func _draw() -> void:
	if not presentation_enabled:
		return
	var label_y := -34 if (aim.y > 0.45 and position.y > 50) or position.y > Content.bounds.end.y - 36 else 29
	var label: String = participant.definition.name.to_upper()
	if participant.round_number > 0:
		label = "P%d %s" % [participant.round_number, label]
	var width := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var half := width / 2 + 4
	var label_x := clampf(position.x, half, Content.bounds.end.x - half) - position.x
	draw_rect(Rect2(label_x - half, label_y - 15, width + 8, 19), INK)
	draw_string(ThemeDB.fallback_font, Vector2(label_x - width / 2, label_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	var ratio := float(hp) / health.maximum
	draw_rect(Rect2(-20, -43, 40, 5), INK)
	draw_rect(Rect2(-19, -42, roundf(38 * ratio), 3), Color("67e68f"))
	# Keep the arrow visible even when the aim ray points out of the arena.
	var tip := position + aim * 32
	var inset := tip.clamp(Vector2.ONE, Vector2(Content.bounds.end) - Vector2.ONE) - tip
	draw_set_transform(inset, aim.angle())
	draw_colored_polygon(PackedVector2Array([Vector2(16,-8), Vector2(32,0), Vector2(16,8)]), INK)
	draw_colored_polygon(PackedVector2Array([Vector2(18,-5), Vector2(28,0), Vector2(18,5)]), GOLD)
