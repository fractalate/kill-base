extends Node

const Store := preload("res://core/persistence/profile_store.gd")

# One application-owned writer. Store/rewards/networking must share this instance.
@export var save_path := Store.DEVICE_PATH
var store: Store
var status := ""
var available := false
var needs_reload := false


func initialize() -> void:
	store = Store.new(save_path)
	reload()


func reload() -> void:
	var result := store.open()
	available = result.ok
	needs_reload = not result.ok
	if not result.ok:
		status = "Settings could not be loaded (%s). Saved data was kept. Retry loading or Cancel." % _code(result)
	elif result.code == "recovered_backup":
		status = "Recovered the previous saved profile from backup (%s). The latest changes may be missing." % result.primary_error
	elif result.code == "migrated":
		status = "Saved profile updated successfully."
	else:
		status = ""
	if available:
		_apply_window_mode()


func preferences() -> Dictionary:
	return store.snapshot().get("preferences", {}).duplicate(true)


func save_preferences(draft: Dictionary) -> bool:
	var result := store.set_preferences(draft)
	available = not store.snapshot().is_empty()
	needs_reload = not result.ok and result.code != "invalid_preferences"
	if not result.ok:
		if result.code == "invalid_preferences":
			status = "Name must be at most 64 characters, without control characters. Changes were not saved."
		else:
			status = "Settings save failed (%s). Retry loading to check saved values, or Cancel." % _code(result)
		return false
	_apply_window_mode()
	status = "Settings saved."
	return true


func clear_edit_feedback() -> void:
	if not needs_reload:
		status = ""


func _apply_window_mode() -> void:
	get_window().mode = Window.MODE_FULLSCREEN if preferences().fullscreen else Window.MODE_WINDOWED


func _code(result: Dictionary) -> String:
	var code: String = result.code
	if result.has("primary_error"):
		code += ": " + result.primary_error
	return code
