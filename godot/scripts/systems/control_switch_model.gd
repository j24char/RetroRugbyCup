class_name ControlSwitchModel
extends RefCounted

# CTL-01 defending auto-switch with hysteresis, plus manual SWITCH cycling (pure).
# Candidates: {"id": String, "position_m": Vector2, "available": bool}.

static func ranked_ids(candidates: Array[Dictionary], target_m: Vector2) -> Array[String]:
	var available: Array[Dictionary] = []
	for candidate: Dictionary in candidates:
		if bool(candidate["available"]):
			available.append(candidate)
	available.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		var left_distance: float = (left["position_m"] as Vector2).distance_to(target_m)
		var right_distance: float = (right["position_m"] as Vector2).distance_to(target_m)
		if is_equal_approx(left_distance, right_distance):
			return str(left["id"]) < str(right["id"])
		return left_distance < right_distance
	)
	var result: Array[String] = []
	for candidate: Dictionary in available:
		result.append(str(candidate["id"]))
	return result

# Returns the id to control. Keeps the current player unless it is unavailable, or another
# candidate is closer by more than CTL_SWITCH_HYSTERESIS_M and the current choice has been
# held for at least CTL_SWITCH_MIN_HOLD_S (prevents flicker).
static func auto_select(
	candidates: Array[Dictionary],
	target_m: Vector2,
	current_id: String,
	ticks_since_switch: int
) -> String:
	var ranked: Array[String] = ranked_ids(candidates, target_m)
	if ranked.is_empty():
		return current_id
	var current: Dictionary = {}
	for candidate: Dictionary in candidates:
		if str(candidate["id"]) == current_id:
			current = candidate
	if current.is_empty() or not bool(current["available"]):
		return ranked[0]
	if ranked[0] == current_id:
		return current_id
	if ticks_since_switch < SimTicks.from_seconds(MatchConstants.CTL_SWITCH_MIN_HOLD_S):
		return current_id
	var best_distance: float = INF
	for candidate: Dictionary in candidates:
		if str(candidate["id"]) == ranked[0]:
			best_distance = (candidate["position_m"] as Vector2).distance_to(target_m)
	var current_distance: float = (current["position_m"] as Vector2).distance_to(target_m)
	if current_distance - best_distance > MatchConstants.CTL_SWITCH_HYSTERESIS_M:
		return ranked[0]
	return current_id

# Manual SWITCH: the first press picks the nearest; repeated presses inside the reset window
# step down the ranking (wrapping).
static func cycle_select(
	candidates: Array[Dictionary],
	target_m: Vector2,
	cycle_index: int
) -> String:
	var ranked: Array[String] = ranked_ids(candidates, target_m)
	if ranked.is_empty():
		return ""
	return ranked[posmod(cycle_index, ranked.size())]
