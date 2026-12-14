class_name RefereeModel
extends RefCounted

# M6 pure rules (PRD 7.12-7.14): offside geometry, fumbles, advantage, penalty options,
# CPU choices and scrum probabilities. Scene-free and fully unit-tested; RefereeManager and
# MatchFlow apply them to live players.

const INF_RUCK_OFFSIDE: String = "INF-01"
const INF_KICK_CHASE_OFFSIDE: String = "INF-02"
const INF_NOT_ROLLING_AWAY: String = "INF-03"
const INF_FORWARD_PASS: String = "INF-04 forward pass"
const INF_KNOCK_ON: String = "INF-04 knock-on"

const AWARD_PENALTY: String = "penalty"
const AWARD_SCRUM: String = "scrum"

const OPTION_KICK_AT_GOAL: String = "kick_at_goal"
const OPTION_KICK_TERRITORY: String = "kick_territory"
const OPTION_TAP: String = "tap"
const OPTION_SCRUM: String = "scrum"

static func award_for(infraction: String) -> String:
	return AWARD_SCRUM if infraction == INF_FORWARD_PASS or infraction == INF_KNOCK_ON else AWARD_PENALTY

static func banner_for(infraction: String) -> String:
	match infraction:
		INF_RUCK_OFFSIDE:
			return "OFFSIDE AT THE RUCK"
		INF_KICK_CHASE_OFFSIDE:
			return "OFFSIDE"
		INF_NOT_ROLLING_AWAY:
			return "NOT ROLLING AWAY"
		INF_FORWARD_PASS:
			return "FORWARD PASS"
		INF_KNOCK_ON:
			return "KNOCK-ON"
	return infraction

static func attack_sign(attack_dir: int) -> float:
	return 1.0 if attack_dir >= 0 else -1.0

# PRD 7.12 "last played": a team-mate of the last player to play the ball who is ahead of it.
static func in_offside_position(player_team: String, player_x: float, attack_dir: int, last_play_team: String, last_play_x: float) -> bool:
	if player_team != last_play_team:
		return false
	return attack_sign(attack_dir) * (player_x - last_play_x) > MatchConstants.OFFSIDE_TOLERANCE_M

# INF-01: the hindmost foot of a team's breakdown players (participants and its grounded
# tackled player/tackler), measured against the team's own attack direction; BP.x if none.
static func ruck_offside_line_x(breakdown_xs: Array[float], attack_dir: int, bp_x: float) -> float:
	if breakdown_xs.is_empty():
		return bp_x
	var sign_value: float = attack_sign(attack_dir)
	var hindmost: float = breakdown_xs[0]
	for x: float in breakdown_xs:
		if sign_value * x < sign_value * hindmost:
			hindmost = x
	return hindmost

# Positive when the player stands on the opposition side of its team's offside line.
static func metres_beyond_line(player_x: float, line_x: float, attack_dir: int) -> float:
	return attack_sign(attack_dir) * (player_x - line_x)

static func is_beyond_line(player_x: float, line_x: float, attack_dir: int, tolerance_m: float = MatchConstants.RUCK_OFFSIDE_TOLERANCE_M) -> bool:
	return metres_beyond_line(player_x, line_x, attack_dir) > tolerance_m

# INF-02: a chaser is put onside when the kicker or an onside team-mate runs level with it.
static func put_onside_by_runner(offside_x: float, runner_x: float, attack_dir: int) -> bool:
	return attack_sign(attack_dir) * (runner_x - offside_x) >= 0.0

# INF-04: the pass vector at release is forward beyond the tolerance (safeguard; PAS-06).
static func is_forward_pass(origin_px: Vector2, target_px: Vector2, attack_dir: int) -> bool:
	return (target_px.x - origin_px.x) * attack_sign(attack_dir) > MatchConstants.PASS_FORWARD_TOLERANCE_PX

# INF-05 [ASSUMPTION]: base + tackler strength advantage - carrier agility, clamped.
static func tackle_fumble_probability(strength_diff: float, carrier_agility: float) -> float:
	return clampf(
		MatchConstants.FUMBLE_TACKLE_BASE
			+ MatchConstants.FUMBLE_TACKLE_STRENGTH_SCALE * maxf(strength_diff, 0.0)
			- MatchConstants.FUMBLE_TACKLE_AGILITY_SCALE * (carrier_agility - 50.0),
		MatchConstants.FUMBLE_TACKLE_MIN,
		MatchConstants.FUMBLE_TACKLE_MAX
	)

# INF-05: random spill direction biased along the impact (spread around it, in metres).
static func fumble_spill_direction_m(impact_direction_m: Vector2, spread_unit: float) -> Vector2:
	var base: Vector2 = impact_direction_m.normalized() if not impact_direction_m.is_zero_approx() else Vector2.RIGHT
	return base.rotated(deg_to_rad(clampf(spread_unit, -1.0, 1.0) * MatchConstants.FUMBLE_SPILL_SPREAD_DEG))

# INF-10: ball moved ADVANTAGE_GAIN_M toward the opposition try line from the mark.
static func advantage_gained(mark_x: float, ball_x: float, attack_dir: int) -> bool:
	return attack_sign(attack_dir) * (ball_x - mark_x) >= MatchConstants.ADVANTAGE_GAIN_M

# PEN-01 / PEN-03: the options offered for a penalty or a free kick (mark).
static func available_options(is_free_kick: bool, kicking: float, mark_m: Vector2, attack_dir: int) -> Array[String]:
	var options: Array[String] = []
	if not is_free_kick and KickModel.penalty_goal_in_range({"kicking": kicking}, mark_m, attack_dir):
		options.append(OPTION_KICK_AT_GOAL)
	options.append(OPTION_KICK_TERRITORY)
	options.append(OPTION_TAP)
	options.append(OPTION_SCRUM)
	return options

static func option_label(option: String, is_free_kick: bool) -> String:
	match option:
		OPTION_KICK_AT_GOAL:
			return "KICK AT GOAL"
		OPTION_KICK_TERRITORY:
			return "KICK" if is_free_kick else "KICK FOR TOUCH"
		OPTION_TAP:
			return "TAP"
		OPTION_SCRUM:
			return "SCRUM"
	return option.to_upper()

# AI-11 [ASSUMPTION thresholds]: tap when close to the try line; goal when in range and the
# kick is likely enough; otherwise kick for touch.
static func cpu_choice(options: Array[String], metres_to_try_line: float, goal_probability: float) -> String:
	if metres_to_try_line <= MatchConstants.CPU_PEN_TAP_TRY_LINE_M and options.has(OPTION_TAP):
		return OPTION_TAP
	if options.has(OPTION_KICK_AT_GOAL) and goal_probability >= MatchConstants.CPU_PEN_GOAL_MIN_PROBABILITY:
		return OPTION_KICK_AT_GOAL
	return OPTION_KICK_TERRITORY

# SCM-03: mean strength of positions 1-8, stamina-adjusted.
static func pack_strength(strengths: Array[float], stamina_factors: Array[float]) -> float:
	if strengths.is_empty():
		return 0.0
	var total: float = 0.0
	for index: int in range(strengths.size()):
		var factor: float = stamina_factors[index] if index < stamina_factors.size() else 1.0
		total += strengths[index] * factor
	return total / float(strengths.size())

static func scrum_win_probability(feed_pack_strength: float, opp_pack_strength: float) -> float:
	return clampf(
		MatchConstants.SCRUM_BASE_WIN + MatchConstants.SCRUM_STRENGTH_SCALE * (feed_pack_strength - opp_pack_strength),
		MatchConstants.SCRUM_MIN_WIN,
		MatchConstants.SCRUM_MAX_WIN
	)

# Scrum marks are kept SCRUM_MIN_TOUCH_M from touch and SCRUM_MIN_TRY_LINE_M from the try lines.
static func scrum_mark(mark_m: Vector2) -> Vector2:
	return Vector2(
		clampf(mark_m.x, MatchConstants.LEFT_TRY_LINE_M + MatchConstants.SCRUM_MIN_TRY_LINE_M, MatchConstants.RIGHT_TRY_LINE_M - MatchConstants.SCRUM_MIN_TRY_LINE_M),
		clampf(mark_m.y, MatchConstants.TOP_TOUCHLINE_M + MatchConstants.SCRUM_MIN_TOUCH_M, MatchConstants.BOTTOM_TOUCHLINE_M - MatchConstants.SCRUM_MIN_TOUCH_M)
	)

# Penalty / free-kick marks stay inside the field of play (never in-goal or in touch).
static func penalty_mark(mark_m: Vector2) -> Vector2:
	return Vector2(
		clampf(mark_m.x, MatchConstants.LEFT_TRY_LINE_M + 1.0, MatchConstants.RIGHT_TRY_LINE_M - 1.0),
		clampf(mark_m.y, MatchConstants.TOP_TOUCHLINE_M + 1.0, MatchConstants.BOTTOM_TOUCHLINE_M - 1.0)
	)

static func metres_to_opp_try_line(position_m: Vector2, attack_dir: int) -> float:
	var try_x: float = PitchModel.opp_try_line_x(Vector2(attack_sign(attack_dir), 0.0))
	return absf(try_x - position_m.x)

# FRM-05: the non-kicking team retreats PEN_RETREAT_M toward its own try line (or to it).
static func retreat_x(mark_x: float, kicking_attack_dir: int) -> float:
	var sign_value: float = attack_sign(kicking_attack_dir)
	var target: float = mark_x + sign_value * MatchConstants.PEN_RETREAT_M
	var defenders_try_x: float = PitchModel.opp_try_line_x(Vector2(sign_value, 0.0))
	if sign_value * (target - defenders_try_x) > 0.0:
		return defenders_try_x
	return target

static func cpu_mark_probability(difficulty: String) -> float:
	return float(MatchConstants.CPU_MARK_PROBABILITY.get(difficulty, MatchConstants.CPU_MARK_PROBABILITY["normal"]))
