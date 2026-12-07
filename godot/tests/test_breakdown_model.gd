extends GutTest

# BRK-01/03/04/05/07 and TKL-10 geometry, all in fixed ticks.

func _model(block: bool = false) -> BreakdownModel:
	var model: BreakdownModel = BreakdownModel.new()
	model.block_recovery_when_outnumbered = block
	model.start(Vector2(50.0, 35.0), Vector2(49.4, 35.0), "home", "away", 1)
	return model

func _run(model: BreakdownModel, ticks: int, n_att: int, n_def: int) -> BreakdownModel.Event:
	var event: BreakdownModel.Event = BreakdownModel.Event.NONE
	for _index: int in range(ticks):
		event = model.step(n_att, n_def)
		if event != BreakdownModel.Event.NONE:
			return event
	return event

func test_brk_04_constants_are_exactly_90_and_36_ticks() -> void:
	assert_eq(BreakdownModel.turnover_hold_ticks_required(), 90)
	assert_eq(BreakdownModel.min_ticks(), 36)
	assert_eq(BreakdownModel.timeout_ticks(), 360)

func test_brk_04_89_ticks_outnumbered_does_not_turn_over_90_does() -> void:
	var model: BreakdownModel = _model()
	assert_eq(_run(model, 89, 1, 2), BreakdownModel.Event.NONE)
	assert_eq(model.turnover_hold_ticks, 89)
	assert_eq(model.step(1, 2), BreakdownModel.Event.TURNOVER)
	assert_eq(model.turnover_hold_ticks, 90)

func test_brk_04_dip_at_84_ticks_resets_and_needs_a_new_full_run() -> void:
	var model: BreakdownModel = _model()
	assert_eq(_run(model, 84, 0, 2), BreakdownModel.Event.NONE)
	assert_eq(model.step(2, 2), BreakdownModel.Event.NONE, "N_def <= N_att at 1.4 s")
	assert_eq(model.turnover_hold_ticks, 0)
	assert_eq(_run(model, 89, 1, 3), BreakdownModel.Event.NONE, "89 more ticks are not enough")
	assert_eq(model.step(1, 3), BreakdownModel.Event.TURNOVER)

func test_brk_04_fluctuating_counts_never_accumulate_across_resets() -> void:
	var model: BreakdownModel = _model()
	for _cycle: int in range(10):
		assert_eq(_run(model, 80, 1, 2), BreakdownModel.Event.NONE)
		assert_eq(model.step(1, 1), BreakdownModel.Event.NONE)
		assert_eq(model.turnover_hold_ticks, 0)

func test_brk_05_pickup_allowed_after_36_ticks_and_flag_behaviour() -> void:
	var model: BreakdownModel = _model(false)
	_run(model, 35, 0, 0)
	assert_false(model.pickup_allowed(), "35 ticks")
	model.step(0, 0)
	assert_true(model.pickup_allowed(), "36 ticks")
	var permissive: BreakdownModel = _model(false)
	_run(permissive, 60, 1, 2)
	assert_true(permissive.pickup_allowed(), "flag false: outnumbered pickup allowed at tick 60")
	var strict: BreakdownModel = _model(true)
	_run(strict, 60, 1, 2)
	assert_false(strict.pickup_allowed(), "flag true: blocked while outnumbered")
	assert_eq(_run(strict, 30, 1, 2), BreakdownModel.Event.TURNOVER, "turnover fires at tick 90")
	assert_eq(strict.elapsed_ticks, 90)

func test_brk_07_timeout_after_6s_without_participants() -> void:
	var model: BreakdownModel = _model()
	assert_eq(_run(model, 359, 0, 0), BreakdownModel.Event.NONE)
	assert_eq(model.step(0, 0), BreakdownModel.Event.TIMEOUT)
	var joined: BreakdownModel = _model()
	assert_eq(_run(joined, 400, 1, 1), BreakdownModel.Event.NONE, "participants prevent the timeout")

func test_brk_01_zone_is_a_meter_circle_and_an_ellipse_in_pixels() -> void:
	var bp: Vector2 = Vector2(50.0, 35.0)
	var bp_px: Vector2 = PitchModel.meters_to_px(bp)
	var inside_y_px: Vector2 = bp_px + Vector2(0.0, AxisHelpers.m_to_px_y(2.9))
	var outside_x_px: Vector2 = bp_px + Vector2(MatchConstants.PX_PER_METER_X * 3.1, 0.0)
	assert_true(RuckGeometry.in_breakdown_zone(PitchModel.px_to_m(inside_y_px), bp), "2.9 m along y is inside")
	assert_false(RuckGeometry.in_breakdown_zone(PitchModel.px_to_m(outside_x_px), bp), "3.1 m along x is outside")
	var radii: Vector2 = RuckGeometry.zone_radii_px()
	assert_ne(radii.x, radii.y, "the zone is an ellipse on screen")
	assert_almost_eq(radii.x, 3.0 * MatchConstants.PX_PER_METER_X, 0.001)
	assert_almost_eq(radii.y, AxisHelpers.m_to_px_y(3.0), 0.001)

func test_tkl_10_ruck_channel_for_both_attack_directions() -> void:
	var ball: Vector2 = Vector2(50.0, 35.0)
	assert_true(RuckGeometry.in_ruck_channel(Vector2(48.0, 35.5), ball, 1), "behind the ball attacking right")
	assert_false(RuckGeometry.in_ruck_channel(Vector2(53.0, 35.0), ball, 1), "ahead of the ball attacking right")
	assert_false(RuckGeometry.in_ruck_channel(Vector2(48.0, 36.2), ball, 1), "outside the 2 m width")
	assert_true(RuckGeometry.in_ruck_channel(Vector2(52.0, 34.5), ball, -1), "behind the ball attacking left")
	assert_false(RuckGeometry.in_ruck_channel(Vector2(47.0, 35.0), ball, -1), "ahead of the ball attacking left")
	assert_eq(RuckGeometry.ball_placement_m(Vector2(50.0, 35.0), 1), Vector2(50.0 - MatchConstants.BALL_PLACEMENT_OFFSET_M, 35.0))
	assert_eq(RuckGeometry.ball_placement_m(Vector2(50.0, 35.0), -1), Vector2(50.0 + MatchConstants.BALL_PLACEMENT_OFFSET_M, 35.0))
