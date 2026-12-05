class_name TouchJoystickControl
extends Control

var input_source: InputSource
var radius: float = MatchConstants.JOY_RADIUS_PX
var knob_offset: Vector2 = Vector2.ZERO
var _touch_id: int = -1
var _mouse_active: bool = false

func configure(source: InputSource, center: Vector2, scale: float) -> void:
	input_source = source
	radius = MatchConstants.JOY_RADIUS_PX * scale
	size = Vector2.ONE * radius * 2.0
	position = center - size / 2.0
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_id < 0 and not _mouse_active:
			_touch_id = event.index
			_update_touch(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch_id:
			_touch_id = -1
			_reset_joystick()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_id:
		_update_touch(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _mouse_active and _touch_id < 0:
			_mouse_active = true
			_update_touch(event.position)
			accept_event()
		elif not event.pressed and _mouse_active:
			_mouse_active = false
			_reset_joystick()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		_update_touch(event.position)
		accept_event()

func _draw() -> void:
	var center_point: Vector2 = size / 2.0
	draw_circle(center_point, radius, Color(0.06, 0.08, 0.12, 0.45))
	draw_arc(
		center_point,
		radius,
		0.0,
		TAU,
		MatchConstants.JOYSTICK_DRAW_SEGMENTS,
		Color(0.95, 0.95, 0.86, 0.8),
		MatchConstants.JOYSTICK_RING_WIDTH_PX,
		true
	)
	draw_circle(
		center_point + knob_offset,
		MatchConstants.JOY_KNOB_RADIUS_PX * radius / MatchConstants.JOY_RADIUS_PX,
		Color(0.93, 0.78, 0.32, 0.9)
	)

func _update_touch(pointer_position: Vector2) -> void:
	var center_point: Vector2 = size / 2.0
	var offset: Vector2 = pointer_position - center_point
	if offset.length() > radius:
		offset = offset.normalized() * radius
	knob_offset = offset
	var processed: Dictionary = JoystickModel.process_offset(offset, radius)
	if input_source != null:
		input_source.set_joystick(processed["direction"], processed["magnitude"])
	queue_redraw()

func _reset_joystick() -> void:
	knob_offset = Vector2.ZERO
	if input_source != null:
		input_source.set_joystick(Vector2.ZERO, 0.0)
	queue_redraw()
