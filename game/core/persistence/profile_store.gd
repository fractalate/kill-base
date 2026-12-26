extends RefCounted

const Schema := preload("res://core/persistence/profile_schema.gd")
const Files := preload("res://core/persistence/profile_files.gd")
const DEVICE_PATH := "user://profiles/device.json"

var files: Files
var path: String
var _profile := {}
var _disk_text := ""
var _loaded := false


func _init(save_path := DEVICE_PATH, filesystem: Files = null) -> void:
	path = ProjectSettings.globalize_path(save_path)
	files = filesystem if filesystem else Files.new()


func snapshot() -> Dictionary:
	return _profile.duplicate(true) if _loaded else {}


func _failure(code: String) -> Dictionary:
	return {"ok": false, "code": code}


func _read(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return _failure("missing")
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return _failure("read_failed")
	if file.get_length() > Schema.MAX_BYTES:
		return _failure("profile_too_large")
	var raw := file.get_as_text()
	var result := Schema.decode(raw)
	result.raw = raw
	return result


func open() -> Dictionary:
	_loaded = false
	_profile = {}
	_disk_text = ""
	var primary := _read(path)
	if primary.ok:
		return _accept(primary)
	# Never overwrite a newer version, or an unreadable file, with an older backup.
	if primary.code in ["unsupported_version", "read_failed"]:
		return primary
	var backup := _read(path + ".bak")
	if backup.ok:
		var error := files.write(path + ".recovery.next", backup.raw, "recovery")
		if error.is_empty():
			error = files.replace(path + ".recovery.next", path, "recovery")
		if not error.is_empty():
			return _failure("recovery_" + error)
		var accepted := _accept(backup)
		if accepted.ok:
			accepted.code = "recovered_backup"
			accepted.primary_error = primary.code
		return accepted
	if primary.code != "missing" or backup.code != "missing":
		return {"ok": false, "code": "no_valid_profile", "primary_error": primary.code, "backup_error": backup.code}
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return _failure("directory_failed")
	var initial := Schema.fresh()
	var saved := _save(initial)
	if saved.ok:
		saved.code = "created"
	return saved


func _accept(record: Dictionary) -> Dictionary:
	_disk_text = record.raw
	_profile = record.profile.duplicate(true)
	_loaded = true
	if record.code == "migrated":
		var result := commit(snapshot())
		if result.ok:
			result.code = "migrated"
		else:
			_loaded = false
		return result
	return {"ok": true, "code": "loaded"}


func commit(candidate: Dictionary) -> Dictionary:
	if not _loaded:
		return _failure("not_open")
	if candidate.get("revision") != _profile.revision or candidate.get("profile_id") != _profile.profile_id:
		return _failure("stale_transaction")
	var problem := Schema.validate(candidate)
	if not problem.is_empty():
		return _failure(problem)
	candidate = Schema.normalized(candidate)
	if candidate.next_run_sequence < _profile.next_run_sequence:
		return _failure("run_sequence_rewound")
	for key in _profile.receipts:
		if not candidate.receipts.has(key) or candidate.receipts[key] != _profile.receipts[key]:
			return _failure("receipt_history_changed")
	if _profile.revision == Schema.MAX_INTEGER:
		return _failure("revision_exhausted")
	# One owner serializes transactions. Reject stale independently opened handles;
	# callers must reopen and recalculate rather than overwriting another commit.
	var current := _read(path)
	if not current.ok or current.raw != _disk_text:
		return _failure("profile_changed_on_disk")
	var next := candidate.duplicate(true)
	next.revision += 1
	return _save(next)


func _save(candidate: Dictionary) -> Dictionary:
	var problem := Schema.validate(candidate)
	if not problem.is_empty():
		return _failure(problem)
	var raw := JSON.stringify(candidate)
	if raw.to_utf8_buffer().size() > Schema.MAX_BYTES:
		return _failure("profile_too_large")
	var error := files.write(path + ".next", raw, "stage")
	if error.is_empty() and not _disk_text.is_empty():
		error = files.write(path + ".bak.next", _disk_text, "backup")
		if error.is_empty():
			error = files.replace(path + ".bak.next", path + ".bak", "backup")
	if not error.is_empty():
		return _failure(error)
	error = files.replace(path + ".next", path, "primary")
	if not error.is_empty():
		# A failure after rename has an uncertain acknowledgement. Reload before
		# retrying; receipts then report duplicate if the commit reached disk.
		_loaded = false
		return _failure("commit_uncertain")
	_disk_text = raw
	_profile = candidate.duplicate(true)
	_loaded = true
	return {"ok": true, "code": "committed"}


func reserve_run_id() -> Dictionary:
	if not _loaded:
		return _failure("not_open")
	if _profile.next_run_sequence == Schema.MAX_INTEGER:
		return _failure("run_sequence_exhausted")
	var next := snapshot()
	# A nonce also prevents reusing an exposed ID after restoring an older backup.
	var nonce := Crypto.new().generate_random_bytes(16)
	if nonce.size() != 16:
		return _failure("entropy_unavailable")
	var run_id := "%s:%d:%s" % [next.profile_id, next.next_run_sequence,
		nonce.hex_encode()]
	next.next_run_sequence += 1
	var result := commit(next)
	if result.ok:
		result.run_id = run_id
	return result


func apply_receipt(receipt: Dictionary) -> Dictionary:
	if not _loaded:
		return _failure("not_open")
	if not Schema.valid_receipt(receipt):
		return _failure("invalid_receipt")
	receipt = receipt.duplicate(true)
	receipt.award_sequence = int(receipt.award_sequence)
	receipt.gems = int(receipt.gems)
	var key := Schema.receipt_key(receipt)
	if _profile.receipts.has(key):
		return {"ok": _profile.receipts[key] == receipt,
			"code": "duplicate" if _profile.receipts[key] == receipt else "receipt_conflict"}
	if receipt.gems > Schema.MAX_INTEGER - _profile.gems:
		return _failure("balance_overflow")
	var next := snapshot()
	next.gems += int(receipt.gems)
	next.receipts[key] = receipt.duplicate(true)
	return commit(next)


func set_preferences(preferences: Dictionary) -> Dictionary:
	var next := snapshot()
	if next.is_empty():
		return _failure("not_open")
	next.preferences = preferences.duplicate(true)
	return commit(next)


func remember_successful_endpoint(address: String, port: int) -> Dictionary:
	var next := snapshot()
	if next.is_empty():
		return _failure("not_open")
	next.last_endpoint = {"address": address, "port": port}
	return commit(next)
