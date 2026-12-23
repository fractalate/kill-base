extends RefCounted

const RULES := ["nearby_defender", "defender", "assigned_defender", "assigned_building", "core", "building", "wall", "turret", "attacking_building", "nearby_rebuild", "rebuild", "destination"]


static func valid_rule(rule: Variant) -> bool:
	if rule is String:
		return rule in RULES
	return rule is Dictionary and rule.size() == 2 and ((rule.get("kind") == "function" and rule.get("tag") is String and not rule.tag.is_empty()) or (rule.get("kind") == "building_type" and rule.get("id") is String and not rule.id.is_empty()))


static func select(origin: Vector2, priorities: Array, notice: float, assignment: Dictionary, defenders: Array, buildings: Array, destination: Vector2) -> Dictionary:
	for rule in priorities:
		if rule is String and rule == "destination":
			if destination.is_finite():
				return {"kind": "destination", "position": destination}
			continue
		var candidates: Array = defenders if rule is String and rule in ["defender", "nearby_defender", "assigned_defender"] else buildings
		var best := {}
		var distance := INF
		for candidate: Dictionary in candidates:
			if not candidate.eligible or not _matches(rule, candidate, assignment):
				continue
			var gap := origin.distance_squared_to(candidate.position)
			if rule is String and rule in ["nearby_defender", "nearby_rebuild"] and gap > notice * notice:
				continue
			if gap < distance or (gap == distance and (best.is_empty() or candidate.id < best.id)):
				best = candidate
				distance = gap
		if not best.is_empty():
			return best.duplicate(true)
	# Even a specialist keeps hunting when its authored categories are exhausted.
	if not defenders.is_empty() and priorities != ["defender"]:
		return select(origin, ["defender"], notice, assignment, defenders, [], Vector2.INF)
	return {"kind": "none", "position": origin}


static func _matches(rule: Variant, target: Dictionary, assignment: Dictionary) -> bool:
	if rule is Dictionary:
		if rule.kind == "function":
			return target.kind == "building" and target.operational and rule.tag in target.functions
		return target.kind == "building" and target.type_id == rule.id
	match rule:
		"defender", "nearby_defender": return target.kind == "defender"
		"assigned_defender": return target.kind == "defender" and target.participant_id == assignment.get("participant_id", -1)
		"assigned_building": return target.kind == "building" and target.id == assignment.get("building_id", "")
		"core": return target.role == "core"
		"building": return target.kind == "building"
		"wall", "turret": return target.role == rule
		"attacking_building": return target.operational and "attack" in target.functions
		"rebuild", "nearby_rebuild": return not target.operational
	return false
