class_name TackleModel
extends RefCounted

# TKL-02/03 pure model: no scene access, every number from MatchConstants.

enum Approach { FRONT, SIDE, REAR }

const APPROACH_NAMES: Array[String] = ["front", "side", "rear"]

# Approach angle classification. carrier_heading is the carrier's movement direction in
# meters (attackDir when stationary); to_tackler points from the carrier to the tackler.
static func classify_approach(carrier_heading_m: Vector2, to_tackler_m: Vector2) -> Approach:
	if carrier_heading_m.is_zero_approx() or to_tackler_m.is_zero_approx():
		return Approach.FRONT
	var cosine: float = carrier_heading_m.normalized().dot(to_tackler_m.normalized())
	if cosine >= MatchConstants.TACKLE_FRONT_MIN_COS:
		return Approach.FRONT
	if cosine <= MatchConstants.TACKLE_REAR_MAX_COS:
		return Approach.REAR
	return Approach.SIDE

static func approach_bonus(approach: Approach) -> float:
	match approach:
		Approach.FRONT:
			return MatchConstants.TACKLE_FRONT_BONUS
		Approach.REAR:
			return MatchConstants.TACKLE_REAR_BONUS
	return MatchConstants.TACKLE_SIDE_BONUS

# TKL-02 success probability. Attributes are dictionaries with tackling/strength/agility/speed
# and a "stamina" entry; Speed/Agility/Strength are stamina-adjusted per ATT-02.
#   attack = 0.60*tackling + 0.40*eff(tackler.strength)
#   resist = 0.40*eff(carrier.strength) + 0.35*eff(carrier.agility) + 0.25*eff(carrier.speed)
#   p = 0.70 + 0.60*(attack - resist)/100 + angle_bonus + 0.12*(tacklers - 1), clamped [0.15, 0.95]
static func success_probability(
	tackler: Dictionary,
	carrier: Dictionary,
	approach: Approach,
	tackler_count: int
) -> float:
	var tackler_stamina: float = float(tackler.get("stamina", 100.0))
	var carrier_stamina: float = float(carrier.get("stamina", 100.0))
	var attack: float = (
		MatchConstants.TACKLE_W_TACKLING * float(tackler["tackling"])
		+ MatchConstants.TACKLE_W_TACKLER_STRENGTH
			* MovementModel.effective_attribute(float(tackler["strength"]), tackler_stamina)
	)
	var resist: float = (
		MatchConstants.TACKLE_W_CARRIER_STRENGTH
			* MovementModel.effective_attribute(float(carrier["strength"]), carrier_stamina)
		+ MatchConstants.TACKLE_W_CARRIER_AGILITY
			* MovementModel.effective_attribute(float(carrier["agility"]), carrier_stamina)
		+ MatchConstants.TACKLE_W_CARRIER_SPEED
			* MovementModel.effective_attribute(float(carrier["speed"]), carrier_stamina)
	)
	var probability: float = (
		MatchConstants.TACKLE_BASE_PROBABILITY
		+ MatchConstants.TACKLE_SKILL_SCALE * (attack - resist) / 100.0
		+ approach_bonus(approach)
		+ MatchConstants.TACKLE_EXTRA_TACKLER_BONUS * float(maxi(tackler_count, 1) - 1)
	)
	return clampf(
		probability,
		MatchConstants.TACKLE_MIN_PROBABILITY,
		MatchConstants.TACKLE_MAX_PROBABILITY
	)

# TKL-03 sidestep: the timing window before contact scales with agility (stamina-adjusted).
static func sidestep_window_ticks(agility: float, stamina: float = 100.0) -> int:
	var effective: float = clampf(MovementModel.effective_attribute(agility, stamina) / 100.0, 0.0, 1.0)
	return SimTicks.from_seconds(lerpf(
		MatchConstants.SIDESTEP_WINDOW_MIN_S,
		MatchConstants.SIDESTEP_WINDOW_MAX_S,
		effective
	))

# A flick counts as a sidestep when it is roughly perpendicular to the defender.
static func is_perpendicular_flick(flick_m: Vector2, to_defender_m: Vector2) -> bool:
	if flick_m.is_zero_approx() or to_defender_m.is_zero_approx():
		return false
	return absf(flick_m.normalized().dot(to_defender_m.normalized())) <= MatchConstants.SIDESTEP_PERPENDICULAR_MAX_COS

static func sidestep_succeeds(
	press_tick: int,
	contact_tick: int,
	window_ticks: int,
	flick_m: Vector2,
	to_defender_m: Vector2
) -> bool:
	if press_tick < 0 or press_tick > contact_tick:
		return false
	if contact_tick - press_tick > window_ticks:
		return false
	return is_perpendicular_flick(flick_m, to_defender_m)

static func fend_window_ticks() -> int:
	return SimTicks.from_seconds(MatchConstants.FEND_WINDOW_S)

# Fend applies when the defender is in front of the carrier within FEND_RANGE_M.
static func fend_applicable(carrier_heading_m: Vector2, to_defender_m: Vector2) -> bool:
	if to_defender_m.length() > MatchConstants.FEND_RANGE_M or to_defender_m.is_zero_approx():
		return false
	if carrier_heading_m.is_zero_approx():
		return true
	return carrier_heading_m.normalized().dot(to_defender_m.normalized()) >= MatchConstants.FEND_FRONT_MIN_COS

# TKL-03 fend strength contest: carrier strength vs. the tackler's strength/tackling mean.
static func fend_probability(carrier: Dictionary, tackler: Dictionary) -> float:
	var carrier_strength: float = MovementModel.effective_attribute(
		float(carrier["strength"]), float(carrier.get("stamina", 100.0))
	)
	var tackler_power: float = 0.5 * (
		MovementModel.effective_attribute(float(tackler["strength"]), float(tackler.get("stamina", 100.0)))
		+ float(tackler["tackling"])
	)
	return clampf(
		MatchConstants.FEND_BASE_PROBABILITY
			+ MatchConstants.FEND_STRENGTH_SCALE * (carrier_strength - tackler_power) / 100.0,
		MatchConstants.FEND_MIN_PROBABILITY,
		MatchConstants.FEND_MAX_PROBABILITY
	)

# TKL-06 collision payload for the M7 injury check (data only).
static func collision_payload(
	tackler_id: String,
	carrier_id: String,
	tackler_velocity_mps: Vector2,
	carrier_velocity_mps: Vector2,
	tackler_strength: float,
	carrier_strength: float,
	position_m: Vector2,
	tick: int
) -> Dictionary:
	var heading_dot: float = 0.0
	if not tackler_velocity_mps.is_zero_approx() and not carrier_velocity_mps.is_zero_approx():
		heading_dot = tackler_velocity_mps.normalized().dot(carrier_velocity_mps.normalized())
	return {
		"tackler_id": tackler_id,
		"carrier_id": carrier_id,
		"tackler_velocity_mps": tackler_velocity_mps,
		"carrier_velocity_mps": carrier_velocity_mps,
		"relative_velocity_mps": tackler_velocity_mps - carrier_velocity_mps,
		"heading_dot": heading_dot,
		"strength_diff": tackler_strength - carrier_strength,
		"position_m": position_m,
		"tick": tick
	}
