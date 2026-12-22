extends CharacterBody2D

const Ground := preload("res://gameplay/navigation/ground.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
const DefenderStatSources := preload("res://gameplay/stats/defender_stat_sources.gd")
const StatSet := preload("res://gameplay/stats/stat_set.gd")
const Health := preload("res://gameplay/stats/health_state.gd")
const INK := Color("10192b")
const GOLD := Color("ffbd51")

var Content: ContentSource = ContentSource.prototype()
var presentation_enabled := true
var stat_sources: DefenderStatSources
var stats: StatSet
var health: Health
var hp: int:
	get: return health.current
var xp := 0
var flash_until := 0
var swing_ready := 1
var weapon := Content.weapon
var ground: Ground
var aim := Vector2.RIGHT
var facing := 1


func configure_stats(play_mode: String) -> void:
	if stat_sources:
		health.shutdown()
		stat_sources.shutdown()
	stat_sources = DefenderStatSources.new(Content.config.starting_lineup[0].defender_id, Content.defender, play_mode)
	stats = stat_sources.stats
	health = Health.new(stats)


func shutdown_stats() -> void:
	if health:
		health.shutdown()
	if stat_sources:
		stat_sources.shutdown()


func _ready() -> void:
	if not stats:
		configure_stats(Content.config.play_mode)
	ground = Ground.new(self, "defender_1", Content.defender.sprite, Content.spawn_rect.size)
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
	var label_x := clampf(position.x, 20, Content.bounds.end.x - 20) - position.x
	draw_rect(Rect2(label_x - 20, label_y - 15, 40, 19), INK)
	draw_string(ThemeDB.fallback_font, Vector2(label_x - 16, label_y), Content.defender.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 32, 14)
	# Keep the arrow visible even when the aim ray points out of the arena.
	var tip := position + aim * 32
	var inset := tip.clamp(Vector2.ONE, Vector2(Content.bounds.end) - Vector2.ONE) - tip
	draw_set_transform(inset, aim.angle())
	draw_colored_polygon(PackedVector2Array([Vector2(16,-8), Vector2(32,0), Vector2(16,8)]), INK)
	draw_colored_polygon(PackedVector2Array([Vector2(18,-5), Vector2(28,0), Vector2(18,5)]), GOLD)


func _exit_tree() -> void:
	shutdown_stats()
