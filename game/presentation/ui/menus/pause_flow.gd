extends Resource

# Within-screen policy. Never calls a run, wallet, transport or save service.
@export var confirm_restart := true
var state: StringName = &"actions"
var focus: StringName = &""


func reset() -> void:
	state = &"actions"
	focus = &""


func handle(action: StringName) -> StringName:
	if state == &"confirm_restart":
		match action:
			&"confirm": return &"restart"
			&"cancel":
				state = &"actions"
				focus = &"request_restart"
		return &""
	match action:
		&"request_restart":
			if not confirm_restart:
				return &"restart"
			state = &"confirm_restart"
			focus = &""
		&"cancel", &"resume": return &"resume"
		&"open_launcher": return &"open_launcher"
		&"scenario_action": return &"scenario_action"
	return &""
