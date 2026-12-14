class_name StatsTracker
extends RefCounted

# M8 (PRD 12, STA-01..03): per-player and per-team match statistics.
# STA-01: counts come from game events (scores, kicks, passes, tackles, rucks, whistles,
# set pieces). The only per-tick work is O(1) bookkeeping: who carries the ball, which team
# has it and where it is (for possession / territory time); the line-break check looks at the
# opposition every LINE_BREAK_CHECK_TICKS while someone carries.
# Player stats are keyed by player id (PlayerDefinition.id), so a substitute starts his own
# line; MatchResult.playerStats lists every player in both squads.

signal stats_updated(payload: Dictionary)

const PLAYER_KEYS: Array[String] = [
	"tries", "tryAssists", "conversionsMade", "conversionsAttempted", "penaltyGoalsMade",
	"penaltyGoalsAttempted", "dropGoals", "metersGained", "carries", "passesCompleted",
	"tacklesMade", "tacklesMissed", "lineBreaks", "turnoversWon", "penaltiesConceded",
	"minutesPlayed"
]

var controller: MatchController
var flow: MatchFlow
var enabled: bool = false
var players: Dictionary = {}          # id -> {stat: value}
var live_ticks: int = 0
var possession_ticks: Dictionary = {"home": 0, "away": 0}
var territory_ticks: Dictionary = {"home": 0, "away": 0}
var rucks: Dictionary = {"home": 0, "away": 0}
var rucks_retained: Dictionary = {"home": 0, "away": 0}
# The current carry: {"player", "team", "start_x", "last_x", "start_m", "last_m", "defender_ahead", "broke"}.
var carry: Dictionary = {}
# The last completed pass of the team in possession: {"passer_id", "team", "tick"}.
var last_pass: Dictionary = {}
var pending_passer: RugbyPlayer
var events: Array[Dictionary] = []
var _since_update: int = 0
var _since_line_check: int = 0

func configure(match_controller: MatchController, match_flow: MatchFlow) -> void:
	controller = match_controller
	flow = match_flow
	flow.score_changed.connect(_on_score)
	controller.kick_resolved.connect(_on_kick_resolved)
	controller.pass_launched.connect(func(passer: RugbyPlayer, _origin: Vector2, _target: Vector2) -> void: pending_passer = passer)
	controller.pass_status_changed.connect(_on_pass_status)
	controller.flow.tackle_system.tackle_made.connect(func(payload: Dictionary) -> void: _add_by_node(str(payload.get("tackler_id", "")), "tacklesMade", 1.0))
	controller.flow.tackle_system.tackle_missed.connect(func(payload: Dictionary) -> void: _add_by_node(str(payload.get("tackler_id", "")), "tacklesMissed", 1.0))
	controller.flow.breakdown.ruck_resolved.connect(_on_ruck_resolved)
	controller.flow.breakdown.turnover_won.connect(_on_turnover)
	flow.referee.whistle_blown.connect(_on_whistle)

func start() -> void:
	enabled = true
	players.clear()
	live_ticks = 0
	possession_ticks = {"home": 0, "away": 0}
	territory_ticks = {"home": 0, "away": 0}
	rucks = {"home": 0, "away": 0}
	rucks_retained = {"home": 0, "away": 0}
	carry.clear()
	last_pass.clear()
	pending_passer = null
	events.clear()
	_since_update = 0
	_since_line_check = 0

func stop() -> void:
	_end_carry()
	enabled = false

static func empty_player_stats() -> Dictionary:
	var stats: Dictionary = {}
	for key: String in PLAYER_KEYS:
		stats[key] = 0.0 if key == "metersGained" or key == "minutesPlayed" else 0
	return stats

func player_stats(identifier: String) -> Dictionary:
	if not players.has(identifier):
		players[identifier] = empty_player_stats()
	return players[identifier]

func _add(player: RugbyPlayer, key: String, amount: float) -> void:
	if not enabled or player == null or not is_instance_valid(player):
		return
	var stats: Dictionary = player_stats(player.player_definition.id)
	if key == "metersGained":
		stats[key] = float(stats[key]) + amount
	else:
		stats[key] = int(stats[key]) + int(amount)
	events.append({"tick": controller.simulation_tick, "player": player.player_definition.id, "team": player.team_side, "stat": key, "amount": amount})

func _add_by_node(node_name: String, key: String, amount: float) -> void:
	_add(_player_by_node(node_name), key, amount)

func _player_by_node(node_name: String) -> RugbyPlayer:
	for player: RugbyPlayer in controller.players:
		if str(player.name) == node_name:
			return player
	return null

# ---- per tick (O(1) bookkeeping; STA-01) ---------------------------------------------------

func step(_tick: int) -> void:
	if not enabled:
		return
	var machine: MatchStateMachine = controller.flow.state_machine
	var ball: Ball = controller.ball
	var carrier: RugbyPlayer = ball.carrier if ball.state == MatchConstants.BALL_STATE_CARRIED else null
	if not machine.is_live_play():
		carrier = null if machine.state != MatchStateMachine.TRY_SCORED else carrier
	_track_carry(carrier)
	if not machine.is_live_play():
		return
	live_ticks += 1
	var team: String = _team_in_possession(carrier)
	if not team.is_empty():
		possession_ticks[team] = int(possession_ticks[team]) + 1
	var ball_x: float = PitchModel.px_to_m(controller.ball_position).x
	for side: String in ["home", "away"]:
		var dir: float = float(flow.attack_dir_of(side))
		if (ball_x - MatchConstants.HALFWAY_LINE_M) * dir > 0.0:
			territory_ticks[side] = int(territory_ticks[side]) + 1
	_since_update += 1
	if _since_update >= SimTicks.from_seconds(MatchConstants.STATS_UPDATE_INTERVAL_S):
		_since_update = 0
		stats_updated.emit(live_summary())

func _team_in_possession(carrier: RugbyPlayer) -> String:
	if carrier != null:
		return carrier.team_side
	var breakdown: BreakdownSystem = controller.flow.breakdown
	if breakdown.active:
		return breakdown.attacking_team()
	var possession: String = controller.team_in_possession
	return possession if possession == "home" or possession == "away" else ""

func _track_carry(carrier: RugbyPlayer) -> void:
	var current: RugbyPlayer = carry.get("player")
	if carrier != current:
		_end_carry()
		if carrier != null:
			var at: Vector2 = carrier.position_m()
			carry = {"player": carrier, "team": carrier.team_side, "start_m": at, "last_m": at, "defender_ahead": false, "broke": false}
			if not last_pass.is_empty() and str(last_pass["team"]) != carrier.team_side:
				last_pass.clear()
			_since_line_check = MatchConstants.LINE_BREAK_CHECK_TICKS
		return
	if carrier == null:
		return
	carry["last_m"] = carrier.position_m()
	_since_line_check += 1
	if _since_line_check >= MatchConstants.LINE_BREAK_CHECK_TICKS:
		_since_line_check = 0
		_check_line_break(carrier)

func _end_carry() -> void:
	var contribution: Dictionary = _carry_contribution()
	if not contribution.is_empty():
		var player: RugbyPlayer = carry["player"]
		if absf(float(contribution["meters"])) > 0.001:
			_add(player, "metersGained", float(contribution["meters"]))
		if int(contribution["carries"]) > 0:
			_add(player, "carries", 1.0)
	carry.clear()

# Meters gained (net, toward the opposition try line) and whether it is a carry (>= 1 m).
func _carry_contribution() -> Dictionary:
	if carry.is_empty() or not is_instance_valid(carry["player"]):
		return {}
	var player: RugbyPlayer = carry["player"]
	var start_m: Vector2 = carry["start_m"]
	var last_m: Vector2 = carry["last_m"]
	var dir: float = float(flow.attack_dir_of(str(carry["team"])))
	return {
		"id": player.player_definition.id,
		"meters": (last_m.x - start_m.x) * dir,
		"carries": 1 if start_m.distance_to(last_m) >= MatchConstants.CARRY_MIN_M else 0
	}

# Line break [ASSUMPTION]: during a carry, an opponent stood ahead of the carrier (toward the
# try line) within LINE_BREAK_M, and later none does: the carrier has passed the defensive line.
func _check_line_break(carrier: RugbyPlayer) -> void:
	if bool(carry.get("broke", false)):
		return
	var dir: float = float(flow.attack_dir_of(carrier.team_side))
	var at: Vector2 = carrier.position_m()
	var ahead: bool = false
	for opponent: RugbyPlayer in (controller.away_team if carrier.team_side == "home" else controller.home_team).players:
		if opponent.off_field or opponent.is_injured or not opponent.is_standing_unbound():
			continue
		var offset: Vector2 = opponent.position_m() - at
		if offset.x * dir > 0.0 and offset.length() <= MatchConstants.LINE_BREAK_M:
			ahead = true
			break
	if ahead:
		carry["defender_ahead"] = true
	elif bool(carry["defender_ahead"]):
		carry["broke"] = true
		_add(carrier, "lineBreaks", 1.0)

# ---- events --------------------------------------------------------------------------------

func _on_score(event: Dictionary) -> void:
	if not enabled:
		return
	var team: String = str(event.get("team", ""))
	match str(event.get("type", "")):
		Scoreboard.TYPE_TRY:
			var scorer: RugbyPlayer = flow.pending.get("carrier")
			if scorer == null:
				return
			_add(scorer, "tries", 1.0)
			if not last_pass.is_empty() and str(last_pass["team"]) == team and str(last_pass["passer_id"]) != scorer.player_definition.id:
				if controller.simulation_tick - int(last_pass["tick"]) <= SimTicks.from_seconds(MatchConstants.ASSIST_WINDOW_S):
					var assist: Dictionary = player_stats(str(last_pass["passer_id"]))
					assist["tryAssists"] = int(assist["tryAssists"]) + 1
					events.append({"tick": controller.simulation_tick, "player": str(last_pass["passer_id"]), "team": team, "stat": "tryAssists", "amount": 1.0})
			last_pass.clear()
		Scoreboard.TYPE_CONVERSION:
			_add(_last_kicker(), "conversionsMade", 1.0)
		Scoreboard.TYPE_PENALTY_GOAL:
			_add(_last_kicker(), "penaltyGoalsMade", 1.0)
		Scoreboard.TYPE_DROP_GOAL:
			_add(_last_kicker(), "dropGoals", 1.0)

func _last_kicker() -> RugbyPlayer:
	var result: KickResult = controller.kick_last_result
	return result.kicker if result != null else null

func _on_kick_resolved(result: KickResult) -> void:
	if not enabled or result == null or controller.flow.state_machine.state == MatchStateMachine.SHOOTOUT:
		return
	match result.context:
		KickContext.Value.CONVERSION:
			_add(result.kicker, "conversionsAttempted", 1.0)
		KickContext.Value.PENALTY_GOAL:
			_add(result.kicker, "penaltyGoalsAttempted", 1.0)

func _on_pass_status(status: Dictionary) -> void:
	if not enabled:
		return
	match str(status.get("state", "")):
		"caught":
			var receiver: RugbyPlayer = status.get("receiver")
			if pending_passer != null and is_instance_valid(pending_passer) and receiver != null and receiver.team_side == pending_passer.team_side:
				_add(pending_passer, "passesCompleted", 1.0)
				last_pass = {"passer_id": pending_passer.player_definition.id, "team": pending_passer.team_side, "tick": controller.simulation_tick}
			pending_passer = null
		"intercepted":
			_add(status.get("interceptor"), "turnoversWon", 1.0)
			last_pass.clear()
			pending_passer = null

func _on_ruck_resolved(attacking_team: String, retained: bool) -> void:
	if not enabled or not rucks.has(attacking_team):
		return
	rucks[attacking_team] = int(rucks[attacking_team]) + 1
	if retained:
		rucks_retained[attacking_team] = int(rucks_retained[attacking_team]) + 1

func _on_turnover(_team: String) -> void:
	_add_by_node(str(controller.flow.breakdown.last_resolution.get("picker_id", "")), "turnoversWon", 1.0)

func _on_whistle(award: Dictionary) -> void:
	if str(award.get("award", "")) == RefereeModel.AWARD_PENALTY:
		_add_by_node(str(award.get("offender", "")), "penaltiesConceded", 1.0)

# ---- results -------------------------------------------------------------------------------

func _percent(part: float, whole: float) -> float:
	return snappedf(100.0 * part / whole, 0.1) if whole > 0.0 else 0.0

func live_summary() -> Dictionary:
	var live: float = float(live_ticks)
	return {
		"possession": {"home": _percent(float(possession_ticks["home"]), live), "away": _percent(float(possession_ticks["away"]), live)},
		"territory": {"home": _percent(float(territory_ticks["home"]), live), "away": _percent(float(territory_ticks["away"]), live)}
	}

# STA-02: every player in both squads (PlayerMatchStats), with minutes from the squad.
func player_stats_result(squad_updates: Dictionary) -> Dictionary:
	# A carry still in progress counts as if it ended now (without ending it).
	var open_carry: Dictionary = _carry_contribution()
	var result: Dictionary = {}
	for team: String in ["home", "away"]:
		var definition: TeamDefinition = flow.squad.team_definition(team)
		if definition == null:
			continue
		var everyone: Array[PlayerDefinition] = []
		everyone.append_array(definition.starters)
		everyone.append_array(definition.bench)
		for player_definition: PlayerDefinition in everyone:
			var stats: Dictionary = player_stats(player_definition.id).duplicate()
			if str(open_carry.get("id", "")) == player_definition.id:
				stats["metersGained"] = float(stats["metersGained"]) + float(open_carry["meters"])
				stats["carries"] = int(stats["carries"]) + int(open_carry["carries"])
			stats["metersGained"] = snappedf(float(stats["metersGained"]), 0.1)
			stats["minutesPlayed"] = float(squad_updates.get(player_definition.id, {}).get("minutes", 0.0))
			result[player_definition.id] = stats
	return result

func team_stats_result(player_result: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var summary: Dictionary = live_summary()
	for team: String in ["home", "away"]:
		var definition: TeamDefinition = flow.squad.team_definition(team)
		var meters: float = 0.0
		var made: int = 0
		var missed: int = 0
		if definition != null:
			var everyone: Array[PlayerDefinition] = []
			everyone.append_array(definition.starters)
			everyone.append_array(definition.bench)
			for player_definition: PlayerDefinition in everyone:
				var stats: Dictionary = player_result.get(player_definition.id, {})
				meters += float(stats.get("metersGained", 0.0))
				made += int(stats.get("tacklesMade", 0))
				missed += int(stats.get("tacklesMissed", 0))
		var set_pieces: Dictionary = flow.set_piece_stats.get(team, {})
		result[team] = {
			"finalScore": flow.scoreboard.points(team),
			"possessionPercent": float(summary["possession"][team]),
			"territoryPercent": float(summary["territory"][team]),
			"totalMetersGained": snappedf(meters, 0.1),
			"tries": int(flow.scoreboard.teams[team]["tries"]),
			"tacklesMade": made,
			"tackleSuccessPercent": _percent(float(made), float(made + missed)),
			"ruckRetentionPercent": _percent(float(rucks_retained[team]), float(rucks[team])),
			"penaltiesConceded": int(flow.referee.penalties_conceded.get(team, 0)),
			"scrumsWon": int(set_pieces.get("scrumsWon", 0)),
			"scrumsLost": int(set_pieces.get("scrumsLost", 0)),
			"lineoutsWon": int(set_pieces.get("lineoutsWon", 0)),
			"lineoutsLost": int(set_pieces.get("lineoutsLost", 0))
		}
	return result
