class_name KickType
extends RefCounted

enum Value {
	GRUBBER,
	CHIP,
	TOUCH_FINDER,
	PLACE,
	DROP
}

static func from_string(value: String) -> Value:
	match value.to_upper():
		"GRUBBER":
			return Value.GRUBBER
		"CHIP":
			return Value.CHIP
		"TOUCH_FINDER", "TOUCH-FINDER", "PUNT":
			return Value.TOUCH_FINDER
		"PLACE", "PLACED":
			return Value.PLACE
		"DROP", "DROP_GOAL":
			return Value.DROP
		_:
			push_error("KIK-30: Unknown kick type " + value)
			return Value.GRUBBER

static func display_name(value: Value) -> String:
	match value:
		Value.GRUBBER:
			return "Grubber"
		Value.CHIP:
			return "Chip"
		Value.TOUCH_FINDER:
			return "Touch-finder"
		Value.PLACE:
			return "Placed kick"
		Value.DROP:
			return "Drop goal"
		_:
			return "Grubber"
