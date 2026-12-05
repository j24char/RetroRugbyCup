class_name JoystickModel
extends RefCounted

static func process_offset(offset: Vector2, radius: float = MatchConstants.JOY_RADIUS_PX) -> Dictionary:
	if radius <= 0.0:
		push_error("INP-01: Joystick radius must be positive")
		return {"direction": Vector2.ZERO, "magnitude": 0.0}
	var raw_vector: Vector2 = offset / radius
	var raw_magnitude: float = minf(raw_vector.length(), 1.0)
	if raw_magnitude <= MatchConstants.JOY_DEADZONE + 0.000001:
		return {"direction": Vector2.ZERO, "magnitude": 0.0}
	var remapped_magnitude: float = (
		(raw_magnitude - MatchConstants.JOY_DEADZONE) / (1.0 - MatchConstants.JOY_DEADZONE)
	)
	return {
		"direction": raw_vector.normalized(),
		"magnitude": clampf(remapped_magnitude, 0.0, 1.0)
	}

static func center(viewport_size: Vector2, left_handed: bool) -> Vector2:
	var x_position: float = MatchConstants.CONTROL_EDGE_MARGIN_PX + MatchConstants.JOY_RADIUS_PX
	if left_handed:
		x_position = viewport_size.x - x_position
	return Vector2(x_position, viewport_size.y - MatchConstants.CONTROL_BOTTOM_MARGIN_PX - MatchConstants.JOY_RADIUS_PX)
