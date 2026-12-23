extends RefCounted

signal changed

const MAX_EXACT_INTEGER := 9007199254740991.0

# Shared calculation rules only. Actors' starting values belong in their pack's stats record.
# Bounds apply after composition; whole-number stats floor, others round to six decimals.
const DEFINITIONS := {
	"max_hp": {"unit": "HP", "minimum": 1.0, "maximum": 1.0e9, "rounding": "floor"},
	"recovery": {"unit": "HP/s", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"armor": {"unit": "rating", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"resistance": {"unit": "rating", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"power": {"unit": "damage multiplier", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"mind": {"unit": "damage multiplier", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"attack_speed": {"unit": "cadence multiplier", "minimum": 0.01, "maximum": 60.0, "rounding": "six_decimals"},
	"move_speed": {"unit": "px/s", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"reach": {"unit": "px pickup radius", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"luck": {"unit": "rating", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"xp_gain": {"unit": "award multiplier", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"repair_effectiveness": {"unit": "HP/BP multiplier", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"building_strength": {"unit": "strength multiplier", "minimum": 0.0, "maximum": 1.0e6, "rounding": "six_decimals"},
	"weapon_slots": {"unit": "slots", "minimum": 1.0, "maximum": MAX_EXACT_INTEGER, "rounding": "floor"},
	"gear_slots": {"unit": "slots", "minimum": 1.0, "maximum": MAX_EXACT_INTEGER, "rounding": "floor"},
	"offer_count": {"unit": "choices", "minimum": 1.0, "maximum": MAX_EXACT_INTEGER, "rounding": "floor"},
	"starting_bp": {"unit": "BP at Start", "minimum": 0.0, "maximum": 1.0e9, "rounding": "floor"},
	"starting_lives": {"unit": "lives at Start", "minimum": 0.0, "maximum": 1.0e9, "rounding": "floor"},
}
const DEFENDER_STATS := [
	"max_hp", "recovery", "armor", "resistance", "power", "mind", "attack_speed",
	"move_speed", "reach", "luck", "xp_gain", "repair_effectiveness", "building_strength",
	"weapon_slots", "gear_slots", "offer_count", "starting_bp", "starting_lives",
]
const ENEMY_STATS := ["max_hp", "recovery", "move_speed", "attack_speed"]
const OPERATIONS := ["flat", "percent", "multiply"]
const FRACTIONAL_PRECISION := 0.000001
const MAX_MODIFIER_MAGNITUDE := 1.0e12
const MAX_PRODUCT := 1.0e300

class ModifierSource extends RefCounted:
	# A retained source must not keep its stat set alive.
	var _stat_set: WeakRef
	var _id: int
	var _owner: String
	var _temporary: bool
	var _solo_only: bool
	var _modifiers: Array = []

	func replace_modifiers(modifiers: Array) -> bool:
		var stats: RefCounted = _stat_set.get_ref()
		return stats._replace_source(self, modifiers) if stats else false

	func remove() -> bool:
		var stats: RefCounted = _stat_set.get_ref()
		return stats._remove_source(self) if stats else false

	func _snapshot(play_mode: String) -> Dictionary:
		return {"id": _id, "owner": _owner, "temporary": _temporary,
			"solo_only": _solo_only, "eligible": not _solo_only or play_mode == "solo",
			"modifiers": _modifiers.duplicate(true)}

var _base: Dictionary
var _sources: Dictionary[int, ModifierSource] = {}
var _next_source_id := 0
var _cache := {}
var _play_mode: String
var _closed := false
var closed: bool:
	get: return _closed
var _permanent_frozen := false
var permanent_frozen: bool:
	get: return _permanent_frozen
var _revision := 0


func _init(base: Dictionary, play_mode := "solo") -> void:
	assert(play_mode in ["solo", "multiplayer"])
	assert(base_errors(base).is_empty(), str(base_errors(base)))
	_base = base.duplicate(true)
	_play_mode = play_mode


static func stat_values_errors(values: Variant) -> PackedStringArray:
	var errors := PackedStringArray()
	if not values is Dictionary:
		return PackedStringArray(["expected a stat dictionary"])
	for stat in values:
		if not DEFINITIONS.has(stat):
			errors.append("unknown stat '%s'" % stat)
		elif not _is_number(values[stat]):
			errors.append("%s: expected a finite number" % stat)
	return errors


static func base_errors(base: Variant, required: Array = []) -> PackedStringArray:
	var errors := stat_values_errors(base)
	if not base is Dictionary:
		return errors
	if base.is_empty():
		errors.append("expected explicit starting stats")
	for stat in required:
		if not base.has(stat):
			errors.append("missing starting stat '%s'" % stat)
	for stat in base:
		if not DEFINITIONS.has(stat) or not _is_number(base[stat]):
			continue
		var definition: Dictionary = DEFINITIONS[stat]
		if base[stat] < definition.minimum or base[stat] > definition.maximum:
			errors.append("%s: starting value must be within [%s, %s]" % [stat, definition.minimum, definition.maximum])
		elif definition.rounding == "floor" and float(base[stat]) != floorf(base[stat]):
			errors.append("%s: starting value must be a whole number" % stat)
	return errors


static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func modifier_errors(modifiers: Array) -> PackedStringArray:
	var errors := PackedStringArray()
	for modifier in modifiers:
		if not modifier is Dictionary or modifier.size() != 3:
			errors.append("expected a modifier with stat, op and value")
			continue
		if not DEFINITIONS.has(modifier.get("stat")):
			errors.append("unknown modifier stat '%s'" % modifier.get("stat"))
		if modifier.get("op") not in OPERATIONS:
			errors.append("expected modifier operation flat, percent or multiply")
		if not _is_number(modifier.get("value")) or absf(float(modifier.value)) > MAX_MODIFIER_MAGNITUDE:
			errors.append("modifier value must be finite and within +/-10^12")
		elif modifier.get("op") == "multiply" and modifier.value < 0:
			errors.append("multipliers must be nonnegative")
	return errors


func create_source(owner: String, options: Dictionary = {}, initial_modifiers: Array = []) -> ModifierSource:
	if not modifier_errors(initial_modifiers).is_empty():
		return null
	for modifier in initial_modifiers:
		if not _base.has(modifier.stat):
			return null
	for key in options:
		if key not in ["temporary", "solo_only"] or not options[key] is bool:
			return null
	var temporary: bool = options.get("temporary", false)
	if _closed or owner.is_empty() or (_permanent_frozen and not temporary):
		return null
	for existing in _sources.values():
		if existing._owner == owner:
			return null
	_next_source_id += 1
	var source := ModifierSource.new()
	source._stat_set = weakref(self)
	source._id = _next_source_id
	source._modifiers = initial_modifiers.duplicate(true)
	source._owner = owner
	source._temporary = temporary
	source._solo_only = options.get("solo_only", false)
	_sources[source._id] = source
	_invalidate()
	return source


func _owns(source: ModifierSource) -> bool:
	return not _closed and source != null and _sources.get(source._id) == source


func _replace_source(source: ModifierSource, modifiers: Array) -> bool:
	if not _owns(source) or not modifier_errors(modifiers).is_empty():
		return false
	if _permanent_frozen and not source._temporary:
		return false
	for modifier in modifiers:
		if not _base.has(modifier.stat):
			return false # A modifier cannot invent a starting value for an unsupported stat.
	if source._modifiers != modifiers:
		source._modifiers = modifiers.duplicate(true)
		_invalidate()
	return true


func _remove_source(source: ModifierSource) -> bool:
	if not _owns(source) or (_permanent_frozen and not source._temporary):
		return false
	_sources.erase(source._id)
	_invalidate()
	return true


func freeze_permanent() -> void:
	_permanent_frozen = true


func _invalidate() -> void:
	_cache.clear()
	_revision += 1
	changed.emit()


func value(stat: String) -> float:
	assert(not _closed, "Cannot query a closed stat set")
	assert(_base.has(stat), "No starting value for stat '%s'" % stat)
	if _cache.is_empty():
		_calculate()
	return _cache.values[stat]


func preview_modifiers(source: ModifierSource, modifiers: Array) -> Dictionary:
	if _closed or (source != null and not _owns(source)) or not modifier_errors(modifiers).is_empty():
		return {}
	for modifier in modifiers:
		if not _base.has(modifier.stat):
			return {}
	var sources: Array[Dictionary] = []
	for existing in _sources.values():
		if existing != source:
			sources.append(existing._snapshot(_play_mode))
	var replacement: Dictionary = source._snapshot(_play_mode) if source else {"eligible": true, "temporary": false}
	replacement.modifiers = modifiers.duplicate(true)
	sources.append(replacement)
	var before: Dictionary = snapshot().values
	var after := {}
	var deltas := {}
	for stat in _base:
		after[stat] = _evaluate_stat(stat, sources).effective
		deltas[stat] = after[stat] - before[stat]
	return {"before": before, "after": after, "deltas": deltas}


func attack_interval_ticks(base_ticks: int) -> int:
	# Rate changes affect the next attack formed, preserving the existing deadline.
	return maxi(1, ceili(float(base_ticks) / value("attack_speed")))


func snapshot() -> Dictionary:
	if _closed:
		return {}
	if _cache.is_empty():
		_calculate()
	return _cache.duplicate(true)


func _calculate() -> void:
	var values := {}
	var breakdown := {}
	var sources: Array[Dictionary] = []
	for source in _sources.values():
		sources.append(source._snapshot(_play_mode))
	sources.sort_custom(func(a, b): return a.owner < b.owner)
	for stat in _base:
		breakdown[stat] = _evaluate_stat(stat, sources)
		values[stat] = breakdown[stat].effective
	_cache = {"revision": _revision, "values": values, "breakdown": breakdown, "sources": sources}
	if _base.has("luck"):
		_cache.permanent_luck = _evaluate_stat("luck", sources, true).effective


func _evaluate_stat(stat: String, sources: Array[Dictionary], permanent_only := false) -> Dictionary:
	var definition: Dictionary = DEFINITIONS[stat]
	var base := float(_base[stat])
	var stages := {"flat": [], "percent": [], "multiply": []}
	for source in sources:
		if source.eligible and (not permanent_only or not source.temporary):
			for modifier in source.modifiers:
				if modifier.stat == stat:
					stages[modifier.op].append(float(modifier.value))
	# Sorting within stages makes floating-point evaluation independent of acquisition order.
	for stage in stages.values():
		stage.sort()
	var flat := 0.0
	var percent := 0.0
	var product := 1.0
	for amount in stages.flat:
		flat += amount
	for amount in stages.percent:
		percent += amount
	for amount in stages.multiply:
		product = minf(product * amount, MAX_PRODUCT)
	var raw := (base + flat) * maxf(0.0, 1.0 + percent) * product
	var bounded := clampf(raw, definition.minimum, definition.maximum)
	var effective := floorf(bounded) if definition.rounding == "floor" else snappedf(bounded, FRACTIONAL_PRECISION)
	return {"base": base, "flat": flat, "percent": percent, "multiplier": product,
		"effective": effective, "minimum": definition.minimum, "maximum": definition.maximum,
		"unit": definition.unit}


func shutdown() -> void:
	_closed = true
	_sources.clear()
	_cache.clear()
	for connection in changed.get_connections():
		changed.disconnect(connection.callable)
