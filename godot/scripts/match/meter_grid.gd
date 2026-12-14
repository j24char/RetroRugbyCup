extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

var enabled: bool = false

func _draw() -> void:
    if not enabled:
        return
    var grid_width: float = MatchConstants.METER_GRID_THICKNESS_ART_PX * MatchConstants.PITCH_ART_PX
    var grid_color: Color = PALETTE.grid
    grid_color.a = 0.3
    var x_m: float = MatchConstants.LEFT_DEAD_BALL_LINE_M
    while x_m <= MatchConstants.RIGHT_DEAD_BALL_LINE_M:
        var x_px: float = AxisHelpers.m_to_px_x(x_m)
        draw_line(Vector2(x_px, AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M)),
            Vector2(x_px, AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M)), grid_color, grid_width)
        if int(round(x_m)) % int(MatchConstants.METER_GRID_LABEL_INTERVAL_M) == 0:
            draw_string(ThemeDB.fallback_font, Vector2(x_px + MatchConstants.PITCH_ART_PX, MatchConstants.PITCH_ART_PX * 2.0),
                "%.0f" % x_m, HORIZONTAL_ALIGNMENT_LEFT, -1.0, MatchConstants.WORLD_LABEL_FONT_SIZE, PALETTE.text)
        x_m += MatchConstants.METER_GRID_INTERVAL_M

    var y_m: float = MatchConstants.TOP_TOUCHLINE_M
    while y_m <= MatchConstants.BOTTOM_TOUCHLINE_M:
        var y_px: float = AxisHelpers.m_to_px_y(y_m)
        draw_line(Vector2(AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M), y_px),
            Vector2(AxisHelpers.m_to_px_x(MatchConstants.RIGHT_DEAD_BALL_LINE_M), y_px), grid_color, grid_width)
        if int(round(y_m)) % int(MatchConstants.METER_GRID_LABEL_INTERVAL_M) == 0:
            draw_string(ThemeDB.fallback_font, Vector2(AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M) + MatchConstants.PITCH_ART_PX, y_px - MatchConstants.PITCH_ART_PX),
                "%.0f" % y_m, HORIZONTAL_ALIGNMENT_LEFT, -1.0, MatchConstants.WORLD_LABEL_FONT_SIZE, PALETTE.text)
        y_m += MatchConstants.METER_GRID_INTERVAL_M
