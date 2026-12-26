extends RefCounted

# One starting entrant's nonphysical lifetime. The run retains this after its actor exits.
const Ids := preload("res://core/session/ids.gd")
const Sources := preload("res://gameplay/stats/defender_stat_sources.gd")
const Health := preload("res://gameplay/stats/health_state.gd")
var status_target: RefCounted
var id: Ids.ParticipantId
var entity_id: Ids.EntityId
var round_number: int
var slot: String
var definition_id: String
var definition: Dictionary
var loadouts: WeakRef
var weapon: Resource:
	get:
		if stats.closed:
			return null
		var owner: RefCounted = loadouts.get_ref() if loadouts else null
		return owner.starter_weapon(id) if owner else null
var stat_sources: Sources
var stats: Sources.StatSet
var health: Health
var connected := true
var xp := 0.0
var aim := Vector2.RIGHT
var facing := 1
var flash_until := 0
var initial_swing_ready := 1
var weapon_runtime: WeakRef
var swing_ready: int:
	get:
		var runtime: RefCounted = weapon_runtime.get_ref() if weapon_runtime else null
		return runtime.deadline(self) if runtime else initial_swing_ready
	set(value):
		var runtime: RefCounted = weapon_runtime.get_ref() if weapon_runtime else null
		if runtime:
			runtime.set_deadline(self, value)
		else:
			initial_swing_ready = value
var last_position := Vector2.ZERO
var movement := Vector2.ZERO
var direction := Vector2.ZERO
var repair_held := false
var building_state: WeakRef
var repair_building_id := ""
var repair_target: Rect2:
	get:
		var state: RefCounted = building_state.get_ref() if building_state else null
		return state.snapshot(repair_building_id).get("site", Rect2()) if state else Rect2()
	set(value):
		var state: RefCounted = building_state.get_ref() if building_state else null
		repair_building_id = state.id_at(value) if state else ""
var upgrade_held := false
var upgrade_building_id := ""
var upgrade_ticks := 0
var upgrade_started := 0
var choice_latched := false
var repair_ticks := 0
var repair_origin := Vector2.INF
var site_blocked := false
var last_sample_tick := -1
var last_control_tick := -1
var _actor: WeakRef
var actor: CharacterBody2D:
	get: return _actor.get_ref() if _actor else null
var active: bool:
	get: return connected and actor != null and health.current > 0


func loadout_snapshot() -> Dictionary:
	var result := stat_sources.snapshot()
	var owner: RefCounted = loadouts.get_ref() if loadouts else null
	if owner:
		result.merge(owner.snapshot(id))
	return result


func _init(entry: Dictionary, profile: Dictionary, play_mode: String) -> void:
	slot = entry.slot
	definition_id = entry.defender_id
	definition = profile.duplicate(true)
	stat_sources = Sources.new(definition_id, definition, play_mode)
	stats = stat_sources.stats
	health = Health.new(stats)


func attach(body: CharacterBody2D) -> void:
	assert(actor == null)
	_actor = weakref(body)


func detach() -> void:
	if actor:
		last_position = actor.position
	_actor = null
	entity_id = null
	clear_intent()


func clear_intent() -> void:
	direction = Vector2.ZERO
	movement = Vector2.ZERO
	repair_held = false
	upgrade_held = false
	if actor:
		actor.velocity = Vector2.ZERO
	cancel_work()


func cancel_work() -> void:
	repair_building_id = ""
	cancel_upgrade()
	choice_latched = false
	repair_ticks = 0
	repair_origin = Vector2.INF
	site_blocked = false


func cancel_upgrade() -> void:
	upgrade_building_id = ""
	upgrade_ticks = 0
	upgrade_started = 0


func mark_disconnected() -> void:
	connected = false
	stats.freeze_permanent()
	clear_intent()


func snapshot() -> Dictionary:
	var current_weapon: Resource = weapon
	return {
		"participant_id": id.serial if id else 0, "entity_id": entity_id.serial if entity_id else 0,
		"round_number": round_number, "slot": slot, "defender_id": definition_id,
		"name": definition.name, "connected": connected, "has_actor": actor != null, "active": active,
		"position": actor.position if actor else last_position, "aim": aim, "xp": xp,
		"stats": stats.snapshot(), "health": health.snapshot(), "loadout": loadout_snapshot(),
		"weapon": {"id": current_weapon.id, "range": current_weapon.reach, "base_interval_ticks": current_weapon.interval,
			"effective_interval_ticks": stats.attack_interval_ticks(current_weapon.interval), "next_attack_tick": swing_ready} if current_weapon else {},
		"work": {"building_id": repair_building_id, "target": repair_target, "ticks": repair_ticks, "site_blocked": site_blocked,
			"upgrade_building_id": upgrade_building_id, "upgrade_ticks": upgrade_ticks},
	}


func shutdown() -> void:
	clear_intent()
	health.shutdown()
	stat_sources.shutdown()
