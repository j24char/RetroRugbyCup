extends GutTest

# M4 scene-integration tests: fixtures, TKL-04 ground states, REC flow, BRK-04 resolution,
# control, signals, determinism and the 200-sequence soak. Driven in fixed ticks.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/breakdown/"

var scene: Node2D
var controller: MatchController

func before_each() -> void:
	scene = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	controller = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)

func after_each() -> void:
	scene.queue_free()
	await get_tree().process_frame

func _fixture(fixture_id: String) -> Dictionary:
	return BreakdownScenarioRunner.load_fixture(FIXTURES + fixture_id + ".json")

func _apply(fixture_id: String) -> Dictionary:
	var fixture: Dictionary = _fixture(fixture_id)
	assert_true(BreakdownScenarioRunner.apply(controller, fixture), fixture_id)
	return fixture

func _step(ticks: int) -> void:
	BreakdownScenarioRunner.step_ticks(controller, ticks)

func _player(side: String, number: int) -> RugbyPlayer:
	var team: Team = controller.home_team if side == "home" else controller.away_team
	for player: RugbyPlayer in team.players:
		if player.player_definition.position_number == number:
			return player
	return null

func test_dev_05_all_breakdown_fixtures_match_expected_results() -> void:
	var paths: Array[String] = BreakdownScenarioRunner.fixture_paths()
	assert_gte(paths.size(), 25, "at least 25 breakdown scenarios")
	for path: String in paths:
		var fixture: Dictionary = BreakdownScenarioRunner.load_fixture(path)
		assert_false(fixture.is_empty(), path)
		var snapshot: Dictionary = BreakdownScenarioRunner.run_headless(controller, fixture)
		var problems: Array[String] = BreakdownScenarioRunner.compare(fixture["expected"], snapshot)
		assert_eq(problems, [] as Array[String], "%s: %s" % [str(fixture["id"]), JSON.stringify(snapshot)])

func test_tkl_04_05_success_grounds_both_places_ball_and_records_bp() -> void:
	for fixture_id: String in ["brk-right-01-nine-recovers-cpu", "brk-left-01-nine-recovers-cpu"]:
		_apply(fixture_id)
		var carrier: RugbyPlayer = _player("home", 12)
		var tackler: RugbyPlayer = _player("away", 7)
		_step(9)
		assert_eq(controller.flow.state_machine.state, MatchStateMachine.TACKLE_RESOLUTION)
		var carrier_at_contact: Vector2 = carrier.position_m()
		_step(1)
		var breakdown: BreakdownSystem = controller.flow.breakdown
		assert_true(breakdown.active, fixture_id)
		assert_eq(controller.flow.state_machine.state, MatchStateMachine.BREAKDOWN)
		assert_eq(carrier.state, PlayerStates.GROUNDED_TACKLED)
		assert_true(tackler.is_grounded)
		assert_eq(breakdown.model.bp_m, carrier_at_contact, "TKL-05 BP = tackle location")
		var expected_ball: Vector2 = carrier_at_contact - Vector2(float(carrier.attack_dir) * MatchConstants.BALL_PLACEMENT_OFFSET_M, 0.0)
		assert_eq(breakdown.ball_m(), expected_ball)
		assert_eq(controller.ball.state, MatchConstants.BALL_STATE_AT_BREAKDOWN)
		assert_almost_eq(PitchModel.px_to_m(controller.ball.global_position).distance_to(expected_ball), 0.0, 0.001)
		# Grounded players are excluded from passing candidates, pickup and counts.
		assert_true(bool(carrier.passing_candidate_data()["grounded"]))
		assert_false(carrier.can_handle_ball())
		assert_false(tackler.can_tackle())
		assert_eq(breakdown.count_bound("home") + breakdown.count_bound("away"), 0)
		assert_false(breakdown.can_join(carrier))
		# They stay down until recovery.
		var resolved_at: int = -1
		for tick: int in range(400):
			_step(1)
			if not breakdown.active:
				resolved_at = tick
				break
			assert_true(carrier.is_grounded and tackler.is_grounded, "both stay grounded until recovery")
			assert_eq(controller.ball.carrier, null)
		assert_gt(resolved_at, 0)
		assert_eq(carrier.state, PlayerStates.GETTING_UP, "REC-03 get up")
		_step(SimTicks.from_seconds(MatchConstants.GET_UP_S))
		assert_eq(carrier.state, PlayerStates.IDLE)
		assert_eq(controller.flow.state_machine.state, MatchStateMachine.OPEN_PLAY)

func test_rec_01_pick_up_flow_inactive_before_brk_min_and_out_of_range() -> void:
	var fixture: Dictionary = _fixture("brk-right-05-user-pickup")
	fixture["scriptedInputs"] = []
	assert_true(BreakdownScenarioRunner.apply(controller, fixture))
	_step(10)
	var breakdown: BreakdownSystem = controller.flow.breakdown
	assert_true(breakdown.active)
	var nine: RugbyPlayer = _player("home", 9)
	assert_ne(controller.controlled_player, nine, "control is not given to the recoverer")
	assert_false(breakdown.user_pickup_available(), "before BRK_MIN_S")
	assert_ne(controller.flow.a_action(), TackleBreakdownFlow.ACTION_PICK_UP)
	_step(BreakdownModel.min_ticks())
	assert_true(breakdown.recoverer_in_pickup_range())
	assert_true(breakdown.user_pickup_available())
	assert_eq(controller.flow.a_action(), TackleBreakdownFlow.ACTION_PICK_UP)
	nine.global_position += Vector2(MatchConstants.PX_PER_METER_X * 5.0, 0.0)
	assert_false(breakdown.user_pickup_available(), "out of range")
	nine.global_position -= Vector2(MatchConstants.PX_PER_METER_X * 5.0, 0.0)
	controller.input_source.emit_button("pass", true, controller.simulation_tick)
	_step(1)
	assert_false(breakdown.active)
	assert_eq(controller.ball.carrier, nine)
	assert_eq(controller.controlled_player, nine, "PICK UP switches control to the recoverer")

# Playtest 2026-12-16: PICK UP is on A, not B. B at the ruck does nothing, and a late A press
# after the 9 already has the ball passes instead of kicking it away.
func test_rec_01_pick_up_is_on_a_and_b_never_kicks_from_the_ruck() -> void:
	var fixture: Dictionary = _fixture("brk-right-05-user-pickup")
	fixture["scriptedInputs"] = []
	assert_true(BreakdownScenarioRunner.apply(controller, fixture))
	_step(10 + BreakdownModel.min_ticks())
	var breakdown: BreakdownSystem = controller.flow.breakdown
	var nine: RugbyPlayer = _player("home", 9)
	assert_true(breakdown.user_pickup_available())
	assert_ne(controller.flow.b_action(), TackleBreakdownFlow.ACTION_PICK_UP, "B is not PICK UP")
	assert_ne(controller.flow.b_action(), TackleBreakdownFlow.ACTION_KICK, "B cannot kick at the ruck")
	controller.input_source.emit_button("kick", true, controller.simulation_tick)
	_step(1)
	controller.input_source.emit_button("kick", false, controller.simulation_tick)
	_step(1)
	assert_true(breakdown.active, "B does not pick up")
	assert_eq(controller.ball.carrier, null, "B does not move the ball")
	controller.input_source.emit_button("pass", true, controller.simulation_tick)
	_step(1)
	controller.input_source.emit_button("pass", false, controller.simulation_tick)
	_step(1)
	assert_false(breakdown.active)
	assert_eq(controller.ball.carrier, nine, "A picks up; its release does not pass")
	assert_eq(controller.flow.a_action(), TackleBreakdownFlow.ACTION_PASS, "the next A press passes")
	assert_eq(controller.flow.b_action(), TackleBreakdownFlow.ACTION_KICK)

func test_rec_01_cpu_pickup_delay_is_within_range_after_arrival() -> void:
	for fixture_id: String in ["brk-right-01-nine-recovers-cpu", "brk-left-01-nine-recovers-cpu", "brk-08-equal-numbers-no-turnover"]:
		_apply(fixture_id)
		var breakdown: BreakdownSystem = controller.flow.breakdown
		var delay: int = -1
		var arrival: int = -1
		for _tick: int in range(600):
			_step(1)
			if breakdown.active:
				delay = breakdown.cpu_pickup_delay_ticks
				arrival = breakdown.recoverer_arrived_tick
			elif not breakdown.last_resolution.is_empty():
				break
		assert_between(delay, 30, 120, fixture_id)
		var resolved_tick: int = int(breakdown.last_resolution["tick"])
		assert_eq(resolved_tick, maxi(arrival + delay, breakdown.start_tick + BreakdownModel.min_ticks() - 1), fixture_id)

func test_rec_02_recoverer_unavailable_midrun_is_repicked_both_directions() -> void:
	for fixture_id: String in ["brk-right-04-recoverer-repicked-midrun", "brk-left-04-recoverer-repicked-midrun"]:
		_apply(fixture_id)
		_step(12)
		assert_eq(controller.flow.breakdown.recoverer, _player("home", 9), fixture_id)
		_step(30)
		assert_eq(controller.flow.breakdown.recoverer, _player("home", 10), fixture_id)
		assert_string_contains(controller.flow.breakdown.recoverer_reason, "re-picked")

func test_tkl_03_failed_tackler_stumbles_and_cannot_tackle() -> void:
	_apply("brk-15-tackle-roll-weak-rear-tackler")
	var tackler: RugbyPlayer = _player("away", 7)
	var carrier: RugbyPlayer = _player("home", 12)
	_step(10)
	assert_eq(controller.flow.last_tackle_event["outcome"], TackleSystem.OUTCOME_MISSED)
	assert_eq(tackler.state, PlayerStates.STUMBLING)
	assert_false(controller.flow.tackle_system.can_attempt(tackler, carrier, 100.0))
	_step(SimTicks.from_seconds(MatchConstants.TACKLER_STUMBLE_S) - 2)
	assert_eq(tackler.state, PlayerStates.STUMBLING)
	_step(2)
	assert_eq(tackler.state, PlayerStates.IDLE)

# INP-02 B on defence with nobody in reach: the player dives the way he runs, then gets up.
func test_inp_02_dive_without_a_carrier_in_reach_whiffs() -> void:
	_apply("brk-16-dive-tackles-carrier-in-range")
	controller.scripted_tackle.clear()
	var defender: RugbyPlayer = controller.controlled_player
	var carrier: RugbyPlayer = _player("home", 12)
	defender.global_position = carrier.global_position + Vector2(MatchConstants.PX_PER_METER_X * 8.0, 0.0)
	defender.velocity = Vector2(-MatchConstants.PX_PER_METER_X * 3.0, 0.0)
	var start_x: float = defender.global_position.x
	assert_eq(controller.flow.b_action(), TackleBreakdownFlow.ACTION_DIVE)
	controller.input_source.emit_button("kick", true, controller.simulation_tick)
	_step(1)
	assert_eq(defender.state, PlayerStates.TACKLING, "dives")
	assert_false(controller.flow.tackle_system.is_active(), "no tackle attempt out of reach")
	_step(SimTicks.from_seconds(MatchConstants.DIVE_DURATION_S) + 1)
	assert_eq(defender.state, PlayerStates.STUMBLING, "then gets up")
	assert_lt(defender.global_position.x, start_x, "dived in the direction he was running")
	_step(SimTicks.from_seconds(MatchConstants.TACKLER_STUMBLE_S) + 1)
	assert_eq(defender.state, PlayerStates.IDLE)

func test_brk_02_join_rules_and_bound_players_cannot_act() -> void:
	_apply("brk-right-01-nine-recovers-cpu")
	_step(10)
	var breakdown: BreakdownSystem = controller.flow.breakdown
	var flanker: RugbyPlayer = _player("home", 6)
	flanker.global_position = PitchModel.meters_to_px(breakdown.model.bp_m + Vector2(-2.0, 0.0))
	var far: RugbyPlayer = _player("home", 5)
	far.global_position = PitchModel.meters_to_px(breakdown.model.bp_m + Vector2(-3.2, 0.0))
	assert_false(breakdown.can_join(far), "outside the zone")
	assert_false(breakdown.can_join(breakdown.recoverer), "the 9 never joins")
	assert_true(breakdown.join(flanker))
	assert_true(flanker.is_bound())
	assert_false(flanker.can_tackle())
	assert_false(flanker.can_handle_ball())
	assert_false(PlayerStates.can_move(flanker.state))
	assert_true(bool(flanker.passing_candidate_data()["grounded"]))
	assert_false(breakdown.join(flanker), "cannot join twice")
	_step(1)
	assert_eq(breakdown.model.n_att, 1)

func test_brk_04_turnover_resolution_and_control_for_both_user_roles() -> void:
	var events: Array = []
	controller.flow.breakdown.ruck_resolved.connect(func(team: String, retained: bool) -> void: events.append(["ruck_resolved", team, retained]))
	controller.flow.breakdown.turnover_won.connect(func(team: String) -> void: events.append(["turnover_won", team]))
	_apply("brk-23-user-defends-turnover-control")
	var bound_snapshot: Array[RugbyPlayer] = []
	_step(11)
	bound_snapshot.append_array(controller.flow.breakdown.bound_players)
	assert_eq(bound_snapshot.size(), 2)
	_step(120)
	assert_eq(controller.team_in_possession, "away")
	assert_true(controller.ball.carrier in bound_snapshot, "nearest defending bound participant picks up")
	assert_eq(controller.controlled_player, controller.ball.carrier, "user now attacking controls the carrier")
	for player: RugbyPlayer in bound_snapshot:
		assert_false(player.is_bound(), "all bound players release")
	assert_true(_player("home", 12).state == PlayerStates.GETTING_UP or _player("home", 12).state == PlayerStates.IDLE)
	assert_eq(events, [["ruck_resolved", "home", false], ["turnover_won", "away"]])
	_apply("brk-24-user-attacks-turnover-control")
	_step(120)
	assert_eq(controller.team_in_possession, "away")
	assert_true(controller.is_defending)
	assert_eq(controller.controlled_player.team_side, "home")
	assert_false(controller.controlled_player.is_down_or_bound())

func test_ctl_01_control_after_tackle_and_defending_auto_switch() -> void:
	_apply("brk-25-control-after-attacking-tackle")
	_step(10)
	assert_eq(controller.controlled_player, _player("home", 13), "nearest standing unbound teammate that is not the 9")
	assert_ne(controller.controlled_player, controller.flow.breakdown.recoverer)
	_apply("brk-20-assisted-roll-away")
	assert_eq(controller.controlled_player, _player("away", 7))
	_step(10)
	assert_eq(controller.controlled_player.team_side, "away")
	assert_ne(controller.controlled_player, _player("away", 7), "the grounded tackler is not controlled")
	assert_false(controller.controlled_player.is_down_or_bound())

func test_ctl_01_switch_button_cycles_defenders() -> void:
	_apply("brk-20-assisted-roll-away")
	for number: int in [2, 3, 4]:
		_player("away", number).global_position = PitchModel.meters_to_px(Vector2(52.0 + float(number), 35.0))
	controller.flow.tackle_system.reset()
	controller.scripted_tackle.clear()
	var seen: Array[RugbyPlayer] = []
	for press: int in range(3):
		controller.input_source.emit_button("pass", true, controller.simulation_tick)
		_step(1)
		seen.append(controller.controlled_player)
	assert_eq(seen[0], _player("away", 2), "first press: nearest defender to the carrier other than the current")
	assert_eq(seen[1], _player("away", 3))
	assert_eq(seen[2], _player("away", 4))

func test_tkl_06_and_stat_signals_have_payloads() -> void:
	var received: Dictionary = {}
	var tackle: TackleSystem = controller.flow.tackle_system
	tackle.collision.connect(func(payload: Dictionary) -> void: received["collision"] = payload)
	tackle.fumble_check_requested.connect(func(payload: Dictionary) -> void: received["fumble"] = payload)
	tackle.tackle_made.connect(func(payload: Dictionary) -> void: received["made"] = payload)
	tackle.tackle_missed.connect(func(payload: Dictionary) -> void: received["missed"] = payload)
	_apply("brk-14-tackle-roll-strong-tackler")
	_step(10)
	assert_true(received.has("made"))
	for key: String in ["tackler_id", "carrier_id", "relative_velocity_mps", "heading_dot", "strength_diff", "tick"]:
		assert_true((received["collision"] as Dictionary).has(key), key)
	assert_eq(received["collision"]["tackler_id"], "away_07")
	assert_eq(received["fumble"]["carrier_id"], "home_12")
	assert_true((received["made"] as Dictionary).has("probability"))
	_apply("brk-15-tackle-roll-weak-rear-tackler")
	_step(10)
	assert_true(received.has("missed"))

func test_tkl_10_11_user_tackler_always_rolls_away_and_m6_data() -> void:
	var records: Array[Dictionary] = []
	controller.flow.breakdown.roll_away_recorded.connect(func(record: Dictionary) -> void: records.append(record))
	for fixture_id: String in ["brk-20-assisted-roll-away", "brk-21-user-tackler-rolls-automatically", "brk-22-user-tackler-rolls-without-input"]:
		_apply(fixture_id)
		var tackler: RugbyPlayer = _player("away", 7)
		_step(10)
		assert_true(controller.flow.breakdown.is_in_ruck_channel(tackler), fixture_id + ": lands in the channel")
		_step(SimTicks.from_seconds(MatchConstants.ROLL_AWAY_S))
		assert_true(tackler.is_grounded, "stays grounded while rolling")
	assert_eq(records.size(), 3)
	for record: Dictionary in records:
		assert_false(bool(record["in_channel"]), "INP-02 (2026-12-15): the user's tackler always rolls away")

func test_tkl_01_user_auto_tackle_at_very_short_range() -> void:
	_apply("brk-20-assisted-roll-away")
	controller.scripted_tackle.clear()
	var carrier: RugbyPlayer = _player("home", 12)
	var defender: RugbyPlayer = controller.controlled_player
	defender.global_position = carrier.global_position + Vector2(MatchConstants.PX_PER_METER_X * (MatchConstants.TACKLE_USER_AUTO_RADIUS_M - 0.1), 0.0)
	_step(1)
	assert_eq(defender.state, PlayerStates.TACKLING)
	assert_eq(controller.flow.state_machine.state, MatchStateMachine.TACKLE_RESOLUTION)

func test_determinism_same_seed_and_inputs_reproduce_identical_results() -> void:
	for fixture_id: String in ["brk-26-run-joiners-ai-tackler-hard", "brk-27-dev-defender-chases-and-tackles", "brk-17-dive-buffered-just-out-of-range"]:
		var runs: Array = []
		for _run: int in range(2):
			var snapshot: Dictionary = BreakdownScenarioRunner.run_headless(controller, _fixture(fixture_id))
			_step(30)
			runs.append([JSON.stringify(snapshot), controller.final_positions()])
		assert_eq(runs[0][0], runs[1][0], fixture_id)
		assert_eq(runs[0][1], runs[1][1], fixture_id + " positions")

func test_soak_200_seeded_sequences_never_stall_more_than_15_seconds() -> void:
	var source: RandomNumberGenerator = RandomNumberGenerator.new()
	source.seed = 2026
	var max_state_ticks: int = SimTicks.from_seconds(MatchConstants.BRK_SOAK_MAX_STATE_S)
	var outcomes: Dictionary = {}
	for sequence: int in range(MatchConstants.BRK_SOAK_SEQUENCES):
		var config: Dictionary = BreakdownScenarioRunner.build_test_config({
			"n_att": source.randi_range(0, 4),
			"n_def": source.randi_range(0, 4),
			"att_delay_s": source.randf_range(0.0, 2.0),
			"def_delay_s": source.randf_range(0.0, 2.0),
			"difficulty": ["easy", "normal", "hard"][source.randi_range(0, 2)],
			"attack_dir": [1, -1][source.randi_range(0, 1)],
			"block_flag": source.randf() < 0.5,
			"user_role": ["none", "attack", "defense"][source.randi_range(0, 2)],
			"assisted_roll_away": source.randf() < 0.5,
			"carrier_case": ["12", "9", "9_no_10"][source.randi_range(0, 2)],
			"joiner_mode": ["run", "instant"][source.randi_range(0, 1)],
			"seed": sequence + 1
		})
		config["autopilot"] = true
		assert_true(BreakdownScenarioRunner.apply(controller, config))
		var machine: MatchStateMachine = controller.flow.state_machine
		var resolved: bool = false
		var pickup_wait: int = source.randi_range(0, 90)
		for _tick: int in range(SimTicks.from_seconds(25.0)):
			# Simulated user: presses PICK UP some time after it becomes available.
			if controller.flow.a_action() == TackleBreakdownFlow.ACTION_PICK_UP:
				pickup_wait -= 1
				if pickup_wait < 0:
					controller.input_source.emit_button("pass", true, controller.simulation_tick)
			_step(1)
			if machine.ticks_in_state(controller.simulation_tick) > max_state_ticks:
				break
			if not controller.flow.breakdown.last_resolution.is_empty():
				resolved = true
				break
			if controller.ball.state == MatchConstants.BALL_STATE_DEAD:
				break
		assert_lte(machine.ticks_in_state(controller.simulation_tick), max_state_ticks, "sequence %d stalled in %s" % [sequence, machine.state])
		if not resolved and controller.ball.state != MatchConstants.BALL_STATE_DEAD:
			# A missed/evaded tackle can leave play open; the sequence must still not stall.
			# (A dead ball is a whistle event owned by M5 restarts.)
			assert_eq(machine.state, MatchStateMachine.OPEN_PLAY, "sequence %d" % sequence)
		var key: String = str(controller.flow.breakdown.last_resolution.get("turnover", "dead" if controller.ball.state == MatchConstants.BALL_STATE_DEAD else "open"))
		outcomes[key] = int(outcomes.get(key, 0)) + 1
	gut.p("Soak outcomes (turnover true / retained false / ball dead / open): %s" % str(outcomes))
	assert_true(outcomes.has("true") and outcomes.has("false"), "soak exercised both retention and turnovers")
