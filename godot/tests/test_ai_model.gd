extends GutTest

# M7 AIModel (PRD 9, AI-01..12): pure geometry and decision helpers.

func test_ai_04_open_side_is_the_wider_side() -> void:
	assert_eq(AIModel.open_side(10.0), 1.0, "ball near the top touchline: open side is +y")
	assert_eq(AIModel.open_side(60.0), -1.0, "ball near the bottom touchline: open side is -y")

func test_ai_04_open_and_blind_wings_flip_with_direction() -> void:
	# Attacking +x with the ball at the bottom: open side is -y (the left wing, 11).
	assert_eq(AIModel.open_wing(1, 60.0), 11)
	assert_eq(AIModel.blind_wing(1, 60.0), 14)
	# Attacking -x the left wing is on +y.
	assert_eq(AIModel.open_wing(-1, 60.0), 14)
	assert_eq(AIModel.open_wing(-1, 10.0), 11)

func test_ai_04_echelon_slots_are_behind_and_step_out() -> void:
	var base: Vector2 = Vector2(50.0, 30.0)
	var previous: Vector2 = base
	for index: int in range(4):
		var slot: Vector2 = AIModel.echelon_slot(base, 1, index, 1.0)
		assert_lt(slot.x, base.x, "slot %d behind the ball (AI-01)" % index)
		assert_gt(slot.y, previous.y, "slot %d further out to the open side" % index)
		assert_lt(slot.x, previous.x + 0.001, "deeper each step")
		previous = slot
	var mirrored: Vector2 = AIModel.echelon_slot(base, -1, 0, -1.0)
	assert_gt(mirrored.x, base.x, "attacking -x: behind means larger x")
	assert_lt(mirrored.y, base.y)

func test_ai_06_pod_slots_trail_the_ball() -> void:
	for pod: int in range(3):
		for member: int in range(3):
			var slot: Vector2 = AIModel.pod_slot(Vector2(40.0, 35.0), 1, pod, member, 1.0)
			assert_true(AIModel.is_behind(slot.x, 40.0, 1), "pod %d member %d onside" % [pod, member])

func test_ai_01_is_behind_uses_attack_direction() -> void:
	assert_true(AIModel.is_behind(45.0, 50.0, 1))
	assert_false(AIModel.is_behind(55.0, 50.0, 1))
	assert_true(AIModel.is_behind(55.0, 50.0, -1))
	assert_true(AIModel.is_behind(50.4, 50.0, 1, 0.5), "within tolerance")

func test_ai_07_inside_shoulder_is_toward_the_centre() -> void:
	assert_gt(AIModel.inside_shoulder_y(10.0), 10.0)
	assert_lt(AIModel.inside_shoulder_y(60.0), 60.0)

func test_ai_07_defensive_line_sits_on_the_defenders_side() -> void:
	# Defenders attacking -x defend the +x end: their line is at larger x than the ball.
	assert_almost_eq(AIModel.defensive_line_x(50.0, -1, 5.0), 55.0, 0.001)
	assert_almost_eq(AIModel.defensive_line_x(50.0, 1, 5.0), 45.0, 0.001)

func test_ai_07_line_speed_closes_to_the_minimum_gap() -> void:
	var gap: float = MatchConstants.AI_DEF_LINE_GAP_M
	gap = AIModel.advance_gap(gap, 1.0)
	assert_almost_eq(gap, MatchConstants.AI_DEF_LINE_GAP_M - MatchConstants.AI_DEF_LINE_SPEED_MPS, 0.001)
	for _step: int in range(20):
		gap = AIModel.advance_gap(gap, 1.0)
	assert_almost_eq(gap, MatchConstants.AI_DEF_LINE_MIN_GAP_M, 0.001)

func test_ai_07_pairing_by_order_across_the_pitch() -> void:
	var defenders: Array[float] = [60.0, 10.0, 35.0]
	var attackers: Array[float] = [12.0, 58.0, 33.0]
	var pairs: Array[int] = AIModel.pair_by_y(defenders, attackers)
	assert_eq(pairs, [1, 0, 2] as Array[int], "each defender marks the attacker in the same channel")
	var none: Array[int] = AIModel.pair_by_y(defenders, [] as Array[float])
	assert_eq(none, [-1, -1, -1] as Array[int])

func test_move_toward_sprints_only_when_urgent() -> void:
	var far: Dictionary = AIModel.move_toward(Vector2.ZERO, Vector2(20.0, 0.0), false)
	assert_lt(float(far["magnitude"]), MatchConstants.PLAYER_SPRINT_THRESHOLD, "positioning cruises below the sprint threshold")
	var urgent: Dictionary = AIModel.move_toward(Vector2.ZERO, Vector2(20.0, 0.0), true)
	assert_eq(float(urgent["magnitude"]), 1.0)
	var close: Dictionary = AIModel.move_toward(Vector2.ZERO, Vector2(2.0, 0.0), false)
	assert_eq(float(close["magnitude"]), MatchConstants.AI_JOG_MAGNITUDE)
	var there: Dictionary = AIModel.move_toward(Vector2.ZERO, Vector2(0.3, 0.0), true)
	assert_eq(float(there["magnitude"]), 0.0, "inside the arrive slack")

func test_ai_10_intercept_leads_a_moving_carrier() -> void:
	var point: Vector2 = AIModel.intercept_point(Vector2(0.0, 0.0), Vector2(10.0, 0.0), Vector2(0.0, 5.0), 8.0)
	assert_gt(point.y, 0.0, "aims ahead of the carrier's run")
	assert_lte(point.y, 5.0 * MatchConstants.AI_INTERCEPT_MAX_S + 0.001, "lead is capped")
	assert_eq(AIModel.intercept_point(Vector2.ZERO, Vector2(3.0, 0.0), Vector2.ZERO, 8.0), Vector2(3.0, 0.0))

func test_ai_11_carrier_runs_forward_and_away_from_touch() -> void:
	var straight: Vector2 = AIModel.carrier_direction(Vector2(50.0, 35.0), 1, null)
	assert_almost_eq(straight.x, 1.0, 0.001)
	var near_top: Vector2 = AIModel.carrier_direction(Vector2(50.0, 2.0), -1, null)
	assert_lt(near_top.x, 0.0, "still attacking -x")
	assert_gt(near_top.y, 0.0, "steers away from the top touchline")
	var evade: Vector2 = AIModel.carrier_direction(Vector2(50.0, 35.0), 1, Vector2(53.0, 34.0))
	assert_gt(evade.y, 0.0, "steps away from the defender ahead")

func test_ai_11_finishing_curves_to_the_posts() -> void:
	var direction: Vector2 = AIModel.finishing_direction(Vector2(90.0, 10.0), 1)
	assert_gt(direction.x, 0.0, "never runs backward")
	assert_gt(direction.y, 0.0, "toward the posts")

func test_ai_05_receiver_choice_is_behind_and_prefers_flat_space() -> void:
	var carrier: Vector2 = Vector2(50.0, 35.0)
	var candidates: Array[Dictionary] = [
		{"index": 0, "position_m": Vector2(55.0, 40.0), "space_m": 20.0},  # forward: illegal
		{"index": 1, "position_m": Vector2(47.0, 43.0), "space_m": 8.0},   # flat, space
		{"index": 2, "position_m": Vector2(38.0, 40.0), "space_m": 20.0},  # too deep
		{"index": 3, "position_m": Vector2(49.0, 36.0), "space_m": 9.0}    # too close
	]
	assert_eq(AIModel.choose_receiver(carrier, 1, candidates), 1)
	var only_forward: Array[Dictionary] = [candidates[0]]
	assert_eq(AIModel.choose_receiver(carrier, 1, only_forward), -1)

func test_ai_11_clearance_kick_and_drop_goal_windows() -> void:
	assert_true(AIModel.should_clearance_kick(10.0, 2.0), "deep and pressured: clear")
	assert_false(AIModel.should_clearance_kick(70.0, 2.0), "in the opposition half: keep ball")
	assert_true(AIModel.drop_goal_position_ok(Vector2(80.0, 35.0), 1))
	assert_false(AIModel.drop_goal_position_ok(Vector2(40.0, 35.0), 1), "out of range")
	assert_false(AIModel.drop_goal_position_ok(Vector2(80.0, 2.0), 1), "angle too wide")

func test_ai_12_difficulty_scales_commitment_and_reaction() -> void:
	assert_lt(AIModel.ruck_commitment("easy"), AIModel.ruck_commitment("normal"))
	assert_lt(AIModel.ruck_commitment("normal"), AIModel.ruck_commitment("hard"))
	assert_gt(AIModel.tackle_reaction_ticks("easy"), AIModel.tackle_reaction_ticks("normal"))
	assert_gt(AIModel.tackle_reaction_ticks("normal"), AIModel.tackle_reaction_ticks("hard"))
