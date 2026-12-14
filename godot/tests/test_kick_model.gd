extends GutTest

func test_kik_22_range_and_charge_boundaries() -> void:
	assert_eq(KickModel.max_range_m(100.0), 70.0)
	assert_eq(KickModel.max_range_m(50.0), 47.5)
	assert_eq(KickModel.charge_type(0.249), KickType.Value.GRUBBER)
	assert_eq(KickModel.charge_type(0.25), KickType.Value.CHIP)
	assert_eq(KickModel.charge_type(0.599), KickType.Value.CHIP)
	assert_eq(KickModel.charge_type(0.60), KickType.Value.TOUCH_FINDER)
	assert_almost_eq(KickModel.distance_for_charge(0.25, 100.0), 17.5, 0.0001)

func test_kik_30_charge_rollover_and_mode_a_triangle() -> void:
	var full_s: float = MatchConstants.KICK_CHARGE_FULL_S
	assert_eq(KickModel.charge_value(0.0), 0.0)
	assert_almost_eq(KickModel.charge_value(full_s * 0.5), 0.5, 0.0001)
	assert_eq(KickModel.charge_value(full_s), 1.0)
	assert_eq(
		KickModel.charge_value(full_s * MatchConstants.KICK_CHARGE_CYCLE_MULTIPLIER),
		0.0
	)
	var period: float = KickModel.meter_period_s(KickModel.KICK_METER_DEFAULT_KICKING)
	assert_eq(KickModel.meter_value(0.0), 0.0)
	assert_almost_eq(KickModel.meter_value(period * 0.5), 0.5, 0.0001)
	assert_almost_eq(KickModel.meter_value(period * 0.99), 0.99, 0.0001)
	assert_almost_eq(KickModel.meter_value(period * 1.25), 0.25, 0.0001, "rolls over to 0 and fills again")
	var previous: float = -1.0
	var rises: int = 0
	for step: int in range(1, 200):
		var value: float = KickModel.meter_value(float(step) / 60.0)
		if value < previous:
			assert_lt(value, 0.1, "the meter only drops by rolling over to empty")
		else:
			rises += 1
		previous = value
	assert_gt(rises, 150)

func test_kik_02_all_arcs_share_apex_and_grubber_stays_grounded() -> void:
	for kick_type: KickType.Value in [
		KickType.Value.CHIP,
		KickType.Value.TOUCH_FINDER,
		KickType.Value.PLACE,
		KickType.Value.DROP
	]:
		assert_eq(KickModel.apex_height_m(kick_type), MatchConstants.KICK_APEX_HEIGHT_M)
	assert_eq(KickModel.apex_height_m(KickType.Value.GRUBBER), 0.0)
	var flight: BallFlight = BallFlight.new()
	assert_true(flight.start_flight(Vector2.ZERO, Vector2(100.0, 0.0), 12.0, 1.0))
	assert_almost_eq(flight.flight_height_at(0.5), 12.0, 0.0001)
	assert_eq(flight.flight_position_at(0.5), Vector2(50.0, 0.0))

func test_kik_21_accuracy_is_seedable_and_follows_skill_distance_power_and_difficulty() -> void:
	var ideal: float = KickModel.accuracy_error_degrees(
		MatchConstants.KICK_SWEET_SPOT, 0.0, 100.0, "normal"
	)
	var poor_power: float = KickModel.accuracy_error_degrees(0.1, 0.0, 100.0, "normal")
	var long_kick: float = KickModel.accuracy_error_degrees(
		MatchConstants.KICK_SWEET_SPOT, 60.0, 100.0, "normal"
	)
	assert_eq(ideal, 0.0)
	assert_gt(poor_power, ideal)
	assert_gt(long_kick, ideal)
	assert_gt(
		KickModel.accuracy_error_degrees(0.4, 50.0, 40.0, "normal"),
		KickModel.accuracy_error_degrees(0.4, 50.0, 90.0, "normal")
	)
	assert_gt(
		KickModel.accuracy_error_degrees(0.4, 50.0, 80.0, "hard"),
		KickModel.accuracy_error_degrees(0.4, 50.0, 80.0, "easy")
	)

func test_kik_05_goal_check_tests_both_posts_and_1_072_range_threshold() -> void:
	var threshold: float = KickModel.goal_range_ratio_for_apex(MatchConstants.KICK_APEX_HEIGHT_M)
	assert_almost_eq(threshold, 1.0718, 0.001)
	var right_origin: Vector2 = Vector2(50.0, 35.0)
	var distance_to_right_posts: float = MatchConstants.RIGHT_TRY_LINE_M - right_origin.x
	var exact_threshold_landing: Vector2 = Vector2(
		right_origin.x + distance_to_right_posts * threshold,
		35.0
	)
	var exact_result: Dictionary = KickModel.goal_check(
		right_origin,
		exact_threshold_landing,
		MatchConstants.KICK_APEX_HEIGHT_M,
		KickContext.Value.CONVERSION,
		1,
		false
	)
	assert_false(exact_result["through_posts"])
	assert_eq(exact_result["reason"], "too_low")
	var right_result: Dictionary = KickModel.goal_check(
		right_origin,
		Vector2(right_origin.x + distance_to_right_posts * threshold * 1.01, 35.0),
		MatchConstants.KICK_APEX_HEIGHT_M,
		KickContext.Value.CONVERSION,
		1,
		false
	)
	assert_true(right_result["through_posts"])
	assert_eq(right_result["posts_side"], "right")
	var left_result: Dictionary = KickModel.goal_check(
		Vector2(50.0, 35.0),
		Vector2(50.0 - 50.0 * threshold * 1.01, 35.0),
		MatchConstants.KICK_APEX_HEIGHT_M,
		KickContext.Value.PENALTY_GOAL,
		-1,
		false
	)
	assert_true(left_result["through_posts"])
	assert_eq(left_result["posts_side"], "left")

func test_kik_05_goal_check_rejects_edges_low_wrong_posts_and_non_goal_contexts() -> void:
	var origin: Vector2 = Vector2(50.0, 35.0)
	var landing_x: float = 50.0 + 51.0 * KickModel.goal_range_ratio_for_apex(
		MatchConstants.KICK_APEX_HEIGHT_M
	)
	var progress_at_posts: float = (
		MatchConstants.RIGHT_TRY_LINE_M - origin.x
	) / (landing_x - origin.x)
	for y_value: float in [
		MatchConstants.GOAL_POST_CENTER_Y_M - MatchConstants.GOAL_POST_HALF_SPACING_M,
		MatchConstants.GOAL_POST_CENTER_Y_M + MatchConstants.GOAL_POST_HALF_SPACING_M,
		MatchConstants.GOAL_POST_CENTER_Y_M - MatchConstants.GOAL_POST_HALF_SPACING_M - 0.01,
		MatchConstants.GOAL_POST_CENTER_Y_M + MatchConstants.GOAL_POST_HALF_SPACING_M + 0.01
	]:
		var outside: Dictionary = KickModel.goal_check(
			origin,
			Vector2(landing_x, origin.y + (y_value - origin.y) / progress_at_posts),
			12.0,
			KickContext.Value.CONVERSION, 1, false
		)
		assert_false(outside["through_posts"])
		assert_eq(outside["reason"], "outside_uprights")
	var too_low: Dictionary = KickModel.goal_check(
		origin, Vector2(100.1, 35.0), 12.0, KickContext.Value.CONVERSION, 1, false
	)
	assert_false(too_low["through_posts"])
	assert_eq(too_low["reason"], "too_low")
	var short: Dictionary = KickModel.goal_check(
		origin, Vector2(99.9, 35.0), 12.0, KickContext.Value.CONVERSION, 1, false
	)
	assert_eq(short["reason"], "short")
	var wrong_posts: Dictionary = KickModel.goal_check(
		origin, Vector2(-60.0, 35.0), 12.0, KickContext.Value.CONVERSION, 1, false
	)
	assert_false(wrong_posts["through_posts"])
	assert_eq(wrong_posts["reason"], "wrong_posts")
	for context: KickContext.Value in [
		KickContext.Value.OPEN_PLAY,
		KickContext.Value.KICKOFF,
		KickContext.Value.DROP_OUT
	]:
		assert_false(
			KickModel.goal_check(origin, Vector2(160.0, 35.0), 12.0, context, 1, false)["through_posts"]
		)
	var unbounced_drop: Dictionary = KickModel.goal_check(
		origin, Vector2(160.0, 35.0), 12.0, KickContext.Value.DROP_GOAL, 1, false
	)
	assert_eq(unbounced_drop["reason"], "no_bounce")
	assert_false(unbounced_drop["through_posts"])

func test_kik_05_goal_plane_accepts_only_strictly_inside_uprights() -> void:
	var origin: Vector2 = Vector2(50.0, MatchConstants.GOAL_POST_CENTER_Y_M)
	var landing_x: float = 160.0
	var progress_at_posts: float = (
		MatchConstants.RIGHT_TRY_LINE_M - origin.x
	) / (landing_x - origin.x)
	var lower_post_y: float = (
		MatchConstants.GOAL_POST_CENTER_Y_M - MatchConstants.GOAL_POST_HALF_SPACING_M
	)
	var upper_post_y: float = (
		MatchConstants.GOAL_POST_CENTER_Y_M + MatchConstants.GOAL_POST_HALF_SPACING_M
	)
	for plane_y: float in [lower_post_y + 0.001, upper_post_y - 0.001]:
		var landing_y: float = origin.y + (plane_y - origin.y) / progress_at_posts
		var result: Dictionary = KickModel.goal_check(
			origin,
			Vector2(landing_x, landing_y),
			MatchConstants.KICK_APEX_HEIGHT_M,
			KickContext.Value.CONVERSION,
			1,
			false
		)
		assert_true(result["through_posts"])
	for plane_y: float in [lower_post_y, upper_post_y]:
		var landing_y: float = origin.y + (plane_y - origin.y) / progress_at_posts
		var result: Dictionary = KickModel.goal_check(
			origin,
			Vector2(landing_x, landing_y),
			MatchConstants.KICK_APEX_HEIGHT_M,
			KickContext.Value.CONVERSION,
			1,
			false
		)
		assert_false(result["through_posts"])
		assert_eq(result["reason"], "outside_uprights")

func test_ko_03_minimum_distance_is_exact_for_both_directions() -> void:
	assert_false(
		KickModel.kickoff_min_reached(Vector2(50.0, 35.0), Vector2(59.99, 35.0), 1)
	)
	assert_true(
		KickModel.kickoff_min_reached(Vector2(50.0, 35.0), Vector2(60.0, 35.0), 1)
	)
	assert_false(
		KickModel.kickoff_min_reached(Vector2(50.0, 35.0), Vector2(40.01, 35.0), -1)
	)
	assert_true(
		KickModel.kickoff_min_reached(Vector2(50.0, 35.0), Vector2(40.0, 35.0), -1)
	)

func test_scr_02_conversion_spot_moves_toward_halfway_and_clamps_corners() -> void:
	assert_eq(KickModel.conversion_spot(Vector2(100.0, 17.0), 1), Vector2(88.0, 17.0))
	assert_eq(KickModel.conversion_spot(Vector2(0.0, 53.0), -1), Vector2(12.0, 53.0))
	assert_eq(
		KickModel.conversion_spot(Vector2(100.0, 0.0), 1, 1.0),
		Vector2(98.0, 0.0)
	)
	assert_eq(
		KickModel.conversion_spot(Vector2(0.0, 70.0), -1, 100.0),
		Vector2(40.0, 70.0)
	)

func test_pen_01_penalty_goal_range_and_angle_boundaries() -> void:
	var kicker: Dictionary = {"kicking": 0.0}
	assert_true(KickModel.penalty_goal_in_range(kicker, Vector2(70.0, 35.0), 1))
	assert_false(KickModel.penalty_goal_in_range(kicker, Vector2(69.99, 35.0), 1))
	kicker["kicking"] = 100.0
	assert_true(KickModel.penalty_goal_in_range(kicker, Vector2(40.0, 35.0), 1))
	assert_true(KickModel.penalty_goal_in_range(kicker, Vector2(80.0, 35.0 - 20.0 * sqrt(3.0)), 1))
	assert_false(KickModel.penalty_goal_in_range(kicker, Vector2(80.0, 0.0), 1))
	assert_false(KickModel.penalty_goal_in_range(kicker, Vector2(90.0, 70.0), 1))

# Playtest fix (2026-12-14): the placed-kick meter fills more slowly for better kickers.
func test_kik_20_meter_speed_depends_on_kicking() -> void:
	assert_almost_eq(KickModel.meter_period_s(0.0), MatchConstants.KICK_METER_SWEEP_FASTEST_S, 0.0001)
	assert_almost_eq(KickModel.meter_period_s(100.0), MatchConstants.KICK_METER_SWEEP_SLOWEST_S, 0.0001)
	assert_gt(KickModel.meter_period_s(90.0), KickModel.meter_period_s(55.0), "a better kicker gets a slower meter")
	assert_gt(MatchConstants.KICK_METER_SWEEP_FASTEST_S, 0.6, "slower than the old 0.6 s fill for every kicker")
	var elapsed_s: float = 0.5
	assert_gt(KickModel.meter_value(elapsed_s, 20.0), KickModel.meter_value(elapsed_s, 90.0), "same hold, a weak kicker's meter is further along")
	assert_almost_eq(KickModel.meter_value(KickModel.meter_period_s(90.0) * 0.5, 90.0), 0.5, 0.0001)
