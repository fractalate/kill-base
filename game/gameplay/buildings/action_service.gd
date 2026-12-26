extends "res://core/session/run_service.gd"

const Rules := preload("res://gameplay/combat/rules.gd")
const Rebuild := preload("res://gameplay/buildings/rebuild.gd")
var _context: WeakRef
var _world: WeakRef
var _participants: Array
var _wallet: RefCounted
var _combat: RefCounted
var _entities: Dictionary
var _actors: Callable
var _allowed: Callable
var _contact: Callable
var _diagnostics: Array
var _closed := false
var _choice_sequence := 0
var choice_requests: Array[Dictionary] = []


func _init(context: RefCounted, world: Node, participants: Array, wallet: RefCounted, combat: RefCounted,
		entities: Dictionary, actors: Callable, allowed: Callable, contact: Callable, diagnostics: Array) -> void:
	_context = weakref(context)
	_world = weakref(world)
	_participants = participants
	_wallet = wallet
	_combat = combat
	_entities = entities
	_actors = actors
	_allowed = allowed
	_contact = contact
	_diagnostics = diagnostics
	for participant in participants:
		participant.building_state = weakref(world.buildings)
	if context.config.play_mode == "solo":
		participants[0].stats.changed.connect(_refresh_strength)
	_refresh_strength()


func claim(run_id: int) -> bool:
	var context: RefCounted = _context.get_ref()
	return context != null and context.id == run_id and _combat.owner_run_id == run_id and super.claim(run_id)


func _available() -> bool:
	var context: RefCounted = _context.get_ref()
	return not _closed and context != null and not context.closed and not context.clock.paused and _allowed.call()


func _strength() -> float:
	var context: RefCounted = _context.get_ref()
	return _participants[0].stats.value("building_strength") if context.config.play_mode == "solo" else 1.0


func _refresh_strength() -> void:
	if _closed:
		return
	var world: Node = _world.get_ref()
	for id in world.buildings.ids():
		var record: Dictionary = world.buildings.snapshot(id)
		world.buildings.set_maximum(id, clampi(floori(record.effect.max_hp * _strength()), 1, 1000000000))
		world.structures[record.site].collision_layer = 1 if world.standing(record.site) else 0
	world.queue_redraw()


func in_reach(participant: RefCounted, id: String) -> bool:
	var world: Node = _world.get_ref()
	if _closed or world == null or not participant.active:
		return false
	var record: Dictionary = world.buildings.snapshot(id)
	if record.is_empty():
		return false
	var box: Rect2 = participant.actor.ground.footprint()
	var gap: Vector2 = (box.get_center() - record.site.get_center()).abs() - (box.size + record.site.size) / 2
	return gap.max(Vector2.ZERO).length() <= Rules.REPAIR.reach


func nearest(participant: RefCounted, damaged := false) -> String:
	if not participant.active or _closed:
		return ""
	var world: Node = _world.get_ref()
	var best := ""
	var distance := INF
	for id in world.buildings.ids():
		var record: Dictionary = world.buildings.snapshot(id)
		if (damaged and record.hp >= record.maximum) or not in_reach(participant, id):
			continue
		var box: Rect2 = participant.actor.ground.footprint()
		var gap: Vector2 = (box.get_center() - record.site.get_center()).abs() - (box.size + record.site.size) / 2
		var candidate := gap.max(Vector2.ZERO).length()
		if candidate < distance:
			distance = candidate
			best = id
	return best


func cancel() -> void:
	for participant in _participants:
		participant.cancel_work()


func advance() -> void:
	if not _available():
		cancel()
		return
	var world: Node = _world.get_ref()
	var context: RefCounted = _context.get_ref()
	var stationary_players := {}
	# Repairs commit first in starting-participant order. Upgrade completions below
	# sort by finish tick, then stable participant ID, then authored building ID.
	for participant in _participants:
		if not participant.active:
			participant.cancel_work()
			continue
		var stationary: bool = participant.direction.is_zero_approx() and participant.actor.position.is_equal_approx(participant.repair_origin)
		stationary_players[participant.id.serial] = stationary
		participant.repair_origin = participant.actor.position
		_repair(participant, stationary)
		if context.closed or _closed:
			return
		if not participant.upgrade_held:
			participant.choice_latched = false
		if not stationary or not participant.upgrade_held or participant.repair_held or nearest(participant) != participant.upgrade_building_id or not world.buildings.operational(participant.upgrade_building_id):
			participant.cancel_upgrade()
	# Release every interrupted owner before a new participant can take over.
	var owners := {}
	for participant in _participants:
		if not participant.upgrade_building_id.is_empty():
			owners[participant.upgrade_building_id] = participant.id.serial
	var finishes: Array[Dictionary] = []
	for participant in _participants:
		if not participant.active or not participant.upgrade_held or participant.repair_held or not participant.direction.is_zero_approx() or not stationary_players.get(participant.id.serial, false) or not participant.actor.position.is_equal_approx(participant.repair_origin):
			continue
		var id := nearest(participant)
		if id.is_empty():
			participant.cancel_upgrade()
			continue
		var record: Dictionary = world.buildings.snapshot(id)
		if not record.pending.is_empty():
			if not participant.choice_latched:
				request_choice(participant, id)
			participant.choice_latched = true
			continue
		if participant.choice_latched or not world.buildings.operational(id) or owners.has(id) and owners[id] != participant.id.serial:
			continue
		var step: Dictionary = world.buildings.next_upgrade(id)
		if step.is_empty():
			continue
		if participant.upgrade_building_id != id:
			participant.cancel_upgrade()
			participant.upgrade_building_id = id
			participant.upgrade_started = context.clock.tick
			owners[id] = participant.id.serial
		participant.upgrade_ticks += 1
		if participant.upgrade_ticks >= step.hold_ticks:
			finishes.append({"participant": participant, "id": id, "finish": participant.upgrade_started + step.hold_ticks - 1})
	finishes.sort_custom(func(a, b):
		if a.finish != b.finish: return a.finish < b.finish
		if a.participant.id.serial != b.participant.id.serial: return a.participant.id.serial < b.participant.id.serial
		return a.id < b.id)
	for finish in finishes:
		if not _available():
			return
		_upgrade(finish.participant, finish.id)


func _repair(participant: RefCounted, stationary: bool) -> void:
	var world: Node = _world.get_ref()
	var id := nearest(participant, true)
	if id != participant.repair_building_id:
		participant.site_blocked = false
		participant.repair_ticks = 0
		participant.repair_building_id = id
	if id.is_empty() or not stationary or not participant.repair_held or _wallet.bp < Rules.REPAIR.cost:
		participant.repair_ticks = 0
		return
	participant.repair_ticks += 1
	if participant.repair_ticks < Rules.REPAIR.interval:
		return
	participant.repair_ticks = 0
	var record: Dictionary = world.buildings.snapshot(id)
	var context: RefCounted = _context.get_ref()
	var effectiveness: float = participant.stats.value("repair_effectiveness") if context.config.play_mode == "solo" else 1.0
	var amount := mini(record.maximum - record.hp, roundi(Rules.REPAIR.hp * effectiveness))
	if amount <= 0:
		return
	var rebuilding: bool = record.lifecycle != "operational"
	var restored: int = record.hp + amount
	var accepted: bool = _wallet.commit(Rules.REPAIR.cost, func():
		if rebuilding and restored == record.maximum:
			participant.site_blocked = not Rebuild.clear_site(world, record.site, _actors.call())
			if participant.site_blocked:
				return false
		return _combat.heal(_entities[record.site], amount, rebuilding).accepted,
		{"kind": "repair", "building_id": id, "participant_id": participant.id.serial, "tick": context.clock.tick})
	if not accepted:
		return
	_diagnostics.append([context.clock.tick, "rebuild" if rebuilding else "repair", record.site, restored, _wallet.bp])
	context.emit_event(&"building_repaired", {"building_id": id, "site": record.site, "hp": restored, "bp": _wallet.bp, "rebuilding": rebuilding, "participant_id": participant.id.serial})
	if context.closed or _closed:
		return
	if rebuilding and restored == record.maximum:
		world.markers.erase(record.site)
		_contact.call()
	if restored == record.maximum:
		participant.repair_ticks = 0
		participant.repair_building_id = ""


func _upgrade(participant: RefCounted, id: String) -> void:
	var world: Node = _world.get_ref()
	var context: RefCounted = _context.get_ref()
	var step: Dictionary = world.buildings.next_upgrade(id)
	participant.cancel_upgrade()
	participant.choice_latched = true # Failure waits for release before retrying.
	if step.is_empty() or not participant.active or not participant.upgrade_held or not participant.direction.is_zero_approx() or not participant.actor.position.is_equal_approx(participant.repair_origin) or not world.buildings.operational(id) or not in_reach(participant, id):
		return
	var success: bool = _wallet.commit(step.cost, func():
		world.buildings.apply_upgrade(id, step)
		_refresh_strength()
		return true, {"kind": "upgrade", "building_id": id, "participant_id": participant.id.serial, "tick": context.clock.tick})
	context.emit_event(&"building_upgrade_finished", {"building_id": id, "participant_id": participant.id.serial, "accepted": success, "bp": _wallet.bp})
	if not context.closed and not _closed and success and not world.buildings.snapshot(id).pending.is_empty():
		request_choice(participant, id)


func request_choice(participant: RefCounted, id: String) -> bool:
	if not can_choose(participant, id):
		return false
	_choice_sequence += 1
	choice_requests = choice_requests.filter(func(request): return request.participant_id != participant.id.serial)
	choice_requests.append({"sequence": _choice_sequence, "participant_id": participant.id.serial, "building_id": id})
	return true


func can_choose(participant: RefCounted, id: String) -> bool:
	if not _available() or not in_reach(participant, id) or not participant.direction.is_zero_approx() or not participant.actor.position.is_equal_approx(participant.repair_origin):
		return false
	return not _world.get_ref().buildings.snapshot(id).pending.is_empty()


func execute(command: Command) -> Result:
	if command.operation != &"choose" or command.payload.size() != 3 or not command.payload.get("building_id") is String or not command.payload.get("path") is String or not command.payload.get("level") is int:
		return Result.new(false, &"invalid_choice")
	var participant: RefCounted
	for candidate in _participants:
		if candidate.id.same(command.participant_id):
			participant = candidate
	var id: String = command.payload.building_id
	if participant == null or not can_choose(participant, id):
		return Result.new(false, &"choice_unavailable")
	var world: Node = _world.get_ref()
	var record: Dictionary = world.buildings.snapshot(id)
	if record.level != command.payload.level or not world.buildings.choose(id, command.payload.path):
		return Result.new(false, &"stale_choice")
	_refresh_strength()
	_context.get_ref().emit_event(&"building_specialized", {"building_id": id, "path": command.payload.path, "level": record.level, "participant_id": participant.id.serial})
	return Result.new(true, &"accepted")


func attack_sources() -> Array:
	var sources: Array = []
	var world: Node = _world.get_ref()
	if _closed or world == null:
		return sources
	for id in world.buildings.ids():
		var record: Dictionary = world.buildings.snapshot(id)
		if not world.buildings.operational(id) or "attack" not in record.effect.functions or record.effect.gun.is_empty():
			continue
		var stats: Dictionary = record.definition.stats.duplicate(true)
		stats.power *= _strength()
		stats.mind *= _strength()
		sources.append({"id": id, "site": record.site, "gun": record.effect.gun.duplicate(true),
			"stats": stats, "entity": _entities[record.site]})
	return sources


func upgrade_holds() -> Array[Dictionary]:
	var holds: Array[Dictionary] = []
	if _closed:
		return holds
	var world: Node = _world.get_ref()
	for participant in _participants:
		var id: String = participant.upgrade_building_id
		if not participant.active or id.is_empty() or participant.upgrade_ticks <= 0:
			continue
		var step: Dictionary = world.buildings.next_upgrade(id)
		if not step.is_empty():
			holds.append({"building_id": id, "participant_number": participant.round_number,
				"site": world.buildings.snapshot(id).site, "ticks": participant.upgrade_ticks,
				"total_ticks": step.hold_ticks})
	return holds


func read_model() -> Dictionary:
	var world: Node = _world.get_ref()
	if _closed or world == null:
		return {}
	var records := {}
	for id in world.buildings.ids():
		records[id] = world.buildings.snapshot(id)
	return {"buildings": records, "upgrade_holds": upgrade_holds(), "choice_requests": choice_requests.duplicate(true), "transactions": _wallet.transactions.duplicate(true)}


func shutdown() -> void:
	if _closed:
		return
	_closed = true
	if _participants[0].stats.changed.is_connected(_refresh_strength):
		_participants[0].stats.changed.disconnect(_refresh_strength)
	cancel()
	_participants = []
	choice_requests.clear()
	_actors = Callable()
	_allowed = Callable()
	_contact = Callable()
