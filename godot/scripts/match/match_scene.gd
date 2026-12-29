extends Node2D

const SAMPLE_MATCH_PATH: String = "res://data/dev/sample_match_config.json"

var bridge: BridgeAPI
var camera: PitchCamera
var controller: MatchController
var marker: UserMarker
var ball: Ball
var arrow: OffscreenArrow
var ui: PlayersTestUI
var breakdown_ground_overlay: BreakdownOverlay
var breakdown_bar_overlay: BreakdownOverlay
var match_hud: MatchHud
var penalty_menu: PenaltyMenu
var subs_menu: SubsMenu
var stats_panel: StatsPanel
var referee_view: RefereeView
var match_flow_fixture_live: bool = false

func _physics_process(_delta: float) -> void:
	if match_flow_fixture_live and controller != null:
		MatchFlowScenarioRunner.post_tick(controller, controller.ball.carrier)
		MatchFlowScenarioRunner.pre_tick(controller)

func _ready() -> void:
	ProjectSettings.set_setting("input_devices/pointing/emulate_touch_from_mouse", true)
	PlayerScaleModel.set_preset(PlayerScaleModel.default_preset_index())
	if not EmbeddedApp.active():
		# Desktop harness only: inside the app the WebView decides the size.
		get_window().size = Vector2i(
			MatchConstants.WINDOW_PRESET_16_9_WIDTH,
			MatchConstants.WINDOW_PRESET_HEIGHT
		)
	camera = $Camera2D as PitchCamera
	camera.set_attack_dir(Vector2.RIGHT)
	bridge = $BridgeAPI as BridgeAPI
	if EmbeddedApp.active():
		bridge.use_web_transport()
	else:
		bridge.use_local_transport()
	bridge.envelope_received.connect(_on_bridge_envelope)
	marker = UserMarker.new()
	marker.name = "UserMarker"
	marker.z_index = 0
	$UserMarkerLayer.add_child(marker)
	ball = Ball.new()
	ball.name = "Ball"
	$Entities.add_child(ball)
	controller = MatchController.new()
	controller.name = "MatchController"
	add_child(controller)
	controller.configure(
		$Entities,
		camera,
		marker,
		ball,
		$KickTrajectoryOverlay as KickTrajectoryOverlay
	)
	controller.input_event_received.connect(_on_input_event)
	ui = PlayersTestUI.new()
	ui.name = "PlayersTestUI"
	$HUD.add_child(ui)
	controller.pass_status_changed.connect(ui.set_pass_status)
	controller.kick_status_changed.connect(ui.set_kick_status)
	controller.kick_resolved.connect(_on_kick_resolved)
	controller.caught_on_full.connect(_on_caught_on_full)
	controller.ball_spilled.connect(_on_ball_spilled)
	ball.entered_touch.connect(_on_ball_entered_touch)
	ball.entered_in_goal.connect(_on_ball_entered_in_goal)
	ball.went_dead.connect(_on_ball_went_dead)
	arrow = OffscreenArrow.new()
	arrow.name = "OffscreenArrow"
	$HUD.add_child(arrow)
	ui.set_input_source(controller.input_source)
	ui.button_event.connect(_on_button_event)
	ui.settings_update.connect(_on_settings_update)
	ui.defense_toggled.connect(controller.set_defending)
	ui.camera_target_toggled.connect(_on_camera_target_toggled)
	ui.stress_toggled.connect(controller.set_stress_mode)
	ui.record_toggled.connect(_on_record_toggled)
	ui.replay_requested.connect(_on_replay_requested)
	ui.cycle_requested.connect(controller.cycle_controlled_player)
	ui.ball_move_requested.connect(_move_ball)
	ui.ball_give_requested.connect(_give_ball_to_controlled)
	ui.ball_drop_requested.connect(controller.dev_drop_ball)
	ui.ball_kick_requested.connect(controller.dev_kick_ball_loose)
	ui.hitbox_toggled.connect(_set_hitboxes)
	ui.window_preset_requested.connect(_set_window_preset)
	ui.size_preset_requested.connect(_set_player_size_preset)
	ui.set_size_preset(PlayerScaleModel.default_preset_index())
	breakdown_ground_overlay = BreakdownOverlay.new()
	breakdown_ground_overlay.name = "BreakdownGroundOverlay"
	breakdown_ground_overlay.layer_mode = BreakdownOverlay.LAYER_GROUND
	$RuckOffsideOverlay.add_child(breakdown_ground_overlay)
	breakdown_bar_overlay = BreakdownOverlay.new()
	breakdown_bar_overlay.name = "BreakdownBarOverlay"
	breakdown_bar_overlay.layer_mode = BreakdownOverlay.LAYER_BAR
	breakdown_bar_overlay.z_index = 45
	add_child(breakdown_bar_overlay)
	breakdown_ground_overlay.controller = controller
	breakdown_bar_overlay.controller = controller
	ui.overlay_toggled.connect(func(visible: bool) -> void:
		breakdown_ground_overlay.debug_visible = visible
		breakdown_bar_overlay.debug_visible = visible
	)
	controller.flow.tackle_system.tackle_made.connect(func(_payload: Dictionary) -> void: ui.set_event_status("tackle_made"))
	controller.flow.breakdown.turnover_won.connect(func(team: String) -> void: ui.set_event_status("TURNOVER won by " + team))
	match_hud = MatchHud.new()
	match_hud.name = "MatchHud"
	$HUD.add_child(match_hud)
	controller.match_flow.banner_requested.connect(match_hud.show_banner)
	controller.match_flow.status_changed.connect(match_hud.set_status)
	penalty_menu = PenaltyMenu.new()
	penalty_menu.name = "PenaltyMenu"
	$HUD.add_child(penalty_menu)
	controller.match_flow.options_requested.connect(penalty_menu.open)
	controller.match_flow.options_closed.connect(penalty_menu.close)
	penalty_menu.option_chosen.connect(func(option: String) -> void: controller.match_flow.choose_option(option))
	subs_menu = SubsMenu.new()
	subs_menu.name = "SubsMenu"
	$HUD.add_child(subs_menu)
	subs_menu.setup(controller.match_flow)
	stats_panel = StatsPanel.new()
	stats_panel.name = "StatsPanel"
	$HUD.add_child(stats_panel)
	stats_panel.setup(controller.match_flow)
	# PRD 4.4: match.stats (possession / territory) at most once a second.
	controller.match_flow.stats.stats_updated.connect(func(payload: Dictionary) -> void:
		bridge.emit_event("match.stats", payload)
	)
	controller.match_flow.substitution_made.connect(func(info: Dictionary) -> void:
		ui.set_event_status("SUB %s: %s off, %s on (%s)" % [str(info["team"]), str(info["off"]), str(info["on"]) if not str(info["on"]).is_empty() else "none - playing short", str(info["reason"])])
	)
	referee_view = RefereeView.new()
	referee_view.name = "Referee"
	$Entities.add_child(referee_view)
	referee_view.setup(controller)
	controller.match_flow.score_changed.connect(func(event: Dictionary) -> void:
		bridge.emit_event("match.score", event)
	)
	controller.match_flow.half_time_reached.connect(func(payload: Dictionary) -> void:
		bridge.emit_event("match.half_time", payload)
	)
	controller.match_flow.full_time_reached.connect(func(result: Dictionary) -> void:
		bridge.emit_event("match.full_time", result)
		ui.set_event_status("FULL TIME: %s" % JSON.stringify(result))
	)
	controller.teams_spawned.connect(_on_teams_spawned)
	if not EmbeddedApp.active():
		call_deferred("_send_sample_match")
	else:
		ui.set_panel_visible(false)
		ui.set_event_status("Waiting for match.start from the app")
		(bridge.transport as WebTransport).call_deferred("flush_pending")

func _process(_delta: float) -> void:
	if controller == null or controller.controlled_player == null:
		return
	var player: RugbyPlayer = controller.controlled_player
	var attributes: Dictionary = player.player_definition.attributes()
	var facing_name: String = str(FacingModel.DIRECTIONS[player.facing])
	var home_name: String = controller.match_definition.home.team_name
	var away_name: String = controller.match_definition.away.team_name
	var status: String = "DEFENSE: A=SWITCH B=DIVE" if controller.is_defending else "ATTACK: A=PASS B=KICK"
	var size_status: String = "Body %.0f px / %.1fx | %.1f%% screen | %.1f mm phone" % [
		PlayerScaleModel.active_body_height_px,
		PlayerScaleModel.active_display_scale(),
		PlayerScaleModel.screen_height_percent(PlayerScaleModel.active_body_height_px),
		PlayerScaleModel.physical_height_mm(PlayerScaleModel.active_body_height_px)
	]
	ui.set_metrics(
		("M6 MATCH" if controller.match_flow.enabled else "M4 BREAKDOWN TEST" if controller.flow.dev_joiner != null else ("M3B KICK TEST" if controller.kick_test_active else "M3A PASS TEST"))
		+ "  |  FPS %d\n" % Engine.get_frames_per_second()
		+ "%s vs %s  |  seed %d  |  %d active\n" % [
			home_name, away_name, controller.match_definition.seed, controller.players.size()
		]
		+ "Controlled: %02d %s (%s)  %s\n" % [
			player.player_definition.position_number,
			player.player_definition.player_name,
			player.team_side,
			status
		]
		+ "Speed %d  Agility %d  Strength %d  Tackling %d\n" % [
			attributes["speed"], attributes["agility"], attributes["strength"], attributes["tackling"]
		]
		+ "Passing %d  Kicking %d  Stamina %d  Current %.1f\n" % [
			attributes["passing"], attributes["kicking"], attributes["stamina"], player.current_stamina
		]
		+ "Velocity %.1f px/s  Facing %s  State %s\n" % [
			player.velocity.length(), facing_name, player.state
		]
		+ "Frame player-update %.3f ms  avg %.3f  worst %.3f\n" % [
			float(controller.last_update_usec) / 1000.0,
			controller.average_update_usec / 1000.0,
			float(controller.worst_update_usec) / 1000.0
		]
		+ "Away kit contrast swap: %s  |  ball camera: %s\n" % [
			str(controller.away_kit_swapped), str(controller.camera_target_mode == "ball")
		]
		+ size_status + "\n"
		+ "WASD/arrows move  J = A  K = B (2x K = drop goal)  click = ruck/scrum tap  Tab cycle  M ball  V defense  1-4 size  P subs  F1 debug  F2 panel  F3 stats\n"
		+ controller.get_pass_debug_text()
		+ "\n"
		+ controller.get_kick_debug_text()
		+ "\n"
		+ controller.flow.debug_text()
		+ "\n"
		+ controller.match_flow.debug_text()
		+ "\n"
		+ controller.referee.debug_text()
	)
	ui.set_button_actions(controller.flow.a_action(), controller.flow.b_action(), controller.is_drop_goal_available(controller.controlled_player))
	match_hud.set_scoreboard(controller.match_flow.scoreboard_text() if controller.match_flow.enabled else "")
	if ui.defending != controller.is_defending:
		ui.set_defending(controller.is_defending)
	arrow.set_target(player, camera)

func _send_sample_match() -> void:
	var file: FileAccess = FileAccess.open(SAMPLE_MATCH_PATH, FileAccess.READ)
	if file == null:
		push_error("DEV-14: Sample match config is missing")
		ui.set_event_status("ERROR: sample match config is missing")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DEV-14: Sample match config is invalid JSON")
		ui.set_event_status("ERROR: sample match config is invalid JSON")
		return
	bridge.send({"type": "match.start", "payload": parsed})

func _on_bridge_envelope(envelope: Dictionary) -> void:
	# Inside the app the teams arrive with their real attributes (no dev ratings).
	controller.handle_envelope(envelope, not EmbeddedApp.active())
	if EmbeddedApp.active():
		match str(envelope["type"]):
			"match.pause":
				get_tree().paused = true
				match_hud.set_status("PAUSED")
			"match.resume":
				get_tree().paused = false
				match_hud.set_status("")
			"match.quit":
				controller.match_flow.stop()
				get_tree().paused = true
	if envelope["type"] == "settings.update":
		ui.apply_settings(controller.left_handed, controller.controls_scale)
	elif envelope["type"] == "engine.error":
		ui.set_event_status("ENGINE ERROR: " + str(envelope["payload"]))
	elif envelope["type"] == "match.stats":
		ui.set_event_status("LocalTransport: match.start received; both sample teams loaded")

func _on_teams_spawned() -> void:
	_configure_crowd()
	ui.set_input_source(controller.input_source)
	ui.apply_settings(controller.left_handed, controller.controls_scale)
	ui.set_camera_follow_ball(true)
	var status: String = "Spawned 15 + 15 from match.start; away kit swap: %s" % str(controller.away_kit_swapped)
	if not BreakdownScenarioRunner.selected_fixture_path.is_empty() or BreakdownScenarioRunner.test_active:
		var breakdown_fixture: Dictionary = BreakdownScenarioRunner.test_config
		if not BreakdownScenarioRunner.selected_fixture_path.is_empty():
			breakdown_fixture = BreakdownScenarioRunner.load_fixture(BreakdownScenarioRunner.selected_fixture_path)
			BreakdownScenarioRunner.selected_fixture_path = ""
		if not BreakdownScenarioRunner.apply(controller, breakdown_fixture):
			status = "ERROR: breakdown setup failed"
		else:
			status = "Breakdown %s | J=A (PICK UP), K=B (DIVE), click = add to ruck, F1 overlay" % str(breakdown_fixture.get("id", "test"))
			ui.set_kick_status({"state": "idle"})
			breakdown_ground_overlay.debug_visible = true
			breakdown_bar_overlay.debug_visible = true
			ui.set_overlay_visible(true)
	elif not KickScenarioRunner.selected_fixture_path.is_empty():
		var kick_fixture_path: String = KickScenarioRunner.selected_fixture_path
		KickScenarioRunner.selected_fixture_path = ""
		var kick_fixture: Dictionary = KickScenarioRunner.load_fixture(kick_fixture_path)
		if not controller.configure_kick_scenario(kick_fixture):
			status = "ERROR: kick scenario setup failed"
		else:
			status = "Kick scenario %s running" % str(kick_fixture.get("id", "unknown"))
	elif KickTestRunner.test_active:
		if not controller.configure_kick_test(
			KickTestRunner.test_context,
			KickTestRunner.attack_dir,
			KickTestRunner.kicking,
			KickTestRunner.difficulty,
			KickTestRunner.grounding_y_m,
			KickTestRunner.penalty_distance_m
		):
			status = "ERROR: kick test setup failed"
		else:
			status = "Kick Test: %s | K locks / holds to charge" % KickContext.display_name(KickTestRunner.test_context)
	elif not PassingScenarioRunner.selected_fixture_path.is_empty():
		var fixture_path: String = PassingScenarioRunner.selected_fixture_path
		PassingScenarioRunner.selected_fixture_path = ""
		var fixture: Dictionary = PassingScenarioRunner.load_fixture(fixture_path)
		if not controller.configure_passing_scenario(fixture):
			status = "ERROR: passing scenario setup failed"
		else:
			status = "Scenario %s running" % str(fixture.get("id", "unknown"))
	elif not MatchFlowScenarioRunner.selected_fixture_path.is_empty():
		var flow_fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(MatchFlowScenarioRunner.selected_fixture_path)
		MatchFlowScenarioRunner.selected_fixture_path = ""
		if MatchFlowScenarioRunner.apply(controller, flow_fixture):
			match_flow_fixture_live = true
			status = "Match-flow scenario %s running" % str(flow_fixture.get("id", "?"))
		else:
			status = "ERROR: match-flow scenario setup failed"
	elif EmbeddedApp.active():
		# The app's match.start: play the full match (AI, injuries, subs, scrum taps on).
		controller.match_flow.start_match(controller.match_payload)
		ui.set_panel_visible(false)
		status = "Match from the app"
	elif MatchFlow.play_match_requested:
		MatchFlow.play_match_requested = false
		controller.match_flow.start_match(controller.match_payload)
		# Playtest fix (2026-12-14): a clean screen for play; F2 brings the Mock App panel back.
		ui.set_panel_visible(false)
		status = "Play match: F5 last 10 s, F6 end period, F7 carrier to try line, F8 carrier to touch"
	elif PassingScenarioRunner.passing_test_mode:
		PassingScenarioRunner.passing_test_mode = false
		controller.configure_passing_test()
		status = "Passing Test: steer while holding A PASS, release to throw"
	ui.set_event_status(status)

func _on_input_event(event: Dictionary) -> void:
	ui.set_event_status(
		"%s %s @ tick %d" % [
			str(event["button"]).to_upper(),
			"pressed" if event["pressed"] else "released",
			int(event["tick"])
		]
	)

func _on_button_event(button: String, pressed: bool) -> void:
	controller.input_source.emit_button(button, pressed, controller.simulation_tick)

func _on_settings_update(settings: Dictionary) -> void:
	bridge.send({"type": "settings.update", "payload": settings})

func _on_camera_target_toggled(follow_ball: bool) -> void:
	controller.set_camera_target_mode("ball" if follow_ball else "controlled")

func _on_record_toggled(enabled: bool) -> void:
	if enabled:
		controller.start_recording()
		ui.set_event_status("Recording fixed-tick input stream")
	else:
		var path: String = controller.stop_recording()
		ui.set_event_status("Replay saved to " + path if not path.is_empty() else "Replay save failed")

func _on_replay_requested() -> void:
	if controller.replay_last_recording():
		ui.set_input_source(controller.input_source)
		ui.set_event_status("Replaying the recorded command stream")

func _move_ball() -> void:
	controller.move_ball_placeholder_x(5.0)

func _give_ball_to_controlled() -> void:
	controller.dev_give_ball_to(controller.controlled_player)

func _on_ball_spilled(direction: String, team: String) -> void:
	ui.set_event_status("ball_spilled: %s (%s)" % [direction, team])

func _on_ball_entered_touch(position_px: Vector2) -> void:
	var position_m: Vector2 = PitchModel.px_to_m(position_px)
	ui.set_event_status("Ball entered touch at %.1fm, %.1fm" % [position_m.x, position_m.y])

func _on_ball_entered_in_goal(side: String) -> void:
	ui.set_event_status("Ball entered %s in-goal" % side)

func _on_ball_went_dead() -> void:
	ui.set_event_status("Ball went dead beyond the dead-ball line")

func _on_kick_resolved(result: KickResult) -> void:
	var message: String = "Kick %s | %s | %s" % [
		KickType.display_name(result.kick_type),
		"THROUGH POSTS" if result.through_posts else result.goal_check_reason,
		result.landing_zone
	]
	ui.set_event_status(message)
	if result.through_posts:
		ui.set_kick_status({"state": "resolved", "message": "KICK THROUGH POSTS"})

func _on_caught_on_full(player: RugbyPlayer, inside_own_22: bool) -> void:
	ui.set_event_status(
		"caught_on_full: %s | own 22: %s" % [
			player.player_definition.player_name,
			str(inside_own_22)
		]
	)

func _set_hitboxes(visible: bool) -> void:
	for player: RugbyPlayer in controller.players:
		player.set_debug_hitbox(visible)

func _set_window_preset(size: Vector2i) -> void:
	get_window().size = size

func _set_player_size_preset(preset_index: int) -> void:
	if not PlayerScaleModel.set_preset(preset_index):
		push_error("DEV-14: Could not select player size preset %d" % preset_index)
		return
	ui.set_size_preset(preset_index)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if event.pressed and event.keycode >= KEY_1 and event.keycode <= KEY_4 and penalty_menu.visible:
			penalty_menu.choose_index(int(event.keycode) - int(KEY_1))
		elif event.pressed and event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_set_player_size_preset(int(event.keycode) - int(KEY_1))
		elif event.keycode == KEY_J:
			_key_button_event("pass", event.pressed)
		elif event.keycode == KEY_K:
			_key_button_event("kick", event.pressed)
		elif event.pressed and event.keycode == KEY_TAB:
			controller.cycle_controlled_player()
		elif event.pressed and event.keycode == KEY_M:
			_move_ball()
		elif event.pressed and event.keycode == KEY_V:
			ui.set_defending(not controller.is_defending)
			controller.set_defending(ui.defending)
		elif event.pressed and event.keycode == KEY_F1:
			ui.set_overlay_visible(not ui.overlay_visible)
		elif event.pressed and event.keycode == KEY_F2:
			ui.set_panel_visible(not ui.panel_visible())
		elif event.pressed and event.keycode == KEY_F5 and controller.match_flow.enabled:
			controller.match_flow.cheat_last_ten_seconds()
		elif event.pressed and event.keycode == KEY_F6 and controller.match_flow.enabled:
			controller.match_flow.cheat_skip_to_period_end()
		elif event.pressed and event.keycode == KEY_F7:
			_cheat_move_carrier(Vector2(1.0, 0.0))
		elif event.pressed and event.keycode == KEY_F8:
			_cheat_move_carrier(Vector2(0.0, 1.0))
		elif event.pressed and event.keycode == KEY_F9 and controller.match_flow.enabled:
			controller.referee.cheat_whistle(RefereeModel.AWARD_PENALTY)
		elif event.pressed and event.keycode == KEY_F10 and controller.match_flow.enabled:
			controller.referee.cheat_whistle(RefereeModel.AWARD_SCRUM)
		elif event.pressed and event.keycode == KEY_R and BreakdownScenarioRunner.test_active:
			BreakdownScenarioRunner.apply(controller, BreakdownScenarioRunner.test_config)
			ui.set_event_status("Breakdown Test restarted")
		elif event.pressed and event.keycode == KEY_F3:
			# M8: live match stats (the panel also opens by itself at full time).
			stats_panel.toggle_live()
		elif event.pressed and event.keycode == KEY_P and controller.match_flow.enabled:
			# M7 SUB-02: P opens / closes the tactical (substitutions) menu at a stoppage.
			if controller.match_flow.sub_menu_open:
				controller.match_flow.close_sub_menu()
			else:
				subs_menu.request_open()
		elif event.pressed and event.keycode == KEY_ESCAPE and controller.match_flow.enabled and (controller.match_flow.sub_menu_open or controller.match_flow.can_open_tactical()):
			if controller.match_flow.sub_menu_open:
				controller.match_flow.close_sub_menu()
			else:
				subs_menu.request_open()
		elif event.pressed and event.keycode == KEY_ESCAPE:
			BreakdownScenarioRunner.test_active = false
			get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")

# DEV-04 cheat: teleport the carrier 2 m short of the try line (axis x) or 1 m from touch (axis y).
func _cheat_move_carrier(axis: Vector2) -> void:
	var carrier: RugbyPlayer = controller.ball.carrier
	if carrier == null:
		return
	var position_m: Vector2 = carrier.position_m()
	if axis.x > 0.0:
		position_m.x = PitchModel.opp_try_line_x(Vector2(float(carrier.attack_dir), 0.0)) - float(carrier.attack_dir) * 2.0
	else:
		position_m.y = MatchConstants.BOTTOM_TOUCHLINE_M - 1.0
	carrier.global_position = PitchModel.meters_to_px(position_m)

func _key_button_event(button: String, pressed: bool) -> void:
	controller.input_source.emit_button(button, pressed, controller.simulation_tick)

# The crowd wears the two teams' own colours (not a clash kit), shared by team strength.
func _configure_crowd() -> void:
	var crowd: CrowdStands = get_node_or_null("PitchLayer/Crowd") as CrowdStands
	var definition: MatchDefinition = controller.match_definition
	if crowd == null or definition == null:
		return
	var home_kit: Array[Color] = [definition.home.primary_color, definition.home.secondary_color]
	var away_kit: Array[Color] = [definition.away.primary_color, definition.away.secondary_color]
	crowd.configure(definition.home, definition.away, home_kit, away_kit, definition.seed)
