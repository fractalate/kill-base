extends "res://core/session/run_service.gd"

const Context := preload("res://core/session/run_context.gd")
const Combat := preload("res://gameplay/combat/health_service.gd")
const Geometry := preload("res://gameplay/combat/attacks.gd")
const Pattern := preload("res://gameplay/equipment/attack_pattern.gd")
var _context: WeakRef
var _combat: Combat
var _loadouts: RefCounted
var _statuses: RefCounted
var _world: WeakRef
var _register_enemy: Callable
var _participants: Array[WeakRef] = []
var _runners: Array
var _ready := {}
var _building_ready := {}
var _attacks: Array[Dictionary] = []
var _closed := false


func _init(context: Context, combat: Combat, loadouts: RefCounted, statuses: RefCounted, participants: Array, world: Node, runners: Array, register_enemy: Callable) -> void:
	_context = weakref(context)
	_combat = combat
	_loadouts = loadouts
	_statuses = statuses
	_world = weakref(world)
	_runners = runners
	_register_enemy = register_enemy
	for participant in participants:
		_participants.append(weakref(participant))


func claim(run_id: int) -> bool:
	var context: Context = _context.get_ref()
	if context == null or context.closed or context.id != run_id or _closed or _combat.owner_run_id != run_id or _loadouts.owner_run_id != run_id or _statuses.owner_run_id != run_id:
		return false
	for reference in _participants:
		var participant: RefCounted = reference.get_ref()
		if participant == null or not context.has_participant(participant.id):
			return false
	if not super.claim(run_id):
		return false
	for reference in _participants:
		var participant: RefCounted = reference.get_ref()
		for item in _loadouts.weapons(participant.id):
			_ready[_key(participant, item.instance)] = participant.swing_ready if item.id == participant.definition.weapon else context.clock.tick
		participant.weapon_runtime = weakref(self)
	return true


func _key(participant: RefCounted, instance: int) -> String:
	return "%d:%d" % [participant.id.serial, instance]


func deadline(participant: RefCounted) -> int:
	for item in _loadouts.weapons(participant.id):
		if item.id == participant.definition.weapon:
			return _ready.get(_key(participant, item.instance), participant.initial_swing_ready)
	return participant.initial_swing_ready


func set_deadline(participant: RefCounted, tick: int) -> void:
	for item in _loadouts.weapons(participant.id):
		if item.id == participant.definition.weapon:
			_ready[_key(participant, item.instance)] = tick
			return
	participant.initial_swing_ready = tick


func _create(participant: RefCounted, item: Dictionary, tick: int, origin: Vector2, aim: Vector2, stats: Dictionary, sample := -1.0, ancestry: Array = []) -> Dictionary:
	var packet := _combat.form_attack(participant.entity_id, participant.id, item.step.weapon.damage, item.step.weapon.critical_chance, stats, sample, ancestry)
	if packet == null:
		return {}
	var pattern := Pattern.normalized(item.step.weapon.get("pattern", {}))
	return _record(packet, item, tick, origin, aim, weakref(participant), participant.id.serial,
		participant.definition.name.to_lower(), pattern, true)


func _record(packet: RefCounted, item: Dictionary, tick: int, origin: Vector2, aim: Vector2,
		participant: WeakRef, participant_id: int, source: String, pattern: Dictionary, follow: bool) -> Dictionary:
	var record := {"packet": packet, "participant": participant, "participant_id": participant_id, "source": source,
		"item": item.duplicate(true), "started": tick, "origin": origin, "aim": aim, "pattern": pattern,
		"hit": {}, "phase": 0.0, "done": false, "projectiles": [], "announced": false, "last_advanced": -1, "follow_source": follow}
	if pattern.kind == "projectile":
		for angle in pattern.angles:
			record.projectiles.append({"position": origin, "direction": aim.rotated(deg_to_rad(angle)), "remaining": pattern.pierce, "done": false, "hit": {}})
	_attacks.append(record)
	return record


func building_deadline(id: String) -> int:
	return _building_ready.get(id, 0)


func set_building_deadline(id: String, tick: int) -> void:
	_building_ready[id] = tick


# Buildings use the same immutable packet, prepare-hit, target registry and retirement
# as equipment. Their authored gun is an instant nearest-target attack, without a loadout.
func form_building_hits(tick: int, sources: Array) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or context.clock.paused:
		return hits
	for source in sources:
		if not _world.get_ref().buildings.operational(source.id):
			continue
		if tick < building_deadline(source.id) or not _statuses.allows(source.status_target, "building_ability") or not _statuses.allows(source.status_target, "attack"):
			continue
		var target: CharacterBody2D = Geometry.nearest(_world.get_ref(), source.site, _runners, source.gun.reach)
		if target == null:
			continue
		var packet := _combat.form_attack(source.entity, null, source.gun.damage, source.gun.critical_chance, source.stats)
		if packet == null:
			continue
		_building_ready[source.id] = tick + source.gun.interval
		_register_enemy.call(target)
		var origin: Vector2 = source.site.get_center()
		var aim: Vector2 = origin.direction_to(target.position)
		var item := {"id": source.id, "instance": 0, "step": {"weapon": source.gun.duplicate(true)}}
		var record := _record(packet, item, tick, origin, aim, null, 0, source.id, {"kind": "targeted"}, false)
		record.done = true
		_hit(record, target, hits) # Capture the target before a fire observer can retire/free it.
		context.emit_event(&"turret_fired", {"building_id": source.id, "origin": origin, "target": target.ground.hitbox().get_center()})
		if context.closed or _closed:
			break
	return hits


func _announce(record: Dictionary) -> void:
	var context: Context = _context.get_ref()
	record.announced = true
	context.emit_event(&"weapon_swung", {"participant_id": record.participant_id, "weapon_id": record.item.id,
		"instance": record.item.instance, "attack_id": record.packet.id.serial, "aim": record.aim,
		"follow_source": record.follow_source,
		"origin": record.origin, "sprite": record.item.sprite, "reach": record.item.step.weapon.reach,
		"arc": record.item.step.weapon.arc, "pattern": record.pattern.duplicate(true)})


func form_hits(tick: int) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var context: Context = _context.get_ref()
	if _closed or context == null or context.closed or context.clock.paused:
		return hits
	var present := {}
	for reference in _participants:
		var participant: RefCounted = reference.get_ref()
		if participant == null or participant.stats.closed:
			continue
		for item in _loadouts.weapons(participant.id):
			var key := _key(participant, item.instance)
			present[key] = true
			if not _ready.has(key):
				_ready[key] = tick
			if not participant.active or tick < _ready[key] or not _statuses.allows(participant.status_target, "attack"):
				continue
			_ready[key] = tick + participant.stats.attack_interval_ticks(item.step.weapon.interval)
			_create(participant, item, tick, participant.actor.position, participant.aim, participant.stats.snapshot().values)
	for key in _ready.keys():
		if not present.has(key):
			_ready.erase(key)
			_statuses.retire_producer("weapon:" + key)
	for record in _attacks.duplicate():
		if context.closed or _closed:
			break
		if record.done or tick < record.started or record.last_advanced == tick:
			continue
		record.last_advanced = tick
		if not record.announced:
			_announce(record)
			if context.closed or _closed:
				break
		match record.pattern.kind:
			"sweep": _sweep(record, tick, hits)
			"projectile": _projectile(record, tick, hits)
			"area": _area(record, tick, hits)
	return hits


func _eligible_enemies() -> Array:
	var result: Array = []
	for actor in _runners.duplicate():
		if is_instance_valid(actor) and actor.hp > 0 and actor.is_inside_tree():
			_register_enemy.call(actor)
			result.append(actor)
	return result


func _hit(record: Dictionary, actor: CharacterBody2D, hits: Array[Dictionary], registry: Variant = null) -> bool:
	var seen: Dictionary = record.hit if registry == null else registry
	if seen.has(actor.status_entity.serial):
		return false
	var request := _combat.prepare_hit(record.packet, actor.status_entity)
	if request == null:
		return false
	seen[actor.status_entity.serial] = true
	record.hit[actor.status_entity.serial] = true # Unique-target summary across a burst.
	hits.append({"kind": "enemy", "target": actor.status_entity, "serial": actor.serial,
		"participant_id": record.participant_id, "source": record.source,
		"attack": record.packet, "request": request, "weapon_owned": true,
		"effect_rules": record.item.step.weapon.get("effects", []), "effect_target": actor.status_target,
		"effect_key": "weapon:%d:%d" % [record.participant_id, record.item.instance] if record.follow_source else "building:" + record.source,
		"effect_kind": "attack" if record.follow_source else "building"})
	return true


func _sweep(record: Dictionary, tick: int, hits: Array[Dictionary]) -> void:
	var participant: RefCounted = record.participant.get_ref() if record.participant else null
	if record.follow_source and (participant == null or not participant.active or not _statuses.allows(participant.status_target, "attack")):
		record.done = true
		return
	var origin: Vector2 = participant.actor.position if record.follow_source else record.origin
	var next := clampf(float(tick - record.started + 1) / record.pattern.duration_ticks, 0.0, 1.0)
	if next <= record.phase:
		return
	var weapon: Dictionary = record.item.step.weapon
	var segment: float = weapon.arc * (next - record.phase)
	var middle: float = -weapon.arc / 2.0 + weapon.arc * (record.phase + next) / 2.0
	for actor in _eligible_enemies():
		for angle in record.pattern.angles:
			if Geometry.swept(_world.get_ref(), origin, record.aim.rotated(deg_to_rad(middle + angle)), actor.ground.hitbox(), {"reach": weapon.reach, "arc": segment}):
				_hit(record, actor, hits)
	record.origin = origin
	record.phase = next
	record.done = next >= 1.0


func _projectile(record: Dictionary, tick: int, hits: Array[Dictionary]) -> void:
	if tick - record.started >= record.pattern.lifetime_ticks:
		record.done = true
		return
	for projectile in record.projectiles:
		if projectile.done:
			continue
		var start: Vector2 = projectile.position
		var end: Vector2 = start + projectile.direction * record.pattern.speed / 60.0
		var blocked := Geometry.cover_fraction(_world.get_ref(), start, end)
		var contacts: Array[Dictionary] = []
		for actor in _eligible_enemies():
			var fraction := Geometry.segment_fraction(start, end, actor.ground.hitbox())
			if fraction <= 1.0 and fraction < blocked and not projectile.hit.has(actor.status_entity.serial):
				contacts.append({"actor": actor, "fraction": fraction, "id": actor.status_entity.serial})
		contacts.sort_custom(func(a, b): return a.id < b.id if a.fraction == b.fraction else a.fraction < b.fraction)
		for contact in contacts:
			if _hit(record, contact.actor, hits, projectile.hit):
				projectile.remaining -= 1
				if projectile.remaining == 0:
					projectile.done = true
					projectile.position = start.lerp(end, contact.fraction)
					break
		if not projectile.done:
			projectile.position = start.lerp(end, blocked) if blocked <= 1.0 else end
			projectile.done = blocked <= 1.0
	record.done = record.projectiles.all(func(projectile): return projectile.done)


func _area(record: Dictionary, tick: int, hits: Array[Dictionary]) -> void:
	if tick - record.started < record.pattern.delay_ticks:
		return
	for actor in _eligible_enemies():
		var box: Rect2 = actor.ground.hitbox()
		if record.origin.distance_squared_to(record.origin.clamp(box.position, box.end)) <= record.pattern.radius * record.pattern.radius:
			_hit(record, actor, hits)
	record.done = true


func finish_tick() -> void:
	var context: Context = _context.get_ref()
	for record in _attacks.duplicate():
		if not record.done:
			continue
		_attacks.erase(record) # Retire before callbacks; echoes can add distinct records.
		var values: Dictionary = record.packet.snapshot()
		values.attribution.erase("run_id") # The semantic envelope supplies the scope.
		_combat.retire_attack(record.packet)
		if not _closed and context != null and not context.closed:
			context.emit_event(&"attack_completed", {"participant_id": record.participant_id, "source_id": record.packet.source.serial,
				"attack_id": record.packet.id.serial, "origin": record.origin, "aim": record.aim,
				"item": record.item.duplicate(true), "values": values, "targets": record.hit.keys()})


func repeat_attack(event: Dictionary, trigger: String, delay: int, factor: float, max_depth: int) -> bool:
	var context: Context = _context.get_ref()
	var ancestry: Array = event.values.get("trigger_ancestry", []).duplicate()
	if _closed or context == null or context.closed or trigger in ancestry or ancestry.size() >= max_depth:
		return false
	for reference in _participants:
		var participant: RefCounted = reference.get_ref()
		if participant == null or participant.id.serial != event.participant_id or not participant.active:
			continue
		ancestry.append(trigger)
		var item: Dictionary = event.item.duplicate(true)
		var damage: Variant = item.step.weapon.damage
		if damage is Array:
			for component in damage:
				component.amount *= factor
		else:
			item.step.weapon.damage = damage * factor
		var echo := _create(participant, item, context.clock.tick + delay, event.origin, event.aim,
			event.values.stats, event.values.critical_sample, ancestry)
		if echo.is_empty():
			return false
		echo.follow_source = false # A delayed repeat owns its captured origin after source removal.
		return true
	return false


func cancel_trigger(trigger: String) -> void:
	for record in _attacks.duplicate():
		if trigger in record.packet.snapshot().get("trigger_ancestry", []):
			_attacks.erase(record)
			_combat.retire_attack(record.packet)


func read_model() -> Dictionary:
	var records: Array[Dictionary] = []
	for record in _attacks:
		records.append({"attack_id": record.packet.id.serial, "participant_id": record.participant_id,
			"weapon_id": record.item.id, "instance": record.item.instance, "started": record.started,
			"origin": record.origin, "aim": record.aim, "pattern": record.pattern.duplicate(true),
			"projectiles": record.projectiles.duplicate(true), "targets": record.hit.keys()})
	return {"attacks": records, "deadlines": _ready.duplicate()}


func shutdown() -> void:
	if _closed:
		return
	_closed = true
	cancel_attacks()
	_ready.clear()
	_building_ready.clear()
	_participants.clear()
	_runners = []
	_register_enemy = Callable()


func cancel_attacks() -> void:
	for record in _attacks:
		_combat.retire_attack(record.packet)
	_attacks.clear()
