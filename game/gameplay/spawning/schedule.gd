extends RefCounted

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
const TARGET_RULES := ["nearby_defender", "defender", "core", "building", "wall",
	"turret", "attacking_building", "nearby_rebuild", "rebuild"]


var waves: Array = Content.waves
var spawned: Array[int] = []
var valid := false


func prepare(world: Node) -> String:
	spawned.resize(waves.size())
	var error := schedule_error(waves, Content.enemies, Content.entries)
	if error.is_empty():
		for wave in waves:
			var variant: Dictionary = Content.enemies[wave.enemy]
			var start: Vector2 = Content.entries[wave.lane].start
			error = world.entry_error(wave.lane, variant, start, [variant.sprite])
			if not error.is_empty():
				break
	valid = error.is_empty()
	return error


func dispatch(ticks: int, rng: RandomNumberGenerator, world: Node, emit_entry: Callable) -> void:
	if not valid:
		return
	for i in waves.size():
		var wave: Dictionary = waves[i]
		while spawned[i] < wave.count and ticks >= wave.tick + spawned[i] * wave.spacing:
			spawned[i] += 1
			var lane: String = wave.lane
			var variant: Dictionary = Content.enemies[wave.enemy]
			var approach: Dictionary = Content.entries[lane]
			var offset: Vector2 = approach.direction.orthogonal() * rng.randi_range(-12, 12)
			var spawn: Vector2 = approach.start + offset
			if not world.entry_error(lane, variant, spawn, [variant.sprite]).is_empty():
				spawn = approach.start
			var error: String = emit_entry.call(lane, variant, spawn, false)
			if not error.is_empty():
				push_warning(error)


static func schedule_error(entries: Array, enemies: Dictionary = {}, lanes: Dictionary = {}) -> String:
	if enemies.is_empty():
		enemies = ContentSource.prototype().enemies
	if lanes.is_empty():
		lanes = ContentSource.prototype().entries
	for key in enemies:
		var enemy: Dictionary = enemies[key]
		if key != enemy.id or enemy.id.is_empty() or enemy.speed <= 0 or enemy.hp <= 0:
			return "%s: invalid identity, speed or HP" % key
		for field in ["priorities", "after_core"]:
			var rules: Variant = enemy.get(field, enemy.get("priorities"))
			if not rules is Array or rules.is_empty():
				return "%s: missing %s" % [key, field]
			for rule in rules:
				if not rule in TARGET_RULES:
					return "%s: unknown target %s" % [key, rule]
		if enemy.size.x <= 0 or enemy.size.y <= 0 or enemy.sprite.is_empty():
			return "%s: invalid footprint or sprite key" % key
		if enemy.contact_interval <= 0 or enemy.melee_interval <= 0:
			return "%s: invalid attack interval" % key
	var previous := 0
	for i in entries.size():
		var prefix := "wave %d: " % i
		if not (entries[i] is Dictionary):
			return prefix + "invalid entry"
		var entry: Dictionary = entries[i]
		if not (entry.get("enemy") is String) or not enemies.has(entry.enemy):
			return prefix + "unknown enemy"
		if not lanes.has(entry.get("lane")):
			return prefix + "unknown lane"
		if not (entry.get("tick") is int) or entry.tick < previous:
			return prefix + "negative or out-of-order tick"
		for key in ["count", "spacing"]:
			if not (entry.get(key) is int) or entry[key] <= 0:
				return prefix + "invalid " + key
		previous = entry.tick
	return ""
