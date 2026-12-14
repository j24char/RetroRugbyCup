class_name BreakdownScenarioRunner
extends RefCounted

# DEV-04/05: breakdown fixtures (godot/tests/scenarios/breakdown/*.json) and the Breakdown Test
# share this setup so the visual run and the headless GUT run are identical.

static var selected_fixture_path: String = ""
static var test_config: Dictionary = {}
static var test_active: bool = false

const REQUIRED_FIELDS: Array[String] = ["id", "requirement", "seed", "attackDir", "carrier", "expected"]

static func load_fixture(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DEV-05: Could not open breakdown scenario: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DEV-05: Breakdown scenario must be a JSON object: " + path)
		return {}
	var fixture: Dictionary = parsed
	for field: String in REQUIRED_FIELDS:
		if not fixture.has(field):
			push_error("DEV-05: Breakdown scenario is missing field " + field)
			return {}
	return fixture

static func fixture_paths() -> Array[String]:
	var result: Array[String] = []
	var files: PackedStringArray = DirAccess.get_files_at(MatchConstants.BRK_SCENARIO_DIR)
	files.sort()
	for file_name: String in files:
		if file_name.ends_with(".json"):
			result.append(MatchConstants.BRK_SCENARIO_DIR.path_join(file_name))
	return result

static func _vec(data: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if typeof(data) != TYPE_ARRAY or (data as Array).size() < 2:
		return fallback
	return Vector2(float(data[0]), float(data[1]))

static func _player(team: Team, position_number: int) -> RugbyPlayer:
	for player: RugbyPlayer in team.players:
		if player.player_definition.position_number == position_number:
			return player
	return null

static func _apply_attributes(player: RugbyPlayer, data: Dictionary) -> void:
	var definition: PlayerDefinition = player.player_definition
	var attributes: Dictionary = data.get("attributes", {})
	definition.speed = int(attributes.get("speed", MatchConstants.BRK_TEST_DEFAULT_ATTRIBUTE))
	definition.agility = int(attributes.get("agility", MatchConstants.BRK_TEST_DEFAULT_ATTRIBUTE))
	definition.strength = int(attributes.get("strength", MatchConstants.BRK_TEST_DEFAULT_ATTRIBUTE))
	definition.tackling = int(attributes.get("tackling", MatchConstants.BRK_TEST_DEFAULT_ATTRIBUTE))
	player.current_stamina = float(attributes.get("currentStamina", 100.0))

static func _place(player: RugbyPlayer, data: Dictionary, attack_dir: int) -> void:
	player.is_injured = false
	player.off_field = false
	player.set_body_state(PlayerStates.IDLE)
	player.global_position = PitchModel.meters_to_px(_vec(data.get("positionM"), MatchConstants.BRK_TEST_CARRIER_START_M))
	var velocity_mps: Vector2 = _vec(data.get("velocityMps"))
	player.velocity = AxisHelpers.m_to_px_dir(velocity_mps.normalized(), velocity_mps.length()) if not velocity_mps.is_zero_approx() else Vector2.ZERO
	player.set_move_command(Vector2.ZERO, 0.0)
	player.facing = FacingModel.idle_facing(attack_dir)
	_apply_attributes(player, data)
	match str(data.get("state", "standing")):
		"grounded":
			player.set_body_state(PlayerStates.GROUNDED_TACKLED)
		"injured":
			player.is_injured = true

# Configures the loaded match for a breakdown fixture. Returns false on invalid data.
static func apply(controller: MatchController, fixture: Dictionary) -> bool:
	if fixture.is_empty() or controller.home_team == null or controller.away_team == null:
		push_error("DEV-05: Breakdown scenario requires a loaded match and fixture")
		return false
	# M4 fixtures run without the match flow and its referee (M6), whatever ran before.
	if controller.match_flow != null and controller.match_flow.enabled:
		controller.match_flow.stop()
	var attack_dir: int = -1 if int(fixture["attackDir"]) < 0 else 1
	var attack_side: String = str(fixture.get("attackTeam", "home"))
	var defense_side: String = "away" if attack_side == "home" else "home"
	var attack_team: Team = controller.home_team if attack_side == "home" else controller.away_team
	var defense_team: Team = controller.away_team if attack_side == "home" else controller.home_team
	controller._reset_pass_state()
	controller._reset_kick_state()
	controller.dev_support_enabled = false
	controller.kick_test_active = false
	controller.input_source.pending_events.clear()
	controller.input_source.set_joystick(Vector2.ZERO, 0.0)
	controller.rng.seed = int(fixture["seed"])
	controller.match_rng.configure(controller.rng)
	controller.attack_dir_by_team = {attack_side: attack_dir, defense_side: -attack_dir}
	var park_index: int = 0
	for player: RugbyPlayer in controller.players:
		var direction: int = attack_dir if player.team_side == attack_side else -attack_dir
		player.attack_dir = direction
		player.is_injured = false
		player.off_field = false
		player.set_body_state(PlayerStates.IDLE)
		player.velocity = Vector2.ZERO
		player.set_move_command(Vector2.ZERO, 0.0)
		_apply_attributes(player, {})
		var park: Vector2 = MatchConstants.BRK_TEST_PARK_START_M + Vector2(
			float(park_index) * MatchConstants.BRK_TEST_PARK_SPACING_M, 0.0
		)
		player.global_position = PitchModel.meters_to_px(park)
		# Fixture option: parked (unlisted) players are out of play, e.g. for BRK-07 timeouts.
		player.is_injured = bool(fixture.get("parkedOutOfPlay", false))
		park_index += 1
	var carrier_data: Dictionary = fixture["carrier"]
	var carrier: RugbyPlayer = _player(attack_team, int(carrier_data.get("positionNumber", 12)))
	_place(carrier, carrier_data, attack_dir)
	var tackler: RugbyPlayer
	if fixture.has("tackler"):
		var tackler_data: Dictionary = fixture["tackler"]
		tackler = _player(defense_team, int(tackler_data.get("positionNumber", 7)))
		_place(tackler, tackler_data, -attack_dir)
	var chasers: Array[RugbyPlayer] = []
	for data: Dictionary in fixture.get("defenders", []):
		var defender: RugbyPlayer = _player(defense_team, int(data["positionNumber"]))
		_place(defender, data, -attack_dir)
		chasers.append(defender)
	for data: Dictionary in fixture.get("players", []):
		var team: Team = attack_team if str(data.get("team", "attack")) == "attack" else defense_team
		var player: RugbyPlayer = _player(team, int(data["positionNumber"]))
		_place(player, data, attack_dir if team == attack_team else -attack_dir)
	var role: String = str(fixture.get("userRole", "attack"))
	var flow: TackleBreakdownFlow = controller.flow
	flow.reset(controller.simulation_tick)
	flow.user_control_enabled = role != "none"
	var user_side: String = defense_side if role == "defense" else attack_side
	if role == "none":
		user_side = "none"
	controller.user_team = user_side
	flow.set_options(
		user_side,
		bool(fixture.get("assistedRollAway", MatchConstants.ASSISTED_ROLL_AWAY_DEFAULT)),
		str(fixture.get("difficulty", "normal")),
		bool(fixture.get("blockRecoveryWhenOutnumbered", MatchConstants.BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED))
	)
	flow.tackle_system.force_success = bool(fixture.get("forceTackleSuccess", false))
	var scripted_tackle: bool = fixture.has("tackleAtS") and tackler != null
	if not scripted_tackle and tackler != null:
		chasers.push_front(tackler)
	if chasers.is_empty():
		flow.dev_defenders = null
	else:
		flow.dev_defenders = DevDefenderBehavior.new()
		flow.dev_defenders.configure(chasers, float(fixture.get("reactionS", MatchConstants.DEV_DEFENDER_REACTION_S)))
		flow.dev_defenders.drive_controlled = bool(fixture.get("autopilot", false))
	flow.dev_joiner = DevBreakdownJoiner.new()
	flow.dev_joiner.configure(fixture.get("joiners", []))
	controller.dev_give_ball_to(carrier)
	controller.team_in_possession = attack_side
	controller.is_defending = role == "defense"
	if role == "defense" and tackler != null:
		controller.set_controlled_player(tackler)
	elif role == "defense":
		controller.set_controlled_player(defense_team.players[0])
	else:
		controller.set_controlled_player(carrier)
	controller.dev_carrier_autorun = bool(carrier_data.get("run", true))
	var start_tick: int = controller.simulation_tick
	controller.scenario_start_tick = start_tick
	controller.scripted_joystick.clear()
	if role == "attack" and bool(carrier_data.get("run", true)):
		controller.input_source.set_joystick(Vector2(float(attack_dir), 0.0), MatchConstants.DEV_CARRIER_RUN_MAGNITUDE)
	if scripted_tackle:
		controller.scripted_tackle = {
			"tick": start_tick + SimTicks.from_seconds(float(fixture["tackleAtS"])),
			"tackler": tackler,
			"carrier": carrier
		}
	else:
		controller.scripted_tackle = {}
	for input: Dictionary in fixture.get("scriptedInputs", []):
		var tick: int = start_tick + SimTicks.from_seconds(float(input["atS"]))
		if input.has("joystick"):
			controller.scripted_joystick.append({
				"tick": tick,
				"direction": _vec(input["joystick"]),
				"magnitude": float(input.get("magnitude", 1.0))
			})
		if input.has("button"):
			controller.input_source.emit_button(str(input["button"]), true, tick)
			controller.input_source.emit_button(str(input["button"]), false, tick + 1)
	controller.scripted_events.clear()
	for event: Dictionary in fixture.get("events", []):
		var event_team: Team = attack_team if str(event.get("team", "attack")) == "attack" else defense_team
		controller.scripted_events.append({
			"tick": start_tick + SimTicks.from_seconds(float(event["atS"])),
			"player": _player(event_team, int(event["positionNumber"])),
			"action": str(event["action"])
		})
	controller.ball_position = carrier.global_position
	controller.set_camera_target_mode("ball")
	return true

# Snapshot used by the GUT runner and the dev overlay to compare against "expected".
static func result_snapshot(controller: MatchController) -> Dictionary:
	var flow: TackleBreakdownFlow = controller.flow
	var resolution: Dictionary = flow.breakdown.last_resolution
	var result: Dictionary = {
		"state": flow.state_machine.state,
		"tackleOutcome": str(flow.last_tackle_event.get("outcome", "")),
		"tackleTick": int(flow.last_tackle_event.get("tick", -1)) - controller.scenario_start_tick if not flow.last_tackle_event.is_empty() else -1,
		"possession": controller.team_in_possession,
		"controlled": controller.controlled_player.player_definition.position_number if controller.controlled_player != null else 0,
		"controlledTeam": controller.controlled_player.team_side if controller.controlled_player != null else "",
		"resolved": not resolution.is_empty(),
		"outcome": "",
		"pickerPosition": 0,
		"pickerTeam": "",
		"resolvedTick": -1,
		"breakdownTicks": -1,
		"recovererPosition": flow.breakdown.recoverer.player_definition.position_number if flow.breakdown.recoverer != null else 0,
		"rollRecord": flow.breakdown.roll_away_record.duplicate(),
		"tackleReason": str((flow.last_tackle_event.get("payload", {}) as Dictionary).get("reason", "")),
		"evade": flow.tackle_system.last_evade.duplicate(),
		"tackleProbability": snappedf(flow.tackle_system.last_probability, 0.0001),
		"tackleRoll": snappedf(flow.tackle_system.last_roll, 0.0001)
	}
	# Make tick stamps relative to the scenario start so repeated runs compare equal.
	var record: Dictionary = result["rollRecord"]
	if record.has("tick"):
		record["tick"] = int(record["tick"]) - controller.scenario_start_tick
	var evade: Dictionary = result["evade"]
	for key: String in ["contact_tick", "press_tick"]:
		if evade.has(key):
			evade[key] = int(evade[key]) - controller.scenario_start_tick
	if not resolution.is_empty():
		result["outcome"] = "turnover" if bool(resolution["turnover"]) else "recovered"
		result["pickerTeam"] = str(resolution["picker_team"])
		result["resolvedTick"] = int(resolution["tick"]) - controller.scenario_start_tick
		result["breakdownTicks"] = int(resolution["elapsed_ticks"])
		for player: RugbyPlayer in controller.players:
			if str(player.name) == str(resolution["picker_id"]):
				result["pickerPosition"] = player.player_definition.position_number
	return result

static func is_finished(controller: MatchController, fixture: Dictionary) -> bool:
	var flow: TackleBreakdownFlow = controller.flow
	var expected: Dictionary = fixture.get("expected", {})
	var expected_outcome: String = str(expected.get("outcome", "recovered"))
	if expected_outcome in ["made", "missed", "evaded"]:
		return not flow.last_tackle_event.is_empty()
	return not flow.breakdown.last_resolution.is_empty()

# Deterministic fixed-step drive for headless runs: players first, then the controller,
# matching the scene-tree physics order (Entities before MatchController).
static func step_ticks(controller: MatchController, ticks: int) -> void:
	var delta: float = 1.0 / float(MatchConstants.SIM_TICKS_PER_S)
	for _index: int in range(ticks):
		for player: RugbyPlayer in controller.players:
			player._physics_process(delta)
		controller._physics_process(delta)

static func freeze_scene_physics(controller: MatchController) -> void:
	controller.set_physics_process(false)
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)

# Runs a fixture to completion (or maxS) and returns the snapshot plus the tick count.
static func run_headless(controller: MatchController, fixture: Dictionary) -> Dictionary:
	if not apply(controller, fixture):
		return {"error": "apply failed"}
	var max_ticks: int = SimTicks.from_seconds(float(fixture.get("maxS", MatchConstants.BRK_TEST_DEFAULT_MAX_S)))
	var ticks: int = 0
	while ticks < max_ticks and not is_finished(controller, fixture):
		step_ticks(controller, 1)
		ticks += 1
	var snapshot: Dictionary = result_snapshot(controller)
	snapshot["ticksRun"] = ticks
	return snapshot

static func compare(expected: Dictionary, snapshot: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key: String in expected:
		if key == "rollInChannel":
			var record: Dictionary = snapshot.get("rollRecord", {})
			if record.is_empty() or bool(record["in_channel"]) != bool(expected[key]):
				problems.append("rollInChannel expected %s got %s" % [str(expected[key]), str(record)])
			continue
		if key == "outcome" and str(expected[key]) in ["made", "missed", "evaded"]:
			if str(snapshot["tackleOutcome"]) != str(expected[key]):
				problems.append("tackle outcome expected %s got %s" % [str(expected[key]), str(snapshot["tackleOutcome"])])
			continue
		if not snapshot.has(key):
			problems.append("unknown expected key " + key)
			continue
		var want: Variant = expected[key]
		var got: Variant = snapshot[key]
		if typeof(want) == TYPE_FLOAT or typeof(want) == TYPE_INT:
			if int(want) != int(got):
				problems.append("%s expected %s got %s" % [key, str(want), str(got)])
		elif str(want) != str(got):
			problems.append("%s expected %s got %s" % [key, str(want), str(got)])
	return problems

# DEV-04 Breakdown Test: builds a fixture-shaped config from the setup panel options.
# options: n_att, n_def (joiners), att_delay_s, def_delay_s, difficulty, attack_dir, block_flag,
#          user_role ("attack"|"defense"|"none"), assisted_roll_away, carrier_case
#          ("12" | "9" | "9_no_10"), joiner_mode ("run"|"instant"), seed.
static func build_test_config(options: Dictionary) -> Dictionary:
	var d: int = -1 if int(options.get("attack_dir", 1)) < 0 else 1
	var base_x: float = MatchConstants.BRK_TEST_CARRIER_START_M.x
	var base_y: float = MatchConstants.BRK_TEST_CARRIER_START_M.y
	var at: Callable = func(dx: float, dy: float) -> Array:
		return [base_x + dx * float(d), base_y + dy]
	var carrier_case: String = str(options.get("carrier_case", "12"))
	var carrier_number: int = 9 if carrier_case.begins_with("9") else 12
	var players: Array = [
		{"team": "attack", "positionNumber": 10, "positionM": at.call(-9.0, 6.0)},
		{"team": "attack", "positionNumber": 13, "positionM": at.call(-6.0, -7.0)}
	]
	if carrier_number != 9:
		players.append({"team": "attack", "positionNumber": 9, "positionM": at.call(-6.0, 2.0)})
	else:
		players.append({"team": "attack", "positionNumber": 12, "positionM": at.call(-5.0, 3.0)})
	if carrier_case == "9_no_10":
		players[0]["state"] = "injured"
	var joiners: Array = []
	var attack_numbers: Array[int] = [4, 5, 6, 7, 8]
	var defense_numbers: Array[int] = [1, 2, 3, 4, 5]
	var mode: String = str(options.get("joiner_mode", "run"))
	for index: int in range(mini(int(options.get("n_att", 1)), MatchConstants.BRK_TEST_MAX_JOINERS)):
		players.append({"team": "attack", "positionNumber": attack_numbers[index], "positionM": at.call(-5.0 - float(index), -3.0 + 1.5 * float(index))})
		joiners.append({"team": "attack", "positionNumber": attack_numbers[index], "atS": float(options.get("att_delay_s", MatchConstants.DEV_JOINER_DEFAULT_DELAY_S)) + 0.15 * float(index), "mode": mode})
	for index: int in range(mini(int(options.get("n_def", 2)), MatchConstants.BRK_TEST_MAX_JOINERS)):
		players.append({"team": "defense", "positionNumber": defense_numbers[index], "positionM": at.call(14.0 + float(index), -4.0 + 2.0 * float(index))})
		joiners.append({"team": "defense", "positionNumber": defense_numbers[index], "atS": float(options.get("def_delay_s", MatchConstants.DEV_JOINER_DEFAULT_DELAY_S)) + 0.15 * float(index), "mode": mode})
	return {
		"id": "breakdown-test",
		"requirement": "DEV-04",
		"seed": int(options.get("seed", 7)),
		"attackDir": d,
		"difficulty": str(options.get("difficulty", "normal")),
		"userRole": str(options.get("user_role", "attack")),
		"assistedRollAway": bool(options.get("assisted_roll_away", true)),
		"blockRecoveryWhenOutnumbered": bool(options.get("block_flag", MatchConstants.BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED)),
		"carrier": {"positionNumber": carrier_number, "positionM": at.call(0.0, 0.0), "run": true},
		"tackler": {"positionNumber": 7, "positionM": at.call(10.0, 1.0)},
		"defenders": [{"positionNumber": 6, "positionM": at.call(12.0, -4.0)}],
		"players": players,
		"joiners": joiners,
		"maxS": 30.0,
		"expected": {}
	}
