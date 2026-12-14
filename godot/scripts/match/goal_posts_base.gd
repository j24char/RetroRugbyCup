extends Node2D

# FLD-12 ground layer (below players): the posts' shadow on the grass - both uprights falling
# out across the in-goal at an angle, joined by the crossbar's shadow - and the post bases.
const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var thickness: float = MatchConstants.GOAL_POST_THICKNESS_ART_PX * MatchConstants.PITCH_ART_PX
    for post: Dictionary in PitchModel.goal_post_geometry():
        var bases: PackedVector2Array = post["upright_px"]
        var shadows: PackedVector2Array = post["shadow_end_px"]
        var crossbar: PackedVector2Array = post["shadow_crossbar_px"]
        for index: int in range(bases.size()):
            draw_line(bases[index], shadows[index], PALETTE.post_shadow, thickness, false)
        draw_line(crossbar[0], crossbar[1], PALETTE.post_shadow, thickness, false)
        for base: Vector2 in bases:
            draw_circle(base, MatchConstants.GOAL_POST_BASE_RADIUS_ART_PX * MatchConstants.PITCH_ART_PX * 1.6, PALETTE.post_shadow)
