extends Control

signal action_requested(action: StringName, payload: Dictionary)

const ActionButton := preload("res://presentation/ui/menus/action_button.gd")
const FocusPolicy := preload("res://presentation/ui/menus/focus_policy.gd")

# Inspector references survive moving nodes within the scene.
@export var heading: Label
@export var details: Label
@export var hint: Label
@export var panel: Control
@export var buttons: Array[ActionButton] = []
@export var choices_container: Container
@export var choice_scene: PackedScene
@export var focus_policy: FocusPolicy
var _choices: Array[ActionButton] = []


func _ready() -> void:
	for button in buttons:
		button.action_requested.connect(_forward)


func present(model: Dictionary, preferred_focus: StringName = &"") -> void:
	heading.text = model.get("heading", "")
	details.text = model.get("details", "")
	hint.text = model.get("hint", "")
	# Dispose old connections immediately; queued nodes must not retain live actions.
	for button in _choices:
		button.action_requested.disconnect(_forward)
		button.get_parent().remove_child(button)
		button.queue_free()
	_choices.clear()
	for button in buttons:
		button.hide()
	for row in model.get("actions", []):
		var button: ActionButton
		for authored in buttons:
			if authored.action == row.action:
				button = authored
				break
		if button == null:
			assert(choices_container != null and choice_scene != null)
			button = choice_scene.instantiate() as ActionButton
			button.action = row.action
			choices_container.add_child(button)
			button.action_requested.connect(_forward)
			_choices.append(button)
		button.text = row.label
		button.payload = row.get("payload", {}).duplicate(true)
		button.disabled = not row.get("enabled", true)
		button.show()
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
