extends Node

const Preset := preload("res://content/crosswalk/p01.gd")

@onready var nao := $World/Nao
var controls := preload("res://scripts/local_input.gd").new(1)
var _menu_open := true
var _focused := true
var ticks := 0
var _multiplayer_run := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	Input.joy_connection_changed.connect(_connection_changed)
	for panel in $HUD.get_children():
		panel.set_meta("home", panel.get_rect())
	rng.seed = Preset.SEED
	set_physics_process(false)


func start(is_multiplayer_run: bool) -> void:
	# Session mode stays fixed even if a player disconnects.
	_multiplayer_run = is_multiplayer_run
	$HUD.visible = true
	set_physics_process(true)


func set_test_menu_open(open: bool) -> void:
	_menu_open = open
	controls.clear_held()
	if not _multiplayer_run:
		set_physics_process(not open)


func _connection_changed(id: int, connected: bool) -> void:
	if not connected:
		controls.disconnect_pad(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		controls.clear_held()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _input(event: InputEvent) -> void:
	if _focused and not _menu_open:
		controls.handle(event)


func _physics_process(_delta: float) -> void:
	nao.velocity = controls.movement() * Preset.MOVE_SPEED
	nao.move_and_slide()
	controls.update_aim(nao.position)
	nao.point_toward(controls.aim)
	_update_hud()
	ticks += 1
	var rate := Engine.physics_ticks_per_second
	if ticks % rate == 0:
		@warning_ignore("integer_division")
		var seconds := ticks / rate
		@warning_ignore("integer_division")
		$HUD/ClockBackground/Clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]


func _update_hud() -> void:
	if controls.disconnected:
		$HUD/PromptBackground/Prompt.text = "Reconnect pad + press A to rejoin   /   WASD to play"
	elif controls.using_pad:
		$HUD/PromptBackground/Prompt.text = "Left stick   Move     Right stick   Aim     Start   Menu"
	else:
		$HUD/PromptBackground/Prompt.text = "WASD   Move     Mouse   Aim     Esc   Menu"
	for panel in $HUD.get_children():
		var home: Rect2 = panel.get_meta("home")
		var shift := 0
		if home.grow(32).has_point(nao.position):
			shift = -600 if home.position.y > 360 else 600
		panel.position.y = home.position.y + shift
