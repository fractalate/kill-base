extends RefCounted

# Existing prototype rules behind a run-owned service; later systems replace these ports.
const Rules := preload("res://gameplay/combat/rules.gd")
const Rebuild := preload("res://gameplay/buildings/rebuild.gd")
const Attacks := preload("res://gameplay/combat/attacks.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")
const Attack := preload("res://gameplay/combat/attack_context.gd")
var _pending_hits: Array[Dictionary] = []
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
	if source is int:
		for runner in run.runners:
			if runner.serial == source:
				run.enemy_status_target(runner)
				source_id = runner.status_entity
				stats = runner.stats.snapshot().values
				chance = runner.definition.melee_critical_chance
				break
	var attack: Attack = run.combat.form_attack(source_id, null, amount, chance, stats)
	if attack:
		if not _queue_hit({"kind": "building", "target": run.building_entities[rect], "site": rect, "source": source, "attack": attack}):
			run.combat.retire_attack(attack)
	if settle:
		settle_hits()


func _cancel_repair() -> void:
	for participant in run.participants:
		participant.cancel_work()


func _nearest_damage(defender: CharacterBody2D = null) -> Rect2:
	var body: CharacterBody2D = defender if defender else run.player
	if body == null:
		return Rect2()
	var footprint: Rect2 = body.ground.footprint()
	var best = Rect2()
	var limit: float = Rules.REPAIR.reach
	for entry in run.Content.placements:
		var rect: Rect2 = entry.rect
		var hp: int = run.get_node("World").hp[rect]
		if hp >= run.Content.durability(rect):
			continue
		var gap = (footprint.get_center() - Rect2(rect).get_center()).abs() - (footprint.size + Vector2(rect.size)) / 2
		var distance = gap.max(Vector2.ZERO).length()
		if distance <= limit and (not best.has_area() or distance < limit):
			best = rect
			limit = distance
	return best


func _maintain() -> void:
	if run.defeated or not run.core_alive() or (run.extension and not run.extension.maintenance()):
		_cancel_repair()
		return
	for participant in run.participants:
		if participant.active:
			_maintain_participant(participant)
		else:
			participant.cancel_work()
		if run.context and run.context.closed:
			return


func _maintain_participant(participant: RefCounted) -> void:
	var body: CharacterBody2D = participant.actor
	var target = _nearest_damage(body)
	if target != participant.repair_target:
		participant.site_blocked = false
		participant.repair_ticks = 0
		participant.repair_target = target
	var stationary: bool = participant.direction.is_zero_approx() and body.position.is_equal_approx(participant.repair_origin)
	participant.repair_origin = body.position
	if not target.has_area() or not stationary or not participant.repair_held or run.team.bp < Rules.REPAIR.cost:
		participant.repair_ticks = 0
		return
	participant.repair_ticks += 1
	if participant.repair_ticks < Rules.REPAIR.interval:
		return
	participant.repair_ticks = 0
	var maximum = run.Content.durability(target)
	var restored = mini(maximum, run.get_node("World").hp[target] + Rules.REPAIR.hp)
	var rebuilding: bool = not run.get_node("World").standing(target)
	if rebuilding and restored == maximum:
		participant.site_blocked = not Rebuild.clear_site(run.get_node("World"), target, run.actors() + run.runners)
		if participant.site_blocked:
			return
	if not run.team.spend(Rules.REPAIR.cost):
		return
	var repair: Dictionary = run.combat.heal(run.building_entities[target], restored - run.get_node("World").hp[target], rebuilding)
	if not repair.accepted:
		return
	run.events.append([run.ticks, "rebuild" if rebuilding else "repair", target, restored, run.team.bp])
	run.semantic(&"building_repaired", {"site": target, "hp": restored, "bp": run.team.bp, "rebuilding": rebuilding, "participant_id": participant.id.serial})
	if run.context.closed:
		return
	if rebuilding and restored == maximum:
		run.get_node("World").markers.erase(target)
		for runner in run.runners:
			_contact(runner)
	if restored == maximum:
		participant.cancel_work()


func _attacks(settle := true) -> void:
	run._ensure_context(run._multiplayer_run)
	if run.context.closed or run.context.clock.paused:
		return
	_pending_hits.append_array(run.weapons.form_hits(run.ticks))
	if run.context.closed:
		return
	for turret in run.Content.turrets:
		if not run.get_node("World").standing(turret) or not run.statuses.allows(run.building_status_targets[turret], "building_ability") or not run.statuses.allows(run.building_status_targets[turret], "attack") or run.ticks < run.turret_ready.get(turret, 0):
			continue
		var target = Attacks.nearest(run.get_node("World"), turret, run.runners, run.Content.building_at(turret).gun.reach)
		if not target:
			continue
		var definition: Dictionary = run.Content.building_at(turret)
		var attack: Attack = run.combat.form_attack(run.building_entities[turret], null, definition.gun.damage, definition.gun.critical_chance, definition.stats)
		if attack == null:
			continue
		run.turret_ready[turret] = run.ticks + definition.gun.interval
		run.enemy_status_target(target)
		var target_entity: RefCounted = target.status_entity
		var target_serial: int = target.serial
		run.semantic(&"turret_fired", {"origin": Rect2(turret).get_center(), "target": target.ground.hitbox().get_center()})
		if run.context.closed:
			return
		var source: String = run.get_node("World").structures[turret].get_meta("id")
		if not _queue_hit({"kind": "enemy", "target": target_entity, "serial": target_serial, "source": source, "attack": attack}):
			run.combat.retire_attack(attack)
	if settle:
		settle_hits()


func clear_pending_hits() -> void:
	for hit in _pending_hits:
		if not hit.get("weapon_owned", false):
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
		# The event envelope supplies scope; keep full scope on standalone service results.
		result.attribution.erase("run_id")
		var data := {"source": hit.source, "hp": result.hp, "transaction": result}
		match hit.kind:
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
		if not hit.get("weapon_owned", false):
			run.combat.retire_attack(hit.attack)
	if not run.context.closed:
		run.weapons.finish_tick()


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
		if run.ticks < runner.contact_ready.get(key, 0):
			continue
		if not runner.pushed_contacts.has(participant.id.serial) and not runner.touching(participant.actor.ground.hitbox()):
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
