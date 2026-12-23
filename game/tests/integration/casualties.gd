extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Setup := preload("res://tests/support/combat_fixture.gd")
const UNIT := {"power": 1.0, "mind": 1.0, "luck": 0.0}


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _enemy(fixture: Fixture, point: Vector2, delay := 2, radius := 40.0, affects := true) -> CharacterBody2D:
	var variant: Dictionary = fixture.run.Content.default_enemy.duplicate(true)
	variant.stats.move_speed = 0.0
	variant.contact = 0
	variant.death_effect = {"delay_ticks": delay, "radius": radius, "damage": 30,
		"critical_chance": 0.0, "affects_enemies": affects, "telegraph": true}
	assert(fixture.actor_at(point, variant).is_empty())
	var actor: CharacterBody2D = fixture.run.runners.back()
	fixture.run.enemy_status_target(actor)
	return actor


func _kill(fixture: Fixture, target: CharacterBody2D, index := 0) -> Dictionary:
	var participant: RefCounted = fixture.run.participants[index]
	var attack: RefCounted = fixture.run.combat.form_attack(participant.entity_id, participant.id, 100, 0.0, UNIT, .5)
	var request: RefCounted = fixture.run.combat.prepare_hit(attack, target.status_entity)
	var result: Dictionary = fixture.run.combat.settle_hit(request)
	assert(result.lethal and result.applied == 30 and not fixture.run.combat.settle_hit(request).accepted)
	fixture.run.combat.retire_attack(attack)
	return result


func _test() -> void:
	await _chain()
	await _budget()
	await _outcome_and_cleanup()
	print("Casualties: unique deaths/rewards, immediate passability, independent chain timers, retained/player/team Luck, budget spillover and outcome/cleanup guards passed")
	quit()


func _chain() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	for participant in [a, b]:
		participant.swing_ready = 10000
	var low: RefCounted = a.stats.create_source("fixture:luck")
	var high: RefCounted = b.stats.create_source("fixture:luck")
	assert(low.replace_modifiers([{"stat": "luck", "op": "flat", "value": 10.0}]))
	assert(high.replace_modifiers([{"stat": "luck", "op": "flat", "value": 30.0}]))
	var first := _enemy(fixture, Vector2(200, 360))
	var second := _enemy(fixture, Vector2(235, 360))
	var third := _enemy(fixture, Vector2(270, 360))
	await physics_frame
	var result := _kill(fixture, first, 1)
	assert(first.collision_layer == 0 and first.collision_mask == 0)
	assert(not second.test_move(second.transform, Vector2(-35, 0)), "Living enemy can cross the corpse before detonation")
	run.casualties._on_health_settled(result) # Duplicate delivery cannot add another record.
	assert(run.casualties.read_model().deaths.size() == 1 and run.casualties.blocks_clear())
	run.remove_participant_actor(b.id, true)
	run.set_menu_open(true) # Multiplayer menus do not pause the effect clock.
	fixture.step()
	assert(run.runners.size() == 2 and run.drops.tokens.size() == 2)
	var receipt: Dictionary = run.casualties.read_model().deaths[0]
	run.drops.record_death(receipt)
	assert(run.drops.tokens.size() == 2 and receipt.luck == 30 and receipt.luck_basis == "player")
	fixture.step()
	assert(second.hp == 0 and third.hp == 30 and run.casualties.read_model().effects[0].due_tick == 4)
	fixture.step(2)
	assert(third.hp == 0 and run.casualties.read_model().effects[0].due_tick == 6)
	fixture.step(2)
	assert(not run.casualties.blocks_clear() and run.runners.is_empty() and run.drops.tokens.size() == 6)
	var deaths: Array = run.casualties.read_model().deaths
	assert(deaths.map(func(record): return record.luck) == [30.0, 20.0, 20.0])
	assert(deaths.map(func(record): return record.tick) == [0, 2, 4])
	assert(fixture.events().filter(func(event): return event.kind == "enemy_died").size() == 3)
	assert(fixture.events().filter(func(event): return event.kind == "casualty_rewarded").size() == 3)
	assert(run.combat.read_model().attacks == 0)
	fixture.dispose()
	fixture.dispose()
	await physics_frame


func _budget() -> void:
	var fixture := Fixture.new(Setup.configuration(false))
	var run := fixture.mount(root)
	run.participants[0].swing_ready = 10000
	for index in 65:
		_kill(fixture, _enemy(fixture, Vector2(200, 360), 0, 1.0, false))
	run.casualties.settle()
	assert(run.casualties.read_model().deaths.size() == 65 and run.casualties.read_model().effects.size() == 1)
	assert(run.casualties.has_due_work() and run.casualties.blocks_clear() and run.drops.tokens.size() == 130)
	run.casualties.settle()
	assert(run.casualties.read_model().effects.size() == 1, "Reentry cannot reset the tick budget")
	fixture.context.set_paused(true)
	fixture.step(100)
	assert(run.ticks == 0 and run.casualties.has_due_work())
	fixture.context.set_paused(false)
	fixture.step()
	assert(not run.casualties.blocks_clear() and run.drops.tokens.size() == 130)
	assert(fixture.events().filter(func(event): return event.kind == "death_effect_detonated").size() == 65)
	fixture.dispose()
	await physics_frame


func _outcome_and_cleanup() -> void:
	var fixture := Fixture.new(Setup.configuration(false))
	var run := fixture.mount(root)
	run.player.place(Vector2(200, 360))
	run.participants[0].swing_ready = 10000
	var victim := _enemy(fixture, Vector2(230, 360), 2, 40.0, false)
	victim.definition.death_effect.damage = 2000
	# Re-register fixture-owned explicit definition before any death, as spawning does.
	run.casualties.retire_target(victim.status_entity)
	run.casualties.register_actor(victim.status_entity, victim, "enemy", victim.definition)
	_kill(fixture, victim)
	fixture.step()
	assert(run.runners.is_empty() and run.casualties.blocks_clear() and not run.defeated)
	fixture.step()
	assert(run.player.hp == 0 and run.defeated and not run.casualties.blocks_clear())
	fixture.dispose()
	# Reentrant reward delivery commits once; shutdown releases queued attacks/subscriptions.
	var other := Fixture.new(Setup.configuration())
	run = other.mount(root)
	var casualty_owner: RefCounted = run.casualties
	casualty_owner.reward_ready.connect(func(_record): casualty_owner.settle())
	_kill(other, _enemy(other, Vector2(200, 360), 100))
	run._resolve_rewards()
	assert(run.drops.tokens.size() == 2 and casualty_owner.blocks_clear())
	other.context.shutdown()
	assert(run.combat.read_model().attacks == 0 and casualty_owner.read_model().effects.is_empty())
	assert(not run.combat.settled.is_connected(casualty_owner._on_health_settled))
	other.dispose()
	await physics_frame
