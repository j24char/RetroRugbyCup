extends GutTest

func test_art_04_kit_contrast_swaps_only_below_three_to_one() -> void:
	assert_lt(KitContrast.contrast_ratio(Color.BLACK, Color(0.30, 0.30, 0.30)), 3.0)
	assert_true(KitContrast.requires_swap(Color.BLACK, Color(0.30, 0.30, 0.30)))
	assert_false(KitContrast.requires_swap(Color.BLACK, Color(0.40, 0.40, 0.40)))
	assert_false(KitContrast.ratio_needs_swap(3.0))
	assert_false(KitContrast.ratio_needs_swap(3.1))
	assert_true(KitContrast.away_primary(
		Color.BLACK, Color(0.30, 0.30, 0.30), Color.GOLD
	).is_equal_approx(Color.GOLD))

func test_art_06_player_scale_and_derived_geometry_follow_every_preset() -> void:
	assert_almost_eq(MatchConstants.PLAYER_BODY_HEIGHT_PX, 64.0, 0.001)
	assert_almost_eq(MatchConstants.SPRITE_ART_BODY_PX, 32.0, 0.001)
	assert_almost_eq(MatchConstants.PLAYER_DISPLAY_SCALE, 2.0, 0.001)
	assert_almost_eq(
		MatchConstants.PX_PER_METER_Z,
		MatchConstants.PLAYER_BODY_HEIGHT_PX / MatchConstants.PLAYER_REFERENCE_HEIGHT_M,
		0.001
	)
	assert_eq(MatchConstants.PLAYER_SPRITE_FEET_ANCHOR_X_ART_PX, 20.0)
	assert_eq(MatchConstants.PLAYER_SPRITE_FEET_ANCHOR_Y_ART_PX, 40.0)
	for preset_index: int in range(MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.size()):
		assert_true(PlayerScaleModel.set_preset(preset_index))
		var height: float = MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX[preset_index]
		assert_almost_eq(PlayerScaleModel.active_display_scale(), MatchConstants.PLAYER_DISPLAY_SCALE_PRESETS[preset_index], 0.001)
		var hitbox: Rect2 = PlayerScaleModel.hitbox_rect_px(height)
		var art_scale: float = PlayerScaleModel.display_scale(height)
		assert_almost_eq(hitbox.position.y, -25.0 * art_scale, 0.001, "top of the box is at the shoulders (art row 15)")
		assert_almost_eq(hitbox.end.y, -8.0 * art_scale, 0.001, "bottom of the box is at the knees (art row 32)")
		assert_almost_eq(hitbox.size.x, 16.0 * art_scale, 0.001, "box is the torso width")
		assert_lt(hitbox.size.y, height, "the hitbox is smaller than the visible body")
		assert_almost_eq(PlayerScaleModel.shadow_size_px(height).x, height, 0.001)
		assert_almost_eq(PlayerScaleModel.marker_size_px(height).x, height * 2.0, 0.001)
		assert_almost_eq(PlayerScaleModel.arrow_length_px(height), height * MatchConstants.OFFSCREEN_ARROW_LENGTH_BODY_HEIGHT_RATIO, 0.001)
	assert_true(PlayerScaleModel.set_preset(PlayerScaleModel.default_preset_index()))

func test_art_06_palette_ramps_are_ordered_for_all_avatar_and_kit_colors() -> void:
	var colors: Array[Color] = []
	colors.append_array(PlayerSpriteFactory.SKIN_COLORS)
	colors.append_array(PlayerSpriteFactory.HAIR_COLORS)
	colors.append(Color.from_string("#16213E", Color.BLACK))
	colors.append(Color.from_string("#FFFFFF", Color.WHITE))
	colors.append(Color.from_string("#D8A52B", Color.BLACK))
	colors.append(Color.BLACK)
	colors.append(Color.WHITE)
	for base: Color in colors:
		var ramp: Array[Color] = PlayerSpriteFactory.color_ramp(base)
		assert_eq(ramp.size(), 3)
		assert_lt(_luminance(ramp[0]), _luminance(ramp[1]))
		assert_lt(_luminance(ramp[1]), _luminance(ramp[2]))

func test_inp_01_joystick_dead_zone_normalization_and_mirroring() -> void:
	var dead_zone: Dictionary = JoystickModel.process_offset(Vector2(20.0, 0.0), 100.0)
	assert_eq(dead_zone["magnitude"], 0.0)
	var half: Dictionary = JoystickModel.process_offset(Vector2(60.0, 0.0), 100.0)
	assert_almost_eq(half["direction"].length(), 1.0, 0.0001)
	assert_almost_eq(half["magnitude"], 0.5, 0.0001)
	var beyond: Dictionary = JoystickModel.process_offset(Vector2(0.0, 150.0), 100.0)
	assert_eq(beyond["magnitude"], 1.0)
	var normal_center: Vector2 = JoystickModel.center(Vector2(1920.0, 1080.0), false)
	var mirrored_center: Vector2 = JoystickModel.center(Vector2(1920.0, 1080.0), true)
	assert_eq(normal_center.y, mirrored_center.y)
	assert_almost_eq(normal_center.x + mirrored_center.x, 1920.0, 0.001)

func test_mkr_01_02_offscreen_arrow_edges_distance_and_visibility() -> void:
	var view: Rect2 = Rect2(Vector2.ZERO, Vector2(1000.0, 600.0))
	var left: Dictionary = OffscreenArrowModel.evaluate(Vector2(-240.0, 260.0), view)
	assert_true(left["visible"])
	assert_eq(left["edge"], "left")
	assert_eq(left["screen_position"], Vector2(0.0, 260.0))
	assert_eq(left["direction"], Vector2.LEFT)
	assert_almost_eq(left["distance_m"], 10.0, 0.001)
	var right: Dictionary = OffscreenArrowModel.evaluate(Vector2(1240.0, 340.0), view, 2.0)
	assert_eq(right["edge"], "right")
	assert_eq(right["screen_position"], Vector2(1000.0, 340.0))
	assert_almost_eq(right["distance_m"], 5.0, 0.001)
	assert_eq(OffscreenArrowModel.evaluate(Vector2(500.0, 300.0), view), {"visible": false})
	assert_eq(OffscreenArrowModel.evaluate(Vector2(500.0, -80.0), view)["edge"], "top")
	assert_eq(OffscreenArrowModel.evaluate(Vector2(500.0, 700.0), view)["edge"], "bottom")

func test_art_06_stride_cycle_speed_tracks_velocity_and_body_scale() -> void:
	var height: float = MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX[1]
	var stride: float = PlayerScaleModel.stride_length_px(height)
	assert_almost_eq(stride, height * MatchConstants.PLAYER_STRIDE_LENGTH_BODY_HEIGHT_RATIO, 0.001)
	assert_almost_eq(PlayerScaleModel.run_cycle_speed(200.0, height), 200.0 / stride, 0.001)
	assert_almost_eq(
		PlayerScaleModel.run_cycle_speed(200.0, height),
		PlayerScaleModel.run_cycle_speed(100.0, height) * 2.0,
		0.001
	)
	assert_almost_eq(
		PlayerScaleModel.run_cycle_speed(200.0, height * 2.0),
		PlayerScaleModel.run_cycle_speed(200.0, height) / 2.0,
		0.001
	)

func _luminance(color: Color) -> float:
	return 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b
