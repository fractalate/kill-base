extends RefCounted

const VERSION := 2
# JSON numbers must round-trip exactly through its double precision parser.
const MAX_INTEGER := 9007199254740991
const MAX_BYTES := 16 * 1024 * 1024
const FIELDS := ["schema_version", "profile_id", "revision", "next_run_sequence",
	"gems", "purchase_history", "generation", "preferences", "last_endpoint", "receipts"]


static func fresh() -> Dictionary:
	return {"schema_version": VERSION, "profile_id": Crypto.new().generate_random_bytes(16).hex_encode(),
		"revision": 0, "next_run_sequence": 1, "gems": 0, "purchase_history": [], "generation": 0,
		"preferences": {"display_name": "", "fullscreen": false}, "last_endpoint": {}, "receipts": {}}


static func integer(value: Variant, minimum := 0) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= minimum \
		and value <= MAX_INTEGER and floor(float(value)) == float(value)


static func text(value: Variant, limit := 128, allow_empty := false) -> bool:
	if not value is String or value.length() > limit or (not allow_empty and value.is_empty()):
		return false
	for index in value.length():
		if value.unicode_at(index) < 32 or value.unicode_at(index) == 127:
			return false
	return true


static func keys(value: Variant, required: Array) -> bool:
	if not value is Dictionary or value.size() != required.size():
		return false
	return required.all(func(key): return value.has(key))


static func receipt_key(receipt: Dictionary) -> String:
	# Encoding a tuple avoids delimiter collisions and never uses a display name.
	return JSON.stringify([receipt.run_id, receipt.participant_id, int(receipt.award_sequence)])


static func valid_receipt(value: Variant) -> bool:
	return keys(value, ["run_id", "participant_id", "award_sequence", "gems"]) \
		and text(value.run_id) and text(value.participant_id) \
		and integer(value.award_sequence, 1) and integer(value.gems)


static func decode(raw: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return {"ok": false, "code": "malformed_json"}
	if not parser.data is Dictionary:
		return {"ok": false, "code": "invalid_schema"}
	var data: Dictionary = parser.data
	if not integer(data.get("schema_version"), 1):
		return {"ok": false, "code": "invalid_version"}
	if data.schema_version > VERSION:
		return {"ok": false, "code": "unsupported_version"}
	var migrated: bool = data.schema_version == 1
	if migrated:
		# Version 1 is an explicit pre-receipt format, not a shipped legacy save.
		var old_fields := FIELDS.duplicate()
		old_fields.erase("receipts")
		old_fields.erase("next_run_sequence")
		if not keys(data, old_fields):
			return {"ok": false, "code": "invalid_schema"}
		data.schema_version = VERSION
		data.receipts = {}
		data.next_run_sequence = 1
	var problem := validate(data)
	if not problem.is_empty():
		return {"ok": false, "code": problem}
	return {"ok": true, "code": "migrated" if migrated else "loaded", "profile": normalized(data)}


static func normalized(source: Dictionary) -> Dictionary:
	var data := source.duplicate(true)
	# Normalize numeric JSON fields once; consumers see integers, not floats.
	for key in ["schema_version", "revision", "next_run_sequence", "gems", "generation"]:
		data[key] = int(data[key])
	for purchase in data.purchase_history:
		for key in ["level", "cost", "generation"]:
			purchase[key] = int(purchase[key])
	for receipt in data.receipts.values():
		receipt.award_sequence = int(receipt.award_sequence)
		receipt.gems = int(receipt.gems)
	if not data.last_endpoint.is_empty():
		data.last_endpoint.port = int(data.last_endpoint.port)
	return data


static func validate(data: Dictionary) -> String:
	if not keys(data, FIELDS) or data.schema_version != VERSION:
		return "invalid_schema"
	if not data.profile_id is String or data.profile_id.length() != 32 or not data.profile_id.is_valid_hex_number(false):
		return "invalid_profile_id"
	for character in data.profile_id.to_lower():
		if not character in "0123456789abcdef":
			return "invalid_profile_id"
	for key in ["revision", "gems", "generation"]:
		if not integer(data[key]):
			return "invalid_" + key
	if not integer(data.next_run_sequence, 1):
		return "invalid_run_sequence"
	if not keys(data.preferences, ["display_name", "fullscreen"]) \
		or not text(data.preferences.display_name, 64, true) or not data.preferences.fullscreen is bool:
		return "invalid_preferences"
	if not data.last_endpoint is Dictionary:
		return "invalid_endpoint"
	if not data.last_endpoint.is_empty():
		if not keys(data.last_endpoint, ["address", "port"]) or not text(data.last_endpoint.address, 253) \
			or data.last_endpoint.address.strip_edges() != data.last_endpoint.address \
			or not integer(data.last_endpoint.port, 1) or data.last_endpoint.port > 65535:
			return "invalid_endpoint"
	if not data.purchase_history is Array:
		return "invalid_purchase_history"
	var purchase_ids := {}
	for purchase in data.purchase_history:
		if not keys(purchase, ["id", "category", "level", "cost", "generation", "refunded"]) \
			or not text(purchase.id) or not text(purchase.category) or not integer(purchase.level, 1) \
			or not integer(purchase.cost) or not integer(purchase.generation) \
			or purchase.generation > data.generation or not purchase.refunded is bool:
			return "invalid_purchase_history"
		if purchase_ids.has(purchase.id):
			return "duplicate_purchase_id"
		purchase_ids[purchase.id] = true
	if not data.receipts is Dictionary:
		return "invalid_receipts"
	for key in data.receipts:
		var receipt: Variant = data.receipts[key]
		if not valid_receipt(receipt) or key != receipt_key(receipt):
			return "invalid_receipts"
	return ""
