class_name MatchController
extends Node2D

signal input_event_received(event: Dictionary)
signal teams_spawned()
signal pass_status_changed(status: Dictionary)
signal ball_spilled(direction: String, team: String)
signal kick_status_changed(status: Dictionary)
signal kick_resolved(result: KickResult)
signal caught_on_full(player: RugbyPlayer, inside_own_22: bool)
# M6 referee hooks: every player who takes possession, and every pass at release.
signal ball_played(player: RugbyPlayer)
signal pass_launched(passer: RugbyPlayer, origin_px: Vector2, target_px: Vector2)

const DEV_RATINGS_PATH: String = "res://data/dev/nations.json"
const FORMATION_PATH: String = "res://data/formations/dev_static.json"
const STRESS_LOG_INTERVAL_FRAMES: int = 60

var entities_layer: Node2D
var camera: PitchCamera
var marker: UserMarker
var ball: Ball
var pass_target_marker: PassTargetMarker
var pass_debug_overlay: PassDebugOverlay
var kick_trajectory_overlay: KickTrajectoryOverlay
var match_definition: MatchDefinition
var match_payload: Dictionary
var players: Array[RugbyPlayer] = []
var home_team: Team
var away_team: Team
var controlled_player: RugbyPlayer
var input_source: InputSource = LiveInputSource.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var match_rng: MatchRng = MatchRng.new()
var dev_support_behavior: DevSupportBehavior = DevSupportBehavior.new()
var dev_chase_behavior: DevChaseBehavior = DevChaseBehavior.new()
var ball_position: Vector2
var simulation_tick: int = 0
var left_handed: bool = false
var controls_scale: float = 1.0
var is_defending: bool = false
var stress_mode: bool = false
var camera_target_mode: String = "ball"
var away_kit_swapped: bool = false
var pass_held: bool = false
var pass_started_tick: int = 0
var pass_hold_ticks: int = 0
var pass_selection: Dictionary = {}
var pass_receiver: RugbyPlayer
var pass_team_side: String = ""
var pass_distance_m: float = 0.0
var pass_speed_px_s_value: float = MatchConstants.PASS_SPEED_PX_S
var pass_accuracy_error_deg: float = 0.0
var pass_direction_px: Vector2 = Vector2.ZERO
var pass_defender_attempts: Dictionary = {}
var pass_last_outcome: String = "idle"
var pass_last_interception_probability: float = 0.0
var pass_last_catch_probability: float = 0.0
var pass_last_interception_roll: float = -1.0
var pass_last_catch_roll: float = -1.0
var kick_context: KickContext.Value = KickContext.Value.OPEN_PLAY
var kick_type: KickType.Value = KickType.Value.GRUBBER
var kick_mode_a_aiming: bool = false
var kick_mode_b_charging: bool = false
var kick_started_tick: int = 0
var kick_locked_power: float = 0.0
var kick_charge_value: float = 0.0
var kick_aim_direction: Vector2 = Vector2.RIGHT
var kick_origin_m: Vector2 = Vector2.ZERO
var kick_intended_target_m: Vector2 = Vector2.ZERO
var kick_accuracy_error_deg: float = 0.0
var kick_accuracy_roll_deg: float = 0.0
var kick_last_catch_roll: float = -1.0
var kick_last_contest_roll: float = -1.0
var kick_last_catch_probability: float = 0.0
var kick_last_contest_probability: float = 0.0
var kick_last_outcome: String = "idle"
var kick_last_result: KickResult
var kick_active_in_flight: bool = false
var kick_catch_resolved: bool = false
var kick_camera_active: bool = false
var kick_drop_pending: bool = false
# INP-02: a press that A/B used for SWITCH, MARK, DIVE or PICK UP also swallows its release.
var _a_press_consumed: bool = false
var _b_press_consumed: bool = false
# SCR-03 double-tap: a short B tap in drop-goal range waits for a possible second tap.
var drop_tap_pending: bool = false
var drop_tap_release_tick: int = -1
var drop_tap_hold_ticks: int = 0
var kick_drop_bounced: bool = false
var kick_drop_wait_ticks: int = 0
var kick_drop_kicker: RugbyPlayer
var kick_windup_ticks_remaining: int = 0
var kick_pending_launch: Dictionary = {}
var kick_test_active: bool = false
var kick_test_difficulty: String = "normal"
var kick_test_conversion_distance_m: float = MatchConstants.KICK_CONV_DEFAULT_D_M
var kick_test_grounding_y_m: float = MatchConstants.GOAL_POST_CENTER_Y_M
var kick_test_context: KickContext.Value = KickContext.Value.OPEN_PLAY
var kick_test_chase_enabled: bool = false
var _kick_audio_player: AudioStreamPlayer
var _last_joystick: Vector2 = Vector2.ZERO
var _pickup_ready_tick: int = 0
var _last_zone_signal: String = ""
var dev_support_enabled: bool = false
var active_passing_scenario: Dictionary = {}
var last_update_usec: int = 0
var average_update_usec: float = 0.0
var worst_update_usec: int = 0
var _update_sample_count: int = 0
var _stress_frame_count: int = 0
var _last_replay_path: String = ""
var _sprite_frames: SpriteFrames
# M4: possession, per-team attack direction, and the tackle/breakdown flow (PRD 7.3, 7.11).
var flow: TackleBreakdownFlow
var team_in_possession: String = ""
var attack_dir_by_team: Dictionary = {"home": 1, "away": -1}
var user_team: String = "home"
# CTL-01 guard: attempts to give the user an opponent (should stay 0; checked by tests).
var rejected_control_switches: int = 0
var dev_carrier_autorun: bool = false
var scenario_start_tick: int = 0
var scripted_joystick: Array[Dictionary] = []
var scripted_tackle: Dictionary = {}
var scripted_events: Array[Dictionary] = []
# M5: match flow (clock, restarts, scoring) and the set-piece ball lock.
var match_flow: MatchFlow
var set_piece_ball_lock: bool = false
# One-shot: the next launched kick flies exactly at its target (CPU goal kicks whose outcome
# was already rolled with KickModel.cpu_goal_probability).
var next_kick_exact: bool = false
# M6: the RefereeManager (only active inside a real match) and a dev switch that lets a
# fixture throw a forward pass to exercise the INF-04 safeguard (PAS-06 normally clamps it).
var referee: RefereeManager
var dev_allow_forward_pass: bool = false

func configure(
	entity_node: Node2D,
	pitch_camera: PitchCamera,
	user_marker: UserMarker,
	ball_node: Ball,
	trajectory_overlay: KickTrajectoryOverlay = null
) -> void:
	entities_layer = entity_node
	camera = pitch_camera
	marker = user_marker
	ball = ball_node
	kick_trajectory_overlay = trajectory_overlay
	_kick_audio_player = AudioStreamPlayer.new()
	_kick_audio_player.name = "KickThump"
	_kick_audio_player.stream = _make_kick_sfx()
	_kick_audio_player.volume_db = -8.0
	add_child(_kick_audio_player)
	ball_position = PitchModel.meters_to_px(MatchConstants.PLACEHOLDER_BALL_M)
	ball.global_position = ball_position
	_sprite_frames = PlayerSpriteFactory.build_frames(PlayerSpriteFactory.load_texture())
	flow = TackleBreakdownFlow.new()
	flow.configure(self)
	match_flow = MatchFlow.new()
	match_flow.configure(self)
	pass_target_marker = PassTargetMarker.new()
	pass_target_marker.name = "PassTargetMarker"
	pass_target_marker.z_index = 15
	entities_layer.add_child(pass_target_marker)
	pass_debug_overlay = PassDebugOverlay.new()
	pass_debug_overlay.name = "PassDebugOverlay"
	pass_debug_overlay.z_index = 16
	entities_layer.add_child(pass_debug_overlay)

func handle_envelope(envelope: Dictionary, use_dev_ratings: bool = true) -> void:
	match envelope.get("type", ""):
		"match.start":
			if typeof(envelope.get("payload")) != TYPE_DICTIONARY:
				push_error("PLY-05: match.start payload must be an object")
				return
			load_match(envelope["payload"], use_dev_ratings)
		"settings.update":
			apply_settings(envelope.get("payload", {}))

func load_match(payload: Dictionary, use_dev_ratings: bool = false) -> bool:
	var parsed_match: MatchDefinition = MatchDefinition.from_dictionary(payload)
	if parsed_match == null:
		return false
	match_definition = parsed_match
	match_payload = payload.duplicate(true)
	rng.seed = match_definition.seed
	match_rng.configure(rng)
	simulation_tick = 0
	_reset_pass_state()
	_reset_kick_state()
	if use_dev_ratings and not _apply_development_ratings():
		return false
	_clear_teams()
	var home_positions: Dictionary = FormationLoader.load_positions(
		FORMATION_PATH, 1, MatchConstants.FORMATION_HOME_ANCHOR_M
	)
	var away_positions: Dictionary = FormationLoader.load_positions(
		FORMATION_PATH, -1, MatchConstants.FORMATION_AWAY_ANCHOR_M
	)
	if home_positions.size() != 15 or away_positions.size() != 15:
		return false
	var home_primary: Color = match_definition.home.primary_color
	var home_secondary: Color = match_definition.home.secondary_color
	away_kit_swapped = KitContrast.requires_swap(home_primary, match_definition.away.primary_color)
	var away_primary: Color = match_definition.away.primary_color
	var away_secondary: Color = match_definition.away.secondary_color
	if away_kit_swapped:
		away_primary = match_definition.away.secondary_color
		away_secondary = match_definition.away.primary_color
	home_team = Team.new()
	home_team.name = "HomeTeam"
	add_child(home_team)
	home_team.spawn(
		match_definition.home, "home", 1,
		home_positions, entities_layer, _sprite_frames, home_primary, home_secondary
	)
	away_team = Team.new()
	away_team.name = "AwayTeam"
	add_child(away_team)
	away_team.spawn(
		match_definition.away, "away", -1,
		away_positions, entities_layer, _sprite_frames, away_primary, away_secondary
	)
	players.append_array(home_team.players)
	players.append_array(away_team.players)
	var initial_position: int = 10
	if match_definition.user_side == "away":
		initial_position += 15
	user_team = match_definition.user_side
	set_controlled_player(players[initial_position])
	is_defending = false
	attack_dir_by_team = {"home": 1, "away": -1}
	team_in_possession = controlled_player.team_side
	dev_carrier_autorun = false
	if match_flow != null:
		match_flow.stop()
	if flow != null:
		flow.dev_defenders = null
		flow.dev_joiner = null
		flow.set_options(user_team, MatchConstants.ASSISTED_ROLL_AWAY_DEFAULT, "normal", MatchConstants.BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED)
		flow.reset(0)
	if ball == null:
		push_error("CTL-02: MatchController requires a Ball entity")
		return false
	ball.reset_for_match(PitchModel.meters_to_px(MatchConstants.PLACEHOLDER_BALL_M))
	ball.carry_by(controlled_player, false)
	ball_position = controlled_player.global_position
	ball.set_zone(PitchModel.zone_at(PitchModel.px_to_m(ball_position)))
	_last_zone_signal = ball.previous_zone()
	_update_camera_target()
	teams_spawned.emit()
	return true

func apply_settings(settings: Variant) -> void:
	if typeof(settings) != TYPE_DICTIONARY:
		push_error("INP-06: settings.update payload must be an object")
		return
	if settings.has("leftHanded"):
		if typeof(settings["leftHanded"]) != TYPE_BOOL:
			push_error("INP-06: leftHanded setting must be boolean")
			return
		left_handed = settings["leftHanded"]
	if settings.has("controlsScale"):
		var scale_type: int = typeof(settings["controlsScale"])
		if scale_type != TYPE_INT and scale_type != TYPE_FLOAT:
			push_error("INP-06: controlsScale setting must be numeric")
			return
		controls_scale = clampf(
			float(settings["controlsScale"]),
			MatchConstants.CONTROLS_SCALE_MIN,
			MatchConstants.CONTROLS_SCALE_MAX
		)

func _physics_process(delta: float) -> void:
	if players.is_empty():
		return
	_apply_scripted_dev_input()
	var command: Dictionary = input_source.command_for_tick(simulation_tick)
	if match_flow != null and match_flow.sub_menu_open:
		# SUB-02: paused for the substitutions menu; input is consumed, nobody moves.
		match_flow.step(simulation_tick)
		simulation_tick += 1
		return
	var move: Dictionary = command["move"]
	_last_joystick = Vector2(float(move["x"]), float(move["y"]))
	for event: Dictionary in command["buttons"]:
		input_event_received.emit(event)
		var pressed: bool = bool(event["pressed"])
		var event_tick: int = int(event["tick"])
		# INP-02 (two contextual buttons): A = PASS / SWITCH / MARK / PICK UP, B = KICK / DIVE.
		if event["button"] == "pass":
			if pressed:
				_a_press_consumed = flow.handle_a_press(event_tick)
				if not _a_press_consumed:
					_handle_pass_button(true, event_tick)
			elif _a_press_consumed:
				_a_press_consumed = false
			else:
				_handle_pass_button(false, event_tick)
		elif event["button"] == "kick":
			if pressed:
				_b_press_consumed = flow.handle_b_press(event_tick)
				if not _b_press_consumed:
					_handle_kick_button(true, event_tick)
			elif _b_press_consumed:
				_b_press_consumed = false
			else:
				_handle_kick_button(false, event_tick)
		elif event["button"] == "tap" and pressed:
			# INP-04: a screen tap pushes in a scrum or adds a player to a ruck.
			if match_flow == null or not match_flow.register_scrum_tap():
				flow.handle_tap(event_tick)
	var magnitude: float = float(move["magnitude"])
	if stress_mode:
		for player: RugbyPlayer in players:
			var stress_direction: Vector2 = Vector2(
				rng.randf_range(-1.0, 1.0),
				rng.randf_range(-1.0, 1.0)
			)
			var stress_magnitude: float = rng.randf_range(0.35, 1.0)
			player.set_move_command(stress_direction, stress_magnitude)
	else:
		if _kick_input_holds_player():
			controlled_player.set_move_command(Vector2.ZERO, 0.0)
		else:
			controlled_player.set_move_command(_last_joystick, magnitude)
	if pass_held:
		pass_hold_ticks = maxi(simulation_tick - pass_started_tick, 0)
		_refresh_pass_preview(float(pass_hold_ticks) / MatchConstants.PLAYER_SIMULATION_HZ)
	_step_drop_tap()
	if kick_mode_a_aiming:
		_update_kick_aim()
	elif kick_mode_b_charging:
		_update_kick_charge()
	if kick_windup_ticks_remaining > 0:
		kick_windup_ticks_remaining -= 1
		if kick_windup_ticks_remaining == 0:
			_execute_pending_kick()
	if kick_test_chase_enabled and kick_active_in_flight and kick_last_result != null:
		dev_chase_behavior.update(
			self,
			PitchModel.meters_to_px(kick_last_result.landing_point_m)
		)
	if dev_support_enabled:
		dev_support_behavior.update(self)
	if dev_carrier_autorun and ball.carrier != null and ball.carrier != controlled_player:
		ball.carrier.set_move_command(Vector2(float(ball.carrier.attack_dir), 0.0), MatchConstants.DEV_CARRIER_RUN_MAGNITUDE)
	flow.step(simulation_tick, delta)
	_advance_ball(delta)
	match_flow.step(simulation_tick)
	# M7: AI commands are set last so they win over anything earlier in the tick.
	if match_flow.enabled:
		match_flow.ai.update()
	if kick_drop_pending:
		_advance_drop_goal_window()
	simulation_tick += 1

# DEV-05 breakdown fixtures: tick-exact joystick changes and a scripted tackle start.
func _apply_scripted_dev_input() -> void:
	for entry: Dictionary in scripted_joystick:
		if int(entry["tick"]) == simulation_tick:
			input_source.set_joystick(entry["direction"], float(entry["magnitude"]))
	if not scripted_tackle.is_empty() and int(scripted_tackle["tick"]) <= simulation_tick:
		var tackler: RugbyPlayer = scripted_tackle["tackler"]
		var carrier: RugbyPlayer = scripted_tackle["carrier"]
		if flow.start_tackle(tackler, carrier, simulation_tick):
			scripted_tackle.clear()
	for entry: Dictionary in scripted_events:
		if int(entry["tick"]) != simulation_tick:
			continue
		var target: RugbyPlayer = entry["player"]
		if str(entry["action"]) == "ground":
			target.set_body_state(PlayerStates.GROUNDED_TACKLED)
		elif str(entry["action"]) == "injure":
			target.is_injured = true

func _handle_pass_button(pressed: bool, event_tick: int) -> void:
	# TCH-04: during a user lineout the PASS hold chooses the jumper.
	if match_flow != null and match_flow.wants_pass_input():
		match_flow.handle_pass_button(pressed, event_tick)
		return
	if match_flow != null and match_flow.blocks_play_input() and not pass_held:
		return
	if pressed:
		if (
			kick_mode_a_aiming
			or kick_mode_b_charging
			or kick_drop_pending
			or kick_windup_ticks_remaining > 0
			or ball.state != MatchConstants.BALL_STATE_CARRIED
			or ball.carrier != controlled_player
			or not controlled_player.can_handle_ball()
		):
			_emit_pass_status({"state": "unavailable", "message": "PASS unavailable"})
			return
		pass_held = true
		pass_started_tick = event_tick
		pass_hold_ticks = 0
		pass_last_outcome = "aiming"
		_refresh_pass_preview(0.0)
		return
	if not pass_held:
		return
	var hold_duration_s: float = (
		maxi(event_tick - pass_started_tick, 0)
		/ float(MatchConstants.PLAYER_SIMULATION_HZ)
	)
	pass_held = false
	pass_hold_ticks = roundi(hold_duration_s * MatchConstants.PLAYER_SIMULATION_HZ)
	_refresh_pass_preview(hold_duration_s)
	if pass_selection.is_empty() or bool(pass_selection.get("cancelled", true)):
		pass_last_outcome = "cancelled"
		_hide_pass_preview()
		_emit_pass_status({
			"state": "cancelled",
			"message": "NO PASS — ball retained",
			"hold_duration_s": hold_duration_s,
			"selection": pass_selection
		})
		return
	var passer: RugbyPlayer = ball.carrier
	if not _launch_pass(passer, pass_selection):
		pass_last_outcome = "cancelled"
		_emit_pass_status({"state": "cancelled", "message": "NO PASS — ball retained"})

func _refresh_pass_preview(hold_duration_s: float) -> void:
	if ball.carrier == null:
		return
	var passer: RugbyPlayer = ball.carrier
	pass_selection = PassingSystem.select_target(
		passer.passing_candidate_data(),
		_passing_candidates(),
		Vector2(float(passer.attack_dir), 0.0),
		_last_joystick,
		hold_duration_s
	)
	var selected_data: Dictionary = pass_selection.get("target", {})
	var selected_player: RugbyPlayer = selected_data.get("player") as RugbyPlayer
	pass_target_marker.set_target(selected_player, not selected_data.is_empty())
	var requested_distance: float = float(pass_selection.get("requested_distance_m", 0.0))
	var aim_direction: Vector2 = pass_selection.get("aim_direction", Vector2.DOWN)
	pass_debug_overlay.set_preview(
		pass_held,
		passer.global_position,
		Vector2(float(passer.attack_dir), 0.0),
		aim_direction,
		requested_distance,
		float(pass_selection.get("cone_degrees", MatchConstants.PASS_CONE_DEG)),
		pass_selection.get("candidates", [])
	)
	_emit_pass_status({
		"state": "holding" if pass_held else "preview",
		"hold_duration_s": hold_duration_s,
		"requested_distance_m": requested_distance,
		"target_id": str(pass_selection.get("target_id", "")),
		"target": selected_player,
		"selection": pass_selection
	})

func _launch_pass(passer: RugbyPlayer, selection: Dictionary) -> bool:
	if (
		kick_mode_a_aiming
		or kick_mode_b_charging
		or kick_drop_pending
		or kick_windup_ticks_remaining > 0
		or passer == null
		or passer.state != MatchConstants.BALL_CARRYING_STATE
		or ball.carrier != passer
		or not passer.can_handle_ball()
	):
		push_error("PAS-05: Passing requires a standing carrier")
		return false
	var target_data: Dictionary = selection.get("target", {})
	var receiver: RugbyPlayer = target_data.get("player") as RugbyPlayer
	if receiver == null or not receiver.can_handle_ball():
		push_error("PAS-02/06: PassingSystem returned an ineligible receiver")
		return false
	var attributes: Dictionary = passer.player_definition.attributes()
	pass_distance_m = float(selection.get("target_distance_m", 0.0))
	pass_accuracy_error_deg = PassingSystem.accuracy_error_degrees(
		pass_distance_m,
		float(attributes["passing"])
	)
	var origin_px: Vector2 = passer.global_position
	var target_px: Vector2 = receiver.global_position
	var target_delta: Vector2 = target_px - origin_px
	var error_degrees: float = match_rng.randf_range(
		-pass_accuracy_error_deg,
		pass_accuracy_error_deg
	)
	var accurate_target_px: Vector2 = origin_px + target_delta.rotated(deg_to_rad(error_degrees))
	var forward_component: float = (
		accurate_target_px.x - origin_px.x
	) * float(passer.attack_dir)
	if forward_component > MatchConstants.PASS_FORWARD_TOLERANCE_PX and not dev_allow_forward_pass:
		accurate_target_px.x = (
			origin_px.x
			+ float(passer.attack_dir) * MatchConstants.PASS_FORWARD_TOLERANCE_PX
		)
	pass_direction_px = (accurate_target_px - origin_px).normalized()
	var speed_px_s: float = PassingSystem.pass_speed_px_s(
		pass_distance_m,
		float(attributes["passing"])
	)
	pass_speed_px_s_value = speed_px_s
	var duration_s: float = maxf(
		accurate_target_px.distance_to(origin_px) / speed_px_s,
		MatchConstants.BALL_FLIGHT_MIN_DURATION_S
	)
	var apex_m: float = clampf(
		MatchConstants.PASS_APEX_BASE_M
			+ pass_distance_m * MatchConstants.PASS_APEX_DISTANCE_SCALE_M,
		MatchConstants.PASS_APEX_BASE_M,
		MatchConstants.PASS_APEX_MAX_M
	)
	if not ball.release_to(accurate_target_px, apex_m, duration_s):
		return false
	pass_launched.emit(passer, origin_px, accurate_target_px)
	pass_receiver = receiver
	pass_team_side = passer.team_side
	# CTL-01: only the user's own passes hand control to the receiver (a CPU pass used to give
	# the user the CPU receiver; playtest 2026-12-29).
	if controls_side(receiver.team_side):
		set_controlled_player(receiver)
	pass_defender_attempts.clear()
	pass_last_interception_probability = 0.0
	pass_last_catch_probability = 0.0
	pass_last_interception_roll = -1.0
	pass_last_catch_roll = -1.0
	pass_last_outcome = "in_flight"
	_pickup_ready_tick = simulation_tick + MatchConstants.BALL_PICKUP_COOLDOWN_TICKS
	pass_target_marker.set_target(null, false)
	pass_debug_overlay.set_preview(false, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, 0.0, MatchConstants.PASS_CONE_DEG, [])
	_emit_pass_status({
		"state": "in_flight",
		"message": "Pass to %s" % receiver.player_definition.player_name,
		"target": receiver,
		"distance_m": pass_distance_m,
		"accuracy_error_deg": pass_accuracy_error_deg,
		"duration_s": duration_s,
		"apex_m": apex_m
	})
	return true

func request_pass(
	passer: RugbyPlayer,
	target_distance_m: float,
	direction: Vector2
) -> bool:
	if (
		kick_mode_a_aiming
		or kick_mode_b_charging
		or kick_drop_pending
		or kick_windup_ticks_remaining > 0
		or passer == null
		or passer != ball.carrier
		or passer.state != MatchConstants.BALL_CARRYING_STATE
	):
		return false
	var result: Dictionary = PassingSystem.request_pass(
		passer.passing_candidate_data(),
		_passing_candidates(),
		Vector2(float(passer.attack_dir), 0.0),
		target_distance_m,
		direction
	)
	if bool(result.get("cancelled", true)):
		return false
	return _launch_pass(passer, result)

func _handle_kick_button(pressed: bool, event_tick: int) -> void:
	if pressed:
		if drop_tap_pending:
			# SCR-03: the second tap of a double-tap inside range drops for goal.
			drop_tap_pending = false
			if (
				event_tick - drop_tap_release_tick <= SimTicks.from_seconds(MatchConstants.KICK_DOUBLE_TAP_S)
				and is_drop_goal_available(controlled_player)
			):
				start_drop_goal(controlled_player)
				return
		if match_flow != null and match_flow.blocks_new_kick() and not kick_mode_a_aiming:
			return
		if pass_held or ball.carrier != controlled_player:
			_emit_kick_status({
				"state": "cancelled",
				"message": "KICK unavailable while PASS is held or without possession"
			})
			return
		if kick_mode_a_aiming or kick_mode_b_charging or kick_windup_ticks_remaining > 0:
			return
		if kick_context != KickContext.Value.OPEN_PLAY:
			_start_mode_a_aiming(controlled_player, kick_context, kick_drop_bounced)
		else:
			_start_mode_b_charge(controlled_player)
		return
	if kick_mode_a_aiming:
		_lock_meter_power(event_tick)
	elif kick_mode_b_charging:
		var hold_ticks: int = maxi(event_tick - kick_started_tick, 0)
		if (
			hold_ticks <= SimTicks.from_seconds(MatchConstants.KICK_TAP_MAX_HOLD_S)
			and is_drop_goal_available(ball.carrier)
		):
			# SCR-03: wait KICK_DOUBLE_TAP_S for a second tap before kicking this short one.
			kick_mode_b_charging = false
			drop_tap_pending = true
			drop_tap_release_tick = event_tick
			drop_tap_hold_ticks = hold_ticks
			return
		_release_charge_kick(event_tick)

# SCR-03: no second tap came: the short tap kicks as it would have (same charge).
func _step_drop_tap() -> void:
	if not drop_tap_pending:
		return
	if simulation_tick - drop_tap_release_tick <= SimTicks.from_seconds(MatchConstants.KICK_DOUBLE_TAP_S):
		return
	drop_tap_pending = false
	if _start_mode_b_charge(controlled_player):
		kick_started_tick = simulation_tick - drop_tap_hold_ticks
		_release_charge_kick(simulation_tick)
	else:
		interrupt_kick()

func _start_mode_a_aiming(
	kicker: RugbyPlayer,
	context: KickContext.Value,
	bounced_before_strike: bool = false
) -> bool:
	if not _is_standing_carrier(kicker) or pass_held:
		_emit_kick_status({"state": "cancelled", "message": "Placed kick needs a standing carrier"})
		return false
	kick_context = context
	kick_drop_bounced = bounced_before_strike
	kick_mode_a_aiming = true
	kick_mode_b_charging = false
	kick_started_tick = simulation_tick
	kick_locked_power = 0.0
	kick_type = KickType.Value.PLACE
	kick_aim_direction = _default_kick_aim(kicker, context)
	kick_origin_m = PitchModel.px_to_m(kicker.global_position)
	kick_last_outcome = "aiming"
	camera.set_kick_zoom(true)
	camera.set_target(ball)
	_update_kick_aim()
	return true

func _start_mode_b_charge(kicker: RugbyPlayer) -> bool:
	if pass_held or not _is_standing_carrier(kicker):
		_emit_kick_status({
			"state": "cancelled",
			"message": "KIK-32: Kicking requires a standing carrier; PASS and KICK are exclusive"
		})
		return false
	kick_context = KickContext.Value.OPEN_PLAY
	kick_drop_bounced = false
	kick_mode_b_charging = true
	kick_mode_a_aiming = false
	kick_started_tick = simulation_tick
	kick_charge_value = 0.0
	kick_type = KickType.Value.GRUBBER
	kick_aim_direction = _default_kick_aim(kicker, kick_context)
	kick_origin_m = PitchModel.px_to_m(kicker.global_position)
	kick_last_outcome = "charging"
	camera.set_kick_zoom(true)
	camera.set_target(ball)
	_update_kick_charge()
	return true

func _update_kick_aim() -> void:
	if not _is_standing_carrier(ball.carrier):
		interrupt_kick()
		return
	var kicker: RugbyPlayer = ball.carrier
	if kick_context == KickContext.Value.CONVERSION:
		kick_test_conversion_distance_m = clampf(
			kick_test_conversion_distance_m
				+ _last_joystick.x
				* MatchConstants.KICK_CONV_ADJUST_MPS
				/ MatchConstants.PLAYER_SIMULATION_HZ,
			MatchConstants.KICK_CONV_MIN_D_M,
			MatchConstants.KICK_CONV_MAX_D_M
		)
		var grounding_m: Vector2 = Vector2(
			PitchModel.opp_try_line_x(Vector2(float(kicker.attack_dir), 0.0)),
			kick_test_grounding_y_m
		)
		var conversion_spot_m: Vector2 = KickModel.conversion_spot(
			grounding_m,
			kicker.attack_dir,
			kick_test_conversion_distance_m
		)
		kicker.global_position = PitchModel.meters_to_px(conversion_spot_m)
		ball.update_carried_position()
		kick_origin_m = conversion_spot_m
	elif _last_joystick.length() >= MatchConstants.JOY_DEADZONE:
		kick_aim_direction = _joystick_direction_in_meters()
	var elapsed_s: float = (
		float(simulation_tick - kick_started_tick)
		/ MatchConstants.PLAYER_SIMULATION_HZ
	)
	var value: float = KickModel.meter_value(elapsed_s, float(kicker.player_definition.kicking))
	kick_intended_target_m = KickModel.target_for_direction(
		kick_origin_m,
		kick_aim_direction,
		value * KickModel.max_range_m(float(kicker.player_definition.kicking))
	)
	_update_kick_trajectory(value, kick_type, kicker)
	_emit_kick_status({
		"state": "aiming",
		"value": value,
		"locked": false,
		"charge_mode": false,
		"type_label": "PLACE / %s" % KickContext.display_name(kick_context)
	})

func _update_kick_charge() -> void:
	if not _is_standing_carrier(ball.carrier):
		interrupt_kick()
		return
	var kicker: RugbyPlayer = ball.carrier
	if _last_joystick.length() >= MatchConstants.JOY_DEADZONE:
		kick_aim_direction = _joystick_direction_in_meters()
	var elapsed_s: float = (
		float(simulation_tick - kick_started_tick)
		/ MatchConstants.PLAYER_SIMULATION_HZ
	)
	kick_charge_value = KickModel.charge_value(elapsed_s)
	kick_type = KickModel.charge_type(kick_charge_value)
	kick_origin_m = PitchModel.px_to_m(kicker.global_position)
	kick_intended_target_m = KickModel.target_for_direction(
		kick_origin_m,
		kick_aim_direction,
		KickModel.distance_for_charge(
			kick_charge_value,
			float(kicker.player_definition.kicking)
		)
	)
	_update_kick_trajectory(kick_charge_value, kick_type, kicker)
	_emit_kick_status({
		"state": "charging",
		"value": kick_charge_value,
		"locked": false,
		"charge_mode": true,
		"type_label": KickType.display_name(kick_type)
	})

func _update_kick_trajectory(value: float, type: KickType.Value, kicker: RugbyPlayer) -> void:
	if kick_trajectory_overlay == null:
		return
	var distance_m: float = kick_origin_m.distance_to(kick_intended_target_m)
	var accuracy: float = KickModel.accuracy_error_degrees(
		value,
		distance_m,
		float(kicker.player_definition.kicking),
		str(match_payload.get("difficulty", "normal"))
	)
	kick_trajectory_overlay.set_preview(
		kick_origin_m,
		kick_intended_target_m,
		KickModel.apex_height_m(type),
		accuracy,
		type == KickType.Value.GRUBBER
	)

func _lock_meter_power(event_tick: int) -> void:
	if not _is_standing_carrier(ball.carrier):
		interrupt_kick()
		return
	var kicker: RugbyPlayer = ball.carrier
	kick_locked_power = KickModel.meter_value(
		float(maxi(event_tick - kick_started_tick, 0))
		/ MatchConstants.PLAYER_SIMULATION_HZ,
		float(kicker.player_definition.kicking)
	)
	kick_mode_a_aiming = false
	kick_origin_m = PitchModel.px_to_m(kicker.global_position)
	kick_intended_target_m = KickModel.target_for_direction(
		kick_origin_m,
		kick_aim_direction,
		kick_locked_power * KickModel.max_range_m(float(kicker.player_definition.kicking))
	)
	_queue_kick_launch(
		kicker,
		kick_intended_target_m,
		kick_locked_power,
		KickType.Value.PLACE,
		kick_context,
		kick_drop_bounced
	)
	_emit_kick_status({
		"state": "locked",
		"value": kick_locked_power,
		"locked": true,
		"charge_mode": false,
		"type_label": "PLACE / %s" % KickContext.display_name(kick_context),
		"message": "Power locked at %.0f%%" % (kick_locked_power * 100.0)
	})

func _release_charge_kick(event_tick: int) -> void:
	if not _is_standing_carrier(ball.carrier):
		interrupt_kick()
		return
	var kicker: RugbyPlayer = ball.carrier
	var elapsed_s: float = (
		float(maxi(event_tick - kick_started_tick, 0))
		/ MatchConstants.PLAYER_SIMULATION_HZ
	)
	kick_charge_value = KickModel.charge_value(elapsed_s)
	kick_type = KickModel.charge_type(kick_charge_value)
	kick_origin_m = PitchModel.px_to_m(kicker.global_position)
	kick_intended_target_m = KickModel.target_for_direction(
		kick_origin_m,
		kick_aim_direction,
		KickModel.distance_for_charge(
			kick_charge_value,
			float(kicker.player_definition.kicking)
		)
	)
	kick_mode_b_charging = false
	_queue_kick_launch(
		kicker,
		kick_intended_target_m,
		kick_charge_value,
		kick_type,
		KickContext.Value.OPEN_PLAY,
		false
	)
	_emit_kick_status({
		"state": "locked",
		"value": kick_charge_value,
		"locked": true,
		"charge_mode": true,
		"type_label": KickType.display_name(kick_type),
		"message": "%s at %.0f%%" % [
			KickType.display_name(kick_type),
			kick_charge_value * 100.0
		]
	})

func _queue_kick_launch(
	kicker: RugbyPlayer,
	target_m: Vector2,
	power: float,
	type: KickType.Value,
	context: KickContext.Value,
	bounced_before_strike: bool
) -> void:
	kick_pending_launch = {
		"kicker": kicker,
		"target_m": target_m,
		"power": power,
		"type": type,
		"context": context,
		"bounced": bounced_before_strike
	}
	kick_windup_ticks_remaining = ceili(
		MatchConstants.KICK_CONTACT_DELAY_S * MatchConstants.PLAYER_SIMULATION_HZ
	)
	var animation_name: String = (
		"kick_drop"
		if context == KickContext.Value.DROP_GOAL
		else "kick_place"
		if type == KickType.Value.PLACE
		else "kick_punt"
	)
	kicker.play_kick_animation(animation_name)
	kick_last_outcome = "windup"

func _execute_pending_kick() -> void:
	if kick_pending_launch.is_empty():
		return
	var pending: Dictionary = kick_pending_launch
	kick_pending_launch = {}
	_launch_kick(
		pending["kicker"],
		pending["target_m"],
		float(pending["power"]),
		pending["type"],
		pending["context"],
		bool(pending["bounced"])
	)

func request_kick(
	kicker: RugbyPlayer,
	type: KickType.Value,
	target_m: Vector2,
	context: KickContext.Value
) -> bool:
	if (
		pass_held
		or kick_mode_a_aiming
		or kick_mode_b_charging
		or not _is_standing_carrier(kicker)
	):
		return false
	var origin_m: Vector2 = PitchModel.px_to_m(kicker.global_position)
	var target_delta: Vector2 = target_m - origin_m
	var range_m: float = KickModel.max_range_m(float(kicker.player_definition.kicking))
	var distance_m: float = minf(target_delta.length(), range_m)
	var direction: Vector2 = target_delta.normalized() if not target_delta.is_zero_approx() else _default_kick_aim(kicker, context)
	var clamped_target_m: Vector2 = KickModel.target_for_direction(origin_m, direction, distance_m)
	return _launch_kick(
		kicker,
		clamped_target_m,
		distance_m / range_m,
		type,
		context,
		kick_drop_bounced
	)

func _launch_kick(
	kicker: RugbyPlayer,
	target_m: Vector2,
	power: float,
	type: KickType.Value,
	context: KickContext.Value,
	bounced_before_strike: bool
) -> bool:
	if not _is_standing_carrier(kicker):
		push_error("KIK-32: Kick launch requires a standing ball carrier")
		return false
	var origin_m: Vector2 = PitchModel.px_to_m(kicker.global_position)
	var intended_delta_m: Vector2 = target_m - origin_m
	var distance_m: float = intended_delta_m.length()
	if intended_delta_m.is_zero_approx():
		intended_delta_m = _default_kick_aim(kicker, context)
	var accuracy_max_deg: float = KickModel.accuracy_error_degrees(
		power,
		distance_m,
		float(kicker.player_definition.kicking),
		str(match_payload.get("difficulty", "normal"))
	)
	kick_accuracy_error_deg = accuracy_max_deg
	kick_accuracy_roll_deg = (
		match_rng.randf_range(-accuracy_max_deg, accuracy_max_deg)
		if accuracy_max_deg > 0.0 and not next_kick_exact
		else 0.0
	)
	next_kick_exact = false
	var actual_landing_m: Vector2 = origin_m + intended_delta_m.normalized().rotated(
		deg_to_rad(kick_accuracy_roll_deg)
	) * distance_m
	var apex_m: float = KickModel.apex_height_m(type)
	var flight_time_s: float = KickModel.flight_time_s(distance_m, type)
	var actual_target_px: Vector2 = PitchModel.meters_to_px(actual_landing_m)
	var flight_apex_m: float = (
		MatchConstants.BALL_GRUBBER_HOP_HEIGHT_M
		if type == KickType.Value.GRUBBER
		else apex_m
	)
	var started: bool = false
	if ball.state == MatchConstants.BALL_STATE_CARRIED and ball.carrier == kicker:
		started = ball.release_to(
			actual_target_px,
			flight_apex_m,
			flight_time_s,
			MatchConstants.BALL_GRUBBER_HOP_COUNT if type == KickType.Value.GRUBBER else 1,
			MatchConstants.KICK_GRUBBER_HOP_DECAY if type == KickType.Value.GRUBBER else 1.0,
			MatchConstants.KICK_GRUBBER_POST_LANDING_BOUNCES if type == KickType.Value.GRUBBER else MatchConstants.BALL_BOUNCE_COUNT,
			MatchConstants.KICK_GRUBBER_HOP_DECAY if type == KickType.Value.GRUBBER else MatchConstants.BALL_BOUNCE_HEIGHT_DECAY,
			MatchConstants.KICK_GRUBBER_POST_LANDING_SPEED_DECAY if type == KickType.Value.GRUBBER else MatchConstants.BALL_BOUNCE_SPEED_DECAY,
			MatchConstants.BALL_GRUBBER_ROLL_FRICTION_PX_S2 if type == KickType.Value.GRUBBER else MatchConstants.BALL_ROLL_FRICTION_PX_S2
		)
	elif ball.state == MatchConstants.BALL_STATE_LOOSE:
		started = ball.release_from_ground(
			ball.global_position,
			actual_target_px,
			flight_apex_m,
			flight_time_s,
			MatchConstants.BALL_GRUBBER_HOP_COUNT if type == KickType.Value.GRUBBER else 1,
			MatchConstants.KICK_GRUBBER_HOP_DECAY if type == KickType.Value.GRUBBER else 1.0,
			MatchConstants.KICK_GRUBBER_POST_LANDING_BOUNCES if type == KickType.Value.GRUBBER else MatchConstants.BALL_BOUNCE_COUNT,
			MatchConstants.KICK_GRUBBER_HOP_DECAY if type == KickType.Value.GRUBBER else MatchConstants.BALL_BOUNCE_HEIGHT_DECAY,
			MatchConstants.KICK_GRUBBER_POST_LANDING_SPEED_DECAY if type == KickType.Value.GRUBBER else MatchConstants.BALL_BOUNCE_SPEED_DECAY,
			MatchConstants.BALL_GRUBBER_ROLL_FRICTION_PX_S2 if type == KickType.Value.GRUBBER else MatchConstants.BALL_ROLL_FRICTION_PX_S2
		)
	if not started:
		return false
	ball.mark_kicked()
	pass_receiver = null
	pass_team_side = ""
	pass_defender_attempts.clear()
	kick_context = context
	kick_type = type
	kick_origin_m = origin_m
	kick_intended_target_m = target_m
	kick_active_in_flight = true
	kick_catch_resolved = false
	kick_last_outcome = "in_flight"
	kick_last_catch_roll = -1.0
	kick_last_contest_roll = -1.0
	kick_last_catch_probability = 0.0
	kick_last_contest_probability = 0.0
	var goal_result: Dictionary = KickModel.goal_check(
		origin_m,
		actual_landing_m,
		apex_m,
		context,
		kicker.attack_dir,
		bounced_before_strike
	)
	var result: KickResult = KickResult.new()
	result.context = context
	result.kick_type = type
	result.kicker = kicker
	result.origin_m = origin_m
	result.intended_target_m = target_m
	result.landing_point_m = actual_landing_m
	result.lateral_error_deg = kick_accuracy_roll_deg
	result.flight_time_s = flight_time_s
	result.bounced_before_strike = bounced_before_strike
	result.reached_ko_min = (
		KickModel.kickoff_min_reached(origin_m, actual_landing_m, kicker.attack_dir)
		if context == KickContext.Value.KICKOFF or context == KickContext.Value.DROP_OUT
		else false
	)
	result.through_posts = bool(goal_result["through_posts"])
	result.posts_side = str(goal_result["posts_side"])
	result.landing_zone = PitchModel.zone_at(actual_landing_m)
	result.z_at_plane_m = float(goal_result["z_at_plane_m"])
	result.y_at_plane_m = float(goal_result["y_at_plane_m"])
	result.goal_check_reason = str(goal_result["reason"])
	kick_last_result = result
	kick_resolved.emit(result)
	kick_active_in_flight = true
	kick_camera_active = true
	camera.set_kick_zoom(true)
	_set_user_control_nearest_landing(actual_target_px)
	camera.set_target(ball)
	if kick_test_active:
		kick_test_chase_enabled = true
	_emit_kick_status({
		"state": "resolved",
		"value": power,
		"locked": true,
		"charge_mode": context == KickContext.Value.OPEN_PLAY,
		"type_label": KickType.display_name(type),
		"message": "Kick launched"
	})
	if kick_trajectory_overlay != null:
		kick_trajectory_overlay.set_preview(
			origin_m,
			target_m,
			apex_m,
			accuracy_max_deg,
			type == KickType.Value.GRUBBER
		)
	if _kick_audio_player != null:
		_kick_audio_player.play()
	return true

func _passing_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for player: RugbyPlayer in players:
		result.append(player.passing_candidate_data())
	return result

func _advance_ball(delta: float) -> void:
	ball.advance(delta)
	_update_ball_position()
	if set_piece_ball_lock:
		_update_ball_zone()
		return
	_try_intercept_pass()
	_try_catch_pass()
	_try_catch_kick()
	_try_pickup_loose_ball()
	_update_ball_zone()
	if kick_camera_active and (
		ball.state == MatchConstants.BALL_STATE_DEAD
		or ball.flight.stage == BallFlight.Stage.STOPPED
	):
		_finish_active_kick()

func _update_ball_position() -> void:
	if ball.state == MatchConstants.BALL_STATE_CARRIED and ball.carrier != null:
		ball.update_carried_position()
		ball_position = ball.carrier.global_position
	else:
		ball_position = ball.global_position

func _try_intercept_pass() -> void:
	if kick_active_in_flight or ball.state != MatchConstants.BALL_STATE_IN_FLIGHT:
		return
	for defender: RugbyPlayer in players:
		if defender.team_side == pass_team_side or not defender.can_handle_ball():
			continue
		if pass_defender_attempts.has(defender.name):
			continue
		var distance_m: float = PassingSystem.distance_m_between_px(
			ball.global_position,
			defender.global_position
		)
		if distance_m > MatchConstants.INTERCEPT_RADIUS_M:
			continue
		pass_defender_attempts[defender.name] = true
		pass_last_interception_probability = PassingSystem.interception_probability(
			pass_distance_m,
			defender.passing_candidate_data()
		)
		pass_last_interception_roll = match_rng.randf()
		if pass_last_interception_roll <= pass_last_interception_probability:
			pass_last_outcome = "intercepted"
			pass_receiver = null
			_assign_ball_carrier(defender)
			_emit_pass_status({
				"state": "intercepted",
				"message": "Intercepted by %s" % defender.player_definition.player_name,
				"interceptor": defender,
				"interception_probability": pass_last_interception_probability
			})
			return

func _try_catch_pass() -> void:
	if (
		pass_receiver == null
		or not is_instance_valid(pass_receiver)
		or ball.state == MatchConstants.BALL_STATE_DEAD
		or ball.height_m > MatchConstants.CATCH_Z_MAX_M
		or not pass_receiver.can_handle_ball()
	):
		return
	var catch_distance_m: float = PassingSystem.distance_m_between_px(
		ball.global_position,
		pass_receiver.global_position
	)
	if catch_distance_m > MatchConstants.CATCH_RADIUS_M:
		return
	var pressure_distance_m: float = _nearest_defender_distance_m(pass_receiver)
	pass_last_catch_probability = PassingSystem.catch_probability(
		pass_accuracy_error_deg,
		float(pass_receiver.player_definition.agility),
		pressure_distance_m
	)
	var receiver: RugbyPlayer = pass_receiver
	pass_receiver = null
	pass_last_catch_roll = match_rng.randf()
	if pass_last_catch_roll <= pass_last_catch_probability:
		pass_last_outcome = "caught"
		_assign_ball_carrier(receiver)
		_emit_pass_status({
			"state": "caught",
			"message": "%s caught the pass" % receiver.player_definition.player_name,
			"receiver": receiver,
			"catch_probability": pass_last_catch_probability
		})
		return
	var spill_velocity: Vector2 = pass_direction_px * (
		pass_speed_px_s_value * MatchConstants.BALL_LOOSE_SPILL_SPEED_RATIO
	)
	ball.drop_at(ball.global_position, spill_velocity)
	var spill: String = PassingSystem.spill_direction(
		spill_velocity,
		Vector2(float(receiver.attack_dir), 0.0)
	)
	pass_last_outcome = "spilled_" + spill
	ball_spilled.emit(spill, pass_team_side)
	ball.ball_spilled.emit(spill, pass_team_side)
	_pickup_ready_tick = simulation_tick + MatchConstants.BALL_PICKUP_COOLDOWN_TICKS
	_emit_pass_status({
		"state": "spilled",
		"message": "Failed catch — ball spilled %s" % spill,
		"spill_direction": spill,
		"team": pass_team_side,
		"catch_probability": pass_last_catch_probability
	})

func _nearest_defender_distance_m(player: RugbyPlayer) -> float:
	var nearest_distance_m: float = INF
	for candidate: RugbyPlayer in players:
		if candidate.team_side == player.team_side or not candidate.can_handle_ball():
			continue
		nearest_distance_m = minf(
			nearest_distance_m,
			PassingSystem.distance_m_between_px(player.global_position, candidate.global_position)
		)
	return nearest_distance_m

func _try_pickup_loose_ball() -> void:
	if (
		kick_drop_pending
		or ball.state != MatchConstants.BALL_STATE_LOOSE
		or not ball.is_low_enough_for_pickup()
		or simulation_tick < _pickup_ready_tick
	):
		return
	var nearest_distance_m: float = MatchConstants.PICKUP_RADIUS_M
	var nearest_players: Array[RugbyPlayer] = []
	for player: RugbyPlayer in players:
		if not player.can_handle_ball():
			continue
		var distance_m: float = PassingSystem.distance_m_between_px(
			ball.global_position,
			player.global_position
		)
		if distance_m > MatchConstants.PICKUP_RADIUS_M:
			continue
		if distance_m < nearest_distance_m - MatchConstants.PICKUP_DISTANCE_TIE_EPSILON_M:
			nearest_distance_m = distance_m
			nearest_players.clear()
			nearest_players.append(player)
		elif is_equal_approx(distance_m, nearest_distance_m):
			nearest_players.append(player)
	if nearest_players.is_empty():
		return
	var picked_index: int = 0
	if nearest_players.size() > 1:
		picked_index = match_rng.randi_range(0, nearest_players.size() - 1)
	var picker: RugbyPlayer = nearest_players[picked_index]
	pass_last_outcome = "picked_up"
	_assign_ball_carrier(picker)

func _assign_ball_carrier(player: RugbyPlayer) -> void:
	# CTL-01 / BRK-04: possession is owned here and flips on turnovers and interceptions.
	team_in_possession = player.team_side
	ball.carry_by(player)
	ball_position = player.global_position
	pass_receiver = null
	_pickup_ready_tick = simulation_tick + MatchConstants.BALL_PICKUP_COOLDOWN_TICKS
	if controlled_player != null and player.team_side == controlled_player.team_side:
		is_defending = false
		set_controlled_player(player)
	elif controlled_player != null:
		is_defending = true
		switch_to_nearest_ball_teammate()
	_update_camera_target()
	if kick_camera_active:
		_finish_active_kick()
	ball_played.emit(player)

# INF-05 fumbles reuse the loose-ball pickup cooldown (nobody gathers the spill on its first tick).
func hold_pickup_cooldown() -> void:
	_pickup_ready_tick = simulation_tick + MatchConstants.BALL_PICKUP_COOLDOWN_TICKS

func _update_ball_zone() -> void:
	if ball.state == MatchConstants.BALL_STATE_DEAD:
		return
	var position_m: Vector2 = PitchModel.px_to_m(ball_position)
	var zone: String = PitchModel.zone_at(position_m)
	if zone == PitchModel.ZONE_TOUCH and _last_zone_signal != PitchModel.ZONE_TOUCH:
		ball.mark_touch()
	if zone == PitchModel.ZONE_IN_GOAL_LEFT and _last_zone_signal != PitchModel.ZONE_IN_GOAL_LEFT:
		ball.mark_in_goal("left")
	elif zone == PitchModel.ZONE_IN_GOAL_RIGHT and _last_zone_signal != PitchModel.ZONE_IN_GOAL_RIGHT:
		ball.mark_in_goal("right")
	if (
		position_m.x <= MatchConstants.LEFT_DEAD_BALL_LINE_M
		or position_m.x >= MatchConstants.RIGHT_DEAD_BALL_LINE_M
	):
		ball.mark_dead()
		if kick_camera_active:
			_finish_active_kick()
	_last_zone_signal = zone
	ball.set_zone(zone)

func _emit_pass_status(status: Dictionary) -> void:
	pass_status_changed.emit(status)

func _emit_kick_status(status: Dictionary) -> void:
	kick_status_changed.emit(status)

func _is_standing_carrier(player: RugbyPlayer) -> bool:
	return (
		player != null
		and is_instance_valid(player)
		and ball.carrier == player
		and ball.state == MatchConstants.BALL_STATE_CARRIED
		and player.state == MatchConstants.BALL_CARRYING_STATE
		and player.can_handle_ball()
	)

func _kick_input_holds_player() -> bool:
	return (
		kick_mode_a_aiming
		or kick_mode_b_charging
		or kick_drop_pending
		or kick_windup_ticks_remaining > 0
	)

func _default_kick_aim(kicker: RugbyPlayer, context: KickContext.Value) -> Vector2:
	if KickModel.is_goal_context(context):
		var origin_m: Vector2 = PitchModel.px_to_m(kicker.global_position)
		var posts_center_m: Vector2 = Vector2(
			PitchModel.opp_try_line_x(Vector2(float(kicker.attack_dir), 0.0)),
			MatchConstants.GOAL_POST_CENTER_Y_M
		)
		var toward_posts: Vector2 = posts_center_m - origin_m
		if not toward_posts.is_zero_approx():
			return toward_posts.normalized()
	return Vector2(float(kicker.attack_dir), 0.0)

func _joystick_direction_in_meters() -> Vector2:
	var meter_direction: Vector2 = Vector2(
		_last_joystick.x / MatchConstants.PX_PER_METER_X,
		_last_joystick.y / MatchConstants.PX_PER_METER_Y
	)
	return meter_direction.normalized() if not meter_direction.is_zero_approx() else Vector2.RIGHT

func _set_user_control_nearest_landing(landing_px: Vector2) -> void:
	if match_definition == null:
		return
	var user_team: Team = (
		home_team
		if match_definition.user_side == "home"
		else away_team
	)
	var nearest: RugbyPlayer
	var nearest_distance_m: float = INF
	for player: RugbyPlayer in user_team.players:
		if not player.can_handle_ball():
			continue
		var distance_m: float = PassingSystem.distance_m_between_px(
			player.global_position,
			landing_px
		)
		if distance_m < nearest_distance_m:
			nearest = player
			nearest_distance_m = distance_m
	if nearest != null:
		set_controlled_player(nearest)
		is_defending = nearest.team_side != kick_last_result.kicker.team_side

func is_drop_goal_available(player: RugbyPlayer) -> bool:
	if not _is_standing_carrier(player):
		return false
	var origin_m: Vector2 = PitchModel.px_to_m(player.global_position)
	var posts_m: Vector2 = Vector2(
		PitchModel.opp_try_line_x(Vector2(float(player.attack_dir), 0.0)),
		MatchConstants.GOAL_POST_CENTER_Y_M
	)
	return origin_m.distance_to(posts_m) <= MatchConstants.KICK_DROP_GOAL_RANGE_M

func start_drop_goal(kicker: RugbyPlayer) -> bool:
	if not is_drop_goal_available(kicker) or kick_mode_a_aiming or kick_mode_b_charging:
		return false
	kick_drop_pending = true
	kick_drop_bounced = false
	kick_drop_kicker = kicker
	kick_drop_wait_ticks = ceili(
		MatchConstants.KICK_DROP_BOUNCE_S * MatchConstants.PLAYER_SIMULATION_HZ
	)
	kick_context = KickContext.Value.DROP_GOAL
	kick_last_outcome = "drop_bounce"
	if not ball.begin_drop_bounce(
		kicker.global_position,
		MatchConstants.KICK_DROP_BOUNCE_S,
		MatchConstants.KICK_DROP_BOUNCE_HEIGHT_M
	):
		kick_drop_pending = false
		kick_drop_kicker = null
		return false
	kicker.play_kick_animation("kick_drop")
	camera.set_kick_zoom(true)
	camera.set_target(ball)
	_emit_kick_status({
		"state": "drop_bounce",
		"value": 0.0,
		"locked": false,
		"charge_mode": false,
		"type_label": "DROP GOAL",
		"message": "Ball dropped — strike after bounce"
	})
	return true

func _advance_drop_goal_window() -> void:
	if not kick_drop_pending:
		return
	kick_drop_wait_ticks -= 1
	if kick_drop_wait_ticks > 0:
		return
	if ball.flight.stage == BallFlight.Stage.FLIGHT:
		return
	if (
		kick_drop_kicker == null
		or not is_instance_valid(kick_drop_kicker)
		or not kick_drop_kicker.can_handle_ball()
	):
		interrupt_kick()
		return
	var kicker: RugbyPlayer = kick_drop_kicker
	kick_drop_pending = false
	kick_drop_bounced = true
	kick_drop_kicker = null
	ball.carry_by(kicker, false)
	kick_context = KickContext.Value.DROP_GOAL
	_start_mode_a_aiming(kicker, KickContext.Value.DROP_GOAL, true)

func interrupt_kick() -> bool:
	if not (
		kick_mode_a_aiming
		or kick_mode_b_charging
		or kick_windup_ticks_remaining > 0
		or kick_drop_pending
	):
		return false
	kick_mode_a_aiming = false
	kick_mode_b_charging = false
	kick_windup_ticks_remaining = 0
	kick_pending_launch.clear()
	kick_drop_pending = false
	kick_drop_wait_ticks = 0
	kick_drop_kicker = null
	kick_drop_bounced = false
	kick_last_outcome = "interrupted"
	if kick_trajectory_overlay != null:
		kick_trajectory_overlay.clear_preview()
	camera.set_kick_zoom(false)
	_update_camera_target()
	_emit_kick_status({
		"state": "cancelled",
		"message": "KIK-32: Kick wind-up interrupted"
	})
	return true

func _try_catch_kick() -> void:
	if (
		not kick_active_in_flight
		or kick_catch_resolved
		or ball.state == MatchConstants.BALL_STATE_DEAD
		or ball.height_m > MatchConstants.CATCH_Z_MAX_M
	):
		return
	# KIK-40: nobody can catch the ball as it leaves the boot. While the kick is in flight the
	# kicker cannot catch it, and no one can until it is KICK_CATCH_MIN_DISTANCE_M from the kick
	# origin (otherwise the kicker or a team-mate re-caught it on the launch tick).
	var in_flight: bool = ball.flight.stage == BallFlight.Stage.FLIGHT
	if (
		in_flight
		and kick_last_result != null
		and PitchModel.px_to_m(ball.global_position).distance_to(kick_last_result.origin_m)
			< MatchConstants.KICK_CATCH_MIN_DISTANCE_M
	):
		return
	var closest_by_side: Dictionary = {}
	var distance_by_side: Dictionary = {}
	for player: RugbyPlayer in players:
		if not player.can_handle_ball():
			continue
		if in_flight and kick_last_result != null and player == kick_last_result.kicker:
			continue
		var distance_m: float = PassingSystem.distance_m_between_px(
			ball.global_position,
			player.global_position
		)
		if distance_m > MatchConstants.CATCH_RADIUS_M:
			continue
		if (
			not closest_by_side.has(player.team_side)
			or distance_m < float(distance_by_side[player.team_side])
		):
			closest_by_side[player.team_side] = player
			distance_by_side[player.team_side] = distance_m
	if closest_by_side.is_empty():
		return
	var kicker_side: String = kick_last_result.kicker.team_side
	var receiving_player: RugbyPlayer = closest_by_side.values()[0]
	if closest_by_side.size() > 1:
		var kicker_candidate: RugbyPlayer = closest_by_side.get(kicker_side) as RugbyPlayer
		var defender_candidate: RugbyPlayer
		for side: String in closest_by_side:
			if side != kicker_side:
				defender_candidate = closest_by_side[side]
				break
		if kicker_candidate != null and defender_candidate != null:
			kick_last_contest_probability = KickModel.contest_win_probability(
				kicker_candidate.player_definition.attributes(),
				defender_candidate.player_definition.attributes()
			)
			kick_last_contest_roll = match_rng.randf()
			receiving_player = (
				kicker_candidate
				if kick_last_contest_roll < kick_last_contest_probability
				else defender_candidate
			)
	# KIK-41 playtest fix (2026-12-15): only a catch of the ball in the air can be dropped (and
	# so knocked on). Once the kick has landed, the player who reaches the bouncing or rolling
	# ball gathers it cleanly: picking the ball up is never a knock-on.
	kick_catch_resolved = true
	if not in_flight:
		kick_last_catch_probability = 1.0
		kick_last_catch_roll = -1.0
		_assign_ball_carrier(receiving_player)
		kick_last_outcome = "gathered"
		kick_active_in_flight = false
		_finish_active_kick()
		_emit_kick_status({
			"state": "caught",
			"type_label": KickType.display_name(kick_type),
			"message": "Kick gathered by %s" % receiving_player.player_definition.player_name
		})
		return
	var catch_attributes: Dictionary = receiving_player.player_definition.attributes()
	kick_last_catch_probability = KickModel.catch_probability(
		catch_attributes,
		ball.height_m
	)
	kick_last_catch_roll = match_rng.randf()
	if kick_last_catch_roll <= kick_last_catch_probability:
		var caught_on_full_value: bool = (
			ball.flight.stage == BallFlight.Stage.FLIGHT
			and ball.flight.elapsed_s < ball.flight.duration_s
			and receiving_player.team_side != kicker_side
		)
		_assign_ball_carrier(receiving_player)
		kick_last_outcome = "caught"
		if caught_on_full_value:
			caught_on_full.emit(
				receiving_player,
				_is_inside_own_22(receiving_player)
			)
		kick_active_in_flight = false
		_finish_active_kick()
		_emit_kick_status({
			"state": "caught",
			"type_label": KickType.display_name(kick_type),
			"message": "Kick caught by %s" % receiving_player.player_definition.player_name
		})
		return
	# A dropped catch spills off the hands in any direction: it is a knock-on only when it goes
	# forward for the catcher's team (INF-04), so only part of the (rare) drops are knock-ons.
	var spill_direction_vector: Vector2 = Vector2(float(receiving_player.attack_dir), 0.0)
	var spread_deg: float = match_rng.randf_range(
		-MatchConstants.KICK_SPILL_ANGLE_DEG,
		MatchConstants.KICK_SPILL_ANGLE_DEG
	)
	# KICK_SPILL_SPEED_PX_S is already a screen speed (it was being scaled by px-per-metre
	# again, which sent spilled kicks off at ~110 m/s).
	var spill_velocity: Vector2 = AxisHelpers.px_velocity(
		spill_direction_vector.normalized().rotated(deg_to_rad(spread_deg)),
		MatchConstants.KICK_SPILL_SPEED_PX_S
	)
	var spill_direction: String = PassingSystem.spill_direction(
		spill_velocity,
		Vector2(float(receiving_player.attack_dir), 0.0)
	)
	ball.drop_at(ball.global_position, spill_velocity)
	_pickup_ready_tick = simulation_tick + MatchConstants.BALL_PICKUP_COOLDOWN_TICKS
	kick_last_outcome = "spilled_" + spill_direction
	ball_spilled.emit(spill_direction, receiving_player.team_side)
	ball.ball_spilled.emit(spill_direction, receiving_player.team_side)
	_emit_kick_status({
		"state": "spilled",
		"type_label": KickType.display_name(kick_type),
		"message": "Failed kick catch — spilled %s" % spill_direction
	})

func _is_inside_own_22(player: RugbyPlayer) -> bool:
	var position_m: Vector2 = PitchModel.px_to_m(player.global_position)
	if player.attack_dir > 0:
		return position_m.x <= MatchConstants.LINE_22_LEFT_M
	return position_m.x >= MatchConstants.LINE_22_RIGHT_M

func _finish_active_kick() -> void:
	kick_active_in_flight = false
	kick_camera_active = false
	kick_test_chase_enabled = false
	dev_chase_behavior.clear(self)
	camera.set_kick_zoom(false)
	_update_camera_target()
	if kick_trajectory_overlay != null:
		kick_trajectory_overlay.clear_preview()

func get_kick_debug_text() -> String:
	var text: String = "Kick %s | charge %.0f%% | type %s | aim (%.2f, %.2f)\n" % [
		kick_last_outcome,
		kick_charge_value * 100.0,
		KickType.display_name(kick_type),
		kick_aim_direction.x,
		kick_aim_direction.y
	]
	text += "intended landing (%.1f, %.1f) m | lateral error %.2f/%.2f deg\n" % [
		kick_intended_target_m.x,
		kick_intended_target_m.y,
		kick_accuracy_roll_deg,
		kick_accuracy_error_deg
	]
	if kick_last_result != null:
		text += "actual (%.1f, %.1f) m | Z/Y at %s posts %.2f/%.2f | %s | KO min %s | bounced %s\n" % [
			kick_last_result.landing_point_m.x,
			kick_last_result.landing_point_m.y,
			kick_last_result.posts_side,
			kick_last_result.z_at_plane_m,
			kick_last_result.y_at_plane_m,
			kick_last_result.goal_check_reason,
			str(kick_last_result.reached_ko_min),
			str(kick_last_result.bounced_before_strike)
		]
	text += "contest roll/prob %.2f/%.2f | catch roll/prob %.2f/%.2f" % [
		kick_last_contest_roll,
		kick_last_contest_probability,
		kick_last_catch_roll,
		kick_last_catch_probability
	]
	return text

func _make_kick_sfx() -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.mix_rate = MatchConstants.KICK_SFX_SAMPLE_RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var sample_count: int = roundi(
		MatchConstants.KICK_SFX_SAMPLE_RATE * MatchConstants.KICK_SFX_DURATION_S
	)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	for index: int in range(sample_count):
		var phase: float = (
			TAU * MatchConstants.KICK_SFX_HZ * float(index)
			/ MatchConstants.KICK_SFX_SAMPLE_RATE
		)
		var envelope: float = 1.0 - float(index) / float(sample_count)
		var sample: float = sin(phase) * MatchConstants.KICK_SFX_AMPLITUDE * envelope
		data.encode_s16(index * 2, roundi(sample * 32767.0))
	stream.data = data
	return stream

func get_pass_debug_text() -> String:
	var requested_distance_m: float = float(
		pass_selection.get("requested_distance_m", pass_distance_m)
	)
	var aim_direction: Vector2 = pass_selection.get("aim_direction", pass_direction_px)
	var target_delta_px: Vector2 = AxisHelpers.m_to_px_dir(
		aim_direction.normalized(),
		requested_distance_m
	)
	var text: String = (
		"Pass %s | hold %.3fs | D %.1fm / (%.0f, %.0f)px | ball %s (%s) Z %.2fm | flight %.2f\n"
		% [
			pass_last_outcome,
			float(pass_hold_ticks) / MatchConstants.PLAYER_SIMULATION_HZ,
			requested_distance_m,
			target_delta_px.x,
			target_delta_px.y,
			ball.state,
			_last_zone_signal,
			ball.height_m,
			ball.flight.flight_progress()
		]
	)
	if pass_selection.has("candidates"):
		var candidate_line: String = "Candidates "
		var displayed_candidates: int = 0
		for candidate: Dictionary in pass_selection["candidates"]:
			if str(candidate["reason"]) == "opponent":
				continue
			if displayed_candidates > 0 and displayed_candidates % 3 == 0:
				text += candidate_line + "\n"
				candidate_line = "Candidates "
			elif displayed_candidates > 0:
				candidate_line += "; "
			candidate_line += "%s:%s" % [candidate["id"], candidate["reason"]]
			displayed_candidates += 1
		if displayed_candidates > 0:
			text += candidate_line + "\n"
	text += "intercept roll/prob %.2f/%.2f | catch roll/prob %.2f/%.2f" % [
		pass_last_interception_roll,
		pass_last_interception_probability,
		pass_last_catch_roll,
		pass_last_catch_probability
	]
	return text

func _hide_pass_preview() -> void:
	pass_target_marker.set_target(null, false)
	pass_debug_overlay.set_preview(false, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, 0.0, MatchConstants.PASS_CONE_DEG, [])

func _reset_pass_state() -> void:
	pass_held = false
	pass_started_tick = 0
	pass_hold_ticks = 0
	pass_selection.clear()
	pass_receiver = null
	pass_team_side = ""
	pass_distance_m = 0.0
	pass_accuracy_error_deg = 0.0
	pass_direction_px = Vector2.ZERO
	pass_defender_attempts.clear()
	pass_last_outcome = "idle"
	pass_last_interception_probability = 0.0
	pass_last_catch_probability = 0.0
	pass_last_interception_roll = -1.0
	pass_last_catch_roll = -1.0
	if pass_target_marker != null:
		pass_target_marker.set_target(null, false)
	if pass_debug_overlay != null:
		_hide_pass_preview()

func _reset_kick_state() -> void:
	drop_tap_pending = false
	kick_context = KickContext.Value.OPEN_PLAY
	kick_type = KickType.Value.GRUBBER
	kick_mode_a_aiming = false
	kick_mode_b_charging = false
	kick_started_tick = 0
	kick_locked_power = 0.0
	kick_charge_value = 0.0
	kick_aim_direction = Vector2.RIGHT
	kick_origin_m = Vector2.ZERO
	kick_intended_target_m = Vector2.ZERO
	kick_accuracy_error_deg = 0.0
	kick_accuracy_roll_deg = 0.0
	kick_last_catch_roll = -1.0
	kick_last_contest_roll = -1.0
	kick_last_catch_probability = 0.0
	kick_last_contest_probability = 0.0
	kick_last_outcome = "idle"
	kick_last_result = null
	kick_active_in_flight = false
	kick_catch_resolved = false
	kick_camera_active = false
	kick_drop_pending = false
	kick_drop_bounced = false
	kick_drop_wait_ticks = 0
	kick_drop_kicker = null
	kick_windup_ticks_remaining = 0
	kick_pending_launch.clear()
	kick_test_active = false
	kick_test_chase_enabled = false
	if kick_trajectory_overlay != null:
		kick_trajectory_overlay.clear_preview()
	if camera != null:
		camera.set_kick_zoom(false)

func configure_passing_test() -> void:
	_reset_pass_state()
	input_source.pending_events.clear()
	input_source.set_joystick(Vector2.ZERO, 0.0)
	active_passing_scenario.clear()
	dev_support_behavior.configure_formation(self)

func configure_kick_test(
	context: KickContext.Value,
	attack_direction: int,
	kicking_value: float,
	difficulty: String,
	grounding_y_m: float,
	penalty_distance_m: float = MatchConstants.KICK_TEST_PENALTY_DISTANCE_DEFAULT_M
) -> bool:
	if home_team == null or away_team == null:
		push_error("DEV-04: Kick Test requires a loaded match")
		return false
	_reset_pass_state()
	_reset_kick_state()
	input_source.pending_events.clear()
	dev_support_enabled = false
	kick_test_active = true
	kick_test_chase_enabled = true
	kick_test_context = context
	kick_test_difficulty = difficulty
	kick_test_grounding_y_m = clampf(
		grounding_y_m,
		MatchConstants.TOP_TOUCHLINE_M,
		MatchConstants.BOTTOM_TOUCHLINE_M
	)
	kick_test_conversion_distance_m = MatchConstants.KICK_CONV_DEFAULT_D_M
	match_payload["difficulty"] = difficulty
	rng.seed = match_definition.seed
	match_rng.configure(rng)
	var attack_sign: int = -1 if attack_direction < 0 else 1
	var user_team: Team = home_team if match_definition.user_side == "home" else away_team
	var other_team: Team = away_team if user_team == home_team else home_team
	user_team.attack_dir = attack_sign
	other_team.attack_dir = -attack_sign
	for player: RugbyPlayer in players:
		player.attack_dir = attack_sign if player.team_side == user_team.side else -attack_sign
		player.is_injured = false
		player.off_field = false
		player.set_body_state(PlayerStates.IDLE)
		player.velocity = Vector2.ZERO
		player.set_move_command(Vector2.ZERO, 0.0)
		var team_index: int = (
			home_team.players.find(player)
			if player.team_side == "home"
			else away_team.players.find(player)
		)
		var x_m: float = 25.0 if player.team_side == "home" else 75.0
		var y_m: float = 8.0 + float(team_index) * 3.5
		player.global_position = PitchModel.meters_to_px(Vector2(x_m, y_m))
	var kicker: RugbyPlayer = _primary_kicker(user_team)
	if kicker == null:
		push_error("KO-06: Kick Test could not find a primary kicker")
		return false
	kicker.player_definition.kicking = roundi(clampf(kicking_value, 1.0, 100.0))
	var kicker_position_m: Vector2 = _kick_test_start_position(
		context,
		attack_sign,
		kick_test_grounding_y_m,
		penalty_distance_m
	)
	kicker.global_position = PitchModel.meters_to_px(kicker_position_m)
	kicker.velocity = Vector2.ZERO
	set_controlled_player(kicker)
	is_defending = false
	ball.reset_for_match(kicker.global_position)
	ball.carry_by(kicker, false)
	ball_position = kicker.global_position
	camera.set_attack_dir(Vector2(float(attack_sign), 0.0))
	camera.set_target(kicker)
	camera.set_kick_zoom(false)
	_last_joystick = Vector2.ZERO
	if context == KickContext.Value.DROP_GOAL:
		kick_context = KickContext.Value.OPEN_PLAY
		kick_test_context = KickContext.Value.DROP_GOAL
		_emit_kick_status({
			"state": "ready",
			"type_label": "DROP GOAL",
			"message": "Within range — press L / DROP to start the bounce"
		})
	elif context == KickContext.Value.OPEN_PLAY:
		kick_context = KickContext.Value.OPEN_PLAY
		_emit_kick_status({
			"state": "ready",
			"type_label": "OPEN PLAY",
			"message": "Hold K / KICK to charge"
		})
	else:
		kick_context = context
		if not _start_mode_a_aiming(kicker, context):
			return false
	ui_status_for_kick_test()
	return true

func configure_kick_scenario(fixture: Dictionary) -> bool:
	if fixture.is_empty() or home_team == null or away_team == null:
		push_error("DEV-05: Cannot configure an empty kicking fixture")
		return false
	_reset_pass_state()
	_reset_kick_state()
	input_source.pending_events.clear()
	dev_support_enabled = false
	kick_test_active = true
	kick_test_chase_enabled = true
	rng.seed = int(fixture["seed"])
	match_rng.configure(rng)
	var direction: int = -1 if int(fixture["attackDir"]) < 0 else 1
	var kicker_data: Dictionary = fixture["kicker"]
	var kicker_team: Team = (
		home_team if str(kicker_data.get("team", "home")) == "home" else away_team
	)
	var opponent_team: Team = away_team if kicker_team == home_team else home_team
	kicker_team.attack_dir = direction
	opponent_team.attack_dir = -direction
	for player: RugbyPlayer in players:
		player.attack_dir = direction if player.team_side == kicker_team.side else -direction
		player.is_injured = false
		player.off_field = false
		player.set_body_state(PlayerStates.IDLE)
		player.velocity = Vector2.ZERO
		player.set_move_command(Vector2.ZERO, 0.0)
		var team_index: int = (
			home_team.players.find(player)
			if player.team_side == "home"
			else away_team.players.find(player)
		)
		player.global_position = PitchModel.meters_to_px(Vector2(
			20.0 if player.team_side == "home" else 80.0,
			8.0 + float(team_index) * 3.5
		))
	var kicker: RugbyPlayer = _primary_kicker(kicker_team)
	if kicker == null:
		return false
	var kicker_position: Array = kicker_data["positionM"]
	kicker.global_position = PitchModel.meters_to_px(Vector2(
		float(kicker_position[0]),
		float(kicker_position[1])
	))
	kicker.player_definition.kicking = int(kicker_data.get("kicking", kicker.player_definition.kicking))
	kicker.player_definition.strength = int(kicker_data.get("strength", kicker.player_definition.strength))
	kicker.player_definition.speed = int(kicker_data.get("speed", kicker.player_definition.speed))
	kicker.player_definition.agility = int(kicker_data.get("agility", kicker.player_definition.agility))
	set_controlled_player(kicker)
	is_defending = false
	ball.reset_for_match(kicker.global_position)
	ball.carry_by(kicker, false)
	ball_position = kicker.global_position
	camera.set_attack_dir(Vector2(float(direction), 0.0))
	camera.set_target(kicker)
	match_payload["difficulty"] = str(fixture.get("difficulty", "normal"))
	var context: KickContext.Value = KickContext.from_string(str(fixture["context"]))
	var target_data: Dictionary = KickScenarioRunner.target_for_fixture(fixture)
	kick_context = context
	kick_type = target_data["kick_type"]
	kick_drop_bounced = bool(fixture.get("bouncedBeforeStrike", false))
	kick_charge_value = float(target_data["charge"])
	var scenario_target_m: Vector2 = target_data["target_m"]
	return request_kick(kicker, kick_type, scenario_target_m, context)

func _primary_kicker(team: Team) -> RugbyPlayer:
	if team == null or team.definition == null:
		return null
	for player: RugbyPlayer in team.players:
		if player.player_definition.id == team.definition.primary_kicker_id and not player.off_field and not player.is_injured:
			return player
	# M7: the named kicker is off (substituted or injured): the 10, else the best kicker on.
	var best: RugbyPlayer
	for player: RugbyPlayer in team.players:
		if player.off_field or player.is_injured:
			continue
		if player.player_definition.position_number == 10:
			return player
		if best == null or player.player_definition.kicking > best.player_definition.kicking:
			best = player
	return best

func _kick_test_start_position(
	context: KickContext.Value,
	attack_direction: int,
	grounding_y: float,
	penalty_distance: float
) -> Vector2:
	if context == KickContext.Value.KICKOFF:
		return Vector2(MatchConstants.HALFWAY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M)
	if context == KickContext.Value.DROP_OUT:
		return Vector2(
			MatchConstants.LINE_22_LEFT_M if attack_direction > 0 else MatchConstants.LINE_22_RIGHT_M,
			MatchConstants.GOAL_POST_CENTER_Y_M
		)
	if context == KickContext.Value.CONVERSION:
		var grounding_m: Vector2 = Vector2(
			PitchModel.opp_try_line_x(Vector2(float(attack_direction), 0.0)),
			grounding_y
		)
		return KickModel.conversion_spot(grounding_m, attack_direction)
	if context == KickContext.Value.DROP_GOAL:
		return Vector2(
			PitchModel.opp_try_line_x(Vector2(float(attack_direction), 0.0))
				- float(attack_direction) * 30.0,
			MatchConstants.GOAL_POST_CENTER_Y_M
		)
	if context == KickContext.Value.PENALTY_GOAL:
		return Vector2(
			PitchModel.opp_try_line_x(Vector2(float(attack_direction), 0.0))
				- float(attack_direction) * clampf(
					penalty_distance,
					MatchConstants.KICK_TEST_PENALTY_DISTANCE_MIN_M,
					MatchConstants.KICK_TEST_PENALTY_DISTANCE_MAX_M
				),
			MatchConstants.GOAL_POST_CENTER_Y_M
		)
	return Vector2(
		PitchModel.opp_try_line_x(Vector2(float(attack_direction), 0.0))
			- float(attack_direction) * 35.0,
		MatchConstants.GOAL_POST_CENTER_Y_M
	)

func ui_status_for_kick_test() -> void:
	if kick_test_context == KickContext.Value.PENALTY_GOAL:
		var current_position: Vector2 = PitchModel.px_to_m(controlled_player.global_position)
		var range_data: Dictionary = {"kicking": controlled_player.player_definition.kicking}
		var in_range: bool = KickModel.penalty_goal_in_range(
			range_data,
			current_position,
			controlled_player.attack_dir
		)
		_emit_kick_status({
			"state": "ready",
			"type_label": "PENALTY GOAL",
			"message": "Penalty goal %s range" % ("in" if in_range else "out of")
		})

func configure_passing_scenario(scenario: Dictionary) -> bool:
	if scenario.is_empty() or home_team == null or away_team == null:
		push_error("DEV-05: Cannot configure an empty passing scenario or unloaded match")
		return false
	_reset_pass_state()
	input_source.pending_events.clear()
	input_source.set_joystick(Vector2.ZERO, 0.0)
	var passer_data: Dictionary = scenario["passer"]
	var passer_team: Team = home_team if str(passer_data.get("team", "home")) == "home" else away_team
	var passer: RugbyPlayer = passer_team.players[10]
	var attack_direction: int = -1 if int(scenario["attackDir"]) < 0 else 1
	rng.seed = int(scenario["seed"])
	match_rng.configure(rng)
	active_passing_scenario = scenario.duplicate(true)
	dev_support_enabled = false
	for player: RugbyPlayer in players:
		var team: Team = home_team if player.team_side == "home" else away_team
		player.name = "%s_%02d" % [player.team_side, team.players.find(player)]
		player.set_move_command(Vector2.ZERO, 0.0)
		player.velocity = Vector2.ZERO
		player.is_grounded = true
		player.is_injured = false
		player.attack_dir = attack_direction
		player.global_position = PitchModel.meters_to_px(Vector2(5.0, 5.0))
	passer.name = str(passer_data["id"])
	_place_scenario_player(passer, passer_data, attack_direction)
	for index: int in range(scenario["players"].size()):
		var player_data: Dictionary = scenario["players"][index]
		var candidate_team: Team = home_team if str(player_data.get("team", "home")) == "home" else away_team
		var candidate: RugbyPlayer = candidate_team.players[index]
		if candidate == passer:
			candidate = candidate_team.players[index + 1]
		candidate.name = str(player_data["id"])
		_place_scenario_player(candidate, player_data, attack_direction)
	set_controlled_player(passer)
	dev_give_ball_to(passer)
	var state: String = str(scenario.get("ballState", MatchConstants.BALL_STATE_CARRIED))
	if state == MatchConstants.BALL_STATE_LOOSE:
		ball.drop_at(passer.global_position, Vector2.ZERO)
		ball_position = ball.global_position
	elif state != MatchConstants.BALL_STATE_CARRIED:
		push_error("DEV-05: Passing scenarios support CARRIED and LOOSE ball states")
		return false
	_last_zone_signal = PitchModel.zone_at(PitchModel.px_to_m(ball.global_position))
	set_camera_target_mode("ball")
	var scripted: Dictionary = scenario.get("scriptedInput", {})
	if str(scripted.get("api", "")) == "request_pass":
		var request_direction: Vector2 = Vector2(
			float(scripted["direction"][0]),
			float(scripted["direction"][1])
		)
		if not request_pass(passer, float(scripted["targetDistanceM"]), request_direction):
			_emit_pass_status({"state": "cancelled", "message": "Scenario request_pass cancelled"})
	else:
		var joystick: Vector2 = Vector2(
			float(scripted["joystick"][0]),
			float(scripted["joystick"][1])
		)
		var hold_ticks: int = floori(
			float(scripted["holdSeconds"]) * MatchConstants.PLAYER_SIMULATION_HZ
		)
		input_source.set_joystick(joystick, 1.0)
		input_source.emit_button("pass", true, simulation_tick)
		input_source.emit_button("pass", false, simulation_tick + hold_ticks)
	var expected: Dictionary = scenario.get("expected", {})
	_emit_pass_status({
		"state": "scenario_loaded",
		"message": "Scenario %s | expected %s" % [
			str(scenario.get("id", "unknown")),
			str(expected.get("receiverOutcome", expected.get("targetId", "unknown")))
		]
	})
	return true

func _place_scenario_player(
	player: RugbyPlayer,
	data: Dictionary,
	attack_direction: int
) -> void:
	var position_data: Array = data["positionM"]
	player.global_position = PitchModel.meters_to_px(Vector2(
		float(position_data[0]),
		float(position_data[1])
	))
	var velocity_data: Array = data.get("velocityMps", [0.0, 0.0])
	var velocity_mps: Vector2 = Vector2(
		float(velocity_data[0]),
		float(velocity_data[1])
	)
	player.velocity = AxisHelpers.m_to_px_dir(velocity_mps.normalized(), velocity_mps.length())
	player.attack_dir = attack_direction
	player.set_body_state(PlayerStates.IDLE)
	player.is_grounded = bool(data.get("grounded", false))
	player.is_injured = bool(data.get("injured", false))

func dev_spawn_ball(position_px: Vector2) -> void:
	ball.drop_at(position_px, Vector2.ZERO)
	ball_position = position_px

func dev_give_ball_to(player: RugbyPlayer) -> void:
	if player == null or not players.has(player):
		push_error("DEV-04: Cannot give the ball to a player outside the active match")
		return
	_assign_ball_carrier(player)

func dev_drop_ball() -> void:
	if ball.carrier == null:
		return
	var origin: Vector2 = ball.carrier.global_position
	ball.drop_at(origin, Vector2.ZERO)
	_pickup_ready_tick = simulation_tick + MatchConstants.BALL_PICKUP_COOLDOWN_TICKS

func dev_kick_ball_loose() -> void:
	var direction: Vector2 = Vector2(
		match_rng.randf_range(-1.0, 1.0),
		match_rng.randf_range(-1.0, 1.0)
	).normalized()
	var speed: float = match_rng.randf_range(
		MatchConstants.BALL_DEV_IMPULSE_MIN_PX_S,
		MatchConstants.BALL_DEV_IMPULSE_MAX_PX_S
	)
	var origin: Vector2 = ball.carrier.global_position if ball.carrier != null else ball.global_position
	ball.drop_at(origin, direction * speed)
	_pickup_ready_tick = simulation_tick + MatchConstants.BALL_PICKUP_COOLDOWN_TICKS

func _process(_delta: float) -> void:
	if players.is_empty():
		return
	var frame_cost: int = 0
	for player: RugbyPlayer in players:
		frame_cost += player.last_update_usec
	last_update_usec = frame_cost
	_update_sample_count += 1
	average_update_usec += (float(frame_cost) - average_update_usec) / float(_update_sample_count)
	worst_update_usec = maxi(worst_update_usec, frame_cost)
	if stress_mode:
		_stress_frame_count += 1
		if _stress_frame_count >= STRESS_LOG_INTERVAL_FRAMES:
			print(
				"M2_STRESS seed=%d players=%d fps=%d avg_update_ms=%.4f worst_update_ms=%.4f" % [
					match_definition.seed,
					players.size(),
					Engine.get_frames_per_second(),
					average_update_usec / 1000.0,
					float(worst_update_usec) / 1000.0
				]
			)
			_stress_frame_count = 0

# CTL-01: the user only ever controls players of the selected team. When fixtures or dev
# scenes set user_team to "none", any player may be controlled.
func controls_side(side: String) -> bool:
	return user_team not in ["home", "away"] or side == user_team

func set_controlled_player(player: RugbyPlayer) -> void:
	if player == null or not players.has(player):
		push_error("CTL-01: Controlled player must belong to the active match")
		return
	if not controls_side(player.team_side):
		rejected_control_switches += 1
		return
	if controlled_player != null:
		controlled_player.controlled = false
	controlled_player = player
	controlled_player.controlled = true
	camera.set_attack_dir(Vector2.LEFT if controlled_player.attack_dir < 0 else Vector2.RIGHT)
	if marker != null:
		marker.set_target(controlled_player, controlled_player.shirt_secondary)
	_update_camera_target()

func switch_to_nearest_ball_teammate() -> void:
	if controlled_player == null:
		return
	var positions: Array[Vector2] = []
	var sides: Array[String] = []
	for player: RugbyPlayer in players:
		positions.append(player.global_position)
		sides.append(player.team_side)
	var nearest_index: int = ControlSelectionModel.nearest_player_index(
		positions, sides, controlled_player.team_side, ball_position
	)
	if nearest_index >= 0:
		set_controlled_player(players[nearest_index])

func cycle_controlled_player() -> void:
	if controlled_player == null:
		return
	var teammates: Array[RugbyPlayer] = []
	for player: RugbyPlayer in players:
		if player.team_side == controlled_player.team_side:
			teammates.append(player)
	var current_index: int = teammates.find(controlled_player)
	if current_index >= 0:
		set_controlled_player(teammates[(current_index + 1) % teammates.size()])

func set_defending(defending: bool) -> void:
	is_defending = defending

func set_stress_mode(enabled: bool) -> void:
	stress_mode = enabled
	_stress_frame_count = 0
	_update_sample_count = 0
	average_update_usec = 0.0
	worst_update_usec = 0

func set_camera_target_mode(mode: String) -> void:
	if mode != "controlled" and mode != "ball":
		push_error("CAM-01: camera target mode must be controlled or ball")
		return
	camera_target_mode = mode
	_update_camera_target()

func move_ball_placeholder_x(meters: float) -> void:
	var ball_meters: Vector2 = PitchModel.px_to_m(ball_position)
	ball_meters.x += meters
	ball_position = PitchModel.meters_to_px(PitchModel.clamp_to_pitch(ball_meters, 0.0))
	dev_spawn_ball(ball_position)
	if camera_target_mode == "ball":
		_update_camera_target()

func start_recording() -> void:
	input_source.start_recording(simulation_tick)

func stop_recording() -> String:
	var path: String = "user://replays/m2_%d_%d.json" % [
		match_definition.seed,
		Time.get_ticks_msec()
	]
	if input_source.finish_recording(path, match_definition.seed):
		_last_replay_path = path
		return path
	return ""

func replay_last_recording() -> bool:
	if _last_replay_path.is_empty():
		push_error("DEV-08: There is no M2 replay to load")
		return false
	var replay: ReplayInputSource = ReplayInputSource.load_replay(_last_replay_path)
	if replay == null:
		return false
	if replay.replay_seed != match_definition.seed:
		push_error("DEV-08: Replay seed does not match the current sample match")
		return false
	var saved_payload: Dictionary = match_payload.duplicate(true)
	if not load_match(saved_payload, true):
		return false
	input_source = replay
	simulation_tick = 0
	return true

func set_input_source(source: InputSource) -> void:
	if source == null:
		push_error("INP-01: Input source cannot be null")
		return
	input_source = source

func final_positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for player: RugbyPlayer in players:
		result.append(player.global_position)
	return result

func _apply_development_ratings() -> bool:
	var file: FileAccess = FileAccess.open(DEV_RATINGS_PATH, FileAccess.READ)
	if file == null:
		push_error("ATT-01: Could not read dev nation ratings")
		return false
	var ratings: Variant = JSON.parse_string(file.get_as_text())
	if typeof(ratings) != TYPE_DICTIONARY:
		push_error("ATT-01: Dev nation ratings must be a JSON object")
		return false
	for team: TeamDefinition in [match_definition.home, match_definition.away]:
		if not ratings.has(team.nation_code) or not ratings[team.nation_code].has("rating"):
			push_error("ATT-01: Missing dev rating for " + team.nation_code)
			return false
		var rating: int = int(ratings[team.nation_code]["rating"])
		var generated: Array[Dictionary] = AttributeGenerator.generate_squad(rating, rng)
		for index: int in range(team.starters.size()):
			var attributes: Dictionary = generated[index]
			var player: PlayerDefinition = team.starters[index]
			player.speed = attributes["speed"]
			player.agility = attributes["agility"]
			player.strength = attributes["strength"]
			player.tackling = attributes["tackling"]
			player.passing = attributes["passing"]
			player.kicking = attributes["kicking"]
			player.stamina = attributes["stamina"]
	return true

func _clear_teams() -> void:
	if ball != null and is_instance_valid(ball.carrier):
		ball.carrier.set_carrying_placeholder(false)
		ball.carrier = null
	for player: RugbyPlayer in players:
		if is_instance_valid(player):
			var parent: Node = player.get_parent()
			if parent != null:
				parent.remove_child(player)
			player.free()
	players.clear()
	for team: Team in [home_team, away_team]:
		if is_instance_valid(team):
			remove_child(team)
			team.free()
	home_team = null
	away_team = null
	controlled_player = null

func _update_camera_target() -> void:
	if camera == null:
		return
	if camera_target_mode == "ball":
		camera.set_target(ball)
	elif controlled_player != null:
		camera.set_target(controlled_player)
