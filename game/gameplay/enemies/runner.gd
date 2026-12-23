extends CharacterBody2D

const Rules := preload("res://gameplay/combat/rules.gd")
const Stats := preload("res://gameplay/stats/stat_set.gd")
const Health := preload("res://gameplay/stats/health_state.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
const Ground := preload("res://gameplay/navigation/ground.gd")
const CONTACT_MARGIN := 0.2

var Content: ContentSource = ContentSource.prototype()

var entry_id := ""
var entry_direction := Vector2.ZERO
var entry_boundaries: Array[StaticBody2D] = []
var entry_boundary: StaticBody2D
var manual_entry := false
var revealed := false
var status_target: RefCounted
var status_entity: RefCounted
var serial: int
var definition: Dictionary
var ground: Ground
var stats: Stats
var health: Health
var hp: int:
	get: return health.current
var contact_ready := {} # Entity serial -> next allowed touch; no shared Defender immunity.
var melee_ready := 0
var building_target := Rect2()
var obstacle := Rect2()
var facing := 1
var destination := Vector2.INF
var pushed_contacts := {} # Participant serials touched before crowd displacement this tick.
var pursuing := false
var waypoint := Vector2.INF


func _init(variant: Dictionary = {}) -> void:
	definition = variant if not variant.is_empty() else Content.default_enemy


func _ready() -> void:
	stats = Stats.new(definition.stats, Content.config.play_mode)
	health = Health.new(stats)
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 7
	ground = Ground.new(self, "enemy_%d" % serial, definition.sprite, definition.size,
			definition.get("hitbox", Rect2()))


func begin_entry(world: Node2D, id: String, stepped: bool, generated: Dictionary = {}) -> void:
	Content = world.Content
	entry_id = id
	manual_entry = stepped
	var approach: Dictionary = generated if not generated.is_empty() else Content.entries[id]
	entry_direction = approach.direction.normalized()
	facing = -1 if entry_direction.x < 0 else 1
	waypoint = preload("res://gameplay/navigation/entry_geometry.gd").ingress(position, entry_direction, definition.size, Content.bounds).goal
	var footprint := Rect2(position - Vector2(definition.size) / 2, definition.size)
	var bounds := Rect2(Content.bounds)
	var outside := {"west": footprint.position.x < bounds.position.x,
		"east": footprint.end.x > bounds.end.x,
		"north": footprint.position.y < bounds.position.y,
		"south": footprint.end.y > bounds.end.y}
	for edge in outside:
		if outside[edge]:
			entry_boundaries.append(world.boundaries[edge])
			add_collision_exception_with(world.boundaries[edge])
	entry_boundary = entry_boundaries[0] if not entry_boundaries.is_empty() else null


func advance_entry(distance: float) -> void:
	var goal := position + entry_direction * distance
	var hit := move_and_collide(entry_direction * distance, false, 0.0)
	# Discard subpixel recovery from the restored edge on an unobstructed test step.
	if manual_entry and not hit and position.distance_to(goal) < 0.001:
		position = goal
	if entry_boundary and Rect2(Content.bounds).encloses(ground.footprint()):
		for edge in entry_boundaries:
			remove_collision_exception_with(edge)
		entry_boundaries.clear()
		entry_boundary = null


func first_visible(catalog: RefCounted) -> bool:
	# Compatibility for visual diagnostics; gameplay never queries painted pixels.
	return catalog.first_visible(self, Content.bounds)


func _matches(rule: String, rect: Rect2, standing: bool) -> bool:
	match rule:
		"core": return rect == Content.core_site
		"building": return true
		"wall": return rect in Content.walls
		"turret": return rect in Content.turrets
		"attacking_building": return standing and rect in Content.turrets
		"rebuild", "nearby_rebuild": return not standing
	return false


func select_target(world: Node2D, defender: Vector2, core_alive: bool) -> Vector2:
	pursuing = false
	building_target = Rect2()
	var priorities: Array = definition.priorities
	if not core_alive:
		priorities = definition.get("after_core", priorities)
	for rule in priorities:
		if rule == "destination":
			if destination.is_finite():
				return destination
			continue
		if rule in ["defender", "nearby_defender"]:
			if defender.is_finite() and (rule == "defender" or position.distance_to(defender) <= definition.notice):
				pursuing = true
				return defender
			continue
		var nearest := INF
		for entry in Content.placements:
			var rect: Rect2 = entry.rect
			if world.hp[rect] <= 0 or (rect == Content.core_site and not core_alive):
				continue
			if not _matches(rule, rect, world.standing(rect)):
				continue
			var distance := position.distance_to(Rect2(rect).get_center())
			if rule == "nearby_rebuild" and distance > definition.notice:
				continue
			# Authored placement order breaks ties within a priority.
			if distance < nearest:
				nearest = distance
				building_target = rect
		if building_target.has_area():
			return Rect2(building_target).get_center()
	return position


func in_melee_range(site: Rect2) -> bool:
	return ground.footprint().grow(CONTACT_MARGIN).intersects(Rect2(site), true)


func advance(world: Node2D, defender: Vector2, core_alive: bool, delta: float,
		defender_size := Vector2(24, 24)) -> void:
	obstacle = Rect2()
	if manual_entry:
		return
	if entry_boundary:
		advance_entry(stats.value("move_speed") * delta)
		return
	var target := select_target(world, defender, core_alive)
	if building_target == Content.core_site and waypoint.is_finite():
		if position.distance_to(waypoint) < 4:
			waypoint = Vector2.INF
		else:
			target = waypoint
	# A runner can stop to attack passable rubble without blocking the lane for others.
	if building_target.has_area() and not world.standing(building_target) and in_melee_range(building_target):
		target = position
	var path: PackedVector2Array = world.street_path(position, target, ground.size)
	var step := path[1] if path.size() > 1 else position
	var direction := position.direction_to(step)
	if absf(direction.x) > 0.01:
		facing = 1 if direction.x > 0 else -1
	var motion := direction * stats.value("move_speed") * delta
	# Land on turn points before sweeping the next segment.
	if (path.size() > 2 or step == target) and step.distance_to(position) < motion.length():
		motion = step - position
	var hit := move_and_collide(motion)
	if hit:
		var body := hit.get_collider()
		if body.has_meta("footprint"):
			obstacle = body.get_meta("footprint")
		else:
			# Slide past queues without walking through other runners.
			var slide := hit.get_remainder().slide(hit.get_normal())
			if body is CharacterBody2D and slide.length() < motion.length() * 0.4:
				slide = direction.orthogonal() * motion.length() * (1 if serial % 2 else -1)
			move_and_collide(slide)
	var away := position - defender
	var overlap := (ground.size + defender_size) / 2 - away.abs()
	if overlap.x > 0 and overlap.y > 0:
		var axis := Vector2.RIGHT if overlap.x < overlap.y else Vector2.DOWN
		if away.dot(axis) < 0:
			axis = -axis
		move_and_collide(axis * overlap)


func yield_to_player(movement: Vector2, defender: Vector2) -> void:
	if movement.is_zero_approx() or manual_entry or entry_boundary:
		return
	var away := position - defender
	if away.dot(movement) <= 0:
		return
	var side := movement.normalized().orthogonal()
	var offset := away.dot(side)
	if offset < 0 or (is_zero_approx(offset) and serial % 2 == 1):
		side = -side
	# Defenders ignore the runner layer. Move the runner sideways against the
	# other bodies, trying the opposite side if the queue blocks the first.
	var push := side * movement.length() * 1.5
	var hit := move_and_collide(push)
	if hit and hit.get_travel().length() < 0.1:
		move_and_collide(-push)


func touching(defender_hitbox: Rect2) -> bool:
	return ground.hitbox().grow(CONTACT_MARGIN).intersects(defender_hitbox, true)


func imminent(defender: Rect2, world: Node2D) -> bool:
	if not pursuing or obstacle.has_area():
		return false
	var box := ground.hitbox()
	var gap := ((box.get_center() - defender.get_center()).abs() - (box.size + defender.size) / 2).max(Vector2.ZERO)
	if gap.length() > Rules.WARNING_GAP:
		return false
	var path: PackedVector2Array = world.street_path(position, defender.get_center(), ground.size)
	return path.size() == 2 and path[1].is_equal_approx(defender.get_center())


func shutdown_stats() -> void:
	if health:
		health.shutdown()
	if stats:
		stats.shutdown()


func _exit_tree() -> void:
	shutdown_stats()
