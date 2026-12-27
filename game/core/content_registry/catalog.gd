extends RefCounted

const Definition := preload("res://core/content_registry/definition.gd")
const Routes := preload("res://gameplay/navigation/street_routes.gd")
const EntryGeometry := preload("res://gameplay/navigation/entry_geometry.gd")
const FrameGeometry := preload("res://core/content_registry/frame_geometry.gd")
const Encounters := preload("res://gameplay/maps/encounters.gd")
const Encounter := preload("res://gameplay/maps/encounter.gd")
const Difficulty := preload("res://gameplay/maps/encounter_difficulty.gd")
const EntryProgram := preload("res://gameplay/spawning/entry_program.gd")
const MapDefinition := preload("res://gameplay/maps/map_definition.gd")
const Equipment := preload("res://gameplay/equipment/definition.gd")
const MeleeWeapon := preload("res://gameplay/equipment/melee_weapon.gd")
const Config := preload("res://core/session/run_config.gd")
const Values := preload("res://core/session/values.gd")
const Stats := preload("res://gameplay/stats/stat_set.gd")
const Damage := preload("res://gameplay/combat/damage_calculator.gd")
const TargetQuery := preload("res://gameplay/enemies/target_query.gd")
const StatusApplication := preload("res://gameplay/status/application_rule.gd")
const KINDS := ["setting", "map", "roster", "defender", "weapon", "gear", "enemy_pack", "enemy", "building", "art", "rewards"]
var _records := {}
var _frames := {}
var _errors := PackedStringArray()


func _init(folders: Array = ["res://packs", "res://gameplay/pickups"], authored: Dictionary = {}) -> void:
	for folder in folders:
		_collect(folder)
	for path in authored:
		_add(authored[path], path)
	_validate()


func errors() -> PackedStringArray:
	return _errors.duplicate()


func record(id: String) -> Dictionary:
	return _records.get(id, {}).duplicate(true)


func setting_choices() -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var ids := _records.keys()
	ids.sort()
	for id in ids:
		var item: Dictionary = _records[id]
		if item.kind == "setting":
			choices.append({"id": id, "name": item.data.get("name", id)})
	return choices


func defender_choices(setting_id: String) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var pools: Dictionary = record(setting_id).get("data", {}).get("scenario", {})
	for id in pools.get("defenders", []):
		var item := record(id)
		if item.get("kind") == "defender":
			choices.append({"id": id, "name": item.data.name})
	return choices


func map_choices(setting_id: String) -> Array[Dictionary]:
	# Ordered setting membership is shared by solo and lobby selection consumers.
	# Return detached values, never authoring Resources or a process-global pick.
	var choices: Array[Dictionary] = []
	var setting := record(setting_id)
	for id in setting.get("data", {}).get("maps", []):
		var map := record(id)
		if map.get("kind") == "map":
			choices.append({"id": id, "name": map.data.name})
	return choices


func frames() -> Dictionary:
	return _frames.duplicate(true)


func _error(path: String, field: String, message: String) -> void:
	_errors.append("%s: %s: %s" % [path, field, message])


func _collect(folder: String) -> void:
	var files := ResourceLoader.list_directory(folder)
	files.sort()
	for file in files:
		var path: String = folder.path_join(file)
		if file.ends_with("/"):
			_collect(path)
		elif file.ends_with(".tres"):
			var resource := load(path)
			# Map-local resources are compiled through their owning MapDefinition.
			if resource is Encounters or resource is Encounter or resource is Difficulty:
				continue
			var item := resource as Definition
			if item == null:
				_error(path, "resource", "expected a supported Definition")
				continue
			_add(item, path)


# Also accepts in-memory authored fixtures; the same validator serves both.
func _add(item: Definition, path: String) -> void:
	if item.id.is_empty() or _records.has(item.id):
		_error(path, "id", "empty or duplicate ID '%s' (first: %s)" % [item.id, _records.get(item.id, {}).get("source", "")])
		return
	var data := item.data.duplicate(true)
	if item.kind == "map":
		if not item is MapDefinition:
			_error(path, "script", "expected MapDefinition with an authored scene")
		else:
			if data.has("waves"):
				_error(path, "data.waves", "move authored schedules to MapDefinition.encounters")
			data.encounters = item.encounters.capture() if item.encounters else {}
			data.layout = item.capture_layout()
			data.tile = data.layout.get("tile", 16)
			for problem in data.layout.get("errors", []):
				_error(path, "scene", problem)
			data.layout.erase("errors")
	if item.kind in ["weapon", "gear"]:
		if not item is Equipment:
			_error(path, "script", "expected Equipment definition with fixed steps")
		else:
			for field in ["maximum_level", "steps"]:
				if data.has(field):
					_error(path, "data." + field, "use the exported equipment field; duplicate data is unsupported")
			data.maximum_level = item.maximum_level
			data.steps = item.steps.duplicate(true)
	if item.kind == "weapon":
		if not item is MeleeWeapon:
			_error(path, "script", "unsupported weapon implementation; expected MeleeWeapon")
		else:
			for field in ["sprite", "reach", "arc", "damage", "interval", "critical_chance"]:
				if data.has(field):
					_error(path, "data." + field, "weapon values belong in the exported sprite/steps fields")
				data[field] = item.get(field)
	data = _capture_applications(data)
	_records[item.id] = {"id": item.id, "kind": item.kind, "data": data, "source": path,
		"script": item.get_script().resource_path}
	for key in item.frames:
		var frame: Variant = item.frames[key]
		if not key is String or _frames.has(key):
			_error(path, "frames", "duplicate or invalid sprite key '%s'" % key)
			continue
		if not frame is Array or frame.size() < 2 or frame.size() > 3 or not frame[0] is String or frame[0].is_empty() or not frame[1] is Vector2i or frame[1].x <= 0 or frame[1].y <= 0 or (frame.size() == 3 and (not frame[2] is Vector2 or not frame[2].is_finite())):
			_error(path, "frames." + str(key), "expected [relative PNG path, positive Vector2i size, optional Vector2 offset]")
			continue
		_frames[key] = [path.get_base_dir().path_join(frame[0]), frame[1], frame[2] if frame.size() == 3 else Vector2.ZERO]


func _ref(source: String, field: String, id: Variant, kind: String) -> bool:
	if not id is String or not _records.has(id) or _records[id].kind != kind:
		_error(source, field, "expected %s ID, got '%s'" % [kind, id])
		return false
	return true


func _list(source: String, field: String, ids: Variant, kind: String) -> void:
	if not ids is Array:
		_error(source, field, "expected explicit ID array")
		return
	var seen := {}
	for id in ids:
		_ref(source, field, id, kind)
		if seen.has(id):
			_error(source, field, "duplicate ID '%s'" % id)
		seen[id] = true


func _positive(source: String, data: Dictionary, fields: Array) -> void:
	for field in fields:
		var value: Variant = data.get(field)
		if (not value is int and not value is float) or not is_finite(float(value)) or value <= 0:
			_error(source, "data." + field, "expected positive finite number")


func _integers(source: String, data: Dictionary, fields: Array) -> void:
	for field in fields:
		if not data.get(field) is int or data[field] <= 0:
			_error(source, "data." + field, "expected positive integer")


func _size(source: String, field: String, size: Variant) -> bool:
	if (not size is Vector2 and not size is Vector2i) or size.x <= 0 or size.y <= 0:
		_error(source, field, "expected positive Vector2 footprint")
		return false
	return true


func _validate() -> void:
	for item in _records.values():
		var d: Dictionary = item.data
		var p: String = item.source
		if item.kind not in KINDS:
			_error(p, "kind", "unsupported definition kind '%s'" % item.kind)
			continue
		if item.kind in ["weapon", "gear"]:
			for problem in Equipment.errors(item.kind, d):
				_error(p, "data." + problem, "invalid equipment definition")
		if not Values.valid(d):
			if item.kind == "map":
				_validate_map(item)
			_error(p, "data", "expected finite authored values only")
			continue
		match item.kind:
			"setting":
				if not d.get("settlement") is Dictionary or d.settlement.size() != 1 or not d.settlement.get("effects_per_tick") is int or d.settlement.effects_per_tick < 1 or d.settlement.effects_per_tick > 10000:
					_error(p, "data.settlement", "expected explicit effects_per_tick integer 1..10000")
				if not d.get("combat") is Dictionary:
					_error(p, "data.combat", "expected explicit versioned combat tuning")
				else:
					for problem in Damage.tuning_errors(d.combat):
						_error(p, "data.combat", problem)
				_list(p, "data.maps", d.get("maps"), "map")
				if d.get("maps") is Array and d.maps.is_empty():
					_error(p, "data.maps", "expected at least one map")
				_ref(p, "data.preferred_roster", d.get("preferred_roster"), "roster")
				_list(p, "data.enemy_packs", d.get("enemy_packs"), "enemy_pack")
				if not d.get("buildings") is Dictionary:
					_error(p, "data.buildings", "expected named building roles")
				else:
					for role in ["core", "wall", "turret", "foundation"]:
						_ref(p, "data.buildings." + role, d.buildings.get(role), "building")
					for role in d.buildings:
						_ref(p, "data.buildings." + role, d.buildings[role], "building")
				if not d.get("scenario") is Dictionary:
					_error(p, "data.scenario", "expected explicit curated pools")
				else:
					for pool in Config.POOLS:
						_list(p, "data.scenario." + pool, d.scenario.get(pool), _pool_kind(pool))
					for pool in ["rosters", "defenders"]:
						if d.scenario.get(pool) is Array and d.scenario[pool].is_empty():
							_error(p, "data.scenario." + pool, "expected at least one eligible ID")
				var aliases := {}
				var families: Array = d.enemy_packs if d.get("enemy_packs") is Array else []
				for family in families:
					var members: Variant = _records.get(family, {}).get("data", {}).get("enemies", [])
					if not members is Array:
						continue
					for enemy in members:
						var alias: Variant = _records.get(enemy, {}).get("data", {}).get("id")
						if aliases.has(alias):
							_error(p, "data.enemy_packs", "duplicate enemy alias '%s'" % alias)
						aliases[alias] = true
				if not aliases.has(d.get("default_enemy")):
					_error(p, "data.default_enemy", "missing enemy alias")
			"roster":
				_list(p, "data.defenders", d.get("defenders"), "defender")
			"defender":
				_validate_stats(p, d, Stats.DEFENDER_STATS)
				for error in Stats.stat_values_errors(d.get("growth", {})):
					_error(p, "data.growth", error)
				_ref(p, "data.weapon", d.get("weapon"), "weapon")
				_size(p, "data.size", d.get("size"))
				if not d.get("name") is String or d.name.is_empty():
					_error(p, "data.name", "expected Defender display name")
			"weapon":
				_positive(p, d, ["reach", "arc", "interval"])
				if (d.get("arc") is int or d.get("arc") is float) and d.arc > 360:
					_error(p, "data.arc", "must be at most 360 degrees")
			"gear":
				if d.has("associated_defender"):
					_ref(p, "data.associated_defender", d.associated_defender, "defender")
			"enemy_pack":
				_list(p, "data.enemies", d.get("enemies"), "enemy")
				_list(p, "data.art_only", d.get("art_only", []), "art")
			"enemy":
				var supported := ["id", "sprite", "size", "hitbox", "priorities", "after_core", "stats", "notice", "xp", "bp", "contact", "contact_interval", "contact_critical_chance", "melee", "melee_interval", "melee_critical_chance", "death_effect", "assignment_policy", "rank", "contact_effects", "melee_effects"]
				for field in d:
					if field not in supported:
						_error(p, "data." + field, "unsupported enemy field/behavior; capabilities and phases remain KB-61/62")
				if d.get("rank", "regular") not in ["regular", "ordinary", "elite", "boss"]:
					_error(p, "data.rank", "expected ordinary/regular, elite or boss metadata")
				if d.has("death_effect"):
					_validate_death_effect(p, d.death_effect)
				_validate_stats(p, d, Stats.ENEMY_STATS + Damage.STATS)
				for attack in ["contact", "melee"]:
					for problem in StatusApplication.list_errors(d.get(attack + "_effects", [])):
						_error(p, "data." + attack + "_effects", problem)
					_validate_damage(p, attack, d.get(attack), d.get(attack + "_critical_chance"))
				_positive(p, d, ["contact_interval", "melee_interval"])
				_integers(p, d, ["contact_interval", "melee_interval"])
				_size(p, "data.size", d.get("size"))
				if not d.get("id") is String or d.id.is_empty():
					_error(p, "data.id", "expected enemy alias")
				for field in ["notice", "xp", "bp"]:
					var v: Variant = d.get(field)
					if (not v is int and not v is float) or float(v) < 0:
						_error(p, "data." + field, "expected nonnegative number")
					elif field in ["xp", "bp"] and v > Damage.MAX_EXACT_INTEGER:
						_error(p, "data." + field, "reward exceeds supported numeric storage")
				for field in ["priorities", "after_core"]:
					if not d.get(field) is Array or d[field].is_empty():
						_error(p, "data." + field, "expected nonempty target rules")
					else:
						for target in d[field]:
							if not TargetQuery.valid_rule(target):
								_error(p, "data." + field, "unsupported target '%s'" % target)
							elif target is Dictionary and target.kind == "building_type":
								_ref(p, "data." + field, target.id, "building")
				if d.get("assignment_policy", "none") not in ["none", "random_building", "random_defender"]:
					_error(p, "data.assignment_policy", "expected none, random_building or random_defender")
			"building":
				if d.has("contact_attack"):
					if not d.has("hp"):
						_error(p, "data.contact_attack", "contact attacks require a destructible building with combat stats")
					var contact: Variant = d.contact_attack
					if not contact is Dictionary or contact.size() != 5 or not contact.get("interval_ticks") is int or contact.interval_ticks <= 0 or contact.interval_ticks > 2147483647 or not contact.get("target_kinds") is Array or contact.target_kinds.is_empty() or contact.target_kinds.any(func(kind): return kind not in ["defender", "enemy"]):
						_error(p, "data.contact_attack", "expected damage, critical_chance, positive interval_ticks, target_kinds and effects")
					else:
						_validate_damage(p, "contact_attack.damage", contact.get("damage"), contact.get("critical_chance"))
						for problem in StatusApplication.list_errors(contact.get("effects")):
							_error(p, "data.contact_attack.effects", problem)
				for problem in preload("res://gameplay/buildings/upgrade_definition.gd").errors(d.get("upgrades", [])):
					_error(p, "data.upgrades", problem)
				_size(p, "data.size", d.get("size"))
				if d.has("hp"):
					_integers(p, d, ["hp"])
					if not d.get("functions") is Array or d.functions.any(func(tag): return not tag is String or tag.is_empty() or d.functions.count(tag) > 1):
						_error(p, "data.functions", "expected explicit unique nonempty function tags")
					for problem in Stats.base_errors(d.get("stats"), Damage.STATS):
						_error(p, "data.stats", problem)
				if d.has("gun"):
					if not d.gun is Dictionary:
						_error(p, "data.gun", "expected gun definition")
					else:
						_positive(p + ": data.gun", d.gun, ["reach", "interval"])
						_integers(p + ": data.gun", d.gun, ["interval"])
						_validate_damage(p, "gun.damage", d.gun.get("damage"), d.gun.get("critical_chance"))
						for problem in StatusApplication.list_errors(d.gun.get("effects", [])):
							_error(p, "data.gun.effects", problem)
			"map":
				_validate_map(item)
		if item.kind in ["defender", "enemy", "weapon", "building"]:
			for field in ["sprite", "vertical", "rubble", "destroyed"]:
				if field == "sprite" or d.has(field):
					if not _frames.has(d.get(field)):
						_error(p, "data." + field, "unknown sprite key '%s'" % d.get(field))


func _validate_death_effect(path: String, effect: Variant) -> void:
	if not effect is Dictionary or effect.size() != 6 or not effect.get("delay_ticks") is int or effect.delay_ticks < 0 or effect.delay_ticks > 1000000000 or not Damage.number(effect.get("radius")) or effect.radius <= 0 or effect.radius > 1000000 or not effect.get("affects_enemies") is bool or not effect.get("telegraph") is bool:
		_error(path, "data.death_effect", "expected bounded delay_ticks, radius > 0, damage, critical_chance, affects_enemies and telegraph only")
		return
	_validate_damage(path, "death_effect.damage", effect.get("damage"), effect.get("critical_chance"))


func _validate_damage(path: String, field: String, damage: Variant, chance: Variant) -> void:
	for problem in Damage.component_errors(damage):
		_error(path, "data." + field, problem)
	if not Damage.number(chance) or chance < 0 or chance > Damage.MAX_EXACT_INTEGER:
		_error(path, "data." + field + ".critical_chance", "expected explicit nonnegative representable chance ratio")


func _validate_stats(path: String, data: Dictionary, required: Array) -> void:
	for legacy in ["hp", "speed"]:
		if data.has(legacy):
			_error(path, "data." + legacy, "use data.stats.max_hp/move_speed; legacy stat fields are unsupported")
	for error in Stats.base_errors(data.get("stats"), required):
		_error(path, "data.stats", error)


func _validate_map(item: Dictionary) -> void:
	var d: Dictionary = item.data
	var p: String = item.source
	if not d.get("layout") is Dictionary:
		_error(p, "scene", "missing compiled map layout")
		return
	var layout: Dictionary = d.layout
	for field in ["bounds", "placements", "foundations", "entry", "spawn"]:
		if not layout.has(field):
			_error(p, "scene." + field, "missing authored ground data")
			return
	for placement in layout.placements + layout.foundations:
		var field: String = "scene.%s.building" % placement.source
		if not _ref(p, field, placement.building_id, "building"):
			continue
		var building: Dictionary = _records[placement.building_id].data
		if placement in layout.placements:
			if not building.get("hp") is int or building.hp <= 0:
				_error(p, field + ".hp", "initial building requires positive HP")
			if placement.role == "wall" and (not building.has("vertical") or not building.has("rubble")):
				_error(p, field, "wall requires vertical and rubble sprites")
			if placement.role == "turret" and not building.has("gun"):
				_error(p, field + ".gun", "turret requires gun definition")
			if placement.role not in ["core", "wall", "turret"]:
				_error(p, field, "unsupported initial building role")
	for lane in layout.entry:
		var entry: Dictionary = layout.entry[lane]
		if not entry.start.is_finite():
			_error(p, "scene.entry." + lane, "expected finite start")
	_validate_encounters(item)


# Sole authored wave validator. Schedule consumes already validated frozen values.
func _validate_encounters(item: Dictionary) -> void:
	var d: Dictionary = item.data
	var p: String = "%s [%s]" % [item.source, item.id]
	var authored: Dictionary = d.get("encounters", {})
	d.waves = []
	if authored.is_empty():
		_error(p, "encounters", "missing MapEncounters resource")
		return
	var origin: String = authored.source
	if not origin.is_empty():
		p += " / " + origin
	for sequence in ["stage", "continuation"]:
		var previous := 0
		for i in authored[sequence].size():
			var wave: Dictionary = authored[sequence][i]
			var field := "encounters.%s[%d]" % [sequence, i]
			wave.property = field
			if not wave.has("tick"):
				_error(p, field, "missing MapEncounter resource")
				continue
			var source: String = p + (" / " + wave.source if not wave.source.is_empty() else "")
			if wave.tick < previous:
				_error(source, field + ".tick", "expected sorted nonnegative arrival tick")
			previous = maxi(previous, wave.tick)
			if wave.count <= 0:
				_error(source, field + ".count", "expected positive integer")
			if wave.one_per_participant and wave.count != 1:
				_error(source, field + ".count", "one_per_participant requires base count 1; actual lineup owns hunter count")
			if wave.spacing < 0:
				_error(source, field + ".spacing", "expected nonnegative ticks; zero dispatches a simultaneous burst")
			if not wave.entry_program.is_empty():
				var script := load(wave.entry_program) as Script
				var parent := script.get_base_script() if script else null
				while parent != null and parent != EntryProgram:
					parent = parent.get_base_script()
				if parent == null or not script.can_instantiate():
					_error(source, field + ".entry_program", "expected concrete EntryProgram subclass")
				else:
					var program: EntryProgram = script.new()
					var problem := program.configuration_error(wave.duplicate(true))
					program.shutdown()
					if not problem.is_empty():
						_error(source, field + ".entry_program", problem)
			elif not d.layout.entry.has(wave.approach):
				_error(source, field + ".approach", "unknown scene EntryPoint '%s'" % wave.approach)
			if _ref(source, field + ".enemy_id", wave.enemy_id, "enemy"):
				wave.enemy = _records[wave.enemy_id].data.get("id", "")
			var profile: Dictionary = wave.difficulty
			if not profile.is_empty():
				var profile_source: String = source + (" / " + profile.source if not profile.source.is_empty() else "")
				var lengths := []
				for key in ["count_multipliers", "hp_multipliers", "xp_multipliers", "bp_multipliers"]:
					if not profile[key].is_empty():
						lengths.append(profile[key].size())
					for j in profile[key].size():
						if not is_finite(float(profile[key][j])) or profile[key][j] <= 0:
							_error(profile_source, field + ".difficulty.%s[%d]" % [key, j], "expected positive finite value")
				if not lengths.is_empty() and lengths.any(func(length): return length != lengths[0]):
					_error(profile_source, field + ".difficulty", "nonempty difficulty arrays must cover the same player counts")
				if _records.has(wave.enemy_id):
					var enemy: Dictionary = _records[wave.enemy_id].data
					var bases := {"count_multipliers": wave.count, "xp_multipliers": enemy.get("xp"), "bp_multipliers": enemy.get("bp")}
					if enemy.get("stats") is Dictionary:
						bases.hp_multipliers = enemy.stats.get("max_hp")
					for key in bases:
						if not Damage.number(bases[key]):
							continue
						for multiplier in profile[key]:
							var total: float = bases[key] * multiplier
							if not is_finite(total) or total > (1000000000.0 if key == "hp_multipliers" else Damage.MAX_EXACT_INTEGER):
								_error(profile_source, field + ".difficulty." + key, "scaled value exceeds supported numeric storage")
	if authored.stage_enabled:
		if authored.stage.is_empty():
			_error(p, "encounters.stage", "Stage requires scheduled encounters")
		if authored.final_wave_tick < 0 or authored.stage.is_empty() or authored.stage.back().get("tick", -1) != authored.final_wave_tick:
			_error(p, "encounters.final_wave_tick", "must name the latest Stage arrival; time alone never awards victory")
		if authored.continuation.is_empty():
			_error(p, "encounters.continuation", "Stage requires a Keep Fighting sequence")
	elif not authored.stage.is_empty() or authored.final_wave_tick != -1:
		_error(p, "encounters.stage_enabled", "disabled Stage must have no stage entries or final-wave marker")
	if not authored.continuation.is_empty():
		if authored.continuation.all(func(wave): return wave.get("one_per_participant", false)):
			_error(p, "encounters.continuation", "count growth needs at least one ordinary group; one-per-participant groups keep their lineup count")
		if authored.continuation_repeat_ticks <= 0 or authored.continuation_repeat_ticks <= authored.continuation.back().get("tick", 0):
			_error(p, "encounters.continuation_repeat_ticks", "expected positive period beyond the last continuation arrival")
		if not is_finite(authored.continuation_count_growth) or authored.continuation_count_growth <= 1.0:
			_error(p, "encounters.continuation_count_growth", "expected finite growth above 1 for escalating continuation")
	d.waves = authored.stage


func _map_waves(map: Dictionary) -> Array:
	return map.data.encounters.stage + map.data.encounters.continuation


func _wave_origin(map: Dictionary, wave: Dictionary) -> String:
	var path: String = map.source + " [" + map.id + "]"
	for source in [map.data.encounters.source, wave.source]:
		if not source.is_empty():
			path += " / " + source
	return path + ": " + wave.property


func _pool_kind(pool: String) -> String:
	return {"rosters": "roster", "defenders": "defender", "weapons": "weapon", "gear": "gear", "enemies": "enemy", "buildings": "building"}[pool]


func configuration_errors(config: Config) -> PackedStringArray:
	var problems := errors()
	problems.append_array(config.errors())
	if not problems.is_empty():
		return problems
	var c := config.snapshot()
	if not _records.has("rewards") or _records.rewards.kind != "rewards":
		problems.append("RunConfig: missing supported rewards definition 'rewards'")
	var required := {"setting_id": "setting", "map_id": "map"}
	for field in required:
		if not _records.has(c[field]) or _records[c[field]].kind != required[field]:
			problems.append("RunConfig.%s: unknown %s '%s'" % [field, required[field], c[field]])
	if not problems.is_empty():
		return problems
	var setting: Dictionary = _records[c.setting_id].data
	if c.map_id not in setting.maps:
		problems.append("RunConfig.map_id: map does not belong to setting")
	var pools: Dictionary = c.eligible_content
	for pool in Config.POOLS:
		for id in pools[pool]:
			if not _records.has(id) or _records[id].kind != _pool_kind(pool):
				problems.append("RunConfig.eligible_content.%s: unknown or unsupported ID '%s'" % [pool, id])
	if not problems.is_empty():
		return problems
	var roster_members := []
	for roster in pools.rosters:
		roster_members.append_array(_records[roster].data.defenders)
	for member in roster_members:
		if member not in pools.defenders:
			problems.append("RunConfig.eligible_content.defenders: missing unselected roster member '%s'" % member)
	for defender_id in pools.defenders:
		if defender_id not in roster_members:
			problems.append("RunConfig.eligible_content.defenders: '%s' has no eligible roster" % defender_id)
		var starter: String = _records[defender_id].data.weapon
		if starter not in pools.weapons:
			problems.append("RunConfig.eligible_content.weapons: missing starter '%s' for '%s'" % [starter, defender_id])
	for role in setting.buildings:
		var building_id: String = setting.buildings[role]
		if building_id not in pools.buildings:
			problems.append("RunConfig.eligible_content.buildings: missing %s '%s'" % [role, building_id])
		var building: Dictionary = _records[building_id].data
		if role != "foundation" and not building.has("hp"):
			problems.append("%s: data.hp: required for role %s" % [_records[building_id].source, role])
		if role == "wall" and (not building.has("vertical") or not building.has("rubble")):
			problems.append("%s: data: wall requires vertical and rubble sprites" % _records[building_id].source)
		if role == "turret" and not building.has("gun"):
			problems.append("%s: data.gun: required for turret" % _records[building_id].source)
	var map: Dictionary = _records[c.map_id]
	var layout: Dictionary = map.data.layout
	if c.run_type == "stage" and not map.data.encounters.stage_enabled:
		problems.append("%s [%s]: encounters.stage_enabled: Stage requires finale and continuation data" % [map.source, map.id])
	for placement in layout.placements + layout.foundations:
		if placement.building_id not in pools.buildings:
			problems.append("%s: scene.%s.building: '%s' outside eligible_content.buildings" % [map.source, placement.source, placement.building_id])
	var spawn: Rect2 = Rect2(layout.spawn, _records[c.starting_lineup[0].defender_id].data.size)
	if not Rect2(layout.bounds).encloses(spawn):
		problems.append("%s: scene.DefenderSpawn.position: footprint outside bounds" % map.source)
	for placement in layout.placements + layout.foundations:
		if spawn.intersects(placement.rect):
			problems.append("%s: scene.DefenderSpawn.position: blocked by %s" % [map.source, placement.source])
	var aliases := []
	for enemy_id in pools.enemies:
		var alias: String = _records[enemy_id].data.id
		if alias in aliases:
			problems.append("RunConfig.eligible_content.enemies: duplicate alias '%s'" % alias)
		aliases.append(alias)
	for wave in _map_waves(map):
		if wave.enemy_id not in pools.enemies:
			problems.append("%s.enemy_id: '%s' outside eligible_content.enemies" % [_wave_origin(map, wave), wave.enemy_id])
	if problems.is_empty():
		var foundations: Array[Rect2] = []
		var structures: Array[Rect2] = []
		for placement in layout.foundations:
			foundations.append(placement.rect)
		for placement in layout.placements:
			structures.append(placement.rect)
		var geometry := FrameGeometry.new(_frames)
		for wave in _map_waves(map):
			# Arbitrary program outputs are validated at each runtime attempt, not predicted.
			if not wave.entry_program.is_empty():
				continue
			var enemy: Dictionary = _records[wave.enemy_id].data
			var error := EntryGeometry.entry_error(wave.approach, enemy, layout.entry[wave.approach].start,
				[enemy.sprite], layout.bounds, layout.entry, geometry, foundations, structures,
				Routes.new(enemy.size, foundations, layout.bounds))
			if not error.is_empty():
				problems.append("%s.approach / scene.entry.%s: %s" % [_wave_origin(map, wave), wave.approach, error])
	if setting.default_enemy not in aliases:
		problems.append("RunConfig.eligible_content.enemies: missing default enemy '%s'" % setting.default_enemy)
	return problems


func resolve(config: Config) -> Config:
	if not configuration_errors(config).is_empty():
		return null
	var c := config.snapshot()
	var ids := [c.setting_id, c.map_id, "rewards"]
	for pool in Config.POOLS:
		ids.append_array(c.eligible_content[pool])
	var records := {}
	for id in ids:
		if _records.has(id):
			records[id] = record(id)
	c.resolved_content = {"records": records, "frames": frames()}
	return Config.new(c)


func startup_errors() -> PackedStringArray:
	var draft := default_request()
	if draft:
		return configuration_errors(draft)
	var problems := errors()
	if problems.is_empty():
		problems.append("project.godot: content/setting: unknown setting '%s'" % ProjectSettings.get_setting("content/setting"))
	return problems


func default_configuration(multiplayer_run := false, seed_value := 1) -> Config:
	var draft := default_request(multiplayer_run, seed_value)
	return resolve(draft) if draft else null


func default_request(multiplayer_run := false, seed_value := 1) -> Config:
	var setting_id: String = ProjectSettings.get_setting("content/setting")
	var setting: Dictionary = _records.get(setting_id, {}).get("data", {})
	if setting.is_empty() or not errors().is_empty():
		return null
	var pools: Dictionary = setting.scenario.duplicate(true)
	return Config.new({
		"game_version": ProjectSettings.get_setting("application/config/version"),
		"setting_id": setting_id, "map_id": ProjectSettings.get_setting("content/map", setting.maps.front()),
		"play_mode": "multiplayer" if multiplayer_run else "solo", "run_type": "stage",
		"difficulty_count": 1, "seed": seed_value,
		"starting_lineup": [{"slot": "prototype.1", "defender_id": pools.defenders.front()}],
		"modifiers": {"allow_duplicate_defenders": false, "enemy_fire_spread_to_defenders": false},
		"eligible_content": pools,
	})


func _capture_applications(value: Variant) -> Variant:
	if value is StatusApplication:
		return value.snapshot()
	if value is Dictionary:
		var result := {}
		for field in value:
			result[field] = _capture_applications(value[field])
		return result
	if value is Array:
		var result: Array = []
		for item in value:
			result.append(_capture_applications(item))
		return result
	return value
