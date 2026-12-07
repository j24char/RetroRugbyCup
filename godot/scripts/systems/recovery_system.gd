class_name RecoverySystem
extends RefCounted

# REC-01/02 recoverer selection (pure). Candidates are dictionaries:
#   {"id": String, "position_number": int, "position_m": Vector2, "available": bool}
# "available" is false when the player is grounded, injured, bound in the ruck, or the tackler.
# Priority: the 9; if the 9 is the tackled player (or otherwise unavailable) the 10; otherwise
# the nearest standing, unbound teammate to the ball. Nearest ties use the seeded MatchRng.

const REASON_SCRUM_HALF: String = "9 (scrum-half) of the team in possession"
const REASON_FLY_HALF: String = "10 (fly-half): the 9 is unavailable"
const REASON_NEAREST: String = "nearest standing unbound teammate: 9 and 10 unavailable"
const REASON_NONE: String = "no eligible teammate"

static func pick(candidates: Array[Dictionary], ball_m: Vector2, rng: MatchRng) -> Dictionary:
	for preferred: Array in [[9, REASON_SCRUM_HALF], [10, REASON_FLY_HALF]]:
		for candidate: Dictionary in candidates:
			if int(candidate["position_number"]) == int(preferred[0]) and bool(candidate["available"]):
				return {"id": str(candidate["id"]), "reason": str(preferred[1])}
	var nearest: Array[Dictionary] = []
	var nearest_distance: float = INF
	for candidate: Dictionary in candidates:
		if not bool(candidate["available"]):
			continue
		var distance: float = (candidate["position_m"] as Vector2).distance_to(ball_m)
		if distance < nearest_distance - MatchConstants.RECOVERY_DISTANCE_TIE_EPSILON_M:
			nearest_distance = distance
			nearest.clear()
			nearest.append(candidate)
		elif absf(distance - nearest_distance) <= MatchConstants.RECOVERY_DISTANCE_TIE_EPSILON_M:
			nearest.append(candidate)
	if nearest.is_empty():
		return {"id": "", "reason": REASON_NONE}
	var index: int = 0
	if nearest.size() > 1 and rng != null:
		index = rng.randi_range(0, nearest.size() - 1)
	return {"id": str(nearest[index]["id"]), "reason": REASON_NEAREST}

static func cpu_pickup_delay_ticks(rng: MatchRng) -> int:
	return SimTicks.from_seconds(rng.randf_range(
		MatchConstants.CPU_PICKUP_DELAY_MIN_S,
		MatchConstants.CPU_PICKUP_DELAY_MAX_S
	))

static func roll_away_failure_probability(difficulty: String) -> float:
	match difficulty:
		"hard":
			return MatchConstants.ROLL_AWAY_FAIL_HARD
		"easy":
			return MatchConstants.ROLL_AWAY_FAIL_EASY
	return MatchConstants.ROLL_AWAY_FAIL_NORMAL
