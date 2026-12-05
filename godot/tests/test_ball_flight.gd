extends GutTest

func test_kik_01_02_shadow_is_linear_and_height_is_parabolic() -> void:
	var flight: BallFlight = BallFlight.new()
	assert_true(flight.start_flight(Vector2(10.0, 20.0), Vector2(110.0, 220.0), 1.2, 2.0))
	assert_eq(flight.step(0.5), [])
	assert_eq(flight.position_px, Vector2(35.0, 70.0))
	assert_almost_eq(flight.height_m, 0.9, 0.0001)
	assert_eq(flight.step(0.5), [])
	assert_eq(flight.position_px, Vector2(60.0, 120.0))
	assert_almost_eq(flight.height_m, 1.2, 0.0001)
	assert_eq(flight.step(1.0), ["landed"])
	assert_eq(flight.position_px, Vector2(110.0, 220.0))
	assert_almost_eq(flight.height_m, 0.0, 0.0001)
	assert_eq(flight.flight_position_at(0.25), Vector2(35.0, 70.0))
	assert_eq(flight.flight_height_at(0.0), 0.0)
	assert_eq(flight.flight_height_at(1.0), 0.0)
	assert_almost_eq(flight.flight_height_at(0.5), 1.2, 0.0001)

func test_kik_04_bounces_decay_and_ball_rolls_to_a_stop() -> void:
	var flight: BallFlight = BallFlight.new()
	flight.start_flight(Vector2.ZERO, Vector2(100.0, 0.0), 1.0, 0.25)
	assert_eq(flight.step(0.25), ["landed"])
	var post_landing_events: Array[String] = flight.step(20.0)
	var bounce_count: int = 0
	for event: String in post_landing_events:
		if event == "bounced":
			bounce_count += 1
	assert_eq(bounce_count, MatchConstants.BALL_BOUNCE_COUNT)
	assert_true(post_landing_events.has("stopped"))
	assert_eq(flight.stage, BallFlight.Stage.STOPPED)
	assert_eq(flight.velocity_px_s, Vector2.ZERO)
	assert_eq(flight.height_m, 0.0)

func test_pas_04_flight_duration_increases_for_longer_and_slower_passes() -> void:
	var short_distance_s: float = PassingSystem.flight_duration_s(120.0, 5.0, 70.0)
	var long_distance_s: float = PassingSystem.flight_duration_s(720.0, 30.0, 70.0)
	var slower_passer_s: float = PassingSystem.flight_duration_s(720.0, 30.0, 30.0)
	assert_gt(long_distance_s, short_distance_s)
	assert_gt(slower_passer_s, long_distance_s)

