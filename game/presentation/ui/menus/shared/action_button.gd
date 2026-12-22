@tool
extends Button

# Layout authors name intent here; controllers never depend on a button path.
signal action_requested(action: StringName, payload: Dictionary)

@export var action: StringName
@export var payload: Dictionary = {}


func _ready() -> void:
	if not Engine.is_editor_hint():
		pressed.connect(_request)


func _request() -> void:
	action_requested.emit(action, payload.duplicate(true))
