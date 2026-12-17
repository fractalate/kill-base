extends RefCounted

const DEAD_ZONE := 0.22

var player_id: int
var device := -1
var using_pad := false
var disconnected := false
var aim := Vector2.RIGHT
var _keys := {}
var _left := Vector2.ZERO
var _right := Vector2.ZERO
var _mouse := Vector2.INF


func _init(slot: int) -> void:
	player_id = slot


func clear_held() -> void:
	_keys.clear()
	_left = Vector2.ZERO
	_right = Vector2.ZERO
	_mouse = Vector2.INF


func disconnect_pad(id: int) -> void:
	if id == device:
		clear_held()
		device = -1
		disconnected = true
		using_pad = false


func handle(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if device != -1 and device != event.device:
			return
		if event is InputEventJoypadButton:
			if not event.pressed:
				return
		else:
			match event.axis:
				JOY_AXIS_LEFT_X: _left.x = event.axis_value
				JOY_AXIS_LEFT_Y: _left.y = event.axis_value
				JOY_AXIS_RIGHT_X: _right.x = event.axis_value
				JOY_AXIS_RIGHT_Y: _right.y = event.axis_value
				_: return
			var stick := _left if event.axis <= JOY_AXIS_LEFT_Y else _right
			if stick.length() <= DEAD_ZONE:
				return
		device = event.device
		using_pad = true
		disconnected = false
		_mouse = Vector2.INF
	elif event is InputEventKey and not event.echo:
		if event.physical_keycode in [KEY_A, KEY_D, KEY_W, KEY_S]:
			_keys[event.physical_keycode] = int(event.pressed)
			if event.pressed:
				using_pad = false
				disconnected = false
	elif event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_mouse = event.position
		using_pad = false
		disconnected = false


func movement() -> Vector2:
	if using_pad:
		var strength := clampf(inverse_lerp(DEAD_ZONE, 1.0, _left.length()), 0.0, 1.0)
		return _left.normalized() * strength
	return Vector2(
		_keys.get(KEY_D, 0) - _keys.get(KEY_A, 0),
		_keys.get(KEY_S, 0) - _keys.get(KEY_W, 0)
	).limit_length()


func update_aim(origin: Vector2) -> void:
	if using_pad:
		if _right.length() > DEAD_ZONE:
			aim = _right.normalized()
	elif _mouse.is_finite() and _mouse.distance_squared_to(origin) > 1.0:
		aim = origin.direction_to(_mouse)
