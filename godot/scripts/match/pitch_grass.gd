extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var pitch_left: float = AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M)
    var pitch_right: float = AxisHelpers.m_to_px_x(MatchConstants.RIGHT_DEAD_BALL_LINE_M)
    var pitch_top: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M)
    var pitch_bottom: float = AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M)
    draw_rect(Rect2(Vector2(pitch_left, pitch_top), Vector2(pitch_right - pitch_left, pitch_bottom - pitch_top)), PALETTE.grass_dark)

    var stripe_index: int = 0
    var stripe_start_m: float = MatchConstants.LEFT_DEAD_BALL_LINE_M
    while stripe_start_m < MatchConstants.RIGHT_DEAD_BALL_LINE_M:
        var stripe_end_m: float = minf(stripe_start_m + MatchConstants.GRASS_STRIPE_WIDTH_M, MatchConstants.RIGHT_DEAD_BALL_LINE_M)
        var stripe_center_m: float = (stripe_start_m + stripe_end_m) / 2.0
        var is_in_goal: bool = stripe_center_m < MatchConstants.LEFT_TRY_LINE_M or stripe_center_m > MatchConstants.RIGHT_TRY_LINE_M
        var alternate: bool = stripe_index % 2 == 0
        var stripe_color: Color
        if is_in_goal:
            stripe_color = PALETTE.in_goal_light if alternate else PALETTE.in_goal_dark
        else:
            stripe_color = PALETTE.grass_light if alternate else PALETTE.grass_dark
        var stripe_left: float = AxisHelpers.m_to_px_x(stripe_start_m)
        var stripe_right: float = AxisHelpers.m_to_px_x(stripe_end_m)
        draw_rect(Rect2(Vector2(stripe_left, pitch_top), Vector2(stripe_right - stripe_left, pitch_bottom - pitch_top)), stripe_color)
        stripe_start_m = stripe_end_m
        stripe_index += 1

    _draw_pixel_grass_detail(pitch_left, pitch_right, pitch_top, pitch_bottom)

func _draw_pixel_grass_detail(pitch_left: float, pitch_right: float, pitch_top: float, pitch_bottom: float) -> void:
    var cell_size: float = float(MatchConstants.PITCH_GRASS_DETAIL_CELL_ART_PX) * MatchConstants.PITCH_ART_PX
    var detail_size: Vector2 = Vector2(
        MatchConstants.PITCH_GRASS_DETAIL_WIDTH_ART_PX * MatchConstants.PITCH_ART_PX,
        MatchConstants.PITCH_GRASS_DETAIL_HEIGHT_ART_PX * MatchConstants.PITCH_ART_PX
    )
    var row: int = 0
    var y: float = pitch_top + cell_size / 2.0
    while y < pitch_bottom:
        var column: int = 0
        var x: float = pitch_left + cell_size / 2.0
        while x < pitch_right:
            var pattern: int = posmod(column * 5 + row * 3, MatchConstants.PITCH_GRASS_DETAIL_PATTERN_MODULUS)
            if pattern < 3:
                var detail_color: Color = PALETTE.grass_light if pattern == 0 else PALETTE.grass_dark
                detail_color.a = 0.18
                draw_rect(Rect2(Vector2(x, y), detail_size), detail_color)
            x += cell_size
            column += 1
        y += cell_size
        row += 1
