extends RefCounted

const DEAD_ZONE := 0.22

# Binding is adapter state, separate from participant identity and last active device.
var keyboard_mouse_enabled := true
var pad_enabled := true
var assigned_device := -1
var seat_number: int
var device := -1
var using_pad := false:
	set(value):
		if value != using_pad:
			repair_held = false
			upgrade_held = false
			if value:
				_keys.clear()
				_mouse = Vector2.INF
			else:
				_left = Vector2.ZERO
				_right = Vector2.ZERO
		using_pad = value
var disconnected := false
var repair_held := false
var upgrade_held := false
var aim := Vector2.RIGHT
var _keys := {}
var _left := Vector2.ZERO
var _right := Vector2.ZERO
var _mouse := Vector2.INF


func _init(slot: int) -> void:
	seat_number = slot


func clear_held() -> void:
	repair_held = false
	upgrade_held = false
	_keys.clear()
	_left = Vector2.ZERO
	_right = Vector2.ZERO
	_mouse = Vector2.INF


func disconnect_pad(id: int) -> void:
	if id == device:
		if using_pad:
			clear_held()
			using_pad = false
		device = -1
		disconnected = true


func owns_event(event: InputEvent) -> bool:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not pad_enabled or (assigned_device >= 0 and event.device != assigned_device):
			return false
		return device == -1 or device == event.device
	return keyboard_mouse_enabled and (event is InputEventKey or event is InputEventMouse)


func handle(event: InputEvent) -> void:
	if not owns_event(event):
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event is InputEventJoypadButton:
			if not event.pressed:
				if using_pad and event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
					repair_held = false
				if using_pad and event.button_index == JOY_BUTTON_LEFT_SHOULDER:
					upgrade_held = false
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
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			repair_held = true
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			upgrade_held = true
		disconnected = false
		_mouse = Vector2.INF
	elif keyboard_mouse_enabled and event is InputEventKey and not event.echo:
		if event.physical_keycode in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_E, KEY_F]:
			if event.pressed:
				using_pad = false
				disconnected = false
			if event.physical_keycode in [KEY_E, KEY_F]:
				if not using_pad:
					if event.physical_keycode == KEY_E:
						repair_held = event.pressed
					else:
						upgrade_held = event.pressed
			else:
				_keys[event.physical_keycode] = int(event.pressed)
	elif keyboard_mouse_enabled and event is InputEventMouseMotion and not event.relative.is_zero_approx():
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
