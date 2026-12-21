extends SceneTree

const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()
var run: Node


func _initialize() -> void:
	create_timer(10.0).timeout.connect(func(): quit(1))
	_test.call_deferred()


func _key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)


func _stick(axis: JoyAxis, value: float, device := 3) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	root.push_input(event, true)


func _mouse(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = Vector2.ONE
	root.push_input(event, true)


func _walk(start: Vector2, key: Key, steps: int) -> void:
	run.player.position = start
	_key(key)
	for i in steps:
		await physics_frame
	_key(key, false)


func _test() -> void:
	run = preload("res://core/session/run.tscn").instantiate()
	root.add_child(run)
	run.start(false)
	run.set_menu_open(false)
	await physics_frame
	var controls = run.controls
	var nao = run.player
	# Cross the vertical aim line by a single pixel on either side.
	for side in [-1, 0, 1]:
		_mouse(nao.position + Vector2(side, -200))
		await physics_frame
		assert(nao.facing == (-1 if side <= 0 else 1))
	_key(KEY_W)
	_key(KEY_D)
	assert(is_equal_approx(controls.movement().length(), 1.0))
	_mouse(Vector2(100, 408))
	await physics_frame
	assert(nao.position.x > 576 and nao.position.y < 408)
	assert(nao.aim.x < -0.99 and nao.facing == -1)
	_key(KEY_W, false)
	_key(KEY_D, false)
	var last: Vector2 = nao.aim
	_mouse(nao.position)
	await physics_frame
	assert(nao.aim == last)
	_stick(JOY_AXIS_LEFT_X, 0.1)
	assert(not controls.using_pad)
	_stick(JOY_AXIS_LEFT_X, -1)
	_stick(JOY_AXIS_RIGHT_Y, 1)
	await physics_frame
	assert(nao.velocity.x < 0 and nao.aim == Vector2.DOWN)
	assert(nao.facing == -1)
	for side in [1, -1, 0]:
		_stick(JOY_AXIS_RIGHT_X, side)
		await physics_frame
		assert(nao.facing == (1 if side > 0 else -1))
	_stick(JOY_AXIS_RIGHT_Y, 0.05)
	_stick(JOY_AXIS_LEFT_X, 0)
	await physics_frame
	assert(nao.velocity == Vector2.ZERO and nao.aim == Vector2.DOWN)
	_stick(JOY_AXIS_LEFT_Y, 1)
	Input.joy_connection_changed.emit(3, false)
	await physics_frame
	assert(controls.disconnected and nao.velocity == Vector2.ZERO)
	_stick(JOY_AXIS_LEFT_Y, -1, 5)
	await physics_frame
	assert(run.player == nao and nao.velocity.y < 0 and controls.device == 5)
	run.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	run.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await physics_frame
	assert(nao.velocity == Vector2.ZERO)
	# Approach each barricade, then cross the adjacent gap.
	await _walk(Vector2(640, 310), KEY_W, 16)
	assert(absf(nao.position.y - 282) < 1)
	await _walk(Vector2(640, 410), KEY_S, 16)
	assert(absf(nao.position.y - 438) < 1)
	await _walk(Vector2(550, 360), KEY_A, 16)
	assert(absf(nao.position.x - 514) < 1)
	await _walk(Vector2(730, 360), KEY_D, 16)
	assert(absf(nao.position.x - 766) < 1)
	await _walk(Vector2(640, 310), KEY_S, 16)
	assert(absf(nao.position.y - 328) < 1)
	await _walk(Vector2(600, 290), KEY_W, 20)
	assert(nao.position.y < 246)
	await _walk(Vector2(544, 330), KEY_W, 16)
	assert(absf(nao.position.y - 320) < 1)
	assert(Content.grid == Vector2i(80, 45) and Content.tile == 16)
	assert(root.content_scale_size == Content.bounds.size)
	var roofs := Content.roof_positions()
	assert(roofs.size() == 8)
	for roof: Vector2 in roofs:
		var north := roof.y < Content.bounds.get_center().y
		var edge: float = roof.y + Content.foundation_size.y if north else roof.y
		var side := 1 if north else -1
		await _walk(Vector2(roof.x + 84, edge + 32 * side), KEY_W if north else KEY_S, 10)
		assert(absf(nao.position.y - (edge + 12 * side)) < 1)
	await _walk(Vector2(288, 240), KEY_W, 16)
	assert(nao.position.y >= 219)
	await _walk(Vector2(480, 240), KEY_W, 16)
	assert(nao.position.y < 208)
	await _walk(Vector2(40, 360), KEY_A, 16)
	assert(absf(nao.position.x - 12) < 1)
	print("Defender movement, aim, input recovery and collisions passed")
	quit()
