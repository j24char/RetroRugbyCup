extends SceneTree

const SCREENSHOT_DIR: String = "res://../docs/screenshots/m3a"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func _initialize() -> void:
	call_deferred("_capture_all")

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	var scene: Node2D = MATCH_SCENE.instantiate()
	window.add_child(scene)
	await _settle_frames(12)
	var controller: MatchController = scene.get_node("MatchController")
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	controller.set_physics_process(false)
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)
	ui._control_panel.visible = false
	ui.set_overlay_visible(false)
	controller.camera.set_target(null)
	controller.camera.set_process(false)
	controller.camera.global_position = PitchModel.meters_to_px(Vector2(50.0, 35.0))
	controller.camera.zoom = Vector2.ONE * 1.6

	controller.configure_passing_test()
	ui.set_overlay_visible(false)
	await _settle_frames(3)
	await _save_capture("00-passing-test-formation.png")

	var flight_fixture: Dictionary = PassingScenarioRunner.load_fixture(
		"res://tests/scenarios/passing/pas-02-medium-distance.json"
	)
	controller.configure_passing_scenario(flight_fixture)
	var passer: RugbyPlayer = controller.controlled_player
	controller.dev_give_ball_to(passer)
	if controller.request_pass(passer, 15.0, Vector2.LEFT):
		var flight_duration: float = controller.ball.flight.duration_s
		controller.ball.advance(flight_duration * 0.35)
		controller._update_ball_position()
		await _settle_frames(3)
		await _save_capture("01-ball-shadow-height.png")
		controller.ball.advance(flight_duration * 0.15)
		controller._update_ball_position()
		ui.set_overlay_visible(false)
		await _settle_frames(3)
		await _save_capture("02-pass-mid-arc.png")

	var tap_fixture: Dictionary = PassingScenarioRunner.load_fixture(
		"res://tests/scenarios/passing/pas-01-tap-nearest.json"
	)
	controller.camera.zoom = Vector2.ONE
	controller.configure_passing_scenario(tap_fixture)
	controller.home_team.players[0].global_position = PitchModel.meters_to_px(Vector2(47.0, 31.0))
	controller.home_team.players[1].global_position = PitchModel.meters_to_px(Vector2(40.0, 35.0))
	controller.pass_held = true
	controller._refresh_pass_preview(0.1)
	ui.set_overlay_visible(false)
	await _settle_frames(3)
	await _save_capture("03-target-ring-tap.png")

	var long_fixture: Dictionary = PassingScenarioRunner.load_fixture(
		"res://tests/scenarios/passing/pas-03-max-distance.json"
	)
	controller.configure_passing_scenario(long_fixture)
	controller.pass_held = true
	controller._refresh_pass_preview(MatchConstants.PASS_HOLD_FULL_S)
	ui.set_overlay_visible(false)
	await _settle_frames(3)
	await _save_capture("04-long-hold-far-target.png")

	var no_target_fixture: Dictionary = PassingScenarioRunner.load_fixture(
		"res://tests/scenarios/passing/pas-04-no-target-cancels.json"
	)
	controller.configure_passing_scenario(no_target_fixture)
	controller._handle_pass_button(true, controller.simulation_tick)
	controller._handle_pass_button(
		false,
		controller.simulation_tick + roundi(
			MatchConstants.PASS_TAP_MAX_S * MatchConstants.PLAYER_SIMULATION_HZ
		)
	)
	ui.set_overlay_visible(true)
	ui.set_metrics(controller.get_pass_debug_text())
	await _settle_frames(8)
	await _save_capture("05-cancelled-pass.png")

	controller.dev_spawn_ball(PitchModel.meters_to_px(Vector2(50.0, 35.0)))
	controller.ball.drop_at(
		controller.ball.global_position,
		Vector2(MatchConstants.BALL_DEV_IMPULSE_MAX_PX_S, 0.0)
	)
	controller.ball.advance(MatchConstants.BALL_BOUNCE_DURATION_S)
	controller._update_ball_position()
	await _settle_frames(3)
	await _save_capture("06-loose-ball-rolling.png")

	ui.set_overlay_visible(true)
	controller.dev_spawn_ball(PitchModel.meters_to_px(Vector2(50.0, MatchConstants.TOP_TOUCHLINE_M)))
	controller._update_ball_position()
	controller._update_ball_zone()
	ui.set_metrics(controller.get_pass_debug_text())
	await _settle_frames(3)
	await _save_capture("07-touch-detection-debug.png")

	var in_goal_position: Vector2 = PitchModel.meters_to_px(Vector2(101.0, 35.0))
	controller.camera.global_position = in_goal_position
	controller.dev_spawn_ball(in_goal_position)
	controller._update_ball_position()
	controller._update_ball_zone()
	ui.set_metrics(controller.get_pass_debug_text())
	await _settle_frames(3)
	await _save_capture("08-in-goal-detection-debug.png")

	scene.queue_free()
	await _settle_frames(4)
	quit(0)

func _settle_frames(count: int) -> void:
	for _frame: int in range(count):
		await process_frame

func _save_capture(file_name: String) -> void:
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(absolute_dir)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("DEV-14: Could not create M3a screenshot directory (%s)" % directory_error)
		return
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	var result: Error = image.save_png(absolute_dir.path_join(file_name))
	if result != OK:
		push_error("DEV-14: Could not save M3a screenshot: " + file_name)
	else:
		print("Saved M3a screenshot: ", file_name)
