extends RefCounted

# Existing prototype rules behind a run-owned service; later systems replace these ports.
const Rules := preload("res://gameplay/combat/rules.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")
const Attack := preload("res://gameplay/combat/attack_context.gd")
var _pending_hits: Array[Dictionary] = []
var _building_contact_ready := {}
var _run: WeakRef
var run: Node:
	get: return _run.get_ref()


func _init(owner: Node) -> void:
	_run = weakref(owner)


func damage_structure(rect: Rect2, amount: Variant, source: Variant, settle := true) -> void:
	run._ensure_context(run._multiplayer_run)
	if run.context.closed:
		return
	var source_id: RefCounted = run.building_entities[rect]
	var stats := {"power": 1.0, "mind": 1.0, "luck": 0.0}
	var chance := 0.0
	var effects: Array = []
	var effect_source: String = ""
	if source is int:
		for runner in run.runners:
			if runner.serial == source:
				run.enemy_status_target(runner)
				source_id = runner.status_entity
				stats = runner.stats.snapshot().values
				chance = runner.definition.melee_critical_chance
				effects = runner.definition.get("melee_effects", [])
				effect_source = "enemy:%d" % runner.status_entity.serial
				break
	var attack: Attack = run.combat.form_attack(source_id, null, amount, chance, stats)
	if attack:
		if not _queue_hit({"kind": "building", "target": run.building_entities[rect], "site": rect, "source": source, "attack": attack, "effect_rules": effects, "effect_target": run.building_status_targets[rect], "effect_key": effect_source, "effect_kind": "attack"}):
			run.combat.retire_attack(attack)
	if settle:
		settle_hits()


func _cancel_repair() -> void:
	if run.building_work:
		run.building_work.cancel()
	else:
		for participant in run.participants:
			participant.cancel_work()


func _nearest_damage(defender: CharacterBody2D = null) -> Rect2:
	var body: CharacterBody2D = defender if defender else run.player
	if body == null or run.building_work == null:
		return Rect2()
	var id: String = run.building_work.nearest(body.participant, true)
	return run.get_node("World").buildings.snapshot(id).get("site", Rect2())


func _maintain() -> void:
	run.building_work.advance()


func _attacks(settle := true) -> void:
	run._ensure_context(run._multiplayer_run)
	if run.context.closed or run.context.clock.paused:
		return
	var weapon_hits: Array[Dictionary] = run.weapons.form_hits(run.ticks)
	if run.context.closed:
		return
	_pending_hits.append_array(weapon_hits)
	var sources: Array = run.building_work.attack_sources()
	for source in sources:
		source.status_target = run.building_status_targets[source.site]
	var building_hits: Array[Dictionary] = run.weapons.form_building_hits(run.ticks, sources)
	if run.context.closed:
		return
	_pending_hits.append_array(building_hits)
	if settle:
		settle_hits()


func clear_pending_hits() -> void:
	for hit in _pending_hits:
		if not hit.get("weapon_owned", false) and not hit.get("status_owned", false):
			run.combat.retire_attack(hit.attack)
	_pending_hits.clear()


func _queue_hit(hit: Dictionary) -> bool:
	var request: RefCounted = run.combat.prepare_hit(hit.attack, hit.target)
	if request:
		hit.request = request
		_pending_hits.append(hit)
		return true
	return false


func settle_hits() -> void:
	# Formation of all ordinary attacks/contact precedes any health settlement.
	var hits := _pending_hits
	_pending_hits = []
	for hit in hits:
		if run.context.closed:
			break
		var result: Dictionary = run.combat.settle_hit(hit.request)
		if run.context.closed:
			break
		if not result.accepted:
			continue
		if not hit.get("effect_rules", []).is_empty():
			var values: Dictionary = hit.attack.snapshot()
			run.statuses.attempt_rules(hit.effect_key, hit.effect_kind, str(hit.source), hit.attack.source,
				hit.attack.owner, values.stats, hit.effect_target, hit.effect_rules)
			if run.context.closed:
				break
		# The event envelope supplies scope; keep full scope on standalone service results.
		result.attribution.erase("run_id")
		var data := {"source": hit.source, "hp": result.hp, "transaction": result}
		match hit.kind:
			"periodic":
				data.target_id = hit.target.serial
				run.semantic(&"status_damaged", data)
			"enemy":
				run.events.append([run.ticks, "hit", hit.source, hit.serial, result.hp])
				data.serial = hit.serial
				if hit.has("participant_id"):
					data.participant_id = hit.participant_id
				run.semantic(&"enemy_damaged", data)
			"defender":
				run.events.append([run.ticks, "contact", hit.source, result.hp])
				data.participant_id = hit.participant_id
				run.semantic(&"defender_damaged", data)
			"building":
				run.events.append([run.ticks, "melee" if hit.source is int else "test_damage", hit.source, hit.site, result.hp])
				data.site = hit.site
				run.semantic(&"building_damaged", data)
				if not run.context.closed and hit.site == run.Content.core_site and result.lethal:
					_cancel_repair()
					run.events.append([run.ticks, "core_down"])
					run.semantic(&"core_destroyed", {})
	for hit in hits:
		if not hit.get("weapon_owned", false) and not hit.get("status_owned", false):
			run.combat.retire_attack(hit.attack)
	if not run.context.closed:
		run.weapons.finish_tick()
		run.statuses.finish_periodic()


func _resolve_rewards() -> void:
	run.casualties.settle()
	if run.context.closed:
		return
	for participant in run.participants:
		if not participant.active:
			continue
		for token in run.drops.collect(participant.actor.position, participant.stats.value("reach"), participant.id.serial):
			if token.kind == "xp":
				participant.xp += token.amount
			elif token.kind == "bp":
				run.team.credit(token.amount)
			else:
				run.drops.apply_registered(token, participant)
			run.events.append([run.ticks, "collect", token.serial, token.kind, token.amount])
			var collected: Dictionary = token.duplicate(true)
			collected.participant_id = participant.id.serial
			run.semantic(&"pickup_collected", collected)
			if run.context.closed:
				return


func _resolve_hits(settle := true) -> void:
	run._ensure_context(run._multiplayer_run)
	_building_contacts()
	for runner in run.runners:
		if runner.manual_entry or runner.hp <= 0:
			continue
		_contact(runner, false)
		if run.context.closed:
			return
		if not run.statuses.allows(run.enemy_status_target(runner), "attack") or run.ticks < runner.melee_ready:
			continue
		var rect = runner.obstacle
		var focus = runner.building_target
		# Focused and incidental strikes share one melee cooldown. Defender
		# contact uses its own timer, even while the runner attacks a building.
		if not rect.has_area() and focus.has_area() and not run.get_node("World").standing(focus) and runner.in_melee_range(focus):
			rect = focus
		if not rect.has_area():
			for site: Rect2 in run.get_node("World").structures:
				if not run.get_node("World").standing(site) and run.get_node("World").hp[site] > 0 and runner.in_melee_range(site):
					rect = site
					break
		if rect.has_area() and run.get_node("World").hp[rect] > 0:
			runner.melee_ready = run.ticks + runner.stats.attack_interval_ticks(runner.definition.melee_interval)
			damage_structure(rect, runner.definition.melee, runner.serial, false)

	if settle:
		settle_hits()


func _contact(runner: Runner, settle := true) -> void:
	run._ensure_context(run._multiplayer_run)
	if run.context.closed or run.context.clock.paused or runner.hp <= 0 or runner.manual_entry or not run.statuses.allows(run.enemy_status_target(runner), "contact") or (run.extension and not run.extension.contact_enabled()):
		return
	var attack: Attack
	for participant in run.participants:
		if not participant.active:
			continue
		var key: int = participant.entity_id.serial
		if not runner.pushed_contacts.has(participant.id.serial) and not runner.touching(participant.actor.ground.hitbox()):
			continue
		run.statuses.attempt_rules("enemy:%d" % runner.status_entity.serial, "attack", runner.definition.id,
			runner.status_entity, null, runner.stats.snapshot().values, participant.status_target, runner.definition.get("contact_effects", []))
		if run.context.closed:
			return
		if run.ticks < runner.contact_ready.get(key, 0):
			continue
		if attack == null:
			attack = run.combat.form_attack(runner.status_entity, null, runner.definition.contact, runner.definition.contact_critical_chance, runner.stats.snapshot().values)
			if attack == null:
				return
		if _queue_hit({"kind": "defender", "target": participant.entity_id, "source": runner.serial, "participant_id": participant.id.serial, "attack": attack}):
			participant.flash_until = run.ticks + Rules.HIT_FLASH_TICKS
			runner.contact_ready[key] = run.ticks + runner.definition.contact_interval
	if attack and not _pending_hits.any(func(hit): return hit.attack == attack):
		run.combat.retire_attack(attack)
	if settle:
		settle_hits()


func evaluate_outcome() -> void:
	run.casualties.settle()
	if run.context.closed or run.casualties.has_due_work():
		return
	if run.actors().is_empty() and not run.defeated:
		run.defeated = true
		run.set_physics_process(false)
		run.events.append([run.ticks, "defeat"])
		run.semantic(&"run_ended", {"outcome": "defeat"})
		run.defeat.emit()


func form_status_hits() -> void:
	_pending_hits.append_array(run.statuses.form_periodic_hits())


func _building_contacts() -> void:
	if run.context.closed or run.context.clock.paused:
		return
	for site: Rect2 in run.building_entities:
		var definition: Dictionary = run.Content.building_at(site)
		if not definition.has("contact_attack") or run.get_node("World").hp.get(site, 0) <= 0:
			continue
		var status: RefCounted = run.building_status_targets[site]
		if not run.statuses.allows(status, "attack") or not run.statuses.allows(status, "building_ability") or not run.statuses.allows(status, "contact"):
			continue
		var contact: Dictionary = definition.contact_attack
		var entity: RefCounted = run.building_entities[site]
		var targets: Array[Dictionary] = []
		if "enemy" in contact.target_kinds:
			for actor in run.runners:
				if actor.hp > 0 and not actor.manual_entry and actor.touching(site):
					var target_status: RefCounted = run.enemy_status_target(actor)
					targets.append({"kind": "enemy", "target": actor.status_entity,
						"status": target_status, "serial": actor.serial})
		if "defender" in contact.target_kinds:
			for participant in run.participants:
				if participant.active and site.grow(0.2).intersects(participant.actor.ground.hitbox(), true):
					targets.append({"kind": "defender", "target": participant.entity_id, "status": participant.status_target, "participant_id": participant.id.serial})
		for target in targets:
			run.statuses.attempt_rules("building:%d" % entity.serial, "building", "Contact building", entity, null,
				definition.stats, target.status, contact.effects)
			if run.context.closed:
				return
			var key := "%d:%d" % [entity.serial, target.target.serial]
			if run.ticks < _building_contact_ready.get(key, 0):
				continue
			var packet: RefCounted = run.combat.form_attack(entity, null, contact.damage, contact.critical_chance, definition.stats)
			if packet:
				target.source = "Contact building"
				target.attack = packet
				if _queue_hit(target):
					_building_contact_ready[key] = run.ticks + contact.interval_ticks
				else:
					run.combat.retire_attack(packet)
