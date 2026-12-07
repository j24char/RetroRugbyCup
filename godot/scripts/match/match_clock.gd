class_name MatchClock
extends RefCounted

# MAT-01..03 running clock in fixed ticks. Periods: 1, 2 (regulation), 3, 4 (extra time).

var period: int = 1
var period_length_ticks: int = 0
var elapsed_ticks: int = 0
var overrun_ticks: int = 0
var pause_reasons: Dictionary = {}
var running: bool = false

func configure(half_length_s: float) -> void:
	period = 1
	period_length_ticks = SimTicks.from_seconds(half_length_s)
	elapsed_ticks = 0
	overrun_ticks = 0
	pause_reasons.clear()
	running = false

func start_period(next_period: int, length_s: float) -> void:
	period = next_period
	period_length_ticks = SimTicks.from_seconds(length_s)
	elapsed_ticks = 0
	overrun_ticks = 0
	running = true

# MAT-02: the clock runs through whistles and restarts; it pauses only for the listed reasons.
func pause(reason: String) -> void:
	pause_reasons[reason] = true

func resume(reason: String) -> void:
	pause_reasons.erase(reason)

func is_paused() -> bool:
	return not running or not pause_reasons.is_empty()

func tick() -> void:
	if is_paused():
		return
	if elapsed_ticks < period_length_ticks:
		elapsed_ticks += 1
	else:
		overrun_ticks += 1

func remaining_ticks() -> int:
	return maxi(period_length_ticks - elapsed_ticks, 0)

func expired() -> bool:
	return elapsed_ticks >= period_length_ticks

# MAT-03: after 0 the period ends at the next dead-ball moment, or after OVERRUN_MAX_S at most.
func overrun_exhausted() -> bool:
	return expired() and overrun_ticks >= SimTicks.from_seconds(MatchConstants.OVERRUN_MAX_S)

func is_extra_time() -> bool:
	return period >= 3

func display_text() -> String:
	var remaining_s: int = ceili(SimTicks.to_seconds(remaining_ticks()))
	var labels: Array[String] = ["1st", "2nd", "ET1", "ET2"]
	var label: String = labels[clampi(period - 1, 0, labels.size() - 1)]
	return "%s %d:%02d%s" % [label, remaining_s / 60, remaining_s % 60, "  +" if expired() else ""]

func jump_to_remaining(seconds: float) -> void:
	elapsed_ticks = maxi(period_length_ticks - SimTicks.from_seconds(seconds), 0)
	overrun_ticks = 0
