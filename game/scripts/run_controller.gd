extends Node

signal defeat

const Rebuild := preload("res://scripts/rebuild.gd")
const StreetTest := preload("res://scripts/p03.gd")
const Attacks := preload("res://scripts/attacks.gd")
const Runner := preload("res://scripts/runner.gd")
const Preset := preload("res://content/crosswalk/p01.gd")

@onready var nao := $World/Nao
var quiet := false
var street: StreetTest
var controls := preload("res://scripts/local_input.gd").new(1)
var _menu_open := true
var _focused := true
var ticks := 0
var runners: Array[Runner] = []
var spawned: Array[int] = []
var schedule_valid := false
var events: Array = []
var next_serial := 0
var xp := 0
var shared_bp := 0
var pickups: Array[Dictionary] = []
var repair_target := Rect2i()
var repair_ticks := 0
var site_blocked := false
var repair_origin := Vector2.INF
var swing_ready := 1
var turret_ready := {}
var player_hp := Preset.NAO_HP
var immune_until := 0
var defeated := false
var _multiplayer_run := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	Input.joy_connection_changed.connect(_connection_changed)
	for panel in $HUD.get_children():
		panel.set_meta("home", panel.get_rect())
	rng.seed = Preset.SEED
	events.append(["seed", rng.seed])
	set_physics_process(false)
	if quiet:
		street = StreetTest.new()
		$World.add_child(street)
		$HUD/PromptBackground/Prompt.add_theme_font_size_override("font_size", 14)
		$HUD/MapBackground/MapName.add_theme_font_size_override("font_size", 17)
		return
	$World.show_health(Preset.DAMAGED_WALL, Preset.STARTING_WALL_HP)
	$World.mark_breach = true
	spawned.resize(Preset.WAVES.size())
	var error := Preset.schedule_error(Preset.WAVES)
	if error.is_empty():
		for wave in Preset.WAVES:
			var variant: Dictionary = Preset.ENEMIES[wave.enemy]
			var start: Vector2 = Preset.ENTRY[wave.lane].start
			error = $World.entry_error(wave.lane, variant, start, [variant.sprite])
			if not error.is_empty():
				break
	schedule_valid = error.is_empty()
	if not schedule_valid:
		push_error(error)


func start(is_multiplayer_run: bool) -> void:
	# Session mode stays fixed even if a player disconnects.
	_multiplayer_run = is_multiplayer_run
	$HUD.visible = true
	set_physics_process(true)


func set_test_menu_open(open: bool) -> void:
	_menu_open = open
	_clear_input()
	if not _multiplayer_run:
		set_physics_process(not open and not defeated)


func _clear_input() -> void:
	controls.clear_held()
	_cancel_repair()
	if street:
		street.pending.clear()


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
		if street:
			street.handle(event, controls.device)


func _physics_process(delta: float) -> void:
	ticks += 1
	_dispatch()
	var before: Vector2 = nao.position
	nao.walk(controls.movement() * Preset.MOVE_SPEED)
	var movement: Vector2 = nao.position - before
	controls.update_aim(nao.position)
	nao.point_toward(controls.aim)
	if street:
		street.advance(nao)
	var combat := not quiet or street.scenario in ["Combat", "Repair", "Turret"]
	for runner in runners:
		runner.pushed_contact = runner.touching(nao.ground.hitbox())
		if runner.pushed_contact:
			runner.yield_to_player(movement, nao.position)
		runner.advance($World, nao.position, core_alive(), delta, nao.ground.size)
		if runner.first_visible($World.catalog):
			if runner.manual_entry:
				print("P03 ", runner.entry_lane, " first visible tick ", ticks, " at ", street.steps, " px")
			events.append([ticks, "first_visible", runner.serial, runner.entry_lane, runner.position])
	if combat:
		_attacks()
	_resolve_hits()
	if combat:
		_resolve_rewards()
	_maintain()
	if street and street.scenario == "Breach":
		$World/Combat.refresh()
	if street:
		street.after_hits()
	_update_hud()
	var rate := Engine.physics_ticks_per_second
	if ticks % rate == 0:
		@warning_ignore("integer_division")
		var seconds := ticks / rate
		@warning_ignore("integer_division")
		$HUD/ClockBackground/Clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]


func setup_repair_test() -> void:
	_cancel_repair()
	controls.repair_held = false
	shared_bp = 6
	$World.show_health(Preset.DAMAGED_WALL, Preset.STARTING_WALL_HP)


func core_alive() -> bool:
	return $World.hp[Preset.CORE] > 0


func test_core_loss() -> void:
	if not quiet and core_alive() and not defeated:
		_damage_structure(Preset.CORE, $World.hp[Preset.CORE], "test")
		_update_hud()


func _damage_structure(rect: Rect2i, amount: int, source: Variant) -> void:
	var remaining := maxi(0, $World.hp[rect] - amount)
	$World.show_health(rect, remaining)
	events.append([ticks, "melee" if source is int else "test_damage", source, rect, remaining])
	if rect == Preset.CORE and remaining == 0:
		_cancel_repair()
		events.append([ticks, "core_down"])


func _cancel_repair() -> void:
	site_blocked = false
	repair_target = Rect2i()
	repair_ticks = 0


func _nearest_damage() -> Rect2i:
	var footprint: Rect2 = nao.ground.footprint()
	var best := Rect2i()
	var limit: float = Preset.REPAIR.reach
	for entry in Preset.BASE:
		var rect: Rect2i = entry.rect
		var hp: int = $World.hp[rect]
		if hp >= Preset.durability(rect):
			continue
		var gap := (footprint.get_center() - Rect2(rect).get_center()).abs() - (footprint.size + Vector2(rect.size)) / 2
		var distance := gap.max(Vector2.ZERO).length()
		if distance <= limit and (not best.has_area() or distance < limit):
			best = rect
			limit = distance
	return best


func _maintain() -> void:
	if defeated or not core_alive() or (quiet and not street.maintenance()):
		_cancel_repair()
		return
	var target := _nearest_damage()
	if target != repair_target:
		site_blocked = false
		repair_ticks = 0
		repair_target = target
	var stationary: bool = controls.movement().is_zero_approx() and nao.position.is_equal_approx(repair_origin)
	repair_origin = nao.position
	if not target.has_area() or not stationary or not controls.repair_held or shared_bp < Preset.REPAIR.cost:
		repair_ticks = 0
		return
	repair_ticks += 1
	if repair_ticks < Preset.REPAIR.interval:
		return
	repair_ticks = 0
	var maximum := Preset.durability(target)
	var restored := mini(maximum, $World.hp[target] + Preset.REPAIR.hp)
	var rebuilding: bool = not $World.standing(target)
	if rebuilding and restored == maximum:
		site_blocked = not Rebuild.clear_site($World, target, [nao] + runners)
		if site_blocked:
			return
	shared_bp -= Preset.REPAIR.cost
	$World.show_health(target, restored)
	events.append([ticks, "rebuild" if rebuilding else "repair", target, restored, shared_bp])
	if rebuilding and restored == maximum:
		if target == Preset.BREACH_WALL:
			$World.mark_breach = false
		for runner in runners:
			_contact(runner)
	if restored == maximum:
		_cancel_repair()


func _repair_hint() -> String:
	var binding := "RB / R1" if controls.using_pad else "E"
	var hp: int = $World.hp[repair_target]
	var action := "Repair" if $World.standing(repair_target) else "Rebuild"
	var status := "Hold %s" % binding
	if shared_bp < Preset.REPAIR.cost:
		status += "   •   Need %d BP" % Preset.REPAIR.cost
	elif site_blocked:
		status = "Clear the site"
	elif not controls.movement().is_zero_approx():
		status += "   •   Stand still"
	elif controls.repair_held:
		status = "%s   •   %d BP per step" % [binding, Preset.REPAIR.cost]
	return "%s   %d/%d HP    %s" % [action, hp, Preset.durability(repair_target), status]


func _update_hud() -> void:
	$HUD/Rewards.visible = not quiet or street.scenario == "Combat" or street.maintenance()
	$HUD/Rewards/XP.text = "XP  %d" % xp
	$HUD/Rewards/BP.text = "Team BP  %d" % shared_bp
	var entry := street != null and street.entry_index >= 0
	if entry:
		$HUD/MapBackground/MapName.text = street.entry_status()
	elif street:
		$HUD/MapBackground/MapName.text = "%s  /  %s  /  %d HP" % [
			street.scenario, ["Nao", "Tall", "Pad"][street.frame_index], player_hp]
	else:
		$HUD/MapBackground/MapName.text = "NAO    %d / %d HP" % [player_hp, Preset.NAO_HP]
	nao.modulate = Color("ff9494") if ticks < immune_until else Color.WHITE
	if controls.disconnected:
		$HUD/PromptBackground/Prompt.text = "Reconnect pad + press A to rejoin   /   WASD to play"
	elif not core_alive():
		$HUD/PromptBackground/Prompt.text = "Core down    •    Repairs offline"
	elif repair_target.has_area():
		$HUD/PromptBackground/Prompt.text = _repair_hint()
		if street and street.scenario in ["Breach", "Turret"]:
			$HUD/PromptBackground/Prompt.text += "\n" + street.rebuild_hint(controls.using_pad)
		elif street:
			$HUD/PromptBackground/Prompt.text += (
				"\nLB Frame    View Reset    D-pad Other tests" if controls.using_pad
				else "\nF Frame    M Reset    H Contact    R Routes")
	elif street and street.scenario in ["Breach", "Turret"]:
		$HUD/PromptBackground/Prompt.text = street.rebuild_hint(controls.using_pad)
	elif street and street.scenario == "Repair":
		$HUD/PromptBackground/Prompt.text = (
			"View   Reset repair    LB   Frame    D-pad   Other tests" if controls.using_pad
			else "M   Reset repair    F   Frame    H   Contact    R   Routes")
	elif entry:
		$HUD/PromptBackground/Prompt.text = (
			"A Next lane    B Step 1 px    R3 Reset    LB Padding\nX Outlines    D-pad Other tests    Start Menu" if controls.using_pad
			else "E Next lane    Space Step 1 px    C Reset    F Padding\nG Outlines    H Contact    R Routes    B Breach    C Turret    Esc Menu")
	elif street:
		$HUD/PromptBackground/Prompt.text = (
			"X Outlines    Y Push    LB Frame    RB Window    A Entry    L3 Combat    View Repair\nD-pad    Up Contact    Left Routes    Right Swap    Down Breach    R3 Turret    Start Menu" if controls.using_pad
			else "G Outlines    P Push    F Frame    V Window    E Entry    K Combat    M Repair\nH Contact    R Routes    T Swap    B Breach    C Turret    Esc Menu")
	elif controls.using_pad:
		$HUD/PromptBackground/Prompt.text = "Left stick   Move     Right stick   Aim     Start   Menu"
	else:
		$HUD/PromptBackground/Prompt.text = "WASD   Move     Mouse   Aim     Esc   Menu"
	for panel in $HUD.get_children():
		var home: Rect2 = panel.get_meta("home")
		var shift := 0
		if entry and panel == $HUD/ClockBackground:
			shift = 80
		elif entry and panel == $HUD/PromptBackground:
			shift = -76
		elif home.grow(32).has_point(nao.position):
			shift = -600 if home.position.y > 360 else 600
		panel.position.y = home.position.y + shift


func _dispatch() -> void:
	if not schedule_valid:
		return
	for i in Preset.WAVES.size():
		var wave: Dictionary = Preset.WAVES[i]
		while spawned[i] < wave.count and ticks >= wave.tick + spawned[i] * wave.spacing:
			spawned[i] += 1
			var lane: String = wave.lane
			var variant: Dictionary = Preset.ENEMIES[wave.enemy]
			var approach: Dictionary = Preset.ENTRY[lane]
			var offset: Vector2 = approach.direction.orthogonal() * rng.randi_range(-12, 12)
			var spawn: Vector2 = approach.start + offset
			if not $World.entry_error(lane, variant, spawn, [variant.sprite]).is_empty():
				spawn = approach.start
			var error := spawn_entry(lane, variant, spawn, false)
			if not error.is_empty():
				push_warning(error)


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
	xp = 0
	shared_bp = 0
	pickups.clear()
	turret_ready.clear()
	swing_ready = ticks
	$World/Combat.beams.clear()
	$World/Combat.flights.clear()
	$World/Combat.swing_tick = ticks - $World/Combat.SWING_TICKS
	$World/Combat.refresh()


func _attacks() -> void:
	var hits: Array[Dictionary] = []
	if ticks >= swing_ready:
		swing_ready = ticks + Preset.NAGINATA.interval
		$World/Combat.swing_tick = ticks
		$World/Combat.swing_aim = nao.aim
		for runner in runners:
			if Attacks.swept($World, nao.position, nao.aim, runner.ground.hitbox()):
				hits.append({"target": runner, "damage": Preset.NAGINATA.damage, "source": "nao"})
	for turret in Preset.TURRETS:
		if not $World.standing(turret) or ticks < turret_ready.get(turret, 0):
			continue
		var target := Attacks.nearest($World, turret, runners, Preset.TURRET_GUN.reach)
		if not target:
			continue
		turret_ready[turret] = ticks + Preset.TURRET_GUN.interval
		$World/Combat.fire(ticks, Rect2(turret).get_center(), target.ground.hitbox().get_center())
		var source: String = "west_turret" if turret == Preset.TURRETS[0] else "east_turret"
		hits.append({"target": target, "damage": Preset.TURRET_GUN.damage, "source": source})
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
		# Keep both icons distinct even when the kill straddles a map edge.
		var center := runner.position.round().clamp(Vector2(6, 14), Vector2(Preset.BOUNDS.end) - Vector2(6, 14))
		for kind in ["xp", "bp"]:
			var point := center + Vector2(0, -8 if kind == "xp" else 8)
			pickups.append({"kind": kind, "point": point, "amount": runner.definition[kind], "serial": runner.serial})
			events.append([ticks, "drop", runner.serial, kind, point])
	var loose: Array[Dictionary] = []
	for token in pickups:
		if nao.position.distance_squared_to(token.point) > Preset.PICKUP_REACH * Preset.PICKUP_REACH:
			loose.append(token)
			continue
		$World/Combat.collect(ticks, token)
		if token.kind == "xp":
			xp += token.amount
		else:
			shared_bp += token.amount
		events.append([ticks, "collect", token.serial, token.kind, token.amount])
	pickups = loose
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
			_damage_structure(rect, runner.definition.melee, runner.serial)


func _contact(runner: Runner) -> void:
	if runner.manual_entry or (street and street.scenario == "Routes"):
		return
	if ticks < immune_until or ticks < runner.contact_ready:
		return
	if not runner.pushed_contact and not runner.touching(nao.ground.hitbox()):
		return
	immune_until = ticks + Preset.IMMUNITY
	runner.contact_ready = ticks + runner.definition.contact_interval
	player_hp = maxi(0, player_hp - runner.definition.contact)
	events.append([ticks, "contact", runner.serial, player_hp])
	if player_hp == 0 and not defeated:
		defeated = true
		set_physics_process(false)
		events.append([ticks, "defeat"])
		defeat.emit()
