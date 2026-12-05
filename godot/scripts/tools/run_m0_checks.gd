extends SceneTree


func _initialize() -> void:
    var failures: Array[String] = []
    if not is_equal_approx(AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M), 0.0):
        failures.append("FLD-04 left dead-ball conversion")
    if not is_equal_approx(AxisHelpers.m_to_px_x(MatchConstants.RIGHT_DEAD_BALL_LINE_M), MatchConstants.FIELD_LENGTH_PX):
        failures.append("FLD-03 field length conversion")
    if not is_equal_approx(AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M), MatchConstants.FIELD_WIDTH_PX):
        failures.append("FLD-02 field width conversion")
    var direction: Vector2 = AxisHelpers.m_to_px_dir(Vector2.RIGHT, 10.0)
    if not is_equal_approx(direction.x, 10.0 * MatchConstants.PX_PER_METER_X) or direction.y != 0.0:
        failures.append("FLD-04 direction conversion")

    if failures.is_empty():
        print("M1 pitch axis checks passed")
        quit(0)
    else:
        push_error("M1 pitch axis checks failed: " + ", ".join(failures))
        quit(1)
