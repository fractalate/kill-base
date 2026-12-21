extends Node

const ContentSource := preload("res://core/content_registry/content.gd")
const Screen := preload("res://presentation/ui/menus/menu_screen.gd")
const Router := preload("res://presentation/ui/menus/menu_router.gd")
const PauseFlow := preload("res://presentation/ui/menus/pause_flow.gd")

@export var launcher: Screen
@export var pause_screen: Screen
@export var menu_layer: CanvasLayer
@export var pause_policy: PauseFlow

var Content: ContentSource = ContentSource.prototype()
var modes: Array[Script] = []
var selected_map_id := ""
var run: Node
var started := false
var multiplayer_run := false
var pad := false
var menu_device := -1
var router := Router.new()
var pause_flow: PauseFlow
var feedback := ""


func setup() -> void:
	selected_map_id = Content.arena.id
	pad = not Input.get_connected_joypads().is_empty()
	# Resources are authoring policy; mutable screen state is owned per menu instance.
	pause_flow = pause_policy.duplicate(true)
	launcher.action_requested.connect(_on_action)
	pause_screen.action_requested.connect(_on_action)
	_select_preset()


func _new_run(_mode: Script = null) -> bool:
	return false


func _row(action: StringName, label: String, payload: Dictionary = {}) -> Dictionary:
	return {"action": action, "label": label, "payload": payload}


func _present() -> void:
	menu_layer.visible = router.screen != &"playing"
	launcher.visible = router.screen == &"launcher"
	pause_screen.visible = router.screen in [&"pause", &"defeat"]
	if not menu_layer.visible:
		return
	var actions: Array = []
	var title := "Kill Base"
	var preferred: StringName = &""
	var details := "BUILD  %s     /     SEED  %d" % [
		ProjectSettings.get_setting("application/config/version"), run.run_seed]
	if router.screen == &"launcher":
		details = "Prototype launcher  •  " + details
		for i in modes.size():
			var mode := modes[i]
			if mode:
				actions.append(_row(&"launch_scenario", mode.TITLE, {"index": i}))
		for map in ContentSource.catalog().map_choices(Content.setting.id):
			actions.append(_row(&"launch_map", map.name, {"map_id": map.id}))
		launcher.present({"heading": title, "details": details, "actions": actions, "hint": _hint()})
		return
	if router.screen == &"defeat":
		title = "Defeat"
		preferred = &""
		actions = [_row(&"request_restart", "Restart run"), _row(&"open_launcher", "Select preset")]
	elif pause_flow.state == &"confirm_restart":
		title = "Restart run?"
		details = "Restart %s with the same seed. Current run progress will be lost." % run.Content.arena.data.name
		actions = [_row(&"confirm", "Restart"), _row(&"cancel", "Cancel")]
		preferred = pause_flow.focus
	else:
		title = "Paused"
		actions = [_row(&"resume", "Resume"), _row(&"request_restart", "Restart run"), _row(&"open_launcher", "Select preset")]
		var mode: Script = run.scenario_script
		if mode != null and mode.available(run):
			actions.append(_row(&"scenario_action", mode.ACTION))
		preferred = pause_flow.focus
	pause_screen.present({"heading": title, "details": details, "actions": actions, "hint": _hint(), "focus_context": &"defeat" if router.screen == &"defeat" else pause_flow.state}, preferred)


func _show_defeat() -> void:
	router.screen = &"defeat"
	pause_flow.reset()
	_present()


func _show_menu() -> void:
	if started and not run.defeated:
		run.set_menu_open(true)
		router.complete(&"open_pause")
		pause_flow.reset()
	_present()


func _resume() -> void:
	if not started:
		run.start(multiplayer_run and not run.extension)
		started = true
	run.set_menu_open(false)
	if pad and menu_device >= 0:
		run.controls.device = menu_device
		run.controls.using_pad = true
		run.controls.disconnected = false


func _select_preset() -> void:
	if not _execute(&"open_launcher", {}):
		return
	router.complete(&"open_launcher")
	pause_flow.reset()
	_present()


func _execute(effect: StringName, payload: Dictionary) -> bool:
	# Domain adapter: layout, focus and navigation never authorize an operation.
	match effect:
		&"open_pause": run.set_menu_open(true)
		&"resume": _resume()
		&"launch_map":
			var previous := selected_map_id
			selected_map_id = payload.get("map_id", "")
			if not _new_run(null):
				selected_map_id = previous
				return false
			started = false
			_resume()
		&"launch_scenario":
			var index: int = payload.get("index", -1)
			if index < 0 or index >= modes.size() or modes[index] == null:
				feedback = "Scenario is unavailable."
				return false
			selected_map_id = Content.arena.id
			if not _new_run(modes[index]):
				return false
			started = false
			_resume()
		&"restart":
			if not _new_run(run.scenario_script):
				return false
			started = false
			_resume()
		&"open_launcher":
			var previous := selected_map_id
			selected_map_id = Content.arena.id
			if not _new_run(modes.front()):
				selected_map_id = previous
				return false
			started = false
		&"scenario_action":
			var mode: Script = run.scenario_script
			if mode == null or not mode.available(run):
				feedback = "Action is unavailable."
				return false
			mode.perform(run)
			_resume()
		_: return false
	return true


func _on_action(action: StringName, payload: Dictionary = {}) -> void:
	feedback = ""
	var effect: StringName
	if router.screen == &"pause":
		effect = pause_flow.handle(action)
	else:
		effect = router.effect(action)
	if effect != &"" and _execute(effect, payload):
		router.complete(effect)
		if router.screen == &"pause":
			pause_flow.reset()
	_present()


func _hint() -> String:
	if not feedback.is_empty():
		return feedback
	var hint := "A / ×   Select" if pad else "Enter   Select"
	if router.screen == &"pause":
		hint += "      B / ○   Back" if pad else "      Esc   Back"
	return hint


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		menu_device = event.device
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
	elif event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		pad = event is InputEventJoypadButton
	if launcher.visible:
		launcher.hint.text = _hint()
	elif pause_screen.visible:
		pause_screen.hint.text = _hint()
	if not started or run.defeated:
		return
	if event.is_action_pressed("pause_menu") or (menu_layer.visible and event.is_action_pressed("ui_cancel")):
		_on_action(&"cancel" if menu_layer.visible else &"pause")
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	# Screen/action connections are node-owned. Explicitly release external run subscription.
	if is_instance_valid(run) and run.defeat.is_connected(_show_defeat):
		run.defeat.disconnect(_show_defeat)
