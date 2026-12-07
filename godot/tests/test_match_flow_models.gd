extends GutTest

# M5 pure models: PRD 7.3 transition table, MAT-01..03 clock, 7.2 scoring and the shootout,
# TCH-04/05 lineouts, SCR-02 conversion spot and CPU goal kicks, FRM-01..06 formations.

const SM := preload("res://scripts/match/match_state_machine.gd")

func test_7_3_every_transition_in_the_table_is_accepted_and_all_others_rejected() -> void:
	var accepted: int = 0
	var rejected: int = 0
	for from_state: String in SM.ALL_STATES:
		for to_state: String in SM.ALL_STATES:
			var machine: MatchStateMachine = MatchStateMachine.new()
			machine.reset_to(from_state, 0)
			var events: Array = []
			machine.state_changed.connect(func(a: String, b: String, _s: String) -> void: events.append([a, b]))
			var expected: bool = (SM.TRANSITIONS.get(from_state, []) as Array).has(to_state)
			assert_eq(machine.transition(to_state, 5), expected, "%s -> %s" % [from_state, to_state])
			if expected:
				accepted += 1
				assert_eq(machine.state, to_state)
				assert_eq(events, [[from_state, to_state]])
			else:
				rejected += 1
				assert_eq(machine.state, from_state)
				assert_true(events.is_empty())
	assert_eq(accepted + rejected, SM.ALL_STATES.size() * SM.ALL_STATES.size())
	for state: String in SM.ALL_STATES:
		assert_true(SM.TRANSITIONS.has(state), "%s has an entry" % state)
		for target: String in SM.TRANSITIONS[state]:
			assert_true(SM.ALL_STATES.has(target), "%s is a known state" % target)

func test_mat_02_clock_runs_pauses_and_overruns_in_ticks() -> void:
	var clock: MatchClock = MatchClock.new()
	clock.configure(60.0)
	clock.tick()
	assert_eq(clock.elapsed_ticks, 0, "not running before the kickoff")
	clock.start_period(1, 60.0)
	for _index: int in range(600):
		clock.tick()
	assert_eq(clock.remaining_ticks(), 3000)
	clock.pause("kick_at_goal")
	for _index: int in range(300):
		clock.tick()
	assert_eq(clock.remaining_ticks(), 3000, "paused for kicks at goal")
	clock.resume("kick_at_goal")
	clock.jump_to_remaining(0.0)
	assert_true(clock.expired())
	for _index: int in range(599):
		clock.tick()
	assert_false(clock.overrun_exhausted(), "599 ticks of overrun")
	clock.tick()
	assert_true(clock.overrun_exhausted(), "OVERRUN_MAX_S = 10 s = 600 ticks")
	clock.start_period(3, MatchConstants.EXTRA_TIME_PERIOD_S)
	assert_true(clock.is_extra_time())
	assert_string_starts_with(clock.display_text(), "ET1 1:00")

func test_7_2_points_tallies_and_team_result_shape() -> void:
	var board: Scoreboard = Scoreboard.new()
	board.reset()
	board.add("home", Scoreboard.TYPE_TRY, 1)
	board.add("home", Scoreboard.TYPE_CONVERSION, 2)
	board.add("away", Scoreboard.TYPE_PENALTY_GOAL, 3)
	var last: Dictionary = board.add("away", Scoreboard.TYPE_DROP_GOAL, 4)
	assert_eq(board.points("home"), 7)
	assert_eq(board.points("away"), 6)
	assert_eq(last, {"team": "away", "type": "drop_goal", "points": 3, "home": 7, "away": 6, "tick": 4})
	assert_eq(board.team_result("home"), {"points": 7, "tries": 1, "conversions": 1, "penaltyGoals": 0, "dropGoals": 0})
	assert_eq(board.team_result("away"), {"points": 6, "tries": 0, "conversions": 0, "penaltyGoals": 1, "dropGoals": 1})
	assert_eq(board.leader(), "home")

func test_mat_04_shootout_three_each_then_sudden_death() -> void:
	var board: Scoreboard = Scoreboard.new()
	board.reset()
	for kick: Array in [["home", true], ["away", false], ["home", true], ["away", false]]:
		assert_eq(board.shootout_winner(), "")
		board.record_shootout_kick(kick[0], kick[1])
	assert_eq(board.shootout_winner(), "home", "2-0 with one kick each left: home cannot be caught")
	var level: Scoreboard = Scoreboard.new()
	level.reset()
	for index: int in range(3):
		level.record_shootout_kick("home", true)
		level.record_shootout_kick("away", true)
	assert_eq(level.shootout_winner(), "", "3-3 goes to sudden death")
	level.record_shootout_kick("home", true)
	assert_eq(level.shootout_winner(), "", "sudden death needs equal kicks")
	level.record_shootout_kick("away", false)
	assert_eq(level.shootout_winner(), "home")

func test_tch_04_hold_selects_front_middle_back_jumper() -> void:
	assert_eq(MatchFlow.jumper_for_hold(0.05), 0, "tap = front")
	assert_eq(MatchFlow.jumper_for_hold(MatchConstants.PASS_TAP_MAX_S), 0)
	assert_eq(MatchFlow.jumper_for_hold((MatchConstants.PASS_TAP_MAX_S + MatchConstants.PASS_HOLD_FULL_S) * 0.5), 1, "medium = middle")
	assert_eq(MatchFlow.jumper_for_hold(MatchConstants.PASS_HOLD_FULL_S), 2, "long = back")
	assert_eq(MatchFlow.jumper_for_hold(2.0), 2)

func test_tch_05_lineout_win_chances_and_strength_modifier() -> void:
	assert_almost_eq(MatchFlow.lineout_win_probability(0, 60.0, 60.0), 0.90, 0.0001)
	assert_almost_eq(MatchFlow.lineout_win_probability(1, 60.0, 60.0), 0.80, 0.0001)
	assert_almost_eq(MatchFlow.lineout_win_probability(2, 60.0, 60.0), 0.70, 0.0001)
	assert_gt(MatchFlow.lineout_win_probability(2, 90.0, 40.0), 0.70)
	assert_lt(MatchFlow.lineout_win_probability(2, 40.0, 90.0), 0.70)
	assert_eq(MatchFlow.lineout_win_probability(0, 100.0, 1.0), MatchConstants.LINEOUT_MAX_WIN_CHANCE)
	assert_eq(MatchFlow.lineout_win_probability(2, 1.0, 100.0), MatchConstants.LINEOUT_MIN_WIN_CHANCE)

func test_scr_02_conversion_spot_is_perpendicular_for_both_directions() -> void:
	for y: float in [3.0, 20.0, 35.0, 66.0]:
		var right: Vector2 = KickModel.conversion_spot(Vector2(100.0, y), 1, 12.0)
		assert_eq(right, Vector2(88.0, y))
		var left: Vector2 = KickModel.conversion_spot(Vector2(0.0, y), -1, 12.0)
		assert_eq(left, Vector2(12.0, y))

func test_scr_02_cpu_goal_probability_depends_on_kicking_distance_angle_difficulty() -> void:
	var base: float = KickModel.cpu_goal_probability(70.0, 22.0, 0.0, "normal")
	assert_gt(KickModel.cpu_goal_probability(90.0, 22.0, 0.0, "normal"), base)
	assert_lt(KickModel.cpu_goal_probability(70.0, 35.0, 0.0, "normal"), base)
	assert_lt(KickModel.cpu_goal_probability(70.0, 22.0, 40.0, "normal"), base)
	assert_gt(KickModel.cpu_goal_probability(70.0, 22.0, 0.0, "hard"), base)
	assert_lt(KickModel.cpu_goal_probability(70.0, 22.0, 0.0, "easy"), base)
	assert_between(KickModel.cpu_goal_probability(1.0, 80.0, 89.0, "easy"), MatchConstants.CPU_GOAL_MIN, MatchConstants.CPU_GOAL_MAX)

func test_frm_01_02_03_06_formations_onside_spacing_and_clamped() -> void:
	var center: Vector2 = Vector2(50.0, 35.0)
	for dir: int in [1, -1]:
		var kicking: Dictionary = FormationLoader.load_positions(MatchConstants.FORMATION_DIR.path_join("kickoff_kicking.json"), dir, center)
		var receiving: Dictionary = FormationLoader.load_positions(MatchConstants.FORMATION_DIR.path_join("kickoff_receiving.json"), -dir, center)
		assert_eq(kicking.size(), 15)
		assert_eq(receiving.size(), 15)
		for number: int in kicking:
			assert_lte(((kicking[number] as Vector2).x - center.x) * float(dir), 0.0, "FRM-01 kicker team behind the ball (#%d)" % number)
		for number: int in range(1, 9):
			assert_almost_eq(((receiving[number] as Vector2).x - center.x) * float(dir), 10.0, 0.001, "FRM-02 forwards 10 m back")
		for positions: Dictionary in [kicking, receiving]:
			for number: int in positions:
				var position: Vector2 = positions[number]
				assert_between(position.y, MatchConstants.TOP_TOUCHLINE_M, MatchConstants.BOTTOM_TOUCHLINE_M)
		for touch: Array in [[0.0, 1.0], [70.0, -1.0]]:
			var point: Vector2 = Vector2(40.0, float(touch[0]))
			var throwing: Dictionary = FormationLoader.load_positions(MatchConstants.FORMATION_DIR.path_join("lineout_throwing.json"), dir, point, float(touch[1]))
			var defending: Dictionary = FormationLoader.load_positions(MatchConstants.FORMATION_DIR.path_join("lineout_defending.json"), -dir, point, float(touch[1]))
			for jumper_index: int in range(MatchConstants.LINEOUT_JUMPER_POSITIONS.size()):
				var number: int = MatchConstants.LINEOUT_JUMPER_POSITIONS[jumper_index]
				assert_almost_eq(absf((throwing[number] as Vector2).y - point.y), MatchConstants.LINEOUT_JUMPER_DISTANCES_M[jumper_index], 0.001)
				assert_almost_eq(absf((throwing[number] as Vector2).x - (defending[number] as Vector2).x), MatchConstants.LINEOUT_TEAM_GAP_M, 0.001, "FRM-03 lines ~1 m apart")
			for number: int in [1, 3, 4, 5, 6, 7]:
				var distance_from_touch: float = absf((throwing[number] as Vector2).y - point.y)
				assert_between(distance_from_touch, 5.0, 15.0, "FRM-03 line between 5 and 15 m from touch")
