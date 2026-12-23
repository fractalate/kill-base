extends RefCounted

# Reviewable gameplay adapter. Content, equipment and expiry values here are controlled fixtures.
# Store and leveling values are fixtures; equipment and statuses use production owners.
const TITLE := "Stats fixture / gear, growth and Recovery"
const ACTION := "Toggle stats fixture"


static func configuration() -> RefCounted:
	return load("res://tests/support/loadout_fixture.gd").configuration(["nao"], {
		"fixture/stats_gear.tres": load("res://tests/fixtures/equipment/health_wifi.tres")}, {"seed": 41})


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves


static func available(run: Node) -> bool:
	return not run.defeated


static func perform(run: Node) -> void:
	var sources: RefCounted = run.player.stat_sources
	var enabled: bool = run.get_meta("stats_fixture_enabled", false)
	if enabled:
		_equipment(run, &"remove")
		sources.set_level(1)
		sources.set_solo_modifiers([])
		var effect: RefCounted = run.get_meta("stats_fixture_status")
		effect.remove()
	else:
		_equipment(run, &"acquire")
		_equipment(run, &"upgrade")
		sources.set_level(3)
		sources.set_solo_modifiers([{"stat":"move_speed", "op":"percent", "value":.25}])
		var entity: RefCounted = run.participants[0].entity_id
		var attack: RefCounted = run.combat.form_attack(entity, null, 40, 0.0, {"power": 1.0, "mind": 1.0, "luck": 0.0})
		assert(run.combat.hit(attack, entity).accepted)
		run.combat.retire_attack(attack)
		var source: RefCounted = run.statuses.create_source("fixture", "Stats DEBUG")
		var result: Dictionary = run.statuses.apply(source, run.participants[0].status_target,
			load("res://debug/stats/status.tres"))
		assert(result.accepted)
		run.set_meta("stats_fixture_status", result.handle)
		run.statuses.retire_source(source)
		for kind in ["xp", "bp"]:
			run.drops.tokens.append({"kind":kind, "amount":3, "serial":-1,
				"point":run.player.position + Vector2(43, -8 if kind == "xp" else 8)})
	run.set_meta("stats_fixture_enabled", not enabled)
	run._update_hud()
	print("Stats fixture effective values: ", run.player.stats.snapshot().values)


static func _equipment(run: Node, operation: StringName) -> void:
	var participant: RefCounted = run.participants[0]
	var model: Dictionary = run.loadouts.snapshot(participant.id)
	var item: Dictionary = model.equipment.get("gear.stats_fixture", {})
	var command := preload("res://core/session/command.gd").new(run.context.id, participant.id,
		&"loadouts", operation, {"id": "gear.stats_fixture", "revision": model.revision, "stat_revision": model.stat_revision,
		"from_level": item.get("level", 0), "instance": item.get("instance", 0)})
	var result: RefCounted = run.context.submit(command)
	assert(result.accepted)
