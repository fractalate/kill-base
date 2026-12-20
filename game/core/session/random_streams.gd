extends RefCounted

const NAMES := ["combat", "drops", "offers", "waves", "cosmetic"]
var _streams := {}
var _owner_run := 0


func _init(seed_value: int) -> void:
	# Fixed named salts; requesting another stream never consumes a gameplay draw.
	var salts := {"combat": 104729, "drops": 130363, "offers": 155921, "waves": 180503, "cosmetic": 205019}
	for name in NAMES:
		var generator := RandomNumberGenerator.new()
		generator.seed = seed_value ^ salts[name]
		_streams[name] = generator


func stream(name: String) -> RandomNumberGenerator:
	assert(_streams.has(name), "Unknown run RNG stream: " + name)
	return _streams[name]


func claim(run_id: int) -> bool:
	if _owner_run != 0:
		return false
	_owner_run = run_id
	return true
