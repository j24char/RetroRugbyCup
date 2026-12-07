extends GutTest

# TKL-02/TKL-03/TKL-06 pure model tests.

func _tackler(tackling: float = 60.0, strength: float = 60.0) -> Dictionary:
	return {"tackling": tackling, "strength": strength, "agility": 60.0, "speed": 60.0, "stamina": 100.0}

func _carrier(strength: float = 60.0, agility: float = 60.0, speed: float = 60.0) -> Dictionary:
	return {"tackling": 60.0, "strength": strength, "agility": agility, "speed": speed, "stamina": 100.0}

func _p(tackler: Dictionary, carrier: Dictionary, approach: TackleModel.Approach = TackleModel.Approach.SIDE, count: int = 1) -> float:
	return TackleModel.success_probability(tackler, carrier, approach, count)

func test_tkl_02_probability_rises_with_tackler_tackling_and_strength() -> void:
	assert_gt(_p(_tackler(80.0), _carrier()), _p(_tackler(40.0), _carrier()))
	assert_gt(_p(_tackler(60.0, 80.0), _carrier()), _p(_tackler(60.0, 40.0), _carrier()))

func test_tkl_02_probability_falls_with_carrier_strength_agility_speed() -> void:
	var base: float = _p(_tackler(), _carrier())
	assert_lt(_p(_tackler(), _carrier(80.0)), base)
	assert_lt(_p(_tackler(), _carrier(60.0, 80.0)), base)
	assert_lt(_p(_tackler(), _carrier(60.0, 60.0, 80.0)), base)

func test_tkl_02_front_on_beats_side_beats_rear_and_more_tacklers_help() -> void:
	var front: float = _p(_tackler(), _carrier(), TackleModel.Approach.FRONT)
	var side: float = _p(_tackler(), _carrier(), TackleModel.Approach.SIDE)
	var rear: float = _p(_tackler(), _carrier(), TackleModel.Approach.REAR)
	assert_gt(front, side)
	assert_gt(side, rear)
	assert_gt(_p(_tackler(), _carrier(), TackleModel.Approach.SIDE, 2), side)
	assert_gt(_p(_tackler(), _carrier(), TackleModel.Approach.SIDE, 3), _p(_tackler(), _carrier(), TackleModel.Approach.SIDE, 2))

func test_tkl_02_approach_classification_uses_carrier_heading() -> void:
	assert_eq(TackleModel.classify_approach(Vector2.RIGHT, Vector2(1.0, 0.1)), TackleModel.Approach.FRONT)
	assert_eq(TackleModel.classify_approach(Vector2.RIGHT, Vector2(0.0, 1.0)), TackleModel.Approach.SIDE)
	assert_eq(TackleModel.classify_approach(Vector2.RIGHT, Vector2(-1.0, 0.2)), TackleModel.Approach.REAR)
	assert_eq(TackleModel.classify_approach(Vector2.LEFT, Vector2(-1.0, 0.0)), TackleModel.Approach.FRONT)
	assert_eq(TackleModel.classify_approach(Vector2.LEFT, Vector2(1.0, 0.0)), TackleModel.Approach.REAR)

func test_tkl_02_probability_always_clamped_and_stamina_adjusted() -> void:
	for tackling: float in [1.0, 50.0, 100.0]:
		for strength: float in [1.0, 100.0]:
			for carrier_value: float in [1.0, 100.0]:
				for approach: int in [0, 1, 2]:
					for count: int in [1, 4]:
						var value: float = _p(_tackler(tackling, strength), _carrier(carrier_value, carrier_value, carrier_value), approach as TackleModel.Approach, count)
						assert_between(value, MatchConstants.TACKLE_MIN_PROBABILITY, MatchConstants.TACKLE_MAX_PROBABILITY)
	var tired: Dictionary = _carrier(80.0, 80.0, 80.0)
	tired["stamina"] = 0.0
	assert_gt(_p(_tackler(), tired), _p(_tackler(), _carrier(80.0, 80.0, 80.0)), "ATT-02: a tired carrier is easier to tackle")

func test_tkl_02_rolls_are_deterministic_per_seed() -> void:
	var first: Array[float] = []
	var second: Array[float] = []
	for run: int in range(2):
		var source: RandomNumberGenerator = RandomNumberGenerator.new()
		source.seed = 4242
		var rng: MatchRng = MatchRng.new()
		rng.configure(source)
		for _index: int in range(20):
			(first if run == 0 else second).append(rng.randf())
	assert_eq(first, second)

func test_tkl_03_sidestep_window_scales_with_agility_and_requires_perpendicular_flick() -> void:
	var slow: int = TackleModel.sidestep_window_ticks(10.0)
	var agile: int = TackleModel.sidestep_window_ticks(95.0)
	assert_gt(agile, slow)
	assert_eq(TackleModel.sidestep_window_ticks(100.0), SimTicks.from_seconds(MatchConstants.SIDESTEP_WINDOW_MAX_S))
	var to_defender: Vector2 = Vector2.RIGHT
	var contact: int = 100
	assert_true(TackleModel.sidestep_succeeds(contact - agile, contact, agile, Vector2.DOWN, to_defender), "inside window")
	assert_false(TackleModel.sidestep_succeeds(contact - agile - 1, contact, agile, Vector2.DOWN, to_defender), "too early")
	assert_false(TackleModel.sidestep_succeeds(contact + 1, contact, agile, Vector2.DOWN, to_defender), "after contact")
	assert_false(TackleModel.sidestep_succeeds(contact - 2, contact, agile, Vector2.RIGHT, to_defender), "not perpendicular")
	assert_true(TackleModel.sidestep_succeeds(contact - 2, contact, agile, Vector2.UP, Vector2.LEFT), "attack-left mirror")

func test_tkl_03_fend_is_a_strength_contest_against_a_defender_in_front() -> void:
	assert_true(TackleModel.fend_applicable(Vector2.RIGHT, Vector2(1.0, 0.2)))
	assert_false(TackleModel.fend_applicable(Vector2.RIGHT, Vector2(-1.0, 0.0)), "behind")
	assert_false(TackleModel.fend_applicable(Vector2.RIGHT, Vector2(MatchConstants.FEND_RANGE_M + 0.1, 0.0)), "out of range")
	var strong: float = TackleModel.fend_probability(_carrier(95.0), _tackler(30.0, 30.0))
	var weak: float = TackleModel.fend_probability(_carrier(20.0), _tackler(90.0, 90.0))
	assert_gt(strong, weak)
	assert_eq(strong, MatchConstants.FEND_MAX_PROBABILITY)
	assert_eq(weak, MatchConstants.FEND_MIN_PROBABILITY)

func test_tkl_06_collision_payload_has_injury_check_data() -> void:
	var payload: Dictionary = TackleModel.collision_payload("t", "c", Vector2(-4.0, 0.0), Vector2(5.0, 0.0), 80.0, 50.0, Vector2(50.0, 35.0), 12)
	assert_eq(payload["tackler_id"], "t")
	assert_eq(payload["carrier_id"], "c")
	assert_eq(payload["relative_velocity_mps"], Vector2(-9.0, 0.0))
	assert_almost_eq(float(payload["heading_dot"]), -1.0, 0.0001)
	assert_eq(payload["strength_diff"], 30.0)
	assert_eq(payload["tick"], 12)
