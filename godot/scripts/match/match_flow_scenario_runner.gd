class_name MatchFlowScenarioRunner
extends RefCounted

# DEV-05 match-flow fixtures (godot/tests/scenarios/match_flow/*.json). The visual dev menu, the
# GUT tests and the screenshot tool all run them through apply() + step().
#
# Fixture fields:
#   id, requirement, description, seed, matchType, halfLengthSeconds, userSide ("home"|"away"|"none")
#   start: "kickoff" (BOOT) | "open_play"
#   period, clockRemainingS, score {home, away}, homeAttackDir
#   carrier {team, positionNumber, positionM, runDir [x, y], runMagnitude}
#   actions [{atS, do, ...}]:
#     do = "teleport_carrier" positionM | "kick" type target context | "press" button holdS
#        | "tackle" | "restart_kick" targetM (user restart kick aimed at a target)
#   autopilot: bool (DevMatchAutopilot drives open play), autoKickUser: bool
#   stopWhen {state, count} | maxS
#   expected {...} (see compare())

static var selected_fixture_path: String = ""

static func load_fixture(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DEV-05: Could not open match-flow scenario: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DEV-05: Match-flow scenario must be a JSON object: " + path)
		return {}
	for field: String in ["id", "requirement", "seed", "start", "expected"]:
		if not (parsed as Dictionary).has(field):
			push_error("DEV-05: Match-flow scenario is missing " + field)
			return {}
	return parsed

static func fixture_paths() -> Array[String]:
	var result: Array[String] = []
	var files: PackedStringArray = DirAccess.get_files_at(MatchConstants.MATCH_FLOW_SCENARIO_DIR)
	files.sort()
	for file_name: String in files:
		if file_name.ends_with(".json"):
			result.append(MatchConstants.MATCH_FLOW_SCENARIO_DIR.path_join(file_name))
	return result

static func _vec(data: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if typeof(data) != TYPE_ARRAY or (data as Array).size() < 2:
		return fallback
	return Vector2(float(data[0]), float(data[1]))

# Run state kept on the controller's meta so the static runner stays stateless.
static func apply(controller: MatchController, fixture: Dictionary) -> bool:
	if fixture.is_empty() or controller.home_team == null:
		return false
	var flow: MatchFlow = controller.match_flow
	controller._reset_pass_state()
	controller._reset_kick_state()
	controller.set_piece_ball_lock = false
	controller.rng.seed = int(fixture["seed"])
	controller.match_rng.configure(controller.rng)
	controller.dev_carrier_autorun = false
	controller.scripted_tackle = {}
	controller.scripted_events.clear()
	controller.scripted_joystick.clear()
	controller.input_source.pending_events.clear()
	controller.input_source.set_joystick(Vector2.ZERO, 0.0)
	controller.flow.dev_defenders = null
	controller.flow.dev_joiner = null
	var user_side: String = str(fixture.get("userSide", "none"))
	controller.user_team = user_side
	var home_dir: int = -1 if int(fixture.get("homeAttackDir", 1)) < 0 else 1
	controller.attack_dir_by_team = {"home": home_dir, "away": -home_dir}
	for player: RugbyPlayer in controller.players:
		player.attack_dir = home_dir if player.team_side == "home" else -home_dir
		player.set_body_state(PlayerStates.IDLE)
		player.is_injured = false
		player.velocity = Vector2.ZERO
		player.set_move_command(Vector2.ZERO, 0.0)
	controller.home_team.attack_dir = home_dir
	controller.away_team.attack_dir = -home_dir
	flow.start_match({
		"matchType": str(fixture.get("matchType", "friendly")),
		"halfLengthSeconds": float(fixture.get("halfLengthSeconds", MatchConstants.GODOT_STANDALONE_HALF_S))
	})
	flow.write_result_file = false
	flow.auto_kick_user_set_pieces = bool(fixture.get("autoKickUser", user_side == "none"))
	controller.flow.user_control_enabled = user_side != "none"
	controller.flow.set_options(user_side, MatchConstants.ASSISTED_ROLL_AWAY_DEFAULT, "normal", MatchConstants.BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED)
	var score: Dictionary = fixture.get("score", {})
	for team: String in ["home", "away"]:
		flow.scoreboard.teams[team]["points"] = int(score.get(team, 0))
	if str(fixture["start"]) == "open_play":
		var period: int = int(fixture.get("period", 1))
		var length_s: float = MatchConstants.EXTRA_TIME_PERIOD_S if period >= 3 else flow.half_length_s
		flow.clock.start_period(period, length_s)
		controller.flow.state_machine.reset_to(MatchStateMachine.OPEN_PLAY, controller.simulation_tick)
		var carrier_data: Dictionary = fixture.get("carrier", {})
		var carrier: RugbyPlayer = flow.player_by_number(str(carrier_data.get("team", "home")), int(carrier_data.get("positionNumber", 12)))
		carrier.global_position = PitchModel.meters_to_px(_vec(carrier_data.get("positionM"), Vector2(50.0, 35.0)))
		controller.ball.reset_for_match(carrier.global_position)
		controller.dev_give_ball_to(carrier)
	if fixture.has("clockRemainingS"):
		flow.clock.jump_to_remaining(float(fixture["clockRemainingS"]))
	controller.set_meta("mf_fixture", fixture)
	controller.set_meta("mf_start_tick", controller.simulation_tick)
	controller.set_meta("mf_states", [controller.flow.state_machine.state])
	controller.set_meta("mf_done_actions", [])
	if controller.has_meta("mf_autopilot"):
		controller.remove_meta("mf_autopilot")
	if bool(fixture.get("autopilot", false)):
		var autopilot: DevMatchAutopilot = DevMatchAutopilot.new()
		autopilot.configure(int(fixture["seed"]))
		controller.set_meta("mf_autopilot", autopilot)
	if not controller.flow.state_machine.state_changed.is_connected(_on_state_changed.bind(controller)):
		controller.flow.state_machine.state_changed.connect(_on_state_changed.bind(controller))
	return true

static func _on_state_changed(_previous: String, current: String, _sub: String, controller: MatchController) -> void:
	if controller.has_meta("mf_states"):
		(controller.get_meta("mf_states") as Array).append(current)

# One fixed tick: scripted actions, the simulation tick, then carrier run and autopilot.
static func step(controller: MatchController) -> void:
	pre_tick(controller)
	var carrier: RugbyPlayer = controller.ball.carrier
	BreakdownScenarioRunner.step_ticks(controller, 1)
	post_tick(controller, carrier)

# Live (visual) runs call these from MatchScene._physics_process, which runs before the
# players and the controller each physics frame.
static func pre_tick(controller: MatchController) -> void:
	if not controller.has_meta("mf_fixture"):
		return
	var fixture: Dictionary = controller.get_meta("mf_fixture", {})
	var elapsed: int = controller.simulation_tick - int(controller.get_meta("mf_start_tick", 0))
	var done: Array = controller.get_meta("mf_done_actions", [])
	var actions: Array = fixture.get("actions", [])
	for index: int in range(actions.size()):
		var action: Dictionary = actions[index]
		if done.has(index) or elapsed < SimTicks.from_seconds(float(action.get("atS", 0.0))):
			continue
		if _run_action(controller, action):
			done.append(index)

static func post_tick(controller: MatchController, carrier: RugbyPlayer) -> void:
	if not controller.has_meta("mf_fixture"):
		return
	var fixture: Dictionary = controller.get_meta("mf_fixture", {})
	var carrier_data: Dictionary = fixture.get("carrier", {})
	if carrier != null and carrier_data.has("runDir") and controller.flow.state_machine.state == MatchStateMachine.OPEN_PLAY and controller.ball.carrier == carrier:
		carrier.set_move_command(_vec(carrier_data["runDir"]), float(carrier_data.get("runMagnitude", 0.75)))
	if controller.has_meta("mf_autopilot"):
		(controller.get_meta("mf_autopilot") as DevMatchAutopilot).update(controller)

static func _run_action(controller: MatchController, action: Dictionary) -> bool:
	var flow: MatchFlow = controller.match_flow
	var carrier: RugbyPlayer = controller.ball.carrier
	match str(action["do"]):
		"teleport_carrier":
			if carrier == null:
				return false
			carrier.global_position = PitchModel.meters_to_px(_vec(action["positionM"]))
		"kick":
			if carrier == null:
				return false
			controller.kick_drop_bounced = bool(action.get("bounced", false))
			var launched: bool = controller.request_kick(
				carrier,
				KickType.from_string(str(action.get("type", "TOUCH_FINDER"))),
				_vec(action["targetM"]),
				KickContext.from_string(str(action.get("context", "OPEN_PLAY")))
			)
			controller.kick_drop_bounced = false
			return launched
		"restart_kick":
			# Aimed user restart kick: only fires once the kicker has the ball in setup.
			if not bool(flow.pending.get("ready", false)) or carrier == null:
				return false
			controller.interrupt_kick()
			controller._reset_kick_state()
			controller.set_piece_ball_lock = false
			return controller.request_kick(carrier, KickType.Value.PLACE, _vec(action["targetM"]), flow.pending["context"])
		"press":
			var tick: int = controller.simulation_tick
			var hold: int = SimTicks.from_seconds(float(action.get("holdS", 0.05)))
			controller.input_source.emit_button(str(action["button"]), true, tick)
			controller.input_source.emit_button(str(action["button"]), false, tick + hold)
		"tackle":
			if carrier == null:
				return false
			var opponents: Team = controller.away_team if carrier.team_side == "home" else controller.home_team
			var tackler: RugbyPlayer = opponents.players[6]
			tackler.global_position = carrier.global_position + Vector2(float(carrier.attack_dir) * MatchConstants.PX_PER_METER_X * 0.8, 0.0)
			controller.flow.tackle_system.force_success = true
			return controller.flow.start_tackle(tackler, carrier, controller.simulation_tick)
		"cheat_end_period":
			flow.cheat_skip_to_period_end()
	return true

static func is_finished(controller: MatchController, fixture: Dictionary) -> bool:
	var stop: Dictionary = fixture.get("stopWhen", {})
	if stop.is_empty():
		return controller.flow.state_machine.state == MatchStateMachine.FULL_TIME and controller.flow.state_machine.sub_state == "final"
	var states: Array = controller.get_meta("mf_states", [])
	return states.count(str(stop["state"])) >= int(stop.get("count", 1))

static func run_headless(controller: MatchController, fixture: Dictionary) -> Dictionary:
	if not apply(controller, fixture):
		return {"error": "apply failed"}
	var max_ticks: int = SimTicks.from_seconds(float(fixture.get("maxS", 30.0)))
	var ticks: int = 0
	while ticks < max_ticks and not is_finished(controller, fixture):
		step(controller)
		ticks += 1
	var snapshot: Dictionary = snapshot(controller)
	snapshot["ticksRun"] = ticks
	return snapshot

static func snapshot(controller: MatchController) -> Dictionary:
	var flow: MatchFlow = controller.match_flow
	var machine: MatchStateMachine = controller.flow.state_machine
	var carrier: RugbyPlayer = controller.ball.carrier
	return {
		"state": machine.state,
		"subState": machine.sub_state,
		"states": controller.get_meta("mf_states", []),
		"homePoints": flow.scoreboard.points("home"),
		"awayPoints": flow.scoreboard.points("away"),
		"homeTries": int(flow.scoreboard.teams["home"]["tries"]),
		"awayTries": int(flow.scoreboard.teams["away"]["tries"]),
		"period": flow.clock.period,
		"clockRemainingTicks": flow.clock.remaining_ticks(),
		"possession": controller.team_in_possession,
		"carrierPosition": carrier.player_definition.position_number if carrier != null else 0,
		"carrierTeam": carrier.team_side if carrier != null else "",
		"controlledPosition": controller.controlled_player.player_definition.position_number if controller.controlled_player != null else 0,
		"homeAttackDir": int(controller.attack_dir_by_team.get("home", 1)),
		"pending": flow.pending.duplicate(),
		"lastEvent": flow.last_event,
		"result": flow.final_result.duplicate(true)
	}

# expected keys: state, subState, homePoints, awayPoints, homeTries, awayTries, period,
# possession, carrierPosition, carrierTeam, controlledPosition, homeAttackDir, statesInclude
# (ordered subsequence), statesExclude, lastEventContains, winner, decidedBy,
# clockRemainingTicksAtLeast.
static func compare(expected: Dictionary, snapshot_data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key: String in expected:
		var want: Variant = expected[key]
		match key:
			"statesInclude":
				var states: Array = snapshot_data["states"]
				var cursor: int = 0
				for state: Variant in want:
					var found: int = states.find(str(state), cursor)
					if found < 0:
						problems.append("state sequence missing %s after index %d: %s" % [str(state), cursor, str(states)])
						break
					cursor = found + 1
			"statesExclude":
				for state: Variant in want:
					if (snapshot_data["states"] as Array).has(str(state)):
						problems.append("state %s must not occur: %s" % [str(state), str(snapshot_data["states"])])
			"lastEventContains":
				if not str(snapshot_data["lastEvent"]).contains(str(want)):
					problems.append("lastEvent '%s' lacks '%s'" % [str(snapshot_data["lastEvent"]), str(want)])
			"winner", "decidedBy":
				var result: Dictionary = snapshot_data["result"]
				if str(result.get(key, "")) != str(want):
					problems.append("%s expected %s got %s" % [key, str(want), str(result.get(key, ""))])
			"clockRemainingTicksAtLeast":
				if int(snapshot_data["clockRemainingTicks"]) < int(want):
					problems.append("clock remaining %d < %d" % [int(snapshot_data["clockRemainingTicks"]), int(want)])
			_:
				if not snapshot_data.has(key):
					problems.append("unknown expected key " + key)
				elif typeof(want) == TYPE_FLOAT or typeof(want) == TYPE_INT:
					if int(want) != int(snapshot_data[key]):
						problems.append("%s expected %s got %s" % [key, str(want), str(snapshot_data[key])])
				elif str(want) != str(snapshot_data[key]):
					problems.append("%s expected %s got %s" % [key, str(want), str(snapshot_data[key])])
	return problems
