extends RefCounted

# Pure value calculation. Chances are ratios: 1.5 means 150%.
const KINDS := ["physical", "magical", "fire", "ice", "electric"]
const STATS := ["power", "mind", "luck", "armor", "resistance"]
const MAX_EXACT_INTEGER := 9007199254740991.0


static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func tuning_errors(tuning: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if tuning.size() != 6 or tuning.get("version") != "damage.v1" or tuning.get("scaling") != "power_mind_multiplier" or tuning.get("defense") != "hyperbolic" or tuning.get("rounding") != "floor_total":
		errors.append("expected explicit supported damage.v1 scaling/defense/rounding policy")
	if not number(tuning.get("defense_scale")) or tuning.defense_scale <= 0:
		errors.append("defense_scale: expected positive finite number")
	if not number(tuning.get("luck_factor")) or tuning.luck_factor < 0:
		errors.append("luck_factor: expected nonnegative finite number")
	return errors


static func component_errors(damage: Variant) -> PackedStringArray:
	if number(damage):
		return PackedStringArray() if damage >= 0 and damage <= 1000000 else PackedStringArray(["damage: expected 0..1000000"])
	if not damage is Array or damage.is_empty():
		return PackedStringArray(["damage: expected physical scalar or nonempty component array"])
	for component in damage:
		if not component is Dictionary or component.size() != 2 or component.get("kind") not in KINDS or not number(component.get("amount")) or component.amount < 0 or component.amount > 1000000:
			return PackedStringArray(["damage: expected supported kind and finite amount 0..1000000 only"])
	return PackedStringArray()


static func stats_errors(stats: Dictionary, fields: Array) -> PackedStringArray:
	var errors := PackedStringArray()
	for field in fields:
		if not number(stats.get(field)) or stats[field] < 0 or stats[field] > 1000000:
			errors.append(field + ": expected explicit finite effective stat 0..1000000")
	return errors


static func critical(chance: float, sample: float) -> Dictionary:
	# The representability limit is numeric storage, not a gameplay crit-tier cap.
	if not is_finite(chance) or chance < 0 or chance > MAX_EXACT_INTEGER or not is_finite(sample) or sample < 0 or sample >= 1:
		return {"accepted": false, "code": "invalid_critical"}
	var guaranteed := floori(chance)
	var tier := guaranteed + (1 if sample < chance - guaranteed else 0)
	return {"accepted": true, "code": "accepted", "chance": chance, "sample": sample,
		"tier": tier, "multiplier": tier + 1}


static func resolve(attack: Dictionary, defenses: Dictionary, marked_bonus: float, tuning: Dictionary) -> Dictionary:
	if not tuning_errors(tuning).is_empty() or not component_errors(attack.get("damage")).is_empty() or not attack.get("stats") is Dictionary or not stats_errors(attack.stats, ["power", "mind", "luck"]).is_empty() or not stats_errors(defenses, ["armor", "resistance"]).is_empty():
		return {"accepted": false, "code": "invalid_damage_input"}
	if not number(attack.get("critical_chance")) or attack.critical_chance < 0 or not number(attack.get("critical_sample")) or not is_finite(marked_bonus) or marked_bonus < 0:
		return {"accepted": false, "code": "invalid_critical"}
	var chance: float = attack.critical_chance * (1.0 + tuning.luck_factor * attack.stats.luck) + marked_bonus
	var crit := critical(chance, attack.critical_sample)
	if not crit.accepted:
		return crit
	var components: Array = attack.damage if attack.damage is Array else [{"kind": "physical", "amount": attack.damage}]
	var results: Array[Dictionary] = []
	var total := 0.0
	var rounded := 0
	for component in components:
		var physical: bool = component.kind == "physical"
		var scaled: float = component.amount * attack.stats["power" if physical else "mind"]
		var mitigation: float = tuning.defense_scale / (tuning.defense_scale + defenses["armor" if physical else "resistance"])
		var mitigated := scaled * mitigation
		var resolved: float = mitigated * crit.multiplier
		total += resolved
		if not is_finite(total) or total > MAX_EXACT_INTEGER:
			return {"accepted": false, "code": "damage_overflow"}
		# Prefix accounting assigns whole HP without rounding each component separately.
		var next_rounded := floori(total)
		results.append({"kind": component.kind, "raw": component.amount, "scaled": scaled,
			"mitigated": mitigated, "resolved": resolved, "applied": next_rounded - rounded})
		rounded = next_rounded
	return {"accepted": true, "code": "accepted", "policy_version": tuning.version,
		"critical": crit, "components": results, "precise_total": total, "damage": rounded}
