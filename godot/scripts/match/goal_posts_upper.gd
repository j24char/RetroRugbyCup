extends Node2D

# FLD-12 upper layer (drawn above players): two padded uprights rising from the try line and
# leaning out over the in-goal, joined by the crossbar at 3 m. A thin dark outline keeps the
# posts readable against the lines and grass.
const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var thickness: float = MatchConstants.GOAL_POST_THICKNESS_ART_PX * MatchConstants.PITCH_ART_PX
    var outline: float = thickness + 2.0 * MatchConstants.GOAL_POST_OUTLINE_ART_PX * MatchConstants.PITCH_ART_PX
    var pad: float = MatchConstants.GOAL_POST_PAD_THICKNESS_ART_PX * MatchConstants.PITCH_ART_PX
    for post: Dictionary in PitchModel.goal_post_geometry():
        var bases: PackedVector2Array = post["upright_px"]
        var tops: PackedVector2Array = post["upright_top_px"]
        var crossbar: PackedVector2Array = post["crossbar_px"]
        var pad_tops: PackedVector2Array = post["pad_top_px"]
        # Painter's order, far to near: the far upright (top of the screen) with its pad first,
        # then the crossbar, then the near upright and its pad, so the near post covers the
        # far post's padding and never the other way round.
        var far: int = 0 if bases[0].y <= bases[1].y else 1
        var order: Array[int] = [far, 1 - far]
        _draw_upright(bases[order[0]], tops[order[0]], pad_tops[order[0]], thickness, outline, pad)
        draw_line(crossbar[0], crossbar[1], PALETTE.post_outline, outline, false)
        draw_line(crossbar[0], crossbar[1], PALETTE.post, thickness, false)
        _draw_upright(bases[order[1]], tops[order[1]], pad_tops[order[1]], thickness, outline, pad)

func _draw_upright(base: Vector2, top: Vector2, pad_top: Vector2, thickness: float, outline: float, pad: float) -> void:
    draw_line(base, top, PALETTE.post_outline, outline, false)
    draw_line(base, top, PALETTE.post, thickness, false)
    draw_line(base, pad_top, PALETTE.post_outline, pad + outline - thickness, false)
    draw_line(base, pad_top, PALETTE.post_pad, pad, false)
