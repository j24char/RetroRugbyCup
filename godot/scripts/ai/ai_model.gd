class_name AIModel
extends RefCounted

# M7 pure AI geometry and decisions (PRD 9, AI-01..12). Everything is in metres with x along
# the pitch and y across it; `attack_dir` is +1 (attacking right) or -1. MatchAI applies these
# to live players; the functions are scene-free and unit-tested.

const ECHELON_ORDER: Array[int] = [10, 12, 13]
const POD_1: Array[int] = [1, 2, 3]
const POD_2: Array[int] = [4, 5, 8]
const POD_3: Array[int] = [6, 7]

# The open side is the wider side of the pitch from the ball (more space to attack).
static func open_side(ball_y: float) -> float:
	return 1.0 if ball_y < MatchConstants.GOAL_POST_CENTER_Y_M else -1.0

static func clamp_y(y: float, is_wing: bool = false) -> float:
	if is_wing:
		return clampf(y, MatchConstants.AI_WING_MIN_Y_M, MatchConstants.AI_WING_MAX_Y_M)
	return clampf(y, MatchConstants.TOP_TOUCHLINE_M + MatchConstants.AI_FIELD_MARGIN_M, MatchConstants.BOTTOM_TOUCHLINE_M - MatchConstants.AI_FIELD_MARGIN_M)

static func clamp_x(x: float) -> float:
	return clampf(x, MatchConstants.LEFT_TRY_LINE_M - 4.0, MatchConstants.RIGHT_TRY_LINE_M + 4.0)

static func is_wing(number: int) -> bool:
	return number == 11 or number == 14

# The winger on the open side of the ball (11 on the left of the pitch in y terms when the
# team attacks right; the mapping flips with the attack direction so it is always "left wing").
static func open_wing(attack_dir: int, ball_y: float) -> int:
	var open: float = open_side(ball_y)
	# 11 is the left wing: for a team attacking +x, left is -y (top of the screen).
	var left_sign: float = -1.0 if attack_dir >= 0 else 1.0
	return 11 if open == left_sign else 14

static func blind_wing(attack_dir: int, ball_y: float) -> int:
	return 14 if open_wing(attack_dir, ball_y) == 11 else 11

# AI-04: echelon slot i (0 = first receiver) behind the ball, stepping out to the open side.
static func echelon_slot(base: Vector2, attack_dir: int, index: int, open: float) -> Vector2:
	var depth: float = MatchConstants.AI_ECHELON_FIRST_DEPTH_M + float(index) * MatchConstants.AI_ECHELON_DEPTH_STEP_M
	var width: float = MatchConstants.AI_ECHELON_FIRST_WIDTH_M + float(index) * MatchConstants.AI_ECHELON_WIDTH_STEP_M
	return Vector2(base.x - float(attack_dir) * depth, base.y + open * width)

# AI-06: pod centres trail the ball on both sides.
static func pod_slot(base: Vector2, attack_dir: int, pod: int, member: int, open: float) -> Vector2:
	var depth: float = MatchConstants.AI_POD_DEPTH_M + float(pod)
	var lateral: float = 0.0
	match pod:
		0:
			lateral = -open * 3.0
		1:
			lateral = open * MatchConstants.AI_POD_WIDTH_M
		_:
			lateral = -open * MatchConstants.AI_POD_WIDTH_M
	return Vector2(base.x - float(attack_dir) * depth, base.y + lateral + (float(member) - 1.0) * 1.5)

# Every attacking support target is on the defended side of the ball (AI-01).
static func is_behind(position_x: float, ball_x: float, attack_dir: int, tolerance_m: float = 0.0) -> bool:
	return float(attack_dir) * (position_x - ball_x) <= tolerance_m

# AI-07: inside shoulder = between the attacker and the centre of the pitch.
static func inside_shoulder_y(attacker_y: float) -> float:
	var toward_centre: float = signf(MatchConstants.GOAL_POST_CENTER_Y_M - attacker_y)
	return attacker_y + toward_centre * MatchConstants.AI_INSIDE_SHOULDER_M

# The defensive line's x for defenders whose own attack direction is `defender_dir`: `gap`
# metres from the ball on the defenders' own side.
static func defensive_line_x(ball_x: float, defender_dir: int, gap_m: float) -> float:
	return ball_x - float(defender_dir) * gap_m

# AI-07 line speed: the gap closes at AI_DEF_LINE_SPEED_MPS down to the minimum.
static func advance_gap(gap_m: float, delta_s: float) -> float:
	return maxf(MatchConstants.AI_DEF_LINE_MIN_GAP_M, gap_m - MatchConstants.AI_DEF_LINE_SPEED_MPS * delta_s)

# Pair line defenders with attackers by their order across the pitch (both sorted by y).
static func pair_by_y(defender_ys: Array[float], attacker_ys: Array[float]) -> Array[int]:
	var result: Array[int] = []
	if attacker_ys.is_empty():
		for _index: int in range(defender_ys.size()):
			result.append(-1)
		return result
	var defender_order: Array[int] = _order_by(defender_ys)
	var attacker_order: Array[int] = _order_by(attacker_ys)
	result.resize(defender_ys.size())
	for rank: int in range(defender_order.size()):
		var attacker_rank: int = int(floor(float(rank) * float(attacker_order.size()) / float(maxi(defender_order.size(), 1))))
		result[defender_order[rank]] = attacker_order[mini(attacker_rank, attacker_order.size() - 1)]
	return result

static func _order_by(values: Array[float]) -> Array[int]:
	var indices: Array[int] = []
	for index: int in range(values.size()):
		indices.append(index)
	indices.sort_custom(func(a: int, b: int) -> bool: return values[a] < values[b] or (values[a] == values[b] and a < b))
	return indices

# Movement command toward a target: zero inside the slack, a jog when close, otherwise a sprint
# (urgent moves always sprint). Returns {"direction": Vector2 (metres), "magnitude": float}.
static func move_toward(position_m: Vector2, target_m: Vector2, urgent: bool) -> Dictionary:
	var delta: Vector2 = target_m - position_m
	var distance: float = delta.length()
	if distance <= MatchConstants.AI_ARRIVE_SLACK_M:
		return {"direction": Vector2.ZERO, "magnitude": 0.0}
	# Only urgent roles (carrier support, chasers, tacklers, contests) sprint; positioning runs
	# just under the sprint threshold so it does not drain stamina (ATT-03).
	var magnitude: float = 1.0 if urgent else MatchConstants.AI_CRUISE_MAGNITUDE
	if not urgent and distance < MatchConstants.AI_JOG_DISTANCE_M:
		magnitude = MatchConstants.AI_JOG_MAGNITUDE
	return {"direction": delta / distance, "magnitude": magnitude}

# Playtest fix (2026-12-14): positioning players orbited their spot because the arrive
# slack was smaller than their turning circle. A positioning (non-urgent) move now:
#   - stops within AI_ARRIVE_STOP_M and stays stopped until the spot drifts past
#     AI_ARRIVE_RESUME_M (hysteresis), so small target drift does not restart him;
#   - slows from jog to AI_ARRIVE_MIN_MAGNITUDE over the last AI_ARRIVE_SLOW_M;
#   - brakes instead of looping round when the spot is close and behind his run.
# Returns {"direction", "magnitude", "arrived"}.
static func positioning_move(position_m: Vector2, target_m: Vector2, velocity_m: Vector2, was_arrived: bool) -> Dictionary:
	var delta: Vector2 = target_m - position_m
	var distance: float = delta.length()
	var stopped: Dictionary = {"direction": Vector2.ZERO, "magnitude": 0.0, "arrived": true}
	if distance <= MatchConstants.AI_ARRIVE_STOP_M:
		return stopped
	if was_arrived and distance <= MatchConstants.AI_ARRIVE_RESUME_M:
		return stopped
	var direction: Vector2 = delta / distance
	var magnitude: float = MatchConstants.AI_CRUISE_MAGNITUDE
	if distance < MatchConstants.AI_JOG_DISTANCE_M:
		magnitude = MatchConstants.AI_JOG_MAGNITUDE
	if distance < MatchConstants.AI_ARRIVE_SLOW_M:
		var t: float = (distance - MatchConstants.AI_ARRIVE_STOP_M) / (MatchConstants.AI_ARRIVE_SLOW_M - MatchConstants.AI_ARRIVE_STOP_M)
		magnitude = minf(magnitude, lerpf(MatchConstants.AI_ARRIVE_MIN_MAGNITUDE, MatchConstants.AI_JOG_MAGNITUDE, clampf(t, 0.0, 1.0)))
		if velocity_m.length() > MatchConstants.AI_ARRIVE_BRAKE_SPEED_MPS and velocity_m.normalized().dot(direction) < 0.0:
			return {"direction": Vector2.ZERO, "magnitude": 0.0, "arrived": false}
	return {"direction": direction, "magnitude": magnitude, "arrived": false}

# AI-07/10: a defender closing on a moving carrier aims where the carrier will be, not where
# he is (pure pursuit never catches an equal-speed runner).
static func intercept_point(chaser_m: Vector2, carrier_m: Vector2, carrier_velocity_mps: Vector2, chaser_speed_mps: float) -> Vector2:
	var lead_s: float = clampf(chaser_m.distance_to(carrier_m) / maxf(chaser_speed_mps, 1.0), 0.0, MatchConstants.AI_INTERCEPT_MAX_S)
	return carrier_m + carrier_velocity_mps * lead_s

# AI-11 carrier running line: straight at the try line, stepping away from the nearest defender
# ahead and away from touch.
static func carrier_direction(carrier_m: Vector2, attack_dir: int, nearest_defender_m: Variant) -> Vector2:
	var steer: float = 0.0
	if nearest_defender_m != null:
		var defender: Vector2 = nearest_defender_m
		var ahead: float = float(attack_dir) * (defender.x - carrier_m.x)
		var distance: float = defender.distance_to(carrier_m)
		if ahead > -1.0 and distance < 6.0:
			var away: float = signf(carrier_m.y - defender.y)
			if away == 0.0:
				away = open_side(carrier_m.y)
			steer = away * MatchConstants.AI_EVADE_STEER * (1.0 - distance / 6.0)
	if carrier_m.y < MatchConstants.AI_TOUCH_DANGER_M:
		steer = maxf(steer, 0.5)
	elif carrier_m.y > MatchConstants.BOTTOM_TOUCHLINE_M - MatchConstants.AI_TOUCH_DANGER_M:
		steer = minf(steer, -0.5)
	return Vector2(float(attack_dir), steer).normalized()

# AI-11 finishing: close to the line and clear of cover, the carrier curves toward the posts
# so the conversion is easier (always still running forward).
static func finishing_direction(carrier_m: Vector2, attack_dir: int) -> Vector2:
	var try_x: float = PitchModel.opp_try_line_x(Vector2(float(attack_dir), 0.0))
	var target: Vector2 = Vector2(try_x + float(attack_dir) * MatchConstants.AI_FINISH_DEPTH_M, MatchConstants.GOAL_POST_CENTER_Y_M)
	var to_target: Vector2 = target - carrier_m
	var forward: float = maxf(absf(to_target.x), 1.0)
	var steer: float = clampf(to_target.y / forward, -MatchConstants.AI_FINISH_MAX_STEER, MatchConstants.AI_FINISH_MAX_STEER)
	return Vector2(float(attack_dir), steer).normalized()

# PAS-02-style eligibility for an AI pass: behind (or level with) the carrier, within range.
# candidates: [{"index", "position_m", "space_m"}]; returns the chosen index or -1.
static func choose_receiver(carrier_m: Vector2, attack_dir: int, candidates: Array[Dictionary]) -> int:
	var best: int = -1
	var best_score: float = -INF
	for candidate: Dictionary in candidates:
		var position: Vector2 = candidate["position_m"]
		if float(attack_dir) * (position.x - carrier_m.x) > -0.3:
			continue
		var distance: float = position.distance_to(carrier_m)
		if distance < MatchConstants.AI_PASS_MIN_M or distance > MatchConstants.AI_PASS_MAX_M:
			continue
		# Flat, wide passes keep the gain line; a deep receiver gives ground away.
		var depth: float = float(attack_dir) * (carrier_m.x - position.x)
		if depth > MatchConstants.AI_PASS_MAX_DEPTH_M:
			continue
		var score: float = minf(float(candidate["space_m"]), MatchConstants.AI_PASS_SPACE_CAP_M) - 0.2 * absf(distance - 8.0) - MatchConstants.AI_PASS_DEPTH_PENALTY * depth
		if score > best_score:
			best_score = score
			best = int(candidate["index"])
	return best

# AI-11 kicking: punt when deep in the own half under pressure.
static func should_clearance_kick(metres_to_own_line: float, pressure_m: float) -> bool:
	return metres_to_own_line <= MatchConstants.AI_KICK_OWN_HALF_DEPTH_M and pressure_m <= MatchConstants.AI_KICK_PRESSURE_M

static func drop_goal_position_ok(carrier_m: Vector2, attack_dir: int) -> bool:
	var posts: Vector2 = Vector2(PitchModel.opp_try_line_x(Vector2(float(attack_dir), 0.0)), MatchConstants.GOAL_POST_CENTER_Y_M)
	return (
		carrier_m.distance_to(posts) <= MatchConstants.AI_DROP_GOAL_RANGE_M
		and absf(carrier_m.y - MatchConstants.GOAL_POST_CENTER_Y_M) <= MatchConstants.AI_DROP_GOAL_MAX_OFFSET_Y_M
	)

static func ruck_commitment(difficulty: String) -> int:
	return int(MatchConstants.AI_DEF_RUCK_COMMIT.get(difficulty, MatchConstants.AI_DEF_RUCK_COMMIT["normal"]))

static func tackle_reaction_ticks(difficulty: String) -> int:
	return SimTicks.from_seconds(float(MatchConstants.AI_TACKLE_REACTION_S.get(difficulty, MatchConstants.AI_TACKLE_REACTION_S["normal"])))
