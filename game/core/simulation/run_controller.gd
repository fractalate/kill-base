extends Node

signal defeat

const Schedule := preload("res://gameplay/spawning/schedule.gd")

const Rules := preload("res://gameplay/combat/rules.gd")
const Rebuild := preload("res://gameplay/buildings/rebuild.gd")
const Attacks := preload("res://gameplay/combat/attacks.gd")
const Runner := preload("res://gameplay/enemies/runner.gd")
const Content := preload("res://core/content_registry/content.gd")
const RunContext := preload("res://core/session/run_context.gd")
const RunCommand := preload("res://core/session/command.gd")
const Ids := preload("res://core/session/ids.gd")
const LegacyAdapter := preload("res://core/session/legacy_run_adapter.gd")

var context: RunContext
var participant_id: Ids.ParticipantId
var defender_entity_id: Ids.EntityId

@onready var player := $World/Defender
var scenario_script: Script
var extension: Node
var run_seed := 1
var schedule := Schedule.new()
var controls := preload("res://core/input/local_input.gd").new(1)
var _menu_open := true
var _focused := true
var ticks := 0
var runners: Array[Runner] = []
var events: Array = []
var next_serial := 0
var team := preload("res://gameplay/progression/team.gd").new()
var drops := preload("res://gameplay/pickups/drops.gd").new()
var repair_target := Rect2i()
var repair_ticks := 0
var site_blocked := false
var repair_origin := Vector2.INF
var turret_ready := {}
var defeated := false
var _multiplayer_run := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	Input.joy_connection_changed.connect(_connection_changed)
	set_physics_process(false)
	# Setting defaults, then map-specific behavior, then optional overrides.
	for source in [Content.setting, Content.arena]:
		if source.has_method("configure_run"):
			source.configure_run(self)
	if scenario_script:
		scenario_script.configure(self)
	if extension:
		$World.add_child(extension)
	rng.seed = run_seed
	events.append(["seed", rng.seed])
	var error := schedule.prepare($World)
	if not error.is_empty():
		push_error(error)


func start(is_multiplayer_run: bool) -> void:
	# Session mode stays fixed even if a player disconnects.
	_ensure_context(is_multiplayer_run)
	if context.closed:
		return
	$HUD.visible = true
	set_physics_process(true)


func _ensure_context(is_multiplayer_run: bool) -> void:
	if context != null:
		return
	_multiplayer_run = is_multiplayer_run
	context = RunContext.new(LegacyAdapter.configuration(is_multiplayer_run, run_seed))
	participant_id = context.participant_ids().front()
	defender_entity_id = context.register_entity(participant_id)
	var bound := context.bind(&"legacy", LegacyAdapter.new(self))
	assert(bound)


func _exit_tree() -> void:
	if context:
		context.shutdown()


func set_menu_open(open: bool) -> void:
	if context and context.closed:
		return
	_menu_open = open
	_clear_input()
	if not _multiplayer_run:
		set_physics_process(not open and not defeated)


func _clear_input() -> void:
	controls.clear_held()
	_cancel_repair()
	if extension:
		extension.clear_input()


func _connection_changed(id: int, connected: bool) -> void:
	if not connected:
		if controls.device == id:
			_cancel_repair()
		controls.disconnect_pad(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_clear_input()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _input(event: InputEvent) -> void:
	if _focused and not _menu_open:
		controls.handle(event)
		if not controls.repair_held:
			repair_ticks = 0
		if extension:
			extension.handle(event, controls.device)


func _physics_process(delta: float) -> void:
	_ensure_context(_multiplayer_run)
	if context.closed:
		return
	ticks += 1
	schedule.dispatch(ticks, rng, $World, spawn_entry)
	var before: Vector2 = player.position
	context.submit(RunCommand.new(context.id, participant_id, &"legacy", &"move", {"direction": controls.movement()}, defender_entity_id))
	var movement: Vector2 = player.position - before
	controls.update_aim(player.position)
	player.point_toward(controls.aim)
	if extension:
		extension.advance(player)
	var combat: bool = not extension or extension.combat_enabled()
	for runner in runners:
		runner.pushed_contact = runner.touching(player.ground.hitbox())
		if runner.pushed_contact:
			runner.yield_to_player(movement, player.position)
		runner.advance($World, player.position, core_alive(), delta, player.ground.size)
		if runner.first_visible($World.catalog):
			events.append([ticks, "first_visible", runner.serial, runner.entry_lane, runner.position])
	if combat:
		_attacks()
	_resolve_hits()
	if combat:
		_resolve_rewards()
	_maintain()
	if extension:
		extension.after_hits()
	_update_hud()


func _update_hud() -> void:
	player.modulate = Color("ff9494") if ticks < player.immune_until else Color.WHITE
	$HUD.refresh(self)


func core_alive() -> bool:
	return $World.hp[Content.core_site] > 0


func damage_structure(rect: Rect2i, amount: int, source: Variant) -> void:
	var remaining := maxi(0, $World.hp[rect] - amount)
	$World.set_health(rect, remaining)
	events.append([ticks, "melee" if source is int else "test_damage", source, rect, remaining])
	if rect == Content.core_site and remaining == 0:
		_cancel_repair()
		events.append([ticks, "core_down"])


func _cancel_repair() -> void:
	site_blocked = false
	repair_target = Rect2i()
	repair_ticks = 0


func _nearest_damage() -> Rect2i:
	var footprint: Rect2 = player.ground.footprint()
	var best := Rect2i()
	var limit: float = Rules.REPAIR.reach
	for entry in Content.placements:
		var rect: Rect2i = entry.rect
		var hp: int = $World.hp[rect]
		if hp >= Content.durability(rect):
			continue
		var gap := (footprint.get_center() - Rect2(rect).get_center()).abs() - (footprint.size + Vector2(rect.size)) / 2
		var distance := gap.max(Vector2.ZERO).length()
		if distance <= limit and (not best.has_area() or distance < limit):
			best = rect
			limit = distance
	return best


func _maintain() -> void:
	if defeated or not core_alive() or (extension and not extension.maintenance()):
		_cancel_repair()
		return
	var target := _nearest_damage()
	if target != repair_target:
		site_blocked = false
		repair_ticks = 0
		repair_target = target
	var stationary: bool = controls.movement().is_zero_approx() and player.position.is_equal_approx(repair_origin)
	repair_origin = player.position
	if not target.has_area() or not stationary or not controls.repair_held or team.bp < Rules.REPAIR.cost:
		repair_ticks = 0
		return
	repair_ticks += 1
	if repair_ticks < Rules.REPAIR.interval:
		return
	repair_ticks = 0
	var maximum := Content.durability(target)
	var restored := mini(maximum, $World.hp[target] + Rules.REPAIR.hp)
	var rebuilding: bool = not $World.standing(target)
	if rebuilding and restored == maximum:
		site_blocked = not Rebuild.clear_site($World, target, [player] + runners)
		if site_blocked:
			return
	if not team.spend(Rules.REPAIR.cost):
		return
	$World.set_health(target, restored)
	events.append([ticks, "rebuild" if rebuilding else "repair", target, restored, team.bp])
	if rebuilding and restored == maximum:
		$World.markers.erase(target)
		for runner in runners:
			_contact(runner)
	if restored == maximum:
		_cancel_repair()


func spawn_entry(lane: String, variant: Dictionary, spawn: Vector2, stepped: bool) -> String:
	var error: String = $World.entry_error(lane, variant, spawn, [variant.sprite])
	if not error.is_empty():
		events.append([ticks, "rejected", error])
		return error
	var runner := Runner.new(variant)
	runner.serial = next_serial
	next_serial += 1
	runner.position = spawn
	$World.add_child(runner)
	runner.begin_entry($World, lane, stepped)
	runners.append(runner)
	events.append([ticks, "spawn", runner.serial, lane, spawn])
	return ""


func reset_combat() -> void:
	_cancel_repair()
	player.xp = 0
	team.bp = 0
	drops.tokens.clear()
	turret_ready.clear()
	player.swing_ready = ticks
	$World/Combat.beams.clear()
	$World/Combat.flights.clear()
	$World/Combat.swing_tick = ticks - $World/Combat.SWING_TICKS
	$World/Combat.refresh()


func _attacks() -> void:
	var hits: Array[Dictionary] = []
	if ticks >= player.swing_ready:
		player.swing_ready = ticks + player.weapon.interval
		$World/Combat.swing_tick = ticks
		$World/Combat.swing_aim = player.aim
		for runner in runners:
			if Attacks.swept($World, player.position, player.aim, runner.ground.hitbox(), player.weapon):
				hits.append({"target": runner, "damage": player.weapon.damage, "source": Content.defender.name.to_lower()})
	for turret in Content.turrets:
		if not $World.standing(turret) or ticks < turret_ready.get(turret, 0):
			continue
		var target := Attacks.nearest($World, turret, runners, Content.buildings.turret.gun.reach)
		if not target:
			continue
		turret_ready[turret] = ticks + Content.buildings.turret.gun.interval
		$World/Combat.fire(ticks, Rect2(turret).get_center(), target.ground.hitbox().get_center())
		var source: String = $World.structures[turret].get_meta("id")
		hits.append({"target": target, "damage": Content.buildings.turret.gun.damage, "source": source})
	# Select every target from the same snapshot before applying any damage.
	for hit in hits:
		var runner: Runner = hit.target
		runner.hp = maxi(0, runner.hp - hit.damage)
		events.append([ticks, "hit", hit.source, runner.serial, runner.hp])


func _resolve_rewards() -> void:
	var dead: Array[Runner] = []
	for runner in runners:
		if runner.hp <= 0:
			dead.append(runner)
	for runner in dead:
		events.append([ticks, "death", runner.serial, runner.position.round()])
		runners.erase(runner)
		$World.remove_child(runner)
		runner.queue_free()
	for runner in dead:
		drops.scatter(runner, ticks, events)
	for token in drops.collect(player.position):
		if token.kind == "xp":
			player.xp += token.amount
		else:
			team.credit(token.amount)
		events.append([ticks, "collect", token.serial, token.kind, token.amount])
		$World/Combat.collect(ticks, token)
	$World/Combat.refresh()


func _resolve_hits() -> void:
	for runner in runners:
		if runner.manual_entry:
			continue
		_contact(runner)
		if ticks < runner.melee_ready:
			continue
		var rect := runner.obstacle
		var focus := runner.building_target
		# Focused and incidental strikes share one melee cooldown. Defender
		# contact uses its own timer, even while the runner attacks a building.
		if not rect.has_area() and focus.has_area() and not $World.standing(focus) and runner.in_melee_range(focus):
			rect = focus
		if not rect.has_area():
			for site: Rect2i in $World.structures:
				if not $World.standing(site) and $World.hp[site] > 0 and runner.in_melee_range(site):
					rect = site
					break
		if rect.has_area() and $World.hp[rect] > 0:
			runner.melee_ready = ticks + runner.definition.melee_interval
			damage_structure(rect, runner.definition.melee, runner.serial)


func _contact(runner: Runner) -> void:
	if runner.manual_entry or (extension and not extension.contact_enabled()):
		return
	if ticks < player.immune_until or ticks < runner.contact_ready:
		return
	if not runner.pushed_contact and not runner.touching(player.ground.hitbox()):
		return
	player.immune_until = ticks + Rules.IMMUNITY
	runner.contact_ready = ticks + runner.definition.contact_interval
	player.hp = maxi(0, player.hp - runner.definition.contact)
	events.append([ticks, "contact", runner.serial, player.hp])
	if player.hp == 0 and not defeated:
		defeated = true
		set_physics_process(false)
		events.append([ticks, "defeat"])
		defeat.emit()
