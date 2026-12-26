extends SceneTree

const Store := preload("res://core/persistence/profile_store.gd")
const Schema := Store.Schema
var _folders: Array[DirAccess] = []


func _initialize() -> void:
	create_timer(45).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _path() -> String:
	var folder := DirAccess.create_temp("kb76_profile")
	_folders.append(folder)
	return folder.get_current_dir().path_join("profile.json")


func _write(path: String, raw: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(raw)
	file.close()


func _receipt(run_id: String, participant := "seat-1", gems := 12, sequence := 1) -> Dictionary:
	return {"run_id": run_id, "participant_id": participant, "award_sequence": sequence, "gems": gems}


func _store(path: String) -> Store:
	var store := Store.new(path)
	assert(store.open().ok)
	return store


func _purchase(candidate: Dictionary) -> Dictionary:
	# Controlled storage fixture, not the future Store's prices or validation.
	candidate.gems -= 10
	candidate.purchase_history.append({"id": "fixture-purchase-1", "category": "fixture-category", "level": 1,
		"cost": 10, "generation": 0, "refunded": false})
	return candidate


func _test() -> void:
	_round_trip()
	_validation()
	_migration_and_recovery()
	_interrupted_transactions()
	_process_restarts()
	print("Profile storage: strict schema, detached round-trip, atomic purchases/receipts, migration, backup recovery, failure boundaries and real killed-process/restart dedupe passed")
	quit()


func _round_trip() -> void:
	var path := _path()
	var store := _store(path)
	var run := store.reserve_run_id()
	assert(run.ok)
	var receipt := _receipt(run.run_id)
	assert(store.apply_receipt(receipt).ok)
	assert(store.apply_receipt(receipt).code == "duplicate")
	var conflict := receipt.duplicate(true)
	conflict.gems = 13
	assert(store.apply_receipt(conflict).code == "receipt_conflict")
	assert(store.apply_receipt(_receipt(run.run_id, "seat-2", 7)).ok)
	assert(store.snapshot().gems == 19 and store.snapshot().receipts.size() == 2)
	assert(store.set_preferences({"display_name": "Same name", "fullscreen": true}).ok)
	assert(store.remember_successful_endpoint("localhost", 23456).ok)
	assert(store.remember_successful_endpoint("invalid", 0).code == "invalid_endpoint")
	var purchase := _purchase(store.snapshot())
	purchase.generation = 1
	assert(store.commit(purchase).ok)
	purchase.preferences.display_name = "Mutated caller"
	var expected := store.snapshot()
	assert(expected.preferences.display_name == "Same name")
	store = _store(path)
	assert(store.snapshot() == expected)
	assert(store.apply_receipt(receipt).code == "duplicate")
	assert(store.reserve_run_id().run_id != run.run_id)
	# Query values and passed dictionaries are detached, not mutable aliases.
	var detached := store.snapshot()
	detached.receipts.clear()
	assert(store.snapshot().receipts.size() == 2)
	assert(store.commit(detached).code == "receipt_history_changed")
	var stale := _store(path)
	assert(store.set_preferences({"display_name": "New name", "fullscreen": false}).ok)
	assert(stale.commit(stale.snapshot()).code == "profile_changed_on_disk")
	assert(store.commit(expected).code == "stale_transaction")
	for key in ["actor", "wave", "pending_actions", "run", "stats"]:
		assert(not store.snapshot().has(key))
	assert(store.apply_receipt(receipt).code == "duplicate") # Renaming never changes identity.


func _validation() -> void:
	var store := _store(_path())
	var original := store.snapshot()
	for field in Schema.FIELDS:
		var missing := original.duplicate(true)
		missing.erase(field)
		assert(not store.commit(missing).ok, field)
	for pair in [["gems", -1], ["gems", 1.5], ["gems", "12"], ["gems", true],
		["gems", Schema.MAX_INTEGER + 1], ["generation", -1], ["profile_id", "invalid"],
		["preferences", {}], ["preferences", {"display_name": "Sam\n", "fullscreen": false}],
		["last_endpoint", {"address": " localhost", "port": 42}], ["last_endpoint", {"address": "localhost", "port": 65536}],
		["receipts", {"wrong-key": _receipt("run")}], ["purchase_history", [{}]]]:
		var invalid := original.duplicate(true)
		invalid[pair[0]] = pair[1]
		assert(not store.commit(invalid).ok, str(pair))
	var live := original.duplicate(true)
	live.wave = 4
	assert(store.commit(live).code == "invalid_schema")
	for pair in [["run_id", ""], ["participant_id", ""], ["award_sequence", 0], ["gems", -2], ["gems", 0.5]]:
		var receipt := _receipt("run")
		receipt[pair[0]] = pair[1]
		assert(store.apply_receipt(receipt).code == "invalid_receipt")
	var huge := original.duplicate(true)
	huge.gems = Schema.MAX_INTEGER
	assert(store.commit(huge).ok)
	assert(store.apply_receipt(_receipt("run")).code == "balance_overflow")
	assert(store.apply_receipt(_receipt("zero", "seat", 0)).ok)
	assert(store.apply_receipt(_receipt("zero", "seat", 0)).code == "duplicate")
	# Tuple encoding distinguishes potentially ambiguous separators.
	assert(Schema.receipt_key(_receipt("a:b", "c")) != Schema.receipt_key(_receipt("a", "b:c")))
	assert(Schema.decode("[]").code == "invalid_schema")
	assert(Schema.decode('{"schema_version":0}').code == "invalid_version")


func _migration_and_recovery() -> void:
	var path := _path()
	var legacy := Schema.fresh()
	legacy.schema_version = 1
	legacy.erase("receipts")
	legacy.erase("next_run_sequence")
	legacy.gems = 100
	legacy.generation = 3
	legacy.preferences.display_name = "Legacy"
	_write(path, JSON.stringify(legacy))
	var store := Store.new(path)
	assert(store.open().code == "migrated")
	assert(store.snapshot().gems == 100 and store.snapshot().generation == 3)
	assert(store.snapshot().receipts.is_empty())
	assert(store.snapshot().preferences.display_name == "Legacy")
	assert(_store(path).snapshot() == store.snapshot())
	var previous := store.snapshot()
	assert(store.apply_receipt(_receipt(store.reserve_run_id().run_id)).ok)
	# Checkpoint the current state into the recoverable backup.
	assert(store.commit(store.snapshot()).ok)
	var expected := store.snapshot()
	expected.revision -= 1
	_write(path, "{broken")
	store.files.fail_at = &"during_recovery_write"
	assert(not store.open().ok and store.snapshot().is_empty())
	assert(Schema.decode(FileAccess.get_file_as_string(path + ".bak")).ok)
	store.files.fail_at = &"before_recovery_replace"
	assert(not store.open().ok)
	assert(store.open().code == "recovered_backup")
	assert(store.snapshot() == expected)
	assert(store.apply_receipt(store.snapshot().receipts.values()[0]).code == "duplicate")
	# Recovery never overwrites the good backup with the broken primary.
	_write(path, "broken again")
	assert(store.open().code == "recovered_backup")
	assert(store.snapshot() == expected)
	assert(DirAccess.remove_absolute(path) == OK)
	assert(store.open().code == "recovered_backup")
	var future := expected.duplicate(true)
	future.schema_version = Schema.VERSION + 1
	var raw := JSON.stringify(future)
	_write(path, raw)
	assert(store.open().code == "unsupported_version")
	assert(FileAccess.get_file_as_string(path) == raw and store.snapshot().is_empty())
	_write(path, "corrupt")
	_write(path + ".bak", "also corrupt")
	assert(store.open().code == "no_valid_profile")
	assert(FileAccess.get_file_as_string(path) == "corrupt")
	# An uncommitted staging file cannot win over a committed primary.
	path = _path()
	store = _store(path)
	_write(path + ".next", JSON.stringify(previous))
	assert(store.open().code == "loaded" and store.snapshot().gems == 0)
	# Migration itself is atomic, and may be retried after interruption.
	path = _path()
	_write(path, JSON.stringify(legacy))
	store = Store.new(path)
	store.files.fail_at = &"before_primary_replace"
	assert(not store.open().ok)
	assert(store.open().code == "migrated" and store.snapshot().gems == 100)
	# Other migration write failures also leave no usable uncommitted profile.
	path = _path()
	_write(path, JSON.stringify(legacy))
	store = Store.new(path)
	store.files.fail_at = &"during_stage_write"
	assert(not store.open().ok and store.snapshot().is_empty())
	assert(store.open().code == "migrated" and store.snapshot().gems == 100)
	# A previous-commit backup rolls balance and dedupe back together. Retry
	# restores the lost credit once, and a rolled-back reservation gets a new nonce.
	path = _path()
	store = _store(path)
	var exposed := store.reserve_run_id()
	_write(path, "corrupt after reservation")
	assert(store.open().code == "recovered_backup")
	var replacement := store.reserve_run_id()
	assert(exposed.run_id != replacement.run_id)
	var award := _receipt(replacement.run_id)
	assert(store.apply_receipt(award).ok)
	_write(path, "corrupt after award")
	assert(store.open().code == "recovered_backup")
	assert(store.snapshot().gems == 0 and store.snapshot().receipts.is_empty())
	assert(store.apply_receipt(award).ok and store.snapshot().gems == 12)
	assert(store.apply_receipt(award).code == "duplicate")


func _interrupted_transactions() -> void:
	var stages := [&"before_stage_write", &"during_stage_write", &"after_stage_write",
		&"before_backup_write", &"during_backup_write", &"after_backup_write",
		&"before_backup_replace", &"after_backup_replace", &"before_primary_replace", &"after_primary_replace"]
	for stage in stages:
		for operation in ["receipt", "purchase"]:
			var path := _path()
			var store := _store(path)
			assert(store.apply_receipt(_receipt("fixture-seed", "seat-1", 100)).ok)
			var before := store.snapshot()
			var award := _receipt("fixture-award")
			store.files.fail_at = stage
			var result := store.apply_receipt(award) if operation == "receipt" else store.commit(_purchase(store.snapshot()))
			assert(not result.ok, str(stage))
			store = _store(path)
			var after := store.snapshot()
			var committed: bool = stage == &"after_primary_replace"
			assert(after.gems == (112 if operation == "receipt" else 90) if committed else after == before)
			if operation == "receipt":
				assert(after.receipts.size() == (2 if committed else 1))
				assert(store.apply_receipt(award).code == ("duplicate" if committed else "committed"))
				assert(store.snapshot().gems == 112)
			else:
				assert(after.purchase_history.size() == (1 if committed else 0))
				if not committed:
					assert(store.commit(_purchase(store.snapshot())).ok)
				assert(store.snapshot().gems == 90 and store.snapshot().purchase_history.size() == 1)
	# Actual filesystem errors, beyond the injected interrupt hooks.
	var path := _path()
	var store := _store(path)
	assert(DirAccess.make_dir_absolute(path + ".next") == OK)
	assert(store.commit(store.snapshot()).code == "write_open_failed")
	assert(_store(path).snapshot() == store.snapshot())
	assert(DirAccess.remove_absolute(path + ".next") == OK)
	assert(DirAccess.make_dir_absolute(path + ".bak") == OK)
	assert(store.commit(store.snapshot()).code == "replace_failed")
	assert(_store(path).snapshot() == store.snapshot())


func _child(path: String, request: Dictionary) -> Dictionary:
	_write(path + ".request", JSON.stringify(request))
	if FileAccess.file_exists(path + ".result"):
		assert(DirAccess.remove_absolute(path + ".result") == OK)
	var output: Array = []
	var exit_code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/support/profile_process.gd", "--", path], output, true)
	if not request.get("kill_stage", "").is_empty():
		assert(exit_code != 0 and not FileAccess.file_exists(path + ".result"), str(output))
		return {}
	assert(exit_code == 0 and FileAccess.file_exists(path + ".result"), str(output))
	return JSON.parse_string(FileAccess.get_file_as_string(path + ".result"))


func _process_restarts() -> void:
	var path := _path()
	var first := _child(path, {"operation": "mint"})
	var second := _child(path, {"operation": "mint"})
	assert(first.ok and second.ok and first.run_id != second.run_id)
	var receipt := _receipt(first.run_id)
	var paid := _child(path, {"operation": "award", "receipt": receipt})
	assert(paid.ok and paid.profile.gems == 12)
	var retried := _child(path, {"operation": "award", "receipt": receipt})
	assert(retried.code == "duplicate" and retried.profile.gems == 12)
	var guest := _child(path, {"operation": "award", "receipt": _receipt(first.run_id, "seat-2", 7)})
	assert(guest.ok and guest.profile.gems == 19)
	for stage in ["during_stage_write", "after_backup_replace", "before_primary_replace", "after_primary_replace"]:
		for operation in ["award", "commit"]:
			path = _path()
			var store := _store(path)
			assert(store.apply_receipt(_receipt("seed", "seat-1", 100)).ok)
			var award := _receipt(store.reserve_run_id().run_id)
			var request := {"operation": operation, "receipt": award, "candidate": _purchase(store.snapshot())}
			var interrupted := request.duplicate(true)
			interrupted.kill_stage = stage
			_child(path, interrupted)
			var restored := _store(path).snapshot()
			var committed: bool = stage == "after_primary_replace"
			assert(restored.gems == (112 if operation == "award" else 90) if committed else restored.gems == 100)
			assert(restored.purchase_history.size() == (1 if committed and operation == "commit" else 0))
			assert(restored.receipts.size() == (2 if committed and operation == "award" else 1))
			var result := _child(path, request)
			if operation == "commit":
				assert(result.code == "stale_transaction" if committed else result.ok)
			else:
				assert(result.ok and result.profile.gems == 112 and result.profile.receipts.size() == 2)
				assert(_child(path, request).code == "duplicate")
	# Hard-killing recovery also preserves its only good backup.
	for stage in ["during_recovery_write", "before_recovery_replace", "after_recovery_replace"]:
		path = _path()
		var store := _store(path)
		assert(store.apply_receipt(_receipt("recovery-seed")).ok)
		assert(store.commit(store.snapshot()).ok)
		_write(path, "corrupt")
		_child(path, {"operation": "open", "kill_stage": stage})
		var result := _child(path, {"operation": "open"})
		assert(result.ok and result.profile.gems == 12)
		assert(_child(path, {"operation": "award", "receipt": _receipt("recovery-seed")}).code == "duplicate")
