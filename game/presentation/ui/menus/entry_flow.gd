extends Node

const ContentSource := preload("res://core/content_registry/content.gd")
const Screen := preload("res://presentation/ui/menus/shared/menu_screen.gd")
const Router := preload("res://presentation/ui/menus/menu_router.gd")
const PauseFlow := preload("res://presentation/ui/menus/pause/pause_flow.gd")
const Draft := preload("res://presentation/ui/menus/solo/solo_draft.gd")
const DeviceProfile := preload("res://core/persistence/device_profile.gd")
const Participant := preload("res://gameplay/defenders/participant.gd")

@export var device_profile: DeviceProfile
@export var options_screen: Screen
@export var launcher: Screen
@export var setting_screen: Screen
@export var map_screen: Screen
@export var defender_screen: Screen
@export var configure_screen: Screen
@export var debug_screen: Screen
@export var profile_screen: Screen
@export var profile_demo: Resource
@export var debug_pause_screen: Screen
@export var building_screen: Screen
@export var building_policy: Resource
@export var pause_screen: Screen
@export var menu_layer: CanvasLayer
@export var pause_policy: PauseFlow

var catalog: ContentSource.Catalog = ContentSource.catalog()
var draft := Draft.new()
var selected_map_id: String:
	get: return draft.map_id
var modes: Array[Script] = []
var run: Node
var started := false
var pad := false
var menu_device := -1
var router := Router.new()
var pause_flow: PauseFlow
var feedback := ""
var configure_seed := 1
var configure_fire_spread := false
var options_draft := {}
var debug_run := false
var _configured := false
var _building_id := ""
var _building_anchor := Vector2.INF
var _last_choice_sequence := 0
var _building_command_sequence := 0
var _menu_participant: Participant


func screens() -> Array:
	return [options_screen, launcher, setting_screen, map_screen, defender_screen, configure_screen,
		debug_screen, profile_screen, debug_pause_screen, pause_screen, building_screen]


func setup() -> void:
	device_profile.initialize()
	draft.initialize(catalog)
	pad = not Input.get_connected_joypads().is_empty()
	pause_flow = pause_policy.duplicate(true)
	profile_demo = profile_demo.duplicate(true)
	for screen in screens():
		screen.action_requested.connect(_on_action)
	_configured = true
	_present()


func _new_run(_mode: Script = null) -> bool:
	return false


func _row(action: StringName, label: String, payload: Dictionary = {}) -> Dictionary:
	return {"action": action, "label": label, "payload": payload}


func _active_screen() -> Screen:
	return {&"options": options_screen, &"main": launcher, &"setting": setting_screen, &"map": map_screen,
		&"defender": defender_screen, &"configure": configure_screen, &"debug": debug_screen,
		&"profile_demo": profile_screen,
		&"pause": pause_screen, &"defeat": pause_screen,
		&"building": building_screen, &"debug_pause": debug_pause_screen, &"debug_defeat": debug_pause_screen}.get(router.screen)


func _name(id: String) -> String:
	return catalog.record(id).get("data", {}).get("name", id)


func _summary() -> String:
	return "%s  /  %s\n%s  •  Seed %d" % [_name(draft.setting_id), _name(draft.map_id), _name(draft.defender_id), draft.seed]


func _present() -> void:
	menu_layer.visible = router.screen != &"playing"
	var active := _active_screen()
	for screen in screens():
		screen.visible = screen == active
	if active == null:
		return
	var model := {"hint": _hint(), "focus_context": router.screen}
	var choices: Array = []
	match router.screen:
		&"options":
			model.heading = "Options"
			model.details = "Save to keep these settings after closing. Cancel / Back discards edits."
			model.preferences = options_draft
			model.available = device_profile.available
			model.action_states = {
				&"toggle_fullscreen": {"label": "Fullscreen: On" if options_draft.get("fullscreen", false) else "Fullscreen: Off", "enabled": device_profile.available},
				&"save_options": {"enabled": device_profile.available},
				&"reload_options": {"visible": device_profile.needs_reload},
			}
		&"profile_demo":
			model.merge(profile_demo.model(), true)
		&"building":
			var record: Dictionary = run.get_node("World").buildings.snapshot(_building_id)
			model.heading = "P%d • %s • Level %d" % [_menu_participant.round_number, _building_id, record.level]
			model.details = "Upgrade paid. Choose a path; combat continues."
			for path in record.pending:
				var effect: Dictionary = record.pending[path]
				var detail := "%d base max HP" % effect.max_hp
				if not effect.gun.is_empty():
					detail += " • %s base damage / %.2fs" % [str(effect.gun.damage), effect.gun.interval / 60.0]
				choices.append(_row(&"choose_building_path", "%s • %s" % [effect.label, detail],
					{"building_id": _building_id, "path": path, "level": record.level}))
			model.choices = choices
			model.hint = "Move to leave • Hold F / LB nearby to return • Esc / B choose later"
		&"main":
			model.heading = "Kill Base"
			model.details = "Single Player is available offline.\nMultiplayer and Store are not available in this build."
		&"setting", &"map", &"defender":
			var entries: Array
			var action: StringName
			var field: String
			match router.screen:
				&"setting":
					entries = catalog.setting_choices()
					action = &"pick_setting"
					field = "setting_id"
					model.heading = "Choose setting"
				&"map":
					entries = catalog.map_choices(draft.setting_id)
					action = &"pick_map"
					field = "map_id"
					model.heading = "Choose map"
				&"defender":
					entries = catalog.defender_choices(draft.setting_id)
					action = &"pick_defender"
					field = "defender_id"
					model.heading = "Choose Defender"
			for entry in entries:
				choices.append(_row(action, entry.name, {field: entry.id}))
			model.choices = choices
			model.selected_payload = {field: draft.get(field)}
			model.details = _summary()
			if router.screen == &"defender":
				model.action_states = {&"start": {"enabled": not entries.is_empty()}}
		&"configure":
			model.heading = "Configure Run"
			model.action_states = {&"toggle_fire_spread": {"label": "Enemy Fire Spread to Defenders: " + ("On" if configure_fire_spread else "Off")}}
			model.details = "Run seed: %d\nThe same seed repeats the encounter randomness.\nStage • Standard challenge" % configure_seed
		&"debug":
			model.heading = "DEBUG"
			model.details = "Optional playtests and controlled system fixtures"
			for i in modes.size():
				choices.append(_row(&"launch_scenario", modes[i].TITLE, {"index": i}))
			model.choices = choices
		&"pause", &"defeat", &"debug_pause", &"debug_defeat":
			var defeated := router.screen in [&"defeat", &"debug_defeat"]
			model.heading = "Defeat" if defeated else "Paused"
			if not defeated and _menu_participant and run.context.config.play_mode == "multiplayer":
				model.heading = "P%d %s menu" % [_menu_participant.round_number, _menu_participant.definition.name]
			model.details = "%s\nSeed %d" % [_name(run.context.config.map_id), run.context.config.seed]
			model.action_states = {&"resume": {"visible": not defeated}}
			if debug_run:
				var mode: Script = run.scenario_script
				model.action_states[&"scenario_action"] = {"visible": not defeated and mode.available(run), "label": mode.ACTION}
	active.present(model)


func _process(_delta: float) -> void:
	if not started or not is_instance_valid(run) or run.context == null or run.context.closed:
		return
	if router.screen == &"building":
		if not run.building_work.can_choose(_menu_participant, _building_id) or not _menu_participant.actor.position.is_equal_approx(_building_anchor):
			_close_building_menu()
		return
	if router.screen != &"playing":
		return
	var requests: Array = run.building_work.choice_requests.duplicate(true)
	requests.sort_custom(func(a, b): return a.sequence < b.sequence)
	for request in requests:
		if request.sequence <= _last_choice_sequence:
			continue
		_last_choice_sequence = request.sequence
		for participant in run.participants:
			if participant.id.serial == request.participant_id and run.local_inputs.has(participant.slot) and run.building_work.can_choose(participant, request.building_id):
				_menu_participant = participant
				_building_id = request.building_id
				_building_anchor = participant.actor.position
				router.screen = &"building"
				_present()
				return


func _building_command_completed(sequence: int, result: RefCounted) -> void:
	if sequence != _building_command_sequence or _building_command_sequence == 0:
		return
	_building_command_sequence = 0
	if router.screen != &"building":
		return
	if result.accepted:
		_close_building_menu()
	else:
		feedback = String(result.code)
		_present()


func _close_building_menu() -> void:
	_menu_participant = null
	_building_id = ""
	router.screen = &"playing"
	_present()


func _show_defeat() -> void:
	_menu_participant = null
	router.screen = &"debug_defeat" if debug_run else &"defeat"
	_present()


func _show_menu() -> void:
	if started and not run.defeated:
		# Programmatic pause actions retain the primary-seat default.
		if _menu_participant == null:
			_menu_participant = run.participants[0]
		run.set_menu_open(true, _menu_participant.id)
		router.screen = &"debug_pause" if debug_run else &"pause"
	_present()


func _resume() -> void:
	if not started:
		run.start(false)
		started = true
		run.context.command_completed.connect(_building_command_completed)
	run.set_menu_open(false, _menu_participant.id if _menu_participant else null)
	var input = run.local_inputs.get(_menu_participant.slot) if _menu_participant else run.controls
	if input and input.pad_enabled and pad and menu_device >= 0 and (input.assigned_device < 0 or input.assigned_device == menu_device):
		input.device = menu_device
		input.using_pad = true
		input.disconnected = false
	_menu_participant = null


func _release_run() -> void:
	_menu_participant = null
	_building_id = ""
	_last_choice_sequence = 0
	_building_command_sequence = 0
	if is_instance_valid(run):
		if run.defeat.is_connected(_show_defeat):
			run.defeat.disconnect(_show_defeat)
		if run.context:
			run.context.shutdown()
		remove_child(run)
		run.queue_free()
	run = null
	started = false


func _selection_destination() -> StringName:
	if catalog.map_choices(draft.setting_id).size() != 1:
		return &"map"
	return &"defender"


func _execute(effect: StringName, payload: Dictionary) -> bool:
	# Only invoked semantic actions reach this domain adapter.
	match effect:
		&"dismiss_building": _close_building_menu()
		&"choose_building_path":
			var command := preload("res://core/session/command.gd").new(run.context.id, _menu_participant.id,
				&"buildings", &"choose", payload)
			if _building_command_sequence != 0:
				return false
			_building_command_sequence = run.context.enqueue(command)
		&"options":
			options_draft = device_profile.preferences()
			router.visit(&"options")
		&"edit_display_name":
			device_profile.clear_edit_feedback()
			options_draft.display_name = payload.get("value", "")
		&"toggle_fullscreen":
			device_profile.clear_edit_feedback()
			options_draft.fullscreen = not options_draft.fullscreen
		&"save_options": return device_profile.save_preferences(options_draft)
		&"reload_options":
			device_profile.reload()
			options_draft = device_profile.preferences()
		&"single_player":
			router.visit(&"setting" if catalog.setting_choices().size() != 1 else _selection_destination())
		&"pick_setting":
			if not draft.select_setting(payload.get("setting_id", ""), catalog):
				return _reject("Setting is unavailable.")
			router.visit(_selection_destination())
		&"pick_map":
			if not draft.select_map(payload.get("map_id", ""), catalog):
				return _reject("Map is unavailable.")
			router.visit(&"defender")
		&"pick_defender":
			if not draft.select_defender(payload.get("defender_id", ""), catalog):
				return _reject("Defender is unavailable.")
		&"configure":
			configure_seed = draft.seed
			configure_fire_spread = draft.enemy_fire_spread_to_defenders
			router.visit(&"configure")
		&"adjust_seed":
			configure_seed = clampi(configure_seed + int(payload.get("delta", 0)), 1, 2147483647)
		&"toggle_fire_spread":
			configure_fire_spread = not configure_fire_spread
		&"apply_config":
			draft.seed = configure_seed
			draft.enemy_fire_spread_to_defenders = configure_fire_spread
			router.back()
		&"back":
			if router.screen == &"options":
				options_draft.clear()
				device_profile.clear_edit_feedback()
			router.back()
		&"start":
			if not _new_run():
				return false
			debug_run = false
			_resume()
		&"open_debug": router.visit(&"debug")
		&"open_profile_demo":
			profile_demo.open()
			router.visit(&"profile_demo")
		&"profile_new_pair", &"profile_award_a", &"profile_award_b", &"profile_retry", &"profile_reload", \
		&"profile_preferences", &"profile_interrupt", &"profile_recover", &"profile_reset":
			return profile_demo.handle(effect)
		&"launch_scenario":
			var index: int = payload.get("index", -1)
			if index < 0 or index >= modes.size():
				return _reject("Scenario is unavailable.")
			if not _new_run(modes[index]):
				return false
			debug_run = true
			_resume()
		&"open_launcher":
			_release_run()
			debug_run = false
			# Restore the real visited selection path, retaining all draft values.
			router.history.assign([&"main"])
			if catalog.setting_choices().size() != 1:
				router.history.append(&"setting")
			router.screen = _selection_destination()
		&"return_debug":
			_release_run()
			debug_run = false
			router.history.assign([&"main"])
			router.screen = &"debug"
		&"open_pause": _show_menu()
		&"resume": _resume()
		&"scenario_action":
			var mode: Script = run.scenario_script
			if mode == null or not mode.available(run):
				return _reject("Action is unavailable.")
			_resume()
			mode.perform(run)
			if run.defeated:
				_show_defeat()
				return true
		&"quit": get_tree().quit()
		_:
			var message := "No command handler for '%s'." % effect
			var active := _active_screen()
			if active:
				active.warn_once("command:" + String(effect), message)
			return _reject(message)
	return true


func _reject(message: String) -> bool:
	feedback = message
	return false


func _on_action(action: StringName, payload: Dictionary = {}) -> void:
	feedback = ""
	var effect: StringName = building_policy.handle(action) if router.screen == &"building" else (pause_flow.handle(action) if router.screen == &"pause" else router.effect(action))
	if effect == &"unhandled":
		var screen := _active_screen()
		if screen:
			screen.warn_once("handler:" + String(action), "No handler for action '%s'; action ignored." % action)
	elif effect != &"" and _execute(effect, payload):
		# _show_menu/defeat can select debug-specific destinations during dispatch.
		if effect != &"open_pause" and not (effect == &"scenario_action" and run.defeated):
			router.complete(effect)
	_present()


func _hint() -> String:
	if not feedback.is_empty():
		return feedback
	var hint := "A / ×   Select" if pad else "Enter   Select"
	if router.screen != &"main":
		hint += "      B / ○   Back" if pad else "      Esc   Back"
	if router.screen in [&"main", &"options"] and not device_profile.status.is_empty():
		hint = device_profile.status + "\n" + hint
	if router.screen == &"profile_demo" and not profile_demo.status.is_empty():
		hint = profile_demo.status + "\n" + hint
	return hint


func _input(event: InputEvent) -> void:
	if not _configured:
		return
	if _menu_participant and router.screen in [&"pause", &"debug_pause", &"building"]:
		if run.local_participant_for_event(event) != _menu_participant:
			# Run input has already reached the other seats. Stop it before GUI
			# focus/activation can let their devices operate this participant's menu.
			get_viewport().set_input_as_handled()
			return
	var back := event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_menu")
	if back and router.screen == &"playing":
		var participant = run.local_participant_for_event(event)
		if participant == null:
			get_viewport().set_input_as_handled()
			return
		_menu_participant = participant
	if event is InputEventJoypadButton and event.pressed:
		menu_device = event.device
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
	elif event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		pad = event is InputEventJoypadButton
	var active := _active_screen()
	if active:
		active.hint.text = _hint()
	if back:
		if router.screen == &"playing":
			_on_action(&"pause")
		elif router.screen != &"main":
			_on_action(&"cancel")
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if is_instance_valid(run) and run.defeat.is_connected(_show_defeat):
		run.defeat.disconnect(_show_defeat)
