extends Node

signal defeat

const StreetTest := preload("res://scripts/p03.gd")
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
	if street:
		street.pending.clear()


func _connection_changed(id: int, connected: bool) -> void:
	if not connected:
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
		if street:
			street.handle(event, controls.device)


func _physics_process(delta: float) -> void:
	ticks += 1
	_dispatch()
	nao.walk(controls.movement() * Preset.MOVE_SPEED)
	controls.update_aim(nao.position)
	nao.point_toward(controls.aim)
	if street:
		street.advance(nao)
	for runner in runners:
		runner.advance($World, nao.position, $World.hp[Preset.CORE] > 0, delta, nao.ground.size)
		if runner.first_visible($World.catalog):
			if runner.manual_entry:
				print("P03 ", runner.entry_lane, " first visible tick ", ticks, " at ", street.steps, " px")
			events.append([ticks, "first_visible", runner.serial, runner.entry_lane, runner.position])
	_resolve_hits()
	if street:
		street.after_hits()
	_update_hud()
	var rate := Engine.physics_ticks_per_second
	if ticks % rate == 0:
		@warning_ignore("integer_division")
		var seconds := ticks / rate
		@warning_ignore("integer_division")
		$HUD/ClockBackground/Clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]


func _update_hud() -> void:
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
	elif entry:
		$HUD/PromptBackground/Prompt.text = (
			"A Next lane    B Step 1 px    R3 Reset    LB Padding\nX Outlines    D-pad Other tests    Start Menu" if controls.using_pad
			else "E Next lane    Space Step 1 px    C Reset    F Padding\nG Outlines    H Contact    R Routes    B Breach    Esc Menu")
	elif street:
		$HUD/PromptBackground/Prompt.text = (
			"X Outlines    Y Push    LB Frame    RB Window    A Entry    Start Menu\nD-pad    Up Contact    Left Routes    Right Swap    Down Breach" if controls.using_pad
			else "G Outlines    P Push    F Frame    V Window    E Entry    Esc Menu\nH Contact    R Routes    T Swap    B Breach")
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
	runner.serial = runners.size()
	runner.position = spawn
	$World.add_child(runner)
	runner.begin_entry($World, lane, stepped)
	runners.append(runner)
	events.append([ticks, "spawn", runner.serial, lane, spawn])
	return ""


func _resolve_hits() -> void:
	for runner in runners:
		if runner.manual_entry:
			continue
		if not runner.destination.is_finite() and runner.touching(nao.ground.hitbox()) and ticks >= immune_until and ticks >= runner.contact_ready:
			immune_until = ticks + Preset.IMMUNITY
			runner.contact_ready = ticks + runner.definition.contact_interval
			player_hp = maxi(0, player_hp - runner.definition.contact)
			events.append([ticks, "contact", runner.serial, player_hp])
		var rect := runner.obstacle
		if rect.has_area() and $World.hp[rect] > 0 and ticks >= runner.melee_ready:
			runner.melee_ready = ticks + runner.definition.melee_interval
			var remaining := maxi(0, $World.hp[rect] - runner.definition.melee)
			$World.show_health(rect, remaining)
			events.append([ticks, "melee", runner.serial, rect, remaining])
	if player_hp == 0 and not defeated:
		defeated = true
		set_physics_process(false)
		events.append([ticks, "defeat"])
		defeat.emit()
