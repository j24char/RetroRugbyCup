class_name LiveInputSource
extends InputSource

var _previous_gamepad_buttons: Dictionary = {}

func command_for_tick(tick: int) -> Dictionary:
	if not Input.get_connected_joypads().is_empty():
		_poll_gamepad_button("pass", JOY_BUTTON_A, tick)
		_poll_gamepad_button("kick", JOY_BUTTON_B, tick)
		# INP-04 on a gamepad: X stands in for a screen tap (ruck / scrum push).
		_poll_gamepad_button("tap", JOY_BUTTON_X, tick)
	return super.command_for_tick(tick)

func movement_for_tick() -> Dictionary:
	if joystick_magnitude > 0.0:
		return super.movement_for_tick()
	var keyboard: Vector2 = Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
			- float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
			- float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	)
	if not keyboard.is_zero_approx():
		return {"direction": keyboard.normalized(), "magnitude": 1.0}
	if Input.get_connected_joypads().is_empty():
		return {"direction": Vector2.ZERO, "magnitude": 0.0}
	var gamepad: Vector2 = Vector2(
		Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	)
	var processed: Dictionary = JoystickModel.process_offset(gamepad, 1.0)
	return processed

func _poll_gamepad_button(button_name: String, button_index: JoyButton, tick: int) -> void:
	var pressed: bool = Input.is_joy_button_pressed(0, button_index)
	var was_pressed: bool = bool(_previous_gamepad_buttons.get(button_name, false))
	if pressed != was_pressed:
		emit_button(button_name, pressed, tick)
		_previous_gamepad_buttons[button_name] = pressed
