extends Resource

const Store := preload("res://core/persistence/profile_store.gd")
const DEMO_PATH := "user://debug/local_profile_demo/profile.json"

# Authored fixture values, not scoring or Store tuning.
@export var first_award: int
@export var second_award: int
var save_path := DEMO_PATH # Injectable test directory; never the device profile.
var store: Store
var status := ""
var _run_id := ""
var _last_receipt := {}


func open() -> void:
	store = Store.new(save_path)
	var result := store.open()
	status = String(result.code)
	if result.ok:
		var receipts: Array = store.snapshot().receipts.values()
		if not receipts.is_empty():
			_last_receipt = receipts.back().duplicate(true)
			_run_id = _last_receipt.run_id


func handle(action: StringName) -> bool:
	if action == &"profile_reload":
		open()
		return true
	if action == &"profile_reset":
		for suffix in ["", ".bak", ".next", ".bak.next", ".recovery.next"]:
			var file_path: String = ProjectSettings.globalize_path(save_path) + suffix
			if FileAccess.file_exists(file_path) and DirAccess.remove_absolute(file_path) != OK:
				status = "Could not reset the demonstration."
				return true
		_run_id = ""
		_last_receipt = {}
		open()
		return true
	if store == null or store.snapshot().is_empty():
		status = "Reload or reset the isolated demonstration first."
		return true
	var result: Dictionary
	match action:
		&"profile_new_pair":
			result = store.reserve_run_id()
			if result.ok:
				_run_id = result.run_id
		&"profile_award_a", &"profile_award_b", &"profile_interrupt":
			if _run_id.is_empty() or action == &"profile_interrupt":
				result = store.reserve_run_id()
				if not result.ok:
					status = String(result.code)
					return true
				_run_id = result.run_id
			_last_receipt = {"run_id": _run_id, "participant_id": "demo-seat-2" if action == &"profile_award_b" else "demo-seat-1",
				"award_sequence": 1, "gems": second_award if action == &"profile_award_b" else first_award}
			if action == &"profile_interrupt":
				store.files.fail_at = &"before_primary_replace"
			result = store.apply_receipt(_last_receipt)
			if action == &"profile_interrupt":
				var reload_result := store.open()
				status = "Interrupted before commit; reload: %s. Retry last receipt to credit it once." % reload_result.code
				return true
		&"profile_retry":
			result = store.apply_receipt(_last_receipt)
		&"profile_preferences":
			var candidate := store.snapshot()
			candidate.preferences = {"display_name": "Demo only", "fullscreen": not candidate.preferences.fullscreen}
			# A sample successful-endpoint fact; no connection attempt is made.
			candidate.last_endpoint = {"address": "127.0.0.1", "port": 12345}
			result = store.commit(candidate)
		&"profile_recover":
			# Make a current checkpoint so this synthetic corruption probe preserves
			# all visible demonstration earnings. Never touch the real device save.
			result = store.commit(store.snapshot())
			if result.ok:
				var file := FileAccess.open(store.path, FileAccess.WRITE)
				if file == null:
					status = "Could not create the demonstration corruption probe."
					return true
				file.store_string("{demo corruption")
				file.close()
				result = store.open()
		_:
			return false
	status = String(result.code)
	return true


func model() -> Dictionary:
	var data := store.snapshot() if store else {}
	var details := "Isolated demonstration • actual device progression is untouched.\nControlled receipt values: P1 +%d Gems, P2 +%d Gems per pair." % [first_award, second_award]
	if not data.is_empty():
		details += "\nGems %d  •  Receipts %d  •  Schema %d  •  Revision %d" % [data.gems, data.receipts.size(), data.schema_version, data.revision]
		details += "\nPreferences: %s  •  Sample endpoint: %s" % [str(data.preferences), str(data.last_endpoint)]
	details += "\nStorage: " + save_path
	return {"heading": "DEBUG • Local profile", "details": details}
