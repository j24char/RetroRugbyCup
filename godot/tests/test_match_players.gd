extends GutTest

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func test_ply_05_ctl_01_local_match_start_spawns_30_and_one_controlled_player() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	assert_eq(controller.players.size(), 30)
	assert_eq(controller.home_team.players.size(), 15)
	assert_eq(controller.away_team.players.size(), 15)
	assert_true(controller.away_kit_swapped)
	var controlled_count: int = 0
	for player: RugbyPlayer in controller.players:
		if player.controlled:
			controlled_count += 1
	assert_eq(controlled_count, 1)
	assert_eq(controller.controlled_player.player_definition.position_number, 11)
	assert_eq(controller.home_team.attack_dir, 1)
	assert_eq(controller.away_team.attack_dir, -1)
	var switch_target: RugbyPlayer = controller.home_team.players[2]
	switch_target.global_position = controller.ball_position
	controller.set_defending(true)
	controller.input_source.emit_button("pass", true, controller.simulation_tick)
	controller._physics_process(1.0 / float(MatchConstants.PLAYER_SIMULATION_HZ))
	assert_eq(controller.controlled_player, switch_target)
	controlled_count = 0
	for player: RugbyPlayer in controller.players:
		if player.controlled:
			controlled_count += 1
	assert_eq(controlled_count, 1)
	controller.apply_settings({"leftHanded": true, "controlsScale": 1.25})
	assert_true(controller.left_handed)
	assert_almost_eq(controller.controls_scale, 1.25, 0.0001)
	scene.queue_free()

func test_art_06_number_keys_resize_player_visuals_and_size_picker_readout() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var player: RugbyPlayer = scene.get_node("MatchController").controlled_player
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	for preset_index: int in range(MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.size()):
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_1 + preset_index
		event.pressed = true
		scene._unhandled_input(event)
		var height: float = MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX[preset_index]
		player._sync_scale()
		assert_almost_eq(PlayerScaleModel.active_body_height_px, height, 0.001)
		assert_almost_eq(player._sprite.scale.x, PlayerScaleModel.display_scale(height), 0.001)
		assert_eq(player._hitbox_shape.size, PlayerScaleModel.hitbox_rect_px(height).size)
		assert_eq(player._hitbox_node.position, PlayerScaleModel.hitbox_rect_px(height).get_center())
		assert_almost_eq(
			player._shadow.polygon[0].x * 2.0,
			PlayerScaleModel.shadow_size_px(height).x,
			0.001
		)
		assert_true(ui._size_readout.text.contains("%.0f px" % height))
		assert_true(ui._size_readout.text.contains("mm phone estimate"))
	assert_true(PlayerScaleModel.set_preset(PlayerScaleModel.default_preset_index()))
	player._sync_scale()
	scene.queue_free()

func test_inp_04_keyboard_button_events_use_the_fixed_tick_stream() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	var start_tick: int = controller.simulation_tick
	var received_events: Array[Dictionary] = []
	controller.input_event_received.connect(
		func(event: Dictionary) -> void: received_events.append(event)
	)
	var press: InputEventKey = InputEventKey.new()
	press.keycode = KEY_J
	press.pressed = true
	scene._unhandled_input(press)
	controller._physics_process(1.0 / float(MatchConstants.PLAYER_SIMULATION_HZ))
	var release: InputEventKey = InputEventKey.new()
	release.keycode = KEY_J
	release.pressed = false
	scene._unhandled_input(release)
	controller._physics_process(1.0 / float(MatchConstants.PLAYER_SIMULATION_HZ))
	assert_eq(received_events.size(), 2)
	assert_eq(received_events[0], {"button": "pass", "pressed": true, "tick": start_tick})
	assert_eq(received_events[1], {"button": "pass", "pressed": false, "tick": start_tick + 1})
	scene.queue_free()

func test_dev_08_recorded_commands_replay_all_30_final_positions() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	controller.set_physics_process(false)
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)
	controller.start_recording()
	for tick: int in range(90):
		var phase: float = float(tick) / 90.0 * TAU
		controller.input_source.set_joystick(Vector2(cos(phase), sin(phase)), 0.85)
		controller._physics_process(1.0 / float(MatchConstants.PLAYER_SIMULATION_HZ))
		for player: RugbyPlayer in controller.players:
			player._physics_process(1.0 / float(MatchConstants.PLAYER_SIMULATION_HZ))
	var recorded_positions: Array[Vector2] = controller.final_positions()
	var replay_path: String = controller.stop_recording()
	assert_true(not replay_path.is_empty())
	assert_true(controller.replay_last_recording())
	controller.set_physics_process(false)
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)
	for _tick: int in range(90):
		controller._physics_process(1.0 / float(MatchConstants.PLAYER_SIMULATION_HZ))
		for player: RugbyPlayer in controller.players:
			player._physics_process(1.0 / float(MatchConstants.PLAYER_SIMULATION_HZ))
	var replayed_positions: Array[Vector2] = controller.final_positions()
	assert_eq(replayed_positions.size(), 30)
	assert_eq(recorded_positions, replayed_positions)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(replay_path))
	scene.queue_free()
