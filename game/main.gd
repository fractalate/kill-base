extends "res://presentation/ui/menus/run_menu.gd"

const Run := preload("res://core/session/run.tscn")


func _ready() -> void:
	var problems := ContentSource.catalog().startup_errors()
	if not problems.is_empty():
		_show_content_errors(problems)
		return
	# Scenario modules are optional, including in copies without playtests/.
	if DirAccess.dir_exists_absolute("res://playtests"):
		for folder in DirAccess.get_directories_at("res://playtests"):
			var path := "res://playtests/%s/scenario.gd" % folder
			if ResourceLoader.exists(path):
				var mode := load(path) as Script
				if mode.MAP_ID == Content.arena.id:
					modes.append(mode)
	modes.append(null) # The map's normal run is always available.
	setup()


func _show_content_errors(problems: PackedStringArray) -> void:
	feedback = "Fix the listed pack files and relaunch."
	pause_screen.hide()
	launcher.show()
	launcher.present({"heading": "Content errors", "details": "\n".join(problems),
		"hint": feedback, "choices": []})


func _new_run(mode: Script = null) -> bool:
	var next := Run.instantiate()
	next.scenario_script = mode
	if mode == null:
		var catalog := ContentSource.catalog()
		var values := catalog.default_request(multiplayer_run, next.run_seed).snapshot()
		values.map_id = selected_map_id
		var request := catalog.Config.new(values)
		var errors := catalog.configuration_errors(request)
		if not errors.is_empty():
			feedback = "; ".join(errors)
			next.free()
			return false
		next.configuration = catalog.resolve(request)
	# Resolve first; rejection keeps the current run and screen intact.
	if run:
		if run.defeat.is_connected(_show_defeat):
			run.defeat.disconnect(_show_defeat)
		remove_child(run)
		run.queue_free()
	run = next
	run.defeat.connect(_show_defeat)
	add_child(run)
	return true
