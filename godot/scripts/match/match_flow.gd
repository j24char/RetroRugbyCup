class_name MatchFlow
extends RefCounted

# M5 match flow (PRD 7.1-7.8): kickoffs, drop-outs, touch and lineouts, tries, conversions,
# drop goals, the running clock, half/full time, extra time and the conversion shootout.
# M6 (PRD 7.12-7.14): the RefereeManager's whistles become penalties (menu: kick at goal, kick
# for touch, tap, scrum), marks and free kicks, and real scrums (SCM-01..05).
# It shares MatchController's MatchStateMachine with the M4 TackleBreakdownFlow and only runs
# when `enabled` (Play match, match-flow fixtures and the soak). Dev test modes leave it off.

signal score_changed(event: Dictionary)
signal half_time_reached(payload: Dictionary)
signal full_time_reached(result: Dictionary)
signal banner_requested(text: String)
signal lineout_resolved(throwing_team: String, won: bool)
# M6: persistent HUD status (ADVANTAGE), the user's penalty/free-kick menu, and the referee's
# whistle signal (kind, mark, team awarded).
signal status_changed(text: String)
signal options_requested(options: Array, labels: Array, is_free_kick: bool)
signal options_closed
signal referee_signal(kind: String, mark_m: Vector2, team: String)
# M7 SUB-01..03: the substitutions menu (required = a Match Injury must be replaced).
signal sub_menu_requested(team: String, required: bool)
signal sub_menu_closed
signal substitution_made(info: Dictionary)

const SM := preload("res://scripts/match/match_state_machine.gd")

const RESTART_KICKOFF: String = "kickoff"
const RESTART_DROP_OUT: String = "drop_out"
const RESULT_PATH: String = "user://last_result.json"

# DevMain "Play match" asks MatchScene to run the full match flow (other dev modes do not).
static var play_match_requested: bool = false

var controller: MatchController
var enabled: bool = false
var clock: MatchClock = MatchClock.new()
var scoreboard: Scoreboard = Scoreboard.new()
var match_type: String = "friendly"
var half_length_s: float = MatchConstants.GODOT_STANDALONE_HALF_S
var first_half_kickoff_team: String = "home"
var last_touch_team: String = ""
var setup_targets: Dictionary = {}
var setup_ticks: int = 0
var timer_ticks: int = 0
var pending: Dictionary = {}
var restart_kick_launched: bool = false
var cpu_wait_ticks: int = 0
var final_result: Dictionary = {}
var decided_by: String = "regulation"
var write_result_file: bool = true
var lineout_hold_start_tick: int = -1
var last_event: String = ""
var auto_kick_user_set_pieces: bool = false
var period_end_requested: bool = false
var referee: RefereeManager
# Penalty / free-kick kick for touch in flight: {} or {team, is_penalty}. Cleared when anyone
# plays the ball or it lands (TCH-02: only a penalty kick directly into touch keeps the throw).
var territory_kick: Dictionary = {}
# SCM-05 / TCH-07 set-piece counts (the full TeamMatchStats arrive with M8).
var set_piece_stats: Dictionary = {}
# Fixtures may force the next scrum's result (1 = feed wins, 0 = feed loses, -1 = roll).
var force_scrum_result: int = -1
# INP-04 scrum push: taps by the user during the bind (Play match; fixtures opt in).
var scrum_taps_enabled: bool = false
var scrum_difficulty: String = "normal"
var scrum_user_taps: int = 0
var scrum_tap_lead: float = 0.0
# Dev/fixture introspection: the last penalty/free-kick options offered and the choice made.
var last_options: Array = []
var last_choice: String = ""
# M7: AI for every non-user player, collision injuries and the squad (subs, fatigue, minutes).
var ai: MatchAI
var injuries: InjurySystem
var squad: SquadManager
# M8: per-player and team statistics (PRD 12).
var stats: StatsTracker
var subs_enabled: bool = false
var sub_menu_open: bool = false
var sub_menu_required: bool = false
# Stoppages where injuries are dealt with and the tactical (subs) menu may open (SUB-02).
const STOPPAGE_STATES: Array[String] = [
	SM.BALL_IN_TOUCH, SM.PENALTY_AWARDED, SM.SCRUM_SETUP, SM.MARK_CALLED, SM.DROP_OUT_SETUP,
	SM.HALF_TIME, SM.PRE_KICKOFF_SETUP
]

func configure(match_controller: MatchController) -> void:
	controller = match_controller
	controller.kick_resolved.connect(_on_kick_resolved)
	controller.flow.breakdown.ruck_resolved.connect(_on_ruck_resolved)
	referee = RefereeManager.new()
	referee.configure(controller)
	controller.referee = referee
	referee.whistle_blown.connect(_on_whistle)
	referee.advantage_started.connect(func(info: Dictionary) -> void:
		banner_requested.emit(RefereeModel.banner_for(str(info["infraction"])))
		status_changed.emit("ADVANTAGE %s" % str(info["team"]).to_upper())
		_log("advantage to %s: %s by %s" % [str(info["team"]), str(info["infraction"]), str(info["offending"])])
	)
	referee.advantage_over.connect(func(info: Dictionary) -> void:
		status_changed.emit("")
		banner_requested.emit("ADVANTAGE OVER")
		_log("advantage over (%s)" % str(info.get("reason", "")))
	)
	referee.mark_requested.connect(_on_mark_requested)
	controller.ball_played.connect(func(_player: RugbyPlayer) -> void: territory_kick.clear())
	ai = MatchAI.new()
	ai.configure(controller)
	injuries = InjurySystem.new()
	injuries.configure(controller)
	injuries.injury_occurred.connect(_on_injury)
	squad = SquadManager.new()
	squad.configure(controller)
	stats = StatsTracker.new()
	stats.configure(controller, self)
	lineout_resolved.connect(func(throwing_team: String, won: bool) -> void:
		_count_set_piece(throwing_team, "lineoutsWon" if won else "lineoutsLost")
	)

func sm() -> MatchStateMachine:
	return controller.flow.state_machine

func tick_now() -> int:
	return controller.simulation_tick

# ---- match lifecycle ---------------------------------------------------------------------

func start_match(payload: Dictionary) -> void:
	enabled = true
	match_type = str(payload.get("matchType", "friendly"))
	half_length_s = float(payload.get("halfLengthSeconds", MatchConstants.GODOT_STANDALONE_HALF_S))
	first_half_kickoff_team = "home"
	clock.configure(half_length_s)
	scoreboard.reset()
	final_result.clear()
	decided_by = "regulation"
	last_touch_team = ""
	period_end_requested = false
	pending.clear()
	territory_kick.clear()
	force_scrum_result = -1
	set_piece_stats = {}
	for team: String in ["home", "away"]:
		set_piece_stats[team] = {"scrumsWon": 0, "scrumsLost": 0, "lineoutsWon": 0, "lineoutsLost": 0}
	controller.flow.reset(tick_now())
	sm().reset_to(SM.BOOT, tick_now())
	controller.flow.user_control_enabled = true
	var difficulty: String = str(payload.get("difficulty", controller.match_payload.get("difficulty", "normal") if controller.match_payload != null else "normal"))
	referee.start(int(controller.rng.seed), difficulty)
	# M7: a real match (Play match, the AI soak) runs the AI, injuries and subs; fixtures turn
	# them on explicitly. FAT-03: exhibition matches start at full stamina.
	var world_cup: bool = str(payload.get("mode", "exhibition")) == "world_cup"
	subs_enabled = bool(payload.get("subs", true))
	scrum_taps_enabled = bool(payload.get("scrumTaps", true))
	scrum_difficulty = difficulty
	sub_menu_open = false
	sub_menu_required = false
	squad.start(world_cup)
	stats.start()
	if bool(payload.get("ai", true)):
		ai.start(int(controller.rng.seed), difficulty)
	else:
		ai.stop()
	if bool(payload.get("injuries", true)):
		injuries.start(int(controller.rng.seed), world_cup)
	else:
		injuries.stop()
	status_changed.emit("")

func stop() -> void:
	enabled = false
	controller.set_piece_ball_lock = false
	referee.stop()
	ai.stop()
	injuries.stop()
	stats.enabled = false
	sub_menu_open = false

func user_team() -> String:
	return controller.user_team

func other(team: String) -> String:
	return "away" if team == "home" else "home"

func team_node(team: String) -> Team:
	return controller.home_team if team == "home" else controller.away_team

func attack_dir_of(team: String) -> int:
	return int(controller.attack_dir_by_team.get(team, 1 if team == "home" else -1))

func player_by_number(team: String, number: int) -> RugbyPlayer:
	for player: RugbyPlayer in team_node(team).players:
		if player.player_definition.position_number == number and not player.off_field:
			return player
	return null

func primary_kicker(team: String) -> RugbyPlayer:
	return controller._primary_kicker(team_node(team))

# ---- per tick ----------------------------------------------------------------------------

func step(tick: int) -> void:
	if not enabled or controller.players.is_empty():
		return
	if sub_menu_open:
		# SUB-02: the match is paused while the user picks substitutions.
		for player: RugbyPlayer in controller.players:
			player.set_move_command(Vector2.ZERO, 0.0)
		return
	clock.tick()
	# Minutes count playing time only (not the overrun after the clock reaches zero).
	if not clock.is_paused() and not clock.expired():
		squad.tick()
	stats.step(tick)
	if controller.ball.state == MatchConstants.BALL_STATE_CARRIED and controller.ball.carrier != null:
		last_touch_team = controller.ball.carrier.team_side
	if _is_dead_ball_state():
		for player: RugbyPlayer in controller.players:
			if not setup_targets.has(player) or bool(pending.get("ready", false)) or not _is_setup_state():
				player.set_move_command(Vector2.ZERO, 0.0)
	match sm().state:
		SM.BOOT:
			_begin_kickoff(first_half_kickoff_team, 1)
		SM.PRE_KICKOFF_SETUP, SM.DROP_OUT_SETUP:
			_step_restart_setup(tick)
		SM.KICKOFF_IN_FLIGHT:
			_step_restart_flight(tick)
		SM.OPEN_PLAY, SM.TACKLE_RESOLUTION, SM.BREAKDOWN:
			_step_live(tick)
		SM.BALL_IN_TOUCH:
			_count_down(func() -> void: _after_touch())
		SM.LINEOUT_SETUP:
			_step_lineout_setup(tick)
		SM.LINEOUT_IN_FLIGHT:
			_step_lineout_flight(tick)
		SM.TRY_SCORED:
			_step_try(tick)
		SM.CONVERSION:
			_step_goal_kick(tick)
		SM.DROP_GOAL_SCORED:
			_count_down(func() -> void: _after_score_restart(str(pending.get("scoring_team", "home"))))
		SM.SCRUM_SETUP:
			_step_scrum_setup(tick)
		SM.SCRUM_RESOLUTION:
			_step_scrum_resolution(tick)
		SM.PENALTY_AWARDED:
			_count_down(func() -> void: _open_options(false))
		SM.MARK_CALLED:
			_count_down(func() -> void: _open_options(true))
		SM.PENALTY_OPTIONS, SM.FREE_KICK_OPTIONS:
			_step_options(tick)
		SM.KICK_AT_GOAL:
			_step_goal_kick(tick)
		SM.KICK_TERRITORY:
			_step_territory_kick(tick)
		SM.TAP:
			_step_tap(tick)
		SM.HALF_TIME:
			_count_down(func() -> void: _after_half_time())
		SM.FULL_TIME:
			_step_full_time()
		SM.SHOOTOUT:
			_step_goal_kick(tick)
	if period_end_requested:
		period_end_requested = false
		if sm().state == SM.OPEN_PLAY and clock.expired():
			_log("ruck ball recovered after time")
			_end_period()
			return
	if sm().is_live_play() or sm().state == SM.KICKOFF_IN_FLIGHT:
		if clock.overrun_exhausted():
			_log("overrun limit reached")
			_end_period()

# Set pieces, scores and breaks: the flow positions everyone, nobody runs with the joystick.
func _is_dead_ball_state() -> bool:
	return not (sm().is_live_play() or sm().state == SM.KICKOFF_IN_FLIGHT)

func _is_setup_state() -> bool:
	return sm().state in [SM.PRE_KICKOFF_SETUP, SM.DROP_OUT_SETUP, SM.LINEOUT_SETUP, SM.SCRUM_SETUP]

# M6: while the flow owns a set piece, the user's PASS / contextual input must not start open
# play (the lineout throw has its own PASS path, checked first by the controller).
func blocks_play_input() -> bool:
	return enabled and _is_dead_ball_state()

# A new kick may only be started by the user in a penalty / free-kick kick for touch; placed
# kicks (kickoffs, goal kicks) are started by the flow itself.
func blocks_new_kick() -> bool:
	return enabled and _is_dead_ball_state() and sm().state != SM.KICK_TERRITORY

func _count_down(done: Callable) -> void:
	timer_ticks -= 1
	if timer_ticks <= 0:
		done.call()

func _transition(state: String, sub_state: String = "") -> bool:
	var ok: bool = sm().transition(state, tick_now(), sub_state)
	if not ok:
		push_error("PRD-7.3: rejected transition %s -> %s" % [sm().state, state])
		return ok
	if not SETUP_STATES.has(state):
		release_marks()
	# Any dead ball ends the current phase for the referee (advantage, chase, mark window).
	if not (sm().is_live_play() or state == SM.KICKOFF_IN_FLIGHT):
		if referee.has_advantage():
			status_changed.emit("")
		referee.reset_play()
	if STOPPAGE_STATES.has(state):
		_on_stoppage()
	return ok

# ---- M7 injuries and substitutions (INJ-04/05, SUB-01..03) --------------------------------

func _on_injury(info: Dictionary) -> void:
	var player: RugbyPlayer = info["player"]
	if str(info["result"]) == InjurySystem.RESULT_MATCH:
		banner_requested.emit("INJURY")
		_log("match injury: %s (%s)" % [player.player_definition.player_name, str(info["team"])])
	else:
		_log("minor knock: %s (%s)" % [player.player_definition.player_name, str(info["team"])])

func is_cpu_team(team: String) -> bool:
	return team != user_team() or not controller.flow.user_control_enabled

func is_stoppage() -> bool:
	return STOPPAGE_STATES.has(sm().state)

# At each whistle: CPU teams replace injured (and, with the AI on, tired) players; a user team
# with an injured player gets the required substitutions menu (or plays short with no reserves).
func _on_stoppage() -> void:
	if not enabled or not subs_enabled or sub_menu_open:
		return
	for team: String in ["home", "away"]:
		var injured: Array = (injuries.pending[team] as Array).duplicate()
		if is_cpu_team(team):
			for change: Dictionary in squad.replace_injured(team, injured):
				_announce_sub(team, change, "injury")
			(injuries.pending[team] as Array).clear()
			if ai.enabled:
				for change: Dictionary in squad.cpu_tactical_subs(team):
					_announce_sub(team, change, "tactical")
		elif not injured.is_empty():
			if squad.can_substitute(team):
				_open_sub_menu(true)
			else:
				for change: Dictionary in squad.replace_injured(team, injured):
					_announce_sub(team, change, "injury")
				(injuries.pending[team] as Array).clear()

func _announce_sub(team: String, change: Dictionary, reason: String) -> void:
	var info: Dictionary = change.duplicate()
	info["team"] = team
	info["reason"] = reason
	substitution_made.emit(info)
	_log("%s %s sub: %s off, %s on" % [team, reason, str(change["off"]), str(change["on"]) if not str(change["on"]).is_empty() else "nobody (playing short)"])

func can_open_tactical() -> bool:
	return enabled and subs_enabled and not sub_menu_open and controller.flow.user_control_enabled and user_team() != "none" and is_stoppage() and squad.can_substitute(user_team())

func open_tactical_menu() -> bool:
	if not can_open_tactical():
		return false
	_open_sub_menu(false)
	return true

func _open_sub_menu(required: bool) -> void:
	sub_menu_open = true
	sub_menu_required = required
	clock.pause("sub_menu")
	controller.input_source.pending_events.clear()
	sub_menu_requested.emit(user_team(), required)

# The user's substitution: an on-field player of the user team for one of its reserves.
func make_substitution(player: RugbyPlayer, reserve: PlayerDefinition) -> bool:
	if not sub_menu_open or player == null or player.team_side != user_team() or player.off_field:
		return false
	var outgoing: String = player.player_definition.id
	var reason: String = "injury" if player.is_injured else "tactical"
	if not squad.substitute(player, reserve, reason):
		return false
	injuries.clear_pending(player)
	_announce_sub(user_team(), {"off": outgoing, "on": reserve.id}, reason)
	return true

# Done. An injured player left on (none chosen) is replaced automatically: INJ-04 forces it.
func close_sub_menu() -> void:
	if not sub_menu_open:
		return
	var team: String = user_team()
	for change: Dictionary in squad.replace_injured(team, (injuries.pending[team] as Array).duplicate()):
		_announce_sub(team, change, "injury")
	(injuries.pending[team] as Array).clear()
	sub_menu_open = false
	sub_menu_required = false
	clock.resume("sub_menu")
	sub_menu_closed.emit()

func _log(text: String) -> void:
	last_event = "[%d] %s" % [tick_now(), text]

# ---- formations and setup jog (FRM-01..07) ------------------------------------------------

func _formation(file_name: String, team: String, anchor_m: Vector2, y_sign: float = 1.0) -> Dictionary:
	return FormationLoader.load_positions(
		MatchConstants.FORMATION_DIR.path_join(file_name), attack_dir_of(team), anchor_m, y_sign
	)

func _prepare_set_piece() -> void:
	controller._reset_pass_state()
	controller._reset_kick_state()
	controller.flow.tackle_system.reset()
	controller.flow.breakdown.reset()
	controller.input_source.pending_events.clear()
	controller.set_piece_ball_lock = false
	for player: RugbyPlayer in controller.players:
		player.set_body_state(PlayerStates.IDLE)
		player.set_move_command(Vector2.ZERO, 0.0)
	restart_kick_launched = false
	cpu_wait_ticks = SimTicks.from_seconds(MatchConstants.CPU_SET_PIECE_DELAY_S)

func _set_targets(team: String, positions: Dictionary) -> void:
	for player: RugbyPlayer in team_node(team).players:
		if player.off_field:
			continue
		var number: int = player.player_definition.position_number
		if positions.has(number):
			setup_targets[player] = PitchModel.meters_to_px(positions[number])

# FRM-07: players jog to their marks; after SETUP_MAX_S anyone unfinished snaps into place.
func _step_setup_jog() -> bool:
	setup_ticks += 1
	var all_arrived: bool = true
	var snap: bool = setup_ticks >= SimTicks.from_seconds(MatchConstants.SETUP_MAX_S)
	for player: RugbyPlayer in setup_targets:
		var target: Vector2 = setup_targets[player]
		var distance_m: float = PassingSystem.distance_m_between_px(player.global_position, target)
		if distance_m <= MatchConstants.SETUP_ARRIVAL_SLACK_M or snap:
			if snap:
				player.global_position = target
			player.velocity = Vector2.ZERO
			player.set_move_command(Vector2.ZERO, 0.0)
			player.holding_mark = sm().state == SM.LINEOUT_SETUP
			continue
		all_arrived = false
		player.set_move_command((target - player.global_position).normalized(), MatchConstants.SETUP_JOG_MAGNITUDE)
	return all_arrived or snap

const SETUP_STATES: Array[String] = [SM.PRE_KICKOFF_SETUP, SM.DROP_OUT_SETUP, SM.LINEOUT_SETUP, SM.SCRUM_SETUP]

# Players leave their set-piece marks once the set piece is under way.
func release_marks() -> void:
	for player: RugbyPlayer in controller.players:
		player.holding_mark = false

func snap_setup() -> void:
	for player: RugbyPlayer in setup_targets:
		player.global_position = setup_targets[player]
		player.velocity = Vector2.ZERO
		player.set_move_command(Vector2.ZERO, 0.0)
		player.holding_mark = sm().state == SM.LINEOUT_SETUP
	setup_ticks = SimTicks.from_seconds(MatchConstants.SETUP_MAX_S)

# ---- kickoffs and drop-outs (KO-01..06, FRM-01/02) ----------------------------------------

func _begin_kickoff(kicking_team: String, period: int) -> void:
	_prepare_set_piece()
	var new_period: bool = period != clock.period or not clock.running
	if new_period:
		var length_s: float = MatchConstants.EXTRA_TIME_PERIOD_S if period >= 3 else half_length_s
		clock.start_period(period, length_s)
		# MAT-02: a period's clock starts when its opening kickoff is struck.
		clock.running = false
	var spot: Vector2 = Vector2(MatchConstants.HALFWAY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M)
	pending = {"restart": RESTART_KICKOFF, "kicking_team": kicking_team, "spot": spot}
	_layout_restart(kicking_team, spot)
	_transition(SM.PRE_KICKOFF_SETUP, "period_%d" % period)
	banner_requested.emit("KICK OFF")
	_log("kickoff by %s" % kicking_team)

func _begin_drop_out(kicking_team: String) -> void:
	_prepare_set_piece()
	var own_22_x: float = (
		MatchConstants.LINE_22_LEFT_M if attack_dir_of(kicking_team) > 0 else MatchConstants.LINE_22_RIGHT_M
	)
	var spot: Vector2 = Vector2(own_22_x, MatchConstants.GOAL_POST_CENTER_Y_M)
	pending = {"restart": RESTART_DROP_OUT, "kicking_team": kicking_team, "spot": spot}
	_layout_restart(kicking_team, spot)
	_transition(SM.DROP_OUT_SETUP)
	banner_requested.emit("22 DROP-OUT")
	_log("22 drop-out by %s" % kicking_team)

func _layout_restart(kicking_team: String, spot: Vector2) -> void:
	setup_targets.clear()
	setup_ticks = 0
	_set_targets(kicking_team, _formation("kickoff_kicking.json", kicking_team, spot))
	_set_targets(other(kicking_team), _formation("kickoff_receiving.json", other(kicking_team), spot))
	var kicker: RugbyPlayer = primary_kicker(kicking_team)
	setup_targets[kicker] = PitchModel.meters_to_px(spot)
	controller.ball.reset_for_match(PitchModel.meters_to_px(spot))
	controller.ball_position = controller.ball.global_position
	controller.set_piece_ball_lock = true

func _step_restart_setup(_tick: int) -> void:
	var kicking_team: String = str(pending["kicking_team"])
	var kicker: RugbyPlayer = primary_kicker(kicking_team)
	if not bool(pending.get("ready", false)):
		if not _step_setup_jog():
			return
		snap_setup()
		pending["ready"] = true
		controller.set_piece_ball_lock = false
		controller.dev_give_ball_to(kicker)
		controller.team_in_possession = kicking_team
		var context: KickContext.Value = (
			KickContext.Value.KICKOFF if str(pending["restart"]) == RESTART_KICKOFF else KickContext.Value.DROP_OUT
		)
		pending["context"] = context
		if _user_kicks(kicking_team):
			controller.set_controlled_player(kicker)
			controller.is_defending = false
			controller._start_mode_a_aiming(kicker, context)
		return
	if restart_kick_launched or _user_kicks(kicking_team):
		return
	cpu_wait_ticks -= 1
	if cpu_wait_ticks > 0:
		return
	_cpu_restart_kick(kicker, pending["context"])

func _user_kicks(team: String) -> bool:
	return team == user_team() and controller.flow.user_control_enabled and not auto_kick_user_set_pieces

func _cpu_restart_kick(kicker: RugbyPlayer, context: KickContext.Value) -> void:
	var rng: MatchRng = controller.match_rng
	var spot: Vector2 = pending["spot"]
	var dir: float = float(kicker.attack_dir)
	var depth: float = (
		rng.randf_range(MatchConstants.CPU_KICKOFF_MIN_DEPTH_M, MatchConstants.CPU_KICKOFF_MAX_DEPTH_M)
		if context == KickContext.Value.KICKOFF
		else rng.randf_range(MatchConstants.CPU_DROPOUT_MIN_DEPTH_M, MatchConstants.CPU_DROPOUT_MAX_DEPTH_M)
	)
	var lateral: float = rng.randf_range(-MatchConstants.CPU_KICKOFF_MAX_LATERAL_M, MatchConstants.CPU_KICKOFF_MAX_LATERAL_M)
	var target: Vector2 = spot + Vector2(dir * depth, lateral)
	if not controller.request_kick(kicker, KickType.Value.PLACE, target, context):
		push_error("KO-03: CPU restart kick could not launch")

func _on_kick_resolved(result: KickResult) -> void:
	if not enabled:
		return
	match sm().state:
		SM.PRE_KICKOFF_SETUP, SM.DROP_OUT_SETUP:
			if result.context == KickContext.Value.KICKOFF or result.context == KickContext.Value.DROP_OUT:
				restart_kick_launched = true
				clock.running = true
				pending["result"] = result
				_transition(SM.KICKOFF_IN_FLIGHT, str(pending["restart"]))
		SM.CONVERSION, SM.SHOOTOUT, SM.KICK_AT_GOAL:
			pending["result"] = result
			pending["kick_launched"] = true
		SM.KICK_TERRITORY:
			_on_territory_kick_launched(result)
		SM.OPEN_PLAY:
			if result.context == KickContext.Value.DROP_GOAL and result.through_posts:
				pending["drop_goal"] = {"team": result.kicker.team_side, "result": result}

# KO-03/04 restart outcomes, decided at the first catch, landing, touch or dead ball.
func _step_restart_flight(_tick: int) -> void:
	var result: KickResult = pending.get("result")
	var kicking_team: String = str(pending["kicking_team"])
	var receiving_team: String = other(kicking_team)
	var ball: Ball = controller.ball
	var ball_m: Vector2 = PitchModel.px_to_m(ball.global_position)
	var still_flying: bool = ball.state == MatchConstants.BALL_STATE_IN_FLIGHT and ball.flight.stage == BallFlight.Stage.FLIGHT
	if PitchModel.is_in_touch(ball_m) and ball.carrier == null:
		var on_full: bool = still_flying or not bool(pending.get("landed", false))
		var exit_x: float = ball_m.x
		if on_full and str(pending["restart"]) == RESTART_KICKOFF:
			exit_x = MatchConstants.HALFWAY_LINE_M
		_award_touch(receiving_team, Vector2(exit_x, ball_m.y), "restart kicked into touch" + (" on the full" if on_full else ""))
		return
	if _ball_dead_in_goal(ball, ball_m):
		if str(pending["restart"]) == RESTART_KICKOFF:
			_log("kickoff dead: drop-out to %s" % receiving_team)
			_end_or(func() -> void: _begin_drop_out(receiving_team))
		else:
			_award_scrum(receiving_team, Vector2(pending["spot"]), "drop-out kicked dead")
		return
	if still_flying and ball.carrier == null:
		return
	pending["landed"] = true
	if result != null and not result.reached_ko_min:
		_award_scrum(receiving_team, Vector2(pending["spot"]), "%s short of 10 m" % str(pending["restart"]))
		return
	controller._finish_active_kick()
	_transition(SM.OPEN_PLAY, "after_" + str(pending["restart"]))
	pending.clear()

func _ball_dead_in_goal(ball: Ball, ball_m: Vector2) -> bool:
	if ball.state == MatchConstants.BALL_STATE_DEAD:
		return true
	if ball.carrier != null or ball.state == MatchConstants.BALL_STATE_AT_BREAKDOWN:
		return false
	var zone: String = PitchModel.zone_at(ball_m)
	var in_goal: bool = zone == PitchModel.ZONE_IN_GOAL_LEFT or zone == PitchModel.ZONE_IN_GOAL_RIGHT
	return in_goal and ball.flight.stage == BallFlight.Stage.STOPPED

func in_goal_owner(ball_m: Vector2) -> String:
	# The team whose own try line is at this end defends this in-goal.
	var left_owner: String = "home" if attack_dir_of("home") > 0 else "away"
	return left_owner if ball_m.x <= MatchConstants.LEFT_TRY_LINE_M else other(left_owner)

# ---- live play (OPEN_PLAY / TACKLE_RESOLUTION / BREAKDOWN) --------------------------------

func _step_live(tick: int) -> void:
	var ball: Ball = controller.ball
	referee.step(tick)
	if not sm().is_live_play():
		return
	if injuries.enabled:
		injuries.step(tick)
		if sm().state == SM.OPEN_PLAY:
			injuries.settle_injured()
		var controlled: RugbyPlayer = controller.controlled_player
		if controller.flow.user_control_enabled and controlled != null and controlled.is_injured:
			controller.switch_to_nearest_ball_teammate()
	if referee.pending_cpu_mark != null and sm().state == SM.OPEN_PLAY and ball.carrier == referee.pending_cpu_mark:
		referee.call_mark(referee.pending_cpu_mark)
		return
	var ball_m: Vector2 = PitchModel.px_to_m(ball.global_position)
	var carrier: RugbyPlayer = ball.carrier if ball.state == MatchConstants.BALL_STATE_CARRIED else null
	if not territory_kick.is_empty() and not (ball.state == MatchConstants.BALL_STATE_IN_FLIGHT and ball.flight.stage == BallFlight.Stage.FLIGHT):
		territory_kick.clear()
	if pending.has("drop_goal"):
		var info: Dictionary = pending["drop_goal"]
		var crossed: bool = ball.flight.stage != BallFlight.Stage.FLIGHT or _beyond_try_line(ball_m, str(info["team"]))
		if crossed:
			pending.erase("drop_goal")
			_score_drop_goal(str(info["team"]))
			return
	if carrier != null:
		var carrier_m: Vector2 = carrier.position_m()
		if PitchModel.is_in_touch(carrier_m):
			if referee.resolve_dead_ball("touch", "", carrier_m):
				return
			_award_touch(other(carrier.team_side), carrier_m, "carrier in touch")
			return
		if sm().state == SM.OPEN_PLAY and carrier.can_handle_ball() and _beyond_try_line(carrier_m, carrier.team_side):
			_begin_try(carrier)
			return
		return
	if sm().state == SM.BREAKDOWN:
		return
	if PitchModel.is_in_touch(ball_m) and ball.state != MatchConstants.BALL_STATE_DEAD:
		var thrower: String = other(last_touch_team) if not last_touch_team.is_empty() else "home"
		var reason: String = "ball in touch"
		var on_full: bool = not territory_kick.is_empty() and ball.state == MatchConstants.BALL_STATE_IN_FLIGHT and ball.flight.stage == BallFlight.Stage.FLIGHT
		if on_full and bool(territory_kick["is_penalty"]):
			# TCH-02: a penalty kicked directly into touch keeps the throw.
			thrower = str(territory_kick["team"])
			reason = "penalty kicked to touch"
		if referee.resolve_dead_ball("touch", last_touch_team, ball_m):
			return
		_award_touch(thrower, ball_m, reason)
		return
	if _ball_dead_in_goal(ball, ball_m):
		if referee.resolve_dead_ball("dead", last_touch_team, ball_m):
			return
		var owner: String = in_goal_owner(ball_m)
		if last_touch_team == owner:
			# Made dead in-goal by the defending team itself: 5 m scrum to the attackers.
			var five_m_x: float = (MatchConstants.LEFT_TRY_LINE_M + 5.0) if ball_m.x <= 0.0 else (MatchConstants.RIGHT_TRY_LINE_M - 5.0)
			_award_scrum(other(owner), Vector2(five_m_x, MatchConstants.GOAL_POST_CENTER_Y_M), "ball made dead in own in-goal")
		else:
			_log("ball dead in %s in-goal: drop-out" % owner)
			_end_or(func() -> void: _begin_drop_out(owner))

func _beyond_try_line(position_m: Vector2, attacking_team: String) -> bool:
	var dir: int = attack_dir_of(attacking_team)
	var try_x: float = PitchModel.opp_try_line_x(Vector2(float(dir), 0.0))
	return (position_m.x - try_x) * float(dir) >= 0.0

func _on_ruck_resolved(_team: String, _retained: bool) -> void:
	# MAT-03: a recovered ruck ball is a dead-ball moment for ending an expired period.
	if enabled and clock.expired():
		period_end_requested = true

# Runs `next` unless the period clock has expired, in which case the period ends instead.
func _end_or(next: Callable) -> void:
	if clock.expired() and sm().can_transition(_period_end_state()):
		_end_period()
	else:
		next.call()

# ---- touch and lineouts (TCH-01..07, FRM-03) ----------------------------------------------

func _award_touch(throwing_team: String, exit_m: Vector2, reason: String) -> void:
	var touch_y: float = MatchConstants.TOP_TOUCHLINE_M if exit_m.y < MatchConstants.GOAL_POST_CENTER_Y_M else MatchConstants.BOTTOM_TOUCHLINE_M
	var point: Vector2 = Vector2(clampf(exit_m.x, MatchConstants.LINEOUT_MIN_X_M, MatchConstants.LINEOUT_MAX_X_M), touch_y)
	controller._finish_active_kick()
	controller.flow.tackle_system.reset()
	controller.flow.breakdown.reset()
	controller.set_piece_ball_lock = true
	controller.ball.reset_for_match(PitchModel.meters_to_px(point))
	pending = {"throwing_team": throwing_team, "point": point, "reason": reason}
	timer_ticks = SimTicks.from_seconds(MatchConstants.BALL_IN_TOUCH_PAUSE_S)
	_transition(SM.BALL_IN_TOUCH, reason)
	banner_requested.emit("TOUCH")
	_log("%s -> lineout %s at x=%.1f" % [reason, throwing_team, point.x])

func _after_touch() -> void:
	if clock.expired():
		_end_period()
		return
	_begin_lineout()

func _begin_lineout() -> void:
	var throwing_team: String = str(pending["throwing_team"])
	var point: Vector2 = pending["point"]
	var keep: Dictionary = pending.duplicate()
	_prepare_set_piece()
	controller.set_piece_ball_lock = true
	pending = keep
	var y_sign: float = 1.0 if point.y <= MatchConstants.TOP_TOUCHLINE_M else -1.0
	pending["y_sign"] = y_sign
	setup_targets.clear()
	setup_ticks = 0
	_set_targets(throwing_team, _formation("lineout_throwing.json", throwing_team, point, y_sign))
	_set_targets(other(throwing_team), _formation("lineout_defending.json", other(throwing_team), point, y_sign))
	_transition(SM.LINEOUT_SETUP)
	banner_requested.emit("LINEOUT")

func _step_lineout_setup(_tick: int) -> void:
	var throwing_team: String = str(pending["throwing_team"])
	var hooker: RugbyPlayer = player_by_number(throwing_team, 2)
	if not bool(pending.get("ready", false)):
		if not _step_setup_jog():
			return
		snap_setup()
		pending["ready"] = true
		controller.dev_give_ball_to(hooker)
		controller.team_in_possession = throwing_team
		if _user_kicks(throwing_team):
			controller.set_controlled_player(hooker)
			controller.is_defending = false
		return
	if _user_kicks(throwing_team):
		return
	cpu_wait_ticks -= 1
	if cpu_wait_ticks > 0:
		return
	throw_lineout(_cpu_jumper_index())

func _cpu_jumper_index() -> int:
	var roll: float = controller.match_rng.randf()
	var cumulative: float = 0.0
	for index: int in range(MatchConstants.LINEOUT_CPU_WEIGHTS.size()):
		cumulative += MatchConstants.LINEOUT_CPU_WEIGHTS[index]
		if roll < cumulative:
			return index
	return MatchConstants.LINEOUT_CPU_WEIGHTS.size() - 1

# TCH-04: the user's throw uses PASS hold; distance is matched to the jumpers by line depth.
func wants_pass_input() -> bool:
	return (
		enabled
		and sm().state == SM.LINEOUT_SETUP
		and bool(pending.get("ready", false))
		and _user_kicks(str(pending["throwing_team"]))
	)

func handle_pass_button(pressed: bool, event_tick: int) -> void:
	if pressed:
		lineout_hold_start_tick = event_tick
		return
	if lineout_hold_start_tick < 0:
		return
	var hold_s: float = SimTicks.to_seconds(maxi(event_tick - lineout_hold_start_tick, 0))
	lineout_hold_start_tick = -1
	throw_lineout(jumper_for_hold(hold_s))

static func jumper_for_hold(hold_s: float) -> int:
	var fraction: float = clampf(
		(hold_s - MatchConstants.PASS_TAP_MAX_S) / (MatchConstants.PASS_HOLD_FULL_S - MatchConstants.PASS_TAP_MAX_S),
		0.0, 1.0
	)
	var distances: Array[float] = MatchConstants.LINEOUT_JUMPER_DISTANCES_M
	var depth: float = lerpf(distances[0], distances[distances.size() - 1], fraction)
	var best: int = 0
	for index: int in range(distances.size()):
		if absf(distances[index] - depth) < absf(distances[best] - depth):
			best = index
	return best

func throw_lineout(jumper_index: int) -> void:
	var throwing_team: String = str(pending["throwing_team"])
	var point: Vector2 = pending["point"]
	var jumper: RugbyPlayer = player_by_number(throwing_team, MatchConstants.LINEOUT_JUMPER_POSITIONS[jumper_index])
	var target_m: Vector2 = point + Vector2(0.0, float(pending["y_sign"]) * MatchConstants.LINEOUT_JUMPER_DISTANCES_M[jumper_index])
	pending["jumper_index"] = jumper_index
	pending["jumper"] = jumper
	controller.ball.release_to(
		PitchModel.meters_to_px(target_m), MatchConstants.LINEOUT_THROW_APEX_M, MatchConstants.LINEOUT_THROW_FLIGHT_S, 1, 1.0, 0
	)
	timer_ticks = SimTicks.from_seconds(MatchConstants.LINEOUT_THROW_FLIGHT_S)
	_transition(SM.LINEOUT_IN_FLIGHT, "jumper_%d" % (jumper_index + 1))

# TCH-05: front/middle/back win chances, modified by the jumpers' strength difference.
static func lineout_win_probability(jumper_index: int, thrower_jumper_strength: float, opponent_jumper_strength: float) -> float:
	return clampf(
		MatchConstants.LINEOUT_WIN_CHANCES[jumper_index]
			+ MatchConstants.LINEOUT_STRENGTH_SCALE * (thrower_jumper_strength - opponent_jumper_strength),
		MatchConstants.LINEOUT_MIN_WIN_CHANCE,
		MatchConstants.LINEOUT_MAX_WIN_CHANCE
	)

func _step_lineout_flight(_tick: int) -> void:
	timer_ticks -= 1
	if timer_ticks > 0:
		return
	var throwing_team: String = str(pending["throwing_team"])
	var index: int = int(pending["jumper_index"])
	var jumper: RugbyPlayer = pending["jumper"]
	var opponent: RugbyPlayer = player_by_number(other(throwing_team), MatchConstants.LINEOUT_JUMPER_POSITIONS[index])
	var probability: float = lineout_win_probability(
		index, float(jumper.player_definition.strength), float(opponent.player_definition.strength)
	)
	var roll: float = controller.match_rng.randf()
	var won: bool = roll <= probability
	var winners: String = throwing_team if won else other(throwing_team)
	pending["lineout_probability"] = probability
	pending["lineout_roll"] = roll
	lineout_resolved.emit(throwing_team, won)
	# TCH-06: the catching team's 9 receives (auto-pass); the user controls the 9.
	controller.set_piece_ball_lock = false
	var nine: RugbyPlayer = player_by_number(winners, 9)
	controller.ball.flight.start_rolling(controller.ball.global_position, Vector2.ZERO)
	controller.dev_give_ball_to(nine)
	_log("lineout %s by %s (p=%.2f roll=%.2f)" % ["won" if won else "lost", throwing_team, probability, roll])
	pending.clear()
	_transition(SM.OPEN_PLAY, "after_lineout")

# ---- scrums (SCM-01..05, FRM-04) -----------------------------------------------------------

func _award_scrum(team: String, mark_m: Vector2, reason: String, whistle_pause: bool = true) -> void:
	controller._finish_active_kick()
	controller.flow.tackle_system.reset()
	controller.flow.breakdown.reset()
	controller.set_piece_ball_lock = true
	setup_targets.clear()
	var mark: Vector2 = RefereeModel.scrum_mark(mark_m)
	controller.ball.reset_for_match(PitchModel.meters_to_px(mark))
	pending = {"kind": "scrum", "scrum_team": team, "mark": mark, "reason": reason, "laid_out": false}
	timer_ticks = SimTicks.from_seconds(MatchConstants.WHISTLE_PAUSE_S) if whistle_pause else 1
	_transition(SM.SCRUM_SETUP, reason)
	banner_requested.emit("SCRUM")
	referee_signal.emit("scrum", mark, team)
	_log("scrum to %s at (%.1f, %.1f): %s" % [team, mark.x, mark.y, reason])

func _layout_scrum(team: String, mark: Vector2) -> void:
	var y_sign: float = 1.0 if mark.y >= MatchConstants.GOAL_POST_CENTER_Y_M else -1.0
	setup_targets.clear()
	setup_ticks = 0
	_set_targets(team, _formation("scrum_feeding.json", team, mark, y_sign))
	_set_targets(other(team), _formation("scrum_defending.json", other(team), mark, y_sign))

func _step_scrum_setup(_tick: int) -> void:
	if not bool(pending.get("laid_out", false)):
		timer_ticks -= 1
		if timer_ticks > 0:
			return
		if clock.expired():
			_end_period()
			return
		var keep: Dictionary = pending.duplicate()
		_prepare_set_piece()
		controller.set_piece_ball_lock = true
		pending = keep
		pending["laid_out"] = true
		_layout_scrum(str(pending["scrum_team"]), Vector2(pending["mark"]))
		return
	if not _step_setup_jog():
		return
	snap_setup()
	_bind_scrum()

# SCM-02: the packs bind (ruck_bind pose) facing each other; the feeding 9 holds the ball.
func _bind_scrum() -> void:
	var team: String = str(pending["scrum_team"])
	var mark: Vector2 = pending["mark"]
	for side: String in [team, other(team)]:
		for number: int in range(1, 9):
			var forward: RugbyPlayer = player_by_number(side, number)
			if forward == null:
				continue
			forward.set_body_state(PlayerStates.RUCK_BOUND)
			forward.facing = FacingModel.quantize(Vector2(float(attack_dir_of(side)), 0.0), forward.facing)
	var nine: RugbyPlayer = player_by_number(team, 9)
	controller.ball.reset_for_match(PitchModel.meters_to_px(mark))
	controller.dev_give_ball_to(nine)
	controller.team_in_possession = team
	timer_ticks = SimTicks.from_seconds(MatchConstants.SCRUM_ANIMATION_S)
	scrum_user_taps = 0
	scrum_tap_lead = 0.0
	_transition(SM.SCRUM_RESOLUTION, "bound")
	if scrum_push_active():
		banner_requested.emit("TAP TO PUSH!")
		status_changed.emit(scrum_push_text())

static func pack_strength_of(players_1_to_8: Array[RugbyPlayer]) -> float:
	var strengths: Array[float] = []
	var factors: Array[float] = []
	for player: RugbyPlayer in players_1_to_8:
		strengths.append(float(player.player_definition.strength))
		factors.append(MovementModel.stamina_penalty(player.current_stamina))
	return RefereeModel.pack_strength(strengths, factors)

func _pack(team: String) -> Array[RugbyPlayer]:
	var pack: Array[RugbyPlayer] = []
	for number: int in range(1, 9):
		var player: RugbyPlayer = player_by_number(team, number)
		if player != null:
			pack.append(player)
	return pack

# SCM-03/04: the feed wins with p; otherwise the opposition wins against the head. The winning
# 9 receives at the base of its scrum and play continues; the user controls their 9.
func _step_scrum_resolution(_tick: int) -> void:
	timer_ticks -= 1
	if timer_ticks > 0:
		return
	var team: String = str(pending["scrum_team"])
	var mark: Vector2 = pending["mark"]
	var probability: float = RefereeModel.scrum_win_probability(pack_strength_of(_pack(team)), pack_strength_of(_pack(other(team))))
	if scrum_push_active():
		scrum_tap_lead = scrum_lead(scrum_user_taps, scrum_cpu_taps(scrum_difficulty))
		probability = scrum_probability_with_push(probability, team == user_team(), scrum_tap_lead)
		pending["scrum_user_taps"] = scrum_user_taps
		status_changed.emit("")
	var roll: float = referee.rng.randf()
	var feed_wins: bool = roll <= probability
	if force_scrum_result >= 0:
		feed_wins = force_scrum_result == 1
		force_scrum_result = -1
	var winners: String = team if feed_wins else other(team)
	_count_set_piece(winners, "scrumsWon")
	_count_set_piece(other(winners), "scrumsLost")
	for side: String in [team, other(team)]:
		for forward: RugbyPlayer in _pack(side):
			forward.set_body_state(PlayerStates.IDLE)
	var nine: RugbyPlayer = player_by_number(winners, 9)
	var base_x: float = mark.x - float(attack_dir_of(winners)) * (MatchConstants.SCRUM_NUMBER_8_DEPTH_M + MatchConstants.SCRUM_NINE_BASE_M)
	nine.global_position = PitchModel.meters_to_px(Vector2(base_x, mark.y))
	controller.set_piece_ball_lock = false
	controller.ball.reset_for_match(nine.global_position)
	controller.dev_give_ball_to(nine)
	if winners == user_team() and controller.flow.user_control_enabled:
		controller.set_controlled_player(nine)
		controller.is_defending = false
	pending["scrum_probability"] = probability
	pending["scrum_roll"] = roll
	_log("scrum %s by feed %s (p=%.2f roll=%.2f): %s 9 has the ball" % ["won" if feed_wins else "lost", team, probability, roll, winners])
	banner_requested.emit("SCRUM WON" if feed_wins else "AGAINST THE HEAD")
	pending.clear()
	_transition(SM.OPEN_PLAY, "scrum_won" if feed_wins else "scrum_lost")

# ---- INP-04 scrum push --------------------------------------------------------------------

func scrum_push_active() -> bool:
	if not scrum_taps_enabled or not controller.flow.user_control_enabled or sm().state != SM.SCRUM_RESOLUTION:
		return false
	var team: String = str(pending.get("scrum_team", ""))
	return team == user_team() or other(team) == user_team()

# A tap during the bind adds push for the user's pack. Returns false when no scrum is on.
func register_scrum_tap() -> bool:
	if not scrum_push_active():
		return false
	scrum_user_taps += 1
	status_changed.emit(scrum_push_text())
	return true

func scrum_push_text() -> String:
	return "PUSH! %d" % scrum_user_taps

static func scrum_cpu_taps(difficulty_value: String) -> float:
	var rate: float = MatchConstants.SCRUM_TAP_CPU_RATE_NORMAL
	match difficulty_value:
		"easy":
			rate = MatchConstants.SCRUM_TAP_CPU_RATE_EASY
		"hard":
			rate = MatchConstants.SCRUM_TAP_CPU_RATE_HARD
	return rate * MatchConstants.SCRUM_ANIMATION_S

static func scrum_lead(user_taps: int, cpu_taps: float) -> float:
	return clampf((float(user_taps) - cpu_taps) / MatchConstants.SCRUM_TAP_FULL_LEAD, -1.0, 1.0)

# SCM-03 with INP-04: the user's chance of winning the ball moves with the tap lead.
static func scrum_probability_with_push(feed_probability: float, user_feeds: bool, lead: float) -> float:
	var user_win: float = feed_probability if user_feeds else 1.0 - feed_probability
	user_win = clampf(
		user_win + lead * MatchConstants.SCRUM_TAP_MAX_SHIFT,
		MatchConstants.SCRUM_TAP_MIN_WIN,
		MatchConstants.SCRUM_TAP_MAX_WIN
	)
	return user_win if user_feeds else 1.0 - user_win

func _count_set_piece(team: String, key: String) -> void:
	if not set_piece_stats.has(team):
		return
	set_piece_stats[team][key] = int(set_piece_stats[team][key]) + 1

# ---- penalties, marks and free kicks (INF-10/11, PEN-01..04, FRM-05) -------------------------

func _on_whistle(award: Dictionary) -> void:
	if not enabled:
		return
	status_changed.emit("")
	var team: String = str(award["team"])
	var mark: Vector2 = award["mark"]
	_log("whistle: %s by %s (%s) -> %s to %s" % [str(award["infraction"]), str(award["offending"]), str(award.get("reason", "")), str(award["award"]), team])
	controller._finish_active_kick()
	controller.interrupt_kick()
	controller._reset_pass_state()
	if clock.expired() and sm().can_transition(_period_end_state()):
		# MAT-03: a whistle after time is the dead-ball moment that ends the period.
		banner_requested.emit(RefereeModel.banner_for(str(award["infraction"])))
		_end_period()
		return
	if str(award["award"]) == RefereeModel.AWARD_SCRUM:
		_award_scrum(team, mark, str(award["infraction"]))
		return
	_award_penalty(team, mark, str(award["infraction"]))

func _award_penalty(team: String, mark: Vector2, infraction: String) -> void:
	controller.flow.tackle_system.reset()
	controller.flow.breakdown.reset()
	controller.set_piece_ball_lock = true
	setup_targets.clear()
	controller.ball.reset_for_match(PitchModel.meters_to_px(mark))
	pending = {"kind": "penalty", "team": team, "mark": mark, "infraction": infraction, "is_free_kick": false}
	timer_ticks = SimTicks.from_seconds(MatchConstants.WHISTLE_PAUSE_S)
	_transition(SM.PENALTY_AWARDED, infraction)
	banner_requested.emit("PENALTY " + str(team).to_upper())
	referee_signal.emit("penalty", mark, team)

# PEN-03: the catcher called a mark; play stops for a free kick from the spot.
func _on_mark_requested(player: RugbyPlayer) -> void:
	if not enabled or sm().state != SM.OPEN_PLAY:
		return
	var team: String = player.team_side
	var mark: Vector2 = RefereeModel.penalty_mark(player.position_m())
	controller._finish_active_kick()
	controller.interrupt_kick()
	controller._reset_pass_state()
	controller.set_piece_ball_lock = true
	setup_targets.clear()
	controller.ball.reset_for_match(PitchModel.meters_to_px(mark))
	pending = {"kind": "free_kick", "team": team, "mark": mark, "infraction": "mark", "is_free_kick": true}
	timer_ticks = SimTicks.from_seconds(MatchConstants.WHISTLE_PAUSE_S)
	_transition(SM.MARK_CALLED, str(player.name))
	banner_requested.emit("MARK!")
	referee_signal.emit("mark", mark, team)
	_log("mark called by %s at (%.1f, %.1f)" % [str(player.name), mark.x, mark.y])

# User MARK press (contextual slot C).
func mark_available() -> bool:
	return enabled and sm().state == SM.OPEN_PLAY and controller.controlled_player != null and referee.mark_available(controller.controlled_player)

func press_mark() -> bool:
	if not mark_available():
		return false
	return referee.call_mark(controller.controlled_player)

func _open_options(is_free_kick: bool) -> void:
	if clock.expired():
		_end_period()
		return
	var team: String = str(pending["team"])
	var mark: Vector2 = pending["mark"]
	var keep: Dictionary = pending.duplicate()
	_prepare_set_piece()
	controller.set_piece_ball_lock = true
	pending = keep
	_layout_penalty(team, mark)
	var kicker: RugbyPlayer = primary_kicker(team)
	var options: Array[String] = RefereeModel.available_options(is_free_kick, float(kicker.player_definition.kicking), mark, attack_dir_of(team))
	pending["options"] = options
	last_options = options.duplicate()
	last_choice = ""
	cpu_wait_ticks = SimTicks.from_seconds(MatchConstants.CPU_SET_PIECE_DELAY_S)
	# PEN-02: the options menu pauses the clock.
	clock.pause("decision_menu")
	_transition(SM.FREE_KICK_OPTIONS if is_free_kick else SM.PENALTY_OPTIONS)
	if _user_kicks(team):
		var labels: Array[String] = []
		for option: String in options:
			labels.append(RefereeModel.option_label(option, is_free_kick))
		options_requested.emit(options, labels, is_free_kick)

# FRM-05: the kicker at the mark, team-mates behind it; the other team 10 m back (or on its
# try line). Players are placed directly so the menu shows the restart as it will be taken.
func _layout_penalty(team: String, mark: Vector2) -> void:
	setup_targets.clear()
	var anchor: Vector2 = Vector2(mark.x, MatchConstants.GOAL_POST_CENTER_Y_M)
	var kicking: Dictionary = _formation("kickoff_kicking.json", team, anchor)
	var defending: Dictionary = _formation("kickoff_receiving.json", other(team), anchor)
	var sign_value: float = float(attack_dir_of(team))
	var retreat_x: float = RefereeModel.retreat_x(mark.x, attack_dir_of(team))
	for player: RugbyPlayer in team_node(team).players:
		var number: int = player.player_definition.position_number
		var target: Vector2 = kicking.get(number, anchor)
		if sign_value * (target.x - mark.x) > 0.0:
			target.x = mark.x
		player.global_position = PitchModel.meters_to_px(target)
	var defenders_try_x: float = PitchModel.opp_try_line_x(Vector2(sign_value, 0.0))
	for player: RugbyPlayer in team_node(other(team)).players:
		var number: int = player.player_definition.position_number
		var target: Vector2 = defending.get(number, anchor)
		if sign_value * (target.x - retreat_x) < 0.0:
			target.x = retreat_x
		if sign_value * (target.x - defenders_try_x) > 0.0:
			target.x = defenders_try_x
		player.global_position = PitchModel.meters_to_px(target)
	var kicker: RugbyPlayer = primary_kicker(team)
	kicker.global_position = PitchModel.meters_to_px(mark - Vector2(sign_value * 0.5, 0.0))
	for player: RugbyPlayer in controller.players:
		player.velocity = Vector2.ZERO
		player.set_move_command(Vector2.ZERO, 0.0)
	controller.ball.reset_for_match(PitchModel.meters_to_px(mark))
	controller.team_in_possession = team

func _step_options(_tick: int) -> void:
	var team: String = str(pending["team"])
	if _user_kicks(team):
		return
	cpu_wait_ticks -= 1
	if cpu_wait_ticks > 0:
		return
	choose_option(cpu_option())

# AI-11: goal if in range and likely, tap close to the try line, otherwise kick for touch.
func cpu_option() -> String:
	var team: String = str(pending["team"])
	var mark: Vector2 = pending["mark"]
	var options: Array[String] = pending["options"]
	var kicker: RugbyPlayer = primary_kicker(team)
	var dir: float = float(attack_dir_of(team))
	var posts: Vector2 = Vector2(PitchModel.opp_try_line_x(Vector2(dir, 0.0)), MatchConstants.GOAL_POST_CENTER_Y_M)
	var to_posts: Vector2 = posts - mark
	var angle_deg: float = rad_to_deg(absf(atan2(to_posts.y, absf(to_posts.x))))
	var probability: float = KickModel.cpu_goal_probability(
		float(kicker.player_definition.kicking), to_posts.length(), angle_deg,
		str(controller.match_payload.get("difficulty", "normal")) if controller.match_payload != null else "normal"
	)
	return RefereeModel.cpu_choice(options, RefereeModel.metres_to_opp_try_line(mark, attack_dir_of(team)), probability)

func options_open() -> bool:
	return enabled and (sm().state == SM.PENALTY_OPTIONS or sm().state == SM.FREE_KICK_OPTIONS)

func choose_option(option: String) -> bool:
	if not options_open():
		return false
	var options: Array = pending.get("options", [])
	if not options.has(option):
		push_error("PEN-01: option %s is not available here" % option)
		return false
	var team: String = str(pending["team"])
	var mark: Vector2 = pending["mark"]
	var is_free_kick: bool = bool(pending["is_free_kick"])
	clock.resume("decision_menu")
	options_closed.emit()
	pending["choice"] = option
	last_choice = option
	_log("%s option %s chosen by %s" % ["free-kick" if is_free_kick else "penalty", option, team])
	match option:
		RefereeModel.OPTION_KICK_AT_GOAL:
			_begin_penalty_goal(team, mark)
		RefereeModel.OPTION_KICK_TERRITORY:
			_begin_territory_kick(team, mark, is_free_kick)
		RefereeModel.OPTION_TAP:
			_begin_tap(team, mark)
		RefereeModel.OPTION_SCRUM:
			_award_scrum(team, mark, "%s option: scrum" % ("free kick" if is_free_kick else "penalty"), false)
	return true

# PEN-01.1: kick at goal with the meter; the user kicks their own penalty goals.
func _begin_penalty_goal(team: String, mark: Vector2) -> void:
	_prepare_set_piece()
	pending = {"kind": "penalty_goal", "kicking_team": team, "spot": mark, "kick_launched": false}
	_place_goal_kick(team, mark)
	clock.pause("kick_at_goal")
	_transition(SM.KICK_AT_GOAL)
	_start_goal_kick(KickContext.Value.PENALTY_GOAL)

# [ASSUMPTION] a missed penalty goal is treated as kicked dead: 22 m drop-out to the defenders.
func _after_penalty_goal(team: String, good: bool) -> void:
	if good:
		_add_score(team, Scoreboard.TYPE_PENALTY_GOAL)
		banner_requested.emit("PENALTY GOAL!")
		_after_score_restart(team)
		return
	banner_requested.emit("PENALTY MISSED")
	controller.set_piece_ball_lock = false
	_end_or(func() -> void: _begin_drop_out(other(team)))

# PEN-01.2 / PEN-03: kick for touch or territory with hold-to-charge (user) from the mark.
func _begin_territory_kick(team: String, mark: Vector2, is_free_kick: bool) -> void:
	var kicker: RugbyPlayer = primary_kicker(team)
	kicker.global_position = PitchModel.meters_to_px(mark)
	controller.ball.reset_for_match(kicker.global_position)
	controller.set_piece_ball_lock = true
	controller.dev_give_ball_to(kicker)
	controller.team_in_possession = team
	pending = {"kind": "territory", "kicking_team": team, "mark": mark, "is_penalty": not is_free_kick, "launched": false}
	cpu_wait_ticks = SimTicks.from_seconds(MatchConstants.CPU_SET_PIECE_DELAY_S)
	_transition(SM.KICK_TERRITORY, "free_kick" if is_free_kick else "penalty")
	if _user_kicks(team):
		controller.set_controlled_player(kicker)
		controller.is_defending = false

func _step_territory_kick(_tick: int) -> void:
	var team: String = str(pending["kicking_team"])
	if bool(pending.get("launched", false)) or _user_kicks(team):
		return
	cpu_wait_ticks -= 1
	if cpu_wait_ticks > 0:
		return
	var kicker: RugbyPlayer = primary_kicker(team)
	var target: Vector2 = cpu_touch_target(kicker.position_m(), attack_dir_of(team), float(kicker.player_definition.kicking))
	if not controller.request_kick(kicker, KickType.Value.TOUCH_FINDER, target, KickContext.Value.OPEN_PLAY):
		push_error("PEN-01: CPU kick for touch could not launch")

# Aim forward toward the nearer touchline, landing CPU_PEN_TOUCH_OUT_M beyond it, within range.
static func cpu_touch_target(origin_m: Vector2, attack_dir: int, kicking: float) -> Vector2:
	var touch_y: float = MatchConstants.TOP_TOUCHLINE_M - MatchConstants.CPU_PEN_TOUCH_OUT_M
	if origin_m.y >= MatchConstants.GOAL_POST_CENTER_Y_M:
		touch_y = MatchConstants.BOTTOM_TOUCHLINE_M + MatchConstants.CPU_PEN_TOUCH_OUT_M
	var target: Vector2 = Vector2(origin_m.x + float(attack_dir) * MatchConstants.CPU_PEN_TOUCH_FORWARD_M, touch_y)
	var max_range: float = KickModel.max_range_m(kicking) * 0.95
	if origin_m.distance_to(target) > max_range:
		target = origin_m + (target - origin_m).normalized() * max_range
	return target

func _on_territory_kick_launched(result: KickResult) -> void:
	if bool(pending.get("launched", false)) or result.kicker != primary_kicker(str(pending["kicking_team"])):
		return
	var is_penalty: bool = bool(pending["is_penalty"])
	controller.set_piece_ball_lock = false
	pending.clear()
	_transition(SM.OPEN_PLAY, "penalty_touch_kick" if is_penalty else "free_kick_kicked")
	# Set after the transition (which resets the phase); the referee's kick hook starts INF-02.
	territory_kick = {"team": result.kicker.team_side, "is_penalty": is_penalty}

# PEN-01.3 / PEN-04: quick tap by the 9; defenders are already 10 m back (FRM-05).
func _begin_tap(team: String, mark: Vector2) -> void:
	var nine: RugbyPlayer = player_by_number(team, 9)
	nine.global_position = PitchModel.meters_to_px(mark)
	controller.ball.reset_for_match(nine.global_position)
	controller.dev_give_ball_to(nine)
	controller.team_in_possession = team
	pending = {"kind": "tap", "team": team, "mark": mark}
	timer_ticks = SimTicks.from_seconds(MatchConstants.CPU_SET_PIECE_DELAY_S)
	_transition(SM.TAP)
	banner_requested.emit("TAP")
	if team == user_team() and controller.flow.user_control_enabled:
		controller.set_controlled_player(nine)
		controller.is_defending = false

func _step_tap(_tick: int) -> void:
	timer_ticks -= 1
	if timer_ticks > 0:
		return
	controller.set_piece_ball_lock = false
	pending.clear()
	_transition(SM.OPEN_PLAY, "tap")

# ---- tries and conversions (SCR-01/02/04) --------------------------------------------------

func _begin_try(carrier: RugbyPlayer) -> void:
	var team: String = carrier.team_side
	var dir: float = float(attack_dir_of(team))
	var dive_end: Vector2 = carrier.position_m() + Vector2(dir * MatchConstants.TRY_DIVE_DISTANCE_M, 0.0)
	var dead_x: float = MatchConstants.RIGHT_DEAD_BALL_LINE_M if dir > 0.0 else MatchConstants.LEFT_DEAD_BALL_LINE_M
	if (dive_end.x - dead_x) * dir > -0.1:
		dive_end.x = dead_x - dir * 0.1
	for player: RugbyPlayer in controller.players:
		if player.state == PlayerStates.TACKLING:
			player.set_body_state(PlayerStates.IDLE)
	controller.flow.tackle_system.reset()
	referee.on_score(team)
	controller.set_piece_ball_lock = true
	carrier.set_move_command(Vector2.ZERO, 0.0)
	carrier.velocity = Vector2.ZERO
	carrier.play_action_animation("dive", MatchConstants.TRY_DIVE_S + MatchConstants.SCORE_CELEBRATION_S)
	pending = {"scoring_team": team, "carrier": carrier, "dive_from": carrier.position_m(), "grounding": dive_end, "grounded": false}
	timer_ticks = SimTicks.from_seconds(MatchConstants.TRY_DIVE_S)
	_transition(SM.TRY_SCORED, "dive")

func _step_try(_tick: int) -> void:
	var carrier: RugbyPlayer = pending["carrier"]
	if not bool(pending["grounded"]):
		timer_ticks -= 1
		var progress: float = 1.0 - float(maxi(timer_ticks, 0)) / float(maxi(SimTicks.from_seconds(MatchConstants.TRY_DIVE_S), 1))
		var from_m: Vector2 = pending["dive_from"]
		var to_m: Vector2 = pending["grounding"]
		carrier.global_position = PitchModel.meters_to_px(from_m.lerp(to_m, progress))
		controller.ball.update_carried_position()
		if timer_ticks > 0:
			return
		pending["grounded"] = true
		var team: String = str(pending["scoring_team"])
		_add_score(team, Scoreboard.TYPE_TRY)
		banner_requested.emit("TRY!")
		timer_ticks = SimTicks.from_seconds(MatchConstants.SCORE_CELEBRATION_S)
		sm().set_sub_state("grounded")
		return
	timer_ticks -= 1
	if timer_ticks > 0:
		return
	if clock.is_extra_time():
		_finish_match("extra_time")
		return
	_begin_conversion(str(pending["scoring_team"]), Vector2(pending["grounding"]))

func _begin_conversion(team: String, grounding_m: Vector2) -> void:
	_prepare_set_piece()
	var dir: int = attack_dir_of(team)
	var try_x: float = PitchModel.opp_try_line_x(Vector2(float(dir), 0.0))
	var grounding_on_line: Vector2 = Vector2(try_x, clampf(grounding_m.y, MatchConstants.TOP_TOUCHLINE_M + 0.5, MatchConstants.BOTTOM_TOUCHLINE_M - 0.5))
	var spot: Vector2 = KickModel.conversion_spot(grounding_on_line, dir, MatchConstants.KICK_CONV_DEFAULT_D_M)
	pending = {"kind": "conversion", "kicking_team": team, "grounding": grounding_on_line, "spot": spot, "kick_launched": false}
	_place_goal_kick(team, spot)
	clock.pause("kick_at_goal")
	controller.kick_test_grounding_y_m = grounding_on_line.y
	controller.kick_test_conversion_distance_m = MatchConstants.KICK_CONV_DEFAULT_D_M
	_transition(SM.CONVERSION)
	_start_goal_kick(KickContext.Value.CONVERSION)

func _place_goal_kick(team: String, spot: Vector2) -> void:
	setup_targets.clear()
	var dir: float = float(attack_dir_of(team))
	var try_x: float = PitchModel.opp_try_line_x(Vector2(dir, 0.0))
	var index: int = 0
	for player: RugbyPlayer in team_node(other(team)).players:
		player.global_position = PitchModel.meters_to_px(Vector2(try_x + dir * 4.0, 6.0 + float(index) * 4.0))
		index += 1
	# The kicking team waits in a compact block behind the kicker, kept clear of touch.
	index = 0
	var block_center_y: float = clampf(spot.y, 14.0, 56.0)
	for player: RugbyPlayer in team_node(team).players:
		player.global_position = PitchModel.meters_to_px(Vector2(
			spot.x - dir * (6.0 + float(index / 7) * 4.0),
			block_center_y - 9.0 + float(index % 7) * 3.0
		))
		index += 1
	var kicker: RugbyPlayer = primary_kicker(team)
	kicker.global_position = PitchModel.meters_to_px(spot)
	controller.ball.reset_for_match(kicker.global_position)
	controller.dev_give_ball_to(kicker)
	controller.team_in_possession = team
	# Nobody may catch or pick up a kick at goal (the conceding team waits in-goal).
	controller.set_piece_ball_lock = true

func _start_goal_kick(context: KickContext.Value) -> void:
	var team: String = str(pending["kicking_team"])
	var kicker: RugbyPlayer = primary_kicker(team)
	pending["context"] = context
	cpu_wait_ticks = SimTicks.from_seconds(MatchConstants.CPU_SET_PIECE_DELAY_S)
	if _user_kicks(team):
		# SCR-02: the user MUST kick the conversion with the meter; there is no skip.
		controller.set_controlled_player(kicker)
		controller.is_defending = false
		controller._start_mode_a_aiming(kicker, context)

# CPU goal kicks use the real kick model: aimed at the posts' centre, distance to clear the
# plane, accuracy from kicking/difficulty/distance (SCR-02 "probability from kicking ...").
func _cpu_goal_kick() -> void:
	var team: String = str(pending["kicking_team"])
	var kicker: RugbyPlayer = primary_kicker(team)
	var dir: float = float(attack_dir_of(team))
	var posts: Vector2 = Vector2(PitchModel.opp_try_line_x(Vector2(dir, 0.0)), MatchConstants.GOAL_POST_CENTER_Y_M)
	var origin: Vector2 = kicker.position_m()
	var to_posts: Vector2 = posts - origin
	var angle_deg: float = rad_to_deg(absf(atan2(to_posts.y, absf(to_posts.x))))
	var probability: float = KickModel.cpu_goal_probability(
		float(kicker.player_definition.kicking), to_posts.length(), angle_deg,
		str(controller.match_payload.get("difficulty", "normal"))
	)
	var roll: float = controller.match_rng.randf()
	var success: bool = roll <= probability
	pending["cpu_goal_probability"] = probability
	pending["cpu_goal_roll"] = roll
	# Aim through the centre on success; just outside an upright on a miss.
	var miss_side: float = 1.0 if controller.match_rng.randf() < 0.5 else -1.0
	var aim_y: float = posts.y if success else posts.y + miss_side * (MatchConstants.GOAL_POST_HALF_SPACING_M + MatchConstants.CPU_GOAL_MISS_WIDE_M)
	var beyond: Vector2 = Vector2(posts.x + dir * 10.0, aim_y)
	var range_m: float = KickModel.max_range_m(float(kicker.player_definition.kicking))
	var target: Vector2 = origin + (beyond - origin).normalized() * minf((beyond - origin).length(), range_m)
	controller.next_kick_exact = true
	if not controller.request_kick(kicker, KickType.Value.PLACE, target, pending["context"]):
		controller.next_kick_exact = false
		push_error("SCR-02: CPU goal kick could not launch")

func _step_goal_kick(_tick: int) -> void:
	var team: String = str(pending.get("kicking_team", "home"))
	if not bool(pending.get("kick_launched", false)):
		if _user_kicks(team):
			return
		cpu_wait_ticks -= 1
		if cpu_wait_ticks == 0:
			_cpu_goal_kick()
		return
	var ball: Ball = controller.ball
	if ball.state == MatchConstants.BALL_STATE_IN_FLIGHT and ball.flight.stage == BallFlight.Stage.FLIGHT:
		return
	if not pending.has("settle_ticks"):
		pending["settle_ticks"] = SimTicks.from_seconds(MatchConstants.KICK_RESULT_SETTLE_S)
	pending["settle_ticks"] = int(pending["settle_ticks"]) - 1
	if int(pending["settle_ticks"]) > 0:
		return
	var result: KickResult = pending.get("result")
	var good: bool = result != null and result.through_posts
	controller._finish_active_kick()
	if sm().state == SM.SHOOTOUT:
		_after_shootout_kick(team, good)
		return
	clock.resume("kick_at_goal")
	if sm().state == SM.KICK_AT_GOAL:
		_after_penalty_goal(team, good)
		return
	if good:
		_add_score(team, Scoreboard.TYPE_CONVERSION)
		banner_requested.emit("CONVERSION!")
	else:
		banner_requested.emit("CONVERSION MISSED")
	_after_score_restart(team)

func _score_drop_goal(team: String) -> void:
	referee.on_score(team)
	_add_score(team, Scoreboard.TYPE_DROP_GOAL)
	banner_requested.emit("DROP GOAL!")
	controller.flow.tackle_system.reset()
	controller.set_piece_ball_lock = true
	pending = {"scoring_team": team}
	timer_ticks = SimTicks.from_seconds(MatchConstants.SCORE_CELEBRATION_S)
	_transition(SM.DROP_GOAL_SCORED)

func _after_score_restart(scoring_team: String) -> void:
	controller.set_piece_ball_lock = false
	if clock.is_extra_time():
		_finish_match("extra_time")
		return
	if clock.expired():
		_end_period()
		return
	# SCR-04/05: the conceding team kicks off.
	_begin_kickoff(other(scoring_team), clock.period)

func _add_score(team: String, score_type: String) -> void:
	var event: Dictionary = scoreboard.add(team, score_type, tick_now())
	score_changed.emit(event)
	_log("%s %s (%d-%d)" % [team, score_type, scoreboard.points("home"), scoreboard.points("away")])

# ---- periods, extra time, shootout (MAT-01..04) ------------------------------------------

func _period_end_state() -> String:
	return SM.HALF_TIME if clock.period == 1 or clock.period == 3 else SM.FULL_TIME

func _end_period() -> void:
	controller._finish_active_kick()
	controller.flow.tackle_system.reset()
	controller.flow.breakdown.reset()
	controller.set_piece_ball_lock = true
	clock.running = false
	timer_ticks = SimTicks.from_seconds(MatchConstants.HALF_TIME_BREAK_S)
	if clock.period == 1 or clock.period == 3:
		_transition(SM.HALF_TIME, "period_%d" % clock.period)
		var payload: Dictionary = {
			"home": scoreboard.points("home"), "away": scoreboard.points("away"), "period": clock.period
		}
		half_time_reached.emit(payload)
		banner_requested.emit("HALF TIME" if clock.period == 1 else "EXTRA TIME BREAK")
		return
	if match_type == "knockout" and scoreboard.is_level():
		if clock.period == 2:
			_transition(SM.FULL_TIME, "extra_time_pending")
			banner_requested.emit("EXTRA TIME")
			return
		_transition(SM.FULL_TIME, "shootout_pending")
		banner_requested.emit("KICK SHOOTOUT")
		return
	_finish_match("regulation" if clock.period <= 2 else "extra_time")

func _after_half_time() -> void:
	# Teams always switch ends at half-time (and at the extra-time break).
	for team: String in ["home", "away"]:
		var dir: int = -attack_dir_of(team)
		controller.attack_dir_by_team[team] = dir
		team_node(team).attack_dir = dir
		for player: RugbyPlayer in team_node(team).players:
			player.attack_dir = dir
	controller.camera.set_attack_dir(Vector2(float(attack_dir_of(user_team() if user_team() != "none" else "home")), 0.0))
	var next_period: int = clock.period + 1
	# KO-02: the team that did not kick off the first half kicks off the second; in extra time
	# the first-half kickers start ET1 (they did not kick off the second half) and alternate.
	var kicking: String = other(first_half_kickoff_team) if next_period % 2 == 0 else first_half_kickoff_team
	_begin_kickoff(kicking, next_period)

func _step_full_time() -> void:
	match sm().sub_state:
		"extra_time_pending":
			_count_down(func() -> void: _begin_kickoff(first_half_kickoff_team, 3))
		"shootout_pending":
			_count_down(func() -> void: _begin_shootout())

func _begin_shootout() -> void:
	clock.running = false
	pending = {"kind": "shootout", "kicking_team": "home", "kick_launched": false}
	_transition(SM.SHOOTOUT, "home_1")
	_setup_shootout_kick()

func _setup_shootout_kick() -> void:
	var team: String = str(pending["kicking_team"])
	_prepare_set_piece()
	var dir: float = float(attack_dir_of(team))
	var spot: Vector2 = Vector2(
		PitchModel.opp_try_line_x(Vector2(dir, 0.0)) - dir * MatchConstants.SHOOTOUT_DISTANCE_M,
		MatchConstants.GOAL_POST_CENTER_Y_M
	)
	pending["spot"] = spot
	pending["kick_launched"] = false
	pending.erase("settle_ticks")
	pending.erase("result")
	_place_goal_kick(team, spot)
	sm().set_sub_state("%s_%d" % [team, (scoreboard.shootout[team] as Array).size() + 1])
	_start_goal_kick(KickContext.Value.PENALTY_GOAL)

func _after_shootout_kick(team: String, scored: bool) -> void:
	scoreboard.record_shootout_kick(team, scored)
	banner_requested.emit("GOAL!" if scored else "MISSED")
	var winner: String = scoreboard.shootout_winner()
	if not winner.is_empty():
		_finish_match("kick_shootout")
		return
	pending["kicking_team"] = other(team)
	_setup_shootout_kick()

func _finish_match(decided: String) -> void:
	decided_by = decided
	clock.running = false
	controller.set_piece_ball_lock = true
	controller._finish_active_kick()
	if sm().state != SM.FULL_TIME:
		_transition(SM.FULL_TIME, "final")
	else:
		sm().set_sub_state("final")
	final_result = build_result()
	banner_requested.emit("FULL TIME")
	full_time_reached.emit(final_result)
	if write_result_file:
		_write_result(final_result)

func winner() -> String:
	if decided_by == "kick_shootout":
		return scoreboard.shootout_winner()
	return scoreboard.leader()

# MatchResult per schema/bridge.schema.json. Player/team stats and squad updates arrive in M7/M8.
func build_result() -> Dictionary:
	var squad_updates: Dictionary = squad.squad_updates(SimTicks.from_seconds(half_length_s * 2.0), injuries.injury_matches)
	var player_stats: Dictionary = stats.player_stats_result(squad_updates)
	return {
		"home": scoreboard.team_result("home"),
		"away": scoreboard.team_result("away"),
		"winner": winner(),
		"decidedBy": decided_by,
		"playerStats": player_stats,
		"teamStats": stats.team_stats_result(player_stats),
		"squadUpdates": squad_updates
	}

func _write_result(result: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(RESULT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "\t"))
		file.close()
	print("DEV-07 FULL TIME: home %d - %d away | winner %s | decided by %s" % [
		scoreboard.points("home"), scoreboard.points("away"), str(result["winner"]), decided_by
	])

# ---- dev cheats (DEV-04) -------------------------------------------------------------------

func cheat_last_ten_seconds() -> void:
	clock.jump_to_remaining(10.0)

func cheat_skip_to_period_end() -> void:
	clock.jump_to_remaining(0.0)
	if sm().can_transition(_period_end_state()):
		_end_period()

func scoreboard_text() -> String:
	var home_name: String = controller.match_definition.home.team_name if controller.match_definition != null else "HOME"
	var away_name: String = controller.match_definition.away.team_name if controller.match_definition != null else "AWAY"
	var text: String = "%s %d - %d %s   %s" % [
		home_name, scoreboard.points("home"), scoreboard.points("away"), away_name, clock.display_text()
	]
	if sm().state == SM.SHOOTOUT or decided_by == "kick_shootout":
		text += "   shootout %d-%d" % [scoreboard.shootout_goals("home"), scoreboard.shootout_goals("away")]
	return text

func debug_text() -> String:
	return "Flow %s / %s | clock %s paused=%s | last touch %s | %s\n%s\nSquad subs H %d A %d | on field H %d A %d | injuries %d | P/Esc subs menu%s" % [
		sm().state, sm().sub_state, clock.display_text(), str(clock.is_paused()), last_touch_team, last_event,
		ai.debug_text() if ai.enabled else "AI off",
		int(squad.subs_used["home"]), int(squad.subs_used["away"]), squad.on_field_count("home"), squad.on_field_count("away"),
		injuries.events.size(), " (open)" if sub_menu_open else ""
	]
