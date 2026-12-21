extends Node

var modes: Array[Script] = []
var choices: Array[Button] = []
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
var selected_map_id := ""

@onready var primary: Button = $Menu/Panel/Actions/Primary
@onready var restart: Button = $Menu/Panel/Actions/Restart
@onready var presets: Button = $Menu/Panel/Actions/Presets
@onready var action: Button = $Menu/Panel/Actions/Action
var run: Node
var started := false
var multiplayer_run := false
var pad := false
var menu_device := -1


func setup() -> void:
	selected_map_id = Content.arena.id
	pad = not Input.get_connected_joypads().is_empty()
	for mode in modes.slice(1):
		var button := primary.duplicate() as Button
		button.text = mode.TITLE if mode else Content.arena.data.name
		primary.get_parent().add_child(button)
		button.pressed.connect(_choose.bind(mode))
		choices.append(button)
	for map in ContentSource.catalog().map_choices(Content.setting.id):
		if map.id == Content.arena.id:
			continue # The existing ordinary-map action already represents the default.
		var button := primary.duplicate() as Button
		button.text = map.name
		button.set_meta("map_id", map.id)
		primary.get_parent().add_child(button)
		button.pressed.connect(_choose_map.bind(map.id))
		choices.append(button)
	for button in [primary, restart, presets, action] + choices:
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color("ffbd51")
		button.add_theme_stylebox_override("focus", focus)
		button.add_theme_color_override("font_focus_color", Color("10192b"))
	primary.pressed.connect(_resume)
	restart.pressed.connect(_restart)
	presets.pressed.connect(_select_preset)
	action.pressed.connect(_perform)
	_select_preset()


func _new_run(_mode: Script = null) -> void:
	pass


func _show_defeat() -> void:
	$Menu.visible = true
	$Menu/Panel/Heading.text = "Defeat"
	primary.hide()
	action.hide()
	for button in choices:
		button.hide()
	presets.show()
	restart.show()
	restart.grab_focus()
	_update_hints()


func _show_menu() -> void:
	if started:
		run.set_menu_open(true)
	$Menu.visible = true
	$Menu/Panel/Heading.text = "Paused" if started else "Kill Base"
	primary.show()
	$Menu/Panel/Build.text = "BUILD  %s     /     SEED  %d" % [
		ProjectSettings.get_setting("application/config/version"), run.run_seed]
	var mode: Script = run.scenario_script
	primary.text = "Resume" if started else (mode.TITLE if mode else run.Content.arena.data.name)
	for button in choices:
		button.visible = not started
	presets.visible = started
	restart.visible = started
	action.visible = started and mode != null and mode.available(run)
	if action.visible:
		action.text = mode.ACTION
	primary.grab_focus()
	_update_hints()


func _resume() -> void:
	if not started:
		run.start(multiplayer_run and not run.extension)
		started = true
	run.set_menu_open(false)
	if pad and menu_device >= 0:
		run.controls.device = menu_device
		run.controls.using_pad = true
		run.controls.disconnected = false
	$Menu.visible = false
	_update_hints()


func _perform() -> void:
	run.scenario_script.perform(run)
	_resume()


func _select_preset() -> void:
	started = false
	selected_map_id = Content.arena.id
	_new_run(modes.front())
	_show_menu()


func _choose(mode: Script) -> void:
	selected_map_id = Content.arena.id
	_new_run(mode)
	_resume()


func _choose_map(map_id: String) -> void:
	selected_map_id = map_id
	_new_run(null)
	_resume()


func _restart() -> void:
	primary.show()
	started = false
	_new_run(run.scenario_script)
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
	if event.is_action_pressed("pause_menu") or ($Menu.visible and event.is_action_pressed("ui_cancel")):
		if $Menu.visible:
			_resume()
		else:
			_show_menu()
		get_viewport().set_input_as_handled()
