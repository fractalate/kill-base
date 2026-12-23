extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Encounters := preload("res://gameplay/maps/encounters.gd")
const Encounter := preload("res://gameplay/maps/encounter.gd")
const Difficulty := preload("res://gameplay/maps/encounter_difficulty.gd")


func _initialize() -> void:
	create_timer(50).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _configuration(multiplayer: bool, difficulty: int, hunters := false, endless := false) -> Fixture.Config:
	var authored := Encounters.new()
	var profile := Difficulty.new()
	profile.count_multipliers.assign([1.0, 1.5])
	profile.hp_multipliers.assign([1.0, 2.0])
	profile.xp_multipliers.assign([1.0, 1.25])
	profile.bp_multipliers.assign([1.0, 2.0])
	for tick in [1, 3]:
		var wave := Encounter.new()
		wave.tick = tick
		wave.approach = "west" if tick == 1 else "east"
		wave.count = 2 if tick == 1 and not hunters else 1
		wave.spacing = 0
		wave.difficulty = profile
		wave.one_per_participant = hunters
		authored.stage.append(wave)
	authored.final_wave_tick = 3
	var following := Encounter.new()
	following.tick = 1
	following.count = 1
	following.spacing = 0
	following.difficulty = profile
	authored.continuation.append(following)
	authored.continuation_repeat_ticks = 4
	authored.continuation_count_growth = 2.0
	var lineup := [{"slot": "fixture.1", "defender_id": "defender.nao"}]
	if multiplayer:
		lineup.append({"slot": "fixture.2", "defender_id": "defender.rin"})
	return Fixture.map_configuration(null, authored, {"seed": 69, "difficulty_count": difficulty,
		"play_mode": "multiplayer" if multiplayer else "solo", "starting_lineup": lineup,
		"run_type": "endless" if endless else "stage"})


func _test() -> void:
	var solo := Fixture.new(_configuration(false, 2))
	var multi := Fixture.new(_configuration(true, 2))
	var lower := Fixture.new(_configuration(true, 1))
	var upper := Fixture.new(_configuration(true, 8))
	for fixture in [solo, multi, lower, upper]:
		fixture.mount(root)
		fixture.step()
		assert(fixture.run.schedule.spawned[0] == (2 if fixture == lower else 3))
		assert(fixture.run.runners[0].hp == (30 if fixture == lower else 60))
		assert(fixture.run.runners[0].definition.xp == (5 if fixture == lower else 6.25))
		assert(fixture.run.runners[0].definition.bp == (2 if fixture == lower else 4))
	assert(solo.run.schedule.waves == multi.run.schedule.waves and multi.run.schedule.waves == upper.run.schedule.waves)
	multi.run.remove_participant_actor(multi.run.participants[1].id, true)
	for fixture in [solo, multi, lower, upper]:
		fixture.step(2)
		assert(fixture.run.schedule.stage_dispatched())
		assert(fixture.run.runners.size() == (3 if fixture == lower else 5), "Earlier enemies carry into the next on-time wave")
		assert(fixture.run.schedule.read_model().final_wave_started)
	assert(multi.run.schedule.read_model().difficulty_count == 2 and multi.run.schedule.read_model().actual_participants == 2)
	assert(solo.run.schedule.start_continuation(3))
	assert(not solo.run.schedule.start_continuation(3))
	solo.step()
	assert(solo.run.schedule.waves.back().count == 2 and solo.run.runners.size() == 7)
	solo.step(4)
	assert(solo.run.schedule.waves.back().count == 3 and solo.run.runners.size() == 10)
	assert(not solo.run.defeated and solo.run.schedule.read_model().cycles_prepared == 2)
	solo.context.set_paused(true)
	var stopped: Dictionary = solo.run.schedule.read_model()
	solo.step(100)
	assert(solo.run.schedule.read_model() == stopped)
	for fixture in [solo, multi, lower, upper]:
		fixture.dispose()
	await _hunters()
	await _endless()
	await _shipped_scaling()
	print("Wave runtime: frozen scaling/rewards, actual-lineup hunters, overlap, final-wave metadata, repeated escalation, pause/isolation and cleanup passed")
	quit()


func _hunters() -> void:
	var fixture := Fixture.new(_configuration(true, 8, true))
	var run := fixture.mount(root)
	fixture.step()
	assert(run.runners.size() == 2 and run.schedule.waves[0].count == 2)
	var assigned: Array = run.runners.map(func(enemy): return enemy.state.assignment().participant_id)
	assert(assigned == fixture.context.participant_ids().map(func(identity): return identity.serial))
	for enemy in run.runners:
		enemy.definition.priorities = ["assigned_defender", "core", "defender"]
		var owner: RefCounted = run.participants.filter(func(participant): return participant.id.serial == enemy.state.assignment().participant_id)[0]
		assert(enemy.select_target(run.get_node("World"), Vector2.INF, true) == owner.actor.position)
	fixture.dispose()
	await physics_frame


func _endless() -> void:
	var config := _configuration(false, 1, false, true)
	var first := Fixture.new(config)
	var second := Fixture.new(config)
	for fixture in [first, second]:
		fixture.mount(root)
		fixture.step(10)
		assert(fixture.run.schedule.read_model().continuation_start == 4)
		assert(fixture.run.schedule.read_model().cycles_prepared == 2)
		assert(fixture.run.schedule.read_model().accepted == 6 and fixture.run.schedule.rejected.is_empty())
	assert(first.events() == second.events())
	first.dispose()
	first.dispose()
	assert(not second.context.closed)
	second.dispose()
	await physics_frame


func _shipped_scaling() -> void:
	var fixture := Fixture.new(Fixture.resolve({"difficulty_count": 2}))
	var run := fixture.mount(root)
	run.ticks = 54
	run.advance_phase(&"expiry", 54, 1.0 / 60)
	assert(run.schedule.waves[0].base_count == 50 and run.schedule.waves[0].count == 80)
	assert(run.runners[0].hp == 33 and run.runners[0].definition.xp == 5.5 and run.runners[0].definition.bp == 3)
	fixture.dispose()
	await physics_frame
