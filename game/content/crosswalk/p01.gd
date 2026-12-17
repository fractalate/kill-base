extends RefCounted

const BUILD := "P01.14"
const SEED := 1042
const TILE := 16
const GRID := Vector2i(80, 45)
const BOUNDS := Rect2i(Vector2i.ZERO, GRID * TILE)
const CENTER := Vector2i(640, 360)
const LANES := {
	"north": Vector2i(CENTER.x, 0), "south": Vector2i(CENTER.x, BOUNDS.end.y - 1),
	"west": Vector2i(0, CENTER.y), "east": Vector2i(BOUNDS.end.x - 1, CENTER.y),
}
# The footprint crosses only its designated boundary. P03 steps through 32 pixels.
const ENTRY_DISTANCE := 32
const ENTRY := {
	"west": {"start": Vector2(-16, 360), "direction": Vector2.RIGHT},
	"east": {"start": Vector2(1296, 360), "direction": Vector2.LEFT},
	"north": {"start": Vector2(640, -16), "direction": Vector2.DOWN},
	"south": {"start": Vector2(640, 736), "direction": Vector2.UP},
}
const CORE := Rect2i(CENTER - Vector2i(32, 20), Vector2i(64, 40))
const WALLS := [
	Rect2i(616, 258, 48, 12), Rect2i(616, 450, 48, 12),
	Rect2i(490, 336, 12, 48), Rect2i(778, 336, 12, 48),
]
const TURRETS := [Rect2i(532, 284, 24, 24), Rect2i(724, 412, 24, 24)]
const NAO := Rect2i(564, 396, 24, 24)
const BASE := [
	{"id": "core", "rect": CORE, "sprite": "buildings/core"},
	{"id": "north_wall", "rect": WALLS[0], "sprite": "buildings/barricade"},
	{"id": "south_wall", "rect": WALLS[1], "sprite": "buildings/barricade"},
	{"id": "west_wall", "rect": WALLS[2], "sprite": "buildings/barricade_vertical"},
	{"id": "east_wall", "rect": WALLS[3], "sprite": "buildings/barricade_vertical"},
	{"id": "west_turret", "rect": TURRETS[0], "sprite": "buildings/turret"},
	{"id": "east_turret", "rect": TURRETS[1], "sprite": "buildings/turret"},
]
const MOVE_SPEED := 192.0
const ROOF_SIZE := Vector2i(168, 144)


static func roof_positions() -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	for x in [112, 296, 816, 1000]:
		for y in [64, 504]:
			positions.append(Vector2i(x, y))
	return positions


# P01 tuning. Durations and arrival times are in physics ticks.
const NAO_HP := 100
const IMMUNITY := 30
const WARNING_GAP := 48.0 # Maximum separation between hitboxes in pixels.
const NAGINATA := {"reach": 52.0, "arc": 120.0, "damage": 30, "interval": 42}
const TURRET_GUN := {"reach": 244.0, "damage": 15, "interval": 94}
const BREACH_WALL := WALLS[2]
const DAMAGED_WALL := WALLS[1]
const STARTING_WALL_HP := 36
const REPAIR := {"reach": 16.0, "interval": 24, "hp": 6, "cost": 1}
const PICKUP_REACH := 33.0
const TARGET_RULES := ["nearby_defender", "defender", "core", "building", "wall",
	"turret", "attacking_building", "nearby_rebuild", "rebuild"]
const RUNNER := {
	"id": "runner", "sprite": "enemies/runner", "size": Vector2(16, 16),
	"priorities": ["nearby_defender", "nearby_rebuild", "core"],
	"after_core": ["defender"],
	"speed": 82.0, "hp": 30, "notice": 96.0,
	"xp": 5, "bp": 2,
	"contact": 10, "contact_interval": 72,
	"melee": 12, "melee_interval": 60,
}
# Each variant supplies its own geometry, sprite and tuning regardless of rank.
const ENEMIES := {"runner": RUNNER}
# Spawn six ticks before the intended visible arrivals at ticks 60 and 90.
const WAVES := [
	{"tick": 54, "lane": "west", "enemy": "runner", "count": 10, "spacing": 216},
	{"tick": 84, "lane": "east", "enemy": "runner", "count": 51, "spacing": 216},
	# Overwhelm the west turret once, then leave time to cross and rebuild.
	{"tick": 2214, "lane": "west", "enemy": "runner", "count": 5, "spacing": 45},
	{"tick": 3600, "lane": "west", "enemy": "runner", "count": 34, "spacing": 216},
]


static func durability(rect: Rect2i) -> int:
	if rect == CORE:
		return 240
	return 72 if rect in WALLS else 96


static func schedule_error(entries: Array, enemies := ENEMIES) -> String:
	for key in enemies:
		var enemy: Dictionary = enemies[key]
		if key != enemy.id or enemy.id.is_empty() or enemy.speed <= 0 or enemy.hp <= 0:
			return "P01 %s: invalid identity, speed or HP" % key
		for field in ["priorities", "after_core"]:
			var rules: Variant = enemy.get(field, enemy.get("priorities"))
			if not rules is Array or rules.is_empty():
				return "P01 %s: missing %s" % [key, field]
			for rule in rules:
				if not rule in TARGET_RULES:
					return "P01 %s: unknown target %s" % [key, rule]
		if enemy.size.x <= 0 or enemy.size.y <= 0 or enemy.sprite.is_empty():
			return "P01 %s: invalid footprint or sprite key" % key
		if enemy.contact_interval <= 0 or enemy.melee_interval <= 0:
			return "P01 %s: invalid attack interval" % key
	var previous := 0
	for i in entries.size():
		var prefix := "P01 wave %d: " % i
		if not (entries[i] is Dictionary):
			return prefix + "invalid entry"
		var entry: Dictionary = entries[i]
		if not (entry.get("enemy") is String) or not enemies.has(entry.enemy):
			return prefix + "unknown enemy"
		if not ENTRY.has(entry.get("lane")):
			return prefix + "unknown lane"
		if not (entry.get("tick") is int) or entry.tick < previous:
			return prefix + "negative or out-of-order tick"
		for key in ["count", "spacing"]:
			if not (entry.get(key) is int) or entry[key] <= 0:
				return prefix + "invalid " + key
		previous = entry.tick
	return ""
