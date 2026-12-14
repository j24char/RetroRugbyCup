class_name PlayerStates
extends RefCounted

# Standing locomotion states (M2/M3).
const IDLE: String = "idle"
const RUNNING: String = "running"
const CARRYING: String = MatchConstants.BALL_CARRYING_STATE
# M4 action and ground states (TKL-03/04/10, BRK-02, REC-03).
const TACKLING: String = "tackling"
const STUMBLING: String = "stumbling"
const GROUNDED_TACKLED: String = "grounded_tackled"
const GROUNDED_TACKLER: String = "grounded_tackler"
const GROUNDED_ROLLED: String = "grounded_rolled"
const RUCK_BOUND: String = "ruck_bound"
const GETTING_UP: String = "getting_up"
# M7 INJ-04: a Match Injury; the player stays down, out of play, until substituted.
const INJURED_DOWN: String = "injured_down"

const ALL: Array[String] = [
	IDLE, RUNNING, CARRYING, TACKLING, STUMBLING,
	GROUNDED_TACKLED, GROUNDED_TACKLER, GROUNDED_ROLLED, RUCK_BOUND, GETTING_UP, INJURED_DOWN
]

static func is_grounded(state: String) -> bool:
	return state == GROUNDED_TACKLED or state == GROUNDED_TACKLER or state == GROUNDED_ROLLED

static func is_bound(state: String) -> bool:
	return state == RUCK_BOUND

static func is_standing(state: String) -> bool:
	return state == IDLE or state == RUNNING or state == CARRYING

static func is_locomotion(state: String) -> bool:
	return state == IDLE or state == RUNNING

# Grounded and bound players cannot move, tackle, pass, kick, or pick up (TKL-04, BRK-02).
static func can_move(state: String) -> bool:
	return is_standing(state) or state == STUMBLING

static func can_tackle(state: String) -> bool:
	return is_standing(state)

static func can_handle_ball(state: String) -> bool:
	return is_standing(state)
