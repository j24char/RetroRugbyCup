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
# M6 (referee fixtures in tests/scenarios/referee/ use the same runner):
#   parkPlayers: bool  every non-carrier player starts onside, 15-35 m back from the carrier
#   players [{team, positionNumber, positionM}]  explicit placements (after parking)
#   difficulty, forceFumble (bool, next tackle), forceScrum ("win" | "lose", next scrum),
#   forceCpuMark (bool, next CPU mark decision)
#   actions also: "tackle" {tacklerNumber, fumble}, "pass" {to, forward}, "spill" {dir},
#     "join" {team, positionNumber}, "move_player" {team, positionNumber, positionM},
#     "run_player" {team, positionNumber, dir, magnitude}, "joystick" {dir, magnitude},
#     "choose" {option} (waits for the penalty/free-kick menu), "give_ball" {team, positionNumber}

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

static func fixture_paths(directory: String = MatchConstants.MATCH_FLOW_SCENARIO_DIR) -> Array[String]:
	var result: Array[String] = []
	var files: PackedStringArray = DirAccess.get_files_at(directory)
	files.sort()
	for file_name: String in files:
		if file_name.ends_with(".json"):
			result.append(directory.path_join(file_name))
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
		player.is_injured = false
		player.off_field = false
		player.visible = true
		player.minor_knock_ticks = 0
		player.set_body_state(PlayerStates.IDLE)
		player.velocity = Vector2.ZERO
		player.set_move_command(Vector2.ZERO, 0.0)
	controller.home_team.attack_dir = home_dir
	controller.away_team.attack_dir = -home_dir
	flow.start_match({
		"matchType": str(fixture.get("matchType", "friendly")),
		"halfLengthSeconds": float(fixture.get("halfLengthSeconds", MatchConstants.GODOT_STANDALONE_HALF_S)),
		"difficulty": str(fixture.get("difficulty", "normal")),
		"mode": str(fixture.get("mode", "exhibition")),
		# M7: fixtures stay deterministic with the AI, injuries and subs off unless they ask.
		"ai": bool(fixture.get("ai", false)),
		"injuries": bool(fixture.get("injuries", false)),
		"subs": bool(fixture.get("subs", bool(fixture.get("injuries", false)))),
		"scrumTaps": bool(fixture.get("scrumTaps", false))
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
	if bool(fixture.get("parkPlayers", false)):
		_park_players(controller)
	for entry: Variant in fixture.get("players", []):
		var data: Dictionary = entry
		var placed: RugbyPlayer = flow.player_by_number(str(data["team"]), int(data["positionNumber"]))
		placed.global_position = PitchModel.meters_to_px(_vec(data["positionM"]))
		if controller.ball.carrier == placed:
			controller.ball.update_carried_position()
	if fixture.has("difficulty"):
		flow.referee.difficulty = str(fixture["difficulty"])
	# M7: injury fixtures script their injuries; random collision rolls only on request.
	flow.injuries.auto_rolls = bool(fixture.get("autoInjuries", false))
	for entry: Variant in fixture.get("stamina", []):
		var tired: Dictionary = entry
		flow.player_by_number(str(tired["team"]), int(tired["positionNumber"])).current_stamina = float(tired["value"])
	if fixture.has("forceFumble"):
		flow.referee.force_fumble = 1 if bool(fixture["forceFumble"]) else 0
	if fixture.has("forceCpuMark"):
		flow.referee.force_cpu_mark = 1 if bool(fixture["forceCpuMark"]) else 0
	if fixture.has("forceScrum"):
		flow.force_scrum_result = 1 if str(fixture["forceScrum"]) == "win" else 0
	controller.dev_allow_forward_pass = false
	if fixture.has("clockRemainingS"):
		flow.clock.jump_to_remaining(float(fixture["clockRemainingS"]))
	controller.set_meta("mf_fixture", fixture)
	controller.set_meta("mf_start_tick", controller.simulation_tick)
	controller.set_meta("mf_states", [controller.flow.state_machine.state])
	controller.set_meta("mf_done_actions", [])
	controller.set_meta("mf_advantage_over", [])
	controller.set_meta("mf_runs", {})
	if not flow.referee.advantage_over.is_connected(_on_advantage_over.bind(controller)):
		flow.referee.advantage_over.connect(_on_advantage_over.bind(controller))
	if controller.has_meta("mf_autopilot"):
		controller.remove_meta("mf_autopilot")
	if bool(fixture.get("autopilot", false)):
		var autopilot: DevMatchAutopilot = DevMatchAutopilot.new()
		autopilot.configure(int(fixture["seed"]))
		controller.set_meta("mf_autopilot", autopilot)
	if not controller.flow.state_machine.state_changed.is_connected(_on_state_changed.bind(controller)):
		controller.flow.state_machine.state_changed.connect(_on_state_changed.bind(controller))
	return true

static func _on_advantage_over(info: Dictionary, controller: MatchController) -> void:
	if controller.has_meta("mf_advantage_over"):
		(controller.get_meta("mf_advantage_over") as Array).append(str(info.get("reason", "")))

# Everyone but the carrier starts onside and clear of the play: the carrier's team-mates
# 15-35 m behind it, the opponents 15-35 m back toward their own try line, spread across y.
static func _park_players(controller: MatchController) -> void:
	var carrier: RugbyPlayer = controller.ball.carrier
	var origin: Vector2 = carrier.position_m() if carrier != null else Vector2(50.0, 35.0)
	var attacking: String = carrier.team_side if carrier != null else "home"
	for team: String in ["home", "away"]:
		var index: int = 0
		var dir: float = float(controller.attack_dir_by_team.get(team, 1))
		for player: RugbyPlayer in (controller.home_team if team == "home" else controller.away_team).players:
			if player == carrier:
				continue
			var depth: float = 15.0 + float(index / 5) * 10.0
			var y: float = 7.0 + float(index % 5) * 14.0
			var x: float = origin.x - dir * depth if team == attacking else origin.x - dir * depth
			player.global_position = PitchModel.meters_to_px(PitchModel.clamp_to_pitch(Vector2(x, y), 0.5))
			player.velocity = Vector2.ZERO
			index += 1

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
	var runs: Dictionary = controller.get_meta("mf_runs", {})
	for runner: RugbyPlayer in runs:
		if controller.flow.state_machine.is_live_play() and runner.can_handle_ball():
			runner.set_move_command(runs[runner][0], float(runs[runner][1]))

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
			controller.next_kick_exact = bool(action.get("exact", false))
			var launched: bool = controller.request_kick(
				carrier,
				KickType.from_string(str(action.get("type", "TOUCH_FINDER"))),
				_vec(action["targetM"]),
				KickContext.from_string(str(action.get("context", "OPEN_PLAY")))
			)
			controller.kick_drop_bounced = false
			if not launched:
				controller.next_kick_exact = false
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
			if action.has("tacklerNumber"):
				tackler = flow.player_by_number(opponents.side, int(action["tacklerNumber"]))
			var side: float = -1.0 if str(action.get("from", "front")) == "behind" else 1.0
			tackler.global_position = carrier.global_position + Vector2(side * float(carrier.attack_dir) * MatchConstants.PX_PER_METER_X * 0.8, 0.0)
			controller.flow.tackle_system.force_success = not action.has("miss") or not bool(action["miss"])
			controller.flow.tackle_system.force_miss = bool(action.get("miss", false))
			if action.has("fumble"):
				flow.referee.force_fumble = 1 if bool(action["fumble"]) else 0
			return controller.flow.start_tackle(tackler, carrier, controller.simulation_tick)
		"pass":
			if carrier == null or controller.flow.state_machine.state != MatchStateMachine.OPEN_PLAY:
				return false
			var receiver: RugbyPlayer = flow.player_by_number(carrier.team_side, int(action["to"]))
			controller.dev_allow_forward_pass = bool(action.get("forward", false))
			var distance: float = carrier.position_m().distance_to(receiver.position_m())
			var launched_pass: bool = controller._launch_pass(carrier, {"target": {"player": receiver}, "target_distance_m": distance})
			controller.dev_allow_forward_pass = false
			return launched_pass
		"spill":
			# A dropped ball (as a fumble would): forward relative to the carrier's attack = knock-on.
			if carrier == null:
				return false
			var spill_dir: float = float(action.get("dir", 1.0))
			var velocity: Vector2 = Vector2(float(carrier.attack_dir) * spill_dir * MatchConstants.FUMBLE_SPILL_SPEED_PX_S, 0.0)
			controller.ball.drop_at(carrier.global_position, velocity)
			controller.hold_pickup_cooldown()
			# The player who drops it is off balance (as after a fumble) and cannot regather at once.
			carrier.set_body_state(PlayerStates.GETTING_UP, SimTicks.from_seconds(MatchConstants.FUMBLE_GROUND_S))
			controller.ball_spilled.emit(PassingSystem.spill_direction(velocity, Vector2(float(carrier.attack_dir), 0.0)), carrier.team_side)
		"join":
			if not controller.flow.breakdown.active:
				return false
			var joiner: RugbyPlayer = flow.player_by_number(str(action["team"]), int(action["positionNumber"]))
			return controller.flow.breakdown.join(joiner)
		"move_player":
			var moved: RugbyPlayer = flow.player_by_number(str(action["team"]), int(action["positionNumber"]))
			moved.global_position = PitchModel.meters_to_px(_vec(action["positionM"]))
		"run_player":
			# Re-applied after every tick (post_tick) so the controller's joystick handling of the
			# controlled player cannot override it.
			var runner: RugbyPlayer = flow.player_by_number(str(action["team"]), int(action["positionNumber"]))
			runner.set_move_command(_vec(action["dir"]), float(action.get("magnitude", 1.0)))
			(controller.get_meta("mf_runs", {}) as Dictionary)[runner] = [_vec(action["dir"]), float(action.get("magnitude", 1.0))]
		"joystick":
			controller.input_source.set_joystick(_vec(action["dir"]), float(action.get("magnitude", 1.0)))
		"choose":
			if not flow.options_open():
				return false
			return flow.choose_option(str(action["option"]))
		"aimed_kick":
			# Stands in for the user's meter / hold-to-charge in penalty and free-kick fixtures.
			if carrier == null or not (controller.flow.state_machine.state in [MatchStateMachine.KICK_AT_GOAL, MatchStateMachine.KICK_TERRITORY]):
				return false
			controller.interrupt_kick()
			controller._reset_kick_state()
			controller.next_kick_exact = bool(action.get("exact", true))
			var aimed: bool = controller.request_kick(
				carrier,
				KickType.from_string(str(action.get("type", "PLACE"))),
				_vec(action["targetM"]),
				KickContext.from_string(str(action.get("context", "OPEN_PLAY")))
			)
			if not aimed:
				controller.next_kick_exact = false
			return aimed
		"award":
			# A penalty / scrum awarded through the referee's whistle path (option fixtures).
			if not controller.flow.state_machine.is_live_play():
				return false
			flow.referee.dev_award(str(action.get("award", "penalty")), str(action["team"]), _vec(action["markM"]))
		"mark_when_available":
			if not flow.mark_available():
				return false
			controller.input_source.emit_button("pass", true, controller.simulation_tick)
			controller.input_source.emit_button("pass", false, controller.simulation_tick + 1)
		"pin_tackler":
			# INF-03 fixtures: the tackler's roll-away fails (as the difficulty roll can make it).
			if not controller.flow.breakdown.active or controller.flow.breakdown.roll.is_empty():
				return false
			controller.flow.breakdown.roll["will_fail"] = true
		"give_ball":
			var holder: RugbyPlayer = flow.player_by_number(str(action["team"]), int(action["positionNumber"]))
			controller.ball.reset_for_match(holder.global_position)
			controller.dev_give_ball_to(holder)
		"cheat_end_period":
			flow.cheat_skip_to_period_end()
		"injure":
			# M7: a scripted collision result for one player ("minor_knock" | "match_injury").
			var hurt: RugbyPlayer = flow.player_by_number(str(action["team"]), int(action["positionNumber"]))
			return flow.injuries.inflict(hurt, str(action.get("result", InjurySystem.RESULT_MATCH))) != InjurySystem.RESULT_NONE
		"control":
			# The user takes control of this player (INF-01 user-offside fixtures).
			controller.set_controlled_player(flow.player_by_number(str(action["team"]), int(action["positionNumber"])))
		"move_near_tackled":
			# Places a player next to the tackled player (offsetM from him), i.e. in contact.
			if not controller.flow.breakdown.active or controller.flow.breakdown.tackled == null:
				return false
			var toucher: RugbyPlayer = flow.player_by_number(str(action["team"]), int(action["positionNumber"]))
			toucher.global_position = PitchModel.meters_to_px(controller.flow.breakdown.tackled.position_m() + _vec(action.get("offsetM", [0.0, 0.0])))
		"open_subs":
			return flow.open_tactical_menu()
		"substitute":
			# The user's pick in the subs menu: a player (by shirt number) for a reserve (bench index).
			if not flow.sub_menu_open:
				return false
			var leaving: RugbyPlayer = flow.player_by_number(flow.user_team(), int(action["positionNumber"]))
			var reserves: Array = flow.squad.available_reserves(flow.user_team())
			var reserve_index: int = int(action.get("reserveIndex", 0))
			if leaving == null or reserve_index >= reserves.size():
				return false
			flow.make_substitution(leaving, reserves[reserve_index])
		"close_subs":
			if not flow.sub_menu_open:
				return false
			flow.close_sub_menu()
		"use_subs":
			# Spend a team's substitutions on its forwards 1..count (no-reserve fixtures).
			var team_name: String = str(action["team"])
			for number: int in range(1, int(action.get("count", MatchConstants.MAX_SUBS)) + 1):
				var reserves_left: Array = flow.squad.available_reserves(team_name)
				if reserves_left.is_empty():
					break
				flow.squad.substitute(flow.player_by_number(team_name, number), reserves_left[0], "fixture")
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
		"lastInfraction": str(flow.referee.last_infraction.get("infraction", "")),
		"lastInfractionOffending": str(flow.referee.last_infraction.get("offending", "")),
		"infractionsCount": flow.referee.infraction_log.size(),
		"whistleReason": str(flow.referee.last_whistle.get("reason", "")),
		"whistleAward": str(flow.referee.last_whistle.get("award", "")),
		"advantageActive": flow.referee.has_advantage(),
		"advantageOver": controller.get_meta("mf_advantage_over", []),
		"penaltiesHome": int(flow.referee.penalties_conceded["home"]),
		"penaltiesAway": int(flow.referee.penalties_conceded["away"]),
		"homeScrumsWon": int(flow.set_piece_stats.get("home", {}).get("scrumsWon", 0)),
		"awayScrumsWon": int(flow.set_piece_stats.get("away", {}).get("scrumsWon", 0)),
		"homeLineoutsWon": int(flow.set_piece_stats.get("home", {}).get("lineoutsWon", 0)),
		"awayLineoutsWon": int(flow.set_piece_stats.get("away", {}).get("lineoutsWon", 0)),
		"choice": str(flow.pending.get("choice", flow.last_choice)),
		"options": flow.last_options.duplicate(),
		"clockPaused": flow.clock.is_paused(),
		"fumble": str(controller.flow.last_fumble.get("spill", "")),
		"nearestOpponentToBallM": _nearest_opponent_to_ball_m(controller),
		"subsUsedHome": int(flow.squad.subs_used["home"]),
		"subsUsedAway": int(flow.squad.subs_used["away"]),
		"onFieldHome": flow.squad.on_field_count("home"),
		"onFieldAway": flow.squad.on_field_count("away"),
		"subMenuOpen": flow.sub_menu_open,
		"subMenuRequired": flow.sub_menu_required,
		"injuriesCount": flow.injuries.events.size(),
		"pendingInjuriesHome": (flow.injuries.pending["home"] as Array).size(),
		"pendingInjuriesAway": (flow.injuries.pending["away"] as Array).size(),
		"slots": _slots(controller),
		"playerStats": flow.stats.player_stats_result(flow.squad.squad_updates(SimTicks.from_seconds(flow.half_length_s * 2.0), flow.injuries.injury_matches)),
		"teamStats": flow.stats.team_stats_result(flow.stats.player_stats_result(flow.squad.squad_updates(SimTicks.from_seconds(flow.half_length_s * 2.0), flow.injuries.injury_matches))),
		"benchHome": flow.squad.available_reserves("home").map(func(reserve: PlayerDefinition) -> String: return reserve.id),
		"benchAway": flow.squad.available_reserves("away").map(func(reserve: PlayerDefinition) -> String: return reserve.id),
		"squadUpdates": flow.squad.squad_updates(SimTicks.from_seconds(flow.half_length_s * 2.0), flow.injuries.injury_matches),
		"result": flow.final_result.duplicate(true)
	}

static func _slots(controller: MatchController) -> Dictionary:
	var slots: Dictionary = {}
	for player: RugbyPlayer in controller.players:
		slots[str(player.name)] = {
			"id": player.player_definition.id, "number": player.player_definition.position_number,
			"state": player.state, "injured": player.is_injured, "offField": player.off_field,
			"knock": player.minor_knock_ticks > 0, "stamina": snappedf(player.current_stamina, 0.1)
		}
	return slots

static func _nearest_opponent_to_ball_m(controller: MatchController) -> float:
	var team: String = controller.team_in_possession
	var ball_m: Vector2 = PitchModel.px_to_m(controller.ball_position)
	var best: float = INF
	for player: RugbyPlayer in controller.players:
		if player.team_side != team:
			best = minf(best, player.position_m().distance_to(ball_m))
	return best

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
			"advantageOverContains":
				var reasons: Array = snapshot_data["advantageOver"]
				var hit: bool = false
				for reason: Variant in reasons:
					if str(reason).contains(str(want)):
						hit = true
				if not hit:
					problems.append("advantage-over reasons %s lack '%s'" % [str(reasons), str(want)])
			"optionsInclude", "optionsExclude":
				for option: Variant in want:
					var present: bool = (snapshot_data["options"] as Array).has(str(option))
					if present != (key == "optionsInclude"):
						problems.append("option %s %s: %s" % [str(option), "missing" if key == "optionsInclude" else "must not be offered", str(snapshot_data["options"])])
			"whistleReasonContains":
				if not str(snapshot_data["whistleReason"]).contains(str(want)):
					problems.append("whistle reason '%s' lacks '%s'" % [str(snapshot_data["whistleReason"]), str(want)])
			"lastEventContains":
				if not str(snapshot_data["lastEvent"]).contains(str(want)):
					problems.append("lastEvent '%s' lacks '%s'" % [str(snapshot_data["lastEvent"]), str(want)])
			"winner", "decidedBy":
				var result: Dictionary = snapshot_data["result"]
				if str(result.get(key, "")) != str(want):
					problems.append("%s expected %s got %s" % [key, str(want), str(result.get(key, ""))])
			"nearestOpponentToBallMAtLeast":
				if float(snapshot_data["nearestOpponentToBallM"]) < float(want):
					problems.append("nearest opponent %.2f m < %.2f m" % [float(snapshot_data["nearestOpponentToBallM"]), float(want)])
			"slotsInclude":
				# {"home_10": {"id": "home-b1", "state": "injured_down", ...}} (subset match).
				var slots: Dictionary = snapshot_data["slots"]
				for slot: String in want:
					var expected_fields: Dictionary = want[slot]
					var actual: Dictionary = slots.get(slot, {})
					for field: String in expected_fields:
						var expected_value: Variant = expected_fields[field]
						if typeof(expected_value) == TYPE_FLOAT:
							expected_value = int(expected_value)
						if str(actual.get(field, "<missing>")) != str(expected_value):
							problems.append("slot %s %s expected %s got %s" % [slot, field, str(expected_fields[field]), str(actual.get(field, "<missing>"))])
			"playerStatsInclude", "teamStatsInclude":
				# {"home-12": {"tries": 1, "metersGainedAtLeast": 15}} / {"home": {"scrumsWon": 1}}
				var table: Dictionary = snapshot_data["playerStats" if key == "playerStatsInclude" else "teamStats"]
				for owner: String in want:
					var entry: Dictionary = table.get(owner, {})
					if entry.is_empty():
						problems.append("%s lacks %s" % [key, owner])
						continue
					var rules: Dictionary = want[owner]
					for rule: String in rules:
						var field: String = rule.trim_suffix("AtLeast").trim_suffix("AtMost")
						var value: float = float(entry.get(field, -99999.0))
						var bound: float = float(rules[rule])
						var ok: bool = value >= bound - 0.001 if rule.ends_with("AtLeast") else (value <= bound + 0.001 if rule.ends_with("AtMost") else is_equal_approx(value, bound))
						if not ok:
							problems.append("%s %s %s %s (got %s)" % [key, owner, rule, str(bound), str(value)])
			"squadUpdatesInclude":
				# {"home-10": {"newInjuryMatches": 1, "minutesAtLeast": 0.5, "fatigueEndAtLeast": 10}}
				var updates: Dictionary = snapshot_data["squadUpdates"]
				for identifier: String in want:
					var entry: Dictionary = updates.get(identifier, {})
					if entry.is_empty():
						problems.append("squadUpdates lacks %s" % identifier)
						continue
					var rules: Dictionary = want[identifier]
					for rule: String in rules:
						var field: String = rule.trim_suffix("AtLeast").trim_suffix("AtMost")
						var value: float = float(entry.get(field, -1.0))
						var bound: float = float(rules[rule])
						var ok: bool = value >= bound if rule.ends_with("AtLeast") else (value <= bound if rule.ends_with("AtMost") else is_equal_approx(value, bound))
						if not ok:
							problems.append("squadUpdates %s %s %s (got %s)" % [identifier, rule, str(bound), str(value)])
			"clockRemainingTicksAtLeast":
				if int(snapshot_data["clockRemainingTicks"]) < int(want):
					problems.append("clock remaining %d < %d" % [int(snapshot_data["clockRemainingTicks"]), int(want)])
			_:
				if not snapshot_data.has(key):
					problems.append("unknown expected key " + key)
				elif typeof(want) == TYPE_BOOL:
					if bool(want) != bool(snapshot_data[key]):
						problems.append("%s expected %s got %s" % [key, str(want), str(snapshot_data[key])])
				elif typeof(want) == TYPE_FLOAT or typeof(want) == TYPE_INT:
					if int(want) != int(snapshot_data[key]):
						problems.append("%s expected %s got %s" % [key, str(want), str(snapshot_data[key])])
				elif str(want) != str(snapshot_data[key]):
					problems.append("%s expected %s got %s" % [key, str(want), str(snapshot_data[key])])
	return problems
