extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var left: float = AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M - MatchConstants.BACKDROP_MARGIN_M)
    var right: float = AxisHelpers.m_to_px_x(MatchConstants.RIGHT_DEAD_BALL_LINE_M + MatchConstants.BACKDROP_MARGIN_M)
    var top: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M - MatchConstants.BACKDROP_MARGIN_M)
    var bottom: float = AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M + MatchConstants.BACKDROP_MARGIN_M)
    draw_rect(Rect2(Vector2(left, top), Vector2(right - left, bottom - top)), PALETTE.backdrop)

    # The stands and their crowd are drawn by CrowdStands; here only the advertising boards
    # between the crowd and the pitch.
    var sign_y: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M - MatchConstants.AD_BOARD_DISTANCE_M)
    var sign_w: float = MatchConstants.PITCH_ART_PX * 12.0
    var sign_h: float = MatchConstants.PITCH_ART_PX * 2.0
    var sign_x: float = left
    var sign_index: int = 0
    while sign_x < right:
        var sign_color: Color = PALETTE.sign_accent_a if sign_index % 2 == 0 else PALETTE.sign_accent_b
        draw_rect(Rect2(Vector2(sign_x, sign_y), Vector2(sign_w, sign_h)), sign_color)
        sign_x += sign_w + MatchConstants.PITCH_ART_PX * 2.0
        sign_index += 1

    # Mirror of the top boards: the same distance beyond the bottom touchline.
    var lower_sign_y: float = AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M + MatchConstants.AD_BOARD_DISTANCE_M) - sign_h
    sign_x = left
    sign_index = 0
    while sign_x < right:
        var lower_sign_color: Color = PALETTE.sign_accent_b if sign_index % 2 == 0 else PALETTE.sign_accent_a
        draw_rect(Rect2(Vector2(sign_x, lower_sign_y), Vector2(sign_w, sign_h)), lower_sign_color)
        sign_x += sign_w + MatchConstants.PITCH_ART_PX * 2.0
        sign_index += 1
