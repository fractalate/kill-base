extends RefCounted

# Controlled content only; calculations/transactions are the production owners.
const Fixture := preload("res://tests/support/run_fixture.gd")
const LoadoutFixture := preload("res://tests/support/loadout_fixture.gd")
const WEAPON := preload("res://tests/fixtures/combat/mixed_weapon.tres")


static func configuration(multiplayer := true) -> Fixture.Config:
	var resources := {"fixture/weapon.tres": WEAPON}
	var roster := Fixture.Catalog.Definition.new()
	roster.id = "roster.combat_fixture"
	roster.kind = "roster"
	roster.data = {"defenders": []}
	for name in ["nao", "rin"]:
		var profile := load("res://packs/rosters/idols/defenders/%s/defender.tres" % name).duplicate(true)
		profile.id = "defender.combat_" + name
		profile.frames = {}
		profile.data.stats.max_hp = 1000
		profile.data.stats.power = 1.0
		profile.data.stats.mind = 1.0
		profile.data.weapon = WEAPON.id
		roster.data.defenders.append(profile.id)
		resources["fixture/" + name + ".tres"] = profile
	resources["fixture/roster.tres"] = roster
	return LoadoutFixture.configuration(["combat_nao", "combat_rin"] if multiplayer else ["combat_nao"], resources, {"seed": 48})
