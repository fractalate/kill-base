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
	if rect == run.Content.core_site and remaining == 0:
		_cancel_repair()
		run.events.append([run.ticks, "core_down"])
		run.semantic(&"core_destroyed", {})


func _cancel_repair() -> void:
	run.site_blocked = false
	run.repair_target = Rect2()
	run.repair_ticks = 0


func _nearest_damage() -> Rect2:
	var footprint: Rect2 = run.player.ground.footprint()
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
	var target = _nearest_damage()
	if target != run.repair_target:
		run.site_blocked = false
		run.repair_ticks = 0
		run.repair_target = target
	var stationary: bool = run.controls.movement().is_zero_approx() and run.player.position.is_equal_approx(run.repair_origin)
	run.repair_origin = run.player.position
	if not target.has_area() or not stationary or not run.controls.repair_held or run.team.bp < Rules.REPAIR.cost:
		run.repair_ticks = 0
		return
	run.repair_ticks += 1
	if run.repair_ticks < Rules.REPAIR.interval:
		return
	run.repair_ticks = 0
	var maximum = run.Content.durability(target)
	var restored = mini(maximum, run.get_node("World").hp[target] + Rules.REPAIR.hp)
	var rebuilding: bool = not run.get_node("World").standing(target)
	if rebuilding and restored == maximum:
		run.site_blocked = not Rebuild.clear_site(run.get_node("World"), target, [run.player] + run.runners)
		if run.site_blocked:
			return
	if not run.team.spend(Rules.REPAIR.cost):
		return
	run.get_node("World").set_health(target, restored)
	run.events.append([run.ticks, "rebuild" if rebuilding else "repair", target, restored, run.team.bp])
	run.semantic(&"building_repaired", {"site": target, "hp": restored, "bp": run.team.bp, "rebuilding": rebuilding})
	if rebuilding and restored == maximum:
		run.get_node("World").markers.erase(target)
		for runner in run.runners:
			_contact(runner)
	if restored == maximum:
		_cancel_repair()


func _attacks() -> void:
	var hits: Array[Dictionary] = []
	if run.ticks >= run.player.swing_ready:
		run.player.swing_ready = run.ticks + run.player.stats.attack_interval_ticks(run.player.weapon.interval)
		run.semantic(&"weapon_swung", {"aim": run.player.aim})
		for runner in run.runners:
			if Attacks.swept(run.get_node("World"), run.player.position, run.player.aim, runner.ground.hitbox(), run.player.weapon):
				hits.append({"target": runner, "damage": run.player.weapon.damage, "source": run.Content.defender.name.to_lower()})
	for turret in run.Content.turrets:
		if not run.get_node("World").standing(turret) or run.ticks < run.turret_ready.get(turret, 0):
			continue
		var target = Attacks.nearest(run.get_node("World"), turret, run.runners, run.Content.building_at(turret).gun.reach)
		if not target:
			continue
		run.turret_ready[turret] = run.ticks + run.Content.building_at(turret).gun.interval
		run.semantic(&"turret_fired", {"origin": Rect2(turret).get_center(), "target": target.ground.hitbox().get_center()})
		var source: String = run.get_node("World").structures[turret].get_meta("id")
		hits.append({"target": target, "damage": run.Content.building_at(turret).gun.damage, "source": source})
	# Select every target from the same snapshot before applying any damage.
	for hit in hits:
		var runner: Runner = hit.target
		runner.health.damage(hit.damage)
		run.events.append([run.ticks, "hit", hit.source, runner.serial, runner.hp])
		run.semantic(&"enemy_damaged", {"source": hit.source, "serial": runner.serial, "hp": runner.hp})


func _resolve_rewards() -> void:
	var dead: Array[Runner] = []
	for runner in run.runners:
		if runner.hp <= 0:
			dead.append(runner)
	for runner in dead:
		run.events.append([run.ticks, "death", runner.serial, runner.position.round()])
		run.semantic(&"enemy_died", {"serial": runner.serial, "position": runner.position.round()})
		run.runners.erase(runner)
		run.get_node("World").remove_child(runner)
		runner.queue_free()
	for runner in dead:
		run.drops.scatter(runner, run.ticks, run.events)
	for token in run.drops.collect(run.player.position, run.player.stats.value("reach")):
		if token.kind == "xp":
			run.player.xp += token.amount
		else:
			run.team.credit(token.amount)
		run.events.append([run.ticks, "collect", token.serial, token.kind, token.amount])
		run.semantic(&"pickup_collected", token)


func _resolve_hits() -> void:
	for runner in run.runners:
		if runner.manual_entry:
			continue
		_contact(runner)
		if run.ticks < runner.melee_ready:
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
	if runner.manual_entry or (run.extension and not run.extension.contact_enabled()):
		return
	if run.ticks < runner.contact_ready:
		return
	if not runner.pushed_contact and not runner.touching(run.player.ground.hitbox()):
		return
	run.player.flash_until = run.ticks + Rules.HIT_FLASH_TICKS
	runner.contact_ready = run.ticks + runner.definition.contact_interval
	run.player.health.damage(runner.definition.contact)
	run.events.append([run.ticks, "contact", runner.serial, run.player.hp])
	run.semantic(&"defender_damaged", {"source": runner.serial, "hp": run.player.hp})


func evaluate_outcome() -> void:
	if run.player.hp == 0 and not run.defeated:
		run.defeated = true
		run.set_physics_process(false)
		run.events.append([run.ticks, "defeat"])
		run.semantic(&"run_ended", {"outcome": "defeat"})
		run.defeat.emit()
