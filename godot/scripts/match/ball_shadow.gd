class_name BallShadow
extends Node2D

func _draw() -> void:
	var body_height: float = PlayerScaleModel.active_body_height_px
	var half_width: float = body_height * MatchConstants.BALL_SHADOW_WIDTH_BODY_HEIGHT_RATIO * 0.5
	var half_height: float = body_height * MatchConstants.BALL_SHADOW_HEIGHT_BODY_HEIGHT_RATIO * 0.5
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(MatchConstants.BALL_SEGMENTS):
		var angle: float = TAU * float(index) / float(MatchConstants.BALL_SEGMENTS)
		points.append(Vector2(cos(angle) * half_width, sin(angle) * half_height))
	draw_colored_polygon(points, Color(0.03, 0.04, 0.04, MatchConstants.BALL_SHADOW_ALPHA))

func refresh() -> void:
	queue_redraw()
