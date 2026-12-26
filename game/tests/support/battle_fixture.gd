extends RefCounted

const Fixture := preload("res://tests/support/run_fixture.gd")
const Loadouts := preload("res://tests/support/loadout_fixture.gd")


static func resources() -> Dictionary:
	var result := {}
	for name in ["projectile", "sweep", "area", "echo", "temporary_gear"]:
		result["fixture/" + name + ".tres"] = load("res://tests/fixtures/equipment/" + name + ".tres")
	result["fixture/hunter.tres"] = load("res://tests/fixtures/combat/hunter.tres")
	return result


static func configuration(picks: Array = ["rin", "nao"], extra: Dictionary = {}, encounters: Resource = null, overrides: Dictionary = {}) -> Fixture.Config:
	var authored := resources()
	authored.merge(extra, true)
	var roster := Fixture.Catalog.Definition.new()
	roster.id = "roster.battle_fixture"
	roster.kind = "roster"
	roster.data = {"defenders": []}
	for name in picks:
		var profile := load("res://packs/rosters/idols/defenders/%s/defender.tres" % name).duplicate(true)
		profile.id = "defender.battle_" + name
		profile.frames = {}
		profile.data.stats.max_hp = 1000
		profile.data.stats.power = 1.0
		profile.data.stats.attack_speed = 1.0
		if profile.id not in roster.data.defenders:
			roster.data.defenders.append(profile.id)
		authored["fixture/" + name + ".tres"] = profile
	authored["fixture/roster.tres"] = roster
	var values := {"seed": 5859}
	values.merge(overrides, true)
	return Loadouts.configuration(picks.map(func(name): return "battle_" + name), authored, values, encounters)


static func enemy(fixture: Fixture, point: Vector2, hp := 100) -> CharacterBody2D:
	var variant: Dictionary = fixture.run.Content.default_enemy.duplicate(true)
	variant.stats.max_hp = hp
	variant.stats.move_speed = 0.0
	variant.contact = 0
	assert(fixture.actor_at(point, variant).is_empty())
	var actor: CharacterBody2D = fixture.run.runners.back()
	fixture.run.enemy_status_target(actor)
	return actor


static func quiet(fixture: Fixture) -> void:
	var run := fixture.run
	for site in run.Content.turrets:
		run.weapons.set_building_deadline(run.get_node("World").buildings.id_at(site), 100000)
	for participant in run.participants:
		participant.swing_ready = 100000
	run.participants[0].actor.place(Vector2(200, 360))
	run.participants[0].aim = Vector2.RIGHT
