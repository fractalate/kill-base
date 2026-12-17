extends Node

const Preset := preload("res://content/crosswalk/p01.gd")

var ticks := 0
var _multiplayer_run := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = Preset.SEED
	set_physics_process(false)


func start(is_multiplayer_run: bool) -> void:
	# Session mode stays fixed even if a player disconnects.
	_multiplayer_run = is_multiplayer_run
	$HUD.visible = true
	set_physics_process(true)


func set_test_menu_open(open: bool) -> void:
	if not _multiplayer_run:
		set_physics_process(not open)


func _physics_process(_delta: float) -> void:
	ticks += 1
	var rate := Engine.physics_ticks_per_second
	if ticks % rate == 0:
		@warning_ignore("integer_division")
		var seconds := ticks / rate
		@warning_ignore("integer_division")
		$HUD/Clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]
