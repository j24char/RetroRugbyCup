class_name BallFlight
extends RefCounted

enum Stage {
	STOPPED,
	FLIGHT,
	BOUNCING,
	ROLLING
}

var stage: Stage = Stage.STOPPED
var origin_px: Vector2 = Vector2.ZERO
var target_px: Vector2 = Vector2.ZERO
var position_px: Vector2 = Vector2.ZERO
var apex_height_m: float = 0.0
var duration_s: float = 0.0
var elapsed_s: float = 0.0
var height_m: float = 0.0
var velocity_px_s: Vector2 = Vector2.ZERO
var bounce_index: int = 0
var bounce_elapsed_s: float = 0.0
var bounce_height_m: float = 0.0
var flight_hop_count: int = 1
var flight_hop_decay: float = 1.0
var bounce_count: int = MatchConstants.BALL_BOUNCE_COUNT
var bounce_height_decay: float = MatchConstants.BALL_BOUNCE_HEIGHT_DECAY
var bounce_speed_decay: float = MatchConstants.BALL_BOUNCE_SPEED_DECAY
var rolling_friction_px_s2: float = MatchConstants.BALL_ROLL_FRICTION_PX_S2
var rolling_stop_speed_px_s: float = MatchConstants.BALL_ROLL_STOP_SPEED_PX_S

func start_flight(
	origin: Vector2,
	target: Vector2,
	apex_m: float,
	duration: float,
	hop_count: int = 1,
	hop_decay: float = 1.0,
	post_landing_bounces: int = MatchConstants.BALL_BOUNCE_COUNT,
	post_landing_height_decay: float = MatchConstants.BALL_BOUNCE_HEIGHT_DECAY,
	post_landing_speed_decay: float = MatchConstants.BALL_BOUNCE_SPEED_DECAY,
	roll_friction_px_s2: float = MatchConstants.BALL_ROLL_FRICTION_PX_S2,
	roll_stop_speed_px_s: float = MatchConstants.BALL_ROLL_STOP_SPEED_PX_S
) -> bool:
	if duration <= 0.0 or apex_m < 0.0:
		push_error("KIK-01/02: Ball flight requires a positive duration and nonnegative apex")
		return false
	origin_px = origin
	target_px = target
	position_px = origin
	apex_height_m = apex_m
	duration_s = duration
	elapsed_s = 0.0
	height_m = 0.0
	velocity_px_s = Vector2.ZERO
	bounce_index = 0
	bounce_elapsed_s = 0.0
	flight_hop_count = maxi(hop_count, 1)
	flight_hop_decay = clampf(hop_decay, 0.0, 1.0)
	bounce_count = maxi(post_landing_bounces, 0)
	bounce_height_decay = clampf(post_landing_height_decay, 0.0, 1.0)
	bounce_speed_decay = clampf(post_landing_speed_decay, 0.0, 1.0)
	rolling_friction_px_s2 = maxf(roll_friction_px_s2, 0.0)
	rolling_stop_speed_px_s = maxf(roll_stop_speed_px_s, 0.0)
	bounce_height_m = apex_m * bounce_height_decay
	stage = Stage.FLIGHT
	return true

func start_rolling(
	position: Vector2,
	velocity: Vector2,
	friction_px_s2: float = MatchConstants.BALL_ROLL_FRICTION_PX_S2,
	stop_speed_px_s: float = MatchConstants.BALL_ROLL_STOP_SPEED_PX_S
) -> void:
	origin_px = position
	target_px = position
	position_px = position
	height_m = 0.0
	velocity_px_s = velocity
	bounce_index = MatchConstants.BALL_BOUNCE_COUNT
	bounce_count = 0
	rolling_friction_px_s2 = maxf(friction_px_s2, 0.0)
	rolling_stop_speed_px_s = maxf(stop_speed_px_s, 0.0)
	stage = Stage.ROLLING

# KIK-04: after touching the ground the ball never runs on faster than
# BALL_LANDING_MAX_SPEED_MPS (measured in metres, so passes across the pitch are capped too).
static func clamp_ground_speed(velocity_px: Vector2) -> Vector2:
	var velocity_m: Vector2 = Vector2(velocity_px.x / MatchConstants.PX_PER_METER_X, velocity_px.y / MatchConstants.PX_PER_METER_Y)
	var speed_m: float = velocity_m.length()
	if speed_m <= MatchConstants.BALL_LANDING_MAX_SPEED_MPS:
		return velocity_px
	return velocity_px * (MatchConstants.BALL_LANDING_MAX_SPEED_MPS / speed_m)

# Current speed over the ground in px/s (0 when stopped).
func ground_speed_px_s() -> float:
	match stage:
		Stage.FLIGHT:
			return (target_px - origin_px).length() / maxf(duration_s, 0.001)
		Stage.BOUNCING, Stage.ROLLING:
			return velocity_px_s.length()
	return 0.0

func flight_progress() -> float:
	if duration_s <= 0.0:
		return 0.0
	return clampf(elapsed_s / duration_s, 0.0, 1.0)

func flight_position_at(progress: float) -> Vector2:
	return origin_px.lerp(target_px, clampf(progress, 0.0, 1.0))

func flight_height_at(progress: float) -> float:
	var clamped_progress: float = clampf(progress, 0.0, 1.0)
	if flight_hop_count > 1:
		if clamped_progress >= 1.0:
			return 0.0
		var hop_phase: float = fposmod(clamped_progress * flight_hop_count, 1.0)
		var hop_apex_m: float = apex_height_m * lerpf(1.0, flight_hop_decay, clamped_progress)
		return 4.0 * hop_apex_m * hop_phase * (1.0 - hop_phase)
	return 4.0 * apex_height_m * clamped_progress * (1.0 - clamped_progress)

func step(delta: float) -> Array[String]:
	var events: Array[String] = []
	if delta < 0.0:
		push_error("KIK-04: BallFlight cannot advance by a negative delta")
		return events
	var remaining: float = delta
	while remaining > 0.000001:
		match stage:
			Stage.FLIGHT:
				var flight_step: float = minf(remaining, duration_s - elapsed_s)
				elapsed_s += flight_step
				remaining -= flight_step
				var progress: float = flight_progress()
				position_px = flight_position_at(progress)
				height_m = flight_height_at(progress)
				if progress >= 1.0:
					stage = Stage.BOUNCING
					bounce_index = 0
					bounce_elapsed_s = 0.0
					bounce_height_m = apex_height_m * bounce_height_decay
					velocity_px_s = clamp_ground_speed(
						(target_px - origin_px) / duration_s
						* MatchConstants.BALL_BOUNCE_SPEED_DECAY
					)
					events.append("landed")
			Stage.BOUNCING:
				if bounce_index >= bounce_count:
					stage = Stage.ROLLING
					continue
				var bounce_remaining: float = (
					MatchConstants.BALL_BOUNCE_DURATION_S - bounce_elapsed_s
				)
				var bounce_step: float = minf(remaining, bounce_remaining)
				bounce_elapsed_s += bounce_step
				remaining -= bounce_step
				position_px += velocity_px_s * bounce_step
				var bounce_progress: float = clampf(
					bounce_elapsed_s / MatchConstants.BALL_BOUNCE_DURATION_S,
					0.0,
					1.0
				)
				height_m = 4.0 * bounce_height_m * bounce_progress * (1.0 - bounce_progress)
				if bounce_progress >= 1.0:
					height_m = 0.0
					bounce_index += 1
					bounce_elapsed_s = 0.0
					bounce_height_m *= bounce_height_decay
					velocity_px_s *= bounce_speed_decay
					events.append("bounced")
			Stage.ROLLING:
				var speed: float = velocity_px_s.length()
				if speed <= rolling_stop_speed_px_s:
					velocity_px_s = Vector2.ZERO
					height_m = 0.0
					stage = Stage.STOPPED
					events.append("stopped")
					remaining = 0.0
					continue
				var next_speed: float = maxf(
					speed - rolling_friction_px_s2 * remaining,
					0.0
				)
				var travel_px: float = (speed + next_speed) * 0.5 * remaining
				position_px += velocity_px_s.normalized() * travel_px
				velocity_px_s = velocity_px_s.normalized() * next_speed
				height_m = 0.0
				remaining = 0.0
				if next_speed <= rolling_stop_speed_px_s:
					velocity_px_s = Vector2.ZERO
					stage = Stage.STOPPED
					events.append("stopped")
			Stage.STOPPED:
				remaining = 0.0
	return events
