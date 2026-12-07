class_name SimTicks
extends RefCounted

# Determinism (AGENTS.md): every M4 timer is counted in fixed 60 Hz ticks.
static func from_seconds(seconds: float) -> int:
	return roundi(seconds * float(MatchConstants.SIM_TICKS_PER_S))

static func to_seconds(ticks: int) -> float:
	return float(ticks) / float(MatchConstants.SIM_TICKS_PER_S)
