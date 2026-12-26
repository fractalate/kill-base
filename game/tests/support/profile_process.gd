extends MainLoop

# A real fresh Godot process, used only by the persistence integration check.
const Store := preload("res://core/persistence/profile_store.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var path := args[0]
	var request: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".request"))
	var store := Store.new(path)
	store.files.probe = func(stage: StringName):
		if String(stage) == request.get("kill_stage", ""):
			OS.kill(OS.get_process_id())
	var result := store.open()
	if result.ok:
		if request.operation == "mint":
			result = store.reserve_run_id()
		elif request.operation == "commit":
			result = store.commit(request.candidate)
		elif request.operation == "open":
			pass
		else:
			result = store.apply_receipt(request.receipt)
		result.profile = store.snapshot()
	var file := FileAccess.open(path + ".result", FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()


func _process(_delta: float) -> bool:
	return true
