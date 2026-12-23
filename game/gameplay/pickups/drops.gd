extends RefCounted

const ContentSource := preload("res://core/content_registry/content.gd")
const Values := preload("res://core/session/values.gd")
const OPTIONAL_KINDS := ["healing", "temporary", "freeze", "annihilation", "time_dilation", "magnet", "treasure", "artifact"]
var Content: ContentSource = ContentSource.prototype()

var tokens: Array[Dictionary] = []
var diagnostics: Array = []
var _rewarded := {}
var _handlers := {}
var _next_token := 0
var _closed := false


func register_kind(kind: String, handler: Callable, personal := false) -> bool:
	if _closed or kind not in OPTIONAL_KINDS or _handlers.has(kind) or not handler.is_valid() or personal != (kind == "artifact"):
		return false
	_handlers[kind] = {"handler": handler, "personal": personal}
	return true


func spawn_token(values: Dictionary) -> bool:
	if _closed or not Values.valid(values) or values.get("kind") not in ["xp", "bp"] + OPTIONAL_KINDS or not values.get("point") is Vector2 or not values.get("serial") is int or not (values.get("amount") is int or values.get("amount") is float) or values.amount < 0:
		return false
	if values.kind in OPTIONAL_KINDS and not _handlers.has(values.kind):
		return false
	if values.kind == "artifact" and (not values.get("owner_participant_id") is int or values.owner_participant_id <= 0):
		return false
	_next_token += 1
	var token := values.duplicate(true)
	token.pickup_id = _next_token
	tokens.append(token)
	return true


func record_death(record: Dictionary) -> void:
	var key := "%d:%d" % [record.run_id, record.entity_id]
	if _rewarded.has(key):
		return
	_rewarded[key] = true
	var margin := Vector2(6, 14)
	var center: Vector2 = record.position.clamp(margin, Vector2(Content.bounds.end) - margin)
	for kind in ["xp", "bp"]:
		var point := center + Vector2(0, -8 if kind == "xp" else 8)
		tokens.append({"kind": kind, "point": point, "amount": record.rewards[kind], "serial": record.serial,
			"casualty_id": record.entity_id, "luck": record.luck, "luck_basis": record.luck_basis})
		diagnostics.append([record.tick, "drop", record.serial, kind, point])


func collect(position: Vector2, reach: float, participant_id := 0) -> Array[Dictionary]:
	var collected: Array[Dictionary] = []
	var loose: Array[Dictionary] = []
	for token in tokens:
		var supported: bool = token.kind in ["xp", "bp"] or (_handlers.has(token.kind) and _handlers[token.kind].handler.is_valid())
		var owner_id: int = token.get("owner_participant_id", 0)
		var eligible := supported and (owner_id == 0 or owner_id == participant_id)
		if token.kind == "artifact" and owner_id == 0:
			eligible = false
		if eligible and position.distance_squared_to(token.point) <= reach * reach:
			collected.append(token)
		else:
			loose.append(token)
	tokens = loose
	return collected


func apply_registered(token: Dictionary, participant: RefCounted) -> void:
	if not _closed and _handlers.has(token.kind):
		_handlers[token.kind].handler.call(token.duplicate(true), participant)


func shutdown() -> void:
	_closed = true
	tokens.clear()
	_handlers.clear()
	_rewarded.clear()
	diagnostics = []
