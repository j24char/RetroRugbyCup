class_name MovementModel
extends RefCounted

static func max_speed_px_s(speed_attribute: float, stamina: float = 100.0) -> float:
	return MatchConstants.PLAYER_BASE_SPEED_PX_S + effective_attribute(
		speed_attribute, stamina
	) * MatchConstants.PLAYER_SPEED_ATTRIBUTE_SCALE

static func effective_attribute(attribute: float, stamina: float) -> float:
	return attribute * stamina_penalty(stamina)

static func initial_stamina(fatigue: float) -> float:
	return clampf(100.0 - fatigue, 0.0, 100.0)

static func stamina_penalty(stamina: float) -> float:
	var clamped_stamina: float = clampf(stamina, 0.0, 100.0)
	if clamped_stamina >= MatchConstants.PLAYER_STAMINA_PENALTY_FULL_AT:
		return 1.0
	var stamina_fraction: float = clamped_stamina / MatchConstants.PLAYER_STAMINA_PENALTY_FULL_AT
	return lerpf(MatchConstants.PLAYER_STAMINA_PENALTY_MIN, 1.0, stamina_fraction)

static func cut_speed_factor(current_direction: Vector2, desired_direction: Vector2, agility: float) -> float:
	if current_direction.is_zero_approx() or desired_direction.is_zero_approx():
		return 1.0
	var turn_angle: float = absf(current_direction.normalized().angle_to(desired_direction.normalized()))
	var low_agility_factor: float = 1.0 - clampf(agility, 0.0, 100.0) / 100.0
	var cut_fraction: float = clampf(turn_angle / (PI / 2.0), 0.0, 1.0)
	return maxf(
		MatchConstants.PLAYER_MIN_CUT_SPEED_FACTOR,
		1.0 - MatchConstants.PLAYER_CUT_SPEED_LOSS * low_agility_factor * cut_fraction
	)

static func simulate_step(
	current_velocity: Vector2,
	desired_direction: Vector2,
	input_magnitude: float,
	attributes: Dictionary,
	stamina: float,
	delta: float
) -> Dictionary:
	if delta <= 0.0:
		push_error("ATT-02: Movement step delta must be positive")
		return {"velocity": current_velocity, "stamina": clampf(stamina, 0.0, 100.0), "is_sprinting": false}
	if not _has_movement_attributes(attributes):
		push_error("ATT-02: Movement step requires speed, agility, and stamina attributes")
		return {"velocity": current_velocity, "stamina": clampf(stamina, 0.0, 100.0), "is_sprinting": false}
	var speed_attribute: float = float(attributes["speed"])
	var agility_attribute: float = effective_attribute(float(attributes["agility"]), stamina)
	var stamina_attribute: float = float(attributes["stamina"])
	var current_stamina: float = clampf(stamina, 0.0, 100.0)
	var penalty: float = stamina_penalty(current_stamina)
	var effective_agility: float = agility_attribute
	var max_speed: float = max_speed_px_s(speed_attribute, current_stamina)
	var magnitude: float = clampf(input_magnitude, 0.0, 1.0)
	var target_direction: Vector2 = desired_direction.normalized() if magnitude > 0.0 else Vector2.ZERO
	var input_speed: float = max_speed * magnitude
	var current_direction: Vector2 = current_velocity.normalized()
	var turn_angle: float = 0.0
	if not current_direction.is_zero_approx() and not target_direction.is_zero_approx():
		turn_angle = current_direction.angle_to(target_direction)
	var cut_factor: float = cut_speed_factor(current_direction, target_direction, effective_agility)
	var target_speed: float = input_speed * cut_factor
	var acceleration: float = MatchConstants.PLAYER_BASE_ACCEL_PX_S2 + effective_agility * MatchConstants.PLAYER_AGILITY_ACCEL_SCALE
	var turn_rate: float = MatchConstants.PLAYER_BASE_TURN_RATE_RAD_S + effective_agility * MatchConstants.PLAYER_AGILITY_TURN_RATE_SCALE
	var steered_direction: Vector2 = target_direction
	if not current_direction.is_zero_approx():
		if target_direction.is_zero_approx():
			steered_direction = current_direction
		else:
			var limited_turn: float = clampf(turn_angle, -turn_rate * delta, turn_rate * delta)
			steered_direction = current_direction.rotated(limited_turn)
	var current_speed: float = current_velocity.length()
	var next_speed: float = move_toward(current_speed, target_speed, acceleration * delta)
	if target_direction.is_zero_approx():
		next_speed = move_toward(current_speed, 0.0, acceleration * delta)
	var next_velocity: Vector2 = steered_direction * next_speed
	var sprinting: bool = next_velocity.length() > max_speed * MatchConstants.PLAYER_SPRINT_THRESHOLD
	var next_stamina: float = current_stamina
	if sprinting:
		var stamina_drain_factor: float = clampf(1.5 - stamina_attribute / 100.0, 0.5, 1.5)
		next_stamina -= MatchConstants.PLAYER_SPRINT_STAMINA_DRAIN_PER_S * stamina_drain_factor * delta
	else:
		var recovery_factor: float = 0.5 + stamina_attribute / 100.0
		next_stamina += MatchConstants.PLAYER_STAMINA_RECOVERY_PER_S * recovery_factor * delta
	next_stamina = clampf(next_stamina, 0.0, 100.0)
	var stamina_adjusted_cap: float = max_speed_px_s(speed_attribute, next_stamina)
	if next_velocity.length() > stamina_adjusted_cap:
		next_velocity = next_velocity.normalized() * stamina_adjusted_cap
	return {
		"velocity": next_velocity,
		"stamina": next_stamina,
		"is_sprinting": sprinting
	}

static func _has_movement_attributes(attributes: Dictionary) -> bool:
	return attributes.has("speed") and attributes.has("agility") and attributes.has("stamina")
