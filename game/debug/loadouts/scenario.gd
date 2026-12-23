extends RefCounted

# Optional controlled commands; numeric equipment steps live with the owning packs.
const TITLE := "Loadouts / acquire, upgrade and remove"
const ACTION := "Cycle equipment (Wi-Fi, coffee, naginata)"


static func configuration() -> RefCounted:
	return load("res://tests/support/loadout_fixture.gd").configuration(["nao", "rin"])


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves


static func available(run: Node) -> bool:
	return not run.defeated


static func perform(run: Node) -> void:
	var cycle: int = run.get_meta("loadout_cycle", 0)
	var operations := [
		[["acquire", "gear.portable_wifi"], ["acquire", "gear.canned_coffee"]],
		[["upgrade", "gear.portable_wifi"], ["upgrade", "gear.canned_coffee"]],
		[["upgrade", "gear.portable_wifi"], ["upgrade", "gear.canned_coffee"]],
		[["remove", "gear.portable_wifi"], ["remove", "gear.canned_coffee"]],
	]
	var participant: RefCounted = run.participants[0]
	var requests: Array = operations[cycle].duplicate(true)
	if cycle in [1, 2] and run.loadouts.preview(participant.id, "weapon.naginata").accepted:
		requests.append(["upgrade", "weapon.naginata"])
	for operation in requests:
		var model: Dictionary = run.loadouts.snapshot(participant.id)
		var item: Dictionary = model.equipment.get(operation[1], {})
		print("Equipment preview: ", run.loadouts.preview(participant.id, operation[1]))
		var command := preload("res://core/session/command.gd").new(run.context.id, participant.id,
			&"loadouts", StringName(operation[0]), {"id": operation[1], "revision": model.revision, "stat_revision": model.stat_revision,
			"from_level": item.get("level", 0), "instance": item.get("instance", 0)})
		var result: RefCounted = run.context.submit(command)
		assert(result.accepted)
	if cycle < 3:
		for kind in ["xp", "bp"]:
			run.drops.tokens.append({"kind": kind, "amount": 3, "serial": -1,
				"point": participant.actor.position + Vector2(40, -4 if kind == "xp" else 4)})
	run.set_meta("loadout_cycle", (cycle + 1) % 4)
	print("P1 loadout: ", run.loadouts.snapshot(participant.id))
	print("P2 unchanged: ", run.loadouts.snapshot(run.participants[1].id))
