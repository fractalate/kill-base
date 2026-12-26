extends Resource

@export var back_action: StringName = &"dismiss_building"


func handle(action: StringName) -> StringName:
	match action:
		&"cancel": return back_action
		&"choose_building_path": return &"choose_building_path"
	return &"unhandled"
