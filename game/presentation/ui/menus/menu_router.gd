extends RefCounted

# Screen-to-screen policy. Effects commit only after the domain adapter succeeds.
const ROUTES := {
	&"launcher": {&"launch_map": &"launch_map", &"launch_scenario": &"launch_scenario"},
	&"playing": {&"pause": &"open_pause"},
	&"defeat": {&"request_restart": &"restart", &"open_launcher": &"open_launcher"},
}
const DESTINATIONS := {
	&"launch_map": &"playing", &"launch_scenario": &"playing",
	&"resume": &"playing", &"restart": &"playing", &"scenario_action": &"playing",
	&"open_pause": &"pause", &"open_launcher": &"launcher",
}
var screen: StringName = &"launcher"


func effect(action: StringName) -> StringName:
	return ROUTES.get(screen, {}).get(action, &"")


func complete(command: StringName) -> void:
	screen = DESTINATIONS.get(command, screen)
