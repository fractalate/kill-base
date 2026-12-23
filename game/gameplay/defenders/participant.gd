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
var weapon: Resource
var stat_sources: Sources
var stats: Sources.StatSet
var health: Health
var connected := true
var xp := 0.0
var aim := Vector2.RIGHT
var facing := 1
var flash_until := 0
var swing_ready := 1
var last_position := Vector2.ZERO
var movement := Vector2.ZERO
var direction := Vector2.ZERO
var repair_held := false
var repair_target := Rect2()
var repair_ticks := 0
var repair_origin := Vector2.INF
var site_blocked := false
var last_sample_tick := -1
var _actor: WeakRef
var actor: CharacterBody2D:
	get: return _actor.get_ref() if _actor else null
var active: bool:
	get: return connected and actor != null and health.current > 0


func _init(entry: Dictionary, profile: Dictionary, starter: Resource, play_mode: String) -> void:
	slot = entry.slot
	definition_id = entry.defender_id
	definition = profile.duplicate(true)
	weapon = starter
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
	cancel_work()


func cancel_work() -> void:
	repair_target = Rect2()
	repair_ticks = 0
	repair_origin = Vector2.INF
	site_blocked = false


func mark_disconnected() -> void:
	connected = false
	stats.freeze_permanent()
	clear_intent()


func snapshot() -> Dictionary:
	return {
		"participant_id": id.serial if id else 0, "entity_id": entity_id.serial if entity_id else 0,
		"round_number": round_number, "slot": slot, "defender_id": definition_id,
		"name": definition.name, "connected": connected, "has_actor": actor != null, "active": active,
		"position": actor.position if actor else last_position, "aim": aim, "xp": xp,
		"stats": stats.snapshot(), "health": health.snapshot(), "loadout": stat_sources.snapshot(),
		"weapon": {"id": weapon.id, "range": weapon.reach, "base_interval_ticks": weapon.interval,
			"effective_interval_ticks": stats.attack_interval_ticks(weapon.interval), "next_attack_tick": swing_ready},
		"work": {"target": repair_target, "ticks": repair_ticks, "site_blocked": site_blocked},
	}


func shutdown() -> void:
	clear_intent()
	health.shutdown()
	stat_sources.shutdown()
