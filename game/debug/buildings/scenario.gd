extends RefCounted

const TITLE := "Buildings / shared BP, repairs and specializations"
const ACTION := "Next trial (BP race / repair / rebuild / Core)"


static func configuration() -> RefCounted:
	return preload("res://tests/support/run_fixture.gd").wave_configuration([], {
		"play_mode": "multiplayer", "starting_lineup": [
			{"slot": "keyboard", "defender_id": "defender.nao"},
			{"slot": "pad", "defender_id": "defender.rin"}]})


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves
	run.add_child(preload("res://debug/buildings/probe.tscn").instantiate())


static func available(run: Node) -> bool:
	return not run.defeated


static func perform(run: Node) -> void:
	# Explicit DEBUG setup: fresh run restores levels/paths; this action preserves them.
	run._clear_input()
	run.team.bp = 100
	for index in run.participants.size():
		var participant: RefCounted = run.participants[index]
		var site: Rect2 = run.Content.turrets[index]
		participant.actor.place(site.get_center() + Vector2(0, 40))
		participant.health.reset_for_setup()
		var id: String = run.get_node("World").buildings.id_at(site)
		print("P%d maintenance target: %s" % [index + 1, id])
	var world: Node = run.get_node("World")
	var cycle: int = run.get_meta("maintenance_cycle", 0)
	var west: Rect2 = run.Content.turrets[0]
	var maximum: int = world.buildings.maximum_at(west)
	if cycle == 0:
		run.set_meta("maintenance_trial", "100 BP • Two 75-BP upgrades: F / LB")
	elif cycle == 1:
		world.set_health(west, maxi(1, maximum - 30))
		run.participants[1].actor.place(west.get_center() + Vector2(-38, 0))
		run.set_meta("maintenance_trial", "Two repairers: E / RB. Completed HP persists.")
	elif cycle == 2:
		run.damage_structure(west, maximum, "DEBUG")
		world.set_health(west, maximum - 6)
		run.participants[0].actor.place(west.get_center() + Vector2(-38, 0))
		run.participants[1].actor.place(west.get_center())
		_spawn(run, west.get_center() + Vector2(4, 0))
		run.set_meta("maintenance_trial", "Last rebuild increment: E. P2 + enemy overlap; paths persist.")
	else:
		_spawn(run, west.get_center() + Vector2(-100, 0))
		run.damage_structure(run.Content.core_site, world.buildings.maximum_at(run.Content.core_site), "DEBUG")
		run.set_meta("maintenance_trial", "Core down: maintenance offline; surviving guns still fire.")
	run.set_meta("maintenance_cycle", mini(cycle + 1, 3))
	print("Controlled maintenance trial: 100 BP; upgrades cost 75 BP at level 2. P1 F / P2 LB. E / RB repairs. Combat clock continues.")


static func _spawn(run: Node, point: Vector2) -> void:
	var variant: Dictionary = run.Content.default_enemy.duplicate(true)
	variant.stats.max_hp = 1000
	variant.stats.move_speed = 0.0
	var actor := preload("res://gameplay/enemies/runner.gd").new(variant)
	actor.Content = run.Content
	actor.position = point
	actor.serial = run.next_serial
	run.next_serial += 1
	run.get_node("World").add_child(actor)
	run.runners.append(actor)
	run.enemy_status_target(actor)
