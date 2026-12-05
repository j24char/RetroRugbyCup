extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var left: float = AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M - MatchConstants.BACKDROP_MARGIN_M)
    var right: float = AxisHelpers.m_to_px_x(MatchConstants.RIGHT_DEAD_BALL_LINE_M + MatchConstants.BACKDROP_MARGIN_M)
    var top: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M - MatchConstants.BACKDROP_MARGIN_M)
    var bottom: float = AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M + MatchConstants.BACKDROP_MARGIN_M)
    draw_rect(Rect2(Vector2(left, top), Vector2(right - left, bottom - top)), PALETTE.backdrop)

    var stand_top: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M - MatchConstants.BACKDROP_MARGIN_M)
    var stand_bottom: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M - MatchConstants.BACKDROP_MARGIN_M / 2.0)
    var stand_height: float = stand_bottom - stand_top
    draw_rect(Rect2(Vector2(left, stand_top), Vector2(right - left, stand_height)), PALETTE.stand_base)
    var block_width: float = MatchConstants.PITCH_ART_PX * 5.0
    var block_height: float = MatchConstants.PITCH_ART_PX * 2.0
    var block_x: float = left
    var block_index: int = 0
    while block_x < right:
        var color: Color = PALETTE.stand_light if block_index % 2 == 0 else PALETTE.stand_dark
        draw_rect(Rect2(Vector2(block_x, stand_top + MatchConstants.PITCH_ART_PX), Vector2(block_width, block_height)), color)
        draw_rect(Rect2(Vector2(block_x + MatchConstants.PITCH_ART_PX, stand_top + MatchConstants.PITCH_ART_PX * 4.0), Vector2(block_width, block_height)), color)
        block_x += block_width
        block_index += 1

    var sign_y: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M - MatchConstants.BACKDROP_MARGIN_M / 3.0)
    var sign_w: float = MatchConstants.PITCH_ART_PX * 12.0
    var sign_h: float = MatchConstants.PITCH_ART_PX * 2.0
    var sign_x: float = left
    var sign_index: int = 0
    while sign_x < right:
        var sign_color: Color = PALETTE.sign_accent_a if sign_index % 2 == 0 else PALETTE.sign_accent_b
        draw_rect(Rect2(Vector2(sign_x, sign_y), Vector2(sign_w, sign_h)), sign_color)
        sign_x += sign_w + MatchConstants.PITCH_ART_PX * 2.0
        sign_index += 1

    var lower_stand_y: float = AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M + MatchConstants.BACKDROP_MARGIN_M / 2.0)
    draw_rect(Rect2(Vector2(left, lower_stand_y), Vector2(right - left, stand_height)), PALETTE.stand_base)
    sign_x = left
    sign_index = 0
    while sign_x < right:
        var lower_sign_color: Color = PALETTE.sign_accent_b if sign_index % 2 == 0 else PALETTE.sign_accent_a
        draw_rect(Rect2(Vector2(sign_x, lower_stand_y + MatchConstants.PITCH_ART_PX), Vector2(sign_w, sign_h)), lower_sign_color)
        sign_x += sign_w + MatchConstants.PITCH_ART_PX * 2.0
        sign_index += 1
