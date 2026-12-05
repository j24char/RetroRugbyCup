extends GutTest

func test_att_02_max_speed_and_stamina_penalty_boundaries() -> void:
	assert_gt(MovementModel.max_speed_px_s(90.0), MovementModel.max_speed_px_s(40.0))
	assert_eq(MovementModel.initial_stamina(25.0), 75.0)
	assert_eq(MovementModel.stamina_penalty(100.0), 1.0)
	assert_eq(MovementModel.stamina_penalty(60.0), 1.0)
	assert_eq(MovementModel.stamina_penalty(0.0), MatchConstants.PLAYER_STAMINA_PENALTY_MIN)
	assert_almost_eq(MovementModel.stamina_penalty(30.0), 0.85, 0.0001)
	assert_almost_eq(MovementModel.effective_attribute(80.0, 30.0), 68.0, 0.0001)

func test_att_02_higher_agility_accelerates_and_turns_faster() -> void:
	var low_attributes: Dictionary = _attributes(70, 10, 70)
	var high_attributes: Dictionary = _attributes(70, 90, 70)
	var low_velocity: Vector2 = Vector2.ZERO
	var high_velocity: Vector2 = Vector2.ZERO
	for _tick: int in range(30):
		low_velocity = MovementModel.simulate_step(
			low_velocity, Vector2.RIGHT, 1.0, low_attributes, 100.0, 1.0 / 60.0
		)["velocity"]
		high_velocity = MovementModel.simulate_step(
			high_velocity, Vector2.RIGHT, 1.0, high_attributes, 100.0, 1.0 / 60.0
		)["velocity"]
	assert_gt(high_velocity.length(), low_velocity.length())
	assert_gt(
		MovementModel.cut_speed_factor(Vector2.RIGHT, Vector2.DOWN, 90.0),
		MovementModel.cut_speed_factor(Vector2.RIGHT, Vector2.DOWN, 10.0)
	)

func test_att_02_sprinting_drains_stamina_rest_recovers_and_velocity_is_capped() -> void:
	var attributes: Dictionary = _attributes(100, 85, 80)
	var velocity: Vector2 = Vector2.ZERO
	var stamina: float = MovementModel.initial_stamina(20.0)
	var sprint_result: Dictionary = {}
	for _tick: int in range(240):
		sprint_result = MovementModel.simulate_step(
			velocity, Vector2.RIGHT, 1.0, attributes, stamina, 1.0 / 60.0
		)
		velocity = sprint_result["velocity"]
		stamina = sprint_result["stamina"]
	assert_lt(stamina, 80.0)
	assert_lte(velocity.length(), MovementModel.max_speed_px_s(100.0, stamina) + 0.001)
	var recovered: Dictionary = MovementModel.simulate_step(
		velocity, Vector2.ZERO, 0.0, attributes, stamina, 1.0
	)
	assert_gt(recovered["stamina"], stamina)

func test_facing_8_direction_boundaries_hysteresis_and_idle_attack_direction() -> void:
	assert_eq(FacingModel.quantize(Vector2.UP), FacingModel.NORTH)
	assert_eq(FacingModel.quantize(Vector2(1.0, -1.0)), FacingModel.NORTH_EAST)
	assert_eq(FacingModel.quantize(Vector2.RIGHT), FacingModel.EAST)
	assert_eq(FacingModel.quantize(Vector2(1.0, 1.0)), FacingModel.SOUTH_EAST)
	assert_eq(FacingModel.quantize(Vector2.DOWN), FacingModel.SOUTH)
	assert_eq(FacingModel.quantize(Vector2(-1.0, 1.0)), FacingModel.SOUTH_WEST)
	assert_eq(FacingModel.quantize(Vector2.LEFT), FacingModel.WEST)
	assert_eq(FacingModel.quantize(Vector2(-1.0, -1.0)), FacingModel.NORTH_WEST)
	var within_hysteresis: Vector2 = Vector2.UP.rotated(PI / 8.0 + 0.04)
	var beyond_hysteresis: Vector2 = Vector2.UP.rotated(PI / 8.0 + 0.12)
	assert_eq(FacingModel.quantize(within_hysteresis, FacingModel.NORTH), FacingModel.NORTH)
	assert_eq(FacingModel.quantize(beyond_hysteresis, FacingModel.NORTH), FacingModel.NORTH_EAST)
	assert_eq(FacingModel.idle_facing(1), FacingModel.EAST)
	assert_eq(FacingModel.idle_facing(-1), FacingModel.WEST)

func _attributes(speed: int, agility: int, stamina: int) -> Dictionary:
	return {"speed": speed, "agility": agility, "stamina": stamina}
