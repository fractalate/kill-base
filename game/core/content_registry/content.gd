extends RefCounted

# A resolved view belongs to one run. No selected map/Defender is process-global.
const MeleeWeapon := preload("res://gameplay/equipment/melee_weapon.gd")
const Definition := preload("res://core/content_registry/definition.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const Config := preload("res://core/session/run_config.gd")
const ENTRY_DISTANCE := preload("res://gameplay/navigation/entry_geometry.gd").ENTRY_DISTANCE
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
var core_site: Rect2
var walls: Array[Rect2] = []
var turrets: Array[Rect2] = []
var placements: Array[Dictionary] = []
var spawn_rect: Rect2
var foundation_size: Vector2
var foundations: Array[Dictionary] = []
var placement_definitions := {}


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
	if result is Catalog.Equipment:
		result.maximum_level = result.data.maximum_level
		result.steps.assign(result.data.steps.duplicate(true))
	if result is MeleeWeapon:
		result.sprite = result.data.sprite
	return result


func _build_layout(layout: Dictionary) -> void:
	var ground: Dictionary = layout.layout
	tile = ground.tile
	bounds = ground.bounds
	grid = bounds.size / tile
	entries = ground.entry
	waves = layout.waves
	spawn_rect = Rect2(ground.spawn, defender.size)
	foundation_size = buildings.foundation.size
	for authored in ground.foundations:
		var building := data(authored.building_id)
		foundations.append({"id": authored.id, "rect": authored.rect, "sprite": building.sprite})
	for authored in ground.placements:
		var building := data(authored.building_id)
		building.definition_id = authored.building_id
		var rect: Rect2 = authored.rect
		placement_definitions[rect] = building
		var sprite: String = building.sprite
		match authored.role:
			"core": core_site = rect
			"wall":
				walls.append(rect)
				if authored.vertical:
					sprite = building.vertical
			"turret": turrets.append(rect)
		placements.append({"id": authored.id, "rect": rect, "sprite": sprite})


func roof_positions() -> Array:
	return foundations.map(func(entry): return entry.rect.position)


func durability(rect: Rect2) -> int:
	return placement_definitions[rect].hp


func building_at(rect: Rect2) -> Dictionary:
	return placement_definitions[rect]
