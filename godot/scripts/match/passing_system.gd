class_name PassingSystem
extends RefCounted

static func hold_distance_m(hold_duration_s: float) -> float:
	if hold_duration_s <= MatchConstants.PASS_TAP_MAX_S:
		return 0.0
	var hold_fraction: float = clampf(
		(hold_duration_s - MatchConstants.PASS_TAP_MAX_S)
			/ (MatchConstants.PASS_HOLD_FULL_S - MatchConstants.PASS_TAP_MAX_S),
		0.0,
		1.0
	)
	return lerpf(MatchConstants.PASS_MIN_M, MatchConstants.PASS_MAX_M, hold_fraction)

static func select_target(
	passer: Dictionary,
	candidates: Array[Dictionary],
	attack_dir: Vector2,
	joystick: Vector2,
	hold_duration_s: float
) -> Dictionary:
	var target_distance_m: float = hold_distance_m(hold_duration_s)
	return _select_at_distance(
		passer,
		candidates,
		attack_dir,
		joystick,
		target_distance_m,
		hold_duration_s
	)

static func request_pass(
	passer: Dictionary,
	candidates: Array[Dictionary],
	attack_dir: Vector2,
	target_distance_m: float,
	direction: Vector2
) -> Dictionary:
	return _select_at_distance(
		passer,
		candidates,
		attack_dir,
		direction,
		maxf(target_distance_m, 0.0),
		-1.0
	)

static func accuracy_error_degrees(distance_m: float, passing: float) -> float:
	var distance_fraction: float = clampf(distance_m / MatchConstants.PASS_MAX_M, 0.0, 1.0)
	var rating_error: float = (
		MatchConstants.PASS_ACCURACY_BASE_ERROR_DEG
		+ maxf(0.0, 100.0 - passing) * MatchConstants.PASS_ACCURACY_ATTRIBUTE_ERROR_DEG
	)
	return rating_error * pow(distance_fraction, MatchConstants.PASS_ACCURACY_DISTANCE_EXPONENT)

static func pass_speed_px_s(distance_m: float, passing: float) -> float:
	return maxf(
		MatchConstants.PASS_SPEED_PX_S
			+ passing * MatchConstants.PASS_SPEED_PASSING_SCALE
			- distance_m * MatchConstants.PASS_SPEED_DISTANCE_LOSS_PX_S_PER_M,
		MatchConstants.PASS_SPEED_MIN_PX_S
	)

static func flight_duration_s(distance_px: float, distance_m: float, passing: float) -> float:
	return distance_px / pass_speed_px_s(distance_m, passing)

static func interception_probability(distance_m: float, defender: Dictionary) -> float:
	var attribute_mean: float = (
		float(defender.get("agility", 0.0)) + float(defender.get("speed", 0.0))
	) / 200.0
	var distance_fraction: float = clampf(distance_m / MatchConstants.PASS_MAX_M, 0.0, 1.0)
	return clampf(
		MatchConstants.PASS_INTERCEPT_BASE_PROBABILITY
			+ distance_fraction * MatchConstants.PASS_INTERCEPT_DISTANCE_SCALE
			* (0.5 + attribute_mean * MatchConstants.PASS_INTERCEPT_DEFENDER_ATTRIBUTE_SCALE),
		0.0,
		1.0
	)

static func catch_probability(
	accuracy_error_deg: float,
	agility: float,
	pressure_distance_m: float
) -> float:
	var pressure: float = 1.0 - clampf(
		pressure_distance_m / MatchConstants.CATCH_PRESSURE_RADIUS_M,
		0.0,
		1.0
	)
	return clampf(
		MatchConstants.PASS_CATCH_BASE_CHANCE
			- accuracy_error_deg * MatchConstants.PASS_CATCH_ACCURACY_PENALTY
			+ agility * MatchConstants.PASS_CATCH_AGILITY_BONUS
			- pressure * MatchConstants.PASS_CATCH_PRESSURE_PENALTY,
		MatchConstants.PASS_MIN_CATCH_CHANCE,
		0.99
	)

static func spill_direction(spill_delta_px: Vector2, attack_dir: Vector2) -> String:
	var forward_component: float = spill_delta_px.x * (1.0 if attack_dir.x >= 0.0 else -1.0)
	if forward_component > MatchConstants.PASS_FORWARD_TOLERANCE_PX:
		return "forward"
	if forward_component < -MatchConstants.PASS_FORWARD_TOLERANCE_PX:
		return "backward"
	return "sideways"

static func distance_m_between_px(first_px: Vector2, second_px: Vector2) -> float:
	var first_m: Vector2 = PitchModel.px_to_m(first_px)
	var second_m: Vector2 = PitchModel.px_to_m(second_px)
	return first_m.distance_to(second_m)

static func _select_at_distance(
	passer: Dictionary,
	candidates: Array[Dictionary],
	attack_dir: Vector2,
	joystick: Vector2,
	target_distance_m: float,
	hold_duration_s: float
) -> Dictionary:
	var attack: Vector2 = Vector2.LEFT if attack_dir.x < 0.0 else Vector2.RIGHT
	var passer_position: Vector2 = passer.get("position_px", Vector2.ZERO)
	var evaluation: Array[Dictionary] = _evaluate_candidates(passer, candidates, attack, passer_position)
	var aim_direction: Vector2 = _resolve_aim_direction(joystick, attack, evaluation, passer_position)
	for cone_degrees: float in MatchConstants.PASS_CONE_WIDENING_DEGREES:
		var selected: Dictionary = {}
		var selected_error: float = INF
		var selected_distance: float = INF
		for candidate: Dictionary in evaluation:
			candidate["cone_degrees"] = cone_degrees
			candidate["in_cone"] = false
			if not bool(candidate["eligible"]):
				continue
			var delta: Vector2 = candidate["position_px"] - passer_position
			if delta.is_zero_approx():
				candidate["reason"] = "same_position"
				continue
			var angle_degrees: float = rad_to_deg(
				absf(aim_direction.angle_to(delta.normalized()))
			)
			candidate["angle_degrees"] = angle_degrees
			if angle_degrees > cone_degrees * 0.5:
				candidate["reason"] = "outside_cone"
				continue
			candidate["in_cone"] = true
			candidate["reason"] = "eligible"
			var candidate_distance: float = float(candidate["distance_m"])
			var distance_error: float = absf(candidate_distance - target_distance_m)
			if (
				selected.is_empty()
				or distance_error < selected_error - MatchConstants.PASS_SELECTION_TIE_EPSILON
				or (
					is_equal_approx(distance_error, selected_error)
					and candidate_distance < selected_distance
				)
			):
				selected = candidate
				selected_error = distance_error
				selected_distance = candidate_distance
		if not selected.is_empty():
			return {
				"target": selected,
				"target_id": str(selected["id"]),
				"target_distance_m": selected_distance,
				"requested_distance_m": target_distance_m,
				"hold_duration_s": hold_duration_s,
				"aim_direction": aim_direction,
				"cone_degrees": cone_degrees,
				"candidates": evaluation,
				"cancelled": false
			}
	return {
		"target": {},
		"target_id": "",
		"target_distance_m": 0.0,
		"requested_distance_m": target_distance_m,
		"hold_duration_s": hold_duration_s,
		"aim_direction": aim_direction,
		"cone_degrees": 180.0,
		"candidates": evaluation,
		"cancelled": true
	}

static func _evaluate_candidates(
	passer: Dictionary,
	candidates: Array[Dictionary],
	attack_dir: Vector2,
	passer_position: Vector2
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for candidate_data: Dictionary in candidates:
		var candidate: Dictionary = candidate_data.duplicate(true)
		var candidate_position: Vector2 = candidate.get("position_px", Vector2.ZERO)
		var delta: Vector2 = candidate_position - passer_position
		candidate["distance_m"] = distance_m_between_px(passer_position, candidate_position)
		candidate["forward_component_px"] = delta.dot(attack_dir)
		candidate["eligible"] = false
		candidate["in_cone"] = false
		if str(candidate.get("id", "")) == str(passer.get("id", "")):
			candidate["reason"] = "passer"
		elif str(candidate.get("team_side", "")) != str(passer.get("team_side", "")):
			candidate["reason"] = "opponent"
		elif bool(candidate.get("grounded", false)):
			candidate["reason"] = "grounded"
		elif bool(candidate.get("injured", false)):
			candidate["reason"] = "injured"
		elif float(candidate["forward_component_px"]) > MatchConstants.PASS_FORWARD_TOLERANCE_PX:
			candidate["reason"] = "forward"
		else:
			candidate["eligible"] = true
			candidate["reason"] = "eligible"
		result.append(candidate)
	return result

static func _resolve_aim_direction(
	joystick: Vector2,
	attack_dir: Vector2,
	candidates: Array[Dictionary],
	passer_position: Vector2
) -> Vector2:
	var direction: Vector2 = joystick
	if direction.length() < MatchConstants.JOY_DEADZONE:
		direction = _default_lateral_direction(candidates, attack_dir, passer_position)
	else:
		direction = direction.normalized()
	if direction.dot(attack_dir) > 0.0:
		if absf(direction.y) > MatchConstants.PASS_DIRECTION_EPSILON:
			direction = Vector2(0.0, signf(direction.y))
		else:
			direction = -attack_dir
	return direction.normalized()

static func _default_lateral_direction(
	candidates: Array[Dictionary],
	attack_dir: Vector2,
	passer_position: Vector2
) -> Vector2:
	var nearest: Dictionary = {}
	var nearest_distance: float = INF
	for candidate: Dictionary in candidates:
		if not bool(candidate["eligible"]):
			continue
		var distance_m: float = float(candidate["distance_m"])
		if distance_m < nearest_distance:
			nearest = candidate
			nearest_distance = distance_m
	if not nearest.is_empty():
		var lateral: float = (
			nearest["position_px"].y - passer_position.y
		)
		if absf(lateral) > MatchConstants.PASS_DIRECTION_EPSILON:
			return Vector2(0.0, signf(lateral))
	return -attack_dir
