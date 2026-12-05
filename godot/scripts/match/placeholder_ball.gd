class_name PlaceholderBall
extends Node2D

func _draw() -> void:
	draw_ball_ellipse(Vector2.ZERO, Vector2(18.0, 11.0), Color(0.91, 0.78, 0.52))
	draw_arc(Vector2.ZERO, 7.0, -0.5, 0.5, 8, Color(0.16, 0.13, 0.10), 2.0)

func draw_ball_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(16):
		var angle: float = TAU * float(index) / 16.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)
