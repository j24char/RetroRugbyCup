extends GutTest

# REC-01/02, TKL-11 failure rates, CTL-01 hysteresis and SWITCH cycling.

func _rng(seed_value: int) -> MatchRng:
	var source: RandomNumberGenerator = RandomNumberGenerator.new()
	source.seed = seed_value
	var rng: MatchRng = MatchRng.new()
	rng.configure(source)
	return rng

func _candidates(direction: int, overrides: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for number: int in range(1, 16):
		var position: Vector2 = Vector2(50.0 - float(direction) * (2.0 + float(number)), 35.0 + float(number % 3))
		result.append({
			"id": "home_%02d" % number,
			"position_number": number,
			"position_m": overrides.get("pos_%d" % number, position),
			"available": not overrides.has("down_%d" % number)
		})
	return result

func test_rec_01_02_priority_for_both_attack_directions() -> void:
	for direction: int in [1, -1]:
		var ball: Vector2 = Vector2(50.0 - float(direction) * 0.6, 35.0)
		var nine: Dictionary = RecoverySystem.pick(_candidates(direction, {}), ball, _rng(1))
		assert_eq(nine["id"], "home_09", "(a) the 9 recovers")
		var ten: Dictionary = RecoverySystem.pick(_candidates(direction, {"down_9": true}), ball, _rng(1))
		assert_eq(ten["id"], "home_10", "(b) the 9 is the tackled player")
		var near_position: Vector2 = ball + Vector2(-float(direction) * 1.0, 0.5)
		var nearest: Dictionary = RecoverySystem.pick(
			_candidates(direction, {"down_9": true, "down_10": true, "pos_14": near_position}), ball, _rng(1)
		)
		assert_eq(nearest["id"], "home_14", "(c) nearest standing unbound teammate")
		assert_eq(nearest["reason"], RecoverySystem.REASON_NEAREST)

func test_rec_02_nearest_ties_use_the_seeded_rng() -> void:
	var ball: Vector2 = Vector2(50.0, 35.0)
	var candidates: Array[Dictionary] = [
		{"id": "a", "position_number": 4, "position_m": ball + Vector2(1.0, 0.0), "available": true},
		{"id": "b", "position_number": 5, "position_m": ball + Vector2(-1.0, 0.0), "available": true}
	]
	var picks: Dictionary = {}
	for seed_value: int in range(1, 40):
		var first: String = str(RecoverySystem.pick(candidates, ball, _rng(seed_value))["id"])
		assert_eq(str(RecoverySystem.pick(candidates, ball, _rng(seed_value))["id"]), first, "deterministic per seed")
		picks[first] = true
	assert_eq(picks.size(), 2, "both tied players can be chosen")

func test_rec_01_cpu_pickup_delay_in_range_and_deterministic() -> void:
	for seed_value: int in range(1, 300):
		var delay: int = RecoverySystem.cpu_pickup_delay_ticks(_rng(seed_value))
		assert_between(delay, 30, 120)
		assert_eq(RecoverySystem.cpu_pickup_delay_ticks(_rng(seed_value)), delay)

func test_tkl_11_ai_roll_away_failure_rates_by_difficulty() -> void:
	var rng: MatchRng = _rng(99)
	var runs: int = 20000
	for difficulty: String in ["hard", "normal", "easy"]:
		var probability: float = RecoverySystem.roll_away_failure_probability(difficulty)
		var failures: int = 0
		for _index: int in range(runs):
			if rng.randf() < probability:
				failures += 1
		var rate: float = float(failures) / float(runs)
		var tolerance: float = 4.0 * sqrt(probability * (1.0 - probability) / float(runs))
		assert_almost_eq(rate, probability, tolerance, difficulty)
	assert_eq(RecoverySystem.roll_away_failure_probability("hard"), 0.02)
	assert_eq(RecoverySystem.roll_away_failure_probability("normal"), 0.06)
	assert_eq(RecoverySystem.roll_away_failure_probability("easy"), 0.12)

func _defenders(positions: Array[Vector2]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in range(positions.size()):
		result.append({"id": "d%d" % index, "position_m": positions[index], "available": true})
	return result

func test_ctl_01_auto_switch_hysteresis_prevents_flicker() -> void:
	var target: Vector2 = Vector2(50.0, 35.0)
	var hold: int = SimTicks.from_seconds(MatchConstants.CTL_SWITCH_MIN_HOLD_S)
	var close_call: Array[Dictionary] = _defenders([Vector2(53.0, 35.0), Vector2(52.0, 35.0)])
	assert_eq(ControlSwitchModel.auto_select(close_call, target, "d0", hold + 1), "d0", "1 m better is within hysteresis")
	var clear: Array[Dictionary] = _defenders([Vector2(56.0, 35.0), Vector2(51.0, 35.0)])
	assert_eq(ControlSwitchModel.auto_select(clear, target, "d0", hold + 1), "d1", "5 m better switches")
	assert_eq(ControlSwitchModel.auto_select(clear, target, "d0", hold - 1), "d0", "minimum hold time")
	clear[0]["available"] = false
	assert_eq(ControlSwitchModel.auto_select(clear, target, "d0", 0), "d1", "unavailable current switches at once")

func test_ctl_01_switch_cycles_through_defenders_by_distance() -> void:
	var target: Vector2 = Vector2(50.0, 35.0)
	var defenders: Array[Dictionary] = _defenders([Vector2(58.0, 35.0), Vector2(51.0, 35.0), Vector2(54.0, 35.0)])
	assert_eq(ControlSwitchModel.cycle_select(defenders, target, 0), "d1")
	assert_eq(ControlSwitchModel.cycle_select(defenders, target, 1), "d2")
	assert_eq(ControlSwitchModel.cycle_select(defenders, target, 2), "d0")
	assert_eq(ControlSwitchModel.cycle_select(defenders, target, 3), "d1", "wraps")
