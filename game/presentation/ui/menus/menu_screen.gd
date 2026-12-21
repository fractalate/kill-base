extends Control

signal action_requested(action: StringName, payload: Dictionary)

const ActionButton := preload("res://presentation/ui/menus/action_button.gd")
const FocusPolicy := preload("res://presentation/ui/menus/focus_policy.gd")

@export var heading: Label
@export var details: Label
@export var hint: Label
@export var panel: Control
# Only catalog/list screens opt into generated choices. Authored buttons are never generated.
@export var choices_container: Container
@export var choice_scene: PackedScene
@export var focus_policy: FocusPolicy
var _choices: Array[ActionButton] = []
var _authored := {}
var _warnings := {}
var buttons: Array[ActionButton]:
	get:
		var found: Array[ActionButton] = []
		for node in find_children("*", "Button", true, false):
			if node is ActionButton and not _choices.has(node) and not node.is_queued_for_deletion():
				found.append(node)
		return found


func _ready() -> void:
	for button in buttons:
		_authored[button] = {"label": button.text, "visible": button.visible,
			"enabled": not button.disabled, "payload": button.payload.duplicate(true)}
		button.action_requested.connect(_forward)


func present(model: Dictionary, preferred_focus: StringName = &"") -> void:
	heading.text = model.get("heading", "")
	details.text = model.get("details", "")
	hint.text = model.get("hint", "")
	# State can update existing controls, but cannot require or recreate a deleted control.
	var states: Dictionary = model.get("action_states", {})
	for action in states:
		if button_for(action) == null:
			warn_once("missing:" + String(action), "No authored button for action '%s'; state update ignored." % action)
	for button in buttons:
		var state: Dictionary = _authored[button].duplicate(true)
		state.merge(states.get(button.action, {}), true)
		button.text = state.label
		button.visible = state.visible
		button.disabled = not state.enabled
		button.payload = state.payload.duplicate(true)
	for button in _choices:
		button.action_requested.disconnect(_forward)
		button.get_parent().remove_child(button)
		button.queue_free()
	_choices.clear()
	# Lists alone are data-driven. Static action states never create list entries.
	for row in model.get("choices", []):
		if choices_container == null or choice_scene == null:
			warn_once("choices", "Choices supplied without a list container/choice scene; list ignored.")
			break
		var button := choice_scene.instantiate() as ActionButton
		button.action = row.action
		button.text = row.label
		button.payload = row.get("payload", {}).duplicate(true)
		button.disabled = not row.get("enabled", true)
		choices_container.add_child(button)
		button.action_requested.connect(_forward)
		_choices.append(button)
	focus_policy.apply(all_buttons(), preferred_focus, model.get("focus_context", &""))


func all_buttons() -> Array:
	return buttons + _choices


func button_for(action: StringName, payload: Dictionary = {}) -> ActionButton:
	for button in all_buttons():
		if button.action == action and (payload.is_empty() or button.payload == payload):
			return button
	return null


func _forward(action: StringName, payload: Dictionary) -> void:
	if is_visible_in_tree():
		action_requested.emit(action, payload.duplicate(true))


func warn_once(key: String, message: String) -> void:
	if not _warnings.has(key):
		_warnings[key] = true
		push_warning("%s: %s" % [name, message])
