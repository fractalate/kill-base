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
	$Menu/Panel/Heading.text = "Content errors"
	$Menu/Panel/Heading.add_theme_font_size_override("font_size", 42)
	$Menu/Panel/Actions.hide()
	$Menu/Panel/Hint.text = "Fix the listed pack files and relaunch."
	var details := RichTextLabel.new()
	details.position = Vector2(24, 172)
	details.size = Vector2(516, 280)
	details.text = "\n\n".join(problems)
	$Menu/Panel.add_child(details)


func _new_run(mode: Script = null) -> void:
	if run:
		remove_child(run)
		run.queue_free()
	run = Run.instantiate()
	run.scenario_script = mode
	if mode == null:
		var catalog := ContentSource.catalog()
		var values := catalog.default_request(multiplayer_run, run.run_seed).snapshot()
		values.map_id = selected_map_id
		run.configuration = catalog.resolve(catalog.Config.new(values))
		assert(run.configuration != null)
	run.defeat.connect(_show_defeat)
	add_child(run)
