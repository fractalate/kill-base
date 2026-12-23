extends RefCounted

const TITLE := "Battle systems / weapons, gear, hunters and chains"
const ACTION := "Next probe (weapons / chain / Core)"
const Setup := preload("res://tests/support/battle_fixture.gd")
const Command := preload("res://core/session/command.gd")


static func configuration() -> RefCounted:
	return Setup.configuration(["rin", "nao"], {}, load("res://debug/battle/encounters.tres"), {"difficulty_count": 8})


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves
	run.add_child(preload("res://debug/battle/probe.tscn").instantiate())


static func available(run: Node) -> bool:
	return not run.defeated and run.participants[0].active


static func _equipment(run: Node, operation: StringName, id: String) -> void:
	var participant: RefCounted = run.participants[0]
	var model: Dictionary = run.loadouts.snapshot(participant.id)
	var item: Dictionary = model.equipment.get(id, {})
	assert(run.context.submit(Command.new(run.context.id, participant.id, &"loadouts", operation,
		{"id": id, "revision": model.revision, "stat_revision": model.stat_revision,
			"from_level": item.get("level", 0), "instance": item.get("instance", 0)})).accepted)


static func perform(run: Node) -> void:
	var cycle: int = run.get_meta("battle_cycle", 0)
	var participant: RefCounted = run.participants[0]
	if cycle == 0:
		participant.actor.place(Vector2(200, 360))
		participant.aim = Vector2.RIGHT
		for id in ["weapon.fixture_projectile", "weapon.fixture_area", "gear.fixture_echo"]:
			if run.loadouts.preview(participant.id, id).accepted:
				_equipment(run, &"acquire", id)
		for level in 2:
			if run.loadouts.preview(participant.id, "weapon.fixture_projectile").accepted:
				_equipment(run, &"upgrade", "weapon.fixture_projectile")
		for index in 3:
			var variant: Dictionary = run.Content.default_enemy.duplicate(true)
			variant.stats.max_hp = 300
			variant.stats.move_speed = 0.0
			variant.contact = 0
			var actor := preload("res://gameplay/enemies/runner.gd").new(variant)
			actor.Content = run.Content
			actor.serial = run.next_serial
			run.next_serial += 1
			actor.position = Vector2(235 + index * 35, 360)
			run.get_node("World").add_child(actor)
			run.runners.append(actor)
		if not run.has_meta("battle_event_connected"):
			run.context.event_emitted.connect(func(event):
				if event.kind == &"gear_triggered":
					run.set_meta("battle_trigger_count", run.get_meta("battle_trigger_count", 0) + 1))
			run.set_meta("battle_event_connected", true)
	elif cycle == 1:
		for id in ["weapon.fixture_projectile", "weapon.fixture_area", "gear.fixture_echo"]:
			if run.loadouts.snapshot(participant.id).equipment.has(id):
				_equipment(run, &"remove", id)
		run.weapons.cancel_attacks()
		for entrant in run.participants:
			entrant.swing_ready = run.ticks + 10000
		for actor in run.runners.duplicate():
			run.runners.erase(actor)
			actor.get_parent().remove_child(actor)
			actor.queue_free()
		for index in 3:
			var variant: Dictionary = run.Content.default_enemy.duplicate(true)
			variant.stats.move_speed = 0.0
			variant.contact = 0
			variant.death_effect = {"delay_ticks": 60, "radius": 40.0, "damage": 100, "critical_chance": 0.0, "affects_enemies": true, "telegraph": true}
			var actor := preload("res://gameplay/enemies/runner.gd").new(variant)
			actor.Content = run.Content
			actor.serial = run.next_serial
			run.next_serial += 1
			actor.position = Vector2(235 + index * 35, 360)
			run.get_node("World").add_child(actor)
			run.runners.append(actor)
			run.enemy_status_target(actor)
		var first: CharacterBody2D = run.runners[0]
		var attack: RefCounted = run.combat.form_attack(participant.entity_id, participant.id, 100, 0.0, participant.stats.snapshot().values, .5)
		assert(run.combat.hit(attack, first.status_entity).lethal)
		run.combat.retire_attack(attack)
		run.casualties.settle()
	else:
		run.damage_structure(run.Content.core_site, run.Content.durability(run.Content.core_site), "fixture")
		participant.swing_ready = run.ticks
	run.set_meta("battle_cycle", (cycle + 1) % 3)
	run._update_hud()
