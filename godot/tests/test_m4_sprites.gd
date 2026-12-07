extends GutTest

# ART-06 (M4): new tackle/breakdown animations exist for all 8 directions, mirror exactly,
# and grounded poses keep their lowest pixel on the feet row (Y-sort base).

const MIRROR_SOURCES: Dictionary = {5: 3, 6: 2, 7: 1}

func test_art_06_m4_animations_exist_with_frame_counts_for_all_directions() -> void:
	var frames: SpriteFrames = PlayerSpriteFactory.build_frames(PlayerSpriteFactory.load_texture())
	for animation: Dictionary in PlayerSpriteFactory.M4_ANIMATIONS:
		for direction: String in PlayerSpriteFactory.DIRECTIONS:
			var animation_name: String = str(animation["name"]) + "_" + direction
			assert_true(frames.has_animation(animation_name), animation_name)
			assert_eq(frames.get_frame_count(animation_name), int(animation["frames"]), animation_name)
			assert_eq(frames.get_animation_loop(animation_name), bool(animation["loop"]), animation_name)
	var expected: Dictionary = {"tackle": 3, "fall_tackled": 4, "fall_tackler": 4, "grounded_ruck": 2, "get_up": 3, "ruck_bind": 2, "fend": 2, "sidestep": 3, "dive": 3}
	for animation: Dictionary in PlayerSpriteFactory.M4_ANIMATIONS:
		assert_eq(int(animation["frames"]), int(expected[str(animation["name"])]))
	var total: int = PlayerSpriteFactory.M4_FIRST_COLUMN
	for animation: Dictionary in PlayerSpriteFactory.M4_ANIMATIONS:
		total += int(animation["frames"])
	assert_eq(total, MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES)

func test_art_06_m4_mirrors_and_grounded_base_row() -> void:
	var image: Image = Image.new()
	assert_eq(image.load(ProjectSettings.globalize_path(PlayerSpriteFactory.ATLAS_PATH)), OK)
	var size: int = MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
	for column: int in range(PlayerSpriteFactory.M4_FIRST_COLUMN, MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES):
		for target: int in MIRROR_SOURCES:
			var source: int = MIRROR_SOURCES[target]
			var mismatches: int = 0
			for y: int in range(size):
				for x: int in range(size):
					if image.get_pixel(column * size + x, target * size + y) != image.get_pixel(column * size + size - 1 - x, source * size + y):
						mismatches += 1
			assert_eq(mismatches, 0, "column %d direction %d" % [column, target])
	for animation_name: String in ["fall_tackled", "fall_tackler", "grounded_ruck"]:
		var first: int = PlayerSpriteFactory.m4_animation_column(animation_name)
		for direction: int in range(MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT):
			var lowest: int = -1
			for y: int in range(size):
				for x: int in range(size):
					if image.get_pixel((first + 1) * size + x, direction * size + y).a > 0.0:
						lowest = y
			assert_eq(lowest, size - 1, "%s keeps the body base on row 39" % animation_name)
