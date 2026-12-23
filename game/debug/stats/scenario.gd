extends RefCounted

# Reviewable gameplay adapter. Content, equipment and expiry values here are controlled fixtures.
# Store, inventory and leveling values are fixtures; statuses use the production owner.
const TITLE := "Stats fixture / gear, growth and Recovery"
const ACTION := "Toggle stats fixture"


static func configuration() -> RefCounted:
	return load("res://tests/support/run_fixture.gd").wave_configuration([], {"seed": 41})


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves


static func available(run: Node) -> bool:
	return not run.defeated


static func perform(run: Node) -> void:
	var sources: RefCounted = run.player.stat_sources
	var enabled: bool = run.get_meta("stats_fixture_enabled", false)
	if enabled:
		sources.remove_equipment("fixture gear")
		sources.set_level(1)
		sources.set_solo_modifiers([])
		var effect: RefCounted = run.get_meta("stats_fixture_status")
		effect.remove()
	else:
		var gear: Dictionary = run.Content.data("gear.portable_wifi")
		gear.id = "gear.portable_wifi"
		gear.level = 2
		gear.modifiers = [{"stat":"reach", "op":"flat", "value":20},
			{"stat":"max_hp", "op":"flat", "value":50}]
		sources.set_equipment("fixture gear", gear.id, gear.level, gear.modifiers)
		sources.set_level(3)
		sources.set_solo_modifiers([{"stat":"move_speed", "op":"percent", "value":.25}])
		run.player.health.damage(40)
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
