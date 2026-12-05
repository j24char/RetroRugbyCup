extends GutTest


func test_fld_02_03_04_constants_match_m1_design_values() -> void:
    assert_eq(MatchConstants.REFERENCE_VIEWPORT_WIDTH, 1920)
    assert_eq(MatchConstants.REFERENCE_VIEWPORT_HEIGHT, 1080)
    assert_almost_eq(MatchConstants.PITCH_ART_PX, 3.0, 0.001)
    assert_almost_eq(MatchConstants.FIELD_WIDTH_PX, 980.0, 0.001)
    assert_almost_eq(MatchConstants.FIELD_LENGTH_PX, 2880.0, 0.001)
    assert_almost_eq(MatchConstants.PX_PER_METER_X, 24.0, 0.001)
    assert_almost_eq(MatchConstants.PX_PER_METER_Y, 14.0, 0.001)


func test_fld_10_11_14_marking_list_is_exactly_the_prd_set() -> void:
    var expected_ids: Array[String] = [
        "dead_ball_left", "try_left", "22_left", "10_left", "halfway",
        "10_right", "22_right", "try_right", "dead_ball_right",
        "touch_top", "touch_bottom", "5_top", "15_top", "15_bottom", "5_bottom"
    ]
    var lines: Array[Dictionary] = PitchModel.markings()
    var actual_ids: Array[String] = []
    for line: Dictionary in lines:
        actual_ids.append(line["id"])
    assert_eq(actual_ids, expected_ids)


func test_fld_10_11_14_markings_have_correct_solid_and_dashed_styles() -> void:
    var solid_ids: Array[String] = [
        "dead_ball_left", "try_left", "22_left", "halfway", "22_right",
        "try_right", "dead_ball_right", "touch_top", "touch_bottom"
    ]
    var dashed_ids: Array[String] = [
        "10_left", "10_right", "5_top", "15_top", "15_bottom", "5_bottom"
    ]
    for line: Dictionary in PitchModel.markings():
        if line["id"] in solid_ids:
            assert_eq(line["style"], PitchModel.STYLE_SOLID, line["id"])
        elif line["id"] in dashed_ids:
            assert_eq(line["style"], PitchModel.STYLE_DASHED, line["id"])
        else:
            fail_test("Unexpected marking id: " + line["id"])


func test_fld_03_04_05_marking_x_positions_follow_meter_conversion() -> void:
    var expected_x: Dictionary = {
        "dead_ball_left": -10.0, "try_left": 0.0, "22_left": 22.0,
        "10_left": 40.0, "halfway": 50.0, "10_right": 60.0,
        "22_right": 78.0, "try_right": 100.0, "dead_ball_right": 110.0
    }
    for line: Dictionary in PitchModel.markings():
        if expected_x.has(line["id"]):
            var x_m: float = expected_x[line["id"]]
            assert_almost_eq(line["start_m"].x, x_m, 0.001, line["id"])
            assert_almost_eq(line["start_px"].x, (x_m + 10.0) * 24.0, 0.001, line["id"])
    var halfway: Dictionary = _marking("halfway")
    var halfway_px_from_dead_ball: float = (
        MatchConstants.HALFWAY_LINE_M - MatchConstants.LEFT_DEAD_BALL_LINE_M
    ) * MatchConstants.PX_PER_METER_X
    assert_almost_eq(halfway["start_px"].x, halfway_px_from_dead_ball, 0.001)


func test_fld_02_04_05_marking_y_positions_follow_meter_conversion() -> void:
    var expected_y: Dictionary = {
        "touch_top": 0.0, "touch_bottom": 70.0, "5_top": 5.0,
        "15_top": 15.0, "15_bottom": 55.0, "5_bottom": 65.0
    }
    for line: Dictionary in PitchModel.markings():
        if expected_y.has(line["id"]):
            var y_m: float = expected_y[line["id"]]
            assert_almost_eq(line["start_m"].y, y_m, 0.001, line["id"])
            assert_almost_eq(line["start_px"].y, y_m * MatchConstants.PX_PER_METER_Y, 0.001, line["id"])


func test_fld_11_dash_segments_obey_length_and_gap_constants() -> void:
    var vertical: Array[Dictionary] = PitchModel.dash_segments_for_line(_marking("10_left"))
    var horizontal: Array[Dictionary] = PitchModel.dash_segments_for_line(_marking("5_top"))
    assert_eq(vertical.size(), 35)
    assert_eq(horizontal.size(), 50)
    for segments: Array[Dictionary] in [vertical, horizontal]:
        for index: int in range(segments.size() - 1):
            var current: Dictionary = segments[index]
            var next: Dictionary = segments[index + 1]
            var current_end: Vector2 = current["end_m"]
            var next_start: Vector2 = next["start_m"]
            var actual_gap: float = current_end.distance_to(next_start)
            assert_almost_eq(actual_gap, MatchConstants.DASH_GAP_M, 0.001)
            assert_almost_eq(current["start_m"].distance_to(current_end), MatchConstants.DASH_LENGTH_M, 0.001)


func test_fld_12_goal_posts_match_prd_geometry() -> void:
    var posts: Array[Dictionary] = PitchModel.goal_post_geometry()
    assert_eq(posts.size(), 2)
    for post: Dictionary in posts:
        assert_almost_eq(post["center_y_m"], 35.0, 0.001)
        assert_almost_eq(post["upright_y_m"][0], 32.2, 0.001)
        assert_almost_eq(post["upright_y_m"][1], 37.8, 0.001)
        assert_almost_eq(post["upright_y_m"][1] - post["upright_y_m"][0], 5.6, 0.001)
        assert_almost_eq(post["crossbar_height_m"], MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M, 0.001)
        assert_almost_eq(post["upright_height_m"], MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M, 0.001)
        var base_x: float = AxisHelpers.m_to_px_x(post["try_line_m"])
        var crossbar_delta: float = absf(float(post["crossbar_x_px"]) - base_x)
        var upright_delta: float = absf(float(post["upright_top_x_px"]) - base_x)
        assert_almost_eq(
            crossbar_delta,
            MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M * MatchConstants.PX_PER_METER_Z,
            0.001
        )
        assert_almost_eq(
            upright_delta,
            MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M * MatchConstants.PX_PER_METER_Z,
            0.001
        )
    assert_almost_eq(posts[0]["try_line_m"], 0.0, 0.001)
    assert_almost_eq(posts[1]["try_line_m"], 100.0, 0.001)


func test_fld_05_scr_01_zone_and_touch_boundaries() -> void:
    assert_eq(PitchModel.zone_at(Vector2(50.0, 35.0)), PitchModel.ZONE_PLAY_AREA)
    assert_eq(PitchModel.zone_at(Vector2(0.0, 35.0)), PitchModel.ZONE_IN_GOAL_LEFT)
    assert_eq(PitchModel.zone_at(Vector2(-0.01, 35.0)), PitchModel.ZONE_IN_GOAL_LEFT)
    assert_eq(PitchModel.zone_at(Vector2(100.0, 35.0)), PitchModel.ZONE_IN_GOAL_RIGHT)
    assert_eq(PitchModel.zone_at(Vector2(100.01, 35.0)), PitchModel.ZONE_IN_GOAL_RIGHT)
    assert_eq(PitchModel.zone_at(Vector2(50.0, 0.0)), PitchModel.ZONE_TOUCH)
    assert_eq(PitchModel.zone_at(Vector2(50.0, 70.0)), PitchModel.ZONE_TOUCH)
    assert_true(PitchModel.is_in_touch(Vector2(50.0, 0.0)))
    assert_true(PitchModel.is_in_touch(Vector2(50.0, 70.0)))
    assert_false(PitchModel.is_in_touch(Vector2(50.0, 0.01)))
    assert_false(PitchModel.is_in_touch(Vector2(50.0, 69.99)))


func test_fld_04_meter_pixel_round_trips_and_direction_conversion() -> void:
    var meter_position: Vector2 = Vector2(17.25, 61.5)
    assert_almost_eq(PitchModel.px_to_m(PitchModel.meters_to_px(meter_position)).distance_to(meter_position), 0.0, 0.001)
    var origin_m: Vector2 = Vector2(30.0, 20.0)
    var origin_px: Vector2 = PitchModel.meters_to_px(origin_m)
    var delta_px: Vector2 = AxisHelpers.m_to_px_dir(Vector2(0.6, 0.8), 25.0)
    var recovered_delta_m: Vector2 = PitchModel.px_to_m(origin_px + delta_px) - origin_m
    assert_almost_eq(recovered_delta_m.x, 15.0, 0.001)
    assert_almost_eq(recovered_delta_m.y, 20.0, 0.001)


func test_fld_05_06_clamp_and_attack_direction_try_line_helpers() -> void:
    assert_eq(PitchModel.clamp_to_pitch(Vector2(-100.0, 100.0), 0.0), Vector2(-10.0, 70.0))
    assert_eq(PitchModel.try_line_x("left"), 0.0)
    assert_eq(PitchModel.try_line_x("right"), 100.0)
    assert_eq(PitchModel.own_try_line_x(Vector2.RIGHT), 0.0)
    assert_eq(PitchModel.opp_try_line_x(Vector2.RIGHT), 100.0)
    assert_eq(PitchModel.own_try_line_x(Vector2.LEFT), 100.0)
    assert_eq(PitchModel.opp_try_line_x(Vector2.LEFT), 0.0)


func test_cam_01_02_fld_07_camera_lookahead_and_pitch_visibility_across_presets() -> void:
    var target_x: float = AxisHelpers.m_to_px_x(50.0)
    assert_eq(PitchCameraModel.look_ahead_x(target_x, Vector2.RIGHT), target_x + MatchConstants.CAM_LOOKAHEAD_PX)
    assert_eq(PitchCameraModel.look_ahead_x(target_x, Vector2.LEFT), target_x - MatchConstants.CAM_LOOKAHEAD_PX)
    var widths: Array[int] = [
        MatchConstants.WINDOW_PRESET_19_5_9_WIDTH,
        MatchConstants.WINDOW_PRESET_20_9_WIDTH,
        MatchConstants.WINDOW_PRESET_16_9_WIDTH,
        MatchConstants.WINDOW_PRESET_4_3_WIDTH
    ]
    for width: int in widths:
        assert_gte(PitchCameraModel.visible_world_height(MatchConstants.WINDOW_PRESET_HEIGHT, MatchConstants.CAM_BASE_ZOOM), MatchConstants.FIELD_WIDTH_PX)
        var left_x: float = PitchCameraModel.clamp_camera_x(-100000.0, width, MatchConstants.CAM_BASE_ZOOM)
        var right_x: float = PitchCameraModel.clamp_camera_x(100000.0, width, MatchConstants.CAM_BASE_ZOOM)
        var half_width: float = width / MatchConstants.CAM_BASE_ZOOM / 2.0
        var backdrop_left: float = AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M - MatchConstants.BACKDROP_MARGIN_M)
        var backdrop_right: float = AxisHelpers.m_to_px_x(MatchConstants.RIGHT_DEAD_BALL_LINE_M + MatchConstants.BACKDROP_MARGIN_M)
        assert_almost_eq(left_x - half_width, backdrop_left, 0.001)
        assert_almost_eq(right_x + half_width, backdrop_right, 0.001)


func _marking(marking_id: String) -> Dictionary:
    for line: Dictionary in PitchModel.markings():
        if line["id"] == marking_id:
            return line
    fail_test("Missing marking: " + marking_id)
    return {}
