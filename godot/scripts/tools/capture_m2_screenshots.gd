extends SceneTree

const SCREENSHOT_DIR: String = "res://../docs/screenshots/m2"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const DIRECTION_NAMES: Array[String] = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]

func _initialize() -> void:
	call_deferred("_capture_all")

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	var scene: Node2D = MATCH_SCENE.instantiate()
	window.add_child(scene)
	for _frame: int in range(6):
		await process_frame
	var controller: MatchController = scene.get_node("MatchController")
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	var controlled: RugbyPlayer = controller.controlled_player
	controlled.set_physics_process(false)
	controller.set_physics_process(false)
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)
	controller.set_camera_target_mode("ball")
	controller.camera.set_target(null)
	controller.camera.global_position.x = PitchModel.meters_to_px(
		Vector2(50.0, MatchConstants.GOAL_POST_CENTER_Y_M)
	).x
	ui.set_camera_follow_ball(true)
	await _settle_frames(30)
	ui.set_overlay_visible(false)
	await _settle_frames(2)
	await _save_capture("00-mock-app-panel.png")
	ui._control_panel.visible = false
	ui._button_layer.visible = false
	ui._joystick.visible = false
	await _settle_frames(8)
	await _save_capture("01-players-test-16-9.png")
	ui._button_layer.visible = true
	ui._joystick.visible = true

	for direction: int in range(DIRECTION_NAMES.size()):
		controlled.facing = direction
		controlled.velocity = FacingModel.direction_for_facing(direction) * 210.0
		controlled.state = RugbyPlayer.STATE_RUNNING
		controlled._update_animation()
		await _settle_frames(10)
		await _save_capture("run-%s.png" % DIRECTION_NAMES[direction])
	controlled.velocity = Vector2.ZERO
	controlled.facing = FacingModel.EAST
	controlled.state = RugbyPlayer.STATE_IDLE
	controlled._update_animation()

	for index: int in range(6):
		var player: RugbyPlayer = controller.home_team.players[index]
		player.player_definition.skin_tone = index
		player.player_definition.hair_style = (index % 3) + 1
		player.player_definition.hair_color = index
		player.player_definition.facial_hair = index % 3
		player._sprite.material = PlayerSpriteFactory.create_material(
			player.player_definition,
			player.shirt_primary,
			player.shirt_secondary
		)
	await _settle_frames(8)
	await _save_capture("10-skin-hair-variation-and-kit-swap.png")

	controller.set_camera_target_mode("ball")
	controlled.global_position = PitchModel.meters_to_px(Vector2(0.0, MatchConstants.GOAL_POST_CENTER_Y_M))
	await _settle_frames(30)
	await _save_capture("11-marker-offscreen-arrow.png")

	controlled.global_position = PitchModel.meters_to_px(Vector2(41.0, 25.0))
	controller.set_camera_target_mode("controlled")
	controller.apply_settings({"leftHanded": true, "controlsScale": 1.0})
	ui.apply_settings(true, 1.0)
	await _settle_frames(24)
	await _save_capture("12-left-handed-controls.png")

	window.size = Vector2i(MatchConstants.WINDOW_PRESET_19_5_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	await _settle_frames(24)
	await _save_capture("13-players-test-19-5-9.png")
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	await _settle_frames(24)
	await _save_capture("14-players-test-16-9-controls.png")
	quit(0)

func _settle_frames(count: int) -> void:
	for _frame: int in range(count):
		await process_frame

func _save_capture(file_name: String) -> void:
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	await RenderingServer.frame_post_draw
	var screenshot: Image = get_root().get_texture().get_image()
	var result: Error = screenshot.save_png(absolute_dir.path_join(file_name))
	if result != OK:
		push_error("DEV-14: Could not save M2 screenshot: " + file_name)
	else:
		print("Saved M2 screenshot: ", file_name)
