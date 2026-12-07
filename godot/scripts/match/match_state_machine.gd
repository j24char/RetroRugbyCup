class_name MatchStateMachine
extends RefCounted

# PRD 7.3 master state machine. M4 added OPEN_PLAY <-> TACKLE_RESOLUTION -> BREAKDOWN;
# M5 adds kickoffs, restarts, scoring, periods, and the shootout. M6 will add the
# penalty/mark/advantage/scrum states by extending TRANSITIONS (SCRUM_SETUP is an M5 stub).

signal state_changed(previous: String, current: String, sub_state: String)
signal transition_rejected(from_state: String, to_state: String)

const BOOT: String = "BOOT"
const PRE_KICKOFF_SETUP: String = "PRE_KICKOFF_SETUP"
const KICKOFF_IN_FLIGHT: String = "KICKOFF_IN_FLIGHT"
const OPEN_PLAY: String = "OPEN_PLAY"
const TACKLE_RESOLUTION: String = "TACKLE_RESOLUTION"
const BREAKDOWN: String = "BREAKDOWN"
const BALL_IN_TOUCH: String = "BALL_IN_TOUCH"
const LINEOUT_SETUP: String = "LINEOUT_SETUP"
const LINEOUT_IN_FLIGHT: String = "LINEOUT_IN_FLIGHT"
const TRY_SCORED: String = "TRY_SCORED"
const CONVERSION: String = "CONVERSION"
const DROP_GOAL_SCORED: String = "DROP_GOAL_SCORED"
const DROP_OUT_SETUP: String = "DROP_OUT_SETUP"
const SCRUM_SETUP: String = "SCRUM_SETUP"
const HALF_TIME: String = "HALF_TIME"
const FULL_TIME: String = "FULL_TIME"
const SHOOTOUT: String = "SHOOTOUT"

const ALL_STATES: Array[String] = [
	BOOT, PRE_KICKOFF_SETUP, KICKOFF_IN_FLIGHT, OPEN_PLAY, TACKLE_RESOLUTION, BREAKDOWN,
	BALL_IN_TOUCH, LINEOUT_SETUP, LINEOUT_IN_FLIGHT, TRY_SCORED, CONVERSION, DROP_GOAL_SCORED,
	DROP_OUT_SETUP, SCRUM_SETUP, HALF_TIME, FULL_TIME, SHOOTOUT
]

# Live states from which a period may end once the clock has passed 0 (MAT-03), either at the
# next dead-ball moment or when OVERRUN_MAX_S forces the whistle.
const TRANSITIONS: Dictionary = {
	BOOT: [PRE_KICKOFF_SETUP],
	PRE_KICKOFF_SETUP: [KICKOFF_IN_FLIGHT],
	KICKOFF_IN_FLIGHT: [OPEN_PLAY, BALL_IN_TOUCH, DROP_OUT_SETUP, SCRUM_SETUP, HALF_TIME, FULL_TIME],
	OPEN_PLAY: [
		TACKLE_RESOLUTION, BALL_IN_TOUCH, TRY_SCORED, DROP_GOAL_SCORED, DROP_OUT_SETUP,
		SCRUM_SETUP, HALF_TIME, FULL_TIME
	],
	TACKLE_RESOLUTION: [OPEN_PLAY, BREAKDOWN, BALL_IN_TOUCH, TRY_SCORED, HALF_TIME, FULL_TIME],
	BREAKDOWN: [OPEN_PLAY, HALF_TIME, FULL_TIME],
	BALL_IN_TOUCH: [LINEOUT_SETUP, HALF_TIME, FULL_TIME],
	LINEOUT_SETUP: [LINEOUT_IN_FLIGHT],
	LINEOUT_IN_FLIGHT: [OPEN_PLAY],
	TRY_SCORED: [CONVERSION, FULL_TIME],
	CONVERSION: [PRE_KICKOFF_SETUP, HALF_TIME, FULL_TIME],
	DROP_GOAL_SCORED: [PRE_KICKOFF_SETUP, HALF_TIME, FULL_TIME],
	DROP_OUT_SETUP: [KICKOFF_IN_FLIGHT],
	SCRUM_SETUP: [OPEN_PLAY, HALF_TIME, FULL_TIME],
	HALF_TIME: [PRE_KICKOFF_SETUP],
	FULL_TIME: [PRE_KICKOFF_SETUP, SHOOTOUT],
	SHOOTOUT: [FULL_TIME]
}

var state: String = OPEN_PLAY
var sub_state: String = ""
var entered_tick: int = 0
var transition_count: int = 0

# M4 dev modes start directly in open play; a real match starts in BOOT (reset_to).
func reset(tick: int = 0) -> void:
	reset_to(OPEN_PLAY, tick)

func reset_to(initial_state: String, tick: int = 0) -> void:
	state = initial_state
	sub_state = ""
	entered_tick = tick
	transition_count = 0

func can_transition(to_state: String) -> bool:
	return TRANSITIONS.has(state) and (TRANSITIONS[state] as Array).has(to_state)

func transition(to_state: String, tick: int, new_sub_state: String = "") -> bool:
	if not can_transition(to_state):
		transition_rejected.emit(state, to_state)
		return false
	var previous: String = state
	state = to_state
	sub_state = new_sub_state
	entered_tick = tick
	transition_count += 1
	state_changed.emit(previous, state, sub_state)
	return true

func set_sub_state(value: String) -> void:
	sub_state = value

func ticks_in_state(tick: int) -> int:
	return tick - entered_tick

func is_live_play() -> bool:
	return state == OPEN_PLAY or state == TACKLE_RESOLUTION or state == BREAKDOWN
