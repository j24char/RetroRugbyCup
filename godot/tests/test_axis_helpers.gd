extends GutTest


func test_m_to_px_x_uses_dead_ball_and_try_coordinates() -> void:
    assert_almost_eq(AxisHelpers.m_to_px_x(-10.0), 0.0, 0.001)
    assert_almost_eq(AxisHelpers.m_to_px_x(110.0), MatchConstants.FIELD_LENGTH_PX, 0.001)


func test_m_to_px_y_covers_touchline_width() -> void:
    assert_almost_eq(AxisHelpers.m_to_px_y(70.0), MatchConstants.FIELD_WIDTH_PX, 0.001)


func test_m_to_px_dir_is_axis_scaled() -> void:
    var result: Vector2 = AxisHelpers.m_to_px_dir(Vector2.RIGHT, 10.0)
    assert_almost_eq(result.x, 10.0 * MatchConstants.PX_PER_METER_X, 0.001)
    assert_almost_eq(result.y, 0.0, 0.001)
