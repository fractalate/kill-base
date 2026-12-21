extends Resource

# Navigation policy consumes semantic intent, independently of which controls exist.
@export var back_action: StringName = &"resume"


func handle(action: StringName) -> StringName:
	match action:
		&"cancel": return back_action
		&"resume": return &"resume"
		&"open_launcher": return &"open_launcher"
		&"scenario_action": return &"scenario_action"
	return &"unhandled"
