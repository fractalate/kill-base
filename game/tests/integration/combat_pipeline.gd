extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Setup := preload("res://tests/support/combat_fixture.gd")
const Calculator := preload("res://gameplay/combat/damage_calculator.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")
const UNIT := {"power": 1.0, "mind": 1.0, "luck": 0.0}
const NO_DEFENSE := {"armor": 0.0, "resistance": 0.0}
var tuning: Dictionary


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	tuning = load("res://packs/settings/urban_japan/setting.tres").data.combat.duplicate(true)
	_calculator()
	_authored_validation()
	await _transactions()
	await _contact_and_snapshot()
	await _formation_cleanup()
	await _lifetimes()
	await _debug()
	print("Combat pipeline: approved mixed formulas, crit boundaries/shared samples, authored snapshots, health/overkill, contact independence, pause/isolation and cleanup passed")
	quit()


func _attack_values(chance := 1.5, sample := 0.5) -> Dictionary:
	return {"damage": Setup.WEAPON.steps[0].weapon.damage.duplicate(true), "stats": UNIT.duplicate(),
		"critical_chance": chance, "critical_sample": sample}


func _calculator() -> void:
	for case in [[0.0, 0.0, 0], [0.0, .999999, 0], [1.0, 0.0, 1], [1.0, .999999, 1],
		[1.5, 0.0, 2], [1.5, .499999, 2], [1.5, .5, 1], [1.5, .999999, 1],
		[2.0, 0.0, 2], [2.0, .999999, 2], [3.25, .24999, 4], [3.25, .25, 3], [1000000.0, .5, 1000000]]:
		var result := Calculator.resolve(_attack_values(case[0], case[1]), NO_DEFENSE, 0.0, tuning)
		assert(result.accepted and result.critical.tier == case[2], str(result))
		assert(result.damage == 40 * (case[2] + 1))
		assert(result.components[0].applied == 30 * (case[2] + 1) and result.components[1].applied == 10 * (case[2] + 1))
	var values := _attack_values(0.0)
	values.stats.power = 2.0
	values.stats.mind = 3.0
	var result := Calculator.resolve(values, {"armor": 100.0, "resistance": 0.0}, 0.0, tuning)
	assert(result.damage == 60 and result.components[0].raw == 30 and result.components[0].scaled == 60 and result.components[0].mitigated == 30)
	result = Calculator.resolve(values, {"armor": 0.0, "resistance": 200.0}, 0.0, tuning)
	assert(result.damage == 70 and result.components[1].mitigated == 10)
	values = _attack_values(.1, .11)
	values.stats.luck = 20.0
	assert(Calculator.resolve(values, NO_DEFENSE, 0.0, tuning).critical.tier == 1) # 10% -> 12%.
	values.stats.level = 1000 # Level is absent from chance calculation.
	assert(Calculator.resolve(values, NO_DEFENSE, 0.0, tuning).critical.tier == 1)
	values.critical_chance = 0.0
	assert(Calculator.resolve(values, NO_DEFENSE, 0.0, tuning).critical.tier == 0)
	assert(Calculator.resolve(values, NO_DEFENSE, .2, tuning).critical.tier == 1)
	values = _attack_values(0.0)
	values.damage = [{"kind": "physical", "amount": .6}, {"kind": "fire", "amount": .6}]
	result = Calculator.resolve(values, NO_DEFENSE, 0.0, tuning)
	assert(result.damage == 1 and result.components[0].applied + result.components[1].applied == 1)
	for invalid in [NAN, INF, -1.0, 1.0]:
		values = _attack_values(1.5, invalid)
		assert(not Calculator.resolve(values, NO_DEFENSE, 0.0, tuning).accepted)
	for invalid in [NAN, INF, -1.0, 1.0e20]:
		assert(not Calculator.resolve(_attack_values(invalid), NO_DEFENSE, 0.0, tuning).accepted)
	values = _attack_values()
	values.damage[0].kind = "unsupported"
	assert(not Calculator.resolve(values, NO_DEFENSE, 0.0, tuning).accepted)
	values = _attack_values()
	values.stats.erase("power")
	assert(not Calculator.resolve(values, NO_DEFENSE, 0.0, tuning).accepted)
	assert(not Calculator.resolve(_attack_values(), {"armor": -1, "resistance": 0}, 0.0, tuning).accepted)
	assert(not Calculator.resolve(_attack_values(), NO_DEFENSE, NAN, tuning).accepted)
	values = _attack_values(Calculator.MAX_EXACT_INTEGER)
	assert(Calculator.resolve(values, NO_DEFENSE, 0.0, tuning).code == "damage_overflow")


func _authored_validation() -> void:
	var weapon := Setup.WEAPON.duplicate(true)
	assert(ResourceSaver.save(weapon, "user://combat-weapon.tres") == OK)
	var reloaded: Resource = ResourceLoader.load("user://combat-weapon.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	assert(reloaded.steps == weapon.steps)
	for broken in ["component", "chance", "missing", "missing_damage"]:
		var changed := weapon.duplicate(true)
		match broken:
			"component": changed.steps[0].weapon.damage[0].kind = "unsupported"
			"chance": changed.steps[0].weapon.critical_chance = NAN
			"missing": changed.steps[0].weapon.erase("critical_chance")
			"missing_damage": changed.steps[0].weapon.erase("damage")
		assert(not Catalog.new([], {"fixture/weapon.tres": changed}).errors().is_empty())
	var setting := load("res://packs/settings/urban_japan/setting.tres").duplicate(true)
	setting.id = "setting.invalid_combat"
	setting.data.combat.rounding = "unsupported"
	assert(str(Catalog.new(["res://packs", "res://gameplay/pickups"], {"fixture/setting.tres": setting}).errors()).contains("data.combat"))
	DirAccess.remove_absolute("user://combat-weapon.tres")


func _transactions() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	var combat: RefCounted = run.combat
	var stream: RandomNumberGenerator = fixture.context.random.stream("combat")
	var expected := RandomNumberGenerator.new()
	expected.state = stream.state
	var sample := expected.randi() / 4294967296.0
	var attack: RefCounted = combat.form_attack(a.entity_id, a.id, a.weapon.damage, a.weapon.critical_chance, a.stats.snapshot().values)
	assert(attack.snapshot().critical_sample == sample and stream.state == expected.state)
	var state := stream.state
	var first: Dictionary = combat.hit(attack, a.entity_id)
	var second: Dictionary = combat.hit(attack, b.entity_id, .5)
	assert(first.accepted and second.accepted and first.critical.sample == second.critical.sample and stream.state == state)
	assert(second.critical.tier == 2 and second.damage == 120)
	assert(first.attribution.participant_id == a.id.serial and first.attribution.attack_id == attack.id.serial)
	var detached: Dictionary = attack.snapshot()
	detached.stats.power = 999
	detached.damage[0].amount = 999
	assert(attack.snapshot().stats.power == 1 and attack.snapshot().damage[0].amount == 30)
	var buff: RefCounted = a.stats.create_source("fixture:late_power")
	assert(buff.replace_modifiers([{"stat": "power", "op": "flat", "value": 1.0}]))
	assert(a.stats.value("power") == 2 and combat.hit(attack, a.entity_id).damage == first.damage)
	buff.remove()
	combat.retire_attack(attack)
	assert(not combat.hit(attack, a.entity_id).accepted)
	assert(combat.heal(a.entity_id, 10000).hp == 1000 and combat.heal(a.entity_id, 10).applied == 0)
	attack = combat.form_attack(a.entity_id, a.id, 1000, 0.0, UNIT, .5)
	var pending: RefCounted = combat.prepare_hit(attack, a.entity_id)
	var concurrent: RefCounted = combat.prepare_hit(attack, a.entity_id)
	first = combat.settle_hit(pending)
	second = combat.settle_hit(concurrent)
	assert(first.lethal and first.applied == 1000 and second.applied == 0 and second.overkill == 1000 and not second.lethal)
	assert(not combat.settle_hit(pending).accepted and not combat.heal(a.entity_id, 1000).accepted)
	combat.retire_attack(attack)
	var world: Node = run.get_node("World")
	var site: Rect2 = run.Content.walls[0]
	attack = combat.form_attack(b.entity_id, b.id, b.weapon.damage, 0.0, UNIT, .5)
	var building: Dictionary = combat.hit(attack, run.building_entities[site])
	assert(building.applied == 40 and world.hp[site] == 32 and building.components.size() == 2)
	combat.retire_attack(attack)
	assert(combat.heal(run.building_entities[site], 100).hp == 72)
	attack = combat.form_attack(b.entity_id, b.id, 1000, 0.0, UNIT, .5)
	assert(combat.hit(attack, run.building_entities[site]).applied == 72 and not world.standing(site))
	assert(not combat.heal(run.building_entities[site], 6).accepted)
	assert(combat.heal(run.building_entities[site], 6, true).hp == 6 and not world.standing(site))
	combat.retire_attack(attack)
	fixture.dispose()
	fixture.dispose()
	assert(combat.read_model().targets == 0 and combat.read_model().attacks == 0)
	await physics_frame


func _contact_and_snapshot() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	a.actor.place(Vector2(200, 360))
	b.actor.place(Vector2(200, 380))
	assert(fixture.actor_at(Vector2(220, 370)).is_empty())
	assert(fixture.actor_at(Vector2(180, 370)).is_empty())
	for runner in run.runners:
		run._contact(runner)
	assert(a.health.current == 980 and b.health.current == 980)
	for runner in run.runners:
		run._contact(runner)
	assert(a.health.current == 980 and b.health.current == 980)
	var source: CharacterBody2D = run.runners[0]
	var projectile: RefCounted = run.combat.form_attack(source.status_entity, null, 7, 0.0, UNIT, .5)
	assert(run.combat.hit(projectile, a.entity_id).applied == 7) # Same source, contact timer running.
	run.combat.retire_attack(projectile)
	assert(run.combat.protect_until(a.entity_id, run.ticks + 10))
	projectile = run.combat.form_attack(source.status_entity, null, 7, 0.0, UNIT, .5)
	assert(not run.combat.hit(projectile, a.entity_id).accepted)
	assert(run.combat.hit(projectile, b.entity_id).applied == 7)
	run.combat.retire_attack(projectile)
	source.contact_ready.erase(a.entity_id.serial)
	run._contact(source)
	assert(a.health.current == 973 and not source.contact_ready.has(a.entity_id.serial))
	assert(run.combat.read_model().attacks == 0)
	assert(run.combat.protect_until(a.entity_id, 0))
	# A lethal outgoing swing and incoming contact are both formed before settlement.
	for runner in run.runners:
		runner.contact_ready.clear()
	a.actor.place(Vector2(200, 360))
	a.aim = Vector2.RIGHT
	a.swing_ready = run.ticks
	run.rules._attacks(false)
	run.rules._resolve_hits(false)
	run.rules.settle_hits()
	assert(run.runners[0].hp == 0 and a.health.current == 953, str(a.health.current))
	assert(run.combat.read_model().attacks == 0)
	fixture.dispose()
	await physics_frame


func _formation_cleanup() -> void:
	# Removing a source during its swing event must retire an attack with no hits.
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	var participant: RefCounted = run.participants[0]
	participant.swing_ready = 0
	fixture.context.event_emitted.connect(func(event):
		if event.kind == &"weapon_swung":
			run.remove_participant_actor(participant.id), CONNECT_ONE_SHOT)
	run._attacks()
	assert(participant.actor == null and run.combat.read_model().attacks == 0)
	fixture.dispose()
	# Retire/free a turret target during the fire event, without closing the run.
	var other := Fixture.new(Setup.configuration())
	run = other.mount(root)
	run.participants[0].swing_ready = 10000
	run.participants[1].swing_ready = 10000
	run.ticks = 1
	assert(other.actor_at(Vector2(420, 310)).is_empty())
	var target: CharacterBody2D = run.runners[0]
	other.context.event_emitted.connect(func(event):
		if event.kind == &"turret_fired":
			run.runners.erase(target)
			target.get_parent().remove_child(target)
			target.free(), CONNECT_ONE_SHOT)
	run._attacks()
	assert(not other.context.closed and run.combat.read_model().attacks == 0)
	other.dispose()
	await physics_frame


func _lifetimes() -> void:
	var first := Fixture.new(Setup.configuration(false))
	var second := Fixture.new(first.configuration)
	var run := first.mount(root)
	var other := second.mount(root)
	var a: RefCounted = run.participants[0]
	var b: RefCounted = other.participants[0]
	var combat: RefCounted = run.combat
	var attack: RefCounted = combat.form_attack(a.entity_id, a.id, a.weapon.damage, 1.5, UNIT, .75)
	assert(not other.combat.hit(attack, b.entity_id).accepted and not combat.hit(attack, b.entity_id).accepted)
	var request: RefCounted = combat.prepare_hit(attack, a.entity_id)
	first.context.set_paused(true)
	assert(not combat.settle_hit(request).accepted and a.health.current == 1000)
	assert(combat.form_attack(a.entity_id, a.id, 1, 0.0, UNIT) == null)
	first.step(10)
	assert(run.ticks == 0 and other.ticks == 0)
	first.context.set_paused(false)
	assert(combat.settle_hit(request).applied == 80 and b.health.current == 1000)
	var old_id: RefCounted = a.entity_id
	assert(first.actor_at(Vector2(235, 360)).is_empty())
	var target: CharacterBody2D = run.runners[0]
	run.enemy_status_target(target)
	run.remove_participant_actor(a.id, true)
	assert(not combat.heal(old_id, 80).accepted)
	assert(attack.snapshot().attribution.participant_id == a.id.serial)
	var delayed: Dictionary = combat.hit(attack, target.status_entity)
	assert(delayed.accepted and delayed.attribution.source_id == old_id.serial and delayed.attribution.participant_id == a.id.serial)
	first.dispose()
	combat.shutdown()
	assert(not combat.hit(attack, old_id).accepted)
	second.dispose()
	for cycle in 2:
		var fresh := Fixture.new(Setup.configuration())
		fresh.mount(root)
		var owner: RefCounted = fresh.run.combat
		fresh.context.event_emitted.connect(func(event):
			if event.kind == &"enemy_damaged":
				fresh.context.shutdown())
		fresh.run.player.place(Vector2(200, 360))
		fresh.run.participants[0].aim = Vector2.RIGHT
		fresh.run.participants[0].swing_ready = 0
		assert(fresh.actor_at(Vector2(235, 360)).is_empty())
		fresh.run._attacks()
		assert(fresh.context.closed and owner.read_model().attacks == 0)
		fresh.dispose()
	await physics_frame


func _debug() -> void:
	var path := "res://debug/combat/scenario.gd"
	if not ResourceLoader.exists(path):
		return
	var mode: Script = load(path)
	var fixture := Fixture.new(mode.configuration())
	var run := fixture.mount(root, true, mode)
	fixture.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mode.perform(run)
	assert(run.participants[0].health.current == 920 and run.participants[1].health.current == 880)
	mode.perform(run)
	assert(run.participants[0].health.current == 880 and run.participants[1].health.current == 880)
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image: Image = fixture.viewport.get_texture().get_image()
		assert(not image.is_empty())
		var panel: Control = run.get_node("CombatProbe/Panel")
		assert(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(panel.get_global_rect()))
		var background := image.get_pixel(300, 120)
		assert(background.b > .05 and background.r > .01, "Combat probe must render its panel")
		assert(run.get_node("CombatProbe/Panel/Content/Result").text.contains("120 HP lost"))
		var folder := OS.get_environment("KB_UI_CAPTURE_DIR")
		if not folder.is_empty():
			DirAccess.make_dir_recursive_absolute(folder)
			image.save_png(folder.path_join("combat-mixed-critical.png"))
	fixture.dispose()
