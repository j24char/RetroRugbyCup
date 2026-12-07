class_name KickTrajectoryOverlay
extends Node2D

var visible_preview: bool = false
var origin_m: Vector2 = Vector2.ZERO
var target_m: Vector2 = Vector2.ZERO
var apex_height_m: float = 0.0
var lateral_error_deg: float = 0.0
var is_grubber: bool = false

func set_preview(
	origin: Vector2,
	target: Vector2,
	apex_m: float,
	error_deg: float,
	grubber: bool
) -> void:
	origin_m = origin
	target_m = target
	apex_height_m = apex_m
	lateral_error_deg = maxf(error_deg, 0.0)
	is_grubber = grubber
	visible_preview = true
	queue_redraw()

func clear_preview() -> void:
	visible_preview = false
	queue_redraw()

func _draw() -> void:
	if not visible_preview:
		return
	var origin_px: Vector2 = to_local(PitchModel.meters_to_px(origin_m))
	var target_px: Vector2 = to_local(PitchModel.meters_to_px(target_m))
	var line_color: Color = Color(0.94, 0.83, 0.48, 0.8)
	draw_line(origin_px, target_px, line_color, MatchConstants.KICK_PREVIEW_LINE_WIDTH_PX)
	_draw_landing_marker(target_px)
	if lateral_error_deg > 0.0:
		_draw_accuracy_cone(origin_px, target_px)
	if apex_height_m <= 0.0 and not is_grubber:
		return

	var preview_apex_m: float = (
		MatchConstants.BALL_GRUBBER_HOP_HEIGHT_M
		if is_grubber
		else apex_height_m
	)
	var flight: BallFlight = BallFlight.new()
	if not flight.start_flight(
		origin_px,
		target_px,
		preview_apex_m,
		1.0,
		MatchConstants.BALL_GRUBBER_HOP_COUNT if is_grubber else 1,
		MatchConstants.KICK_GRUBBER_HOP_DECAY if is_grubber else 1.0
	):
		return
	var previous: Vector2 = _arc_point(flight, 0.0)
	var dash_distance: float = 0.0
	for segment: int in range(1, MatchConstants.KICK_PREVIEW_SEGMENTS + 1):
		var progress: float = float(segment) / MatchConstants.KICK_PREVIEW_SEGMENTS
		var next_point: Vector2 = _arc_point(flight, progress)
		dash_distance += previous.distance_to(next_point)
		if fposmod(dash_distance, MatchConstants.KICK_PREVIEW_ARC_DASH_LENGTH_PX + MatchConstants.KICK_PREVIEW_ARC_GAP_LENGTH_PX) <= MatchConstants.KICK_PREVIEW_ARC_DASH_LENGTH_PX:
			draw_line(
				previous,
				next_point,
				Color(0.95, 0.96, 0.86, 0.78),
				MatchConstants.KICK_PREVIEW_LINE_WIDTH_PX
			)
		previous = next_point

func _arc_point(flight: BallFlight, progress: float) -> Vector2:
	return (
		flight.flight_position_at(progress)
		+ Vector2.UP * flight.flight_height_at(progress) * MatchConstants.PX_PER_METER_Z
	)

func _draw_landing_marker(point: Vector2) -> void:
	draw_arc(
		point,
		MatchConstants.KICK_PREVIEW_LANDING_RADIUS_PX,
		0.0,
		TAU,
		20,
		Color(1.0, 0.89, 0.48, 0.9),
		MatchConstants.PITCH_ART_PX
	)

func _draw_accuracy_cone(origin_px: Vector2, target_px: Vector2) -> void:
	var direction: Vector2 = (target_px - origin_px).normalized()
	var spread: float = deg_to_rad(lateral_error_deg * MatchConstants.KICK_ACCURACY_PREVIEW_CONE_SCALE)
	for sign_value: float in [-1.0, 1.0]:
		var edge: Vector2 = origin_px + direction.rotated(spread * sign_value) * origin_px.distance_to(target_px)
		draw_line(origin_px, edge, Color(1.0, 0.8, 0.3, 0.32), 1.0)
