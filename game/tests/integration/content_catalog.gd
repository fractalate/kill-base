extends SceneTree

const Catalog := preload("res://core/content_registry/catalog.gd")
const Content := preload("res://core/content_registry/content.gd")
const Config := preload("res://core/session/run_config.gd")
const Definition := preload("res://core/content_registry/definition.gd")
const Fixture := preload("res://tests/support/run_fixture.gd")


func fixture_sources() -> Dictionary:
	# Controlled authoring adapters, not additional shipped maps/Defenders.
	var setting: Definition = load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.fixture"
	setting.data.maps.append("map.second")
	setting.data.preferred_roster = "roster.fixture"
	setting.data.scenario.rosters = ["roster.fixture"]
	setting.data.scenario.defenders = ["defender.nao", "defender.catalog_fixture"]
	setting.data.scenario.weapons.append("weapon.fixture")
	var second: Definition = load("res://packs/settings/urban_japan/maps/giant_crosswalk/map.tres").duplicate(true)
	second.id = "map.second"
	var scene: Node = second.scene.instantiate()
	scene.get_node("DefenderSpawn").position += Vector2(32, 0)
	scene.get_node("west_turret").position += Vector2(16, 0)
	second.scene = PackedScene.new()
	assert(second.scene.pack(scene) == OK)
	scene.free()
	var roster := Definition.new()
	roster.id = "roster.fixture"
	roster.kind = "roster"
	roster.data = {"defenders": ["defender.nao", "defender.catalog_fixture"]}
	var rin: Definition = load("res://packs/rosters/idols/defenders/nao/defender.tres").duplicate(true)
	rin.id = "defender.catalog_fixture"
	rin.data.name = "Rin"
	rin.data.weapon = "weapon.fixture"
	rin.frames = {} # Borrow existing metadata without redeclaring its sprite.
	var weapon: Definition = load("res://packs/weapons/japanese_weapons/naginata/weapon.tres").duplicate(true)
	weapon.id = "weapon.fixture"
	weapon.steps[0].weapon.damage = 17
	weapon.frames = {}
	return {"fixture/setting.tres": setting, "fixture/second.tres": second,
		"fixture/roster.tres": roster, "fixture/rin.tres": rin, "fixture/weapon.tres": weapon}


func _initialize() -> void:
	create_timer(20).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	var sources := fixture_sources()
	var catalog := Catalog.new(["res://packs", "res://gameplay/pickups"], sources)
	assert(catalog.errors().is_empty(), str(catalog.errors()))
	var base := catalog.default_configuration().snapshot()
	base.setting_id = "setting.fixture"
	base.eligible_content = sources["fixture/setting.tres"].data.scenario.duplicate(true)
	var first := catalog.resolve(Config.new(base))
	assert(first != null, str(catalog.configuration_errors(Config.new(base))))
	base.map_id = "map.second"
	base.starting_lineup[0].defender_id = "defender.catalog_fixture"
	base.difficulty_count = 8
	base.modifiers.enemy_fire_spread_to_defenders = true
	var second := catalog.resolve(Config.new(base))
	assert(second != null)
	# Neither authored Resources, catalog read models nor resolved views mutate frozen runs.
	sources["fixture/rin.tres"].data.stats.max_hp = 999
	var exposed := catalog.record("defender.catalog_fixture")
	exposed.data.stats.max_hp = 999
	var a := Content.new(first)
	var b := Content.new(second)
	assert(a.arena.id == "map.giant_crosswalk" and b.arena.id == "map.second")
	assert(a.spawn_rect.position != b.spawn_rect.position and a.turrets[0] != b.turrets[0])
	assert(a.weapon.damage == 30 and b.weapon.damage == 17 and b.defender.stats.max_hp == 100)
	a.defender.stats.max_hp = 1
	a.arena.data.layout.spawn = Vector2.ZERO
	assert(Content.new(first).defender.stats.max_hp == 100 and b.arena.data.layout.spawn != Vector2.ZERO)
	assert(first.snapshot().eligible_content.defenders == ["defender.nao", "defender.catalog_fixture"])
	assert(first.snapshot().eligible_content.weapons == ["weapon.naginata", "weapon.fixture"])
	var extra := load("res://packs/gear/urban_japan/portable_wifi/gear.tres").duplicate(true)
	extra.id = "gear.unrelated"
	extra.kind = "gear"
	extra.data = {"name": "Unrelated"}
	var enlarged := fixture_sources()
	enlarged["fixture/extra.tres"] = extra
	var more := Catalog.new(["res://packs", "res://gameplay/pickups"], enlarged)
	assert(more.resolve(Config.new(base)).snapshot().eligible_content == second.snapshot().eligible_content)
	# Missing references, duplicate IDs, unsupported definitions and malformed schemas fail before Start.
	var broken := fixture_sources()
	broken["fixture/rin.tres"].data.weapon = "weapon.missing"
	var invalid := Catalog.new(["res://packs", "res://gameplay/pickups"], broken)
	assert(str(invalid.errors()).contains("fixture/rin.tres: data.weapon"))
	assert(invalid.resolve(Config.new(base)) == null)
	broken = fixture_sources()
	broken["fixture/duplicate.tres"] = broken["fixture/rin.tres"].duplicate(true)
	invalid = Catalog.new(["res://packs", "res://gameplay/pickups"], broken)
	assert(str(invalid.errors()).contains("duplicate ID"), str(invalid.errors()))
	broken = fixture_sources()
	broken["fixture/rin.tres"].kind = "unimplemented"
	invalid = Catalog.new(["res://packs", "res://gameplay/pickups"], broken)
	assert(str(invalid.errors()).contains("unsupported definition kind"))
	broken = fixture_sources()
	broken["fixture/second.tres"].encounters.stage[0].count = -1
	invalid = Catalog.new(["res://packs", "res://gameplay/pickups"], broken)
	assert(str(invalid.errors()).contains("encounters.stage[0].count"))
	for case in [
		["fixture/setting.tres", "maps", false],
		["fixture/setting.tres", "enemy_packs", true],
		["fixture/setting.tres", "buildings", false],
		["fixture/setting.tres", "scenario", false],
		["fixture/rin.tres", "hp", "wrong"],
		["fixture/rin.tres", "size", false],
	]:
		broken = fixture_sources()
		broken[case[0]].data[case[1]] = case[2]
		invalid = Catalog.new(["res://packs", "res://gameplay/pickups"], broken)
		assert(str(invalid.errors()).contains(case[0] + ": data." + case[1]), str(invalid.errors()))
	var bad := first.snapshot()
	bad.eligible_content.defenders = ["defender.nao"]
	assert(str(catalog.configuration_errors(Config.new(bad))).contains("unselected roster member"))
	bad = first.snapshot()
	bad.eligible_content.weapons = ["weapon.naginata"]
	assert(str(catalog.configuration_errors(Config.new(bad))).contains("missing starter"))
	bad = first.snapshot()
	bad.eligible_content.enemies = []
	assert(str(catalog.configuration_errors(Config.new(bad))).contains("outside eligible_content.enemies"))
	# Exercise two real isolated worlds, including their physics spaces and restart lifecycle.
	var left := Fixture.new(first)
	left.mount(root)
	var right := Fixture.new(second)
	right.mount(root)
	var left_run: Node = left.run
	var right_run: Node = right.run
	left_run.start(false)
	right_run.start(false)
	left_run.set_menu_open(false)
	right_run.set_menu_open(false)
	left_run.set_physics_process(false)
	right_run.set_physics_process(false)
	var right_start: Vector2 = right_run.player.position
	var right_hp: Dictionary = right_run.get_node("World").hp.duplicate(true)
	left_run.controls.handle(_key(KEY_D))
	left_run._physics_process(1.0 / 60)
	left_run.team.credit(100)
	assert(left_run.team.spend(20))
	left_run.damage_structure(left_run.Content.core_site, 12, "fixture")
	assert(right_run.player.position == right_start and right_run.team.bp == 0)
	assert(right_run.get_node("World").hp == right_hp and right_run.ticks == 0)
	var old: RefCounted = left_run.context
	left.dispose()
	left = Fixture.new(first)
	left.mount(root)
	left_run = left.run
	left_run.start(false)
	left_run.set_physics_process(false)
	assert(old.closed and left_run.context.id != old.id)
	assert(not right_run.context.closed and right_run.context.config.difficulty_count == 8)
	left.dispose()
	right.dispose()
	print("Validated catalogs, curated unpicked roster, frozen maps/starters and isolated live worlds passed")
	quit()


func _key(code: int) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	return key
