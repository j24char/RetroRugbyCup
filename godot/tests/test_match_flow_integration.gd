extends GutTest

# M5 integration: all match-flow fixtures, clock pause at conversions, set-piece setup cap,
# bridge events and MatchResult shape, the BRK-07 soft-lock guard, and a short restart soak.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/match_flow/"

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

func _run_until(state: String, max_ticks: int) -> int:
	for tick: int in range(max_ticks):
		if controller.flow.state_machine.state == state:
			return tick
		MatchFlowScenarioRunner.step(controller)
	return -1

func test_dev_05_all_match_flow_fixtures_match_expected_results() -> void:
	var paths: Array[String] = MatchFlowScenarioRunner.fixture_paths()
	assert_gte(paths.size(), 25, "at least 25 match-flow scenarios")
	for path: String in paths:
		var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(path)
		assert_false(fixture.is_empty(), path)
		var snapshot: Dictionary = MatchFlowScenarioRunner.run_headless(controller, fixture)
		var problems: Array[String] = MatchFlowScenarioRunner.compare(fixture["expected"], snapshot)
		assert_eq(problems, [] as Array[String], "%s: %s | %s" % [str(fixture["id"]), str(snapshot["states"]), str(snapshot["lastEvent"])])

func test_mat_02_scr_02_clock_is_frozen_while_the_user_lines_up_a_conversion() -> void:
	var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(FIXTURES + "mf-07-user-conversion-no-skip-clock-paused.json")
	assert_true(MatchFlowScenarioRunner.apply(controller, fixture))
	assert_gte(_run_until(MatchStateMachine.CONVERSION, 600), 0)
	var frozen: int = controller.match_flow.clock.remaining_ticks()
	for _tick: int in range(300):
		MatchFlowScenarioRunner.step(controller)
	assert_eq(controller.flow.state_machine.state, MatchStateMachine.CONVERSION, "no skip: still waiting for the user")
	assert_eq(controller.match_flow.clock.remaining_ticks(), frozen)
	assert_true(controller.kick_mode_a_aiming, "the meter is running for the user")
	var kicker: RugbyPlayer = controller.controlled_player
	var grounding: Vector2 = controller.match_flow.pending["grounding"]
	assert_almost_eq(kicker.position_m().y, grounding.y, 0.01, "conversion on the perpendicular through the grounding point")
	assert_almost_eq(kicker.position_m().x, grounding.x - MatchConstants.KICK_CONV_DEFAULT_D_M, 0.01)

func test_frm_07_setup_is_capped_and_players_snap() -> void:
	var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(FIXTURES + "mf-02-user-must-kick-kickoff.json")
	assert_true(MatchFlowScenarioRunner.apply(controller, fixture))
	assert_eq(_run_until(MatchStateMachine.PRE_KICKOFF_SETUP, 5), 1)
	var ticks: int = 0
	while not bool(controller.match_flow.pending.get("ready", false)) and ticks < 400:
		MatchFlowScenarioRunner.step(controller)
		ticks += 1
	assert_lte(ticks, SimTicks.from_seconds(MatchConstants.SETUP_MAX_S) + 1, "SETUP_MAX_S cap")
	for player: RugbyPlayer in controller.match_flow.setup_targets:
		assert_almost_eq(player.global_position.distance_to(controller.match_flow.setup_targets[player]), 0.0, 0.5)
	assert_eq(controller.ball.carrier, controller.match_flow.primary_kicker("home"))

func test_bridge_events_and_match_result_schema_shape() -> void:
	var envelopes: Array[Dictionary] = []
	var bridge: BridgeAPI = scene.get_node("BridgeAPI")
	bridge.envelope_received.connect(func(envelope: Dictionary) -> void: envelopes.append(envelope))
	for fixture_id: String in ["mf-04-try-right-and-conversion", "mf-23-half-time-switch-ends-away-kicks-off", "mf-24-full-time-regulation-result"]:
		MatchFlowScenarioRunner.run_headless(controller, MatchFlowScenarioRunner.load_fixture(FIXTURES + fixture_id + ".json"))
	var types: Array[String] = []
	for envelope: Dictionary in envelopes:
		types.append(str(envelope["type"]))
	assert_true(types.has("match.score"))
	assert_true(types.has("match.half_time"))
	assert_true(types.has("match.full_time"))
	var result: Dictionary = envelopes[types.rfind("match.full_time")]["payload"]
	for key: String in ["home", "away", "winner", "decidedBy", "playerStats", "teamStats", "squadUpdates"]:
		assert_true(result.has(key), key)
	for team: String in ["home", "away"]:
		assert_eq((result[team] as Dictionary).keys().size(), 5)
		for field: String in ["points", "tries", "conversions", "penaltyGoals", "dropGoals"]:
			assert_eq(typeof(result[team][field]), TYPE_INT, field)
	assert_true(["home", "away", "draw"].has(str(result["winner"])))
	assert_true(["regulation", "extra_time", "kick_shootout"].has(str(result["decidedBy"])))
	var score_event: Dictionary = envelopes[types.find("match.score")]["payload"]
	assert_eq(score_event["type"], "try")
	assert_eq(score_event["points"], 5)

func test_brk_07_followup_user_never_pressing_pick_up_does_not_soft_lock() -> void:
	var fixture: Dictionary = BreakdownScenarioRunner.load_fixture("res://tests/scenarios/breakdown/brk-right-05-user-pickup.json")
	fixture["scriptedInputs"] = []
	fixture["joiners"] = [{"team": "attack", "positionNumber": 4, "atS": 0.0, "mode": "instant"}, {"team": "defense", "positionNumber": 6, "atS": 0.0, "mode": "instant"}]
	assert_true(BreakdownScenarioRunner.apply(controller, fixture))
	var breakdown: BreakdownSystem = controller.flow.breakdown
	var available_from: int = -1
	for tick: int in range(1200):
		BreakdownScenarioRunner.step_ticks(controller, 1)
		if available_from < 0 and breakdown.active and breakdown.user_pickup_available():
			available_from = controller.simulation_tick - 1  # the tick that just ran
		if not breakdown.active and not breakdown.last_resolution.is_empty():
			break
	assert_gt(available_from, 0)
	assert_false(breakdown.last_resolution.is_empty(), "the breakdown resolved without a press")
	assert_true(bool(breakdown.last_resolution["retained"]))
	# Picked up on the 360th consecutive tick with PICK UP available.
	assert_eq(int(breakdown.last_resolution["tick"]) - available_from, SimTicks.from_seconds(MatchConstants.BRK_USER_AUTO_PICKUP_S) - 1)

func test_m5_restart_soak_subset_reaches_full_time_without_stalls() -> void:
	var summary: Dictionary = MatchFlowSoak.run(controller, 4, 500, 30.0)
	gut.p("M5 soak subset: %s" % JSON.stringify(summary))
	assert_eq(int(summary["failures"]), 0, str(summary["failureDetails"]))
	assert_eq(int(summary["matches"]), 4)
