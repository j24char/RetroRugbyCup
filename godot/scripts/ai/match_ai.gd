class_name MatchAI
extends RefCounted

# M7 AI and tactical positioning (PRD 9, AI-01..13) for every player the user does not
# control, on both teams. It runs inside a real match (MatchFlow) during live play and restart
# flights; set pieces stay with MatchFlow's formations. Each tick it gives every AI player one
# move command from a role:
#   attack  - CPU carrier (run / pass / kick / drop goal), 9 at the base, backline echelon,
#             forward pods, ruck joiners, fullback and blind wing;
#   defence - chasers who tackle after a difficulty-based reaction time, a line that holds
#             behind the ruck offside line then advances (line speed) onto each attacker's
#             inside shoulder, pillar and post, ruck commitment by difficulty, fullback and
#             blind-wing pendulum;
#   contest - kick receivers and onside chasers; offside team-mates of the kicker retreat.
# Randomness comes from its own seeded RNG (match seed + AI_RNG_SEED_OFFSET).

var controller: MatchController
var enabled: bool = false
var difficulty: String = "normal"
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var def_gap: Dictionary = {"home": MatchConstants.AI_DEF_LINE_GAP_M, "away": MatchConstants.AI_DEF_LINE_GAP_M}
var decision_ticks: int = 0
var carrier_since_tick: int = 0
var last_carrier: RugbyPlayer
var tackle_in_range_since: Dictionary = {}
var ruck_joiners: Dictionary = {}
var ruck_start_tick: int = -1
var last_update_usec: int = 0
var worst_update_usec: int = 0
var total_update_usec: int = 0
var update_count: int = 0
var decisions: Dictionary = {"pass": 0, "kick": 0, "drop_goal": 0, "tackle": 0}
# Last move target per AI player this tick: {player: {"target": Vector2, "urgent": bool}}.
var last_commands: Dictionary = {}
# Positioning players that have reached their spot (hysteresis, AIModel.positioning_move).
var arrived: Dictionary = {}

func configure(match_controller: MatchController) -> void:
	controller = match_controller

func start(seed_value: int, difficulty_value: String) -> void:
	enabled = true
	difficulty = difficulty_value
	rng.seed = seed_value + MatchConstants.AI_RNG_SEED_OFFSET
	def_gap = {"home": MatchConstants.AI_DEF_LINE_GAP_M, "away": MatchConstants.AI_DEF_LINE_GAP_M}
	decision_ticks = 0
	last_carrier = null
	tackle_in_range_since.clear()
	ruck_joiners.clear()
	arrived.clear()
	ruck_start_tick = -1
	decisions = {"pass": 0, "kick": 0, "drop_goal": 0, "tackle": 0}
	worst_update_usec = 0
	total_update_usec = 0
	update_count = 0

func stop() -> void:
	enabled = false

func other(team: String) -> String:
	return "away" if team == "home" else "home"

func dir_of(team: String) -> int:
	return int(controller.attack_dir_by_team.get(team, 1 if team == "home" else -1))

func tick_now() -> int:
	return controller.simulation_tick

# ---- per tick -----------------------------------------------------------------------------

func update() -> void:
	if not enabled or controller.players.is_empty():
		return
	var machine: MatchStateMachine = controller.flow.state_machine
	if not (machine.is_live_play() or machine.state == MatchStateMachine.KICKOFF_IN_FLIGHT):
		return
	var start_usec: int = Time.get_ticks_usec()
	var ball: Ball = controller.ball
	var carrier: RugbyPlayer = ball.carrier if ball.state == MatchConstants.BALL_STATE_CARRIED else null
	var breakdown: BreakdownSystem = controller.flow.breakdown
	if carrier != last_carrier:
		last_carrier = carrier
		carrier_since_tick = tick_now()
	if breakdown.active and ruck_start_tick != breakdown.start_tick:
		ruck_start_tick = breakdown.start_tick
		ruck_joiners.clear()
		for team: String in ["home", "away"]:
			def_gap[team] = MatchConstants.AI_DEF_LINE_GAP_M
	_cpu_drop_goal_strike()
	var base: Vector2 = PitchModel.px_to_m(controller.ball_position)
	var attack: String = ""
	if carrier != null:
		attack = carrier.team_side
		base = carrier.position_m()
	elif breakdown.active:
		attack = breakdown.attacking_team()
		base = breakdown.model.bp_m
	elif controller.pass_receiver != null and is_instance_valid(controller.pass_receiver) and ball.state == MatchConstants.BALL_STATE_IN_FLIGHT and not controller.kick_active_in_flight:
		attack = controller.pass_team_side
		base = controller.pass_receiver.position_m()
	if attack.is_empty():
		_update_contest(ball)
	else:
		for team: String in ["home", "away"]:
			def_gap[team] = AIModel.advance_gap(float(def_gap[team]), 1.0 / MatchConstants.PLAYER_SIMULATION_HZ) if carrier != null and team != attack else float(def_gap[team])
		_update_attack(attack, base, carrier, breakdown)
		_update_defence(other(attack), attack, base, carrier, breakdown)
	last_update_usec = Time.get_ticks_usec() - start_usec
	worst_update_usec = maxi(worst_update_usec, last_update_usec)
	total_update_usec += last_update_usec
	update_count += 1

func is_ai_player(player: RugbyPlayer) -> bool:
	if player == null or player.is_injured or not player.is_standing_unbound():
		return false
	if controller.flow.user_control_enabled and player == controller.controlled_player:
		return false
	var breakdown: BreakdownSystem = controller.flow.breakdown
	if breakdown.active and (player == breakdown.recoverer or breakdown.contest_players.has(player)):
		return false
	return true

func _command(player: RugbyPlayer, target_m: Vector2, urgent: bool = false) -> void:
	last_commands[player] = {"target": target_m, "urgent": urgent}
	var move: Dictionary
	if urgent:
		move = AIModel.move_toward(player.position_m(), target_m, true)
		arrived.erase(player)
	else:
		var velocity_m: Vector2 = Vector2(player.velocity.x / MatchConstants.PX_PER_METER_X, player.velocity.y / MatchConstants.PX_PER_METER_Y)
		move = AIModel.positioning_move(player.position_m(), target_m, velocity_m, arrived.has(player))
		if bool(move["arrived"]):
			arrived[player] = true
		else:
			arrived.erase(player)
	var direction_m: Vector2 = move["direction"]
	if direction_m.is_zero_approx():
		player.set_move_command(Vector2.ZERO, 0.0)
		# Playtest fix: a player holding his spot watches the ball.
		player.face_point_m = PitchModel.px_to_m(controller.ball_position)
		return
	var direction_px: Vector2 = Vector2(direction_m.x * MatchConstants.PX_PER_METER_X, direction_m.y * MatchConstants.PX_PER_METER_Y).normalized()
	player.set_move_command(direction_px, float(move["magnitude"]))

func _team(team: String) -> Array[RugbyPlayer]:
	return (controller.home_team if team == "home" else controller.away_team).players

func _by_number(team: String) -> Dictionary:
	var result: Dictionary = {}
	for player: RugbyPlayer in _team(team):
		result[player.player_definition.position_number] = player
	return result

func _nearest(players: Array[RugbyPlayer], point_m: Vector2, count: int, exclude: Array = []) -> Array[RugbyPlayer]:
	var pool: Array[RugbyPlayer] = []
	for player: RugbyPlayer in players:
		if exclude.has(player) or player.is_injured or not player.is_standing_unbound():
			continue
		pool.append(player)
	pool.sort_custom(func(a: RugbyPlayer, b: RugbyPlayer) -> bool:
		var da: float = a.position_m().distance_squared_to(point_m)
		var db: float = b.position_m().distance_squared_to(point_m)
		return da < db or (da == db and str(a.name) < str(b.name))
	)
	return pool.slice(0, count)

# ---- attack (AI-03/04/05/06/11) ------------------------------------------------------------

func _update_attack(team: String, base: Vector2, carrier: RugbyPlayer, breakdown: BreakdownSystem) -> void:
	var dir: int = dir_of(team)
	var open: float = AIModel.open_side(base.y)
	var numbers: Dictionary = _by_number(team)
	var assigned: Dictionary = {}
	if carrier != null and carrier.team_side == team and is_ai_carrier(carrier):
		_drive_carrier(carrier, dir)
	if carrier != null:
		assigned[carrier] = true
	# AI-06: on a tackle the nearest forwards sprint in and bind from behind.
	if breakdown.active and breakdown.attacking_team() == team:
		_ruck_joiners(team, breakdown, MatchConstants.AI_ATTACK_RUCK_JOINERS, assigned)
	# AI-03: the 9 to the base (the BreakdownSystem drives the designated recoverer itself).
	var nine: RugbyPlayer = numbers.get(9)
	if nine != null and not assigned.has(nine) and is_ai_player(nine):
		assigned[nine] = true
		_command(nine, Vector2(base.x - float(dir) * MatchConstants.AI_NINE_DEPTH_M, base.y + open * 1.5))
	# AI-04: echelon of 10, 12, 13 and the open wing.
	var echelon: Array[RugbyPlayer] = []
	for number: int in AIModel.ECHELON_ORDER:
		echelon.append(numbers.get(number))
	echelon.append(numbers.get(AIModel.open_wing(dir, base.y)))
	var slot: int = 0
	for player: RugbyPlayer in echelon:
		if player == null or assigned.has(player):
			continue
		assigned[player] = true
		var target: Vector2 = AIModel.echelon_slot(base, dir, slot, open)
		target.y = AIModel.clamp_y(target.y, AIModel.is_wing(player.player_definition.position_number))
		slot += 1
		if is_ai_player(player):
			_command(player, target, not AIModel.is_behind(player.position_m().x, base.x, dir, 0.5))
	var blind: RugbyPlayer = numbers.get(AIModel.blind_wing(dir, base.y))
	if blind != null and not assigned.has(blind):
		assigned[blind] = true
		if is_ai_player(blind):
			_command(blind, Vector2(base.x - float(dir) * MatchConstants.AI_BLIND_WING_DEPTH_M, AIModel.clamp_y(base.y - open * MatchConstants.AI_BLIND_WING_WIDTH_M, true)))
	var fullback: RugbyPlayer = numbers.get(15)
	if fullback != null and not assigned.has(fullback):
		assigned[fullback] = true
		if is_ai_player(fullback):
			_command(fullback, Vector2(base.x - float(dir) * MatchConstants.AI_FULLBACK_ATTACK_DEPTH_M, AIModel.clamp_y(base.y + open * 8.0)))
	var pods: Array[Array] = [AIModel.POD_1, AIModel.POD_2, AIModel.POD_3]
	for pod_index: int in range(pods.size()):
		var member: int = 0
		for number: int in pods[pod_index]:
			var forward: RugbyPlayer = numbers.get(number)
			if forward == null or assigned.has(forward):
				member += 1
				continue
			assigned[forward] = true
			var target: Vector2 = AIModel.pod_slot(base, dir, pod_index, member, open)
			target.y = AIModel.clamp_y(target.y)
			member += 1
			if is_ai_player(forward):
				_command(forward, target, not AIModel.is_behind(forward.position_m().x, base.x, dir, 0.5))

func is_ai_carrier(carrier: RugbyPlayer) -> bool:
	return not (controller.flow.user_control_enabled and carrier == controller.controlled_player) and carrier.can_handle_ball()

func _nearest_opponent_m(player: RugbyPlayer, ahead_only: bool) -> Variant:
	var best: Variant = null
	var best_distance: float = INF
	for opponent: RugbyPlayer in _team(other(player.team_side)):
		if opponent.is_injured or opponent.is_down_or_bound():
			continue
		if ahead_only and float(player.attack_dir) * (opponent.position_m().x - player.position_m().x) < -1.0:
			continue
		var distance: float = opponent.position_m().distance_to(player.position_m())
		if distance < best_distance:
			best_distance = distance
			best = opponent.position_m()
	return best

func _drive_carrier(carrier: RugbyPlayer, dir: int) -> void:
	if controller.kick_mode_a_aiming or controller.kick_mode_b_charging or controller.kick_drop_pending or controller.kick_windup_ticks_remaining > 0:
		carrier.set_move_command(Vector2.ZERO, 0.0)
		return
	var nearest: Variant = _nearest_opponent_m(carrier, true)
	var direction_m: Vector2 = AIModel.carrier_direction(carrier.position_m(), dir, nearest)
	var to_line: float = absf(PitchModel.opp_try_line_x(Vector2(float(dir), 0.0)) - carrier.position_m().x)
	var clear: bool = nearest == null or carrier.position_m().distance_to(nearest) > MatchConstants.AI_FINISH_CLEAR_M
	if to_line < MatchConstants.AI_FINISH_RANGE_M and clear:
		direction_m = AIModel.finishing_direction(carrier.position_m(), dir)
	carrier.set_move_command(Vector2(direction_m.x * MatchConstants.PX_PER_METER_X, direction_m.y * MatchConstants.PX_PER_METER_Y).normalized(), 1.0)
	# AI-03: the 9 at the base distributes almost at once (a box kick or a run is rarer).
	var is_nine: bool = carrier.player_definition.position_number == 9
	if is_nine and controller.flow.state_machine.state == MatchStateMachine.OPEN_PLAY and tick_now() - carrier_since_tick >= SimTicks.from_seconds(MatchConstants.AI_NINE_HOLD_S) and tick_now() - carrier_since_tick < SimTicks.from_seconds(MatchConstants.AI_NINE_HOLD_S) + 2:
		if rng.randf() < MatchConstants.AI_NINE_PASS_PROBABILITY and _ai_pass(carrier, dir):
			return
	decision_ticks -= 1
	if decision_ticks > 0 or tick_now() - carrier_since_tick < SimTicks.from_seconds(MatchConstants.AI_MIN_HOLD_S):
		return
	decision_ticks = SimTicks.from_seconds(MatchConstants.AI_DECISION_S)
	if controller.flow.state_machine.state != MatchStateMachine.OPEN_PLAY:
		return
	var position: Vector2 = carrier.position_m()
	var pressure: float = position.distance_to(nearest) if nearest != null else INF
	var own_line: float = absf(position.x - PitchModel.own_try_line_x(Vector2(float(dir), 0.0)))
	# AI-11: drop goal (low probability), clearance kick, tactical kick, pass under pressure.
	if AIModel.drop_goal_position_ok(position, dir) and controller.is_drop_goal_available(carrier) and rng.randf() < MatchConstants.AI_DROP_GOAL_PROBABILITY:
		if controller.start_drop_goal(carrier):
			decisions["drop_goal"] = int(decisions["drop_goal"]) + 1
			return
	if AIModel.should_clearance_kick(own_line, pressure) and rng.randf() < MatchConstants.AI_KICK_PROBABILITY:
		var target: Vector2 = MatchFlow.cpu_touch_target(position, dir, float(carrier.player_definition.kicking))
		if rng.randf() < 0.5:
			target = position + Vector2(float(dir) * KickModel.max_range_m(float(carrier.player_definition.kicking)) * 0.8, rng.randf_range(-12.0, 12.0))
		target.y = clampf(target.y, -6.0, 76.0)
		if controller.request_kick(carrier, KickType.Value.TOUCH_FINDER, target, KickContext.Value.OPEN_PLAY):
			decisions["kick"] = int(decisions["kick"]) + 1
			return
	var opp_line: float = absf(PitchModel.opp_try_line_x(Vector2(float(dir), 0.0)) - position.x)
	if opp_line < 30.0 and pressure < MatchConstants.AI_PRESSURE_M and rng.randf() < MatchConstants.AI_TACTICAL_KICK_PROBABILITY:
		var kick_type: KickType.Value = KickType.Value.CHIP if rng.randf() < 0.5 else KickType.Value.GRUBBER
		if controller.request_kick(carrier, kick_type, position + Vector2(float(dir) * 12.0, rng.randf_range(-4.0, 4.0)), KickContext.Value.OPEN_PLAY):
			decisions["kick"] = int(decisions["kick"]) + 1
			return
	var near_touch: bool = position.y < MatchConstants.AI_TOUCH_DANGER_M or position.y > MatchConstants.BOTTOM_TOUCHLINE_M - MatchConstants.AI_TOUCH_DANGER_M
	if (pressure <= MatchConstants.AI_PRESSURE_M or near_touch) and rng.randf() < MatchConstants.AI_PASS_PROBABILITY:
		_ai_pass(carrier, dir)

func _ai_pass(carrier: RugbyPlayer, dir: int) -> bool:
	var candidates: Array[Dictionary] = []
	var team: Array[RugbyPlayer] = _team(carrier.team_side)
	for index: int in range(team.size()):
		var mate: RugbyPlayer = team[index]
		if mate == carrier or not mate.can_handle_ball():
			continue
		var space: Variant = _nearest_opponent_m(mate, false)
		candidates.append({
			"index": index,
			"position_m": mate.position_m(),
			"space_m": mate.position_m().distance_to(space) if space != null else 30.0
		})
	var chosen: int = AIModel.choose_receiver(carrier.position_m(), dir, candidates)
	if chosen < 0:
		return false
	var receiver: RugbyPlayer = team[chosen]
	var launched: bool = controller._launch_pass(carrier, {"target": {"player": receiver}, "target_distance_m": carrier.position_m().distance_to(receiver.position_m())})
	if launched:
		decisions["pass"] = int(decisions["pass"]) + 1
	return launched

# A CPU drop goal: after the SCR-03 bounce the meter would start for a human; the CPU strikes
# with KickModel.cpu_goal_probability instead (the same model as its conversions).
func _cpu_drop_goal_strike() -> void:
	if not controller.kick_mode_a_aiming or controller.kick_context != KickContext.Value.DROP_GOAL:
		return
	var kicker: RugbyPlayer = controller.ball.carrier
	if kicker == null or not is_ai_carrier(kicker):
		return
	var dir: float = float(kicker.attack_dir)
	var posts: Vector2 = Vector2(PitchModel.opp_try_line_x(Vector2(dir, 0.0)), MatchConstants.GOAL_POST_CENTER_Y_M)
	var to_posts: Vector2 = posts - kicker.position_m()
	var angle_deg: float = rad_to_deg(absf(atan2(to_posts.y, absf(to_posts.x))))
	var success: bool = rng.randf() <= KickModel.cpu_goal_probability(float(kicker.player_definition.kicking), to_posts.length(), angle_deg, difficulty)
	var aim_y: float = posts.y if success else posts.y + (1.0 if rng.randf() < 0.5 else -1.0) * (MatchConstants.GOAL_POST_HALF_SPACING_M + MatchConstants.CPU_GOAL_MISS_WIDE_M)
	var target: Vector2 = Vector2(posts.x + dir * 10.0, aim_y)
	var range_m: float = KickModel.max_range_m(float(kicker.player_definition.kicking))
	target = kicker.position_m() + (target - kicker.position_m()).normalized() * minf((target - kicker.position_m()).length(), range_m)
	controller.interrupt_kick()
	controller._reset_kick_state()
	controller.kick_drop_bounced = true
	controller.next_kick_exact = true
	if not controller.request_kick(kicker, KickType.Value.PLACE, target, KickContext.Value.DROP_GOAL):
		controller.next_kick_exact = false
	controller.kick_drop_bounced = false

# ---- breakdown joining (AI-06, AI-10) ----------------------------------------------------------

# INP-04: a tap by the user commits one more of the user's players to the ruck. He runs in from
# behind his own ruck line (like every AI joiner) and binds when he gets there.
func add_ruck_joiner(team: String, breakdown: BreakdownSystem) -> RugbyPlayer:
	if not enabled or not breakdown.active:
		return null
	var count: int = MatchConstants.AI_ATTACK_RUCK_JOINERS if team == breakdown.attacking_team() else AIModel.ruck_commitment(difficulty)
	_ensure_joiners(team, breakdown, count)
	var committed: Array = ruck_joiners[team]
	var best: RugbyPlayer
	var best_distance: float = INF
	for player: RugbyPlayer in _team(team):
		if committed.has(player) or player == breakdown.recoverer or not is_ai_player(player):
			continue
		if not player.is_standing_unbound() or breakdown.bound_players.has(player):
			continue
		var distance: float = player.position_m().distance_to(breakdown.model.bp_m)
		if distance < best_distance:
			best_distance = distance
			best = player
	if best != null:
		committed.append(best)
	return best

func _ensure_joiners(team: String, breakdown: BreakdownSystem, count: int) -> void:
	var key: String = team
	if not ruck_joiners.has(key):
		# Attackers send their nearest forwards; defenders commit whoever is close enough.
		var attacking: bool = team == breakdown.attacking_team()
		var candidates: Array[RugbyPlayer] = []
		for player: RugbyPlayer in _team(team):
			if attacking and player.player_definition.position_number > 8:
				continue
			if not attacking and player.position_m().distance_to(breakdown.model.bp_m) > MatchConstants.AI_DEF_RUCK_JOIN_RADIUS_M:
				continue
			candidates.append(player)
		ruck_joiners[key] = _nearest(candidates, breakdown.model.bp_m, count, [breakdown.recoverer])

func _ruck_joiners(team: String, breakdown: BreakdownSystem, count: int, assigned: Dictionary) -> void:
	var key: String = team
	_ensure_joiners(team, breakdown, count)
	var dir: int = dir_of(team)
	var join_point: Vector2 = breakdown.model.bp_m - Vector2(float(dir) * MatchConstants.AI_JOIN_APPROACH_M, 0.0)
	var line_x: float = _ruck_line(team, breakdown)
	for joiner: RugbyPlayer in ruck_joiners[key]:
		if not is_instance_valid(joiner) or assigned.has(joiner):
			continue
		if breakdown.bound_players.has(joiner) or not joiner.is_standing_unbound():
			assigned[joiner] = true
			continue
		assigned[joiner] = true
		if not is_ai_player(joiner):
			continue
		var position: Vector2 = joiner.position_m()
		var behind: bool = not RefereeModel.is_beyond_line(position.x, line_x, dir, 0.0)
		if behind and breakdown.can_join(joiner):
			breakdown.join(joiner)
			continue
		# Approach from behind the team's own line (never across it from the front).
		var target: Vector2 = join_point
		if not behind:
			target = Vector2(line_x - float(dir) * 1.5, position.y)
		_command(joiner, target, true)

func _ruck_line(team: String, breakdown: BreakdownSystem) -> float:
	var referee: RefereeManager = controller.referee
	if referee != null and referee.enabled:
		return referee.ruck_line_x(breakdown, team)
	return breakdown.model.bp_m.x

# ---- defence (AI-07/08/09/10, AI-12) ---------------------------------------------------------

func _update_defence(team: String, attack: String, base: Vector2, carrier: RugbyPlayer, breakdown: BreakdownSystem) -> void:
	var dir: int = dir_of(team)
	var numbers: Dictionary = _by_number(team)
	var assigned: Dictionary = {}
	var line_x: float = AIModel.defensive_line_x(base.x, dir, float(def_gap[team]))
	if breakdown.active:
		line_x = _ruck_line(team, breakdown) - float(dir) * MatchConstants.AI_RUCK_LINE_BACK_M
		_ruck_joiners(team, breakdown, AIModel.ruck_commitment(difficulty), assigned)
		# AI-08: pillar and post either side of the ruck.
		var guards: Array[RugbyPlayer] = _nearest(_team(team), breakdown.model.bp_m, 2, assigned.keys())
		var side: float = 1.0
		for guard: RugbyPlayer in guards:
			assigned[guard] = true
			if is_ai_player(guard):
				_command(guard, Vector2(line_x, AIModel.clamp_y(breakdown.model.bp_m.y + side * MatchConstants.AI_PILLAR_OFFSET_Y_M)), true)
			side = -side
	elif carrier != null:
		# Chasers go for the carrier and tackle after the reaction time.
		var chasers: Array[RugbyPlayer] = _nearest(_team(team), carrier.position_m(), MatchConstants.AI_DEF_CHASERS, [numbers.get(15)])
		for chaser: RugbyPlayer in chasers:
			assigned[chaser] = true
			if is_ai_player(chaser):
				_command(chaser, _intercept(chaser, carrier), true)
				_try_tackle(chaser, carrier)
	# AI-09 pendulum: the fullback deep, the blind wing back on the defended side.
	var fullback: RugbyPlayer = numbers.get(15)
	if fullback != null and not assigned.has(fullback):
		assigned[fullback] = true
		if is_ai_player(fullback):
			_command(fullback, Vector2(AIModel.clamp_x(base.x - float(dir) * MatchConstants.AI_FULLBACK_DEFENCE_DEPTH_M), lerpf(base.y, MatchConstants.GOAL_POST_CENTER_Y_M, 0.5)))
	var blind_number: int = AIModel.blind_wing(dir, base.y)
	var blind: RugbyPlayer = numbers.get(blind_number)
	if blind != null and not assigned.has(blind):
		assigned[blind] = true
		if is_ai_player(blind):
			var blind_y: float = AIModel.clamp_y(base.y - AIModel.open_side(base.y) * MatchConstants.AI_BLIND_WING_WIDTH_M, true)
			_command(blind, Vector2(AIModel.clamp_x(base.x - float(dir) * MatchConstants.AI_BLIND_WING_DEFENCE_DEPTH_M), blind_y))
	# AI-07: the rest form the line on the inside shoulders of the attackers.
	var line: Array[RugbyPlayer] = []
	for player: RugbyPlayer in _team(team):
		if not assigned.has(player) and is_ai_player(player):
			line.append(player)
	var attackers: Array[RugbyPlayer] = []
	for player: RugbyPlayer in _team(attack):
		if player != carrier and not player.is_injured and not player.is_down_or_bound():
			attackers.append(player)
	var defender_ys: Array[float] = []
	for player: RugbyPlayer in line:
		defender_ys.append(player.position_m().y)
	var attacker_ys: Array[float] = []
	for player: RugbyPlayer in attackers:
		attacker_ys.append(player.position_m().y)
	var pairs: Array[int] = AIModel.pair_by_y(defender_ys, attacker_ys)
	for index: int in range(line.size()):
		var defender: RugbyPlayer = line[index]
		var y: float = base.y
		if pairs[index] >= 0:
			y = AIModel.inside_shoulder_y(attackers[pairs[index]].position_m().y)
		var target: Vector2 = Vector2(line_x, AIModel.clamp_y(y, AIModel.is_wing(defender.player_definition.position_number)))
		var offside: bool = breakdown.active and RefereeModel.is_beyond_line(defender.position_m().x, line_x, dir, 0.0)
		# Only a defender still in front of the carrier (between him and the try line) steps in.
		var in_front: bool = carrier != null and float(dir) * (carrier.position_m().x - defender.position_m().x) >= 0.0
		if in_front and carrier.team_side == attack and not breakdown.active and defender.position_m().distance_to(carrier.position_m()) <= MatchConstants.AI_LINE_ENGAGE_M:
			# The carrier is in this defender's channel: step in and make the tackle.
			_command(defender, _intercept(defender, carrier), true)
		else:
			_command(defender, target, offside)
		if carrier != null and carrier.team_side == attack:
			_try_tackle(defender, carrier)

func _intercept(defender: RugbyPlayer, carrier: RugbyPlayer) -> Vector2:
	var speed_mps: float = MovementModel.max_speed_px_s(float(defender.player_definition.speed), defender.current_stamina) / MatchConstants.PX_PER_METER_X
	return AIModel.intercept_point(defender.position_m(), carrier.position_m(), InjurySystem.velocity_mps(carrier), speed_mps)

func _try_tackle(defender: RugbyPlayer, carrier: RugbyPlayer) -> void:
	# AI-10 reaction time: it runs from when the carrier comes within AI_TACKLE_ARM_M (closing
	# speeds are high, so the carrier is inside the lunge radius only for a few ticks).
	if controller.flow.state_machine.state != MatchStateMachine.OPEN_PLAY or not defender.can_tackle() or defender.position_m().distance_to(carrier.position_m()) > MatchConstants.AI_TACKLE_ARM_M:
		tackle_in_range_since.erase(defender)
		return
	if not tackle_in_range_since.has(defender):
		tackle_in_range_since[defender] = tick_now()
	if tick_now() - int(tackle_in_range_since[defender]) < AIModel.tackle_reaction_ticks(difficulty):
		return
	if not controller.flow.tackle_system.can_attempt(defender, carrier):
		return
	tackle_in_range_since.erase(defender)
	if controller.flow.start_tackle(defender, carrier, tick_now()):
		decisions["tackle"] = int(decisions["tackle"]) + 1

# ---- contests: kicks in flight and loose balls -----------------------------------------------

func _update_contest(ball: Ball) -> void:
	var kick: KickResult = controller.kick_last_result
	var kicking_team: String = ""
	var point: Vector2 = PitchModel.px_to_m(ball.global_position)
	if controller.kick_active_in_flight and kick != null and kick.kicker != null:
		kicking_team = kick.kicker.team_side
		if ball.flight.stage == BallFlight.Stage.FLIGHT:
			point = kick.landing_point_m
	var offside: Array = []
	var referee: RefereeManager = controller.referee
	if referee != null and referee.enabled and not referee.chase.is_empty():
		offside = referee.chase["offside"]
	var assigned: Dictionary = {}
	for team: String in ["home", "away"]:
		var count: int = MatchConstants.AI_LOOSE_BALL_CHASERS
		if not kicking_team.is_empty():
			count = MatchConstants.AI_KICK_CHASERS if team == kicking_team else MatchConstants.AI_KICK_RECEIVERS
		var pool: Array[RugbyPlayer] = []
		for player: RugbyPlayer in _team(team):
			if not offside.has(player):
				pool.append(player)
		for chaser: RugbyPlayer in _nearest(pool, point, count):
			assigned[chaser] = true
			if is_ai_player(chaser):
				_command(chaser, point, true)
	# AI-01: kicker's team-mates in front of the kicker retreat behind the kick.
	if not kicking_team.is_empty():
		var dir: int = dir_of(kicking_team)
		for player: RugbyPlayer in offside:
			if is_instance_valid(player) and not assigned.has(player) and is_ai_player(player):
				assigned[player] = true
				_command(player, Vector2(kick.origin_m.x - float(dir) * 2.0, player.position_m().y), true)
	# Everyone else: the team that will receive shapes up to attack from the ball, the other
	# team (the kickers, or the last team to touch a loose ball) shapes up to defend.
	var receiving: String = other(kicking_team) if not kicking_team.is_empty() else other(controller.match_flow.last_touch_team if not controller.match_flow.last_touch_team.is_empty() else "home")
	_shape_rest(receiving, point, true, assigned)
	_shape_rest(other(receiving), point, false, assigned)

func _shape_rest(team: String, base: Vector2, attacking: bool, assigned: Dictionary) -> void:
	var dir: int = dir_of(team)
	var open: float = AIModel.open_side(base.y)
	var index: int = 0
	for player: RugbyPlayer in _team(team):
		if assigned.has(player) or not is_ai_player(player):
			continue
		var number: int = player.player_definition.position_number
		var lateral: float = (float(index % 7) - 3.0) * 7.0
		var depth: float = 6.0 + float(index / 7) * 8.0
		if attacking:
			_command(player, Vector2(AIModel.clamp_x(base.x - float(dir) * depth), AIModel.clamp_y(base.y + lateral * open, AIModel.is_wing(number))))
		else:
			_command(player, Vector2(AIModel.clamp_x(base.x - float(dir) * (depth + 2.0)), AIModel.clamp_y(base.y + lateral, AIModel.is_wing(number))))
		index += 1

func debug_text() -> String:
	return "M7 AI %s (%s) | update %.2f ms worst %.2f ms | gaps H%.1f A%.1f | decisions %s" % [
		"on" if enabled else "off", difficulty, float(last_update_usec) / 1000.0, float(worst_update_usec) / 1000.0,
		float(def_gap["home"]), float(def_gap["away"]), str(decisions)
	]
