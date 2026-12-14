extends GutTest

# M6 integration (PRD 7.12-7.14): every referee fixture (each infraction, advantage gained and
# lost, each penalty option, marks and free kicks, scrum win/lose), plus the user-facing
# pieces the fixtures cannot see: the menu, the ADVANTAGE status, the MARK context action,
# the referee figure and the ruck offside lines, and that dev modes stay referee-free.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/referee/"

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

func _run_until(predicate: Callable, max_ticks: int) -> int:
	for tick: int in range(max_ticks):
		if predicate.call():
			return tick
		MatchFlowScenarioRunner.step(controller)
	return -1

func _apply(file_name: String) -> Dictionary:
	var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(FIXTURES + file_name)
	assert_true(MatchFlowScenarioRunner.apply(controller, fixture), file_name)
	return fixture

func test_inf_12_all_referee_fixtures_match_expected_results() -> void:
	var paths: Array[String] = MatchFlowScenarioRunner.fixture_paths(MatchConstants.REFEREE_SCENARIO_DIR)
	assert_gte(paths.size(), 40, "every infraction, advantage case, penalty option, mark and scrum result")
	var requirements: Dictionary = {}
	for path: String in paths:
		var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(path)
		assert_false(fixture.is_empty(), path)
		requirements[str(fixture["requirement"])] = true
		var snapshot: Dictionary = MatchFlowScenarioRunner.run_headless(controller, fixture)
		var problems: Array[String] = MatchFlowScenarioRunner.compare(fixture["expected"], snapshot)
		assert_eq(problems, [] as Array[String], "%s: %s | %s" % [str(fixture["id"]), str(snapshot["states"]), str(snapshot["lastEvent"])])
	var joined: String = " ".join(requirements.keys())
	for requirement: String in ["INF-01", "INF-02", "INF-03", "INF-04", "INF-05", "INF-10", "PEN-01", "PEN-02", "PEN-03", "SCM-03"]:
		assert_true(joined.contains(requirement), "a fixture covers %s" % requirement)

func test_pen_01_user_menu_opens_and_a_choice_restarts_play() -> void:
	_apply("ref-23-penalty-menu-pauses-clock.json")
	var menu: PenaltyMenu = scene.get_node("HUD/PenaltyMenu")
	assert_gte(_run_until(func() -> bool: return menu.visible, 240), 0, "the penalty menu opens for the user")
	assert_eq(menu.options, ["kick_at_goal", "kick_territory", "tap", "scrum"])
	var remaining: int = controller.match_flow.clock.remaining_ticks()
	for _tick: int in range(120):
		MatchFlowScenarioRunner.step(controller)
	assert_eq(controller.match_flow.clock.remaining_ticks(), remaining, "PEN-02: the clock waits for the decision")
	assert_true(menu.choose_index(2), "key 3 = TAP")
	assert_false(menu.visible, "the menu closes on a choice")
	assert_eq(controller.flow.state_machine.state, MatchStateMachine.TAP)

func test_inf_10_advantage_status_shows_and_clears() -> void:
	_apply("ref-10-knock-on-advantage-gained-play-on.json")
	var hud: MatchHud = scene.get_node("HUD/MatchHud")
	assert_gte(_run_until(func() -> bool: return controller.referee.has_advantage(), 60), 0)
	assert_eq(hud.status_text(), "ADVANTAGE HOME")
	assert_gte(_run_until(func() -> bool: return not controller.referee.has_advantage(), 360), 0)
	assert_eq(hud.status_text(), "", "advantage over clears the status line")

func test_pen_03_mark_is_the_context_action_for_one_second() -> void:
	_apply("ref-37-mark-not-called-play-on.json")
	assert_gte(_run_until(func() -> bool: return controller.match_flow.mark_available(), 240), 0)
	assert_eq(controller.flow.context_action(), TackleBreakdownFlow.ACTION_MARK)
	var window: int = _run_until(func() -> bool: return not controller.match_flow.mark_available(), 120)
	assert_almost_eq(float(window), float(SimTicks.from_seconds(MatchConstants.MARK_WINDOW_S)), 2.0, "MARK_WINDOW_S")
	assert_ne(controller.flow.context_action(), TackleBreakdownFlow.ACTION_MARK)

func test_inf_11_referee_signals_the_whistle_and_ruck_lines_are_published() -> void:
	_apply("ref-01-user-offside-contact-penalty.json")
	var referee_view: RefereeView = scene.get_node("Entities/Referee")
	assert_gte(_run_until(func() -> bool: return controller.flow.breakdown.active and not controller.referee.ruck_lines.is_empty(), 120), 0)
	var breakdown: BreakdownSystem = controller.flow.breakdown
	assert_almost_eq(float(controller.referee.ruck_lines["home"]), breakdown.tackled.position_m().x, 0.001, "home line at its hindmost breakdown player")
	assert_almost_eq(float(controller.referee.ruck_lines["away"]), breakdown.tackler.position_m().x, 0.001, "away line at its grounded tackler")
	assert_gte(_run_until(func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.PENALTY_AWARDED, 900), 0)
	referee_view._physics_process(1.0 / 60.0)
	assert_true(referee_view.visible, "the referee is on the pitch in a match")
	assert_true(referee_view.is_signalling(), "whistle and arm signal at the penalty")
	assert_eq(controller.referee.last_whistle["team"], "home")

func test_tch_07_scm_05_set_piece_counts_are_recorded() -> void:
	_apply("ref-08-scrum-lost-against-the-head.json")
	assert_gte(_run_until(func() -> bool: return controller.flow.state_machine.sub_state == "scrum_lost", 1200), 0)
	assert_eq(int(controller.match_flow.set_piece_stats["away"]["scrumsWon"]), 1)
	assert_eq(int(controller.match_flow.set_piece_stats["home"]["scrumsLost"]), 1)

func test_dev_modes_stay_referee_free() -> void:
	var fixture: Dictionary = BreakdownScenarioRunner.load_fixture(BreakdownScenarioRunner.fixture_paths()[0])
	_apply("ref-02-user-join-from-front-penalised.json")
	assert_true(controller.referee.enabled)
	assert_true(BreakdownScenarioRunner.apply(controller, fixture))
	assert_false(controller.match_flow.enabled)
	assert_false(controller.referee.enabled, "M4 breakdown fixtures run without the referee")
	assert_false(bool(controller.referee.resolve_tackle_fumble({"carrier": controller.players[0], "tackler": controller.players[20]}).get("fumbled", true)))
