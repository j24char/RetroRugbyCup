class_name StatsFixtureMatch
extends RefCounted

# A seeded CPU-vs-CPU match played to full time (shared by the M8 export tool and tests).
# Returns the MatchResult, or {} if it did not finish.
static func play(controller: MatchController, seed_value: int, half_length_s: float) -> Dictionary:
	MatchAISoak.rate_teams(controller, seed_value)
	MatchFlowScenarioRunner.apply(controller, MatchAISoak.fixture_for(seed_value, half_length_s, "normal"))
	var machine: MatchStateMachine = controller.flow.state_machine
	var cap: int = SimTicks.from_seconds(half_length_s * 6.0 + 240.0)
	for _tick: int in range(cap):
		if machine.state == MatchStateMachine.FULL_TIME and machine.sub_state == "final":
			return controller.match_flow.final_result.duplicate(true)
		MatchFlowScenarioRunner.step(controller)
	return {}
