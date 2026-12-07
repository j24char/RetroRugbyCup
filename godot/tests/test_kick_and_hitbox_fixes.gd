extends GutTest

# Regressions for the human playtest report (2026-12-07):
#  1. the kick preview arc was drawn below the ground trace (upside down);
#  2. the kicker re-caught his own kick on the launch tick, so the ball never left the player;
#  3. the player collision box must run from the shoulders to the knees.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func test_kik_preview_arc_rises_above_the_ground_trace() -> void:
	var overlay: KickTrajectoryOverlay = KickTrajectoryOverlay.new()
	var flight: BallFlight = BallFlight.new()
	assert_true(flight.start_flight(Vector2(0.0, 500.0), Vector2(800.0, 500.0), MatchConstants.KICK_APEX_HEIGHT_M, 1.0))
	for progress: float in [0.25, 0.5, 0.75]:
		var ground: Vector2 = flight.flight_position_at(progress)
		var arc: Vector2 = overlay._arc_point(flight, progress)
		assert_lt(arc.y, ground.y, "arc point at %.2f must be above (smaller y than) the ground trace" % progress)
	assert_almost_eq(overlay._arc_point(flight, 0.5).y, 500.0 - MatchConstants.KICK_APEX_HEIGHT_M * MatchConstants.PX_PER_METER_Z, 0.01)
	overlay.free()

func test_kik_30_live_kick_leaves_the_kicker() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	for context: KickContext.Value in [KickContext.Value.OPEN_PLAY, KickContext.Value.KICKOFF, KickContext.Value.PENALTY_GOAL]:
		assert_true(controller.configure_kick_test(context, 1, 80.0, "normal", MatchConstants.GOAL_POST_CENTER_Y_M))
		var kicker: RugbyPlayer = controller.controlled_player
		controller.input_source.emit_button("kick", true, controller.simulation_tick)
		BreakdownScenarioRunner.step_ticks(controller, 40)
		controller.input_source.emit_button("kick", false, controller.simulation_tick)
		BreakdownScenarioRunner.step_ticks(controller, 30)
		assert_eq(controller.ball.state, MatchConstants.BALL_STATE_IN_FLIGHT, KickContext.display_name(context))
		assert_null(controller.ball.carrier, "the kicker no longer holds the ball")
		assert_gt(PassingSystem.distance_m_between_px(controller.ball.global_position, kicker.global_position), 3.0)
		assert_ne(controller.kick_last_outcome, "caught")
	scene.queue_free()
	await get_tree().process_frame

func test_ply_hitbox_is_shoulders_to_knees_and_drives_separation() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	var box: Rect2 = PlayerScaleModel.hitbox_rect_px(PlayerScaleModel.active_body_height_px)
	var body_height: float = PlayerScaleModel.active_body_height_px
	assert_gt(box.position.y, -body_height, "box top (shoulders) is below the head")
	assert_lt(box.end.y, 0.0, "box bottom (knees) is above the feet")
	var first: RugbyPlayer = controller.home_team.players[3]
	var second: RugbyPlayer = controller.home_team.players[4]
	for player: RugbyPlayer in controller.players:
		player.global_position = PitchModel.meters_to_px(Vector2(5.0, 5.0)) + Vector2(float(controller.players.find(player)) * 200.0, 0.0)
	var origin: Vector2 = PitchModel.meters_to_px(Vector2(50.0, 35.0))
	first.global_position = origin
	second.global_position = origin + Vector2(box.size.x + 2.0, 0.0)
	assert_eq(first._separation_direction(), Vector2.ZERO, "boxes just apart: no push")
	second.global_position = origin + Vector2(box.size.x * 0.5, 0.0)
	assert_eq(first._separation_direction(), Vector2.LEFT, "overlapping boxes push apart")
	scene.queue_free()
	await get_tree().process_frame
