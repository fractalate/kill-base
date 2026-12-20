extends "res://core/session/run_service.gd"

const Content := preload("res://core/content_registry/content.gd")
const Config := preload("res://core/session/run_config.gd")
var _run: WeakRef


func _init(run: Node) -> void:
	_run = weakref(run)


static func configuration(multiplayer_run: bool, seed_value: int) -> Config:
	# Exact installed prototype pools, never an inferred all-packs wildcard.
	var enemies := []
	for family_id in Content.setting.data.enemy_packs:
		enemies.append_array(Content.data(family_id).enemies)
	var roster_id: String = Content.setting.data.preferred_roster
	var defenders: Array = Content.data(roster_id).defenders
	var weapons := []
	for defender_id in defenders:
		var weapon_id: String = Content.data(defender_id).weapon
		if weapon_id not in weapons:
			weapons.append(weapon_id)
	return Config.new({
		"game_version": ProjectSettings.get_setting("application/config/version"),
		"setting_id": Content.setting.id, "map_id": Content.arena.id,
		"play_mode": "multiplayer" if multiplayer_run else "solo", "run_type": "stage",
		"difficulty_count": 1, "seed": seed_value,
		"starting_lineup": [{"slot": "prototype.1", "defender_id": defenders.front()}],
		"modifiers": {"allow_duplicate_defenders": false, "enemy_fire_spread_to_defenders": false},
		"eligible_content": {"rosters": [roster_id], "defenders": defenders.duplicate(),
			"weapons": weapons, "gear": [], "enemies": enemies, "buildings": Content.setting.data.buildings.values()},
	})


func execute(command: Command) -> Result:
	var run: Node = _run.get_ref() if _run else null
	if run == null:
		return Result.new(false, &"run_closed")
	if command.operation != &"move":
		return Result.new(false, &"unsupported_operation")
	if command.entity_id == null or not command.entity_id.same(run.defender_entity_id):
		return Result.new(false, &"invalid_target")
	var payload := command.payload
	if payload.size() != 1 or not payload.get("direction") is Vector2 or payload.direction.length_squared() > 1.00001:
		return Result.new(false, &"invalid_direction")
	run.player.walk(payload.direction.limit_length() * Content.defender.speed)
	return Result.new(true, &"accepted")


func read_model() -> Dictionary:
	var run: Node = _run.get_ref() if _run else null
	if run == null:
		return {}
	return {"ticks": run.ticks, "hp": run.player.hp, "xp": run.player.xp, "bp": run.team.bp, "defeated": run.defeated}


func shutdown() -> void:
	var run: Node = _run.get_ref() if _run else null
	if run != null:
		run.set_physics_process(false)
		run.set_process_input(false)
		run._clear_input()
		if Input.joy_connection_changed.is_connected(run._connection_changed):
			Input.joy_connection_changed.disconnect(run._connection_changed)
	_run = null
