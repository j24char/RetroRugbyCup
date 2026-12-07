class_name MatchFlowSoak
extends RefCounted

# Shared by scripts/tools/run_match_flow_soak.gd (100 matches) and GUT (a short subset).
static func run(controller: MatchController, matches: int, base_seed: int, half_length_s: float = 60.0) -> Dictionary:
	var max_state_ticks: int = SimTicks.from_seconds(MatchConstants.MATCH_FLOW_SOAK_MAX_STATE_S)
	var failures: Array[String] = []
	var decided: Dictionary = {}
	var states_seen: Dictionary = {}
	var total_ticks: int = 0
	for index: int in range(matches):
		var seed_value: int = base_seed + index
		var knockout: bool = index % 4 == 3
		var fixture: Dictionary = {
			"id": "soak-%d" % seed_value, "requirement": "M5-soak", "seed": seed_value, "start": "kickoff",
			"userSide": "none", "matchType": "knockout" if knockout else "friendly",
			"halfLengthSeconds": half_length_s, "autopilot": true, "expected": {}
		}
		MatchFlowScenarioRunner.apply(controller, fixture)
		var autopilot: DevMatchAutopilot = controller.get_meta("mf_autopilot")
		if knockout:
			# Half the knockouts have no scoring events (0-0 -> extra time -> shootout); the
			# rest score rarely, so some are level and reach sudden-death extra time.
			var no_scoring: Array[float] = [0.0, 0.35, 0.3, 0.35, 0.0]
			var rare_scoring: Array[float] = [0.04, 0.3, 0.3, 0.33, 0.03]
			autopilot.event_weights = no_scoring if index % 8 == 3 else rare_scoring
		var machine: MatchStateMachine = controller.flow.state_machine
		var cap_ticks: int = SimTicks.from_seconds(half_length_s * 6.0 + 240.0)
		var ticks: int = 0
		var stalled: String = ""
		while ticks < cap_ticks and not (machine.state == MatchStateMachine.FULL_TIME and machine.sub_state == "final"):
			MatchFlowScenarioRunner.step(controller)
			ticks += 1
			states_seen[machine.state] = true
			if machine.ticks_in_state(controller.simulation_tick) > max_state_ticks:
				stalled = "%s/%s for > %.0f s" % [machine.state, machine.sub_state, MatchConstants.MATCH_FLOW_SOAK_MAX_STATE_S]
				break
		total_ticks += ticks
		if not stalled.is_empty():
			failures.append("seed %d stalled: %s (%s)" % [seed_value, stalled, controller.match_flow.last_event])
		elif machine.state != MatchStateMachine.FULL_TIME:
			failures.append("seed %d did not finish in %d ticks (%s)" % [seed_value, cap_ticks, machine.state])
		else:
			var key: String = str(controller.match_flow.final_result.get("decidedBy", "?"))
			decided[key] = int(decided.get(key, 0)) + 1
	return {
		"matches": matches,
		"failures": failures.size(),
		"failureDetails": failures,
		"decidedBy": decided,
		"statesSeen": states_seen.keys(),
		"simulatedMinutes": snappedf(SimTicks.to_seconds(total_ticks) / 60.0, 0.1)
	}
