extends GutTest

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func test_dev_05_all_kicking_fixtures_match_expected_results() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var file_names: PackedStringArray = DirAccess.get_files_at(
		KickScenarioRunner.SCENARIO_DIR
	)
	file_names.sort()
	var fixture_count: int = 0
	for file_name: String in file_names:
		if not file_name.ends_with(".json"):
			continue
		fixture_count += 1
		var fixture: Dictionary = KickScenarioRunner.load_fixture(
			KickScenarioRunner.SCENARIO_DIR.path_join(file_name)
		)
		var fixture_id: String = str(fixture.get("id", file_name))
		assert_false(fixture.is_empty(), fixture_id)
		assert_true(controller.configure_kick_scenario(fixture), fixture_id)
		var expected: Dictionary = fixture["expected"]
		var result: KickResult = controller.kick_last_result
		var target: Dictionary = KickScenarioRunner.target_for_fixture(fixture)
		assert_not_null(result, fixture_id)
		assert_eq(result.context, KickContext.from_string(str(fixture["context"])), fixture_id)
		assert_eq(
			result.kick_type,
			KickType.from_string(str(expected["kickType"])),
			fixture_id
		)
		assert_eq(result.through_posts, bool(expected["throughPosts"]), fixture_id)
		assert_lte(
			result.landing_point_m.distance_to(target["target_m"]),
			float(expected["landingToleranceM"]),
			fixture_id
		)
		if expected.has("goalReason"):
			assert_eq(result.goal_check_reason, str(expected["goalReason"]), fixture_id)
		if expected.has("reachedKoMin"):
			assert_eq(result.reached_ko_min, bool(expected["reachedKoMin"]), fixture_id)
		if expected.has("bouncedBeforeStrike"):
			assert_eq(
				result.bounced_before_strike,
				bool(expected["bouncedBeforeStrike"]),
				fixture_id
			)
	assert_eq(fixture_count, 20)
	var deterministic_fixture: Dictionary = KickScenarioRunner.load_fixture(
		KickScenarioRunner.SCENARIO_DIR.path_join("kik-05-conversion-right.json")
	)
	assert_true(controller.configure_kick_scenario(deterministic_fixture))
	var first_result: KickResult = controller.kick_last_result
	assert_true(controller.configure_kick_scenario(deterministic_fixture))
	assert_eq(controller.kick_last_result.landing_point_m, first_result.landing_point_m)
	assert_eq(controller.kick_last_result.lateral_error_deg, first_result.lateral_error_deg)
	assert_eq(controller.kick_last_result.through_posts, first_result.through_posts)
	scene.queue_free()
	await get_tree().process_frame

func test_kik_20_to_23_mode_a_aims_locks_and_launches_at_contact() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	assert_true(controller.configure_kick_test(
		KickContext.Value.KICKOFF,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	))
	assert_true(controller.kick_mode_a_aiming)
	var kicker: RugbyPlayer = controller.controlled_player
	controller.simulation_tick = 15
	controller._last_joystick = Vector2(0.0, 1.0)
	controller._update_kick_aim()
	var target_delta_px: Vector2 = (
		PitchModel.meters_to_px(controller.kick_intended_target_m)
		- PitchModel.meters_to_px(controller.kick_origin_m)
	)
	assert_gt(target_delta_px.y, 0.0)
	assert_almost_eq(
		target_delta_px.normalized().x,
		0.0,
		0.0001
	)
	var lock_tick: int = controller.kick_started_tick + 30
	controller._lock_meter_power(lock_tick)
	assert_false(controller.kick_mode_a_aiming)
	assert_almost_eq(
		float(controller.kick_pending_launch["power"]),
		KickModel.meter_value(0.5, float(kicker.player_definition.kicking)),
		0.0001
	)
	controller._execute_pending_kick()
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_IN_FLIGHT)
	assert_eq(controller.kick_last_result.kicker, kicker)
	assert_eq(controller.kick_last_result.context, KickContext.Value.KICKOFF)
	assert_true(controller.kick_camera_active)
	var user_team: Team = (
		controller.home_team
		if controller.match_definition.user_side == "home"
		else controller.away_team
	)
	var nearest_player: RugbyPlayer
	var nearest_distance_m: float = INF
	for player: RugbyPlayer in user_team.players:
		var distance_m: float = PassingSystem.distance_m_between_px(
			player.global_position,
			PitchModel.meters_to_px(controller.kick_last_result.landing_point_m)
		)
		if distance_m < nearest_distance_m:
			nearest_player = player
			nearest_distance_m = distance_m
	assert_eq(controller.controlled_player, nearest_player)
	scene.queue_free()
	await get_tree().process_frame

func test_kik_30_to_32_mode_b_requires_standing_carrier_and_excludes_pass() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	assert_true(controller.configure_kick_test(
		KickContext.Value.OPEN_PLAY,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	))
	controller._handle_pass_button(true, controller.simulation_tick)
	controller._handle_kick_button(true, controller.simulation_tick)
	assert_false(controller.kick_mode_b_charging)
	controller.pass_held = false
	var start_tick: int = controller.simulation_tick
	controller._handle_kick_button(true, start_tick)
	assert_true(controller.kick_mode_b_charging)
	controller._handle_pass_button(true, start_tick)
	assert_false(controller.pass_held)
	controller._handle_kick_button(false, start_tick + 36)
	assert_false(controller.kick_mode_b_charging)
	assert_eq(
		controller.kick_pending_launch["type"],
		KickType.Value.CHIP
	)
	controller._execute_pending_kick()
	assert_eq(controller.kick_last_result.kick_type, KickType.Value.CHIP)
	var kicker: RugbyPlayer = controller.controlled_player
	assert_false(controller.request_kick(
		kicker,
		KickType.Value.TOUCH_FINDER,
		PitchModel.px_to_m(kicker.global_position) + Vector2(20.0, 0.0),
		KickContext.Value.OPEN_PLAY
	))
	scene.queue_free()
	await get_tree().process_frame

func test_scr_03_drop_goal_bounce_can_be_interrupted_and_is_required_before_aim() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	assert_true(controller.configure_kick_test(
		KickContext.Value.DROP_GOAL,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	))
	var kicker: RugbyPlayer = controller.controlled_player
	assert_true(controller.start_drop_goal(kicker))
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_IN_FLIGHT)
	assert_true(controller.interrupt_kick())
	assert_false(controller.kick_mode_a_aiming)
	assert_false(controller.kick_drop_bounced)
	assert_true(controller.kick_last_result == null)
	assert_true(controller.configure_kick_test(
		KickContext.Value.DROP_GOAL,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	))
	kicker = controller.controlled_player
	assert_true(controller.start_drop_goal(kicker))
	var bounce_ticks: int = controller.kick_drop_wait_ticks + 2
	for _tick: int in range(bounce_ticks):
		controller._physics_process(1.0 / MatchConstants.PLAYER_SIMULATION_HZ)
	assert_true(controller.kick_mode_a_aiming)
	assert_true(controller.kick_drop_bounced)
	assert_eq(controller.ball.carrier, kicker)
	assert_true(controller.interrupt_kick())
	assert_true(controller.configure_kick_test(
		KickContext.Value.DROP_GOAL,
		1,
		100.0,
		"normal",
		MatchConstants.GOAL_POST_CENTER_Y_M
	))
	kicker = controller.controlled_player
	assert_true(controller.start_drop_goal(kicker))
	bounce_ticks = controller.kick_drop_wait_ticks + 2
	for _tick: int in range(bounce_ticks):
		controller._physics_process(1.0 / MatchConstants.PLAYER_SIMULATION_HZ)
	controller.simulation_tick = controller.kick_started_tick + 31
	controller._lock_meter_power(controller.simulation_tick)
	controller._execute_pending_kick()
	assert_eq(controller.kick_last_result.context, KickContext.Value.DROP_GOAL)
	assert_true(controller.kick_last_result.bounced_before_strike)
	scene.queue_free()
	await get_tree().process_frame

func test_kik_40_catches_on_full_and_rejects_high_or_distant_balls() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var fixture: Dictionary = KickScenarioRunner.load_fixture(
		KickScenarioRunner.SCENARIO_DIR.path_join("kik-01-kickoff-right.json")
	)
	assert_true(controller.configure_kick_scenario(fixture))
	var receiver: RugbyPlayer = controller.away_team.players[0]
	_position_all_players(controller, PitchModel.meters_to_px(Vector2(5.0, 5.0)))
	receiver.global_position = PitchModel.meters_to_px(Vector2(80.0, 35.0))
	controller.ball.state = MatchConstants.BALL_STATE_IN_FLIGHT
	controller.ball.global_position = receiver.global_position
	controller.ball.height_m = MatchConstants.CATCH_Z_MAX_M + 0.01
	controller.kick_active_in_flight = true
	controller.kick_catch_resolved = false
	controller._try_catch_kick()
	assert_false(controller.kick_catch_resolved)
	controller.ball.height_m = 0.0
	controller.ball.global_position = PitchModel.meters_to_px(Vector2(84.0, 35.0))
	controller._try_catch_kick()
	assert_false(controller.kick_catch_resolved)
	var mark_events: Array[bool] = []
	controller.caught_on_full.connect(func(player: RugbyPlayer, inside_own_22: bool) -> void:
		mark_events.append(inside_own_22)
	)
	for catch_case: Dictionary in [
		{"fixture": "kik-01-kickoff-right.json", "x": 80.0, "inside": true},
		{"fixture": "kik-01-kickoff-right.json", "x": 70.0, "inside": false},
		{"fixture": "kik-02-kickoff-left.json", "x": 20.0, "inside": true},
		{"fixture": "kik-02-kickoff-left.json", "x": 30.0, "inside": false}
	]:
		fixture = KickScenarioRunner.load_fixture(
			KickScenarioRunner.SCENARIO_DIR.path_join(str(catch_case["fixture"]))
		)
		assert_true(controller.configure_kick_scenario(fixture))
		_position_all_players(controller, PitchModel.meters_to_px(Vector2(5.0, 5.0)))
		receiver = (
			controller.away_team.players[0]
			if int(fixture["attackDir"]) > 0
			else controller.home_team.players[0]
		)
		receiver.global_position = PitchModel.meters_to_px(
			Vector2(float(catch_case["x"]), MatchConstants.GOAL_POST_CENTER_Y_M)
		)
		controller.ball.state = MatchConstants.BALL_STATE_IN_FLIGHT
		controller.ball.global_position = receiver.global_position
		controller.ball.height_m = 0.0
		controller.ball.flight.stage = BallFlight.Stage.FLIGHT
		controller.ball.flight.elapsed_s = 0.1
		controller.ball.flight.duration_s = 1.0
		controller.kick_active_in_flight = true
		controller.kick_catch_resolved = false
		controller.rng.seed = _seed_for_roll_below(
			KickModel.catch_probability(receiver.player_definition.attributes(), 0.0)
		)
		controller.match_rng.configure(controller.rng)
		controller._try_catch_kick()
		assert_eq(controller.ball.carrier, receiver)
		assert_eq(mark_events.back(), bool(catch_case["inside"]))
	scene.queue_free()
	await get_tree().process_frame

func test_kik_40_contests_and_failed_catches_are_seeded_and_classified_by_attack_direction() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var fixture: Dictionary = KickScenarioRunner.load_fixture(
		KickScenarioRunner.SCENARIO_DIR.path_join("kik-12-open-chip.json")
	)
	assert_true(controller.configure_kick_scenario(fixture))
	var teammate: RugbyPlayer = controller.home_team.players[0]
	var opponent: RugbyPlayer = controller.away_team.players[0]
	_position_all_players(controller, PitchModel.meters_to_px(Vector2(5.0, 5.0)))
	teammate.global_position = PitchModel.meters_to_px(Vector2(60.0, 35.0))
	opponent.global_position = PitchModel.meters_to_px(Vector2(60.1, 35.0))
	controller.ball.state = MatchConstants.BALL_STATE_IN_FLIGHT
	controller.ball.global_position = teammate.global_position
	controller.ball.height_m = 0.0
	controller.kick_active_in_flight = true
	controller.kick_catch_resolved = false
	controller.rng.seed = 751
	controller.match_rng.configure(controller.rng)
	controller._try_catch_kick()
	var first_winner_side: String = (
		controller.ball.carrier.team_side
		if controller.ball.carrier != null
		else "spilled"
	)
	var first_contest_roll: float = controller.kick_last_contest_roll
	assert_ne(first_contest_roll, -1.0)
	assert_true(controller.configure_kick_scenario(fixture))
	_position_all_players(controller, PitchModel.meters_to_px(Vector2(5.0, 5.0)))
	teammate = controller.home_team.players[0]
	opponent = controller.away_team.players[0]
	teammate.global_position = PitchModel.meters_to_px(Vector2(60.0, 35.0))
	opponent.global_position = PitchModel.meters_to_px(Vector2(60.1, 35.0))
	controller.ball.state = MatchConstants.BALL_STATE_IN_FLIGHT
	controller.ball.global_position = teammate.global_position
	controller.ball.height_m = 0.0
	controller.kick_active_in_flight = true
	controller.kick_catch_resolved = false
	controller.rng.seed = 751
	controller.match_rng.configure(controller.rng)
	controller._try_catch_kick()
	assert_eq(controller.kick_last_contest_roll, first_contest_roll)
	var second_winner_side: String = (
		controller.ball.carrier.team_side
		if controller.ball.carrier != null
		else "spilled"
	)
	assert_eq(second_winner_side, first_winner_side)

	var spills: Array[String] = []
	controller.ball_spilled.connect(func(direction: String, _team: String) -> void:
		spills.append(direction)
	)
	for spill_fixture: String in ["kik-12-open-chip.json", "kik-20-charge-punt-boundary.json"]:
		fixture = KickScenarioRunner.load_fixture(
			KickScenarioRunner.SCENARIO_DIR.path_join(spill_fixture)
		)
		assert_true(controller.configure_kick_scenario(fixture))
		_position_all_players(controller, PitchModel.meters_to_px(Vector2(5.0, 5.0)))
		var catching_player: RugbyPlayer = (
			controller.home_team.players[0]
			if fixture["kicker"]["team"] == "home"
			else controller.away_team.players[0]
		)
		var origin_m: Vector2 = KickScenarioRunner.target_for_fixture(fixture)["origin_m"]
		var direction: Vector2 = Vector2(float(fixture["attackDir"]), 0.0)
		catching_player.global_position = PitchModel.meters_to_px(
			origin_m + direction * 3.0
		)
		controller.ball.state = MatchConstants.BALL_STATE_IN_FLIGHT
		controller.ball.global_position = catching_player.global_position
		controller.ball.height_m = 0.0
		controller.ball.flight.stage = BallFlight.Stage.FLIGHT
		controller.ball.flight.elapsed_s = 0.1
		controller.ball.flight.duration_s = 1.0
		controller.kick_active_in_flight = true
		controller.kick_catch_resolved = false
		controller.rng.seed = _seed_for_roll_above(
			KickModel.catch_probability(catching_player.player_definition.attributes(), 0.0)
		)
		controller.match_rng.configure(controller.rng)
		controller._try_catch_kick()
		assert_eq(controller.ball.state, MatchConstants.BALL_STATE_LOOSE)
		assert_eq(controller.kick_last_outcome, "spilled_forward")
	assert_eq(spills, ["forward", "forward"])
	scene.queue_free()
	await get_tree().process_frame

func test_cam_02_kick_zoom_keeps_the_full_pitch_visible_and_eases_back() -> void:
	for width: float in [
		MatchConstants.WINDOW_PRESET_4_3_WIDTH,
		MatchConstants.WINDOW_PRESET_16_9_WIDTH,
		MatchConstants.WINDOW_PRESET_19_5_9_WIDTH
	]:
		var zoom_value: float = PitchCameraModel.kick_zoom_for_viewport(width)
		assert_lte(
			MatchConstants.FIELD_LENGTH_PX / (width / zoom_value),
			1.0001
		)
	var camera: PitchCamera = PitchCamera.new()
	add_child(camera)
	await get_tree().process_frame
	camera.set_kick_zoom(true)
	camera._process(0.5)
	assert_lt(camera.zoom.x, MatchConstants.CAM_BASE_ZOOM)
	camera.set_kick_zoom(false)
	camera._process(1.0)
	assert_almost_eq(camera.zoom.x, MatchConstants.CAM_BASE_ZOOM, 0.01)
	camera.queue_free()
	await get_tree().process_frame

func test_kik_hud_meter_and_drop_button_follow_control_scale_and_handedness() -> void:
	var scene: Node2D = await _create_match()
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	for is_left_handed: bool in [false, true]:
		ui.apply_settings(is_left_handed, MatchConstants.CONTROLS_SCALE_MAX)
		var meter_rect: Rect2 = ui._kick_meter.get_global_rect()
		var type_rect: Rect2 = ui._kick_type_label.get_global_rect()
		assert_gte(meter_rect.position.x, MatchConstants.CONTROL_EDGE_MARGIN_PX)
		assert_lte(
			meter_rect.end.x,
			ui.get_viewport_rect().size.x - MatchConstants.CONTROL_EDGE_MARGIN_PX
		)
		assert_gte(type_rect.position.x, MatchConstants.CONTROL_EDGE_MARGIN_PX)
		assert_lte(
			type_rect.end.x,
			ui.get_viewport_rect().size.x - MatchConstants.CONTROL_EDGE_MARGIN_PX
		)
		assert_lte(type_rect.end.y, meter_rect.position.y)
	ui.set_kick_status({
		"state": "charging",
		"value": 0.6,
		"locked": false,
		"charge_mode": true,
		"type_label": "Touch-finder"
	})
	assert_almost_eq(ui._kick_meter.value, 0.6, 0.0001)
	assert_eq(ui._kick_type_label.text, "Touch-finder")
	ui.set_button_actions(TackleBreakdownFlow.ACTION_PASS, TackleBreakdownFlow.ACTION_KICK, true)
	assert_eq(ui.button_caption("kick"), "B\nKICK\n2x DROP", "INP-02: B reminds that a double-tap drops for goal")
	assert_false(ui._buttons.has("context"), "only two buttons")
	scene.queue_free()
	await get_tree().process_frame

func _create_match() -> Node2D:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	return scene

func _disable_player_physics(controller: MatchController) -> void:
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)

func _position_all_players(controller: MatchController, position_px: Vector2) -> void:
	for player: RugbyPlayer in controller.players:
		player.global_position = position_px

func _seed_for_roll_below(probability: float) -> int:
	var source: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_value: int in range(1, 100000):
		source.seed = seed_value
		if source.randf() <= probability:
			return seed_value
	assert_true(false, "Could not find a deterministic catch seed")
	return 1

func _seed_for_roll_above(probability: float) -> int:
	var source: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_value: int in range(1, 100000):
		source.seed = seed_value
		if source.randf() > probability:
			return seed_value
	assert_true(false, "Could not find a deterministic spill seed")
	return 1
