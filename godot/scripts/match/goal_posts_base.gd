extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    for post: Dictionary in PitchModel.goal_post_geometry():
        var x: float = AxisHelpers.m_to_px_x(post["try_line_m"])
        var center_y: float = AxisHelpers.m_to_px_y(post["center_y_m"])
        draw_circle(
            Vector2(x, center_y),
            MatchConstants.GOAL_POST_BASE_RADIUS_ART_PX * MatchConstants.PITCH_ART_PX,
            PALETTE.stand_dark
        )
