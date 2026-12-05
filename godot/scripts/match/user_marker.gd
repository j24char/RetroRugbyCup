class_name UserMarker
extends Node2D

var target: Node2D
var marker_color: Color = Color.WHITE
var _pulse_time: float = 0.0

func set_target(new_target: Node2D, color: Color) -> void:
	target = new_target
	marker_color = color

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		visible = false
		return
	visible = true
	global_position = target.global_position
	_pulse_time = fposmod(_pulse_time + delta, MatchConstants.PLAYER_MARKER_PULSE_PERIOD_S)
	queue_redraw()

func _draw() -> void:
	var body_height: float = PlayerScaleModel.active_body_height_px
	var marker_size: Vector2 = PlayerScaleModel.marker_size_px(body_height)
	var pulse: float = 1.0 + MatchConstants.PLAYER_MARKER_PULSE_AMOUNT * sin(
		TAU * _pulse_time / MatchConstants.PLAYER_MARKER_PULSE_PERIOD_S
	)
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(MatchConstants.PLAYER_MARKER_SEGMENTS):
		var angle: float = TAU * float(index) / float(MatchConstants.PLAYER_MARKER_SEGMENTS)
		points.append(Vector2(
			cos(angle) * marker_size.x / 2.0 * pulse,
			sin(angle) * marker_size.y / 2.0 * pulse
		))
	draw_colored_polygon(
		points,
		Color(
			marker_color.r,
			marker_color.g,
			marker_color.b,
			MatchConstants.PLAYER_MARKER_FILL_ALPHA
		)
	)
	points.append(points[0])
	draw_polyline(
		points,
		marker_color,
		PlayerScaleModel.marker_line_width_px(body_height),
		false
	)
