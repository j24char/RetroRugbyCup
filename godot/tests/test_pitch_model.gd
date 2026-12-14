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
        "dead_ball_left", "try_left", "5_left", "22_left", "10_left", "halfway",
        "10_right", "22_right", "5_right", "try_right", "dead_ball_right",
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
    var dashed_ids: Array[String] = ["10_left", "10_right", "5_top", "5_bottom"]
    var broken_ids: Array[String] = ["5_left", "5_right", "15_top", "15_bottom"]
    for line: Dictionary in PitchModel.markings():
        if line["id"] in solid_ids:
            assert_eq(line["style"], PitchModel.STYLE_SOLID, line["id"])
            var segments: Array[Dictionary] = PitchModel.segments_for_line(line)
            assert_eq(segments.size(), 1, "%s is one unbroken line" % line["id"])
            assert_almost_eq(segments[0]["start_m"].distance_to(segments[0]["end_m"]), line["start_m"].distance_to(line["end_m"]), 0.001)
        elif line["id"] in dashed_ids:
            assert_eq(line["style"], PitchModel.STYLE_DASHED, line["id"])
        elif line["id"] in broken_ids:
            assert_eq(line["style"], PitchModel.STYLE_BROKEN, line["id"])
        else:
            fail_test("Unexpected marking id: " + line["id"])


func test_fld_03_04_05_marking_x_positions_follow_meter_conversion() -> void:
    var expected_x: Dictionary = {
        "dead_ball_left": -10.0, "try_left": 0.0, "5_left": 5.0, "22_left": 22.0,
        "10_left": 40.0, "halfway": 50.0, "10_right": 60.0,
        "22_right": 78.0, "5_right": 95.0, "try_right": 100.0, "dead_ball_right": 110.0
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


# Consecutive dashes in one dashed range: dash length and gap from the constants.
func _assert_dash_rhythm(segments: Array[Dictionary], dash_m: float, gap_m: float, label: String) -> int:
    var checked: int = 0
    for index: int in range(segments.size() - 1):
        var current: Dictionary = segments[index]
        var next: Dictionary = segments[index + 1]
        var gap: float = (current["end_m"] as Vector2).distance_to(next["start_m"])
        if gap > gap_m + 0.01:
            continue  # the next dashed range
        assert_almost_eq(gap, gap_m, 0.001, label)
        assert_almost_eq((current["start_m"] as Vector2).distance_to(current["end_m"]), dash_m, 0.001, label)
        checked += 1
    return checked


func test_fld_11_dash_segments_obey_length_and_gap_constants() -> void:
    var ten: Array[Dictionary] = PitchModel.dash_segments_for_line(_marking("10_left"))
    var five_touch: Array[Dictionary] = PitchModel.dash_segments_for_line(_marking("5_top"))
    assert_gt(_assert_dash_rhythm(ten, MatchConstants.DASH_LENGTH_M, MatchConstants.DASH_GAP_M, "10 m line"), 5)
    assert_gt(_assert_dash_rhythm(five_touch, MatchConstants.DASH_ALONG_LENGTH_M, MatchConstants.DASH_ALONG_GAP_M, "5 m line"), 20)
    # The 10 m line runs touch to touch: dashes in the middle, solid where it crosses the
    # 5 m and 15 m lines.
    var ten_segments: Array[Dictionary] = PitchModel.segments_for_line(_marking("10_left"))
    for y: float in [MatchConstants.LINE_5_TOP_M, MatchConstants.LINE_15_TOP_M, MatchConstants.LINE_15_BOTTOM_M, MatchConstants.LINE_5_BOTTOM_M]:
        assert_true(_covered(ten_segments, y, PitchModel.PIECE_SOLID), "10 m line crosses y = %.0f with a solid piece" % y)
    assert_true(_covered(ten_segments, MatchConstants.GOAL_POST_CENTER_Y_M, PitchModel.PIECE_DASHED), "dashed in the middle")
    # The 5 m-from-touch lines: dashed from the 5 m line past the 10 m line, a piece across
    # halfway, nothing in between.
    var five_segments: Array[Dictionary] = PitchModel.segments_for_line(_marking("5_top"))
    assert_true(_covered(five_segments, MatchConstants.HALFWAY_LINE_M, PitchModel.PIECE_SOLID))
    assert_false(_covered(five_segments, 45.0, ""), "no line between the 10 m line and halfway")
    assert_false(_covered(five_segments, 2.0, ""), "nothing between the try line and the 5 m line")


func test_fld_11_five_metre_and_fifteen_metre_pieces() -> void:
    # 5 m lines (from the goal line): only pieces at the 5 m / 15 m lines and opposite the posts.
    var five: Array[Dictionary] = PitchModel.segments_for_line(_marking("5_left"))
    for y: float in [5.0, 15.0, 35.0, 55.0, 65.0]:
        assert_true(_covered(five, y, PitchModel.PIECE_SOLID), "5 m line has a piece at y = %.0f" % y)
    for y: float in [10.0, 25.0, 45.0, 60.0]:
        assert_false(_covered(five, y, ""), "5 m line is clear at y = %.0f" % y)
    # 15 m lines: only short hash marks across the 5 m, 22 m, 10 m and halfway lines.
    var hashes: Array[Dictionary] = PitchModel.segments_for_line(_marking("15_top"))
    assert_eq(hashes.size(), 7)
    for x: float in [22.0, 40.0, 50.0, 60.0, 78.0]:
        assert_true(_covered(hashes, x, PitchModel.PIECE_SOLID), "hash across x = %.0f" % x)
    for x: float in [5.0, 95.0]:
        assert_true(_covered(hashes, x, PitchModel.PIECE_SOLID), "hash from the 5 m line at x = %.0f" % x)
    for x: float in [2.0, 15.0, 30.0, 70.0, 98.0]:
        assert_false(_covered(hashes, x, ""), "no 15 m line at x = %.0f" % x)
    for segment: Dictionary in hashes:
        assert_lte((segment["start_m"] as Vector2).distance_to(segment["end_m"]), 2.0 * MatchConstants.MARK_HASH_HALF_M + 0.001)


func _covered(segments: Array[Dictionary], along_m: float, kind: String) -> bool:
    for segment: Dictionary in segments:
        var start_m: Vector2 = segment["start_m"]
        var end_m: Vector2 = segment["end_m"]
        var horizontal: bool = is_equal_approx(start_m.y, end_m.y)
        var from_m: float = start_m.x if horizontal else start_m.y
        var to_m: float = end_m.x if horizontal else end_m.y
        if along_m >= from_m - 0.001 and along_m <= to_m + 0.001 and (kind.is_empty() or segment["kind"] == kind):
            return true
    return false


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
        var bases: PackedVector2Array = post["upright_px"]
        var tops: PackedVector2Array = post["upright_top_px"]
        var crossbar: PackedVector2Array = post["crossbar_px"]
        var up: Vector2 = post["height_vector_px"]
        var outward: float = -1.0 if post["side"] == "left" else 1.0
        assert_almost_eq(up.length(), MatchConstants.PX_PER_METER_Z, 0.001, "1 m of height is PX_PER_METER_Z on screen")
        for index: int in range(2):
            assert_almost_eq(bases[index].x, AxisHelpers.m_to_px_x(post["try_line_m"]), 0.001, "uprights stand on the try line")
            assert_lt(tops[index].y, bases[index].y, "uprights rise up the screen")
            var rise: Vector2 = tops[index] - bases[index]
            assert_gte(rise.x * outward, 0.0, "uprights never lean into the field")
            assert_lt(absf(rise.x), absf(rise.y) * 0.1, "uprights stand close to vertical")
            var shadow: Vector2 = (post["shadow_end_px"] as PackedVector2Array)[index] - bases[index]
            assert_gt(shadow.x * outward, 0.0, "the shadow falls out across the in-goal")
            assert_almost_eq(rad_to_deg(absf(shadow.angle_to(Vector2.UP))), MatchConstants.GOAL_POST_SHADOW_ANGLE_DEG, 0.01, "shadow at an angle")
            assert_almost_eq(tops[index].distance_to(bases[index]), MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M * MatchConstants.PX_PER_METER_Z, 0.001)
            assert_almost_eq(crossbar[index].distance_to(bases[index]), MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M * MatchConstants.PX_PER_METER_Z, 0.001)
        assert_almost_eq(crossbar[0].x, crossbar[1].x, 0.001, "the crossbar joins the uprights at the same height")
        assert_gt(MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M, MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M)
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
