extends GutTest

# M6 pure rules: PRD 7.12 offside geometry, INF-04/05, INF-10 advantage, PEN-01 options and CPU
# choices, PEN-03 CPU mark probability, SCM-03 scrum probability, FRM-05 retreat, FRM-04 data.

func test_7_12_last_played_offside_position_by_attack_direction() -> void:
	assert_true(RefereeModel.in_offside_position("home", 52.0, 1, "home", 51.0), "home ahead of its last play (attacking right)")
	assert_false(RefereeModel.in_offside_position("home", 51.4, 1, "home", 51.0), "within OFFSIDE_TOLERANCE_M")
	assert_false(RefereeModel.in_offside_position("home", 49.0, 1, "home", 51.0), "behind the ball")
	assert_true(RefereeModel.in_offside_position("away", 48.0, -1, "away", 49.0), "away attacks left: lower x is ahead")
	assert_false(RefereeModel.in_offside_position("away", 60.0, -1, "home", 50.0), "only team-mates of the last player can be offside")

func test_inf_01_ruck_line_is_the_hindmost_foot_against_attack_direction() -> void:
	var xs: Array[float] = [50.0, 48.5, 51.0]
	assert_eq(RefereeModel.ruck_offside_line_x(xs, 1, 50.0), 48.5, "attacking right: smallest x is hindmost")
	assert_eq(RefereeModel.ruck_offside_line_x(xs, -1, 50.0), 51.0, "attacking left: largest x is hindmost")
	var none: Array[float] = []
	assert_eq(RefereeModel.ruck_offside_line_x(none, 1, 47.0), 47.0, "no participants: the line is at BP.x")
	assert_true(RefereeModel.is_beyond_line(49.1, 48.5, 1))
	assert_false(RefereeModel.is_beyond_line(48.9, 48.5, 1), "inside RUCK_OFFSIDE_TOLERANCE_M")
	assert_true(RefereeModel.is_beyond_line(50.4, 51.0, -1))
	assert_almost_eq(RefereeModel.metres_beyond_line(52.0, 50.0, -1), -2.0, 0.0001)

func test_inf_02_put_onside_when_a_runner_draws_level() -> void:
	assert_true(RefereeModel.put_onside_by_runner(60.0, 60.0, 1))
	assert_false(RefereeModel.put_onside_by_runner(60.0, 59.9, 1))
	assert_true(RefereeModel.put_onside_by_runner(40.0, 39.0, -1), "attacking left, the runner passes at lower x")

func test_inf_04_forward_pass_safeguard_uses_the_px_tolerance() -> void:
	var origin: Vector2 = Vector2(1000.0, 400.0)
	assert_true(RefereeModel.is_forward_pass(origin, origin + Vector2(MatchConstants.PASS_FORWARD_TOLERANCE_PX + 1.0, 40.0), 1))
	assert_false(RefereeModel.is_forward_pass(origin, origin + Vector2(MatchConstants.PASS_FORWARD_TOLERANCE_PX - 1.0, 40.0), 1))
	assert_true(RefereeModel.is_forward_pass(origin, origin - Vector2(MatchConstants.PASS_FORWARD_TOLERANCE_PX + 1.0, 0.0), -1))
	assert_eq(RefereeModel.award_for(RefereeModel.INF_FORWARD_PASS), RefereeModel.AWARD_SCRUM)
	assert_eq(RefereeModel.award_for(RefereeModel.INF_KNOCK_ON), RefereeModel.AWARD_SCRUM)
	for infraction: String in [RefereeModel.INF_RUCK_OFFSIDE, RefereeModel.INF_KICK_CHASE_OFFSIDE, RefereeModel.INF_NOT_ROLLING_AWAY]:
		assert_eq(RefereeModel.award_for(infraction), RefereeModel.AWARD_PENALTY, "INF-06: %s is a penalty" % infraction)

func test_inf_05_fumble_probability_and_biased_spill_direction() -> void:
	var base: float = RefereeModel.tackle_fumble_probability(0.0, 50.0)
	assert_almost_eq(base, MatchConstants.FUMBLE_TACKLE_BASE, 0.0001)
	assert_gt(RefereeModel.tackle_fumble_probability(30.0, 50.0), base, "a stronger tackler causes more fumbles")
	assert_lt(RefereeModel.tackle_fumble_probability(0.0, 90.0), base, "agile carriers fumble less")
	assert_eq(RefereeModel.tackle_fumble_probability(400.0, 1.0), MatchConstants.FUMBLE_TACKLE_MAX)
	assert_eq(RefereeModel.tackle_fumble_probability(-50.0, 100.0), MatchConstants.FUMBLE_TACKLE_MIN)
	for spread: float in [-1.0, -0.4, 0.0, 0.7, 1.0]:
		var direction: Vector2 = RefereeModel.fumble_spill_direction_m(Vector2(3.0, 0.0), spread)
		assert_gt(direction.x, 0.0, "spill stays biased along the impact (spread %.1f)" % spread)
		assert_almost_eq(direction.length(), 1.0, 0.0001)

func test_inf_10_advantage_needs_ten_metres_toward_the_opposition_line() -> void:
	assert_true(RefereeModel.advantage_gained(40.0, 50.0, 1))
	assert_false(RefereeModel.advantage_gained(40.0, 49.9, 1))
	assert_true(RefereeModel.advantage_gained(60.0, 50.0, -1))
	assert_false(RefereeModel.advantage_gained(60.0, 70.0, -1), "moving the wrong way never gains")

func test_pen_01_options_by_range_and_angle() -> void:
	var in_front: Array[String] = RefereeModel.available_options(false, 70.0, Vector2(78.0, 35.0), 1)
	assert_eq(in_front, [RefereeModel.OPTION_KICK_AT_GOAL, RefereeModel.OPTION_KICK_TERRITORY, RefereeModel.OPTION_TAP, RefereeModel.OPTION_SCRUM] as Array[String])
	var far: Array[String] = RefereeModel.available_options(false, 70.0, Vector2(30.0, 35.0), 1)
	assert_false(far.has(RefereeModel.OPTION_KICK_AT_GOAL), "beyond 30 + 0.3 x kicking")
	var wide: Array[String] = RefereeModel.available_options(false, 70.0, Vector2(97.0, 3.0), 1)
	assert_false(wide.has(RefereeModel.OPTION_KICK_AT_GOAL), "beyond 60 degrees")
	var free_kick: Array[String] = RefereeModel.available_options(true, 99.0, Vector2(78.0, 35.0), 1)
	assert_false(free_kick.has(RefereeModel.OPTION_KICK_AT_GOAL), "PEN-03: a free kick has no goal option")
	assert_eq(RefereeModel.option_label(RefereeModel.OPTION_KICK_TERRITORY, false), "KICK FOR TOUCH")
	assert_eq(RefereeModel.option_label(RefereeModel.OPTION_KICK_TERRITORY, true), "KICK")

func test_ai_11_cpu_penalty_choices() -> void:
	var all: Array[String] = [RefereeModel.OPTION_KICK_AT_GOAL, RefereeModel.OPTION_KICK_TERRITORY, RefereeModel.OPTION_TAP, RefereeModel.OPTION_SCRUM]
	assert_eq(RefereeModel.cpu_choice(all, 6.0, 0.9), RefereeModel.OPTION_TAP, "close to the try line: tap")
	assert_eq(RefereeModel.cpu_choice(all, 25.0, 0.8), RefereeModel.OPTION_KICK_AT_GOAL)
	assert_eq(RefereeModel.cpu_choice(all, 25.0, 0.3), RefereeModel.OPTION_KICK_TERRITORY, "unlikely goal: kick for touch")
	var no_goal: Array[String] = [RefereeModel.OPTION_KICK_TERRITORY, RefereeModel.OPTION_TAP, RefereeModel.OPTION_SCRUM]
	assert_eq(RefereeModel.cpu_choice(no_goal, 60.0, 0.9), RefereeModel.OPTION_KICK_TERRITORY)
	var target: Vector2 = MatchFlow.cpu_touch_target(Vector2(40.0, 30.0), 1, 70.0)
	assert_lt(target.y, MatchConstants.TOP_TOUCHLINE_M, "aims beyond the nearer touchline")
	assert_gt(target.x, 40.0, "and forward")
	assert_lte(Vector2(40.0, 30.0).distance_to(target), KickModel.max_range_m(70.0))

func test_pen_03_cpu_mark_probability_rises_with_difficulty() -> void:
	assert_lt(RefereeModel.cpu_mark_probability("easy"), RefereeModel.cpu_mark_probability("normal"))
	assert_lt(RefereeModel.cpu_mark_probability("normal"), RefereeModel.cpu_mark_probability("hard"))
	assert_eq(RefereeModel.cpu_mark_probability("unknown"), RefereeModel.cpu_mark_probability("normal"))

func test_scm_03_scrum_probability_and_pack_strength() -> void:
	assert_almost_eq(RefereeModel.scrum_win_probability(70.0, 70.0), 0.80, 0.0001)
	assert_almost_eq(RefereeModel.scrum_win_probability(80.0, 70.0), 0.85, 0.0001)
	assert_eq(RefereeModel.scrum_win_probability(100.0, 0.0), MatchConstants.SCRUM_MAX_WIN)
	assert_eq(RefereeModel.scrum_win_probability(0.0, 100.0), MatchConstants.SCRUM_MIN_WIN)
	var strengths: Array[float] = [80.0, 60.0]
	var fresh: Array[float] = [1.0, 1.0]
	var tired: Array[float] = [0.5, 1.0]
	assert_almost_eq(RefereeModel.pack_strength(strengths, fresh), 70.0, 0.0001)
	assert_almost_eq(RefereeModel.pack_strength(strengths, tired), 50.0, 0.0001, "stamina-adjusted")

func test_scm_frm_marks_clamp_and_penalty_retreat() -> void:
	assert_eq(RefereeModel.scrum_mark(Vector2(2.0, 1.0)), Vector2(5.0, 5.0), "5 m from the try line and touch")
	assert_eq(RefereeModel.scrum_mark(Vector2(99.0, 69.0)), Vector2(95.0, 65.0))
	assert_eq(RefereeModel.penalty_mark(Vector2(-3.0, 71.0)), Vector2(1.0, 69.0), "penalty marks stay in the field of play")
	assert_eq(RefereeModel.retreat_x(50.0, 1), 60.0, "FRM-05: 10 m toward the defenders' own try line")
	assert_eq(RefereeModel.retreat_x(95.0, 1), 100.0, "or to their try line if closer")
	assert_eq(RefereeModel.retreat_x(40.0, -1), 30.0)
	assert_almost_eq(RefereeModel.metres_to_opp_try_line(Vector2(94.0, 35.0), 1), 6.0, 0.0001)

func test_frm_04_scrum_formations_are_3_4_1_and_backs_5m_behind() -> void:
	var mark: Vector2 = Vector2(50.0, 35.0)
	for file_name: String in ["scrum_feeding.json", "scrum_defending.json"]:
		for dir: int in [1, -1]:
			var positions: Dictionary = FormationLoader.load_positions(MatchConstants.FORMATION_DIR.path_join(file_name), dir, mark)
			assert_eq(positions.size(), 15, file_name)
			var hindmost_pack: float = INF
			for number: int in range(1, 9):
				hindmost_pack = minf(hindmost_pack, float(dir) * (positions[number].x - mark.x))
			var front_row: int = 0
			for number: int in [1, 2, 3]:
				if is_equal_approx(float(dir) * (positions[number].x - mark.x), -0.9):
					front_row += 1
			assert_eq(front_row, 3, "%s: three front-rowers 0.9 m behind the mark" % file_name)
			for number: int in range(10, 16):
				var behind: float = float(dir) * (positions[number].x - mark.x)
				assert_lte(behind, hindmost_pack - MatchConstants.SCRUM_BACKLINE_M + 0.001, "%s: back %d holds the 5 m offside line" % [file_name, number])

func test_7_3_m6_transitions_are_in_the_table() -> void:
	var expected: Array[Array] = [
		[MatchStateMachine.OPEN_PLAY, MatchStateMachine.PENALTY_AWARDED],
		[MatchStateMachine.BREAKDOWN, MatchStateMachine.PENALTY_AWARDED],
		[MatchStateMachine.TACKLE_RESOLUTION, MatchStateMachine.SCRUM_SETUP],
		[MatchStateMachine.OPEN_PLAY, MatchStateMachine.MARK_CALLED],
		[MatchStateMachine.PENALTY_AWARDED, MatchStateMachine.PENALTY_OPTIONS],
		[MatchStateMachine.PENALTY_OPTIONS, MatchStateMachine.KICK_AT_GOAL],
		[MatchStateMachine.PENALTY_OPTIONS, MatchStateMachine.KICK_TERRITORY],
		[MatchStateMachine.PENALTY_OPTIONS, MatchStateMachine.TAP],
		[MatchStateMachine.PENALTY_OPTIONS, MatchStateMachine.SCRUM_SETUP],
		[MatchStateMachine.MARK_CALLED, MatchStateMachine.FREE_KICK_OPTIONS],
		[MatchStateMachine.FREE_KICK_OPTIONS, MatchStateMachine.TAP],
		[MatchStateMachine.SCRUM_SETUP, MatchStateMachine.SCRUM_RESOLUTION],
		[MatchStateMachine.SCRUM_RESOLUTION, MatchStateMachine.OPEN_PLAY],
		[MatchStateMachine.KICK_AT_GOAL, MatchStateMachine.PRE_KICKOFF_SETUP],
		[MatchStateMachine.KICK_AT_GOAL, MatchStateMachine.DROP_OUT_SETUP]
	]
	for pair: Array in expected:
		assert_true((MatchStateMachine.TRANSITIONS[pair[0]] as Array).has(pair[1]), "%s -> %s" % [pair[0], pair[1]])
	assert_false((MatchStateMachine.TRANSITIONS[MatchStateMachine.FREE_KICK_OPTIONS] as Array).has(MatchStateMachine.KICK_AT_GOAL), "PEN-03: no goal from a mark")
	assert_false((MatchStateMachine.TRANSITIONS[MatchStateMachine.SCRUM_SETUP] as Array).has(MatchStateMachine.OPEN_PLAY), "a scrum always resolves first")
