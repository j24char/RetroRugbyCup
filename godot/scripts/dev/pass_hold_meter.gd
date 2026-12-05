class_name PassHoldMeter
extends Control

var progress: float = 0.0
var active: bool = false

func set_progress(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	active = true
	queue_redraw()

func clear() -> void:
	progress = 0.0
	active = false
	queue_redraw()

func _draw() -> void:
	var radius: float = (
		minf(size.x, size.y) * 0.5
		- MatchConstants.PASS_HOLD_RING_MARGIN_PX
	)
	if radius <= 0.0:
		return
	var center: Vector2 = size * 0.5
	draw_arc(
		center,
		radius,
		0.0,
		TAU,
		MatchConstants.BALL_SEGMENTS,
		Color(0.85, 0.82, 0.62, 0.45),
		MatchConstants.PASS_HOLD_RING_WIDTH_PX
	)
	if active and progress > 0.0:
		draw_arc(
			center,
			radius,
			-PI * 0.5,
			-PI * 0.5 + TAU * progress,
			MatchConstants.BALL_SEGMENTS,
			Color(1.0, 0.89, 0.32, 0.98),
			MatchConstants.PASS_HOLD_RING_WIDTH_PX
		)
