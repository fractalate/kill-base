extends RefCounted

# Resolve authored definitions once at startup. Mutable state belongs to a run.
const MeleeWeapon := preload("res://gameplay/equipment/melee_weapon.gd")
const Definition := preload("res://core/content_registry/definition.gd")
const ENTRY_DISTANCE := 32
static var definitions: Dictionary[String, Definition] = {}
static var frames := {}
static var setting: Definition
static var arena: Definition
static var defender: Dictionary
static var weapon: MeleeWeapon
static var buildings := {}
static var enemies := {}
static var default_enemy: Dictionary
static var waves: Array
static var entries: Dictionary
static var tile: int
static var grid: Vector2i
static var bounds: Rect2i
static var core_site: Rect2i
static var walls: Array[Rect2i] = []
static var turrets: Array[Rect2i] = []
static var placements: Array[Dictionary] = []
static var spawn_rect: Rect2i
static var foundation_size: Vector2i


static func _collect(folder: String) -> void:
	for file in ResourceLoader.list_directory(folder):
		var path := folder.path_join(file)
		if file.ends_with("/"):
			_collect(path)
		elif file.ends_with(".tres"):
			var item := load(path) as Definition
			if not item:
				continue
			assert(not item.id.is_empty() and not definitions.has(item.id), path)
			definitions[item.id] = item
			for key in item.frames:
				assert(not frames.has(key), "Duplicate sprite: " + key)
				var frame: Array = item.frames[key]
				frames[key] = [folder.path_join(frame[0]), frame[1], frame[2] if frame.size() > 2 else Vector2.ZERO]


static func data(id: String) -> Dictionary:
	assert(definitions.has(id), "Missing content: " + id)
	return definitions[id].data


static func _static_init() -> void:
	_collect("res://packs")
	_collect("res://gameplay/pickups")
	setting = definitions[ProjectSettings.get_setting("content/setting")]
	var map_id: String = ProjectSettings.get_setting("content/map", setting.data.maps.front())
	assert(map_id in setting.data.maps, "Map does not belong to this setting: " + map_id)
	arena = definitions[map_id]
	defender = data(data(setting.data.preferred_roster).defenders.front())
	weapon = definitions[defender.weapon] as MeleeWeapon
	assert(weapon != null, "Unsupported starting weapon: " + defender.weapon)
	for key in setting.data.buildings:
		buildings[key] = data(setting.data.buildings[key])
	for family_id in setting.data.enemy_packs:
		for enemy_id in data(family_id).enemies:
			var enemy := data(enemy_id)
			assert(not enemies.has(enemy.id), "Duplicate enemy: " + enemy.id)
			enemies[enemy.id] = enemy
	default_enemy = enemies[setting.data.default_enemy]
	_build_layout(arena.data)


static func _build_layout(layout: Dictionary) -> void:
	grid = layout.grid
	tile = layout.tile
	bounds = Rect2i(Vector2i.ZERO, grid * tile)
	entries = layout.entry
	waves = layout.waves
	spawn_rect = Rect2i(layout.spawn, defender.size)
	foundation_size = buildings.foundation.size
	core_site = Rect2i(layout.core, buildings.core.size)
	placements.append({"id": "core", "rect": core_site, "sprite": buildings.core.sprite})
	for id in layout.walls:
		var wall: Array = layout.walls[id]
		var size: Vector2i = buildings.wall.size
		var rect := Rect2i(wall[0], Vector2i(size.y, size.x) if wall[1] else size)
		walls.append(rect)
		placements.append({"id": id, "rect": rect, "sprite": buildings.wall.vertical if wall[1] else buildings.wall.sprite})
	for id in layout.turrets:
		var rect := Rect2i(layout.turrets[id], buildings.turret.size)
		turrets.append(rect)
		placements.append({"id": id, "rect": rect, "sprite": buildings.turret.sprite})


static func roof_positions() -> Array:
	return arena.data.foundations


static func durability(rect: Rect2i) -> int:
	if rect == core_site:
		return buildings.core.hp
	return buildings.wall.hp if rect in walls else buildings.turret.hp
