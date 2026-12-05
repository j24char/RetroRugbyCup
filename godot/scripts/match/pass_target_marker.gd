class_name PassTargetMarker
extends Node2D

var target: RugbyPlayer
var marker_color: Color = Color(1.0, 0.92, 0.30)
var visible_preview: bool = false
var _pulse_time_s: float = 0.0

func set_target(player: RugbyPlayer, enabled: bool) -> void:
	target = player
	visible_preview = enabled and player != null
	queue_redraw()

func _process(delta: float) -> void:
	if not visible_preview or not is_instance_valid(target):
		return
	_pulse_time_s = fposmod(_pulse_time_s + delta, MatchConstants.PASS_TARGET_RING_PULSE_PERIOD_S)
	global_position = target.global_position
	marker_color = target.shirt_secondary
	queue_redraw()

func _draw() -> void:
	if not visible_preview:
		return
	var pulse: float = 1.0 + MatchConstants.PLAYER_MARKER_PULSE_AMOUNT * sin(
		_pulse_time_s / MatchConstants.PASS_TARGET_RING_PULSE_PERIOD_S * TAU
	)
	var radius: float = (
		PlayerScaleModel.active_body_height_px
		* MatchConstants.PASS_TARGET_RING_RADIUS_BODY_RATIO
		* pulse
	)
	draw_arc(
		Vector2.ZERO,
		radius,
		0.0,
		TAU,
		MatchConstants.PLAYER_MARKER_SEGMENTS,
		marker_color,
		MatchConstants.PASS_TARGET_RING_WIDTH_PX
	)
