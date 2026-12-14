class_name BreakdownSystem
extends RefCounted

# BRK-01..08, REC-01..04, TKL-10/11 runtime. Operates on RugbyPlayer references only;
# MatchController owns possession, the ball node, and control switching.

signal breakdown_started(bp_m: Vector2)
signal player_joined(player: RugbyPlayer)
signal recoverer_changed(player: RugbyPlayer, reason: String)
signal roll_away_recorded(record: Dictionary)
signal ruck_resolved(attacking_team: String, retained: bool)
signal turnover_won(team: String)

const EVENT_NONE: String = ""
const EVENT_TURNOVER: String = "turnover"
const EVENT_PICKUP: String = "pickup"
const EVENT_CONTEST_PICKUP: String = "contest_pickup"

var model: BreakdownModel = BreakdownModel.new()
var offside_gate: OffsideGate = OffsideGate.new()
var active: bool = false
var tackled: RugbyPlayer
var tackler: RugbyPlayer
var bound_players: Array[RugbyPlayer] = []
var recoverer: RugbyPlayer
var recoverer_reason: String = ""
var recoverer_arrived_tick: int = -1
var cpu_pickup_delay_ticks: int = -1
var start_tick: int = 0
var user_team: String = ""
var assisted_roll_away: bool = MatchConstants.ASSISTED_ROLL_AWAY_DEFAULT
var difficulty: String = "normal"
var roll: Dictionary = {}
var roll_away_record: Dictionary = {}
var contest_players: Array[RugbyPlayer] = []
var contest_winner: RugbyPlayer
var user_pickup_available_ticks: int = 0
var last_resolution: Dictionary = {}

func configure(user_side: String, assisted: bool, difficulty_value: String, block_when_outnumbered: bool) -> void:
	user_team = user_side
	assisted_roll_away = assisted
	difficulty = difficulty_value
	model.block_recovery_when_outnumbered = block_when_outnumbered

func reset() -> void:
	active = false
	tackled = null
	tackler = null
	bound_players.clear()
	recoverer = null
	recoverer_reason = ""
	recoverer_arrived_tick = -1
	cpu_pickup_delay_ticks = -1
	roll = {}
	roll_away_record = {}
	contest_players.clear()
	contest_winner = null
	user_pickup_available_ticks = 0
	model.resolved = true

func ball_m() -> Vector2:
	return model.ball_m

func attacking_team() -> String:
	return model.attacking_team

func defending_team() -> String:
	return model.defending_team

func elapsed_ticks() -> int:
	return model.elapsed_ticks

# TKL-04/05: both players go to ground, BP and the ball placement are recorded.
func start(
	tackled_player: RugbyPlayer,
	tackler_player: RugbyPlayer,
	tick: int,
	rng: MatchRng
) -> void:
	reset()
	active = true
	tackled = tackled_player
	tackler = tackler_player
	start_tick = tick
	var attack_dir: int = tackled.attack_dir
	var bp: Vector2 = tackled.position_m()
	var ball_point: Vector2 = RuckGeometry.ball_placement_m(bp, attack_dir)
	model.start(bp, ball_point, tackled.team_side, tackler.team_side, attack_dir)
	tackled.set_body_state(PlayerStates.GROUNDED_TACKLED)
	tackled.drain_stamina(MatchConstants.STAMINA_COST_TACKLED)
	var side_sign: float = signf(tackler.position_m().y - bp.y)
	if is_zero_approx(side_sign):
		side_sign = 1.0
	var landing: Vector2 = bp + Vector2(
		-float(attack_dir) * MatchConstants.TACKLER_LANDING_OFFSET_X_M,
		side_sign * MatchConstants.TACKLER_LANDING_OFFSET_Y_M
	)
	tackler.global_position = PitchModel.meters_to_px(landing)
	tackler.set_body_state(PlayerStates.GROUNDED_TACKLER)
	_configure_roll(rng, side_sign)
	breakdown_started.emit(bp)

# TKL-11: user tackler rolls automatically with assistedRollAway; AI tacklers roll unless the
# difficulty-based failure roll hits.
func _configure_roll(rng: MatchRng, side_sign: float) -> void:
	var is_user: bool = tackler.team_side == user_team
	var fail_probability: float = 0.0 if is_user else RecoverySystem.roll_away_failure_probability(difficulty)
	var fail_roll: float = -1.0
	var will_fail: bool = false
	if not is_user:
		fail_roll = rng.randf()
		will_fail = fail_roll < fail_probability
	roll = {
		"is_user": is_user,
		"automatic": (not is_user) or assisted_roll_away,
		"will_fail": will_fail,
		"fail_probability": fail_probability,
		"fail_roll": fail_roll,
		"direction": side_sign,
		"rolling": false,
		"done": false
	}

func roll_away_window_open() -> bool:
	return active and model.elapsed_ticks < SimTicks.from_seconds(MatchConstants.ROLL_AWAY_S)

func is_in_ruck_channel(player: RugbyPlayer) -> bool:
	if not active or player == null:
		return false
	return RuckGeometry.in_ruck_channel(player.position_m(), model.ball_m, model.attack_dir)

# Contextual ROLL AWAY (slot C) for a user tackler when assistance is off.
func manual_roll_available() -> bool:
	return (
		roll_away_window_open()
		and bool(roll.get("is_user", false))
		and not bool(roll.get("automatic", true))
		and not bool(roll.get("rolling", false))
		and not bool(roll.get("done", false))
	)

func request_roll_away(joystick_y: float) -> bool:
	if not manual_roll_available():
		return false
	if not is_zero_approx(joystick_y):
		roll["direction"] = signf(joystick_y)
	_begin_roll()
	return true

func _begin_roll() -> void:
	roll["rolling"] = true
	tackler.set_body_state(PlayerStates.GROUNDED_ROLLED)

func _step_roll(delta_s: float) -> void:
	if roll.is_empty() or tackler == null:
		return
	var window_ticks: int = SimTicks.from_seconds(MatchConstants.ROLL_AWAY_S)
	if (
		bool(roll["automatic"])
		and not bool(roll["will_fail"])
		and not bool(roll["rolling"])
		and not bool(roll["done"])
		and model.elapsed_ticks >= SimTicks.from_seconds(MatchConstants.ROLL_AWAY_ASSIST_DELAY_S)
	):
		_begin_roll()
	if bool(roll["rolling"]) and not bool(roll["done"]):
		var offset_y: float = tackler.position_m().y - model.ball_m.y
		var target_offset: float = MatchConstants.RUCK_CHANNEL_W_M * 0.5 + MatchConstants.ROLL_AWAY_CLEARANCE_M
		if absf(offset_y) >= target_offset and signf(offset_y) == float(roll["direction"]):
			roll["done"] = true
		elif model.elapsed_ticks < window_ticks:
			var step_m: float = float(roll["direction"]) * MatchConstants.ROLL_AWAY_SPEED_MPS * delta_s
			tackler.global_position.y += step_m * MatchConstants.PX_PER_METER_Y
	# INF-03 data for M6 (no penalty in M4): who was still in the channel at ROLL_AWAY_S.
	if model.elapsed_ticks == window_ticks and roll_away_record.is_empty():
		roll_away_record = {
			"tackler_id": str(tackler.name),
			"team": tackler.team_side,
			"in_channel": is_in_ruck_channel(tackler),
			"rolled": bool(roll["rolling"]),
			"failed_roll": bool(roll["will_fail"]),
			"tick": start_tick + window_ticks
		}
		roll_away_recorded.emit(roll_away_record.duplicate())

# BRK-02: standing, unbound, ungrounded players inside the zone may join (OffsideGate permitting).
func can_join(player: RugbyPlayer) -> bool:
	if not active or player == null or not player.is_standing_unbound():
		return false
	if player == recoverer or player.state == PlayerStates.CARRYING:
		return false
	if not RuckGeometry.in_breakdown_zone(player.position_m(), model.bp_m):
		return false
	return offside_gate.can_join(player, model)

func join(player: RugbyPlayer) -> bool:
	if not can_join(player):
		return false
	# INF-01: the referee judges the join from where the player was before the bind snap.
	offside_gate.on_join(player, self, player.position_m())
	player.set_body_state(PlayerStates.RUCK_BOUND)
	player.drain_stamina(MatchConstants.STAMINA_COST_RUCK_JOIN)
	var to_bp: Vector2 = model.bp_m - player.position_m()
	if to_bp.length() > MatchConstants.BRK_BIND_SNAP_M:
		player.global_position = PitchModel.meters_to_px(
			model.bp_m - to_bp.normalized() * MatchConstants.BRK_BIND_SNAP_M
		)
	player.facing = FacingModel.quantize(AxisHelpers.m_to_px_dir(to_bp.normalized(), 1.0), player.facing)
	bound_players.append(player)
	player_joined.emit(player)
	return true

# BRK-03: only bound players inside the zone count; the grounded pair never counts.
func count_bound(team: String) -> int:
	var count: int = 0
	for player: RugbyPlayer in bound_players:
		if player.team_side == team and player.is_bound() and RuckGeometry.in_breakdown_zone(player.position_m(), model.bp_m):
			count += 1
	return count

func is_user_attacking() -> bool:
	return model.attacking_team == user_team

# REC-01/02 recoverer choice from the attacking team.
func refresh_recoverer(team_players: Array[RugbyPlayer], rng: MatchRng) -> void:
	if recoverer != null and _recoverer_available(recoverer):
		return
	var candidates: Array[Dictionary] = []
	for player: RugbyPlayer in team_players:
		candidates.append({
			"id": str(player.name),
			"position_number": player.player_definition.position_number,
			"position_m": player.position_m(),
			"available": _recoverer_available(player)
		})
	var choice: Dictionary = RecoverySystem.pick(candidates, model.ball_m, rng)
	var previous: RugbyPlayer = recoverer
	recoverer = null
	recoverer_reason = str(choice["reason"])
	for player: RugbyPlayer in team_players:
		if str(player.name) == str(choice["id"]):
			recoverer = player
	if previous != null and recoverer != previous:
		recoverer_reason += " (re-picked: previous recoverer unavailable)"
	recoverer_arrived_tick = -1
	cpu_pickup_delay_ticks = -1
	recoverer_changed.emit(recoverer, recoverer_reason)

func _recoverer_available(player: RugbyPlayer) -> bool:
	return (
		player != null
		and player != tackled
		and player != tackler
		and player.team_side == model.attacking_team
		and player.is_standing_unbound()
		and not bound_players.has(player)
	)

func recoverer_in_pickup_range() -> bool:
	if recoverer == null:
		return false
	return recoverer.position_m().distance_to(model.ball_m) <= MatchConstants.PICKUP_RADIUS_M

# REC-01 user team: PICK UP is active within PICKUP_RADIUS after BRK_MIN_S (BRK-05 flag aware).
func user_pickup_available() -> bool:
	return active and is_user_attacking() and recoverer_in_pickup_range() and model.pickup_allowed()

func cpu_pickup_due_tick() -> int:
	if recoverer_arrived_tick < 0 or cpu_pickup_delay_ticks < 0:
		return -1
	return recoverer_arrived_tick + cpu_pickup_delay_ticks

# One fixed tick. Returns {"event": String, "picker": RugbyPlayer}.
func step(
	tick: int,
	attacking_players: Array[RugbyPlayer],
	all_players: Array[RugbyPlayer],
	rng: MatchRng,
	delta_s: float
) -> Dictionary:
	if not active:
		return {"event": EVENT_NONE}
	for player: RugbyPlayer in bound_players:
		player.drain_stamina(MatchConstants.STAMINA_COST_RUCK_PER_S * delta_s)
	var event: BreakdownModel.Event = model.step(
		count_bound(model.attacking_team), count_bound(model.defending_team)
	)
	_step_roll(delta_s)
	if event == BreakdownModel.Event.TURNOVER:
		return {"event": EVENT_TURNOVER, "picker": _nearest_bound(model.defending_team, rng)}
	if event == BreakdownModel.Event.TIMEOUT and contest_players.is_empty():
		_start_contest(all_players)
	if not contest_players.is_empty():
		return _step_contest(rng)
	refresh_recoverer(attacking_players, rng)
	if recoverer == null:
		return {"event": EVENT_NONE}
	_drive(recoverer, MatchConstants.RECOVERY_ARRIVAL_SLACK_M)
	if recoverer_in_pickup_range() and recoverer_arrived_tick < 0:
		recoverer_arrived_tick = tick
		if not is_user_attacking():
			cpu_pickup_delay_ticks = RecoverySystem.cpu_pickup_delay_ticks(rng)
	# Soft-lock guard (M4 follow-up): if the user leaves PICK UP available for
	# BRK_USER_AUTO_PICKUP_S without pressing it, the 9 picks the ball up anyway.
	if user_pickup_available():
		user_pickup_available_ticks += 1
		if user_pickup_available_ticks >= SimTicks.from_seconds(MatchConstants.BRK_USER_AUTO_PICKUP_S):
			return {"event": EVENT_PICKUP, "picker": recoverer}
	else:
		user_pickup_available_ticks = 0
	if (
		not is_user_attacking()
		and cpu_pickup_delay_ticks >= 0
		and tick >= cpu_pickup_due_tick()
		and recoverer_in_pickup_range()
		and model.pickup_allowed()
	):
		return {"event": EVENT_PICKUP, "picker": recoverer}
	return {"event": EVENT_NONE}

func _drive(player: RugbyPlayer, slack_m: float) -> void:
	var ball_px: Vector2 = PitchModel.meters_to_px(model.ball_m)
	var offset_px: Vector2 = ball_px - player.global_position
	var distance_m: float = player.position_m().distance_to(model.ball_m)
	if distance_m <= slack_m:
		player.set_move_command(Vector2.ZERO, 0.0)
	else:
		# Arrive behaviour: ease off near the ball so the turn-rate-limited mover does not orbit.
		var magnitude: float = clampf(
			distance_m / MatchConstants.RECOVERY_ARRIVE_SLOWDOWN_M,
			MatchConstants.RECOVERY_ARRIVE_MIN_MAGNITUDE,
			1.0
		)
		player.set_move_command(offset_px.normalized(), magnitude)

func _nearest_bound(team: String, rng: MatchRng) -> RugbyPlayer:
	var best: Array[RugbyPlayer] = []
	var best_distance: float = INF
	for player: RugbyPlayer in bound_players:
		if player.team_side != team:
			continue
		var distance: float = player.position_m().distance_to(model.ball_m)
		if distance < best_distance - MatchConstants.RECOVERY_DISTANCE_TIE_EPSILON_M:
			best_distance = distance
			best.clear()
			best.append(player)
		elif absf(distance - best_distance) <= MatchConstants.RECOVERY_DISTANCE_TIE_EPSILON_M:
			best.append(player)
	if best.is_empty():
		return null
	return best[0] if best.size() == 1 else best[rng.randi_range(0, best.size() - 1)]

# BRK-07: nobody bound and no pickup for BRK_TIMEOUT_S -> the nearest standing player of each
# team contests; the first inside PICKUP_RADIUS (nearest on a tie) recovers.
func _start_contest(all_players: Array[RugbyPlayer]) -> void:
	for team: String in [model.attacking_team, model.defending_team]:
		var nearest: RugbyPlayer
		var nearest_distance: float = INF
		for player: RugbyPlayer in all_players:
			if player.team_side != team or not player.is_standing_unbound() or player.state == PlayerStates.CARRYING:
				continue
			var distance: float = player.position_m().distance_to(model.ball_m)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = player
		if nearest != null:
			contest_players.append(nearest)

func _step_contest(rng: MatchRng) -> Dictionary:
	if contest_winner == null or not contest_winner.is_standing_unbound():
		contest_winner = _nearest_of(contest_players.filter(
			func(player: RugbyPlayer) -> bool: return player.is_standing_unbound()
		), rng)
	if contest_winner == null:
		return {"event": EVENT_NONE}
	_drive(contest_winner, 0.0)
	if contest_winner.position_m().distance_to(model.ball_m) <= MatchConstants.PICKUP_RADIUS_M:
		return {"event": EVENT_CONTEST_PICKUP, "picker": contest_winner}
	return {"event": EVENT_NONE}

func _nearest_of(candidates: Array, rng: MatchRng) -> RugbyPlayer:
	var best: Array[RugbyPlayer] = []
	var best_distance: float = INF
	for player: RugbyPlayer in candidates:
		var distance: float = player.position_m().distance_to(model.ball_m)
		if distance < best_distance - MatchConstants.RECOVERY_DISTANCE_TIE_EPSILON_M:
			best_distance = distance
			best.clear()
			best.append(player)
		elif absf(distance - best_distance) <= MatchConstants.RECOVERY_DISTANCE_TIE_EPSILON_M:
			best.append(player)
	if best.is_empty():
		return null
	return best[0] if best.size() == 1 else best[rng.randi_range(0, best.size() - 1)]

# REC-03 / BRK-04 resolution: everyone bound releases, the grounded pair gets up.
func finish(picker: RugbyPlayer, turnover: bool, tick: int = -1) -> Dictionary:
	var attacking: String = model.attacking_team
	var retained: bool = picker != null and picker.team_side == attacking and not turnover
	for player: RugbyPlayer in bound_players:
		if player.is_bound():
			player.set_body_state(PlayerStates.IDLE)
	for player: RugbyPlayer in [tackled, tackler]:
		if player != null and (player.is_grounded or player.state == PlayerStates.GETTING_UP):
			player.set_body_state(PlayerStates.GETTING_UP, SimTicks.from_seconds(MatchConstants.GET_UP_S))
	for player: RugbyPlayer in contest_players:
		player.set_move_command(Vector2.ZERO, 0.0)
	if recoverer != null:
		recoverer.set_move_command(Vector2.ZERO, 0.0)
	last_resolution = {
		"attacking_team": attacking,
		"retained": retained,
		"turnover": turnover or not retained,
		"picker_id": str(picker.name) if picker != null else "",
		"picker_team": picker.team_side if picker != null else "",
		"elapsed_ticks": model.elapsed_ticks,
		"tick": tick if tick >= 0 else start_tick + model.elapsed_ticks
	}
	model.resolved = true
	active = false
	ruck_resolved.emit(attacking, retained)
	if not retained and picker != null:
		turnover_won.emit(picker.team_side)
	return last_resolution
