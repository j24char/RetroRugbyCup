class_name TackleSystem
extends RefCounted

# TKL-01..06 runtime: one active attempt at a time, resolved at the contact tick.
# Works on RugbyPlayer references but never touches the scene tree; all randomness uses MatchRng.

signal tackle_started(tackler: RugbyPlayer, carrier: RugbyPlayer)
signal tackle_made(payload: Dictionary)
signal tackle_missed(payload: Dictionary)
signal collision(payload: Dictionary)
signal fumble_check_requested(payload: Dictionary)

const OUTCOME_NONE: String = ""
const OUTCOME_MADE: String = "made"
const OUTCOME_MISSED: String = "missed"
const OUTCOME_ABORTED: String = "aborted"

var attempt: Dictionary = {}
# A DIVE with nobody to tackle (INP-02 B on defence): {player, end_tick}.
var whiff: Dictionary = {}
var force_success: bool = false
# Fixtures (STA-03): the next tackle attempt misses (stats scenarios need a missed tackle).
var force_miss: bool = false
var last_probability: float = 0.0
var last_roll: float = -1.0
var last_outcome: String = "idle"
var last_approach: String = ""
var last_tackler_count: int = 0

func reset() -> void:
	attempt.clear()
	whiff.clear()
	force_success = false
	force_miss = false
	last_probability = 0.0
	last_roll = -1.0
	last_outcome = "idle"
	last_approach = ""
	last_tackler_count = 0

func is_active() -> bool:
	return not attempt.is_empty()

static func distance_m(first: RugbyPlayer, second: RugbyPlayer) -> float:
	return first.position_m().distance_to(second.position_m())

static func carrier_heading_m(carrier: RugbyPlayer) -> Vector2:
	var velocity_m: Vector2 = velocity_mps(carrier)
	if velocity_m.length() > 0.05:
		return velocity_m.normalized()
	return Vector2(float(carrier.attack_dir), 0.0)

static func velocity_mps(player: RugbyPlayer) -> Vector2:
	return Vector2(
		player.velocity.x / MatchConstants.PX_PER_METER_X,
		player.velocity.y / MatchConstants.PX_PER_METER_Y
	)

static func attribute_data(player: RugbyPlayer) -> Dictionary:
	var definition: PlayerDefinition = player.player_definition
	return {
		"tackling": definition.tackling,
		"strength": definition.strength,
		"agility": definition.agility,
		"speed": definition.speed,
		"stamina": player.current_stamina
	}

# TKL-01: a standing defender within TACKLE_RADIUS_M of the carrier may attempt a tackle.
func can_attempt(tackler: RugbyPlayer, carrier: RugbyPlayer, radius_m: float = MatchConstants.TACKLE_RADIUS_M) -> bool:
	if is_active() or tackler == null or carrier == null:
		return false
	if tackler.team_side == carrier.team_side or not tackler.can_tackle():
		return false
	if carrier.state != PlayerStates.CARRYING:
		return false
	return distance_m(tackler, carrier) <= radius_m

func start_attempt(tackler: RugbyPlayer, carrier: RugbyPlayer, tick: int) -> bool:
	if not can_attempt(tackler, carrier, maxf(MatchConstants.TACKLE_RADIUS_M, MatchConstants.TACKLE_USER_AUTO_RADIUS_M)):
		return false
	var contact_ticks: int = SimTicks.from_seconds(MatchConstants.TACKLE_CONTACT_S)
	attempt = {
		"tackler": tackler,
		"carrier": carrier,
		"start_tick": tick,
		"contact_tick": tick + contact_ticks,
		# INF-05 (M6): the line of the hit, from the tackler through the carrier at the lunge.
		"drive_m": carrier.position_m() - tackler.position_m()
	}
	tackler.set_body_state(PlayerStates.TACKLING, SimTicks.from_seconds(MatchConstants.TACKLE_DURATION_S))
	tackler.drain_stamina(MatchConstants.STAMINA_COST_TACKLE)
	_update_lunge()
	last_outcome = "lunging"
	tackle_started.emit(tackler, carrier)
	return true

# INP-02 B (DIVE) away from any carrier: the player dives in the direction he was running,
# slides along the ground for DIVE_DURATION_S and then gets up like a missed tackler.
func dive_whiff(player: RugbyPlayer, direction_m: Vector2, tick: int) -> bool:
	if player == null or not player.can_tackle() or not whiff.is_empty():
		return false
	var direction: Vector2 = direction_m if not direction_m.is_zero_approx() else Vector2(float(player.attack_dir), 0.0)
	player.set_body_state(PlayerStates.TACKLING, SimTicks.from_seconds(MatchConstants.DIVE_DURATION_S))
	player.velocity = AxisHelpers.m_to_px_dir(direction.normalized(), MatchConstants.TACKLE_LUNGE_SPEED_MPS)
	player.facing = FacingModel.quantize(player.velocity, player.facing)
	player.drain_stamina(MatchConstants.STAMINA_COST_TACKLE)
	whiff = {"player": player, "end_tick": tick + SimTicks.from_seconds(MatchConstants.DIVE_DURATION_S)}
	return true

func _step_whiff(tick: int) -> void:
	if whiff.is_empty():
		return
	var player: RugbyPlayer = whiff["player"]
	if not is_instance_valid(player) or player.state != PlayerStates.TACKLING:
		whiff.clear()
		return
	if tick >= int(whiff["end_tick"]):
		whiff.clear()
		_stumble(player)

func step(tick: int, players: Array[RugbyPlayer], rng: MatchRng) -> Dictionary:
	_step_whiff(tick)
	if not is_active():
		return {"outcome": OUTCOME_NONE}
	_update_lunge()
	if tick < int(attempt["contact_tick"]):
		return {"outcome": OUTCOME_NONE}
	return _resolve(tick, players, rng)

func _update_lunge() -> void:
	var tackler: RugbyPlayer = attempt["tackler"]
	var carrier: RugbyPlayer = attempt["carrier"]
	var direction_px: Vector2 = carrier.global_position - tackler.global_position
	if direction_px.is_zero_approx():
		tackler.velocity = Vector2.ZERO
		return
	var direction_m: Vector2 = Vector2(
		direction_px.x / MatchConstants.PX_PER_METER_X,
		direction_px.y / MatchConstants.PX_PER_METER_Y
	).normalized()
	tackler.velocity = AxisHelpers.m_to_px_dir(direction_m, MatchConstants.TACKLE_LUNGE_SPEED_MPS)
	tackler.facing = FacingModel.quantize(tackler.velocity, tackler.facing)

func _resolve(tick: int, players: Array[RugbyPlayer], rng: MatchRng) -> Dictionary:
	var tackler: RugbyPlayer = attempt["tackler"]
	var carrier: RugbyPlayer = attempt["carrier"]
	var drive_m: Vector2 = attempt.get("drive_m", Vector2.ZERO)
	attempt.clear()
	var base_payload: Dictionary = {
		"tackler": tackler,
		"carrier": carrier,
		"tackler_id": str(tackler.name),
		"carrier_id": str(carrier.name),
		"tick": tick,
		"drive_direction_m": drive_m
	}
	if carrier.state != PlayerStates.CARRYING:
		tackler.set_body_state(PlayerStates.IDLE)
		last_outcome = OUTCOME_ABORTED
		return {"outcome": OUTCOME_ABORTED, "payload": base_payload}
	var to_tackler: Vector2 = tackler.position_m() - carrier.position_m()
	if to_tackler.length() > MatchConstants.TACKLE_CONTACT_REACH_M:
		return _miss(tackler, base_payload, "out_of_reach")
	var approach: TackleModel.Approach = TackleModel.classify_approach(carrier_heading_m(carrier), to_tackler)
	var tackler_count: int = 0
	for player: RugbyPlayer in players:
		if player.team_side == carrier.team_side:
			continue
		if not (player.can_tackle() or player == tackler):
			continue
		if player.position_m().distance_to(carrier.position_m()) <= MatchConstants.TACKLE_RADIUS_M:
			tackler_count += 1
	tackler_count = maxi(tackler_count, 1)
	last_approach = TackleModel.APPROACH_NAMES[approach]
	last_tackler_count = tackler_count
	last_probability = TackleModel.success_probability(
		attribute_data(tackler), attribute_data(carrier), approach, tackler_count
	)
	last_roll = rng.randf()
	var payload: Dictionary = base_payload.duplicate()
	payload.merge({
		"probability": last_probability,
		"roll": last_roll,
		"approach": last_approach,
		"tackler_count": tackler_count
	})
	if force_miss:
		force_miss = false
		return _miss(tackler, payload, "forced")
	if force_success or last_roll <= last_probability:
		last_outcome = OUTCOME_MADE
		var collision_payload: Dictionary = TackleModel.collision_payload(
			str(tackler.name),
			str(carrier.name),
			velocity_mps(tackler),
			velocity_mps(carrier),
			float(tackler.player_definition.strength),
			float(carrier.player_definition.strength),
			carrier.position_m(),
			tick
		)
		collision.emit(collision_payload)
		fumble_check_requested.emit({
			"carrier_id": str(carrier.name),
			"tackler_id": str(tackler.name),
			"strength_diff": collision_payload["strength_diff"],
			"impact_direction_m": to_tackler.normalized() * -1.0,
			"carrier_agility": carrier.player_definition.agility,
			"tick": tick
		})
		payload["collision"] = collision_payload
		tackle_made.emit(payload)
		return {"outcome": OUTCOME_MADE, "payload": payload}
	return _miss(tackler, payload, "roll")

func _miss(tackler: RugbyPlayer, payload: Dictionary, reason: String) -> Dictionary:
	last_outcome = OUTCOME_MISSED
	payload["reason"] = reason
	_stumble(tackler)
	tackle_missed.emit(payload)
	return {"outcome": OUTCOME_MISSED, "payload": payload}

# TKL-03: the failed tackler stumbles for TACKLER_STUMBLE_S and cannot tackle meanwhile.
func _stumble(tackler: RugbyPlayer) -> void:
	tackler.set_body_state(PlayerStates.STUMBLING, SimTicks.from_seconds(MatchConstants.TACKLER_STUMBLE_S))
