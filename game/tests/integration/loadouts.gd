extends SceneTree

const Fixture := preload("res://tests/support/run_fixture.gd")
const Setup := preload("res://tests/support/loadout_fixture.gd")
const Equipment := preload("res://gameplay/equipment/definition.gd")
const StatusFixture := preload("res://tests/support/status_fixture.gd")
const Participant := preload("res://gameplay/defenders/participant.gd")
const Catalog := preload("res://core/content_registry/catalog.gd")


func _initialize() -> void:
	create_timer(60).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _test() -> void:
	_authored_validation()
	await _independence(["nao", "nao"])
	await _independence(["nao", "rin"])
	await _slots_and_pool()
	_frozen_pool()
	await _authoring()
	await _consumers()
	await _retention_and_restart()
	await _reentrancy()
	await _debug()
	print("Loadouts: authored levels, independent tracks/instances, frozen pools, preview agreement, stale/invalid atomicity, real Reach/cadence/weapon hits, retained participants, concurrent runs, restart and reentrant cleanup passed")
	quit()


func _authored_validation() -> void:
	var weapon: Resource = load("res://packs/weapons/japanese_weapons/naginata/weapon.tres").duplicate(true)
	var gear: Resource = load("res://packs/gear/urban_japan/portable_wifi/gear.tres").duplicate(true)
	assert(weapon.maximum_level == 3 and weapon.steps.size() == 3)
	for broken in ["maximum", "missing_modifiers", "trigger", "pattern", "nonfinite", "fractional_ticks", "missing_reach"]:
		var item: Resource = weapon.duplicate(true)
		match broken:
			"maximum": item.maximum_level = 4
			"missing_modifiers": item.steps[1].erase("modifiers")
			"trigger": item.steps[1].trigger = "attack_completed"
			"pattern": item.steps[1].weapon.reverse_shot = true
			"nonfinite": item.steps[1].weapon.reach = INF
			"fractional_ticks": item.steps[1].weapon.interval = 12.5
			"missing_reach": item.steps[0].weapon.erase("reach")
		var catalog := Catalog.new([], {"fixture/broken.tres": item})
		assert(not catalog.errors().is_empty(), broken)
		assert(str(catalog.errors()).contains("fixture/broken.tres"))
	var missing := Equipment.new()
	missing.kind = "gear"
	missing.id = "gear.missing"
	missing.data = {"name": "Missing fields"}
	assert(str(Catalog.new([], {"fixture/missing.tres": missing}).errors()).contains("maximum_level"))
	gear.steps[0].modifiers = [{"stat": "unknown", "op": "flat", "value": 1}]
	assert(str(Catalog.new([], {"fixture/gear.tres": gear}).errors()).contains("unknown"))


func _check_apply(fixture: Fixture, operation: StringName, id: String, index := 0) -> Dictionary:
	var participant: Participant = fixture.run.participants[index]
	var preview: Dictionary = fixture.run.loadouts.preview(participant.id, id)
	assert(preview.accepted)
	var before: Dictionary = participant.stats.snapshot()
	var command := Setup.request(fixture, operation, id, index)
	# Returned descriptions are detached; preview/read calls do not change sources/revisions.
	var detached: Dictionary = preview.duplicate(true)
	detached.after.modifiers.clear()
	assert(participant.stats.snapshot() == before)
	var result := fixture.context.submit(command)
	assert(result.accepted, str(result.code))
	assert(result.data == preview)
	var model: Dictionary = fixture.run.loadouts.snapshot(participant.id)
	assert(model.equipment[id].level == preview.to_level)
	assert(model.equipment[id].step == preview.after)
	assert(participant.stats.snapshot().values == preview.stats.after)
	for stat in preview.stats.deltas:
		assert(is_equal_approx(participant.stats.value(stat) - before.values[stat], preview.stats.deltas[stat]))
	return preview


func _rejected(fixture: Fixture, command: RefCounted, code: StringName) -> void:
	var before := fixture.context.read_model(&"legacy")
	var loadouts := fixture.context.read_model(&"loadouts")
	var events := fixture.events()
	var result := fixture.context.submit(command)
	assert(not result.accepted and result.code == code, str([result.code, code]))
	assert(before == fixture.context.read_model(&"legacy"))
	assert(loadouts == fixture.context.read_model(&"loadouts") and events == fixture.events())


func _independence(picks: Array) -> void:
	var fixture := Fixture.new(Setup.configuration(picks))
	var run := fixture.mount(root, true)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	var b_initial := b.snapshot()
	assert(a.loadout_snapshot().tracks.gear.used == 0 and b.loadout_snapshot().tracks.gear.used == 0)
	assert(a.loadout_snapshot().tracks.weapons.used == 1)
	assert(a.stats.snapshot().sources.is_empty()) # No empty stat handles for statless weapons.
	var exposed: Resource = a.weapon
	exposed.steps[0].weapon.damage = 999
	assert(a.weapon.damage == 30 and b.weapon.damage == 30)
	var replay := Setup.request(fixture, &"acquire", "gear.portable_wifi")
	_check_apply(fixture, &"acquire", "gear.portable_wifi")
	_rejected(fixture, replay, &"stale_loadout")
	_rejected(fixture, Setup.request(fixture, &"acquire", "gear.portable_wifi"), &"equipment_already_owned")
	var source_id: int = a.stats.snapshot().sources[0].id
	var instance: int = a.loadout_snapshot().equipment["gear.portable_wifi"].instance
	for level in [2, 3]:
		_check_apply(fixture, &"upgrade", "gear.portable_wifi")
		assert(a.loadout_snapshot().tracks.gear.used == 1)
		assert(a.loadout_snapshot().equipment["gear.portable_wifi"].instance == instance)
		assert(a.stats.snapshot().sources.size() == 1 and a.stats.snapshot().sources[0].id == source_id)
	_rejected(fixture, Setup.request(fixture, &"upgrade", "gear.portable_wifi"), &"maximum_level")
	assert(not run.loadouts.candidates(a.id).any(func(offer): return offer.id == "gear.portable_wifi"))
	assert(b.snapshot() == b_initial)
	_check_apply(fixture, &"acquire", "gear.portable_wifi", 1)
	assert(b.stats.value("reach") == 43 and a.stats.value("reach") == 63)
	var bad := Setup.request(fixture, &"upgrade", "weapon.naginata")
	bad = Fixture.Command.new(fixture.context.id, a.id, &"loadouts", &"upgrade", {"id": "weapon.naginata"})
	_rejected(fixture, bad, &"invalid_equipment_request")
	_rejected(fixture, Setup.request(fixture, &"upgrade", "gear.canned_coffee"), &"equipment_not_owned")
	_rejected(fixture, Setup.request(fixture, &"acquire", "gear.unknown"), &"ineligible_equipment")
	var stale := Setup.request(fixture, &"upgrade", "weapon.naginata")
	var capacity := a.stats.create_source("controlled changing capacity", {}, [{"stat":"weapon_slots", "op":"flat", "value":1}])
	_rejected(fixture, stale, &"stale_stats")
	capacity.remove()
	var forged: Dictionary = Setup.request(fixture, &"upgrade", "weapon.naginata").payload
	forged.instance = 900
	_rejected(fixture, fixture.command(&"loadouts", &"upgrade", forged), &"stale_equipment")
	for value in [-1, 1.5, "1", null]:
		var payload: Dictionary = Setup.request(fixture, &"upgrade", "weapon.naginata").payload
		payload.from_level = value
		_rejected(fixture, fixture.command(&"loadouts", &"upgrade", payload), &"stale_equipment" if value is int else &"invalid_equipment_request")
	var extra: Dictionary = Setup.request(fixture, &"upgrade", "weapon.naginata").payload
	extra.effect = {"damage": 10000}
	_rejected(fixture, fixture.command(&"loadouts", &"upgrade", extra), &"invalid_equipment_request")
	var wrong_run := Fixture.Command.new(fixture.context.id + 1, a.id, &"loadouts", &"upgrade", {})
	_rejected(fixture, wrong_run, &"wrong_run")
	var wrong_participant := Fixture.Command.new(fixture.context.id, Fixture.Context.Ids.ParticipantId.new(fixture.context.id, 9999), &"loadouts", &"upgrade", {})
	_rejected(fixture, wrong_participant, &"unknown_participant")
	var old_remove := Setup.request(fixture, &"remove", "gear.portable_wifi")
	assert(fixture.context.submit(old_remove).accepted)
	assert(a.stats.snapshot().sources.is_empty() and a.stats.value("reach") == 33)
	_check_apply(fixture, &"acquire", "gear.portable_wifi")
	assert(a.loadout_snapshot().equipment["gear.portable_wifi"].instance != instance)
	_rejected(fixture, old_remove, &"stale_loadout")
	# Detached read and authored step edits cannot mutate equipment, catalog or other participants.
	var model: Dictionary = run.loadouts.snapshot(a.id)
	model.equipment["gear.portable_wifi"].level = 999
	model.equipment["gear.portable_wifi"].step.modifiers[0].value = 999
	assert(run.loadouts.snapshot(a.id).equipment["gear.portable_wifi"].level == 1)
	assert(a.stats.value("reach") == 43 and b.stats.value("reach") == 43)
	await process_frame
	var owner: RefCounted = run.loadouts
	fixture.dispose()
	fixture.dispose()
	assert(a.stats.closed and a.stats.snapshot().is_empty() and owner.read_model().is_empty())


func _slots_and_pool() -> void:
	var nao: Resource = load("res://packs/rosters/idols/defenders/nao/defender.tres").duplicate(true)
	nao.id = "defender.slots_nao"
	nao.frames = {}
	nao.data.stats.weapon_slots = 1
	nao.data.stats.gear_slots = 1
	var rin: Resource = load("res://packs/rosters/idols/defenders/rin/defender.tres").duplicate(true)
	rin.id = "defender.slots_rin"
	rin.frames = {}
	rin.data.stats.weapon_slots = 2 # Controlled configured Defender bonus, not assigned shipped tuning.
	rin.data.stats.gear_slots = 2
	var blade: Resource = load("res://packs/weapons/japanese_weapons/naginata/weapon.tres").duplicate(true)
	blade.id = "weapon.unpicked_starter"
	blade.frames = {}
	rin.data.weapon = blade.id
	var associated: Resource = load("res://packs/gear/urban_japan/portable_wifi/gear.tres").duplicate(true)
	associated.id = "gear.unpicked_association"
	associated.data.associated_defender = rin.id
	var roster := preload("res://core/content_registry/definition.gd").new()
	roster.id = "roster.slots"
	roster.kind = "roster"
	roster.data = {"defenders": [nao.id, rin.id]}
	var sources := {"fixture/nao.tres": nao, "fixture/rin.tres": rin, "fixture/weapon.tres": blade,
		"fixture/gear.tres": associated, "fixture/roster.tres": roster}
	var solo := Fixture.new(Setup.configuration(["slots_nao"], sources))
	var run := solo.mount(root)
	var participant: Participant = run.participants[0]
	# Eligibility comes from the frozen full roster, including the unpicked Rin association.
	assert(run.loadouts.preview(participant.id, associated.id).accepted)
	assert(solo.configuration.eligible_content.weapons.has(blade.id))
	_rejected(solo, Setup.request(solo, &"acquire", blade.id), &"slots_full")
	_check_apply(solo, &"acquire", associated.id)
	_rejected(solo, Setup.request(solo, &"acquire", "gear.canned_coffee"), &"slots_full")
	_check_apply(solo, &"upgrade", "weapon.naginata")
	_check_apply(solo, &"upgrade", associated.id)
	var mixed := Fixture.new(Setup.configuration(["slots_nao", "slots_rin"], sources))
	mixed.mount(root)
	_check_apply(mixed, &"acquire", "weapon.naginata", 1)
	_check_apply(mixed, &"acquire", "gear.portable_wifi", 1)
	_check_apply(mixed, &"acquire", "gear.canned_coffee", 1)
	assert(mixed.run.participants[1].loadout_snapshot().tracks.weapons.used == 2)
	assert(mixed.run.participants[1].loadout_snapshot().tracks.gear.used == 2)
	# An effective temporary capacity is respected, then all items survive its expiry.
	StatusFixture.apply(run.statuses, participant.status_target, "controlled slots", [
		{"stat":"weapon_slots", "op":"flat", "value":1}, {"stat":"gear_slots", "op":"flat", "value":1}], 2)
	_check_apply(solo, &"acquire", blade.id)
	_check_apply(solo, &"acquire", "gear.canned_coffee")
	solo.step(2)
	assert(participant.loadout_snapshot().tracks.weapons.over_capacity == 1)
	assert(participant.loadout_snapshot().tracks.gear.over_capacity == 1)
	_rejected(solo, Setup.request(solo, &"acquire", "gear.portable_wifi"), &"slots_full")
	_check_apply(solo, &"upgrade", "gear.canned_coffee")
	assert(Setup.apply(solo, &"remove", blade.id).accepted)
	assert(Setup.apply(solo, &"remove", "gear.canned_coffee").accepted)
	assert(participant.loadout_snapshot().tracks.gear.over_capacity == 0)
	# Later installed content does not expand an already frozen run.
	assert(not solo.configuration.eligible_content.gear.has("gear.later"))
	assert(run.loadouts.preview(participant.id, "gear.later").code == "ineligible_equipment")
	solo.dispose()
	mixed.dispose()


func _frozen_pool() -> void:
	var pools: Dictionary = Setup.configuration().eligible_content
	pools.gear = []
	var fixture := Fixture.new(Setup.configuration(["nao"], {}, {"eligible_content": pools}))
	fixture.mount(root)
	_rejected(fixture, Setup.request(fixture, &"acquire", "gear.portable_wifi"), &"ineligible_equipment")
	_rejected(fixture, fixture.command(&"loadouts", &"roll_offer", {}), &"unsupported_operation")
	assert(fixture.run.loadouts.candidates(fixture.run.participants[0].id).all(func(offer): return offer.track == "weapons"))
	fixture.dispose()


func _authoring() -> void:
	var gear: Resource = load("res://packs/gear/urban_japan/portable_wifi/gear.tres").duplicate(true)
	gear.id = "gear.saved_fixture"
	gear.steps[1].modifiers[0].value = 27.0
	var weapon: Resource = load("res://packs/weapons/japanese_weapons/naginata/weapon.tres").duplicate(true)
	weapon.id = "weapon.saved_fixture"
	weapon.frames = {}
	weapon.steps[1].weapon.damage = 37
	weapon.steps[1].weapon.reach = 70.0
	var gear_path := "user://kb57-gear.tres"
	var weapon_path := "user://kb57-weapon.tres"
	assert(ResourceSaver.save(gear, gear_path) == OK and ResourceSaver.save(weapon, weapon_path) == OK)
	var saved_gear: Resource = ResourceLoader.load(gear_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var saved_weapon: Resource = ResourceLoader.load(weapon_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var config := Setup.configuration(["nao"], {gear_path: saved_gear, weapon_path: saved_weapon})
	var fixture := Fixture.new(config)
	var run := fixture.mount(root)
	var participant: Participant = run.participants[0]
	_check_apply(fixture, &"acquire", gear.id)
	var preview: Dictionary = run.loadouts.preview(participant.id, gear.id)
	assert(preview.stats.deltas.reach == 17 and preview.stats.after.reach == 60)
	saved_gear.steps[1].modifiers[0].value = 900.0
	_check_apply(fixture, &"upgrade", gear.id)
	assert(participant.stats.value("reach") == 60)
	_check_apply(fixture, &"acquire", weapon.id)
	var offer := _check_apply(fixture, &"upgrade", weapon.id)
	assert(offer.effects.any(func(effect): return effect.kind == "set_weapon_property" and effect.property == "damage" and effect.delta == 7))
	assert(participant.loadout_snapshot().equipment[weapon.id].step.weapon.damage == 37)
	assert(config.snapshot().resolved_content.records[weapon.id].data.steps[1].weapon.reach == 70)
	fixture.dispose()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gear_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(weapon_path))


func _consumers() -> void:
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root, true)
	var participant: Participant = run.participants[0]
	participant.actor.place(Vector2(200, 360))
	participant.actor.point_toward(Vector2.RIGHT)
	await physics_frame
	var old_range: float = participant.weapon.reach
	var base_interval: int = participant.weapon.interval
	for kind in ["xp", "bp"]:
		run.drops.tokens.append({"kind":kind, "amount":3, "point":participant.actor.position + Vector2(48, 0), "serial":-1})
	fixture.step()
	assert(run.drops.tokens.size() == 2)
	_check_apply(fixture, &"acquire", "gear.portable_wifi")
	fixture.step()
	assert(run.drops.tokens.size() == 2) # Level 1 Reach 43 cannot collect at 48.
	_check_apply(fixture, &"upgrade", "gear.portable_wifi")
	fixture.step()
	assert(run.drops.tokens.is_empty() and participant.xp == 3 and run.team.bp == 3)
	assert(participant.weapon.reach == old_range and participant.weapon.interval == base_interval)
	# Stat gear affects actual newly formed swings; an already scheduled deadline is preserved.
	var deadline: int = participant.swing_ready
	_check_apply(fixture, &"acquire", "gear.canned_coffee")
	assert(participant.swing_ready == deadline)
	_check_apply(fixture, &"upgrade", "gear.canned_coffee")
	_check_apply(fixture, &"upgrade", "gear.canned_coffee")
	fixture.step(115)
	var swings := fixture.events().filter(func(event): return event.kind == "weapon_swung" and event.tick >= deadline)
	assert(swings.size() >= 3)
	for index in range(1, swings.size()):
		assert(swings[index].tick - swings[index - 1].tick == 33) # ceil(42 / 1.3).
	assert(Setup.apply(fixture, &"remove", "gear.canned_coffee").accepted)
	assert(participant.stats.value("attack_speed") == 1)
	# Authored level 2 extends the real starter sweep to a previously missed enemy.
	var enemy: Dictionary = run.Content.default_enemy.duplicate(true)
	enemy.stats.max_hp = 200
	enemy.stats.move_speed = 0
	assert(fixture.actor_at(Vector2(265, 360), enemy).is_empty())
	await physics_frame
	var target: CharacterBody2D = run.runners[0]
	participant.swing_ready = run.ticks
	run._attacks()
	assert(target.hp == 200, "level 1 must miss target beyond 52 px")
	_check_apply(fixture, &"upgrade", "weapon.naginata")
	assert(participant.weapon.reach == 64 and participant.weapon.damage == 36)
	participant.swing_ready = run.ticks
	run._attacks()
	assert(target.hp == 157, "authored base 36 × Nao Power 1.2 must deal floor(43.2) HP")
	var next_deadline: int = participant.swing_ready
	_check_apply(fixture, &"upgrade", "weapon.naginata")
	assert(participant.swing_ready == next_deadline)
	participant.swing_ready = run.ticks
	run._attacks()
	assert(target.hp == 107 and participant.swing_ready == run.ticks + 36)
	assert(fixture.configuration.snapshot().resolved_content.records["weapon.naginata"].data.steps[1].weapon.damage == 36)
	await _capture(fixture)
	assert(Setup.apply(fixture, &"remove", "gear.portable_wifi").accepted)
	assert(participant.stats.value("reach") == 33 and participant.stats.snapshot().sources.is_empty())
	for kind in ["xp", "bp"]:
		run.drops.tokens.append({"kind":kind, "amount":3, "point":participant.actor.position + Vector2(48, 0), "serial":-1})
	run._resolve_rewards()
	assert(run.drops.tokens.size() == 2)
	# Explicit starter removal stops the legacy attack path; it never promotes another item.
	assert(Setup.apply(fixture, &"remove", "weapon.naginata").accepted)
	assert(participant.weapon == null)
	participant.swing_ready = run.ticks
	var event_count := fixture.events().size()
	run._attacks()
	assert(fixture.events().size() == event_count and target.hp == 107)
	fixture.dispose()


func _retention_and_restart() -> void:
	var charm: Resource = load("res://packs/gear/urban_japan/portable_wifi/gear.tres").duplicate(true)
	charm.id = "gear.controlled_luck"
	charm.maximum_level = 2
	charm.steps.assign([{"modifiers":[{"stat":"luck", "op":"flat", "value":30}]},
		{"modifiers":[{"stat":"luck", "op":"flat", "value":50}]}])
	var config := Setup.configuration(["nao", "rin"], {"fixture/charm.tres": charm})
	var first := Fixture.new(config)
	var second := Fixture.new(config)
	var run := first.mount(root, true)
	second.mount(root)
	assert(first.viewport.world_2d != second.viewport.world_2d)
	var a: Participant = run.participants[0]
	var b: Participant = run.participants[1]
	_check_apply(first, &"acquire", charm.id, 1)
	assert(run.remove_participant_actor(b.id))
	_check_apply(first, &"upgrade", charm.id, 1) # Connected nonphysical participant keeps progression.
	var temporary := StatusFixture.apply(run.statuses, b.status_target, "controlled Luck expiry", [
		{"stat":"luck", "op":"flat", "value":20}], 3)
	assert(run.remove_participant_actor(b.id, true))
	assert(b.loadout_snapshot().equipment[charm.id].level == 2)
	_rejected(first, Setup.request(first, &"remove", charm.id, 1), &"participant_frozen")
	_rejected(first, Setup.request(first, &"acquire", "gear.canned_coffee", 1), &"participant_frozen")
	assert(b.stats.snapshot().permanent_luck == 50 and b.stats.value("luck") == 70)
	run.set_participant_menu_open(a.id, true)
	first.step(3)
	assert(b.stats.value("luck") == 50 and not temporary.remove())
	assert(second.context.clock.tick == 0 and second.run.participants[1].stats.value("luck") == 0)
	assert(b.loadout_snapshot().tracks.gear.used == 1 and config.starting_lineup.size() == 2)
	var owner: RefCounted = run.loadouts
	first.dispose()
	first.dispose()
	assert(b.stats.closed and owner.read_model().is_empty())
	second.dispose()
	for attempt in 3:
		var fresh := Fixture.new(config)
		fresh.mount(root)
		assert(fresh.run.participants[1].loadout_snapshot().tracks.gear.used == 0)
		assert(fresh.run.participants[1].stats.value("luck") == 0)
		fresh.dispose()
	# Solo pause blocks admission and all phases, then resumes the same loadout.
	var solo := Fixture.new(Setup.configuration())
	solo.mount(root)
	var command := Setup.request(solo, &"acquire", "gear.portable_wifi")
	solo.run.set_menu_open(true)
	_rejected(solo, command, &"run_paused")
	solo.step(5)
	assert(solo.context.clock.tick == 0)
	solo.run.set_menu_open(false)
	assert(solo.context.submit(command).accepted)
	solo.dispose()


func _reentrancy() -> void:
	for operation in [&"acquire", &"upgrade", &"remove"]:
		var fixture := Fixture.new(Setup.configuration())
		var run := fixture.mount(root, true)
		var participant: Participant = run.participants[0]
		if operation != &"acquire":
			_check_apply(fixture, &"acquire", "gear.portable_wifi")
		var owner: RefCounted = run.loadouts
		var observed: Array = []
		participant.stats.changed.connect(func():
			observed.append(participant.loadout_snapshot().equipment.has("gear.portable_wifi"))
			fixture.context.shutdown()
			fixture.context.shutdown(), CONNECT_ONE_SHOT)
		var result := Setup.apply(fixture, operation, "gear.portable_wifi")
		assert(result.accepted and participant.stats.closed)
		assert(observed == [operation != &"remove"])
		assert(owner.read_model().is_empty() and participant.stats.changed.get_connections().is_empty())
		fixture.dispose()
	# Standalone owner shutdown during initial source publication must also release that source.
	var fixture := Fixture.new(Setup.configuration())
	var run := fixture.mount(root)
	var participant: Participant = run.participants[0]
	var owner: RefCounted = run.loadouts
	participant.stats.changed.connect(func(): owner.shutdown(), CONNECT_ONE_SHOT)
	assert(Setup.apply(fixture, &"acquire", "gear.portable_wifi").accepted)
	assert(participant.stats.snapshot().sources.is_empty())
	fixture.dispose()

	# Disconnect during publication retains the just-committed equipment on the same stat set.
	var retained := Fixture.new(Setup.configuration(["nao", "rin"]))
	retained.mount(root)
	var target: Participant = retained.run.participants[1]
	target.stats.changed.connect(func(): retained.run.remove_participant_actor(target.id, true), CONNECT_ONE_SHOT)
	assert(Setup.apply(retained, &"acquire", "gear.portable_wifi", 1).accepted)
	assert(not target.connected and target.actor == null and target.stats.value("reach") == 43)
	assert(target.loadout_snapshot().equipment["gear.portable_wifi"].level == 1)
	retained.dispose()


func _debug() -> void:
	var path := "res://debug/loadouts/scenario.gd"
	if not ResourceLoader.exists(path):
		return
	var mode: Script = load(path)
	var fixture := Fixture.new(mode.configuration())
	var run := fixture.mount(root, true, mode)
	var second: Dictionary = run.participants[1].loadout_snapshot()
	for cycle in 8:
		mode.perform(run)
		fixture.step()
		assert(run.participants[1].loadout_snapshot() == second)
	assert(run.participants[0].loadout_snapshot().tracks.gear.used == 0)
	assert(run.participants[0].weapon.damage == 42)
	fixture.dispose()


func _capture(fixture: Fixture) -> void:
	if DisplayServer.get_name() == "headless":
		return
	fixture.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	fixture.run._update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = fixture.viewport.get_texture().get_image()
	assert(not image.is_empty())
	var point: Vector2 = fixture.run.player.position
	var painted := 0
	for y in range(int(point.y - 24), int(point.y)):
		for x in range(int(point.x - 8), int(point.x + 8)):
			var color := image.get_pixel(x, y)
			if color.r > color.b * 1.5 and color.r > .3:
				painted += 1
	assert(painted > 15)
	var capture := OS.get_environment("KB_UI_CAPTURE_DIR")
	if not capture.is_empty():
		DirAccess.make_dir_recursive_absolute(capture)
		assert(image.save_png(capture.path_join("loadout-upgraded-starter.png")) == OK)
