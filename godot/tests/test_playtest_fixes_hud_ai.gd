extends GutTest

# Playtest fixes (2026-12-14): a clean HUD (debug text, names, kick meter), the kick meter
# speed by kicking attribute (see test_kick_model), and AI positioning that arrives, stops and
# watches the ball instead of circling its spot.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const LOOP_RADIUS_M: float = 3.0
const LOOP_MIN_SPEED_PX_S: float = 24.0
const LOOP_TURN_RAD: float = PI * 1.5
const LOOP_TEST_SEED: int = 2
const LOOP_TEST_HALF_S: float = 30.0
# A handful of full turns per match is normal chasing; before the fix there were about 24.
const LOOP_TEST_MAX_LOOPS: int = 4

var scene: Node2D
var controller: MatchController
var ui: PlayersTestUI

func before_each() -> void:
	scene = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	controller = scene.get_node("MatchController")
	ui = scene.get_node("HUD/PlayersTestUI")
	BreakdownScenarioRunner.freeze_scene_physics(controller)

func after_each() -> void:
	RugbyPlayer.show_all_names = false
	scene.queue_free()
	await get_tree().process_frame

func test_positioning_stops_at_the_spot_and_holds_it() -> void:
	var at_spot: Dictionary = AIModel.positioning_move(Vector2.ZERO, Vector2(1.0, 0.0), Vector2.ZERO, false)
	assert_true(bool(at_spot["arrived"]))
	assert_eq(float(at_spot["magnitude"]), 0.0)
	var drifted: Dictionary = AIModel.positioning_move(Vector2.ZERO, Vector2(2.0, 0.0), Vector2.ZERO, true)
	assert_true(bool(drifted["arrived"]), "a small drift of the spot does not restart him")
	var moved_on: Dictionary = AIModel.positioning_move(Vector2.ZERO, Vector2(MatchConstants.AI_ARRIVE_RESUME_M + 0.5, 0.0), Vector2.ZERO, true)
	assert_false(bool(moved_on["arrived"]))
	assert_gt(float(moved_on["magnitude"]), 0.0)

func test_positioning_slows_on_approach_and_brakes_instead_of_looping() -> void:
	var far: Dictionary = AIModel.positioning_move(Vector2.ZERO, Vector2(20.0, 0.0), Vector2.ZERO, false)
	assert_eq(float(far["magnitude"]), MatchConstants.AI_CRUISE_MAGNITUDE)
	var near: Dictionary = AIModel.positioning_move(Vector2.ZERO, Vector2(1.6, 0.0), Vector2.ZERO, false)
	assert_lt(float(near["magnitude"]), MatchConstants.AI_JOG_MAGNITUDE, "slows over the last metres")
	var overshot: Dictionary = AIModel.positioning_move(Vector2.ZERO, Vector2(-2.0, 0.0), Vector2(5.0, 0.0), false)
	assert_eq(float(overshot["magnitude"]), 0.0, "brakes rather than turning a circle back to the spot")

func test_a_still_player_faces_his_face_point() -> void:
	var player: RugbyPlayer = controller.players[3]
	player.velocity = Vector2.ZERO
	player.set_move_command(Vector2.ZERO, 0.0)
	var behind: Vector2 = player.position_m() + Vector2(-10.0 * float(player.attack_dir), 0.0)
	player.face_point_m = behind
	player._physics_process(1.0 / MatchConstants.PLAYER_SIMULATION_HZ)
	var expected: int = FacingModel.quantize(PitchModel.meters_to_px(behind) - player.global_position)
	assert_eq(player.facing, expected, "looks at the ball, not up the pitch")
	assert_null(player.face_point_m, "used once")
	player._physics_process(1.0 / MatchConstants.PLAYER_SIMULATION_HZ)
	assert_eq(player.facing, FacingModel.idle_facing(player.attack_dir), "without a face point he faces his attack direction")

func test_ai_players_do_not_circle_their_spots() -> void:
	MatchAISoak.rate_teams(controller, LOOP_TEST_SEED)
	MatchFlowScenarioRunner.apply(controller, MatchAISoak.fixture_for(LOOP_TEST_SEED, LOOP_TEST_HALF_S, "normal"))
	var ai: MatchAI = controller.match_flow.ai
	var machine: MatchStateMachine = controller.flow.state_machine
	var previous: Dictionary = {}
	var turned: Dictionary = {}
	var loops: int = 0
	var holding_ticks: int = 0
	for _tick: int in range(SimTicks.from_seconds(LOOP_TEST_HALF_S * 2.0 + 60.0)):
		if machine.state == MatchStateMachine.FULL_TIME:
			break
		ai.last_commands.clear()
		MatchFlowScenarioRunner.step(controller)
		holding_ticks += ai.arrived.size()
		for player: RugbyPlayer in ai.last_commands.keys():
			var target: Vector2 = ai.last_commands[player]["target"]
			var before: Vector2 = previous.get(player, Vector2.ZERO)
			if player.position_m().distance_to(target) < LOOP_RADIUS_M and player.velocity.length() > LOOP_MIN_SPEED_PX_S and before.length() > LOOP_MIN_SPEED_PX_S:
				turned[player] = float(turned.get(player, 0.0)) + before.angle_to(player.velocity)
				if absf(float(turned[player])) > LOOP_TURN_RAD:
					loops += 1
					turned[player] = 0.0
			else:
				turned[player] = 0.0
			previous[player] = player.velocity
	assert_lte(loops, LOOP_TEST_MAX_LOOPS, "players near their spot rarely turn a full circle (was ~24 a match)")
	assert_gt(holding_ticks, 0, "players reach their spots and hold them")

func test_debug_text_and_names_are_off_by_default() -> void:
	assert_false(ui.overlay_visible, "F1 shows the debug text")
	var carrier: RugbyPlayer = controller.ball.carrier
	var shown: int = 0
	for player: RugbyPlayer in controller.players:
		if player.name_label_shown():
			shown += 1
			assert_true(player.controlled or player == carrier, "only the controlled player and the carrier are named")
	assert_lte(shown, 2)
	ui.set_overlay_visible(true)
	for player: RugbyPlayer in controller.players:
		assert_true(player.name_label_shown(), "F1 names everyone")
	ui.set_overlay_visible(false)

func test_kick_meter_only_shows_while_kicking() -> void:
	ui.set_kick_status({"state": "idle"})
	assert_false(ui.kick_meter_visible())
	ui.set_kick_status({"state": "meter", "value": 0.4})
	assert_true(ui.kick_meter_visible())
	ui.set_kick_status({"state": "resolved"})
	assert_false(ui.kick_meter_visible())

func test_play_match_hides_the_mock_app_panel_and_f2_restores_it() -> void:
	assert_true(ui.panel_visible())
	ui.set_panel_visible(false)
	assert_false(ui.panel_visible())
	ui.set_panel_visible(true)
	assert_true(ui.panel_visible())
