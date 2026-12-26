extends "res://presentation/ui/menus/shared/menu_screen.gd"

@export var name_field: LineEdit


func _ready() -> void:
	super._ready()
	if name_field:
		name_field.text_changed.connect(func(value): _forward(&"edit_display_name", {"value": value}))
		name_field.text_submitted.connect(func(_value):
			var next := name_field.get_node_or_null(name_field.focus_next) as Control
			if next:
				next.grab_focus())


func focus_controls() -> Array:
	return all_buttons() + ([name_field] if name_field else [])


func present(model: Dictionary, preferred_focus: StringName = &"") -> void:
	var editing := name_field and name_field.has_focus()
	if name_field:
		var preferences: Dictionary = model.get("preferences", {})
		var value: String = preferences.get("display_name", "")
		if name_field.text != value:
			name_field.text = value
		name_field.editable = model.get("available", false)
	super.present(model, preferred_focus)
	if editing and name_field.editable:
		name_field.grab_focus()
