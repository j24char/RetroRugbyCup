extends GutTest

# PRD 7.3 M4 slice: every valid transition and the rejected ones.

const STATES: Array[String] = [
	MatchStateMachine.OPEN_PLAY, MatchStateMachine.TACKLE_RESOLUTION, MatchStateMachine.BREAKDOWN
]
const VALID: Array[Array] = [
	[MatchStateMachine.OPEN_PLAY, MatchStateMachine.TACKLE_RESOLUTION],
	[MatchStateMachine.TACKLE_RESOLUTION, MatchStateMachine.OPEN_PLAY],
	[MatchStateMachine.TACKLE_RESOLUTION, MatchStateMachine.BREAKDOWN],
	[MatchStateMachine.BREAKDOWN, MatchStateMachine.OPEN_PLAY]
]

func _machine_in(state: String) -> MatchStateMachine:
	var machine: MatchStateMachine = MatchStateMachine.new()
	if state == MatchStateMachine.TACKLE_RESOLUTION or state == MatchStateMachine.BREAKDOWN:
		assert_true(machine.transition(MatchStateMachine.TACKLE_RESOLUTION, 1))
	if state == MatchStateMachine.BREAKDOWN:
		assert_true(machine.transition(MatchStateMachine.BREAKDOWN, 2))
	return machine

func test_state_machine_every_pair_is_accepted_or_rejected_as_specified() -> void:
	for from_state: String in STATES:
		for to_state: String in STATES:
			var machine: MatchStateMachine = _machine_in(from_state)
			var events: Array = []
			machine.state_changed.connect(func(previous: String, current: String, sub: String) -> void: events.append([previous, current, sub]))
			var rejected: Array = []
			machine.transition_rejected.connect(func(a: String, b: String) -> void: rejected.append([a, b]))
			var expected_valid: bool = VALID.has([from_state, to_state])
			assert_eq(machine.transition(to_state, 10, "sub"), expected_valid, "%s -> %s" % [from_state, to_state])
			if expected_valid:
				assert_eq(machine.state, to_state)
				assert_eq(events, [[from_state, to_state, "sub"]])
				assert_eq(machine.entered_tick, 10)
			else:
				assert_eq(machine.state, from_state, "invalid transitions leave the state unchanged")
				assert_eq(rejected, [[from_state, to_state]])
				assert_true(events.is_empty())

func test_state_machine_reset_and_unknown_state() -> void:
	var machine: MatchStateMachine = _machine_in(MatchStateMachine.BREAKDOWN)
	assert_false(machine.transition("LINEOUT_SETUP", 3), "LINEOUT_SETUP is not reachable from BREAKDOWN (M6 made SCRUM_SETUP reachable after advantage)")
	machine.reset(20)
	assert_eq(machine.state, MatchStateMachine.OPEN_PLAY)
	assert_eq(machine.ticks_in_state(50), 30)
