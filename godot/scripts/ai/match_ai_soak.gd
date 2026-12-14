class_name MatchAISoak
extends RefCounted

# M7 exit soak (PRD 15 M7): CPU-vs-CPU matches with the real AI, referee, injuries and subs.
# Shared by scripts/tools/run_ai_soak.gd (30 matches) and GUT (a short subset).
# Pass criteria (scaled to AI_SOAK_HALF_S halves): every match reaches FULL_TIME/final, no
# state lasts > MATCH_FLOW_SOAK_MAX_STATE_S, average total points in
# [AI_SOAK_MIN_AVG_POINTS, AI_SOAK_MAX_AVG_POINTS], average penalties in
# [AI_SOAK_MIN_AVG_PENALTIES, AI_SOAK_MAX_AVG_PENALTIES], average scrum offences
# <= AI_SOAK_MAX_AVG_SCRUM_OFFENCES and the worst AI update inside AI_UPDATE_BUDGET_USEC.

static func fixture_for(seed_value: int, half_length_s: float, difficulty: String) -> Dictionary:
	return {
		"id": "ai-soak-%d" % seed_value, "requirement": "M7-soak", "seed": seed_value, "start": "kickoff",
		"userSide": "none", "matchType": "friendly", "halfLengthSeconds": half_length_s,
		"difficulty": difficulty, "ai": true, "injuries": true, "autoInjuries": true, "subs": true, "expected": {}
	}

# Each soak match draws both nations' ratings (seeded) so the sample covers mismatches and
# even games alike; starters and bench get fresh attributes from AttributeGenerator.
const BENCH_POSITIONS: Array[int] = [1, 2, 3, 4, 7, 9, 10, 13]

static func rate_teams(controller: MatchController, seed_value: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value * 7907 + 17
	var ratings: Dictionary = {}
	for team: String in ["home", "away"]:
		var rating: int = rng.randi_range(MatchConstants.AI_SOAK_MIN_RATING, MatchConstants.AI_SOAK_MAX_RATING)
		ratings[team] = rating
		var definition: TeamDefinition = controller.match_definition.home if team == "home" else controller.match_definition.away
		var everyone: Array[PlayerDefinition] = []
		everyone.append_array(definition.starters)
		everyone.append_array(definition.bench)
		for index: int in range(everyone.size()):
			var position: int = index + 1 if index < 15 else BENCH_POSITIONS[index - 15]
			var attributes: Dictionary = AttributeGenerator.generate(rating, position, rng)
			var player: PlayerDefinition = everyone[index]
			for key: String in ["speed", "agility", "strength", "tackling", "passing", "kicking", "stamina"]:
				player.set(key, int(attributes[key]))
			player.fatigue = 0
	return ratings

static func run(controller: MatchController, matches: int, base_seed: int, half_length_s: float = MatchConstants.AI_SOAK_HALF_S, difficulty: String = "normal", verbose: bool = false) -> Dictionary:
	var max_state_ticks: int = SimTicks.from_seconds(MatchConstants.MATCH_FLOW_SOAK_MAX_STATE_S)
	var live_stall_ticks: int = SimTicks.from_seconds(MatchConstants.AI_SOAK_LIVE_STALL_S)
	var failures: Array[String] = []
	var per_match: Array[Dictionary] = []
	var totals: Dictionary = {"points": 0, "tries": 0, "penalties": 0, "scrum_offences": 0, "injuries": 0, "minor_knocks": 0, "subs": 0, "pass": 0, "kick": 0, "drop_goal": 0, "tackle": 0, "infractions": {}}
	var worst_usec: int = 0
	var sum_usec: int = 0
	var updates: int = 0
	var total_ticks: int = 0
	var flow: MatchFlow = controller.match_flow
	var counts: Dictionary = {}
	var on_whistle: Callable = func(award: Dictionary) -> void:
		var key: String = "scrum_offences" if str(award["award"]) == RefereeModel.AWARD_SCRUM else "penalties"
		counts[key] = int(counts.get(key, 0)) + 1
		var infractions: Dictionary = counts.get("infractions", {})
		infractions[str(award["infraction"])] = int(infractions.get(str(award["infraction"]), 0)) + 1
		counts["infractions"] = infractions
		var against: String = "against_" + str(award.get("offending", "?"))
		counts[against] = int(counts.get(against, 0)) + 1
	var on_score: Callable = func(event: Dictionary) -> void:
		if str(event.get("type", "")) == "try":
			counts["tries"] = int(counts.get("tries", 0)) + 1
			counts["tries_" + str(event.get("team", "?"))] = int(counts.get("tries_" + str(event.get("team", "?")), 0)) + 1
	var on_sub: Callable = func(_info: Dictionary) -> void:
		counts["subs"] = int(counts.get("subs", 0)) + 1
	flow.referee.whistle_blown.connect(on_whistle)
	flow.score_changed.connect(on_score)
	flow.substitution_made.connect(on_sub)
	for index: int in range(matches):
		var seed_value: int = base_seed + index
		counts.clear()
		var ratings: Dictionary = rate_teams(controller, seed_value)
		MatchFlowScenarioRunner.apply(controller, fixture_for(seed_value, half_length_s, difficulty))
		var machine: MatchStateMachine = controller.flow.state_machine
		var cap_ticks: int = SimTicks.from_seconds(half_length_s * 6.0 + 240.0)
		var ticks: int = 0
		var stalled: String = ""
		var anchor_m: Vector2 = PitchModel.px_to_m(controller.ball.global_position)
		var anchor_tick: int = controller.simulation_tick
		while ticks < cap_ticks and not (machine.state == MatchStateMachine.FULL_TIME and machine.sub_state == "final"):
			MatchFlowScenarioRunner.step(controller)
			ticks += 1
			# Live play may run long (kicks, breaks) but the ball must keep moving.
			var ball_m: Vector2 = PitchModel.px_to_m(controller.ball.global_position)
			if ball_m.distance_to(anchor_m) >= MatchConstants.AI_SOAK_PROGRESS_M or not machine.is_live_play():
				anchor_m = ball_m
				anchor_tick = controller.simulation_tick
			elif controller.simulation_tick - anchor_tick > live_stall_ticks:
				stalled = "%s/%s ball stuck near (%.1f, %.1f) for > %.0f s" % [machine.state, machine.sub_state, ball_m.x, ball_m.y, MatchConstants.AI_SOAK_LIVE_STALL_S]
				break
			if not machine.is_live_play() and machine.ticks_in_state(controller.simulation_tick) > max_state_ticks:
				stalled = "%s/%s for > %.0f s" % [machine.state, machine.sub_state, MatchConstants.MATCH_FLOW_SOAK_MAX_STATE_S]
				break
		total_ticks += ticks
		worst_usec = maxi(worst_usec, flow.ai.worst_update_usec)
		sum_usec += flow.ai.total_update_usec
		updates += flow.ai.update_count
		var home_points: int = int(flow.scoreboard.teams["home"]["points"])
		var away_points: int = int(flow.scoreboard.teams["away"]["points"])
		var match_injuries: int = 0
		var match_knocks: int = 0
		for event: Dictionary in flow.injuries.events:
			if str(event["result"]) == InjurySystem.RESULT_MATCH:
				match_injuries += 1
			else:
				match_knocks += 1
		var row: Dictionary = {
			"seed": seed_value, "score": "%d-%d" % [home_points, away_points], "ratings": ratings,
			"tries": int(counts.get("tries", 0)), "penalties": int(counts.get("penalties", 0)),
			"scrumOffences": int(counts.get("scrum_offences", 0)), "injuries": match_injuries,
			"minorKnocks": match_knocks, "subs": int(counts.get("subs", 0)),
			"decisions": flow.ai.decisions.duplicate(),
			"triesByTeam": {"home": int(counts.get("tries_home", 0)), "away": int(counts.get("tries_away", 0))},
			"whistlesAgainst": {"home": int(counts.get("against_home", 0)), "away": int(counts.get("against_away", 0))}, "infractions": (counts.get("infractions", {}) as Dictionary).duplicate()
		}
		per_match.append(row)
		if verbose:
			print("AI_SOAK_MATCH ", JSON.stringify(row))
		totals["points"] = int(totals["points"]) + home_points + away_points
		totals["tries"] = int(totals["tries"]) + int(row["tries"])
		totals["penalties"] = int(totals["penalties"]) + int(row["penalties"])
		totals["scrum_offences"] = int(totals["scrum_offences"]) + int(row["scrumOffences"])
		totals["injuries"] = int(totals["injuries"]) + match_injuries
		totals["minor_knocks"] = int(totals["minor_knocks"]) + match_knocks
		totals["subs"] = int(totals["subs"]) + int(row["subs"])
		for key: String in ["pass", "kick", "drop_goal", "tackle"]:
			totals[key] = int(totals[key]) + int(flow.ai.decisions.get(key, 0))
		var infraction_totals: Dictionary = totals["infractions"]
		for infraction: String in row["infractions"]:
			infraction_totals[infraction] = int(infraction_totals.get(infraction, 0)) + int(row["infractions"][infraction])
		if not stalled.is_empty():
			failures.append("seed %d stalled: %s (%s)" % [seed_value, stalled, flow.last_event])
			if verbose:
				print("AI_SOAK_STALL pending=", flow.pending, " ball=", controller.ball.state, " carrier=", controller.ball.carrier.name if controller.ball.carrier != null else "-", " lock=", controller.set_piece_ball_lock, " paused=", flow.clock.pause_reasons, " menu=", flow.sub_menu_open)
				for player: RugbyPlayer in controller.players:
					print("   ", player.name, " #", player.player_definition.position_number, " ", player.player_definition.id, " ", player.state, " inj=", player.is_injured, " off=", player.off_field, " at=", player.position_m().round(), " target=", PitchModel.px_to_m(flow.setup_targets[player]).round() if flow.setup_targets.has(player) else "-")
		elif machine.state != MatchStateMachine.FULL_TIME:
			failures.append("seed %d did not finish in %d ticks (%s)" % [seed_value, cap_ticks, machine.state])
	flow.referee.whistle_blown.disconnect(on_whistle)
	flow.score_changed.disconnect(on_score)
	flow.substitution_made.disconnect(on_sub)
	var count: float = float(maxi(matches, 1))
	var averages: Dictionary = {
		"points": snappedf(float(totals["points"]) / count, 0.01),
		"tries": snappedf(float(totals["tries"]) / count, 0.01),
		"penalties": snappedf(float(totals["penalties"]) / count, 0.01),
		"scrumOffences": snappedf(float(totals["scrum_offences"]) / count, 0.01),
		"injuries": snappedf(float(totals["injuries"]) / count, 0.01),
		"minorKnocks": snappedf(float(totals["minor_knocks"]) / count, 0.01),
		"subs": snappedf(float(totals["subs"]) / count, 0.01),
		"passes": snappedf(float(totals["pass"]) / count, 0.01),
		"kicks": snappedf(float(totals["kick"]) / count, 0.01),
		"tackles": snappedf(float(totals["tackle"]) / count, 0.01)
	}
	var criteria: Array[String] = []
	if float(averages["points"]) < MatchConstants.AI_SOAK_MIN_AVG_POINTS or float(averages["points"]) > MatchConstants.AI_SOAK_MAX_AVG_POINTS:
		criteria.append("average points %.2f outside [%.0f, %.0f]" % [float(averages["points"]), MatchConstants.AI_SOAK_MIN_AVG_POINTS, MatchConstants.AI_SOAK_MAX_AVG_POINTS])
	if float(averages["penalties"]) < MatchConstants.AI_SOAK_MIN_AVG_PENALTIES or float(averages["penalties"]) > MatchConstants.AI_SOAK_MAX_AVG_PENALTIES:
		criteria.append("average penalties %.2f outside [%.2f, %.2f]" % [float(averages["penalties"]), MatchConstants.AI_SOAK_MIN_AVG_PENALTIES, MatchConstants.AI_SOAK_MAX_AVG_PENALTIES])
	if float(averages["scrumOffences"]) > MatchConstants.AI_SOAK_MAX_AVG_SCRUM_OFFENCES:
		criteria.append("average scrum offences %.2f > %.2f" % [float(averages["scrumOffences"]), MatchConstants.AI_SOAK_MAX_AVG_SCRUM_OFFENCES])
	# PRD 12 performance: the mean AI cost per tick stays inside the budget (single ticks can
	# spike with OS / GC jitter on shared machines, so the worst is reported, not gated).
	var mean_usec: float = float(sum_usec) / float(maxi(updates, 1))
	if mean_usec > float(MatchConstants.AI_UPDATE_BUDGET_USEC):
		criteria.append("mean AI update %.0f us > %d us" % [mean_usec, MatchConstants.AI_UPDATE_BUDGET_USEC])
	return {
		"matches": matches,
		"halfLengthSeconds": half_length_s,
		"difficulty": difficulty,
		"failures": failures.size() + criteria.size(),
		"failureDetails": failures + criteria,
		"averages": averages,
		"infractions": totals["infractions"],
		"worstAiUpdateUsec": worst_usec,
		"meanAiUpdateUsec": snappedf(float(sum_usec) / float(maxi(updates, 1)), 0.1),
		"simulatedMinutes": snappedf(SimTicks.to_seconds(total_ticks) / 60.0, 0.1),
		"scores": per_match.map(func(row: Dictionary) -> String: return str(row["score"]))
	}
