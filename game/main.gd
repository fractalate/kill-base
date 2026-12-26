extends "res://presentation/ui/menus/entry_flow.gd"

const Run := preload("res://core/session/run.tscn")


func _ready() -> void:
	var problems := catalog.startup_errors()
	if not problems.is_empty():
		_show_content_errors(problems)
		return
	# Debug modules are discovered by path and never required for ordinary entry.
	for folder in ["res://playtests", "res://debug"]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for child in DirAccess.get_directories_at(folder):
			var path: String = folder.path_join(child).path_join("scenario.gd")
			if ResourceLoader.exists(path):
				modes.append(load(path) as Script)
	setup()


func _show_content_errors(problems: PackedStringArray) -> void:
	for screen in screens():
		screen.hide()
	launcher.show()
	launcher.action_requested.connect(_on_action)
	launcher.present({"heading": "Content errors", "details": "\n".join(problems),
		"hint": "Fix the listed pack files and relaunch.",
		"action_states": {&"single_player": {"enabled": false}, &"options": {"enabled": false}, &"open_debug": {"enabled": false}}})


func _new_run(mode: Script = null) -> bool:
	var configuration: RefCounted
	if mode == null:
		var request := draft.request(catalog)
		var errors := catalog.configuration_errors(request)
		if not errors.is_empty():
			feedback = "; ".join(errors)
			return false
		configuration = catalog.resolve(request)
		if configuration == null:
			return _reject("Run configuration could not be resolved.")
	elif mode.has_method("configuration"):
		configuration = mode.configuration()
	# Resolve/validate before even instantiating actors; rejection leaves selection intact.
	var next := Run.instantiate()
	next.configuration = configuration
	next.scenario_script = mode
	_release_run()
	run = next
	run.defeat.connect(_show_defeat)
	add_child(run)
	return true
