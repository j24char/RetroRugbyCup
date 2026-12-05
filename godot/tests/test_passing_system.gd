extends GutTest

const SCENARIO_DIR: String = "res://tests/scenarios/passing"

func test_pas_07_hold_distance_boundaries_and_clamping() -> void:
	assert_eq(PassingSystem.hold_distance_m(0.0), 0.0)
	assert_eq(PassingSystem.hold_distance_m(MatchConstants.PASS_TAP_MAX_S), 0.0)
	assert_almost_eq(
		PassingSystem.hold_distance_m(
			(MatchConstants.PASS_TAP_MAX_S + MatchConstants.PASS_HOLD_FULL_S) * 0.5
		),
		(MatchConstants.PASS_MIN_M + MatchConstants.PASS_MAX_M) * 0.5,
		0.0001
	)
	assert_eq(PassingSystem.hold_distance_m(MatchConstants.PASS_HOLD_FULL_S), MatchConstants.PASS_MAX_M)
	assert_eq(PassingSystem.hold_distance_m(MatchConstants.PASS_HOLD_FULL_S + 1.0), MatchConstants.PASS_MAX_M)

func test_pas_02_forward_tolerance_and_player_flags() -> void:
	var passer: Dictionary = _player("passer", Vector2(50.0, 35.0))
	var inside: Dictionary = _player("inside", Vector2(50.5, 37.0))
	var outside: Dictionary = _player("outside", Vector2(50.5001, 37.0))
	var grounded: Dictionary = _player("grounded", Vector2(49.0, 35.0), true)
	var injured: Dictionary = _player("injured", Vector2(48.0, 35.0), false, true)
	var self_candidate: Dictionary = passer.duplicate(true)
	var candidates: Array[Dictionary] = [self_candidate, inside, outside, grounded, injured]
	var result: Dictionary = PassingSystem.select_target(
		passer,
		candidates,
		Vector2.RIGHT,
		Vector2(1.0, 0.5),
		0.2
	)
	assert_eq(result["target_id"], "inside")
	var reasons: Dictionary = {}
	for candidate: Dictionary in result["candidates"]:
		reasons[candidate["id"]] = candidate["reason"]
	assert_eq(reasons["passer"], "passer")
	assert_eq(reasons["outside"], "forward")
	assert_eq(reasons["grounded"], "grounded")
	assert_eq(reasons["injured"], "injured")

func test_pas_02_forward_joystick_uses_lateral_component() -> void:
	var passer: Dictionary = _player("passer", Vector2(50.0, 35.0))
	var lower: Dictionary = _player("lower", Vector2(49.0, 38.0))
	var upper: Dictionary = _player("upper", Vector2(49.0, 32.0))
	var result: Dictionary = PassingSystem.select_target(
		passer,
		[lower, upper],
		Vector2.RIGHT,
		Vector2(1.0, 0.6),
		0.2
	)
	assert_eq(result["target_id"], "lower")
	assert_almost_eq(result["aim_direction"].x, 0.0, 0.0001)
	assert_almost_eq(result["aim_direction"].y, 1.0, 0.0001)

func test_pas_02_cone_widens_from_50_to_90_to_180_degrees() -> void:
	var passer: Dictionary = _player("passer", Vector2(50.0, 35.0))
	var needs_90: Dictionary = _player("needs-90", Vector2(45.0, 31.0))
	var result_90: Dictionary = PassingSystem.select_target(
		passer,
		[needs_90],
		Vector2.RIGHT,
		Vector2.LEFT,
		0.2
	)
	assert_eq(result_90["target_id"], "needs-90")
	assert_eq(result_90["cone_degrees"], 90.0)
	var needs_180: Dictionary = _player("needs-180", Vector2(45.0, 25.0))
	var result_180: Dictionary = PassingSystem.select_target(
		passer,
		[needs_180],
		Vector2.RIGHT,
		Vector2.LEFT,
		0.2
	)
	assert_eq(result_180["target_id"], "needs-180")
	assert_eq(result_180["cone_degrees"], 180.0)

func test_pas_02_no_eligible_target_cancels_and_attack_left_is_mirrored() -> void:
	var passer: Dictionary = _player("passer", Vector2(50.0, 35.0))
	var forward: Dictionary = _player("forward", Vector2(55.0, 35.0))
	var cancelled: Dictionary = PassingSystem.select_target(
		passer,
		[forward],
		Vector2.RIGHT,
		Vector2.RIGHT,
		0.1
	)
	assert_true(cancelled["cancelled"])
	var attack_left_passer: Dictionary = _player("left-passer", Vector2(50.0, 35.0))
	var backward: Dictionary = _player("backward", Vector2(54.0, 35.0))
	var result: Dictionary = PassingSystem.select_target(
		attack_left_passer,
		[backward],
		Vector2.LEFT,
		Vector2.RIGHT,
		0.1
	)
	assert_eq(result["target_id"], "backward")

func test_pas_02_tie_break_prefers_candidate_nearer_to_passer() -> void:
	var passer: Dictionary = _player("passer", Vector2(50.0, 35.0))
	var nearer: Dictionary = _player("nearer", Vector2(35.0, 35.0))
	var farther: Dictionary = _player("farther", Vector2(30.0, 35.0))
	var result: Dictionary = PassingSystem.select_target(
		passer,
		[farther, nearer],
		Vector2.RIGHT,
		Vector2.LEFT,
		0.375
	)
	assert_eq(result["target_id"], "nearer")

func test_pas_08_request_pass_uses_same_forward_filter() -> void:
	var passer: Dictionary = _player("passer", Vector2(50.0, 35.0))
	var valid: Dictionary = _player("valid", Vector2(40.0, 35.0))
	var forward: Dictionary = _player("forward", Vector2(55.0, 35.0))
	var result: Dictionary = PassingSystem.request_pass(
		passer,
		[valid, forward],
		Vector2.RIGHT,
		10.0,
		Vector2.LEFT
	)
	assert_eq(result["target_id"], "valid")
	assert_lte(
		(result["target"]["position_px"] - passer["position_px"]).dot(Vector2.RIGHT),
		MatchConstants.PASS_FORWARD_TOLERANCE_PX
	)

func test_pas_06_seeded_fuzz_never_selects_forward_receiver() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 91027
	for case_index: int in range(1000):
		var attack_dir: Vector2 = Vector2.RIGHT if case_index % 2 == 0 else Vector2.LEFT
		var passer_position: Vector2 = Vector2(
			random.randf_range(250.0, 2200.0),
			random.randf_range(120.0, 820.0)
		)
		var passer: Dictionary = _player("passer", Vector2.ZERO)
		passer["position_px"] = passer_position
		var candidates: Array[Dictionary] = []
		for candidate_index: int in range(8):
			var candidate: Dictionary = _player(
				"candidate-%d" % candidate_index,
				Vector2.ZERO
			)
			candidate["position_px"] = passer_position + Vector2(
				random.randf_range(-500.0, 500.0),
				random.randf_range(-500.0, 500.0)
			)
			candidates.append(candidate)
		var result: Dictionary = PassingSystem.select_target(
			passer,
			candidates,
			attack_dir,
			Vector2(
				random.randf_range(-1.0, 1.0),
				random.randf_range(-1.0, 1.0)
			),
			random.randf_range(0.0, MatchConstants.PASS_HOLD_FULL_S)
		)
		if not bool(result["cancelled"]):
			var delta: Vector2 = result["target"]["position_px"] - passer_position
			assert_lte(
				delta.dot(attack_dir),
				MatchConstants.PASS_FORWARD_TOLERANCE_PX,
				"Forward target selected in fuzz case %d" % case_index
			)

func test_pas_04_accuracy_and_interception_curves_are_monotonic_and_bounded() -> void:
	var short_error: float = PassingSystem.accuracy_error_degrees(5.0, 50.0)
	var long_error: float = PassingSystem.accuracy_error_degrees(30.0, 50.0)
	assert_gt(long_error, short_error)
	assert_gt(
		PassingSystem.accuracy_error_degrees(30.0, 50.0),
		PassingSystem.accuracy_error_degrees(30.0, 90.0)
	)
	var defender_slow: Dictionary = {"agility": 20.0, "speed": 20.0}
	var defender_fast: Dictionary = {"agility": 90.0, "speed": 90.0}
	var short_intercept: float = PassingSystem.interception_probability(5.0, defender_slow)
	var long_intercept: float = PassingSystem.interception_probability(30.0, defender_slow)
	assert_gte(short_intercept, 0.0)
	assert_lte(long_intercept, 1.0)
	assert_gt(long_intercept, short_intercept)
	assert_gt(
		PassingSystem.interception_probability(30.0, defender_fast),
		PassingSystem.interception_probability(30.0, defender_slow)
	)
	assert_gt(
		PassingSystem.pass_speed_px_s(5.0, 50.0),
		PassingSystem.pass_speed_px_s(30.0, 50.0)
	)

func test_pas_04_match_rng_repeats_rolls_for_same_seed() -> void:
	var first_source: RandomNumberGenerator = RandomNumberGenerator.new()
	var second_source: RandomNumberGenerator = RandomNumberGenerator.new()
	first_source.seed = 341
	second_source.seed = 341
	var first_rng: MatchRng = MatchRng.new()
	var second_rng: MatchRng = MatchRng.new()
	first_rng.configure(first_source)
	second_rng.configure(second_source)
	for _roll: int in range(20):
		assert_eq(first_rng.randf(), second_rng.randf())

func test_dev_05_all_fifteen_passing_scenarios_match_and_mirror() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(SCENARIO_DIR)
	files.sort()
	assert_eq(files.size(), 15)
	for file_name: String in files:
		if not file_name.ends_with(".json"):
			continue
		var fixture: Dictionary = PassingScenarioRunner.load_fixture(
			SCENARIO_DIR.path_join(file_name)
		)
		var data: Dictionary = PassingScenarioRunner.targeting_data(fixture)
		var result: Dictionary = _run_fixture(data)
		var expected_id: String = str(data["expected"]["targetId"])
		assert_eq(
			"cancelled" if bool(result["cancelled"]) else str(result["target_id"]),
			expected_id,
			"Scenario " + str(fixture["id"])
		)
		var mirrored: Dictionary = _mirror_targeting_data(data)
		var mirror_result: Dictionary = _run_fixture(mirrored)
		assert_eq(
			"cancelled" if bool(mirror_result["cancelled"]) else str(mirror_result["target_id"]),
			expected_id,
			"Mirrored scenario " + str(fixture["id"])
		)

func _run_fixture(data: Dictionary) -> Dictionary:
	var scripted: Dictionary = data["scripted_input"]
	if str(scripted.get("api", "")) == "request_pass":
		return PassingSystem.request_pass(
			data["passer"],
			data["candidates"],
			data["attack_dir"],
			float(scripted["targetDistanceM"]),
			Vector2(float(scripted["direction"][0]), float(scripted["direction"][1]))
		)
	return PassingSystem.select_target(
		data["passer"],
		data["candidates"],
		data["attack_dir"],
		Vector2(float(scripted["joystick"][0]), float(scripted["joystick"][1])),
		float(scripted["holdSeconds"])
	)

func _mirror_targeting_data(data: Dictionary) -> Dictionary:
	var mirrored: Dictionary = data.duplicate(true)
	mirrored["attack_dir"] = -data["attack_dir"]
	mirrored["passer"]["position_px"] = _reflect_x(data["passer"]["position_px"])
	for candidate: Dictionary in mirrored["candidates"]:
		candidate["position_px"] = _reflect_x(candidate["position_px"])
	var scripted: Dictionary = mirrored["scripted_input"]
	if scripted.has("joystick"):
		scripted["joystick"][0] = -float(scripted["joystick"][0])
	if scripted.has("direction"):
		scripted["direction"][0] = -float(scripted["direction"][0])
	return mirrored

func _reflect_x(position_px: Vector2) -> Vector2:
	var center_px: float = AxisHelpers.m_to_px_x(MatchConstants.HALFWAY_LINE_M)
	return Vector2(center_px * 2.0 - position_px.x, position_px.y)

func _player(
	player_id: String,
	position_m: Vector2,
	grounded: bool = false,
	injured: bool = false
) -> Dictionary:
	return {
		"id": player_id,
		"team_side": "home",
		"position_px": PitchModel.meters_to_px(position_m),
		"grounded": grounded,
		"injured": injured,
		"agility": 50.0,
		"speed": 50.0
	}
