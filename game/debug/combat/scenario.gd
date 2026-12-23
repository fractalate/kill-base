extends RefCounted

# Controlled source/targets and samples; all arithmetic and HP writes are production.
const TITLE := "Combat / mixed damage and shared critical sample"
const ACTION := "Resolve mixed attack (alternate sample)"


static func configuration() -> RefCounted:
	return load("res://tests/support/combat_fixture.gd").configuration()


static func configure(run: Node) -> void:
	run.schedule.waves = run.Content.waves
	var probe := preload("res://debug/combat/probe.tscn").instantiate()
	run.add_child(probe)


static func available(run: Node) -> bool:
	return not run.defeated and run.participants[0].active and run.participants[1].active


static func perform(run: Node) -> void:
	var a: RefCounted = run.participants[0]
	var b: RefCounted = run.participants[1]
	run.combat.heal(a.entity_id, 1000)
	run.combat.heal(b.entity_id, 1000)
	var cycle: int = run.get_meta("combat_cycle", 0)
	var sample := .75 if cycle % 2 == 0 else .25
	var weapon: Resource = a.weapon
	var attack: RefCounted = run.combat.form_attack(a.entity_id, a.id, weapon.damage, weapon.critical_chance, a.stats.snapshot().values, sample)
	var ordinary: Dictionary = run.combat.hit(attack, a.entity_id)
	var marked: Dictionary = run.combat.hit(attack, b.entity_id, .5)
	assert(ordinary.accepted and marked.accepted)
	run.combat.retire_attack(attack)
	run.set_meta("combat_cycle", cycle + 1)
	run.get_node("CombatProbe/Panel/Content/Result").text = "One sample %.2f • physical 30 + fire 10\nP1: 150%% → tier %d → %d HP lost (%d / 1000 HP)\nP2: +50 points Marked → 200%% → tier %d → %d HP lost (%d / 1000 HP)" % [sample, ordinary.critical.tier, ordinary.applied, ordinary.hp, marked.critical.tier, marked.applied, marked.hp]
	run._update_hud()
