class_name RefereeManager
extends RefCounted

# M6 RefereeManager (PRD 7.12, INF-01..12): watches live play, reports infractions, plays
# advantage (INF-10) and blows the whistle. MatchFlow turns a whistle into the penalty, free
# kick or scrum. It only runs inside a real match (MatchFlow.enabled), so the M3/M4 dev modes
# and their fixtures are unchanged. It rolls its own seeded RNG so that enabling it never
# shifts the match RNG sequence the earlier systems depend on.

signal infraction_detected(info: Dictionary)
signal advantage_started(info: Dictionary)
signal advantage_over(info: Dictionary)
signal whistle_blown(award: Dictionary)
signal mark_requested(player: RugbyPlayer)

const RNG_SEED_OFFSET: int = 7919

var controller: MatchController
var enabled: bool = false
var rng: MatchRng = MatchRng.new()
var _rng_source: RandomNumberGenerator = RandomNumberGenerator.new()
var difficulty: String = "normal"

# PRD 7.12 "last played" reference.
var last_play_team: String = ""
var last_play_x: float = MatchConstants.HALFWAY_LINE_M

# INF-10 advantage: {} or {infraction, award, offending, team, mark, start_tick, expires_tick, ...}
var advantage: Dictionary = {}
# INF-01 per-breakdown tracking: player -> was onside at its team's ruck line.
var ruck_onside: Dictionary = {}
var ruck_lines: Dictionary = {}
var ruck_reported: bool = false
var roll_away_reported: bool = false
# INF-02 kick chase: {} or {kicking_team, attack_dir, kicker, offside, onside_runners, receiver,
# receiver_start_m, landing_m}
var chase: Dictionary = {}
# PEN-03 mark window for a user catcher: {} or {player, until_tick}
var mark_window: Dictionary = {}
var pending_cpu_mark: RugbyPlayer
var last_infraction: Dictionary = {}
var last_whistle: Dictionary = {}
var penalties_conceded: Dictionary = {"home": 0, "away": 0}
var infraction_log: Array[Dictionary] = []
# Fixtures may force the next tackle to fumble (INF-05) or never fumble.
var force_fumble: int = -1
# Fixtures may force the CPU mark decision (1 = call, 0 = play on, -1 = roll by difficulty).
var force_cpu_mark: int = -1

func configure(match_controller: MatchController) -> void:
	controller = match_controller
	controller.ball_played.connect(_on_ball_played)
	controller.pass_launched.connect(_on_pass_launched)
	controller.kick_resolved.connect(_on_kick_launched)
	controller.ball_spilled.connect(_on_ball_spilled)
	controller.caught_on_full.connect(_on_caught_on_full)
	controller.flow.breakdown.breakdown_started.connect(_on_breakdown_started)
	controller.flow.breakdown.offside_gate.referee = self
	controller.flow.fumble_resolver = resolve_tackle_fumble

func start(seed_value: int, difficulty_value: String) -> void:
	enabled = true
	difficulty = difficulty_value
	_rng_source.seed = seed_value + RNG_SEED_OFFSET
	rng.configure(_rng_source)
	penalties_conceded = {"home": 0, "away": 0}
	infraction_log.clear()
	last_infraction.clear()
	last_whistle.clear()
	force_fumble = -1
	force_cpu_mark = -1
	reset_play()

func stop() -> void:
	enabled = false
	reset_play()

# Every whistle and set piece starts a fresh phase of play.
func reset_play() -> void:
	advantage.clear()
	chase.clear()
	mark_window.clear()
	pending_cpu_mark = null
	_reset_ruck()

func _reset_ruck() -> void:
	ruck_onside.clear()
	ruck_lines.clear()
	ruck_reported = false
	roll_away_reported = false

func tick_now() -> int:
	return controller.simulation_tick

func other(team: String) -> String:
	return "away" if team == "home" else "home"

func attack_dir_of(team: String) -> int:
	return int(controller.attack_dir_by_team.get(team, 1 if team == "home" else -1))

func has_advantage() -> bool:
	return not advantage.is_empty()

# ---- per live tick ------------------------------------------------------------------------

func step(tick: int) -> void:
	if not enabled:
		return
	var carrier: RugbyPlayer = controller.ball.carrier if controller.ball.state == MatchConstants.BALL_STATE_CARRIED else null
	if carrier != null:
		last_play_team = carrier.team_side
		last_play_x = carrier.position_m().x
	if not mark_window.is_empty() and (tick > int(mark_window["until_tick"]) or controller.ball.carrier != mark_window["player"]):
		mark_window.clear()
	var breakdown: BreakdownSystem = controller.flow.breakdown
	if breakdown.active:
		_check_ruck_offside(breakdown)
		_check_roll_away(breakdown)
	elif not ruck_onside.is_empty() or ruck_reported or roll_away_reported:
		_reset_ruck()
	if not chase.is_empty():
		_step_chase(carrier)
	if not advantage.is_empty():
		_step_advantage(tick, carrier)

# ---- infractions --------------------------------------------------------------------------

func report(infraction: String, offending_team: String, mark_m: Vector2, offender_name: String = "") -> void:
	if not enabled:
		return
	var award: String = RefereeModel.award_for(infraction)
	var info: Dictionary = {
		"infraction": infraction,
		"award": award,
		"offending": offending_team,
		"team": other(offending_team),
		"mark": RefereeModel.penalty_mark(mark_m) if award == RefereeModel.AWARD_PENALTY else RefereeModel.scrum_mark(mark_m),
		"offender": offender_name,
		"tick": tick_now()
	}
	last_infraction = info
	infraction_log.append(info)
	infraction_detected.emit(info)
	if advantage.is_empty():
		_start_advantage(info)
		return
	if offending_team != str(advantage["offending"]):
		# The non-offending team infringed while playing advantage: back to the first offence.
		_whistle("non-offending team infringed during advantage")
		return
	if award == RefereeModel.AWARD_PENALTY and str(advantage["award"]) == RefereeModel.AWARD_SCRUM:
		# A penalty offence by the same team supersedes a scrum offence; advantage restarts.
		_start_advantage(info)

func _start_advantage(info: Dictionary) -> void:
	advantage = info.duplicate()
	advantage["start_tick"] = tick_now()
	advantage["expires_tick"] = tick_now() + SimTicks.from_seconds(MatchConstants.ADVANTAGE_S)
	advantage_started.emit(advantage.duplicate())

func _step_advantage(tick: int, carrier: RugbyPlayer) -> void:
	var team: String = str(advantage["team"])
	var mark: Vector2 = advantage["mark"]
	if carrier != null:
		if carrier.team_side == str(advantage["offending"]):
			_whistle("possession lost")
			return
		if RefereeModel.advantage_gained(mark.x, carrier.position_m().x, attack_dir_of(team)):
			end_advantage("territory gained")
			return
	if tick >= int(advantage["expires_tick"]):
		_whistle("no advantage gained")

func end_advantage(reason: String) -> void:
	if advantage.is_empty():
		return
	var info: Dictionary = advantage.duplicate()
	info["reason"] = reason
	advantage.clear()
	advantage_over.emit(info)

# A try, drop goal or penalty goal by the non-offending team ends advantage (INF-10 "scores").
func on_score(team: String) -> void:
	if not advantage.is_empty() and team == str(advantage["team"]):
		end_advantage("scored")
	reset_play()

# Called by MatchFlow at a dead-ball event while advantage is being played. Returns true when the
# referee whistles for the original infraction instead (MatchFlow must not award the event).
func resolve_dead_ball(kind: String, kicked_by: String, exit_m: Vector2) -> bool:
	if advantage.is_empty():
		return false
	var team: String = str(advantage["team"])
	if kind == "touch" and kicked_by == team and RefereeModel.advantage_gained(Vector2(advantage["mark"]).x, exit_m.x, attack_dir_of(team)):
		end_advantage("kicked to touch beyond the mark")
		return false
	_whistle("ball dead (%s)" % kind)
	return true

func _whistle(reason: String) -> void:
	if advantage.is_empty():
		return
	var award: Dictionary = advantage.duplicate()
	award["reason"] = reason
	advantage.clear()
	chase.clear()
	mark_window.clear()
	if str(award["award"]) == RefereeModel.AWARD_PENALTY:
		penalties_conceded[str(award["offending"])] = int(penalties_conceded[str(award["offending"])]) + 1
	last_whistle = award
	whistle_blown.emit(award)

# ---- event hooks ---------------------------------------------------------------------------

func _on_ball_played(player: RugbyPlayer) -> void:
	if not enabled:
		return
	if not chase.is_empty():
		var kicking_team: String = str(chase["kicking_team"])
		if player.team_side != kicking_team:
			if chase["receiver"] == null:
				chase["receiver"] = player
				chase["receiver_start_m"] = player.position_m()
		elif (chase["offside"] as Array).has(player):
			# INF-02: touching the ball while in an offside position.
			var position: Vector2 = player.position_m()
			chase.clear()
			report(RefereeModel.INF_KICK_CHASE_OFFSIDE, player.team_side, position, str(player.name))
		else:
			chase.clear()
	last_play_team = player.team_side
	last_play_x = player.position_m().x

func _on_pass_launched(passer: RugbyPlayer, origin_px: Vector2, target_px: Vector2) -> void:
	if not enabled:
		return
	last_play_team = passer.team_side
	last_play_x = PitchModel.px_to_m(origin_px).x
	if not chase.is_empty() and passer == chase["receiver"]:
		chase.clear()
	if RefereeModel.is_forward_pass(origin_px, target_px, passer.attack_dir):
		report(RefereeModel.INF_FORWARD_PASS, passer.team_side, PitchModel.px_to_m(origin_px), str(passer.name))

func _on_kick_launched(result: KickResult) -> void:
	if not enabled or result == null or result.kicker == null:
		return
	var kicker: RugbyPlayer = result.kicker
	last_play_team = kicker.team_side
	last_play_x = result.origin_m.x
	if not advantage.is_empty() and kicker.team_side == str(advantage["team"]):
		if RefereeModel.advantage_gained(Vector2(advantage["mark"]).x, result.landing_point_m.x, attack_dir_of(kicker.team_side)):
			end_advantage("kicked beyond the mark")
	if result.context == KickContext.Value.OPEN_PLAY or result.context == KickContext.Value.DROP_GOAL:
		start_chase(kicker, result.landing_point_m)

# INF-02: who was ahead of the kicker when the ball was kicked.
func start_chase(kicker: RugbyPlayer, landing_m: Vector2) -> void:
	var team: String = kicker.team_side
	var dir: int = kicker.attack_dir
	var offside: Array[RugbyPlayer] = []
	var onside: Array[RugbyPlayer] = []
	for player: RugbyPlayer in controller.players:
		if player.team_side != team or player == kicker:
			continue
		if RefereeModel.in_offside_position(team, player.position_m().x, dir, team, kicker.position_m().x):
			offside.append(player)
		else:
			onside.append(player)
	chase = {
		"kicking_team": team,
		"attack_dir": dir,
		"kicker": kicker,
		"offside": offside,
		"onside_runners": onside,
		"receiver": null,
		"receiver_start_m": Vector2.ZERO,
		"landing_m": landing_m
	}
	if offside.is_empty():
		chase.clear()

func _step_chase(carrier: RugbyPlayer) -> void:
	var dir: int = int(chase["attack_dir"])
	var receiver: RugbyPlayer = chase["receiver"]
	if receiver != null and carrier == receiver:
		if receiver.position_m().distance_to(Vector2(chase["receiver_start_m"])) >= MatchConstants.KICK_CHASE_RECEIVER_CARRY_M:
			chase.clear()
			return
	var offside: Array = chase["offside"]
	var runners: Array[RugbyPlayer] = [chase["kicker"]]
	for runner: RugbyPlayer in chase["onside_runners"]:
		runners.append(runner)
	var still_offside: Array[RugbyPlayer] = []
	for player: RugbyPlayer in offside:
		var put_onside: bool = false
		for runner: RugbyPlayer in runners:
			if not runner.is_down_or_bound() and RefereeModel.put_onside_by_runner(player.position_m().x, runner.position_m().x, dir):
				put_onside = true
				break
		if not put_onside:
			still_offside.append(player)
	chase["offside"] = still_offside
	if still_offside.is_empty():
		chase.clear()
		return
	# Grace while the ball is in the air: the 10 m zone applies once the ball lands or is played.
	var ball_flying: bool = controller.ball.state == MatchConstants.BALL_STATE_IN_FLIGHT and controller.ball.flight.stage == BallFlight.Stage.FLIGHT
	if receiver == null and ball_flying:
		return
	var reference: Vector2 = receiver.position_m() if receiver != null else Vector2(chase["landing_m"])
	for player: RugbyPlayer in still_offside:
		if player.position_m().distance_to(reference) <= MatchConstants.KICK_CHASE_RADIUS_M:
			var position: Vector2 = player.position_m()
			chase.clear()
			report(RefereeModel.INF_KICK_CHASE_OFFSIDE, player.team_side, position, str(player.name))
			return

func _on_ball_spilled(direction: String, team: String) -> void:
	if not enabled:
		return
	if direction == "forward":
		report(RefereeModel.INF_KNOCK_ON, team, PitchModel.px_to_m(controller.ball.global_position))

# PEN-03: a clean catch on the full of an opponent's kick inside the catcher's own 22.
func _on_caught_on_full(player: RugbyPlayer, inside_own_22: bool) -> void:
	# No mark from a kickoff or drop-out restart: only open-play kicks (and kicks for touch).
	if not enabled or not inside_own_22 or controller.match_flow.sm().state != MatchStateMachine.OPEN_PLAY:
		return
	chase.clear()
	if player.team_side == controller.user_team and controller.flow.user_control_enabled and not controller.match_flow.auto_kick_user_set_pieces:
		mark_window = {"player": player, "until_tick": tick_now() + SimTicks.from_seconds(MatchConstants.MARK_WINDOW_S)}
		return
	var call: bool = rng.randf() < RefereeModel.cpu_mark_probability(difficulty)
	if force_cpu_mark >= 0:
		call = force_cpu_mark == 1
		force_cpu_mark = -1
	if call:
		pending_cpu_mark = player

func mark_available(player: RugbyPlayer) -> bool:
	return (
		enabled
		and not mark_window.is_empty()
		and mark_window["player"] == player
		and controller.ball.carrier == player
		and tick_now() <= int(mark_window["until_tick"])
	)

func call_mark(player: RugbyPlayer) -> bool:
	if not mark_available(player) and pending_cpu_mark != player:
		return false
	mark_window.clear()
	pending_cpu_mark = null
	mark_requested.emit(player)
	return true

# ---- INF-01 ruck offside -----------------------------------------------------------------

func _on_breakdown_started(_bp_m: Vector2) -> void:
	if not enabled:
		return
	_reset_ruck()
	chase.clear()

func team_breakdown_xs(breakdown: BreakdownSystem, team: String) -> Array[float]:
	var xs: Array[float] = []
	for player: RugbyPlayer in breakdown.bound_players:
		if player.team_side == team:
			xs.append(player.position_m().x)
	for grounded: RugbyPlayer in [breakdown.tackled, breakdown.tackler]:
		if grounded != null and grounded.team_side == team:
			xs.append(grounded.position_m().x)
	return xs

func ruck_line_x(breakdown: BreakdownSystem, team: String) -> float:
	return RefereeModel.ruck_offside_line_x(team_breakdown_xs(breakdown, team), attack_dir_of(team), breakdown.model.bp_m.x)

func _is_ruck_exempt(breakdown: BreakdownSystem, player: RugbyPlayer) -> bool:
	return (
		player == breakdown.recoverer
		or player == breakdown.tackled
		or player == breakdown.tackler
		or breakdown.bound_players.has(player)
		or breakdown.contest_players.has(player)
		or not player.is_standing_unbound()
		or player.is_injured
	)

func _check_ruck_offside(breakdown: BreakdownSystem) -> void:
	for team: String in ["home", "away"]:
		ruck_lines[team] = ruck_line_x(breakdown, team)
	if ruck_reported or breakdown.tackled == null:
		return
	# INF-01 (revised after playtesting): players getting back onside after a tackle are never
	# penalised. Only the user-controlled player who makes contact with the tackled player while
	# beyond his team's ruck line concedes the penalty. "Contact" means moving into contact: a
	# player who was already in contact when control switched to him must first step away.
	var player: RugbyPlayer = user_controlled_player()
	if player == null or _is_ruck_exempt(breakdown, player):
		return
	var distance_m: float = player.position_m().distance_to(breakdown.tackled.position_m())
	if distance_m > MatchConstants.RUCK_CONTACT_M:
		ruck_onside[player] = true  # armed: a later contact counts
		return
	if not bool(ruck_onside.get(player, false)):
		return
	var line_x: float = float(ruck_lines[player.team_side])
	if RefereeModel.is_beyond_line(player.position_m().x, line_x, player.attack_dir):
		ruck_reported = true
		report(RefereeModel.INF_RUCK_OFFSIDE, player.team_side, player.position_m(), str(player.name))
	else:
		ruck_onside.erase(player)

# The player the user is steering, if any (CPU players are never penalised for ruck offside).
func user_controlled_player() -> RugbyPlayer:
	if controller.flow == null or not controller.flow.user_control_enabled:
		return null
	var player: RugbyPlayer = controller.controlled_player
	if player == null or player.team_side != controller.user_team:
		return null
	return player

# BRK-02 / INF-01: the user-controlled player joining the breakdown (contact with the tackled
# player's ruck) from the opposition side of his team's ruck line.
func on_join(player: RugbyPlayer, breakdown: BreakdownSystem, position_m: Vector2) -> void:
	if not enabled or ruck_reported or player != user_controlled_player():
		return
	var line_x: float = ruck_line_x(breakdown, player.team_side)
	if RefereeModel.is_beyond_line(position_m.x, line_x, player.attack_dir):
		ruck_reported = true
		report(RefereeModel.INF_RUCK_OFFSIDE, player.team_side, position_m, str(player.name))

# ---- INF-03 not rolling away -------------------------------------------------------------

func _check_roll_away(breakdown: BreakdownSystem) -> void:
	if roll_away_reported or breakdown.tackler == null:
		return
	if breakdown.model.elapsed_ticks < SimTicks.from_seconds(MatchConstants.ROLL_AWAY_S):
		return
	if not breakdown.is_in_ruck_channel(breakdown.tackler) or breakdown.recoverer == null:
		return
	if breakdown.recoverer.position_m().distance_to(breakdown.model.ball_m) > MatchConstants.PICKUP_RADIUS_M:
		return
	roll_away_reported = true
	report(RefereeModel.INF_NOT_ROLLING_AWAY, breakdown.tackler.team_side, breakdown.model.bp_m, str(breakdown.tackler.name))

# ---- INF-05 tackle fumbles ---------------------------------------------------------------

# Returns {"fumbled": bool, "probability", "roll", "direction_m"}; never fumbles when disabled.
func resolve_tackle_fumble(payload: Dictionary) -> Dictionary:
	if not enabled:
		return {"fumbled": false}
	var carrier: RugbyPlayer = payload["carrier"]
	var collision: Dictionary = payload.get("collision", {})
	var probability: float = RefereeModel.tackle_fumble_probability(
		float(collision.get("strength_diff", 0.0)), float(carrier.player_definition.agility)
	)
	var roll: float = rng.randf()
	var spread: float = rng.randf_range(-1.0, 1.0)
	var fumbled: bool = roll < probability
	if force_fumble >= 0:
		fumbled = force_fumble == 1
		force_fumble = -1
	var tackler: RugbyPlayer = payload["tackler"]
	# The ball spills the way the tackler drives the carrier: along the line from the tackler to
	# the carrier when the lunge started (by contact the two bodies overlap).
	var impact: Vector2 = payload.get("drive_direction_m", Vector2.ZERO)
	if impact.is_zero_approx():
		impact = carrier.position_m() - tackler.position_m()
	return {
		"fumbled": fumbled,
		"probability": probability,
		"roll": roll,
		"direction_m": RefereeModel.fumble_spill_direction_m(impact, spread)
	}

# Fixtures: an infraction against the other team at a given mark, whistled at once.
func dev_award(award: String, team: String, mark_m: Vector2) -> void:
	if not enabled:
		return
	advantage.clear()
	var infraction: String = RefereeModel.INF_RUCK_OFFSIDE if award == RefereeModel.AWARD_PENALTY else RefereeModel.INF_KNOCK_ON
	report(infraction, other(team), mark_m, "fixture")
	_whistle("awarded by fixture")

# DEV-04 cheats (F9 / F10): an immediate penalty or scrum to the team in possession at the ball.
func cheat_whistle(award: String) -> void:
	if not enabled or not controller.match_flow.sm().is_live_play():
		return
	var team: String = controller.team_in_possession if not controller.team_in_possession.is_empty() else "home"
	var infraction: String = RefereeModel.INF_RUCK_OFFSIDE if award == RefereeModel.AWARD_PENALTY else RefereeModel.INF_KNOCK_ON
	advantage.clear()
	report(infraction, other(team), PitchModel.px_to_m(controller.ball_position), "cheat")
	_whistle("dev cheat")

# ---- dev overlay --------------------------------------------------------------------------

func debug_text() -> String:
	var lines: Array[String] = []
	lines.append("M6 referee: last play %s x=%.1f | penalties conceded H%d A%d" % [
		last_play_team, last_play_x, int(penalties_conceded["home"]), int(penalties_conceded["away"])
	])
	if not advantage.is_empty():
		lines.append("ADVANTAGE %s to %s (mark %.1f, %.1f) %.1f s left" % [
			str(advantage["infraction"]), str(advantage["team"]), Vector2(advantage["mark"]).x, Vector2(advantage["mark"]).y,
			SimTicks.to_seconds(maxi(int(advantage["expires_tick"]) - tick_now(), 0))
		])
	if not chase.is_empty():
		lines.append("Kick chase: %d offside, receiver %s" % [(chase["offside"] as Array).size(), str((chase["receiver"] as RugbyPlayer).name) if chase["receiver"] != null else "-"])
	if not ruck_lines.is_empty():
		lines.append("Ruck lines home %.1f away %.1f" % [float(ruck_lines["home"]), float(ruck_lines["away"])])
	if not last_infraction.is_empty():
		lines.append("Last infraction: %s by %s (%s)" % [str(last_infraction["infraction"]), str(last_infraction["offending"]), str(last_infraction["offender"])])
	return "\n".join(lines)
