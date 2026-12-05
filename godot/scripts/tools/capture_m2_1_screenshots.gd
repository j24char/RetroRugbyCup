extends SceneTree

const SCREENSHOT_DIR: String = "res://../docs/screenshots/m2_1"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const SPRITE_VIEWER_SCENE: PackedScene = preload("res://scenes/dev/SpriteViewer.tscn")

func _initialize() -> void:
	call_deferred("_capture_all")

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	PlayerScaleModel.set_preset(PlayerScaleModel.default_preset_index())
	var scene: Node2D = MATCH_SCENE.instantiate()
	window.add_child(scene)
	await _settle_frames(12)
	var controller: MatchController = scene.get_node("MatchController")
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	controller.set_physics_process(false)
	controller.set_camera_target_mode("controlled")
	for player: RugbyPlayer in controller.players:
		player.set_physics_process(false)
	ui._control_panel.visible = false
	ui._button_layer.visible = false
	ui._joystick.visible = false
	ui.set_overlay_visible(false)
	controller.camera.set_target(null)
	controller.camera.global_position = PitchModel.meters_to_px(Vector2(50.0, MatchConstants.GOAL_POST_CENTER_Y_M))
	controller.camera.zoom = Vector2.ONE
	var size_readout: Label = Label.new()
	size_readout.position = Vector2(18.0, 14.0)
	size_readout.add_theme_font_size_override("font_size", MatchConstants.DEV_PANEL_TITLE_FONT_SIZE)
	size_readout.add_theme_color_override("font_color", Color(1.0, 1.0, 0.9))
	size_readout.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	size_readout.add_theme_constant_override("shadow_offset_x", 2)
	size_readout.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(size_readout)

	for preset_index: int in range(MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.size()):
		_set_player_preset(preset_index, controller, ui)
		size_readout.text = _size_text(preset_index)
		await _settle_frames(3)
		await _save_capture("players-16-9-size-%d.png" % (preset_index + 1))
		if preset_index == PlayerScaleModel.default_preset_index():
			await _save_capture("teams-vs-team.png")

	window.size = Vector2i(MatchConstants.WINDOW_PRESET_19_5_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	await _settle_frames(4)
	for preset_index: int in range(MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.size()):
		_set_player_preset(preset_index, controller, ui)
		size_readout.text = _size_text(preset_index)
		await _settle_frames(3)
		await _save_capture("players-19-5-9-size-%d.png" % (preset_index + 1))

	_set_player_preset(PlayerScaleModel.default_preset_index(), controller, ui)
	controller.camera.zoom = Vector2.ONE * MatchConstants.CAM_DETAIL_INSPECTION_ZOOM
	controller.camera.set_process(false)
	controller.camera.global_position = PitchModel.meters_to_px(Vector2(
		0.0,
		MatchConstants.GOAL_POST_CENTER_Y_M
	))
	await _settle_frames(8)
	await _save_capture("pitch-goalpost-detail.png")

	scene.queue_free()
	await _settle_frames(4)
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	var viewer: Control = SPRITE_VIEWER_SCENE.instantiate()
	window.add_child(viewer)
	await _settle_frames(12)
	await _save_capture("sprite-viewer-directions-run-strip.png")
	var run_strip_preview: TextureRect = viewer._previews[24]["texture_rect"]
	await _save_crop("player-native-size.png", run_strip_preview, 18)
	viewer._on_zoom_toggled(true)
	await _settle_frames(4)
	await _save_capture("sprite-viewer-4x.png")
	await _save_crop("player-4x.png", run_strip_preview, 28)
	viewer._on_raw_toggled(true)
	await _settle_frames(4)
	await _save_capture("sprite-viewer-indexed-sheet.png")
	quit(0)

func _set_player_preset(
	preset_index: int,
	controller: MatchController,
	ui: PlayersTestUI
) -> void:
	if not PlayerScaleModel.set_preset(preset_index):
		push_error("DEV-14: Could not set screenshot size preset %d" % preset_index)
		return
	ui.set_size_preset(preset_index)
	for player: RugbyPlayer in controller.players:
		player._sync_scale()

func _size_text(preset_index: int) -> String:
	var body_height: float = MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX[preset_index]
	return "Player size %.0f px / %.1fx | %.1f%% screen | %.1f mm phone" % [
		body_height,
		PlayerScaleModel.display_scale(body_height),
		PlayerScaleModel.screen_height_percent(body_height),
		PlayerScaleModel.physical_height_mm(body_height)
	]

func _settle_frames(count: int) -> void:
	for _frame: int in range(count):
		await process_frame

func _save_capture(file_name: String) -> void:
	var image: Image = await _capture_image()
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(absolute_dir)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("DEV-14: Could not create M2.1 screenshot directory (%s)" % directory_error)
		return
	var result: Error = image.save_png(absolute_dir.path_join(file_name))
	if result != OK:
		push_error("DEV-14: Could not save M2.1 screenshot: " + file_name)
	else:
		print("Saved M2.1 screenshot: ", file_name)

func _save_crop(file_name: String, preview: TextureRect, margin: int) -> void:
	var screen_rect: Rect2 = preview.get_global_rect()
	var region: Rect2i = Rect2i(
		roundi(screen_rect.position.x) - margin,
		roundi(screen_rect.position.y) - margin,
		roundi(screen_rect.size.x) + margin * 2,
		roundi(screen_rect.size.y) + margin * 2
	)
	var source: Image = await _capture_image()
	region = region.intersection(Rect2i(Vector2i.ZERO, source.get_size()))
	var crop: Image = source.get_region(region)
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	var result: Error = crop.save_png(absolute_dir.path_join(file_name))
	if result != OK:
		push_error("DEV-14: Could not save cropped player screenshot: " + file_name)
	else:
		print("Saved M2.1 screenshot: ", file_name)

func _capture_image() -> Image:
	await RenderingServer.frame_post_draw
	return get_root().get_texture().get_image()
