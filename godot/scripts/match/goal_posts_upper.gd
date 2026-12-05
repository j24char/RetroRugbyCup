extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var thickness: float = MatchConstants.GOAL_POST_THICKNESS_ART_PX * MatchConstants.PITCH_ART_PX
    for post: Dictionary in PitchModel.goal_post_geometry():
        var ground_x: float = AxisHelpers.m_to_px_x(post["try_line_m"])
        var x_top: float = post["upright_top_x_px"]
        var upright_y: PackedFloat32Array = post["upright_y_m"]
        var y_top: float = AxisHelpers.m_to_px_y(upright_y[0])
        var y_bottom: float = AxisHelpers.m_to_px_y(upright_y[1])
        draw_line(Vector2(ground_x, y_top), Vector2(x_top, y_top), PALETTE.post, thickness, false)
        draw_line(Vector2(ground_x, y_bottom), Vector2(x_top, y_bottom), PALETTE.post, thickness, false)
        draw_line(
            Vector2(post["crossbar_x_px"], y_top),
            Vector2(post["crossbar_x_px"], y_bottom),
            PALETTE.post,
            thickness,
            false
        )
