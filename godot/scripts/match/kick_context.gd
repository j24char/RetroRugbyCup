class_name KickContext
extends RefCounted

enum Value {
	OPEN_PLAY,
	KICKOFF,
	DROP_OUT,
	CONVERSION,
	PENALTY_GOAL,
	DROP_GOAL
}

static func from_string(value: String) -> Value:
	match value.to_upper():
		"OPEN_PLAY":
			return Value.OPEN_PLAY
		"KICKOFF":
			return Value.KICKOFF
		"DROP_OUT":
			return Value.DROP_OUT
		"CONVERSION":
			return Value.CONVERSION
		"PENALTY_GOAL":
			return Value.PENALTY_GOAL
		"DROP_GOAL":
			return Value.DROP_GOAL
		_:
			push_error("KIK-20: Unknown kick context " + value)
			return Value.OPEN_PLAY

static func display_name(value: Value) -> String:
	match value:
		Value.OPEN_PLAY:
			return "OPEN_PLAY"
		Value.KICKOFF:
			return "KICKOFF"
		Value.DROP_OUT:
			return "DROP_OUT"
		Value.CONVERSION:
			return "CONVERSION"
		Value.PENALTY_GOAL:
			return "PENALTY_GOAL"
		Value.DROP_GOAL:
			return "DROP_GOAL"
		_:
			return "OPEN_PLAY"
