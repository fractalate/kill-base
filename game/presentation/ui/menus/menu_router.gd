extends RefCounted

# Screen policy is independent of controls. Only successful effects commit routes.
const ROUTES := {
	&"options": {&"edit_display_name": &"edit_display_name", &"toggle_fullscreen": &"toggle_fullscreen", &"save_options": &"save_options", &"reload_options": &"reload_options", &"cancel": &"back"},
	&"main": {&"options": &"options", &"single_player": &"single_player", &"open_debug": &"open_debug", &"quit": &"quit"},
	&"setting": {&"pick_setting": &"pick_setting", &"cancel": &"back"},
	&"map": {&"pick_map": &"pick_map", &"cancel": &"back"},
	&"defender": {&"pick_defender": &"pick_defender", &"configure": &"configure", &"start": &"start", &"cancel": &"back"},
	&"configure": {&"toggle_fire_spread": &"toggle_fire_spread", &"adjust_seed": &"adjust_seed", &"apply_config": &"apply_config", &"cancel": &"back"},
	&"debug": {&"launch_scenario": &"launch_scenario", &"open_profile_demo": &"open_profile_demo", &"cancel": &"back"},
	&"profile_demo": {&"cancel": &"back", &"profile_new_pair": &"profile_new_pair",
		&"profile_award_a": &"profile_award_a", &"profile_award_b": &"profile_award_b",
		&"profile_retry": &"profile_retry", &"profile_reload": &"profile_reload", &"profile_preferences": &"profile_preferences",
		&"profile_interrupt": &"profile_interrupt", &"profile_recover": &"profile_recover", &"profile_reset": &"profile_reset"},
	&"playing": {&"pause": &"open_pause"},
	&"defeat": {&"open_launcher": &"open_launcher", &"cancel": &"open_launcher"},
	&"debug_pause": {&"resume": &"resume", &"cancel": &"resume", &"open_debug": &"return_debug", &"scenario_action": &"scenario_action"},
	&"debug_defeat": {&"open_debug": &"return_debug", &"cancel": &"return_debug"},
}
var screen: StringName = &"main"
var history: Array[StringName] = []


func effect(action: StringName) -> StringName:
	return ROUTES.get(screen, {}).get(action, &"unhandled")


func visit(destination: StringName) -> void:
	history.append(screen)
	screen = destination


func back() -> void:
	screen = history.pop_back() if not history.is_empty() else &"main"


func complete(command: StringName) -> void:
	match command:
		&"resume", &"scenario_action", &"start", &"launch_scenario": screen = &"playing"
		&"open_pause": screen = &"pause"
