class_name BreakdownModel
extends RefCounted

# BRK-03/04/05/07 pure tick model. Counts are fed in each fixed tick; nothing here touches the scene.

enum Event { NONE, TURNOVER, TIMEOUT }

var bp_m: Vector2 = Vector2.ZERO
var ball_m: Vector2 = Vector2.ZERO
var attacking_team: String = ""
var defending_team: String = ""
var attack_dir: int = 1
var elapsed_ticks: int = 0
var turnover_hold_ticks: int = 0
var no_participant_ticks: int = 0
var n_att: int = 0
var n_def: int = 0
var block_recovery_when_outnumbered: bool = MatchConstants.BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED
var resolved: bool = false

static func turnover_hold_ticks_required() -> int:
	return SimTicks.from_seconds(MatchConstants.TURNOVER_HOLD_S)

static func min_ticks() -> int:
	return SimTicks.from_seconds(MatchConstants.BRK_MIN_S)

static func timeout_ticks() -> int:
	return SimTicks.from_seconds(MatchConstants.BRK_TIMEOUT_S)

func start(
	breakdown_point_m: Vector2,
	ball_point_m: Vector2,
	attacking: String,
	defending: String,
	direction: int
) -> void:
	bp_m = breakdown_point_m
	ball_m = ball_point_m
	attacking_team = attacking
	defending_team = defending
	attack_dir = direction
	elapsed_ticks = 0
	turnover_hold_ticks = 0
	no_participant_ticks = 0
	n_att = 0
	n_def = 0
	resolved = false

func is_outnumbered() -> bool:
	return n_def > n_att

# One fixed tick. BRK-04: the hold timer grows only while N_def > N_att and resets to 0 the
# instant N_def <= N_att; the turnover fires on the tick the hold reaches 90 ticks (1.5 s).
func step(attackers_bound: int, defenders_bound: int) -> Event:
	if resolved:
		return Event.NONE
	n_att = attackers_bound
	n_def = defenders_bound
	elapsed_ticks += 1
	if n_def > n_att:
		turnover_hold_ticks += 1
	else:
		turnover_hold_ticks = 0
	if n_att == 0 and n_def == 0:
		no_participant_ticks += 1
	else:
		no_participant_ticks = 0
	if turnover_hold_ticks >= turnover_hold_ticks_required():
		return Event.TURNOVER
	if no_participant_ticks >= timeout_ticks():
		return Event.TIMEOUT
	return Event.NONE

# BRK-05: recovery is possible after BRK_MIN_S; with the flag on it is also blocked while outnumbered.
func pickup_allowed() -> bool:
	if resolved or elapsed_ticks < min_ticks():
		return false
	if block_recovery_when_outnumbered and is_outnumbered():
		return false
	return true

func turnover_progress() -> float:
	return clampf(float(turnover_hold_ticks) / float(turnover_hold_ticks_required()), 0.0, 1.0)
