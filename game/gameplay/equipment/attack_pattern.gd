extends RefCounted

const Number := preload("res://gameplay/combat/damage_calculator.gd")


static func normalized(value: Dictionary) -> Dictionary:
	# Omitted pattern explicitly means the accepted single-tick full-sector sweep.
	var result := value.duplicate(true)
	if result.is_empty():
		result = {"kind": "sweep", "duration_ticks": 1}
	if not result.has("angles"):
		result.angles = [0.0]
	if result.kind == "area" and not result.has("telegraph"):
		result.telegraph = false
	return result


static func errors(value: Variant) -> PackedStringArray:
	if not value is Dictionary:
		return PackedStringArray(["pattern: expected explicit pattern record"])
	var kind: Variant = value.get("kind")
	var fields: Array
	match kind:
		"sweep": fields = ["kind", "duration_ticks", "angles"]
		"projectile": fields = ["kind", "speed", "lifetime_ticks", "pierce", "angles"]
		"area": fields = ["kind", "delay_ticks", "radius", "angles", "telegraph"]
		_: return PackedStringArray(["pattern.kind: expected sweep, projectile or area"])
	for field in value:
		if field not in fields:
			return PackedStringArray(["pattern: unsupported field " + str(field)])
	for field in fields:
		if field in ["kind", "angles", "telegraph"]:
			continue
		var number: Variant = value.get(field)
		if not Number.number(number) or number < (0 if field == "delay_ticks" else 1) or number > 1000000 or (field.ends_with("ticks") or field == "pierce") and not number is int:
			return PackedStringArray(["pattern." + field + ": expected supported finite value/ticks"])
	var angles: Variant = value.get("angles", [0.0])
	if value.has("telegraph") and not value.telegraph is bool:
		return PackedStringArray(["pattern.telegraph: expected boolean"])
	if not angles is Array or angles.is_empty() or angles.size() > 64 or angles.any(func(angle): return not Number.number(angle) or absf(angle) > 360):
		return PackedStringArray(["pattern.angles: expected 1..64 finite degree offsets in [-360,360]"])
	return PackedStringArray()
