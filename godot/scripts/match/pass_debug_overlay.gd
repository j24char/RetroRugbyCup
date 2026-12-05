class_name PassDebugOverlay
extends Node2D

var debug_enabled: bool = false
var passer_position_px: Vector2 = Vector2.ZERO
var attack_dir: Vector2 = Vector2.RIGHT
var aim_direction: Vector2 = Vector2.DOWN
var target_distance_m: float = 0.0
var cone_degrees: float = MatchConstants.PASS_CONE_DEG
var candidates: Array[Dictionary] = []

func set_preview(
	enabled: bool,
	passer_position: Vector2,
	attack_direction: Vector2,
	aim: Vector2,
	distance_m: float,
	cone: float,
	candidate_data: Array[Dictionary]
) -> void:
	debug_enabled = enabled
	passer_position_px = passer_position
	attack_dir = attack_direction
	aim_direction = aim
	target_distance_m = distance_m
	cone_degrees = cone
	candidates = candidate_data
	queue_redraw()

func _draw() -> void:
	if not debug_enabled:
		return
	var origin: Vector2 = to_local(passer_position_px)
	var forward_line_x: float = (
		passer_position_px.x
		+ attack_dir.x * MatchConstants.PASS_FORWARD_TOLERANCE_PX
	)
	draw_line(
		to_local(Vector2(forward_line_x, AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M))),
		to_local(Vector2(forward_line_x, AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M))),
		Color(1.0, 0.25, 0.20, 0.8),
		MatchConstants.PITCH_ART_PX
	)
	var cone_points: PackedVector2Array = PackedVector2Array([origin])
	var half_cone_radians: float = deg_to_rad(cone_degrees * 0.5)
	var aim_angle: float = aim_direction.angle()
	var radius_m: float = MatchConstants.PASS_DEBUG_CONE_RADIUS_M
	for index: int in range(MatchConstants.PLAYER_MARKER_SEGMENTS + 1):
		var fraction: float = float(index) / float(MatchConstants.PLAYER_MARKER_SEGMENTS)
		var angle: float = aim_angle - half_cone_radians + fraction * half_cone_radians * 2.0
		var offset_m: Vector2 = Vector2(cos(angle), sin(angle)) * radius_m
		cone_points.append(
			to_local(passer_position_px + AxisHelpers.m_to_px_dir(offset_m.normalized(), radius_m))
		)
	cone_points.append(origin)
	draw_colored_polygon(cone_points, Color(0.92, 0.86, 0.34, 0.08))
	draw_polyline(cone_points.slice(1, cone_points.size() - 1), Color(0.96, 0.88, 0.34, 0.55), MatchConstants.PITCH_ART_PX)
	var aim_end: Vector2 = passer_position_px + AxisHelpers.m_to_px_dir(
		aim_direction.normalized(),
		target_distance_m
	)
	draw_line(origin, to_local(aim_end), Color(1.0, 0.95, 0.35, 0.9), MatchConstants.PITCH_ART_PX)
	draw_circle(
		to_local(aim_end),
		MatchConstants.PASS_DEBUG_TARGET_MARKER_RADIUS_PX,
		Color(1.0, 0.95, 0.35, 0.9)
	)
	for candidate: Dictionary in candidates:
		var candidate_color: Color = (
			Color(0.30, 0.95, 0.40, 0.9)
			if bool(candidate.get("eligible", false))
			else Color(1.0, 0.30, 0.25, 0.75)
		)
		draw_circle(to_local(candidate.get("position_px", Vector2.ZERO)), MatchConstants.PITCH_ART_PX * 2.0, candidate_color)
