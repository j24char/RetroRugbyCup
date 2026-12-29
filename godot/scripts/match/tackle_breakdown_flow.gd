class_name TackleBreakdownFlow
extends RefCounted

# M4 glue between MatchController and the scene-independent systems: TackleSystem,
# BreakdownSystem/BreakdownModel, RecoverySystem, ControlSwitchModel, MatchStateMachine.

# INP-02 (revised 2026-12-15): two contextual buttons.
#   A: PASS (carrying) / SWITCH (defending) / MARK (catch inside own 22, PEN-03) / PICK UP (the 9)
#   B: KICK (carrying; double-tap = DROP goal in range) / DIVE (defending)
# INP-04: a tap on the screen adds a player to a ruck (and pushes in a scrum, MatchFlow).
const ACTION_NONE: String = ""
const ACTION_PASS: String = "PASS"
const ACTION_SWITCH: String = "SWITCH"
const ACTION_MARK: String = "MARK"
const ACTION_KICK: String = "KICK"
const ACTION_DIVE: String = "DIVE"
const ACTION_PICK_UP: String = "PICK UP"
const ACTION_THROW: String = "THROW"

var controller: MatchController
var tackle_system: TackleSystem = TackleSystem.new()
var breakdown: BreakdownSystem = BreakdownSystem.new()
var state_machine: MatchStateMachine = MatchStateMachine.new()
var dev_defenders: DevDefenderBehavior
var dev_joiner: DevBreakdownJoiner
var user_team: String = "home"
var assisted_roll_away: bool = MatchConstants.ASSISTED_ROLL_AWAY_DEFAULT
var difficulty: String = "normal"
var block_recovery_when_outnumbered: bool = MatchConstants.BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED
var enabled: bool = true
# Scenario/CPU-vs-CPU runs switch off the user-only parts (auto-tackle, auto-switch).
var user_control_enabled: bool = true
var last_tackle_event: Dictionary = {}
var ticks_since_switch: int = 0
var manual_hold_until_tick: int = -1
var switch_cycle_index: int = 0
var last_switch_press_tick: int = -1000000
var last_control_reason: String = ""
var tackle_buffer_until_tick: int = -1
var event_log: Array[String] = []
# INF-05 (M6): set by the RefereeManager in a real match; returns {"fumbled", "direction_m", ...}.
var fumble_resolver: Callable
var last_fumble: Dictionary = {}

func configure(match_controller: MatchController) -> void:
	controller = match_controller
	tackle_system.tackle_made.connect(func(payload: Dictionary) -> void: _log("tackle_made p=%.2f roll=%.2f" % [float(payload.get("probability", 0.0)), float(payload.get("roll", -1.0))]))
	tackle_system.tackle_missed.connect(func(payload: Dictionary) -> void: _log("tackle_missed (%s)" % str(payload.get("reason", ""))))
	breakdown.ruck_resolved.connect(func(team: String, retained: bool) -> void: _log("ruck_resolved %s retained=%s" % [team, str(retained)]))
	breakdown.turnover_won.connect(func(team: String) -> void: _log("turnover_won %s" % team))

func reset(tick: int) -> void:
	tackle_system.reset()
	breakdown.reset()
	breakdown.last_resolution.clear()
	last_tackle_event.clear()
	tackle_buffer_until_tick = -1
	state_machine.reset(tick)
	if dev_defenders != null:
		dev_defenders.reset()
	if dev_joiner != null:
		dev_joiner.reset()
	ticks_since_switch = 0
	manual_hold_until_tick = -1
	switch_cycle_index = 0
	event_log.clear()

func set_options(user_side: String, assisted: bool, difficulty_value: String, block_flag: bool) -> void:
	user_team = user_side
	assisted_roll_away = assisted
	difficulty = difficulty_value
	block_recovery_when_outnumbered = block_flag
	breakdown.configure(user_team, assisted_roll_away, difficulty, block_recovery_when_outnumbered)

func _log(text: String) -> void:
	event_log.append("[%d] %s" % [controller.simulation_tick, text])
	while event_log.size() > 8:
		event_log.pop_front()

func team_players(side: String) -> Array[RugbyPlayer]:
	var result: Array[RugbyPlayer] = []
	for player: RugbyPlayer in controller.players:
		if player.team_side == side:
			result.append(player)
	return result

func current_carrier() -> RugbyPlayer:
	if controller.ball == null or controller.ball.state != MatchConstants.BALL_STATE_CARRIED:
		return null
	return controller.ball.carrier

# CTL-01: MatchController keeps is_defending in step with possession (and the dev V toggle).
func user_is_defending() -> bool:
	return controller.is_defending

# ---- per tick ----------------------------------------------------------------------------

func step(tick: int, delta_s: float) -> void:
	if not enabled or controller.players.is_empty():
		return
	ticks_since_switch += 1
	for player: RugbyPlayer in controller.players:
		player.advance_state_timer()
	if dev_defenders != null and state_machine.state == MatchStateMachine.OPEN_PLAY:
		dev_defenders.update(self, tick)
	_user_auto_tackle(tick)
	var tackle_result: Dictionary = tackle_system.step(tick, controller.players, controller.match_rng)
	if str(tackle_result["outcome"]) != TackleSystem.OUTCOME_NONE:
		last_tackle_event = {"outcome": str(tackle_result["outcome"]), "tick": tick, "payload": tackle_result["payload"]}
	match str(tackle_result["outcome"]):
		TackleSystem.OUTCOME_MADE:
			var fumble: Dictionary = fumble_resolver.call(tackle_result["payload"]) if fumble_resolver.is_valid() else {}
			if bool(fumble.get("fumbled", false)):
				_fumble_tackle(tackle_result["payload"], fumble, tick)
			else:
				_begin_breakdown(tackle_result["payload"], tick)
		TackleSystem.OUTCOME_MISSED, TackleSystem.OUTCOME_ABORTED:
			state_machine.transition(MatchStateMachine.OPEN_PLAY, tick, str(tackle_result["outcome"]))
	if breakdown.active:
		if dev_joiner != null:
			dev_joiner.update(self, tick)
		var event: Dictionary = breakdown.step(
			tick,
			team_players(breakdown.attacking_team()),
			controller.players,
			controller.match_rng,
			delta_s
		)
		_update_breakdown_sub_state()
		match str(event["event"]):
			BreakdownSystem.EVENT_TURNOVER:
				_resolve_breakdown(event["picker"], true, tick)
			BreakdownSystem.EVENT_PICKUP, BreakdownSystem.EVENT_CONTEST_PICKUP:
				var picker: RugbyPlayer = event["picker"]
				_resolve_breakdown(picker, picker.team_side != breakdown.attacking_team(), tick)
	_update_defending_control(tick)

func _update_breakdown_sub_state() -> void:
	if breakdown.model.is_outnumbered():
		state_machine.set_sub_state("outnumbered")
	elif not breakdown.contest_players.is_empty():
		state_machine.set_sub_state("timeout_contest")
	elif breakdown.recoverer_in_pickup_range():
		state_machine.set_sub_state("recoverer_at_ball")
	else:
		state_machine.set_sub_state("recoverer_running")

# TKL-01: the user's defender auto-tackles at very short range.
func _user_auto_tackle(tick: int) -> void:
	if not user_control_enabled:
		return
	var carrier: RugbyPlayer = current_carrier()
	var defender: RugbyPlayer = controller.controlled_player
	if carrier == null or defender == null or defender.team_side != user_team:
		return
	if tackle_system.can_attempt(defender, carrier, MatchConstants.TACKLE_USER_AUTO_RADIUS_M):
		start_tackle(defender, carrier, tick)
	elif tick <= tackle_buffer_until_tick and tackle_system.can_attempt(defender, carrier):
		tackle_buffer_until_tick = -1
		start_tackle(defender, carrier, tick)

func start_tackle(tackler: RugbyPlayer, carrier: RugbyPlayer, tick: int) -> bool:
	if state_machine.state != MatchStateMachine.OPEN_PLAY:
		return false
	if not tackle_system.start_attempt(tackler, carrier, tick):
		return false
	state_machine.transition(MatchStateMachine.TACKLE_RESOLUTION, tick, "lunge")
	return true

func _begin_breakdown(payload: Dictionary, tick: int) -> void:
	var tackled: RugbyPlayer = payload["carrier"]
	var tackler: RugbyPlayer = payload["tackler"]
	controller._reset_pass_state()
	breakdown.configure(user_team, assisted_roll_away, difficulty, block_recovery_when_outnumbered)
	breakdown.start(tackled, tackler, tick, controller.match_rng)
	controller.ball.place_at_breakdown(PitchModel.meters_to_px(breakdown.ball_m()))
	controller.ball_position = controller.ball.global_position
	state_machine.transition(MatchStateMachine.BREAKDOWN, tick, "recoverer_running")
	breakdown.refresh_recoverer(team_players(breakdown.attacking_team()), controller.match_rng)
	if dev_joiner != null:
		dev_joiner.on_breakdown_started(self, tick)
	if not user_control_enabled:
		return
	if breakdown.attacking_team() == user_team:
		_control_after_attacking_tackle()
	else:
		_force_defending_switch()

# INF-05: the tackled carrier loses the ball in the contact. Both players go down briefly and
# get up (no breakdown forms); the ball spills along the impact and a forward spill is a
# knock-on for the RefereeManager (controller.ball_spilled).
func _fumble_tackle(payload: Dictionary, fumble: Dictionary, tick: int) -> void:
	var carrier: RugbyPlayer = payload["carrier"]
	var tackler: RugbyPlayer = payload["tackler"]
	last_fumble = fumble.duplicate()
	controller._reset_pass_state()
	var ground_ticks: int = SimTicks.from_seconds(MatchConstants.FUMBLE_GROUND_S)
	for player: RugbyPlayer in [carrier, tackler]:
		player.set_move_command(Vector2.ZERO, 0.0)
		player.velocity = Vector2.ZERO
		player.set_body_state(PlayerStates.GETTING_UP, ground_ticks)
	var velocity_px: Vector2 = AxisHelpers.px_velocity(Vector2(fumble["direction_m"]), MatchConstants.FUMBLE_SPILL_SPEED_PX_S)
	controller.ball.drop_at(carrier.global_position, velocity_px)
	controller.ball_position = controller.ball.global_position
	controller.hold_pickup_cooldown()
	var spill: String = PassingSystem.spill_direction(velocity_px, Vector2(float(carrier.attack_dir), 0.0))
	last_fumble["spill"] = spill
	_log("fumble in the tackle: spilled %s (p=%.2f roll=%.2f)" % [spill, float(fumble.get("probability", 0.0)), float(fumble.get("roll", -1.0))])
	state_machine.transition(MatchStateMachine.OPEN_PLAY, tick, "fumble")
	controller.ball_spilled.emit(spill, carrier.team_side)
	controller.ball.ball_spilled.emit(spill, carrier.team_side)
	if user_control_enabled and controller.controlled_player != null and not controller.controlled_player.can_handle_ball():
		controller.switch_to_nearest_ball_teammate()

# [ASSUMPTION] control after the user's carrier is tackled: the nearest standing, unbound
# teammate that is not the recoverer, so the 9 runs in under AI and the user can press PICK UP.
func _control_after_attacking_tackle() -> void:
	var best: RugbyPlayer
	var best_distance: float = INF
	for player: RugbyPlayer in team_players(user_team):
		if player == breakdown.recoverer or not player.is_standing_unbound():
			continue
		var distance: float = player.position_m().distance_to(breakdown.ball_m())
		if distance < best_distance:
			best_distance = distance
			best = player
	if best != null:
		_set_control(best, "nearest standing unbound teammate (not the recoverer)")

func _resolve_breakdown(picker: RugbyPlayer, turnover: bool, tick: int) -> void:
	var resolution: Dictionary = breakdown.finish(picker, turnover, tick)
	state_machine.transition(MatchStateMachine.OPEN_PLAY, tick, "turnover" if bool(resolution["turnover"]) else "recovered")
	if picker != null:
		controller._assign_ball_carrier(picker)
	if user_control_enabled and user_is_defending():
		_force_defending_switch()

# ---- user input ----------------------------------------------------------------------------

func _input_blocked() -> bool:
	return not enabled or controller.controlled_player == null or (
		controller.match_flow != null and controller.match_flow.blocks_play_input()
	)

# INP-02 A: what the A button does right now.
func a_action() -> String:
	if not enabled or controller.controlled_player == null:
		return ACTION_NONE
	# PEN-03: MARK replaces the other actions during its 1 s window.
	if controller.match_flow != null and controller.match_flow.mark_available():
		return ACTION_MARK
	# TCH-04: at the user's lineout A (hold = distance) throws in.
	if controller.match_flow != null and controller.match_flow.wants_pass_input():
		return ACTION_THROW
	if _input_blocked():
		return ACTION_NONE
	# REC-01: PICK UP is on A (human decision 2026-12-16), so a late press passes rather than kicks.
	if breakdown.active and breakdown.user_pickup_available():
		return ACTION_PICK_UP
	if user_is_defending():
		return ACTION_SWITCH
	if current_carrier() == controller.controlled_player:
		return ACTION_PASS
	return ACTION_NONE

# INP-02 B: what the B button does right now.
func b_action() -> String:
	if not enabled or controller.controlled_player == null:
		return ACTION_NONE
	# Placed kicks (kickoffs, conversions, penalty goals...): B locks the meter.
	if controller.kick_mode_a_aiming or controller.kick_mode_b_charging:
		return ACTION_KICK
	if _input_blocked():
		return ACTION_NONE
	var controlled: RugbyPlayer = controller.controlled_player
	if user_is_defending():
		return ACTION_DIVE if controlled.can_tackle() and not tackle_system.is_active() else ACTION_NONE
	if current_carrier() == controlled:
		return ACTION_KICK
	return ACTION_NONE

# A pressed: MARK, PICK UP and SWITCH are handled here; PASS goes on to the passing system.
func handle_a_press(tick: int) -> bool:
	match a_action():
		ACTION_PICK_UP:
			return user_pick_up(tick)
		ACTION_MARK:
			return controller.match_flow.press_mark()
		ACTION_SWITCH:
			manual_switch(tick)
			return true
	return false

# B pressed: DIVE is handled here; KICK goes on to the kicking system.
func handle_b_press(tick: int) -> bool:
	match b_action():
		ACTION_DIVE:
			dive(tick)
			return true
	return false

# DIVE: a carrier within TACKLE_BUTTON_RANGE_M is tackled (TKL-01; a press from slightly too far
# is buffered for TACKLE_BUFFER_S); otherwise the player dives in the direction he is running
# and ends up on the floor for a moment.
func dive(tick: int) -> void:
	var controlled: RugbyPlayer = controller.controlled_player
	var carrier: RugbyPlayer = current_carrier()
	if carrier != null and carrier.team_side != controlled.team_side:
		if tackle_system.can_attempt(controlled, carrier):
			start_tackle(controlled, carrier, tick)
			return
		if controlled.position_m().distance_to(carrier.position_m()) <= MatchConstants.TACKLE_BUTTON_RANGE_M:
			tackle_buffer_until_tick = tick + SimTicks.from_seconds(MatchConstants.TACKLE_BUFFER_S)
			return
	var direction_m: Vector2 = Vector2(
		controlled.velocity.x / MatchConstants.PX_PER_METER_X,
		controlled.velocity.y / MatchConstants.PX_PER_METER_Y
	)
	if direction_m.length() < MatchConstants.DIVE_MIN_SPEED_MPS:
		direction_m = FacingModel.direction_for_facing(controlled.facing)
		direction_m = Vector2(direction_m.x / MatchConstants.PX_PER_METER_X, direction_m.y / MatchConstants.PX_PER_METER_Y)
	tackle_system.dive_whiff(controlled, direction_m.normalized(), tick)

# INP-04: each tap adds one more of the user's players to the ruck. In a match the AI runs him
# in legally from behind the ruck line; without the AI the nearest player in the zone binds now.
func handle_tap(_tick: int) -> bool:
	if not enabled or not breakdown.active or (controller.match_flow != null and controller.match_flow.blocks_play_input()):
		return false
	if controller.match_flow != null and controller.match_flow.ai != null and controller.match_flow.ai.enabled:
		return controller.match_flow.ai.add_ruck_joiner(user_team, breakdown) != null
	var bp_m: Vector2 = breakdown.ball_m()
	var best: RugbyPlayer
	var best_distance: float = INF
	for player: RugbyPlayer in team_players(user_team):
		if player == breakdown.recoverer or not breakdown.can_join(player):
			continue
		var distance: float = player.position_m().distance_to(bp_m)
		if distance < best_distance:
			best_distance = distance
			best = player
	if best == null or not breakdown.join(best):
		return false
	if best == controller.controlled_player:
		if breakdown.attacking_team() == user_team:
			_control_after_attacking_tackle()
		else:
			_force_defending_switch()
	return true

# REC-01: PICK UP picks the ball up and switches user control to the recoverer.
func user_pick_up(tick: int) -> bool:
	if not breakdown.user_pickup_available():
		return false
	var picker: RugbyPlayer = breakdown.recoverer
	_resolve_breakdown(picker, false, tick)
	_set_control(picker, "recoverer picked up (PICK UP)")
	return true

# ---- CTL-01 defending control ------------------------------------------------------------

func defend_target_m() -> Vector2:
	var carrier: RugbyPlayer = current_carrier()
	if carrier != null:
		return carrier.position_m()
	return PitchModel.px_to_m(controller.ball.global_position)

func _defender_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for player: RugbyPlayer in team_players(user_team):
		result.append({
			"id": str(player.name),
			"position_m": player.position_m(),
			"available": not player.is_down_or_bound() and not player.is_injured
		})
	return result

func _player_by_id(identifier: String) -> RugbyPlayer:
	for player: RugbyPlayer in controller.players:
		if str(player.name) == identifier:
			return player
	return null

func _update_defending_control(tick: int) -> void:
	if not user_control_enabled or not user_is_defending() or controller.controlled_player == null:
		return
	if controller.controlled_player.state == PlayerStates.TACKLING:
		return
	if tick < manual_hold_until_tick and not controller.controlled_player.is_down_or_bound():
		return
	var chosen: String = ControlSwitchModel.auto_select(
		_defender_candidates(), defend_target_m(), str(controller.controlled_player.name), ticks_since_switch
	)
	if chosen != str(controller.controlled_player.name):
		_set_control(_player_by_id(chosen), "auto-switch: defender nearest the ball carrier")

func _force_defending_switch() -> void:
	var ranked: Array[String] = ControlSwitchModel.ranked_ids(_defender_candidates(), defend_target_m())
	if not ranked.is_empty():
		_set_control(_player_by_id(ranked[0]), "auto-switch: defender nearest the ball")

func manual_switch(tick: int) -> void:
	if tick - last_switch_press_tick > SimTicks.from_seconds(MatchConstants.CTL_SWITCH_CYCLE_RESET_S):
		switch_cycle_index = 0
	else:
		switch_cycle_index += 1
	last_switch_press_tick = tick
	var candidates: Array[Dictionary] = _defender_candidates()
	var chosen: String = ControlSwitchModel.cycle_select(candidates, defend_target_m(), switch_cycle_index)
	if switch_cycle_index == 0 and chosen == str(controller.controlled_player.name):
		switch_cycle_index = 1
		chosen = ControlSwitchModel.cycle_select(candidates, defend_target_m(), switch_cycle_index)
	var player: RugbyPlayer = _player_by_id(chosen)
	if player != null:
		_set_control(player, "manual SWITCH #%d" % switch_cycle_index)
		manual_hold_until_tick = tick + SimTicks.from_seconds(MatchConstants.CTL_MANUAL_SWITCH_HOLD_S)

func _set_control(player: RugbyPlayer, reason: String) -> void:
	if player == null:
		return
	last_control_reason = reason
	if player != controller.controlled_player:
		ticks_since_switch = 0
		controller.set_controlled_player(player)

# ---- dev overlay -------------------------------------------------------------------------

func debug_text() -> String:
	var lines: Array[String] = []
	var tick: int = controller.simulation_tick
	lines.append("M4 state %s / %s  (%.2f s in state)  possession %s  user %s" % [
		state_machine.state, state_machine.sub_state,
		SimTicks.to_seconds(state_machine.ticks_in_state(tick)),
		controller.team_in_possession, user_team
	])
	lines.append("Tackle p=%.2f roll=%.2f outcome=%s approach=%s tacklers=%d" % [
		tackle_system.last_probability, tackle_system.last_roll, tackle_system.last_outcome,
		tackle_system.last_approach, tackle_system.last_tackler_count
	])
	if breakdown.active or not breakdown.last_resolution.is_empty():
		var model: BreakdownModel = breakdown.model
		lines.append("BP (%.1f, %.1f) m  ball (%.1f, %.1f) m  attack %s dir %d" % [
			model.bp_m.x, model.bp_m.y, model.ball_m.x, model.ball_m.y, model.attacking_team, model.attack_dir
		])
		lines.append("N_att %d  N_def %d  turnover %d/%d ticks (%.2f s)  BRK_MIN %d/%d  idle %d/%d" % [
			model.n_att, model.n_def, model.turnover_hold_ticks, BreakdownModel.turnover_hold_ticks_required(),
			SimTicks.to_seconds(model.turnover_hold_ticks), mini(model.elapsed_ticks, BreakdownModel.min_ticks()),
			BreakdownModel.min_ticks(), model.no_participant_ticks, BreakdownModel.timeout_ticks()
		])
		lines.append("Recoverer %s: %s" % [
			str(breakdown.recoverer.name) if breakdown.recoverer != null else "none", breakdown.recoverer_reason
		])
		lines.append("CPU pickup delay %s  due tick %d  block-when-outnumbered %s" % [
			("%d ticks (%.2f s)" % [breakdown.cpu_pickup_delay_ticks, SimTicks.to_seconds(breakdown.cpu_pickup_delay_ticks)]) if breakdown.cpu_pickup_delay_ticks >= 0 else "-",
			breakdown.cpu_pickup_due_tick(), str(model.block_recovery_when_outnumbered)
		])
		if breakdown.tackler != null:
			lines.append("Tackler %s in channel %s  roll %s  record %s" % [
				str(breakdown.tackler.name), str(breakdown.is_in_ruck_channel(breakdown.tackler)),
				str(breakdown.roll), str(breakdown.roll_away_record)
			])
		var bound_names: Array[String] = []
		for player: RugbyPlayer in breakdown.bound_players:
			bound_names.append("%s(%s)" % [str(player.name), player.state])
		lines.append("Bound: %s" % ", ".join(bound_names))
		if not breakdown.last_resolution.is_empty() and not breakdown.active:
			lines.append("Last resolution: %s" % str(breakdown.last_resolution))
	lines.append("Control: %s" % last_control_reason)
	lines.append("Events: " + " | ".join(event_log))
	return "\n".join(lines)
