extends RefCounted

# Existing prototype rules behind a run-owned service; later systems replace these ports.
const Rules := preload("res://gameplay/combat/rules.gd")
const Rebuild := preload("res://gameplay/buildings/rebuild.gd")
const Attacks := preload("res://gameplay/combat/attacks.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")
var _run: WeakRef
var run: Node:
	get: return _run.get_ref()


func _init(owner: Node) -> void:
	_run = weakref(owner)


func damage_structure(rect: Rect2, amount: int, source: Variant) -> void:
	var remaining = maxi(0, run.get_node("World").hp[rect] - amount)
	run.get_node("World").set_health(rect, remaining)
	run.events.append([run.ticks, "melee" if source is int else "test_damage", source, rect, remaining])
	run.semantic(&"building_damaged", {"site": rect, "hp": remaining, "source": source})
	if run.context.closed:
		return
	if rect == run.Content.core_site and remaining == 0:
		_cancel_repair()
		run.events.append([run.ticks, "core_down"])
		run.semantic(&"core_destroyed", {})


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
	run.get_node("World").set_health(target, restored)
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


func _attacks() -> void:
	run._ensure_context(run._multiplayer_run)
	var hits: Array[Dictionary] = []
	for participant in run.participants:
		if not participant.active or not run.statuses.allows(participant.status_target, "attack") or run.ticks < participant.swing_ready:
			continue
		var weapon: Resource = participant.weapon
		if weapon == null:
			continue
		var body: CharacterBody2D = participant.actor
		participant.swing_ready = run.ticks + participant.stats.attack_interval_ticks(weapon.interval)
		run.semantic(&"weapon_swung", {"aim": participant.aim, "participant_id": participant.id.serial})
		if run.context.closed:
			return
		if not participant.active:
			continue
		for runner in run.runners:
			if Attacks.swept(run.get_node("World"), body.position, participant.aim, runner.ground.hitbox(), weapon):
				hits.append({"target": runner, "damage": weapon.damage, "source": participant.definition.name.to_lower(), "participant_id": participant.id.serial})
	for turret in run.Content.turrets:
		if not run.get_node("World").standing(turret) or not run.statuses.allows(run.building_status_targets[turret], "building_ability") or not run.statuses.allows(run.building_status_targets[turret], "attack") or run.ticks < run.turret_ready.get(turret, 0):
			continue
		var target = Attacks.nearest(run.get_node("World"), turret, run.runners, run.Content.building_at(turret).gun.reach)
		if not target:
			continue
		run.turret_ready[turret] = run.ticks + run.Content.building_at(turret).gun.interval
		run.semantic(&"turret_fired", {"origin": Rect2(turret).get_center(), "target": target.ground.hitbox().get_center()})
		if run.context.closed:
			return
		var source: String = run.get_node("World").structures[turret].get_meta("id")
		hits.append({"target": target, "damage": run.Content.building_at(turret).gun.damage, "source": source})
	# Select every target from the same snapshot before applying any damage.
	for hit in hits:
		var runner: Runner = hit.target
		runner.health.damage(hit.damage)
		run.events.append([run.ticks, "hit", hit.source, runner.serial, runner.hp])
		var damage := {"source": hit.source, "serial": runner.serial, "hp": runner.hp}
		if hit.has("participant_id"):
			damage.participant_id = hit.participant_id
		run.semantic(&"enemy_damaged", damage)
		if run.context.closed:
			return


func _resolve_rewards() -> void:
	var dead: Array[Runner] = []
	for runner in run.runners:
		if runner.hp <= 0:
			dead.append(runner)
	for runner in dead:
		run.events.append([run.ticks, "death", runner.serial, runner.position.round()])
		run.semantic(&"enemy_died", {"serial": runner.serial, "position": runner.position.round()})
		if run.context.closed:
			return
		run.runners.erase(runner)
		run.get_node("World").remove_child(runner)
		runner.queue_free()
	for runner in dead:
		run.drops.scatter(runner, run.ticks, run.events)
	for participant in run.participants:
		if not participant.active:
			continue
		for token in run.drops.collect(participant.actor.position, participant.stats.value("reach")):
			if token.kind == "xp":
				participant.xp += token.amount
			else:
				run.team.credit(token.amount)
			run.events.append([run.ticks, "collect", token.serial, token.kind, token.amount])
			var collected: Dictionary = token.duplicate(true)
			collected.participant_id = participant.id.serial
			run.semantic(&"pickup_collected", collected)
			if run.context.closed:
				return


func _resolve_hits() -> void:
	for runner in run.runners:
		if runner.manual_entry:
			continue
		_contact(runner)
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
			damage_structure(rect, runner.definition.melee, runner.serial)


func _contact(runner: Runner) -> void:
	run._ensure_context(run._multiplayer_run)
	if runner.manual_entry or not run.statuses.allows(run.enemy_status_target(runner), "contact") or (run.extension and not run.extension.contact_enabled()):
		return
	for participant in run.participants:
		if not participant.active:
			continue
		var key: int = participant.entity_id.serial
		if run.ticks < runner.contact_ready.get(key, 0):
			continue
		if not runner.pushed_contacts.has(participant.id.serial) and not runner.touching(participant.actor.ground.hitbox()):
			continue
		participant.flash_until = run.ticks + Rules.HIT_FLASH_TICKS
		runner.contact_ready[key] = run.ticks + runner.definition.contact_interval
		participant.health.damage(runner.definition.contact)
		run.events.append([run.ticks, "contact", runner.serial, participant.health.current])
		run.semantic(&"defender_damaged", {"source": runner.serial, "hp": participant.health.current, "participant_id": participant.id.serial})
		if run.context.closed:
			return


func evaluate_outcome() -> void:
	if run.actors().is_empty() and not run.defeated:
		run.defeated = true
		run.set_physics_process(false)
		run.events.append([run.ticks, "defeat"])
		run.semantic(&"run_ended", {"outcome": "defeat"})
		run.defeat.emit()
