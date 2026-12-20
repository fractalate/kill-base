extends RefCounted

# A resolved view belongs to one run. No selected map/Defender is process-global.
const MeleeWeapon := preload("res://gameplay/equipment/melee_weapon.gd")
const Definition := preload("res://core/content_registry/definition.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Config := preload("res://core/session/run_config.gd")
const ENTRY_DISTANCE := 32
static var _catalog: Catalog
var config: Config
var _records := {}
var frames: Dictionary
var setting: Definition
var arena: Definition
var defender: Dictionary
var weapon: MeleeWeapon
var buildings := {}
var enemies := {}
var default_enemy: Dictionary
var waves: Array
var entries: Dictionary
var tile: int
var grid: Vector2i
var bounds: Rect2i
var core_site: Rect2i
var walls: Array[Rect2i] = []
var turrets: Array[Rect2i] = []
var placements: Array[Dictionary] = []
var spawn_rect: Rect2i
var foundation_size: Vector2i


static func catalog() -> Catalog:
	if _catalog == null:
		_catalog = Catalog.new()
	return _catalog


static func prototype():
	var frozen := catalog().default_configuration()
	return load("res://core/content_registry/content.gd").new(frozen) if frozen else null


func _init(frozen: Config) -> void:
	assert(frozen != null, str(catalog().startup_errors()))
	config = Config.new(frozen.snapshot())
	var content: Dictionary = config.snapshot().resolved_content
	_records = content.records
	frames = content.frames
	var values := config.snapshot()
	setting = definition(values.setting_id)
	arena = definition(values.map_id)
	defender = data(values.starting_lineup[0].defender_id)
	weapon = definition(defender.weapon) as MeleeWeapon
	for role in setting.data.buildings:
		buildings[role] = data(setting.data.buildings[role])
	for enemy_id in values.eligible_content.enemies:
		var enemy := data(enemy_id)
		enemies[enemy.id] = enemy
	default_enemy = enemies[setting.data.default_enemy]
	_build_layout(arena.data)


func data(id: String) -> Dictionary:
	return _records.get(id, {}).get("data", {}).duplicate(true)


func definition(id: String) -> Definition:
	var record: Dictionary = _records[id]
	var result: Definition = load(record.script).new()
	result.id = id
	result.kind = record.kind
	result.data = data(id)
	if result is MeleeWeapon:
		for field in ["sprite", "reach", "arc", "damage", "interval"]:
			result.set(field, result.data[field])
	return result


func _build_layout(layout: Dictionary) -> void:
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


func roof_positions() -> Array:
	return arena.data.foundations


func durability(rect: Rect2i) -> int:
	if rect == core_site:
		return buildings.core.hp
	return buildings.wall.hp if rect in walls else buildings.turret.hp
