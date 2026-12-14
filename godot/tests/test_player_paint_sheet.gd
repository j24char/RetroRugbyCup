extends GutTest

# ART-06: hand-painting workflow. The painted colour sheet in art/players/ is the source of
# truth; import converts it to the alpha-indexed game atlas and mirrors SW/W/NW.

func _load(path: String) -> Image:
	var image: Image = Image.new()
	assert_eq(image.load(path), OK, path)
	image.convert(Image.FORMAT_RGBA8)
	return image

func _indices_equal(first: Image, second: Image) -> bool:
	if first.get_size() != second.get_size():
		return false
	for y: int in range(first.get_height()):
		for x: int in range(first.get_width()):
			if roundi(first.get_pixel(x, y).a * 255.0) != roundi(second.get_pixel(x, y).a * 255.0):
				return false
	return true

func test_art_06_palette_slots_are_distinct_and_complete() -> void:
	assert_eq(PlayerPaintSheet.slot_count(), 37, "transparent + 36 slots")
	assert_eq(PlayerPaintSheet.SLOT_HEX.size(), PlayerPaintSheet.slot_count())
	for first: int in range(1, PlayerPaintSheet.slot_count()):
		var a: Color = PlayerPaintSheet.slot_color(first)
		for second: int in range(first + 1, PlayerPaintSheet.slot_count()):
			var b: Color = PlayerPaintSheet.slot_color(second)
			var distance: int = absi(a.r8 - b.r8) + absi(a.g8 - b.g8) + absi(a.b8 - b.b8)
			assert_gt(distance, PlayerPaintSheet.COLOR_TOLERANCE * 6, "%s vs %s" % [PlayerPaintSheet.SLOT_NAMES[first], PlayerPaintSheet.SLOT_NAMES[second]])
	var gpl: String = PlayerPaintSheet.palette_gpl_text()
	assert_true(gpl.begins_with("GIMP Palette"))
	assert_eq(gpl.count("\n"), 4 + 36)

func test_art_06_committed_painted_sheet_matches_the_game_atlas() -> void:
	# Fails if someone painted the sheet but forgot to run the importer (or edited the atlas directly).
	var sheet: Image = _load(PlayerPaintSheet.paintable_path())
	var result: Dictionary = PlayerPaintSheet.import_paintable(sheet)
	assert_true(bool(result["ok"]), "\n".join(result["errors"]))
	if bool(result["ok"]):
		assert_true(_indices_equal(result["image"], _load(PlayerPaintSheet.atlas_path())), "run import_player_paintable.gd after painting")

func test_art_06_export_then_import_round_trips_exactly() -> void:
	var atlas: Image = _load(PlayerPaintSheet.atlas_path())
	var sheet: Image = PlayerPaintSheet.export_paintable(atlas)
	assert_eq(sheet.get_size(), PlayerPaintSheet.paintable_size())
	var result: Dictionary = PlayerPaintSheet.import_paintable(sheet)
	assert_true(bool(result["ok"]))
	var imported: Image = result["image"]
	assert_true(_indices_equal(imported, atlas))
	assert_eq(imported.get_pixel(20, 20).r, 1.0, "slot pixels are white with the index in alpha")

func test_art_06_import_mirrors_painted_directions_including_rotated_poses() -> void:
	var sheet: Image = PlayerPaintSheet.export_paintable(_load(PlayerPaintSheet.atlas_path()))
	var frame: Vector2i = PlayerPaintSheet.frame_size()
	var dive_column: int = PlayerSpriteFactory.m4_animation_column("dive")
	var tackle_column: int = PlayerSpriteFactory.m4_animation_column("fall_tackled")
	var ruck_column: int = PlayerSpriteFactory.m4_animation_column("ruck_bind")
	var marker: Color = PlayerPaintSheet.slot_color(23)
	# Paint one marker pixel in E (row 2) of dive, SE (row 3) of fall_tackled and NE (row 1) of ruck_bind.
	sheet.set_pixel(dive_column * frame.x + 3, 2 * frame.y + 5, marker)
	sheet.set_pixel(tackle_column * frame.x + 7, 3 * frame.y + 30, marker)
	sheet.set_pixel(ruck_column * frame.x + 1, 1 * frame.y + 2, marker)
	var result: Dictionary = PlayerPaintSheet.import_paintable(sheet)
	assert_true(bool(result["ok"]))
	var atlas: Image = result["image"]
	var cases: Array[Array] = [[dive_column, 3, 5, 2, 6], [tackle_column, 7, 30, 3, 5], [ruck_column, 1, 2, 1, 7]]
	for item: Array in cases:
		var column: int = item[0]
		var x: int = item[1]
		var y: int = item[2]
		var source_direction: int = item[3]
		var mirror_direction: int = item[4]
		assert_eq(roundi(atlas.get_pixel(column * frame.x + x, source_direction * frame.y + y).a * 255.0), 23)
		assert_eq(
			roundi(atlas.get_pixel(column * frame.x + frame.x - 1 - x, mirror_direction * frame.y + y).a * 255.0),
			23,
			"mirrored into %s" % PlayerPaintSheet.DIRECTION_NAMES[mirror_direction]
		)

func test_art_06_import_snaps_small_colour_drift_but_rejects_wrong_pixels() -> void:
	var sheet: Image = PlayerPaintSheet.export_paintable(_load(PlayerPaintSheet.atlas_path()))
	var skin: Color = PlayerPaintSheet.slot_color(19)
	sheet.set_pixel(5, 5, Color8(skin.r8 + 3, skin.g8 - 2, skin.b8 + 1, 255))
	var drift: Dictionary = PlayerPaintSheet.import_paintable(sheet)
	assert_true(bool(drift["ok"]), "a few levels of colour-profile drift still snap to the slot")
	assert_eq(roundi((drift["image"] as Image).get_pixel(5, 5).a * 255.0), 19)

	var dive_column: int = PlayerSpriteFactory.m4_animation_column("dive")
	var frame: Vector2i = PlayerPaintSheet.frame_size()
	sheet.set_pixel(dive_column * frame.x + 2, 4 * frame.y + 3, Color8(255, 0, 0, 255))
	sheet.set_pixel(1, 1, Color8(skin.r8, skin.g8, skin.b8, 180))
	var atlas_before: Image = _load(PlayerPaintSheet.atlas_path())
	var bad: Dictionary = PlayerPaintSheet.import_paintable(sheet)
	assert_false(bool(bad["ok"]))
	assert_null(bad["image"])
	assert_eq(int(bad["error_count"]), 2)
	var text: String = "\n".join(bad["errors"])
	assert_string_contains(text, "dive frame 1, direction S, pixel (2, 3)")
	assert_string_contains(text, "#FF0000")
	assert_string_contains(text, "Semi-transparent")
	assert_true(_indices_equal(atlas_before, _load(PlayerPaintSheet.atlas_path())), "nothing is written on failure")

func test_art_06_import_rejects_wrong_sheet_size() -> void:
	var sheet: Image = Image.create(100, 100, false, Image.FORMAT_RGBA8)
	var result: Dictionary = PlayerPaintSheet.import_paintable(sheet)
	assert_false(bool(result["ok"]))
	var expected: Vector2i = PlayerPaintSheet.paintable_size()
	assert_string_contains(str(result["errors"][0]), "%d x %d" % [expected.x, expected.y])

func test_art_06_column_layout_covers_every_atlas_column() -> void:
	var layout: Array[Dictionary] = PlayerPaintSheet.column_layout()
	var last: Dictionary = layout[layout.size() - 1]
	assert_eq(int(last["first_column"]) + int(last["frames"]), MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES)
	assert_eq(str(PlayerPaintSheet.column_label(PlayerSpriteFactory.m4_animation_column("grounded_ruck"))["animation"]), "grounded_ruck")
