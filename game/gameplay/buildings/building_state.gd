extends RefCounted

var hp := {}
var maximum := {}
var solid := {}
var functions := {}


func register(site: Rect2, durability: int, tags: Array = []) -> void:
	maximum[site] = durability
	functions[site] = tags.duplicate()
	set_health(site, durability)


func set_functions(site: Rect2, tags: Array) -> bool:
	if not maximum.has(site):
		return false
	var seen := {}
	for tag in tags:
		if not tag is String or tag.is_empty() or seen.has(tag):
			return false
		seen[tag] = true
	functions[site] = tags.duplicate()
	return true


func set_health(site: Rect2, value: int) -> void:
	hp[site] = clampi(value, 0, maximum[site])
	# Partial HP preserves the previous state on both damage and reconstruction.
	if hp[site] == 0:
		solid[site] = false
	elif hp[site] == maximum[site]:
		solid[site] = true
