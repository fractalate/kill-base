extends LineEdit

@export var action: StringName = &"display_name"
var disabled: bool:
	get: return not editable
