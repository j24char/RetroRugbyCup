class_name KickModel
extends RefCounted

const KICK_METER_DEFAULT_KICKING: float = 50.0

static func max_range_m(kicking: float) -> float:
	return (
		MatchConstants.KICK_MAX_RANGE_BASE_M
		+ MatchConstants.KICK_MAX_RANGE_KICKING_SCALE_M * clampf(kicking, 0.0, 100.0)
	)

static func charge_type(charge: float) -> KickType.Value:
	if charge < MatchConstants.KICK_GRUBBER_CHARGE_MAX:
		return KickType.Value.GRUBBER
	if charge < MatchConstants.KICK_CHIP_CHARGE_MAX:
		return KickType.Value.CHIP
	return KickType.Value.TOUCH_FINDER

static func charge_value(elapsed_s: float) -> float:
	if elapsed_s <= 0.0:
		return 0.0
	var cycle_s: float = (
		MatchConstants.KICK_CHARGE_FULL_S
		* MatchConstants.KICK_CHARGE_CYCLE_MULTIPLIER
	)
	var cycle_time_s: float = fposmod(elapsed_s, cycle_s)
	return clampf(cycle_time_s / MatchConstants.KICK_CHARGE_FULL_S, 0.0, 1.0)

# KIK-20: the meter only ever fills: 0 -> 100% over meter_period_s(kicking), then rolls over
# to 0 and fills again (it never runs back down).
static func meter_value(elapsed_s: float, kicking: float = KICK_METER_DEFAULT_KICKING) -> float:
	var period_s: float = maxf(meter_period_s(kicking), 0.001)
	return fposmod(maxf(elapsed_s, 0.0), period_s) / period_s

# Playtest fix (2026-12-14): better kickers get a slower meter.
static func meter_period_s(kicking: float) -> float:
	return lerpf(
		MatchConstants.KICK_METER_SWEEP_FASTEST_S,
		MatchConstants.KICK_METER_SWEEP_SLOWEST_S,
		clampf(kicking, 0.0, 100.0) / 100.0
	)

static func distance_for_charge(charge: float, kicking: float) -> float:
	return clampf(charge, 0.0, 1.0) * max_range_m(kicking)

static func accuracy_error_degrees(
	power: float,
	distance_m: float,
	kicking: float,
	difficulty: String
) -> float:
	var skill_factor: float = (
		MatchConstants.KICK_ACCURACY_SKILL_BASE
		- clampf(kicking, 0.0, 100.0) / 100.0
	)
	var power_error: float = (
		absf(power - MatchConstants.KICK_SWEET_SPOT)
		* MatchConstants.KICK_ACCURACY_POWER_ERROR_DEG
	)
	var distance_error: float = (
		clampf(distance_m / max_range_m(kicking), 0.0, 1.0)
		* MatchConstants.KICK_ACCURACY_DISTANCE_ERROR_DEG
	)
	return (power_error + distance_error) * skill_factor * difficulty_multiplier(difficulty)

static func difficulty_multiplier(difficulty: String) -> float:
	match difficulty.to_lower():
		"easy":
			return MatchConstants.KICK_DIFFICULTY_EASY_MULTIPLIER
		"hard":
			return MatchConstants.KICK_DIFFICULTY_HARD_MULTIPLIER
		"normal":
			return MatchConstants.KICK_DIFFICULTY_NORMAL_MULTIPLIER
		_:
			push_error("KIK-21: Unknown difficulty " + difficulty)
			return MatchConstants.KICK_DIFFICULTY_NORMAL_MULTIPLIER

static func target_for_direction(origin_m: Vector2, direction: Vector2, distance_m: float) -> Vector2:
	if direction.is_zero_approx():
		return origin_m
	return origin_m + direction.normalized() * distance_m

static func flight_time_s(distance_m: float, kick_type: KickType.Value) -> float:
	var speed_mps: float = (
		MatchConstants.KICK_GRUBBER_FLIGHT_SPEED_MPS
		if kick_type == KickType.Value.GRUBBER
		else MatchConstants.KICK_FLIGHT_SPEED_MPS
	)
	return maxf(distance_m / speed_mps, MatchConstants.BALL_FLIGHT_MIN_DURATION_S)

static func apex_height_m(kick_type: KickType.Value) -> float:
	return 0.0 if kick_type == KickType.Value.GRUBBER else MatchConstants.KICK_APEX_HEIGHT_M

static func goal_range_ratio_for_apex(apex_height_m_value: float) -> float:
	if apex_height_m_value <= MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M:
		return INF
	var near_root: float = (
		1.0 - sqrt(
			1.0 - MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M / apex_height_m_value
		)
	) * 0.5
	return 1.0 / (1.0 - near_root)

static func kickoff_min_reached(
	origin_m: Vector2,
	landing_m: Vector2,
	attack_dir: int
) -> bool:
	var forward_distance_m: float = (landing_m.x - origin_m.x) * float(1 if attack_dir >= 0 else -1)
	return forward_distance_m >= MatchConstants.KICK_KO_MIN_DISTANCE_M

static func goal_check(
	origin_m: Vector2,
	landing_m: Vector2,
	apex_height_m: float,
	context: KickContext.Value,
	attack_dir: int,
	bounced_before_strike: bool
) -> Dictionary:
	var result: Dictionary = {
		"through_posts": false,
		"posts_side": "",
		"z_at_plane_m": 0.0,
		"y_at_plane_m": 0.0,
		"reason": "not_at_goal"
	}
	if not is_goal_context(context):
		return result
	if context == KickContext.Value.DROP_GOAL and not bounced_before_strike:
		result["reason"] = "no_bounce"
		return result

	var attacking_sign: float = 1.0 if attack_dir >= 0 else -1.0
	var posts_x_m: float = PitchModel.opp_try_line_x(Vector2(attacking_sign, 0.0))
	var own_posts_x_m: float = PitchModel.own_try_line_x(Vector2(attacking_sign, 0.0))
	var delta_x_m: float = landing_m.x - origin_m.x
	var crosses_attacking_posts: bool = (
		delta_x_m * attacking_sign > 0.0
		and (posts_x_m - origin_m.x) * attacking_sign >= 0.0
		and (landing_m.x - posts_x_m) * attacking_sign >= 0.0
	)
	var crosses_own_posts: bool = (
		(delta_x_m * attacking_sign) < 0.0
		and (landing_m.x - own_posts_x_m) * -attacking_sign >= 0.0
	)
	if not crosses_attacking_posts:
		result["reason"] = "wrong_posts" if crosses_own_posts else "short"
		return result

	var progress: float = (posts_x_m - origin_m.x) / delta_x_m
	var y_at_plane_m: float = lerpf(origin_m.y, landing_m.y, progress)
	var z_at_plane_m: float = 4.0 * apex_height_m * progress * (1.0 - progress)
	result["posts_side"] = "right" if is_equal_approx(posts_x_m, MatchConstants.RIGHT_TRY_LINE_M) else "left"
	result["y_at_plane_m"] = y_at_plane_m
	result["z_at_plane_m"] = z_at_plane_m
	var min_y: float = MatchConstants.GOAL_POST_CENTER_Y_M - MatchConstants.GOAL_POST_HALF_SPACING_M
	var max_y: float = MatchConstants.GOAL_POST_CENTER_Y_M + MatchConstants.GOAL_POST_HALF_SPACING_M
	if (
		y_at_plane_m <= min_y + MatchConstants.KICK_GOAL_Y_EPSILON_M
		or y_at_plane_m >= max_y - MatchConstants.KICK_GOAL_Y_EPSILON_M
	):
		result["reason"] = "outside_uprights"
	elif z_at_plane_m <= MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M:
		result["reason"] = "too_low"
	else:
		result["through_posts"] = true
		result["reason"] = "through_posts"
	return result

# SCR-02: CPU conversions (and shootout kicks) succeed with this probability; the angle is
# measured from the line through the posts' centre, perpendicular to the try line.
static func cpu_goal_probability(kicking: float, distance_m: float, angle_deg: float, difficulty: String) -> float:
	return clampf(
		MatchConstants.CPU_GOAL_BASE
			+ MatchConstants.CPU_GOAL_KICKING_SCALE * (kicking - 50.0)
			- MatchConstants.CPU_GOAL_DISTANCE_PENALTY * maxf(distance_m - MatchConstants.CPU_GOAL_FREE_DISTANCE_M, 0.0)
			- MatchConstants.CPU_GOAL_ANGLE_PENALTY_PER_DEG * absf(angle_deg)
			+ float(MatchConstants.CPU_GOAL_DIFFICULTY_SHIFT.get(difficulty, 0.0)),
		MatchConstants.CPU_GOAL_MIN,
		MatchConstants.CPU_GOAL_MAX
	)

static func is_goal_context(context: KickContext.Value) -> bool:
	return (
		context == KickContext.Value.CONVERSION
		or context == KickContext.Value.PENALTY_GOAL
		or context == KickContext.Value.DROP_GOAL
	)

static func conversion_spot(
	grounding_pos_m: Vector2,
	attack_dir: int,
	distance_m: float = MatchConstants.KICK_CONV_DEFAULT_D_M
) -> Vector2:
	var clamped_distance_m: float = clampf(
		distance_m,
		MatchConstants.KICK_CONV_MIN_D_M,
		MatchConstants.KICK_CONV_MAX_D_M
	)
	var scored_try_line_x_m: float = PitchModel.opp_try_line_x(
		Vector2(1.0 if attack_dir >= 0 else -1.0, 0.0)
	)
	var x_m: float = scored_try_line_x_m - float(1 if attack_dir >= 0 else -1) * clamped_distance_m
	return Vector2(
		clampf(x_m, MatchConstants.LEFT_TRY_LINE_M, MatchConstants.RIGHT_TRY_LINE_M),
		clampf(grounding_pos_m.y, MatchConstants.TOP_TOUCHLINE_M, MatchConstants.BOTTOM_TOUCHLINE_M)
	)

static func penalty_goal_max_range_m(kicking: float) -> float:
	return (
		MatchConstants.KICK_PENALTY_GOAL_RANGE_BASE_M
		+ MatchConstants.KICK_PENALTY_GOAL_RANGE_KICKING_SCALE_M
		* clampf(kicking, 0.0, 100.0)
	)

static func penalty_goal_in_range(
	kicker: Dictionary,
	spot_m: Vector2,
	attack_dir: int
) -> bool:
	if not kicker.has("kicking"):
		push_error("PEN-01: Kicker range data requires kicking")
		return false
	var posts_center_m: Vector2 = Vector2(
		PitchModel.opp_try_line_x(Vector2(1.0 if attack_dir >= 0 else -1.0, 0.0)),
		MatchConstants.GOAL_POST_CENTER_Y_M
	)
	var to_posts: Vector2 = posts_center_m - spot_m
	var attack_centerline: Vector2 = Vector2(1.0 if attack_dir >= 0 else -1.0, 0.0)
	if to_posts.is_zero_approx():
		return false
	var angle_deg: float = rad_to_deg(absf(attack_centerline.angle_to(to_posts)))
	return (
		spot_m.distance_to(posts_center_m)
			<= penalty_goal_max_range_m(float(kicker["kicking"]))
		and angle_deg
			<= MatchConstants.KICK_PENALTY_GOAL_MAX_ANGLE_DEG
				+ MatchConstants.KICK_PENALTY_ANGLE_EPSILON_DEG
	)

static func contest_skill(attributes: Dictionary) -> float:
	return (
		float(attributes.get("strength", 50.0)) * MatchConstants.KICK_CONTEST_STRENGTH_WEIGHT
		+ float(attributes.get("speed", 50.0)) * MatchConstants.KICK_CONTEST_SPEED_WEIGHT
		+ float(attributes.get("agility", 50.0)) * MatchConstants.KICK_CONTEST_AGILITY_WEIGHT
	)

static func contest_win_probability(winning_attributes: Dictionary, opposing_attributes: Dictionary) -> float:
	var skill_difference: float = (
		contest_skill(winning_attributes) - contest_skill(opposing_attributes)
	)
	return clampf(
		0.5 + skill_difference / 200.0,
		MatchConstants.KICK_CONTEST_MIN_CHANCE,
		MatchConstants.KICK_CONTEST_MAX_CHANCE
	)

static func catch_probability(attributes: Dictionary, height_m: float) -> float:
	return clampf(
		MatchConstants.KICK_CATCH_BASE_CHANCE
		+ contest_skill(attributes) * MatchConstants.KICK_CATCH_SKILL_SCALE
		- maxf(height_m, 0.0) * MatchConstants.KICK_CATCH_HEIGHT_PENALTY,
		MatchConstants.KICK_CATCH_MIN_CHANCE,
		MatchConstants.KICK_CATCH_MAX_CHANCE
	)
