extends GutTest

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func test_ctl_02_single_holder_and_carried_ball_offsets_cover_all_facings() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	var carrier: RugbyPlayer = controller.controlled_player
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_CARRIED)
	assert_eq(controller.ball.carrier, carrier)
	var holder_count: int = 0
	for player: RugbyPlayer in controller.players:
		if player.state == MatchConstants.BALL_CARRYING_STATE:
			holder_count += 1
	assert_eq(holder_count, 1)
	assert_false(controller.ball.is_visible_in_world())
	var scale: float = PlayerScaleModel.active_display_scale()
	for facing: int in range(FacingModel.DIRECTIONS.size()):
		carrier.facing = facing
		controller.ball.update_carried_position()
		var expected_offset: Vector2 = Vector2(
			MatchConstants.BALL_CARRY_X_OFFSETS_ART_PX[facing] * scale,
			MatchConstants.BALL_CARRY_Y_OFFSET_ART_PX * scale
		)
		assert_eq(controller.ball.global_position, carrier.global_position + expected_offset)
	scene.queue_free()

func test_ctl_02_pickup_radius_is_meter_based_and_excludes_grounded_or_injured() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)
		player.is_grounded = true
	var origin_px: Vector2 = PitchModel.meters_to_px(Vector2(50.0, 35.0))
	var injured: RugbyPlayer = controller.home_team.players[0]
	var grounded: RugbyPlayer = controller.home_team.players[1]
	var eligible: RugbyPlayer = controller.home_team.players[2]
	var farther: RugbyPlayer = controller.home_team.players[3]
	injured.global_position = origin_px + Vector2(MatchConstants.PX_PER_METER_X, 0.0)
	injured.is_grounded = false
	injured.is_injured = true
	grounded.global_position = origin_px + Vector2(0.0, MatchConstants.PX_PER_METER_Y * 0.5)
	eligible.global_position = origin_px + Vector2(0.0, MatchConstants.PX_PER_METER_Y * 1.2)
	eligible.is_grounded = false
	farther.global_position = origin_px + Vector2(MatchConstants.PX_PER_METER_X * 1.4, 0.0)
	farther.is_grounded = false
	controller.dev_spawn_ball(origin_px)
	controller._pickup_ready_tick = 0
	controller.simulation_tick = 10
	controller._try_pickup_loose_ball()
	assert_eq(controller.ball.carrier, eligible)
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_CARRIED)
	assert_almost_eq(
		PassingSystem.distance_m_between_px(
			origin_px,
			origin_px + Vector2(MatchConstants.PX_PER_METER_X * MatchConstants.PICKUP_RADIUS_M, 0.0)
		),
		MatchConstants.PICKUP_RADIUS_M,
		0.0001
	)
	assert_almost_eq(
		PassingSystem.distance_m_between_px(
			origin_px,
			origin_px + Vector2(0.0, MatchConstants.PX_PER_METER_Y * MatchConstants.PICKUP_RADIUS_M)
		),
		MatchConstants.PICKUP_RADIUS_M,
		0.0001
	)
	scene.queue_free()

func test_dev_04_passing_test_starts_with_support_and_static_defenders() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.configure_passing_test()
	assert_true(controller.dev_support_enabled)
	assert_eq(
		controller.controlled_player.global_position,
		PitchModel.meters_to_px(Vector2(50.0, 35.0))
	)
	assert_eq(controller.ball.carrier, controller.controlled_player)
	var support: RugbyPlayer = controller.home_team.players[0]
	assert_eq(
		support.global_position,
		PitchModel.meters_to_px(Vector2(45.0, 31.0))
	)
	var defender: RugbyPlayer = controller.away_team.players[0]
	assert_eq(
		defender.global_position,
		PitchModel.meters_to_px(Vector2(55.0, 23.0))
	)
	assert_eq(defender.velocity, Vector2.ZERO)
	scene.queue_free()
	await get_tree().process_frame

func test_dev_04_ball_spawn_give_drop_and_kick_actions() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var initial_carrier: RugbyPlayer = controller.controlled_player
	controller.dev_drop_ball()
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_LOOSE)
	assert_eq(controller.ball.carrier, null)
	controller.dev_give_ball_to(controller.home_team.players[0])
	assert_eq(controller.ball.carrier, controller.home_team.players[0])
	controller.dev_kick_ball_loose()
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_LOOSE)
	assert_gte(
		controller.ball.flight.velocity_px_s.length(),
		MatchConstants.BALL_DEV_IMPULSE_MIN_PX_S
	)
	assert_lte(
		controller.ball.flight.velocity_px_s.length(),
		MatchConstants.BALL_DEV_IMPULSE_MAX_PX_S
	)
	var spawn_position: Vector2 = PitchModel.meters_to_px(Vector2(50.0, 40.0))
	controller.dev_spawn_ball(spawn_position)
	assert_eq(controller.ball.global_position, spawn_position)
	assert_eq(initial_carrier.state, RugbyPlayer.STATE_IDLE)
	scene.queue_free()
	await get_tree().process_frame

func test_kik_01_touch_in_goal_and_dead_signals_use_pitch_zone_helpers() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	var ball: Ball = controller.ball
	var touch_points: Array[Vector2] = []
	var in_goal_sides: Array[String] = []
	var dead_events: Array[bool] = []
	ball.entered_touch.connect(func(point: Vector2) -> void: touch_points.append(point))
	ball.entered_in_goal.connect(func(side: String) -> void: in_goal_sides.append(side))
	ball.went_dead.connect(func() -> void: dead_events.append(true))
	controller.dev_spawn_ball(PitchModel.meters_to_px(Vector2(50.0, 0.0)))
	controller._update_ball_position()
	controller._update_ball_zone()
	assert_eq(touch_points.size(), 1)
	assert_eq(PitchModel.px_to_m(touch_points[0]).y, MatchConstants.TOP_TOUCHLINE_M)
	ball.reset_for_match(PitchModel.meters_to_px(Vector2(50.0, 35.0)))
	controller._last_zone_signal = PitchModel.ZONE_PLAY_AREA
	controller.dev_spawn_ball(PitchModel.meters_to_px(Vector2(-1.0, 35.0)))
	controller._update_ball_position()
	controller._update_ball_zone()
	assert_eq(in_goal_sides, ["left"])
	ball.reset_for_match(PitchModel.meters_to_px(Vector2(50.0, 35.0)))
	controller._last_zone_signal = PitchModel.ZONE_PLAY_AREA
	controller.dev_spawn_ball(PitchModel.meters_to_px(Vector2(101.0, 35.0)))
	controller._update_ball_position()
	controller._update_ball_zone()
	assert_eq(in_goal_sides, ["left", "right"])
	controller.dev_spawn_ball(PitchModel.meters_to_px(Vector2(110.0, 35.0)))
	controller._update_ball_position()
	controller._update_ball_zone()
	assert_eq(dead_events.size(), 1)
	assert_eq(ball.state, MatchConstants.BALL_STATE_DEAD)
	scene.queue_free()

func test_pas_05_successful_pass_catch_switches_control_to_receiver() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var passer: RugbyPlayer = controller.controlled_player
	var receiver: RugbyPlayer = controller.home_team.players[0]
	var origin_m: Vector2 = Vector2(50.0, 35.0)
	passer.global_position = PitchModel.meters_to_px(origin_m)
	receiver.global_position = PitchModel.meters_to_px(origin_m + Vector2(-5.0, 0.0))
	_move_team_away_from(controller, receiver)
	controller.dev_give_ball_to(passer)
	var expected_catch_chance: float = PassingSystem.catch_probability(
		PassingSystem.accuracy_error_degrees(5.0, float(passer.player_definition.passing)),
		float(receiver.player_definition.agility),
		INF
	)
	controller.rng.seed = _seed_for_second_roll_below(expected_catch_chance)
	assert_true(controller.request_pass(passer, 5.0, Vector2.LEFT))
	assert_eq(controller.controlled_player, receiver)
	controller.ball.global_position = receiver.global_position
	controller.ball.height_m = 0.0
	controller._try_catch_pass()
	assert_eq(controller.ball.carrier, receiver)
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_CARRIED)
	assert_eq(controller.controlled_player, receiver)
	scene.queue_free()

func test_pas_05_failed_catch_spills_ball_and_emits_direction() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var passer: RugbyPlayer = controller.controlled_player
	var receiver: RugbyPlayer = controller.home_team.players[0]
	var defender: RugbyPlayer = controller.away_team.players[0]
	var origin_m: Vector2 = Vector2(50.0, 35.0)
	passer.player_definition.passing = 0
	passer.global_position = PitchModel.meters_to_px(origin_m)
	receiver.global_position = PitchModel.meters_to_px(origin_m + Vector2(-30.0, 0.0))
	defender.global_position = PitchModel.meters_to_px(origin_m + Vector2(-30.1, 0.0))
	_move_team_away_from(controller, receiver, defender)
	controller.dev_give_ball_to(passer)
	var catch_chance: float = PassingSystem.catch_probability(
		PassingSystem.accuracy_error_degrees(30.0, 0.0),
		float(receiver.player_definition.agility),
		0.1
	)
	controller.rng.seed = _seed_for_second_roll_above(catch_chance)
	var spills: Array[Dictionary] = []
	controller.ball_spilled.connect(func(direction: String, team: String) -> void:
		spills.append({"direction": direction, "team": team})
	)
	assert_true(controller.request_pass(passer, 30.0, Vector2.LEFT))
	controller.ball.global_position = receiver.global_position
	controller.ball.height_m = 0.0
	controller._try_catch_pass()
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_LOOSE)
	assert_eq(controller.ball.carrier, null)
	assert_eq(controller.pass_last_outcome, "spilled_backward")
	assert_eq(spills, [{"direction": "backward", "team": "home"}])
	scene.queue_free()
	await get_tree().process_frame

func test_pas_04_nearby_defender_can_intercept_and_carry_the_ball() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var passer: RugbyPlayer = controller.controlled_player
	var receiver: RugbyPlayer = controller.home_team.players[0]
	var defender: RugbyPlayer = controller.away_team.players[0]
	var origin_m: Vector2 = Vector2(50.0, 35.0)
	passer.global_position = PitchModel.meters_to_px(origin_m)
	receiver.global_position = PitchModel.meters_to_px(origin_m + Vector2(-5.0, 0.0))
	defender.global_position = PitchModel.meters_to_px(origin_m + Vector2(-1.0, 0.0))
	_move_team_away_from(controller, receiver, defender)
	controller.dev_give_ball_to(passer)
	var probability: float = PassingSystem.interception_probability(
		5.0,
		defender.passing_candidate_data()
	)
	controller.rng.seed = _seed_for_second_roll_below(probability)
	assert_true(controller.request_pass(passer, 5.0, Vector2.LEFT))
	controller.ball.advance(0.05)
	controller._update_ball_position()
	controller._try_intercept_pass()
	assert_eq(controller.ball.carrier, defender)
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_CARRIED)
	assert_eq(controller.pass_last_outcome, "intercepted")
	scene.queue_free()

func test_dev_05_visual_scenario_uses_fixture_positions_seed_and_scripted_input() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var fixture: Dictionary = PassingScenarioRunner.load_fixture(
		"res://tests/scenarios/passing/pas-01-tap-nearest.json"
	)
	assert_true(controller.configure_passing_scenario(fixture))
	assert_eq(controller.rng.seed, int(fixture["seed"]))
	assert_eq(controller.controlled_player.name, "passer")
	assert_eq(controller.input_source.pending_events.size(), 2)
	var scripted: Dictionary = fixture["scriptedInput"]
	controller._refresh_pass_preview(float(scripted["holdSeconds"]))
	assert_eq(controller.pass_selection["target_id"], "near")
	assert_eq(
		controller.controlled_player.global_position,
		PitchModel.meters_to_px(Vector2(50.0, 35.0))
	)
	var no_target_fixture: Dictionary = PassingScenarioRunner.load_fixture(
		"res://tests/scenarios/passing/pas-04-no-target-cancels.json"
	)
	assert_true(controller.configure_passing_scenario(no_target_fixture))
	controller._refresh_pass_preview(float(no_target_fixture["scriptedInput"]["holdSeconds"]))
	assert_true(controller.pass_selection["cancelled"])
	scene.queue_free()
	await get_tree().process_frame

func test_dev_05_all_visual_fixtures_run_to_the_expected_receiver_outcome() -> void:
	var scene: Node2D = await _create_match()
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	_disable_player_physics(controller)
	var file_names: PackedStringArray = DirAccess.get_files_at(
		"res://tests/scenarios/passing"
	)
	file_names.sort()
	for file_name: String in file_names:
		if not file_name.ends_with(".json"):
			continue
		var fixture: Dictionary = PassingScenarioRunner.load_fixture(
			"res://tests/scenarios/passing".path_join(file_name)
		)
		assert_true(controller.configure_passing_scenario(fixture), str(fixture.get("id", "")))
		var expected: Dictionary = fixture["expected"]
		var expected_target: String = str(expected["targetId"])
		if str(fixture["scriptedInput"].get("api", "")) == "request_pass":
			assert_eq(controller.pass_receiver.name, expected_target)
		for _tick: int in range(MatchConstants.PLAYER_SIMULATION_HZ * 4):
			var outcome: String = controller.pass_last_outcome
			if outcome == "caught" or outcome.begins_with("spilled") or outcome == "cancelled":
				break
			controller._physics_process(1.0 / MatchConstants.PLAYER_SIMULATION_HZ)
		if str(expected["receiverOutcome"]) == "none":
			assert_eq(controller.pass_last_outcome, "cancelled", str(fixture["id"]))
			assert_true(controller.ball.state == MatchConstants.BALL_STATE_CARRIED)
		else:
			assert_eq(controller.pass_last_outcome, "caught", str(fixture["id"]))
			assert_eq(controller.ball.carrier.name, expected_target, str(fixture["id"]))
	scene.queue_free()
	await get_tree().process_frame

func test_inf_04_spill_direction_is_relative_to_both_attack_directions() -> void:
	assert_eq(PassingSystem.spill_direction(Vector2(20.0, 0.0), Vector2.RIGHT), "forward")
	assert_eq(PassingSystem.spill_direction(Vector2(-20.0, 0.0), Vector2.RIGHT), "backward")
	assert_eq(PassingSystem.spill_direction(Vector2(0.0, 20.0), Vector2.RIGHT), "sideways")
	assert_eq(PassingSystem.spill_direction(Vector2(-20.0, 0.0), Vector2.LEFT), "forward")
	assert_eq(PassingSystem.spill_direction(Vector2(20.0, 0.0), Vector2.LEFT), "backward")

func _create_match() -> Node2D:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	return scene

func _disable_player_physics(controller: MatchController) -> void:
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)

func _move_team_away_from(
	controller: MatchController,
	keep_one: RugbyPlayer,
	keep_two: RugbyPlayer = null
) -> void:
	for player: RugbyPlayer in controller.players:
		if player == keep_one or player == keep_two or player == controller.controlled_player:
			continue
		player.global_position = PitchModel.meters_to_px(Vector2(5.0, 5.0))

func _seed_for_second_roll_below(probability: float) -> int:
	var source: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_value: int in range(1, 100000):
		source.seed = seed_value
		source.randf()
		if source.randf() < probability:
			return seed_value
	assert_true(false, "Could not find a deterministic seed for the requested test roll")
	return 1

func _seed_for_second_roll_above(probability: float) -> int:
	var source: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_value: int in range(1, 100000):
		source.seed = seed_value
		source.randf()
		if source.randf() > probability:
			return seed_value
	assert_true(false, "Could not find a deterministic seed for the requested test roll")
	return 1
