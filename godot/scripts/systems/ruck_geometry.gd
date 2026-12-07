class_name RuckGeometry
extends RefCounted

# BRK-01 / TKL-10 geometry in meters. On screen these are ellipses because the axis scales differ.

static func in_breakdown_zone(position_m: Vector2, bp_m: Vector2) -> bool:
	return position_m.distance_to(bp_m) <= MatchConstants.BREAKDOWN_RADIUS_M

# TKL-10 ruck channel: a strip RUCK_CHANNEL_W_M wide, centred on the ball's y, extending from
# the ball toward the attacking team's own try line (the scrum-half's approach lane).
static func in_ruck_channel(position_m: Vector2, ball_m: Vector2, attack_dir: int) -> bool:
	var behind_m: float = (ball_m.x - position_m.x) * float(signi(attack_dir) if attack_dir != 0 else 1)
	if behind_m < -MatchConstants.BALL_PLACEMENT_OFFSET_M or behind_m > MatchConstants.RUCK_CHANNEL_LENGTH_M:
		return false
	return absf(position_m.y - ball_m.y) < MatchConstants.RUCK_CHANNEL_W_M * 0.5

static func channel_rect_m(ball_m: Vector2, attack_dir: int) -> Rect2:
	var sign_value: float = float(signi(attack_dir) if attack_dir != 0 else 1)
	var near_x: float = ball_m.x + sign_value * MatchConstants.BALL_PLACEMENT_OFFSET_M
	var far_x: float = ball_m.x - sign_value * MatchConstants.RUCK_CHANNEL_LENGTH_M
	return Rect2(
		Vector2(minf(near_x, far_x), ball_m.y - MatchConstants.RUCK_CHANNEL_W_M * 0.5),
		Vector2(absf(far_x - near_x), MatchConstants.RUCK_CHANNEL_W_M)
	)

# TKL-04: the ball sits at the tackled player, offset toward the attackers' own side.
static func ball_placement_m(tackled_m: Vector2, attack_dir: int) -> Vector2:
	return tackled_m - Vector2(float(attack_dir) * MatchConstants.BALL_PLACEMENT_OFFSET_M, 0.0)

static func zone_radii_px() -> Vector2:
	return Vector2(
		MatchConstants.BREAKDOWN_RADIUS_M * MatchConstants.PX_PER_METER_X,
		MatchConstants.BREAKDOWN_RADIUS_M * MatchConstants.PX_PER_METER_Y
	)
