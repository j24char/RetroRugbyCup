extends GutTest

# M7 integration: the injury / substitution fixtures, the subs menu and HUD button, the AI in a
# real match (both teams, never the user's player), and a short CPU-vs-CPU soak subset (the
# 30-match exit soak is scripts/tools/run_ai_soak.gd).

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/injury/"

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

func test_inj_07_all_injury_fixtures_match_expected_results() -> void:
	var paths: Array[String] = MatchFlowScenarioRunner.fixture_paths(MatchConstants.INJURY_SCENARIO_DIR)
	assert_gte(paths.size(), 11)
	var requirements: String = ""
	for path: String in paths:
		var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(path)
		requirements += " " + str(fixture["requirement"])
		var snapshot: Dictionary = MatchFlowScenarioRunner.run_headless(controller, fixture)
		var problems: Array[String] = MatchFlowScenarioRunner.compare(fixture["expected"], snapshot)
		assert_eq(problems, [] as Array[String], "%s: %s | %s" % [str(fixture["id"]), str(snapshot["states"]), str(snapshot["lastEvent"])])
	for requirement: String in ["INJ-02", "INJ-03", "INJ-04", "INJ-05", "INJ-06", "SUB-01", "SUB-02", "SUB-03", "FAT-02", "FAT-04"]:
		assert_true(requirements.contains(requirement), "a fixture covers %s" % requirement)

func test_sub_02_menu_opens_on_injury_and_the_user_swaps_from_it() -> void:
	MatchFlowScenarioRunner.apply(controller, MatchFlowScenarioRunner.load_fixture(FIXTURES + "inj-03-menu-pauses-match.json"))
	var menu: SubsMenu = scene.get_node("HUD/SubsMenu")
	var flow: MatchFlow = controller.match_flow
	assert_gte(_run_until(func() -> bool: return menu.is_open(), 300), 0, "the required menu opens at the whistle")
	assert_true(flow.sub_menu_required)
	assert_true(flow.clock.is_paused())
	var injured: RugbyPlayer = flow.player_by_number("home", 6)
	var state: String = flow.sm().state
	for _tick: int in range(60):
		MatchFlowScenarioRunner.step(controller)
	assert_eq(flow.sm().state, state, "the match waits while the menu is open")
	menu.select_player(injured)
	var reserve: PlayerDefinition = flow.squad.available_reserves("home")[1]
	assert_true(menu.choose_reserve(reserve))
	assert_eq(injured.player_definition, reserve)
	flow.close_sub_menu()
	assert_false(menu.is_open())
	assert_false(flow.clock.pause_reasons.has("sub_menu"))
	assert_gte(_run_until(func() -> bool: return flow.sm().state == MatchStateMachine.LINEOUT_SETUP, 300), 0, "play resumes")

func test_inj_04_closing_the_menu_without_a_choice_still_replaces_the_injured() -> void:
	MatchFlowScenarioRunner.apply(controller, MatchFlowScenarioRunner.load_fixture(FIXTURES + "inj-03-menu-pauses-match.json"))
	var flow: MatchFlow = controller.match_flow
	assert_gte(_run_until(func() -> bool: return flow.sub_menu_open, 300), 0)
	flow.close_sub_menu()
	var six: RugbyPlayer = flow.player_by_number("home", 6)
	assert_false(six.is_injured, "an injured player cannot stay on")
	assert_eq(int(flow.squad.subs_used["home"]), 1)

func test_sub_02_hud_button_only_at_stoppages() -> void:
	MatchFlowScenarioRunner.apply(controller, MatchFlowScenarioRunner.load_fixture(FIXTURES + "inj-06-tactical-sub-cannot-return.json"))
	var menu: SubsMenu = scene.get_node("HUD/SubsMenu")
	var flow: MatchFlow = controller.match_flow
	menu._physics_process(0.0)
	assert_false(menu.subs_button.visible, "no SUBS button in open play")
	assert_gte(_run_until(func() -> bool: return flow.sm().state == MatchStateMachine.BALL_IN_TOUCH, 300), 0)
	menu._physics_process(0.0)
	assert_true(menu.subs_button.visible, "SUBS button at the touch stoppage")
	menu.subs_button.pressed.emit()
	assert_true(menu.is_open())
	assert_true(flow.sub_menu_open)

func test_fixtures_keep_ai_and_random_injuries_off() -> void:
	MatchFlowScenarioRunner.apply(controller, MatchFlowScenarioRunner.load_fixture("res://tests/scenarios/match_flow/mf-09-carrier-into-touch-lineout.json"))
	assert_false(controller.match_flow.ai.enabled)
	assert_false(controller.match_flow.injuries.enabled)
	assert_false(controller.match_flow.subs_enabled)

func test_ai_02_play_match_drives_both_teams_but_not_the_user() -> void:
	var payload: Dictionary = controller.match_payload.duplicate(true)
	payload["halfLengthSeconds"] = 60
	controller.match_flow.start_match(payload)
	controller.match_flow.write_result_file = false
	controller.match_flow.auto_kick_user_set_pieces = true
	assert_true(controller.match_flow.ai.enabled, "Play match runs the AI by default")
	assert_true(controller.match_flow.injuries.enabled)
	controller.input_source.set_joystick(Vector2.ZERO, 0.0)
	var moved: Dictionary = {"home": 0, "away": 0}
	var user_moves: int = 0
	assert_gte(_run_until(func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.OPEN_PLAY, 900), 0, "kickoff reaches open play")
	for _tick: int in range(240):
		var before: RugbyPlayer = controller.controlled_player
		MatchFlowScenarioRunner.step(controller)
		if controller.controlled_player != before:
			continue  # a control switch this tick: the new player's last command was the AI's
		for player: RugbyPlayer in controller.players:
			if player == controller.controlled_player:
				# The joystick (zero here) is the only thing that may steer the user's player.
				if controller.flow.state_machine.state == MatchStateMachine.OPEN_PLAY and float(player.get("_input_magnitude")) > 0.0:
					user_moves += 1
			elif player.velocity.length() > 1.0:
				moved[player.team_side] = int(moved[player.team_side]) + 1
	assert_gt(int(moved["home"]), 0, "home AI players move")
	assert_gt(int(moved["away"]), 0, "away AI players move")
	assert_eq(user_moves, 0, "the AI never steers the user's player")

func test_m7_soak_subset_finishes_without_stalls() -> void:
	var summary: Dictionary = MatchAISoak.run(controller, 2, 401, 30.0)
	for detail: Variant in summary["failureDetails"]:
		assert_false(str(detail).contains("stalled"), str(detail))
		assert_false(str(detail).contains("did not finish"), str(detail))
		assert_false(str(detail).contains("AI update"), str(detail))
	assert_eq((summary["scores"] as Array).size(), 2)
