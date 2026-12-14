extends GutTest

const DIRECTIONS: Array[String] = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const MIRROR_SOURCES: Dictionary = {5: 3, 6: 2, 7: 1}
const ANIMATION_COLUMNS: Array[int] = [0, 4, 10, 16, 19, 22]
const ANIMATION_FRAME_COUNTS: Array[int] = [4, 6, 6, 3, 3, 3]

func test_art_06_indexed_atlas_contains_all_required_palette_indices_and_animations() -> void:
	var image: Image = Image.new()
	var result: Error = image.load(ProjectSettings.globalize_path(PlayerSpriteFactory.ATLAS_PATH))
	assert_eq(result, OK)
	assert_eq(image.get_width(), MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES * MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX)
	assert_eq(image.get_height(), MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT * MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX)

	var palette_indices: Dictionary = {}
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var pixel: Color = image.get_pixel(x, y)
			var index: int = roundi(pixel.a * 255.0)
			palette_indices[index] = true
			if index > 0:
				assert_almost_eq(pixel.r, 1.0, 0.001)
				assert_almost_eq(pixel.g, 1.0, 0.001)
				assert_almost_eq(pixel.b, 1.0, 0.001)
	assert_true(palette_indices.has(0), "Transparent pixels should remain in the sheet")
	for index: int in range(1, 37):
		assert_true(palette_indices.has(index), "Missing palette index %d" % index)
	for index: int in palette_indices:
		assert_true(index >= 0 and index <= 36, "Unexpected palette index %d" % index)

	var texture: Texture2D = PlayerSpriteFactory.load_texture()
	var frames: SpriteFrames = PlayerSpriteFactory.build_frames(texture)
	assert_eq(
		frames.get_animation_names().size(),
		DIRECTIONS.size() * MatchConstants.PLAYER_SPRITE_ANIMATION_COUNT
	)
	for direction: String in DIRECTIONS:
		assert_eq(frames.get_frame_count("idle_" + direction), MatchConstants.PLAYER_IDLE_FRAME_COUNT)
		assert_eq(frames.get_frame_count("run_" + direction), MatchConstants.PLAYER_RUN_FRAME_COUNT)
		assert_eq(frames.get_frame_count("carry_" + direction), MatchConstants.PLAYER_CARRY_FRAME_COUNT)
		for animation: String in ["kick_punt", "kick_place", "kick_drop"]:
			var animation_name: String = animation + "_" + direction
			assert_eq(frames.get_frame_count(animation_name), MatchConstants.PLAYER_KICK_FRAME_COUNT)
			assert_false(frames.get_animation_loop(animation_name))

func test_art_06_mirrored_directions_are_exact_horizontal_mirrors() -> void:
	var image: Image = Image.new()
	assert_eq(image.load(ProjectSettings.globalize_path(PlayerSpriteFactory.ATLAS_PATH)), OK)
	for target_direction: int in MIRROR_SOURCES:
		var source_direction: int = MIRROR_SOURCES[target_direction]
		for animation: int in range(ANIMATION_COLUMNS.size()):
			for frame: int in range(ANIMATION_FRAME_COUNTS[animation]):
				var source_x: int = (ANIMATION_COLUMNS[animation] + frame) * MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
				var target_x: int = source_x
				var source_y: int = source_direction * MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
				var target_y: int = target_direction * MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
				for y: int in range(MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX):
					for x: int in range(MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX):
						assert_eq(
							image.get_pixel(target_x + x, target_y + y),
							image.get_pixel(
								source_x + MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX - 1 - x,
								source_y + y
							)
						)

func test_art_06_kick_actions_have_distinct_poses() -> void:
	var image: Image = Image.new()
	assert_eq(image.load(ProjectSettings.globalize_path(PlayerSpriteFactory.ATLAS_PATH)), OK)
	assert_true(_animation_regions_differ(image, 16, 19, 4))
	assert_true(_animation_regions_differ(image, 16, 22, 4))

func test_art_06_idle_body_height_and_run_feet_row_stay_stable() -> void:
	var image: Image = Image.new()
	assert_eq(image.load(ProjectSettings.globalize_path(PlayerSpriteFactory.ATLAS_PATH)), OK)
	var frame_width: int = MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
	var frame_height: int = MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
	for direction: int in [2, 4]:
		var top: int = frame_height
		var bottom: int = -1
		for y: int in range(frame_height):
			for x: int in range(frame_width):
				if _palette_index(image, x, direction * frame_height + y) > 0:
					top = mini(top, y)
					bottom = maxi(bottom, y)
		assert_almost_eq(float(bottom - top + 1), MatchConstants.SPRITE_ART_BODY_PX, 1.0)

	for direction: int in range(MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT):
		for column: int in range(MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES):
			var foot_found: bool = false
			var opaque_count: int = 0
			for y: int in range(frame_height):
				for x: int in range(frame_width):
					if _palette_index(image, column * frame_width + x, direction * frame_height + y) > 0:
						opaque_count += 1
						if y == frame_height - 1:
							foot_found = true
			assert_true(foot_found, "Frame %d:%d has a vertically shifted foot row" % [direction, column])
			# Bounds scale with the painted body size (100-700 pixels for a 32 px body).
			var area_scale: float = pow(MatchConstants.SPRITE_ART_BODY_PX / 32.0, 2.0)
			assert_gte(opaque_count, int(100.0 * area_scale))
			assert_lte(opaque_count, int(700.0 * area_scale))

func _palette_index(image: Image, x: int, y: int) -> int:
	return roundi(image.get_pixel(x, y).a * 255.0)

func _animation_regions_differ(
	image: Image,
	first_column: int,
	second_column: int,
	direction: int
) -> bool:
	var frame_width: int = MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
	var frame_height: int = MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
	for frame: int in range(MatchConstants.PLAYER_KICK_FRAME_COUNT):
		for y: int in range(frame_height):
			for x: int in range(frame_width):
				if image.get_pixel(
					(first_column + frame) * frame_width + x,
					direction * frame_height + y
				) != image.get_pixel(
					(second_column + frame) * frame_width + x,
					direction * frame_height + y
				):
					return true
	return false
