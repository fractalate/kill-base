extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Status := preload("res://gameplay/status/runtime.gd")
const Setup := preload("res://tests/support/status_fixture.gd")
const Values := preload("res://core/session/values.gd")
const Participant := preload("res://gameplay/defenders/participant.gd")
const Source := preload("res://gameplay/stats/defender_stat_sources.gd")


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): quit(1))
	_test.call_deferred()


func mod(stat: String, value: float, op := "percent") -> Dictionary:
	return {"stat": stat, "op": op, "value": value}


func _test() -> void:
	_timelines()
	_combined_producers()
	_invalid_and_removal()
	_additional_boundaries()
	_reentrant()
	await _live_gates()
	await _movement_boundary()
	await _retained_and_parallel()
	await _debug()
	print("Statuses: independent/extended/combined timelines, 30% for 24s, producer groups, atomic rejection, gates, expiry ordering, retention/isolation, pause and reentrant teardown passed")
	quit()


func _service() -> Dictionary:
	var fixture := Fixture.new(Fixture.wave_configuration([]))
	fixture.create_context()
	var status := Status.new(fixture.context)
	assert(fixture.context.bind(&"statuses", status))
	var stats: Dictionary = Fixture.Content.prototype().defender.stats
	var owner := Source.new("defender.nao", {"stats": stats}, "solo")
	var target := status.register_target(fixture.context.participant_ids()[0], "defender", owner.stats)
	var source := status.create_source("fixture", "controlled applications")
	return {"fixture": fixture, "status": status, "owner": owner, "target": target, "source": source}


func _finish(state: Dictionary) -> void:
	state.fixture.dispose()
	state.owner.shutdown()


func _timelines() -> void:
	# Same strengths/durations with deliberately different stack rules.
	for policy in ["independent", "duration", "strength_duration"]:
		var state := _service()
		var definition := Setup.definition("fixture.timeline", [mod("attack_speed", .2)], 600, policy)
		assert(state.status.apply(state.source, state.target, definition).accepted)
		state.fixture.step(120)
		assert(state.status.apply(state.source, state.target, definition).accepted)
		var expected := 1.2 if policy == "duration" else 1.4
		assert(is_equal_approx(state.owner.stats.value("attack_speed"), expected))
		state.fixture.step(479)
		assert(is_equal_approx(state.owner.stats.value("attack_speed"), expected))
		state.fixture.step()
		assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.2 if policy == "independent" else expected))
		state.fixture.step(120)
		assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.0 if policy == "independent" else expected))
		state.fixture.step(479)
		assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.0 if policy == "independent" else expected))
		state.fixture.step()
		assert(state.owner.stats.value("attack_speed") == 1 and state.status.read_model().groups.is_empty())
		_finish(state)


func _combined_producers() -> void:
	var state := _service()
	var pickup := load("res://debug/status/pickup.tres").duplicate(true)
	var building := load("res://debug/status/building.tres").duplicate(true)
	var pickups: Status.Handle = state.status.create_source("pickup", "magnet: two individual copies")
	var activity: Status.Handle = state.status.create_source("building", "team activity")
	assert(state.status.apply(pickups, state.target, pickup).accepted)
	state.fixture.step(360) # Four seconds left from the original ten.
	for copy in 2:
		assert(state.status.apply(pickups, state.target, pickup).accepted)
	var model: Dictionary = state.status.read_model()
	assert(model.groups.size() == 1 and model.groups[0].entries.size() == 3)
	assert(model.groups[0].entries[0].remaining_ticks == 1440) # 24 seconds.
	assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.3))
	assert(state.status.retire_source(pickups)) # Collection removes physical producers, not their buffs.
	pickup.modifiers[0].value = 999 # Authored-resource changes cannot mutate the running instance.
	model.groups[0].definition.modifiers[0].value = 999
	model.groups[0].entries.clear()
	state.fixture.step(1439)
	assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.3))
	state.fixture.step()
	assert(state.owner.stats.value("attack_speed") == 1)
	_finish(state)
	# Both producer orders, plus a teammate unaffected by the collector's pickup.
	for building_first in [false, true]:
		state = _service()
		pickup = load("res://debug/status/pickup.tres").duplicate(true)
		pickups = state.status.create_source("pickup", "pickup")
		activity = state.status.create_source("building", "building")
		var first = building if building_first else pickup
		var second = pickup if building_first else building
		assert(state.status.apply(activity if building_first else pickups, state.target, first).accepted)
		state.fixture.step(660 if building_first else 360) # Four seconds remain.
		assert(state.status.apply(pickups if building_first else activity, state.target, second).accepted)
		var remaining: int = 840 if building_first else 1140
		assert(state.status.read_model().groups[0].entries[0].remaining_ticks == remaining)
		assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.3))
		state.fixture.step(remaining - 1)
		assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.3))
		state.fixture.step()
		assert(state.owner.stats.value("attack_speed") == 1)
		_finish(state)


func _reject(state: Dictionary, definition: Status.Definition, code: String, source: Status.Handle = null, target: Status.Handle = null) -> void:
	var before: Dictionary = state.status.read_model()
	var stats: Dictionary = state.owner.stats.snapshot()
	var events: Array = state.fixture.events()
	var result: Dictionary = state.status.apply(source if source else state.source, target if target else state.target, definition)
	assert(not result.accepted and result.code == code, str(result))
	assert(state.status.read_model() == before and state.owner.stats.snapshot() == stats and state.fixture.events() == events)


func _invalid_and_removal() -> void:
	var state := _service()
	var definition := Setup.definition("fixture.invalid", [mod("luck", 20, "flat")], 10)
	for field in ["id", "stack_group", "stack_policy", "overflow_policy", "differing_strength_policy", "source_retirement", "revocation_policy"]:
		var invalid := definition.duplicate(true)
		invalid.set(field, "")
		_reject(state, invalid, "invalid_definition")
	for field in ["duration_ticks", "max_stacks", "max_duration_ticks"]:
		var invalid := definition.duplicate(true)
		invalid.set(field, 0)
		_reject(state, invalid, "invalid_definition")
	for value in [NAN, INF, 1e20]:
		var invalid := definition.duplicate(true)
		invalid.modifiers[0].value = value
		_reject(state, invalid, "invalid_definition")
	for invalid_modifiers in [[{"stat":"luck"}], [mod("unknown", 1)], [mod("luck", -1, "multiply")]]:
		var invalid := definition.duplicate(true)
		invalid.modifiers.assign(invalid_modifiers)
		_reject(state, invalid, "invalid_definition")
	var enemy_only := definition.duplicate(true)
	enemy_only.target_kinds.assign(["enemy"])
	_reject(state, enemy_only, "ineligible")
	var wrong_source := definition.duplicate(true)
	wrong_source.source_kinds.assign(["attack"])
	_reject(state, wrong_source, "ineligible")
	var duration := Setup.definition("fixture.duration", [mod("luck", 20, "flat")], 10, "duration")
	var effect: Dictionary = state.status.apply(state.source, state.target, duration)
	assert(effect.accepted)
	var changed := duration.duplicate(true)
	changed.modifiers[0].value = 30
	_reject(state, changed, "incompatible_stack")
	changed = duration.duplicate(true)
	changed.max_stacks += 1
	_reject(state, changed, "incompatible_stack")
	assert(effect.handle.remove() and not effect.handle.remove())
	var limited := definition.duplicate(true)
	limited.max_stacks = 1
	effect = state.status.apply(state.source, state.target, limited)
	_reject(state, limited, "stack_overflow")
	assert(effect.handle.remove())
	limited = Setup.definition("fixture.duration_limit", [mod("luck", 20, "flat")], 10, "strength_duration")
	limited.max_duration_ticks = 15
	effect = state.status.apply(state.source, state.target, limited)
	_reject(state, limited, "duration_overflow")
	assert(effect.handle.remove())
	limited.max_duration_ticks = 30
	limited.modifiers[0].value = 6e11
	effect = state.status.apply(state.source, state.target, limited)
	_reject(state, limited, "strength_overflow")
	assert(effect.handle.remove())
	# Explicit removal, producer retirement policy, target retirement, and foreign handles.
	var other := _service()
	var foreign := Status.new(other.fixture.context)
	assert(not state.fixture.context.bind(&"foreign_status", foreign))
	var malformed := Status.Handle.new()
	assert(not malformed.remove())
	_reject(state, definition, "invalid_handle", malformed)
	_reject(state, definition, "invalid_handle", other.source)
	_reject(state, definition, "invalid_handle", state.source, other.target)
	assert(state.status.register_target(other.fixture.context.participant_ids()[0], "defender", state.owner.stats) == null)
	assert(state.status.register_target(state.fixture.context.participant_ids()[0], "defender", state.owner.stats) == null)
	var revoking := definition.duplicate(true)
	revoking.source_retirement = "revoke_group"
	effect = state.status.apply(state.source, state.target, revoking)
	assert(effect.accepted and state.owner.stats.value("luck") == 20)
	assert(state.status.retire_source(state.source))
	assert(state.owner.stats.value("luck") == 0 and not effect.handle.remove())
	_reject(state, definition, "invalid_handle")
	state.source = state.status.create_source("fixture", "replacement")
	effect = state.status.apply(state.source, state.target, definition)
	assert(effect.accepted and state.status.retire_target(state.target))
	assert(state.owner.stats.value("luck") == 0 and not effect.handle.remove())
	_reject(state, definition, "invalid_handle")
	assert(not state.status.allows(state.target, "move"))
	assert(Values.valid(state.status.read_model()))
	_finish(state)
	assert(not effect.handle.remove() and not state.status.retire_source(state.source))
	assert(other.status.apply(other.source, other.target, definition).accepted)
	_finish(other)


func _additional_boundaries() -> void:
	var state := _service()
	var definition := Setup.definition("fixture.differing_independent", [mod("luck", 20, "flat")], 5)
	var first: Dictionary = state.status.apply(state.source, state.target, definition)
	definition.modifiers[0].value = 30
	definition.duration_ticks = 10
	assert(state.status.apply(state.source, state.target, definition).accepted)
	assert(state.owner.stats.value("luck") == 50)
	assert(first.handle.remove() and state.owner.stats.value("luck") == 30)
	state.fixture.step(10)
	assert(state.owner.stats.value("luck") == 0)
	# Flat and percentage bonuses share the stat's one authoritative group/deadline.
	var pickup := load("res://debug/status/pickup.tres").duplicate(true)
	var building := load("res://debug/status/building.tres").duplicate(true)
	pickup.modifiers[0] = mod("attack_speed", .1, "flat")
	var source: Status.Handle = state.status.create_source("pickup", "flat pickup")
	var producer: Status.Handle = state.status.create_source("building", "percentage activity")
	assert(state.status.apply(source, state.target, pickup).accepted)
	assert(state.status.apply(producer, state.target, building).accepted)
	assert(state.status.read_model().groups.size() == 1 and is_equal_approx(state.owner.stats.value("attack_speed"), 1.32))
	state.fixture.step(1500)
	assert(state.owner.stats.value("attack_speed") == 1)
	# Explicit source retirement revokes the whole combined group, including the other producer.
	pickup.source_retirement = "revoke_group"
	building.source_retirement = "revoke_group"
	assert(state.status.apply(source, state.target, pickup).accepted)
	assert(state.status.apply(producer, state.target, building).accepted)
	assert(state.status.retire_source(source) and state.status.read_model().groups.is_empty())
	assert(state.owner.stats.value("attack_speed") == 1)
	# Unlimited is an explicit count policy; it never removes the duration envelope.
	definition.max_stacks = -1
	for i in 20:
		assert(state.status.apply(state.source, state.target, definition).accepted)
	state.fixture.step(10)
	assert(state.status.read_model().groups.is_empty())
	for field in ["target_kinds", "source_kinds"]:
		var invalid := definition.duplicate(true)
		invalid.get(field).clear()
		_reject(state, invalid, "invalid_definition")
	var invalid := definition.duplicate(true)
	invalid.blocked_capabilities.assign(["unknown"])
	_reject(state, invalid, "invalid_definition")
	var entity: Fixture.Context.Ids.EntityId = state.fixture.context.register_entity()
	var building_target: Status.Handle = state.status.register_target(entity, "building")
	_reject(state, definition, "missing_stats", state.source, building_target)
	var enemy_stats := Status.Stats.new({"max_hp":30, "recovery":0, "move_speed":82, "attack_speed":1})
	var enemy_target: Status.Handle = state.status.register_target(state.fixture.context.register_entity(), "enemy", enemy_stats)
	_reject(state, definition, "unsupported_stat", state.source, enemy_target)
	assert(not state.status.allows(state.target, "unknown"))
	# A colliding foreign StatSet source is rejected before creating status state.
	var collision: Status.Stats.ModifierSource = state.owner.stats.create_source("status:%d:%d" % [state.fixture.context.id, state.status._next + 1])
	_reject(state, definition, "stat_source_conflict")
	assert(collision.remove())
	# Save/reload authored fixture values and trace the edited value to the evaluator.
	var edited := load("res://debug/status/pickup.tres").duplicate(true)
	edited.modifiers[0].value = .15
	var path := "user://kb51-edited-status.tres"
	assert(ResourceSaver.save(edited, path) == OK)
	var loaded := load(path)
	assert(loaded.errors().is_empty())
	source = state.status.create_source("pickup", "saved authored value")
	assert(state.status.apply(source, state.target, loaded).accepted)
	assert(is_equal_approx(state.owner.stats.value("attack_speed"), 1.15))
	DirAccess.remove_absolute(path)
	_finish(state)
	enemy_stats.shutdown()


func _reentrant() -> void:
	# Teardown can be requested synchronously from StatSet.changed at creation or expiry.
	for at_expiry in [false, true]:
		var state := _service()
		var definition := Setup.definition("fixture.reentrant", [mod("luck", 20, "flat")], 1)
		if at_expiry:
			assert(state.status.apply(state.source, state.target, definition).accepted)
		state.owner.stats.changed.connect(func(): state.fixture.context.shutdown())
		if at_expiry:
			state.fixture.step()
		else:
			assert(not state.status.apply(state.source, state.target, definition).accepted)
		assert(state.fixture.context.closed and state.status.read_model().is_empty())
		assert(state.owner.stats.value("luck") == 0 and state.owner.stats.snapshot().sources.is_empty())
		_finish(state)
	# Mutation callbacks cannot insert/remove effects half way through an application.
	var state := _service()
	var definition := Setup.definition("fixture.busy", [mod("luck", 20, "flat")], 1)
	state.owner.stats.changed.connect(func():
		assert(state.status.apply(state.source, state.target, definition).code == "status_closed_or_busy"))
	assert(state.status.apply(state.source, state.target, definition).accepted)
	state.fixture.step()
	_finish(state)

	# A target's one retirement callback may arrive during a stat change.
	state = _service()
	state.owner.stats.changed.connect(func(): state.status.retire_target(state.target))
	assert(state.status.apply(state.source, state.target, definition).accepted)
	assert(state.owner.stats.value("luck") == 0 and state.status.read_model().groups.is_empty())
	assert(not state.status.allows(state.target, "move"))
	_finish(state)


func _lineup(picks: Array = ["nao", "rin"]) -> Fixture.Config:
	var lineup: Array = []
	for pick in picks:
		lineup.append({"slot": "fixture.%d" % lineup.size(), "defender_id": "defender." + pick})
	return Fixture.wave_configuration([], {"play_mode": "multiplayer", "difficulty_count": picks.size(),
		"starting_lineup": lineup, "modifiers": {"allow_duplicate_defenders": true, "enemy_fire_spread_to_defenders": false}})


func _gate(run: Node, target: Status.Handle, capabilities: Array, ticks: int) -> Status.Handle:
	var definition := Setup.definition("fixture.gate", [], ticks)
	definition.blocked_capabilities.assign(capabilities)
	var source: Status.Handle = run.statuses.create_source("fixture", "controlled capability restriction")
	var result: Dictionary = run.statuses.apply(source, target, definition)
	assert(result.accepted)
	return result.handle


func _live_gates() -> void:
	var fixture := Fixture.new(_lineup())
	var run := fixture.mount(root, true)
	await physics_frame
	var p: Participant = run.participants[0]
	var q: Participant = run.participants[1]
	var source: Status.Handle = run.statuses.create_source("building", "team bonus")
	var pickup: Status.Handle = run.statuses.create_source("pickup", "personal bonus")
	assert(run.statuses.apply(pickup, p.status_target, load("res://debug/status/pickup.tres")).accepted)
	for participant in run.participants:
		assert(run.statuses.apply(source, participant.status_target, load("res://debug/status/building.tres")).accepted)
	assert(is_equal_approx(p.stats.value("attack_speed"), 1.3) and is_equal_approx(q.stats.value("attack_speed"), 1.5))
	assert(run.statuses.read_model().groups.size() == 2)
	# Authored +10% and +20% reach actual independent automatic swing deadlines.
	p.swing_ready = 0
	q.swing_ready = 0
	run._attacks()
	assert(p.swing_ready == ceili(p.weapon.interval / 1.3) and q.swing_ready == ceili(q.weapon.interval / 1.5))
	p.swing_ready = 0
	q.swing_ready = 0
	var gate := _gate(run, p.status_target, ["move", "attack"], 2)
	var initial: Vector2 = p.actor.position
	var q_initial: Vector2 = q.actor.position
	fixture.move_at(1, Vector2.RIGHT)
	fixture.move_at(1, Vector2.RIGHT, 1)
	fixture.step()
	await physics_frame
	assert(p.actor.position == initial and q.actor.position.x > q_initial.x)
	assert(p.swing_ready == 0 and q.swing_ready > 0)
	fixture.move_at(2, Vector2.RIGHT)
	fixture.step() # Command movement is still restricted, then expiry permits automatic attacks.
	await physics_frame
	assert(p.actor.position == initial and p.swing_ready > 2 and not gate.remove())
	fixture.move_at(3, Vector2.RIGHT)
	fixture.step()
	await physics_frame
	assert(p.actor.position.x > initial.x)
	# Controlled enemy, contact and turret ability consumers use production rules.
	var world := run.get_node("World")
	var turret: Rect2 = run.Content.turrets[0]
	var point := turret.get_center() + Vector2(0, 72)
	assert(fixture.actor_at(point).is_empty())
	var enemy: Node = run.runners.back()
	var target: Status.Handle = run.enemy_status_target(enemy)
	var enemy_gate := _gate(run, target, ["move", "attack", "contact"], 2)
	var initial_enemy: Vector2 = enemy.position
	enemy.melee_ready = 0
	enemy.obstacle = turret
	var hp: int = world.hp[turret]
	# Contact attempted while restrictions are active neither hits nor spends the pair cooldown.
	p.actor.place(point + Vector2(18, 0))
	q.actor.place(point + Vector2(-18, 0))
	var p_hp: int = p.health.current
	var q_hp: int = q.health.current
	run._contact(enemy)
	assert(p.health.current == p_hp and q.health.current == q_hp and enemy.contact_ready.is_empty())
	run._resolve_hits()
	assert(world.hp[turret] == hp and enemy.melee_ready == 0)
	for rect in run.Content.turrets:
		run.weapons.set_building_deadline(run.get_node("World").buildings.id_at(rect), run.ticks + 1000)
	run.weapons.set_building_deadline(run.get_node("World").buildings.id_at(turret), 0)
	var building_gate := _gate(run, run.building_status_targets[turret], ["building_ability"], 2)
	p.swing_ready = run.ticks + 1000
	q.swing_ready = run.ticks + 1000
	run._attacks()
	assert(run.weapons.building_deadline(run.get_node("World").buildings.id_at(turret)) == 0)
	fixture.step()
	await physics_frame
	assert(enemy.position == initial_enemy and run.weapons.building_deadline(run.get_node("World").buildings.id_at(turret)) == 0)
	fixture.step() # Restrictions expire before movement/attacks/contact/building operation.
	await physics_frame
	assert(not enemy_gate.remove() and not building_gate.remove())
	assert(run.statuses.allows(target, "move") and run.weapons.building_deadline(run.get_node("World").buildings.id_at(turret)) > run.ticks)
	# Position explicitly for contact after normal movement/targeting; preserve per-pair cooldowns.
	enemy.position = initial_enemy
	p.actor.place(point + Vector2(18, 0))
	q.actor.place(point + Vector2(-18, 0))
	enemy.contact_ready.clear()
	run._contact(enemy)
	assert(p.health.current < p_hp and q.health.current < q_hp)
	var hit_hp: int = p.health.current
	run._contact(enemy)
	assert(p.health.current == hit_hp and enemy.contact_ready.size() == 2)
	assert(enemy.melee_ready == 0)
	enemy.obstacle = turret
	run._resolve_hits()
	assert(enemy.melee_ready > run.ticks and world.hp[turret] < hp)
	var temporary := Setup.apply(run.statuses, target, "enemy cadence", [mod("attack_speed", .2)], 50)
	enemy.free()
	run.runners.clear()
	assert(not temporary.remove() and not run.statuses.allows(target, "attack"))
	fixture.dispose()
	fixture.dispose()

	# Removing an enemy synchronously during modifier creation also closes its Stats.
	fixture = Fixture.new(Fixture.wave_configuration([]))
	run = fixture.mount(root)
	assert(fixture.actor_at(run.player.position + Vector2(80, 0)).is_empty())
	enemy = run.runners.back()
	target = run.enemy_status_target(enemy)
	var enemy_stats: Status.Stats = enemy.stats
	enemy_stats.changed.connect(func():
		if is_instance_valid(enemy):
			var body: Node = enemy
			body.free())
	var application := Setup.definition("fixture.remove_during_apply", [mod("attack_speed", .2)], 10)
	var attacker: Status.Handle = run.statuses.create_source("fixture", "reentrant actor removal")
	assert(not run.statuses.apply(attacker, target, application).accepted)
	assert(enemy_stats.closed and not run.statuses.allows(target, "move"))
	run.runners.clear()
	fixture.dispose()


func _movement_boundary() -> void:
	var fixture := Fixture.new(Fixture.wave_configuration([]))
	var run := fixture.mount(root)
	await physics_frame
	var p: Participant = run.participants[0]
	Setup.apply(run.statuses, p.status_target, "one tick speed", [mod("move_speed", 1.0)], 1)
	Setup.apply(run.statuses, p.status_target, "one tick maximum", [mod("max_hp", 100, "flat")], 1)
	assert(p.health.current == 100 and p.health.maximum == 200)
	p.health.heal(80)
	var start: Vector2 = p.actor.position
	fixture.move_at(1, Vector2.RIGHT)
	fixture.step()
	await physics_frame
	assert(absf(p.actor.position.x - start.x - 6.4) < .02)
	assert(p.stats.value("move_speed") == 192 and p.health.current == 100 and p.health.maximum == 100)
	fixture.dispose()


func _retained_and_parallel() -> void:
	for picks in [["nao", "nao"], ["nao", "rin"]]:
		var first := Fixture.new(_lineup(picks))
		var second := Fixture.new(_lineup(picks))
		var run := first.mount(root)
		var other := second.mount(root)
		var a: Participant = run.participants[0]
		var b: Participant = run.participants[1]
		var charm := b.stats.create_source("controlled Luck contribution", {}, [mod("luck", 50, "flat")])
		assert(charm != null)
		var effect := Setup.apply(run.statuses, b.status_target, "retained Luck", [mod("luck", 20, "flat")], 3)
		assert(run.remove_participant_actor(b.id, true))
		assert(b.stats.value("luck") == 70 and b.stats.snapshot().permanent_luck == 50)
		assert(not charm.remove())
		run.set_participant_menu_open(a.id, true)
		first.step(2)
		assert(b.stats.value("luck") == 70 and other.ticks == 0 and other.participants[1].stats.value("luck") == 0)
		first.step()
		assert(b.stats.value("luck") == 50 and not effect.remove())
		var retained := Setup.apply(run.statuses, a.status_target, "physical removal", [mod("luck", 7, "flat")], 5)
		a.actor.free()
		assert(a.stats.value("luck") == 7)
		# Explicit revocation differs from actor removal; does not affect the other retained target.
		assert(retained.remove() and a.stats.value("luck") == 0 and b.stats.value("luck") == 50)
		first.dispose()
		assert(not effect.remove() and not other.context.closed)
		second.dispose()
	var fixture := Fixture.new(Fixture.wave_configuration([]))
	var run := fixture.mount(root)
	var p: Participant = run.participants[0]
	Setup.apply(run.statuses, p.status_target, "paused retained Luck", [mod("luck", 20, "flat")], 2)
	run.remove_participant_actor(p.id, true)
	run.set_menu_open(true)
	fixture.step(10)
	assert(run.ticks == 0 and p.stats.value("luck") == 20)
	run.set_menu_open(false)
	fixture.context.step()
	assert(p.stats.value("luck") == 20)
	fixture.context.step()
	assert(p.stats.value("luck") == 0)
	fixture.dispose()
	await physics_frame


func _debug() -> void:
	var scenario := load("res://debug/status/scenario.gd")
	if scenario == null:
		return
	var fixture := Fixture.new(scenario.configuration())
	var run := fixture.mount(root, true, scenario)
	await physics_frame
	scenario.perform(run)
	assert(is_equal_approx(run.participants[0].stats.value("attack_speed"), 1.3))
	scenario.perform(run)
	assert(not run.statuses.allows(run.participants[0].status_target, "move"))
	await _capture_status_view(fixture)
	scenario.perform(run)
	assert(run.participants[0].stats.value("attack_speed") == 1)
	fixture.step(180)
	assert(run.statuses.allows(run.participants[0].status_target, "move"))
	assert(Values.valid(run.context.read_model(&"legacy").statuses))
	fixture.dispose()


func _capture_status_view(fixture: Fixture) -> void:
	if DisplayServer.get_name() == "headless":
		return
	fixture.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var run: Node = fixture.run
	run.participants[0].actor.place(Vector2(900, 360))
	run.participants[1].actor.place(Vector2(1000, 360))
	run._update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = fixture.viewport.get_texture().get_image()
	for index in run.participants.size():
		var participant: Participant = run.participants[index]
		var rect: Rect2 = run.get_node("World").catalog.frame_rect(participant.definition.sprite, participant.actor.ground.anchor().round())
		var pixels := 0
		for y in range(int(rect.position.y), int(rect.end.y)):
			for x in range(int(rect.position.x), int(rect.end.x)):
				var color := image.get_pixel(x, y)
				if (index == 0 and color.r > .6 and color.r > color.b * 1.5) or (index == 1 and color.b > .6 and color.b > color.r * 1.5):
					pixels += 1
		assert(pixels > 20)
	var capture := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not capture.is_empty():
		DirAccess.make_dir_recursive_absolute(capture)
		assert(image.save_png(capture.path_join("status-buffs-restriction.png")) == OK)
