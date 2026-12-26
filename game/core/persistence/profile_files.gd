extends RefCounted

# Test seam for process interruption and filesystem failure. Production leaves
# both unset. Hooks run at the actual disk boundaries, including after rename.
var fail_at: StringName
var probe: Callable


func interrupted(stage: StringName) -> bool:
	if probe.is_valid():
		probe.call(stage)
	if fail_at == stage:
		fail_at = &""
		return true
	return false


func write(path: String, raw: String, label: String) -> String:
	if interrupted(StringName("before_" + label + "_write")):
		return "interrupted"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "write_open_failed"
	# The partial-write hook leaves a genuinely truncated staging file.
	var bytes := raw.to_utf8_buffer()
	var middle := bytes.size() / 2
	file.store_buffer(bytes.slice(0, middle))
	file.flush()
	if interrupted(StringName("during_" + label + "_write")):
		file.close()
		return "interrupted"
	file.store_buffer(bytes.slice(middle))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return "write_failed"
	if interrupted(StringName("after_" + label + "_write")):
		return "interrupted"
	return ""


func replace(source: String, destination: String, label: String) -> String:
	if interrupted(StringName("before_" + label + "_replace")):
		return "interrupted"
	if DirAccess.rename_absolute(source, destination) != OK:
		return "replace_failed"
	if interrupted(StringName("after_" + label + "_replace")):
		return "interrupted"
	return ""
