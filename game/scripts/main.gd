extends Node

const Run := preload("res://scenes/run.tscn")
const Preset := preload("res://content/crosswalk/p01.gd")

@onready var primary: Button = $Menu/Panel/Actions/Primary
@onready var restart: Button = $Menu/Panel/Actions/Restart
@onready var street: Button = $Menu/Panel/Actions/Street
@onready var presets: Button = $Menu/Panel/Actions/Presets
@onready var core_loss: Button = $Menu/Panel/Actions/CoreLoss
@onready var turret_test: Button = $Menu/Panel/Actions/TurretTest
var run: Node
var started := false
var multiplayer_run := false
var pad := false
var menu_device := -1


func _ready() -> void:
	pad = not Input.get_connected_joypads().is_empty()
	$Menu/Panel/Build.text = "BUILD  %s     /     SEED  %d" % [Preset.BUILD, Preset.SEED]
	for button in [primary, street, restart, presets, core_loss, turret_test]:
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color("ffbd51")
		button.add_theme_stylebox_override("focus", focus)
		button.add_theme_color_override("font_focus_color", Color("10192b"))
	primary.pressed.connect(_resume)
	restart.pressed.connect(_restart)
	street.pressed.connect(_start_street)
	presets.pressed.connect(_select_preset)
	core_loss.pressed.connect(_break_core)
	turret_test.pressed.connect(_test_turret)
	_new_run()
	_show_menu()


func _new_run(quiet := false) -> void:
	if run:
		remove_child(run)
		run.queue_free()
	run = Run.instantiate()
	run.quiet = quiet
	run.defeat.connect(_show_defeat)
	add_child(run)


func _show_defeat() -> void:
	$Menu.visible = true
	$Menu/Panel/Heading.text = "Test defeat"
	primary.hide()
	core_loss.hide()
	turret_test.hide()
	street.hide()
	presets.show()
	restart.show()
	restart.grab_focus()
	_update_hints()


func _show_menu() -> void:
	if started:
		run.set_test_menu_open(true)
	$Menu.visible = true
	$Menu/Panel/Heading.text = "Test menu" if started else "Kill Base"
	primary.show()
	primary.text = "Resume" if started else "P01    /    Giant Crosswalk"
	street.visible = not started
	presets.visible = started
	restart.visible = started
	turret_test.visible = started and run.quiet
	core_loss.visible = started and not run.quiet and run.core_alive()
	primary.grab_focus()
	_update_hints()


func _resume() -> void:
	if not started:
		run.start(multiplayer_run and not run.quiet)
		started = true
	run.set_test_menu_open(false)
	if pad and menu_device >= 0:
		run.controls.device = menu_device
		run.controls.using_pad = true
		run.controls.disconnected = false
	$Menu.visible = false
	_update_hints()


func _test_turret() -> void:
	run.street.start_turret_test()
	_resume()


func _break_core() -> void:
	run.test_core_loss()
	_resume()


func _select_preset() -> void:
	started = false
	_new_run()
	_show_menu()


func _start_street() -> void:
	_new_run(true)
	_resume()


func _restart() -> void:
	primary.show()
	started = false
	_new_run(run.quiet)
	_resume()


func _update_hints() -> void:
	var hint := "A / ×   Select" if pad else "Enter   Select"
	if started and not run.defeated:
		hint += "      B / ○   Back" if pad else "      Esc   Back"
	$Menu/Panel/Hint.text = hint


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		menu_device = event.device
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
		_update_hints()
	elif event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		pad = event is InputEventJoypadButton
		_update_hints()
	if not started or run.defeated:
		return
	if event.is_action_pressed("test_menu") or ($Menu.visible and event.is_action_pressed("ui_cancel")):
		if $Menu.visible:
			_resume()
		else:
			_show_menu()
		get_viewport().set_input_as_handled()
