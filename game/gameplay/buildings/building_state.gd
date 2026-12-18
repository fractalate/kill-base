extends RefCounted

var hp := {}
var maximum := {}
var solid := {}


func register(site: Rect2i, durability: int) -> void:
	maximum[site] = durability
	set_health(site, durability)


func set_health(site: Rect2i, value: int) -> void:
	hp[site] = clampi(value, 0, maximum[site])
	# Partial HP preserves the previous state on both damage and reconstruction.
	if hp[site] == 0:
		solid[site] = false
	elif hp[site] == maximum[site]:
		solid[site] = true
