extends SceneTree

const SCREENSHOT_DIR: String = "res://../docs/screenshots/m3b"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const SPRITE_VIEWER_SCENE: PackedScene = preload("res://scenes/dev/SpriteViewer.tscn")

func _initialize() -> void:
	call_deferred("_capture_all")

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(
		MatchConstants.WINDOW_PRESET_16_9_WIDTH,
		MatchConstants.WINDOW_PRESET_HEIGHT
	)
	var scene: Node2D = MATCH_SCENE.instantiate()
	window.add_child(scene)
	await _settle_frames(12)
	var controller: MatchController = scene.get_node("MatchController")
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	controller.set_physics_process(false)
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)
	ui._control_panel.visible = false
	ui._button_layer.visible = true
	ui._joystick.visible = true
	controller.camera.set_process(false)

	controller.configure_kick_test(
		KickContext.Value.KICKOFF,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	)
	controller.simulation_tick = controller.kick_started_tick + 31
	controller._last_joystick = Vector2.RIGHT
	controller._update_kick_aim()
	_focus(controller, PitchModel.meters_to_px(controller.kick_origin_m), 1.15)
	await _save_capture("00-power-meter-sweet-spot.png")
	controller._last_joystick = Vector2(1.0, 0.25)
	controller._update_kick_aim()
	await _save_capture("01-aim-trace-and-dashed-arc.png")

	controller.configure_kick_test(
		KickContext.Value.OPEN_PLAY,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	)
	controller._start_mode_b_charge(controller.controlled_player)
	controller.simulation_tick = controller.kick_started_tick + 30
	controller._last_joystick = Vector2.RIGHT
	controller._update_kick_charge()
	_focus(controller, controller.controlled_player.global_position, 1.15)
	await _save_capture("02-charge-meter-type-and-arc.png")

	_configure_open_play(controller)
	var punt_origin: Vector2 = PitchModel.px_to_m(controller.controlled_player.global_position)
	controller.request_kick(
		controller.controlled_player,
		KickType.Value.TOUCH_FINDER,
		punt_origin + Vector2(58.0, 0.0),
		KickContext.Value.OPEN_PLAY
	)
	_prepare_full_pitch_camera(controller)
	controller.ball.advance(controller.ball.flight.duration_s * 0.35)
	controller._update_ball_position()
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("03-punt-in-flight-kick-camera.png")

	_configure_open_play(controller)
	var grubber_origin: Vector2 = PitchModel.px_to_m(controller.controlled_player.global_position)
	controller.request_kick(
		controller.controlled_player,
		KickType.Value.GRUBBER,
		grubber_origin + Vector2(12.0, 0.0),
		KickContext.Value.OPEN_PLAY
	)
	controller.ball.advance(
		controller.ball.flight.duration_s
			+ MatchConstants.BALL_BOUNCE_DURATION_S
				* MatchConstants.KICK_GRUBBER_POST_LANDING_BOUNCES
			+ 0.2
	)
	controller._update_ball_position()
	_focus(controller, controller.ball.global_position, 1.5)
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("04-grubber-low-hop-and-roll.png")

	_configure_open_play(controller)
	var chip_origin: Vector2 = PitchModel.px_to_m(controller.controlled_player.global_position)
	controller.request_kick(
		controller.controlled_player,
		KickType.Value.CHIP,
		chip_origin + Vector2(15.0, 0.0),
		KickContext.Value.OPEN_PLAY
	)
	controller.ball.advance(controller.ball.flight.duration_s * 0.5)
	controller._update_ball_position()
	_focus(controller, controller.ball.global_position, 1.2)
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("05-chip-fixed-apex-flight.png")

	var conversion: Dictionary = KickScenarioRunner.load_fixture(
		KickScenarioRunner.SCENARIO_DIR.path_join("kik-05-conversion-right.json")
	)
	controller.configure_kick_scenario(conversion)
	_prepare_full_pitch_camera(controller)
	ui.set_event_status("KICK THROUGH POSTS")
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("06-conversion-through-posts.png")

	var low_conversion: Dictionary = KickScenarioRunner.load_fixture(
		KickScenarioRunner.SCENARIO_DIR.path_join("kik-17-conversion-too-low.json")
	)
	controller.configure_kick_scenario(low_conversion)
	_prepare_full_pitch_camera(controller)
	ui.set_event_status("MISS — TOO LOW")
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("07-miss-under-crossbar-debug.png")

	controller.configure_kick_test(
		KickContext.Value.DROP_GOAL,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	)
	controller.start_drop_goal(controller.controlled_player)
	controller.ball.advance(MatchConstants.KICK_DROP_BOUNCE_S * 0.5)
	controller._update_ball_position()
	_focus(controller, controller.ball.global_position, 1.5)
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("08-drop-goal-bounce.png")
	var bounce_ticks: int = controller.kick_drop_wait_ticks + 2
	for _tick: int in range(bounce_ticks):
		controller._physics_process(1.0 / MatchConstants.PLAYER_SIMULATION_HZ)
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("09-drop-goal-ready-meter.png")

	var contest_fixture: Dictionary = KickScenarioRunner.load_fixture(
		KickScenarioRunner.SCENARIO_DIR.path_join("kik-08-drop-goal-bounced.json")
	)
	controller.configure_kick_scenario(contest_fixture)
	var teammate: RugbyPlayer = controller.home_team.players[0]
	var opponent: RugbyPlayer = controller.away_team.players[0]
	for player: RugbyPlayer in controller.players:
		player.global_position = PitchModel.meters_to_px(Vector2(5.0, 5.0))
	teammate.global_position = PitchModel.meters_to_px(Vector2(80.0, 35.0))
	opponent.global_position = PitchModel.meters_to_px(Vector2(80.1, 35.0))
	controller.ball.global_position = teammate.global_position
	controller.ball.height_m = 0.0
	controller.ball.flight.stage = BallFlight.Stage.FLIGHT
	controller.ball.flight.elapsed_s = 0.1
	controller.ball.flight.duration_s = 1.0
	controller.kick_active_in_flight = true
	controller.kick_catch_resolved = false
	controller.rng.seed = 751
	controller.match_rng.configure(controller.rng)
	controller._try_catch_kick()
	_prepare_full_pitch_camera(controller)
	ui.set_metrics(controller.get_kick_debug_text())
	await _save_capture("10-contested-catch-rolls.png")

	scene.queue_free()
	await _settle_frames(4)
	var sprite_viewer: Control = SPRITE_VIEWER_SCENE.instantiate()
	window.add_child(sprite_viewer)
	await _settle_frames(30)
	var gallery_scroll: ScrollContainer = sprite_viewer._gallery.get_parent() as ScrollContainer
	gallery_scroll.scroll_vertical = 400
	await _settle_frames(4)
	await _save_capture("11-kick-animations-all-directions.png")
	sprite_viewer.queue_free()
	await _settle_frames(4)
	quit(0)

func _focus(controller: MatchController, position_px: Vector2, zoom_value: float) -> void:
	controller.camera.global_position = position_px
	controller.camera.zoom = Vector2.ONE * zoom_value

func _prepare_full_pitch_camera(controller: MatchController) -> void:
	controller.camera.global_position = PitchModel.meters_to_px(
		Vector2(MatchConstants.HALFWAY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M)
	)
	controller.camera.zoom = Vector2.ONE * PitchCameraModel.kick_zoom_for_viewport(
		MatchConstants.WINDOW_PRESET_16_9_WIDTH
	)

func _configure_open_play(controller: MatchController) -> void:
	controller.configure_kick_test(
		KickContext.Value.OPEN_PLAY,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	)

func _settle_frames(count: int) -> void:
	for _frame: int in range(count):
		await process_frame

func _save_capture(file_name: String) -> void:
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(absolute_dir)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("DEV-14: Could not create M3b screenshot directory (%s)" % directory_error)
		return
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	var result: Error = image.save_png(absolute_dir.path_join(file_name))
	if result != OK:
		push_error("DEV-14: Could not save M3b screenshot: " + file_name)
	else:
		print("Saved M3b screenshot: ", file_name)
