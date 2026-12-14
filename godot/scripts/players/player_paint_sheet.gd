class_name PlayerPaintSheet
extends RefCounted

# Hand-painting workflow for the player sprites (ART-06).
#
# The game atlas (player_indexed.png) stores a palette slot in each pixel's alpha
# channel, which no paint program can show. The paintable sheet is the same art as
# ordinary colours: every palette slot has one fixed, clearly different reference
# colour. Artists paint the five authored directions (N, NE, E, SE, S) for every
# animation, including the tackle, fall, ruck, get-up, fend, sidestep and dive poses;
# the importer converts the colours back to slots and mirrors SW/W/NW from SE/E/NE.
#
# The painted PNG in art/players/ is the source of truth for the player art.

const PAINTABLE_DIRECTIONS: int = 5
const MIRROR_SOURCES: Dictionary = {5: 3, 6: 2, 7: 1}
const DIRECTION_NAMES: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
# A painted colour may drift this far per channel (0–255) and still snap to its slot,
# which absorbs colour-profile rounding in paint programs. Slots are far further apart.
const COLOR_TOLERANCE: int = 6
# Pixels at or below this alpha (0–255) count as transparent; anything else must be opaque.
const TRANSPARENT_MAX_ALPHA: int = 127
const OPAQUE_MIN_ALPHA: int = 250
const MAX_REPORTED_ERRORS: int = 40

const PAINTABLE_RELATIVE_PATH: String = "../art/players/player_paintable.png"
const PALETTE_RELATIVE_PATH: String = "../art/players/player_palette.gpl"

# Index 0 is transparent. Names match the shader / generator palette slots.
const SLOT_NAMES: Array[String] = [
	"transparent",
	"outline", "outline_highlight",
	"hair_1_shadow", "hair_1_base", "hair_1_highlight",
	"hair_2_shadow", "hair_2_base", "hair_2_highlight",
	"hair_3_shadow", "hair_3_base", "hair_3_highlight",
	"facial_1_shadow", "facial_1_base", "facial_1_highlight",
	"facial_2_shadow", "facial_2_base", "facial_2_highlight",
	"skin_shadow", "skin_base", "skin_highlight",
	"primary_shadow", "primary_base", "primary_highlight",
	"secondary_shadow", "secondary_base", "secondary_highlight",
	"shorts_shadow", "shorts_base", "shorts_highlight",
	"socks_shadow", "socks_base",
	"boots_shadow", "boots_base",
	"ball_shadow", "ball_base", "ball_highlight"
]
const SLOT_HEX: Array[String] = [
	"",
	"1A1C24", "9AA4B0",
	"3B2A20", "6B4A33", "9C7350",
	"5A2E5E", "8A4A8F", "BF7AC4",
	"1F5C5C", "2F8F8F", "6FC9C4",
	"6B2020", "A33838", "D9706A",
	"2E5A2E", "4C8C4C", "8CC48C",
	"8A5A3C", "C98F66", "F0C59C",
	"0E2A6E", "1F4FC2", "6E95F0",
	"8C8C80", "C8C8BC", "FFFFF0",
	"30384A", "4A566E", "707E98",
	"A0A040", "E0E070",
	"7A3E00", "B86A10",
	"B08A2A", "D8B450", "F4DC8C"
]

static func slot_count() -> int:
	return SLOT_NAMES.size()

static func slot_color(index: int) -> Color:
	if index == 0:
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color.html("#" + SLOT_HEX[index])

static func paintable_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join(PAINTABLE_RELATIVE_PATH).simplify_path()

static func palette_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join(PALETTE_RELATIVE_PATH).simplify_path()

static func atlas_path() -> String:
	return ProjectSettings.globalize_path(PlayerSpriteFactory.ATLAS_PATH)

static func frame_size() -> Vector2i:
	return Vector2i(
		MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX,
		MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
	)

static func paintable_size() -> Vector2i:
	var frame: Vector2i = frame_size()
	return Vector2i(frame.x * MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES, frame.y * PAINTABLE_DIRECTIONS)

static func atlas_size() -> Vector2i:
	var frame: Vector2i = frame_size()
	return Vector2i(
		frame.x * MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES,
		frame.y * MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT
	)

# Atlas column -> {"animation": name, "frame": 1-based frame}.
static func column_label(column: int) -> Dictionary:
	var columns: Array[Dictionary] = column_layout()
	for entry: Dictionary in columns:
		var first: int = int(entry["first_column"])
		var count: int = int(entry["frames"])
		if column >= first and column < first + count:
			return {"animation": str(entry["name"]), "frame": column - first + 1}
	return {"animation": "?", "frame": 0}

# Every animation in atlas order with its first column and frame count.
static func column_layout() -> Array[Dictionary]:
	var layout: Array[Dictionary] = []
	var base: Array[Array] = [
		["idle", MatchConstants.PLAYER_IDLE_FRAME_COUNT],
		["run", MatchConstants.PLAYER_RUN_FRAME_COUNT],
		["carry", MatchConstants.PLAYER_CARRY_FRAME_COUNT],
		["kick_punt", MatchConstants.PLAYER_KICK_FRAME_COUNT],
		["kick_place", MatchConstants.PLAYER_KICK_FRAME_COUNT],
		["kick_drop", MatchConstants.PLAYER_KICK_FRAME_COUNT]
	]
	var column: int = 0
	for item: Array in base:
		layout.append({"name": str(item[0]), "first_column": column, "frames": int(item[1])})
		column += int(item[1])
	for animation: Dictionary in PlayerSpriteFactory.M4_ANIMATIONS:
		layout.append({"name": str(animation["name"]), "first_column": column, "frames": int(animation["frames"])})
		column += int(animation["frames"])
	return layout

static func describe_pixel(x: int, y: int) -> String:
	var frame: Vector2i = frame_size()
	var column: int = x / frame.x
	var direction: int = y / frame.y
	var label: Dictionary = column_label(column)
	return "%s frame %d, direction %s, pixel (%d, %d) in the frame; sheet pixel (%d, %d)" % [
		label["animation"], label["frame"], DIRECTION_NAMES[direction],
		x % frame.x, y % frame.y, x, y
	]

# Game atlas (alpha-encoded slots, 8 directions) -> paintable colour sheet (5 directions).
static func export_paintable(atlas: Image) -> Image:
	var size: Vector2i = paintable_size()
	var sheet: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y: int in range(size.y):
		for x: int in range(size.x):
			var index: int = roundi(atlas.get_pixel(x, y).a * 255.0)
			if index > 0 and index < slot_count():
				sheet.set_pixel(x, y, slot_color(index))
	return sheet

# Re-lays a sheet (paintable or atlas) from old_frame-square frames into new_frame-square
# frames, each old frame bottom-centred (the feet stay on the bottom row, centred). Pixels
# are copied unchanged, so slot data in an atlas survives. `rows` = frame rows in the sheet.
static func respace(sheet: Image, old_frame: int, new_frame: int, rows: int) -> Image:
	var columns: int = sheet.get_width() / old_frame
	var result: Image = Image.create(columns * new_frame, rows * new_frame, false, Image.FORMAT_RGBA8)
	result.fill(Color(0.0, 0.0, 0.0, 0.0))
	var source: Image = sheet
	if source.get_format() != Image.FORMAT_RGBA8:
		source = sheet.duplicate()
		source.convert(Image.FORMAT_RGBA8)
	var offset: Vector2i = Vector2i((new_frame - old_frame) / 2, new_frame - old_frame)
	for row: int in range(rows):
		for column: int in range(columns):
			result.blit_rect(
				source,
				Rect2i(column * old_frame, row * old_frame, old_frame, old_frame),
				Vector2i(column * new_frame, row * new_frame) + offset
			)
	return result

# Paintable colour sheet -> {"ok", "image" (game atlas or null), "errors", "error_count"}.
static func import_paintable(sheet: Image) -> Dictionary:
	var errors: Array[String] = []
	var error_count: int = 0
	var expected: Vector2i = paintable_size()
	if sheet.get_width() != expected.x or sheet.get_height() != expected.y:
		errors.append("The painted sheet is %d x %d but must be exactly %d x %d (%d frames of %d x %d, rows N, NE, E, SE, S)." % [
			sheet.get_width(), sheet.get_height(), expected.x, expected.y,
			MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES, frame_size().x, frame_size().y
		])
		return {"ok": false, "image": null, "errors": errors, "error_count": 1}
	if sheet.get_format() != Image.FORMAT_RGBA8:
		sheet = sheet.duplicate()
		sheet.convert(Image.FORMAT_RGBA8)
	var lookup: Array[Vector3i] = []
	for index: int in range(slot_count()):
		var color: Color = slot_color(index)
		lookup.append(Vector3i(color.r8, color.g8, color.b8))
	var full: Vector2i = atlas_size()
	var atlas: Image = Image.create(full.x, full.y, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y: int in range(expected.y):
		for x: int in range(expected.x):
			var pixel: Color = sheet.get_pixel(x, y)
			var alpha: int = pixel.a8
			if alpha <= TRANSPARENT_MAX_ALPHA:
				continue
			if alpha < OPAQUE_MIN_ALPHA:
				error_count += 1
				if errors.size() < MAX_REPORTED_ERRORS:
					errors.append("Semi-transparent pixel (alpha %d): %s. Use fully opaque or fully transparent pixels only." % [alpha, describe_pixel(x, y)])
				continue
			var index: int = _nearest_slot(Vector3i(pixel.r8, pixel.g8, pixel.b8), lookup)
			if index < 0:
				error_count += 1
				if errors.size() < MAX_REPORTED_ERRORS:
					errors.append("Colour #%s is not in the palette: %s." % [pixel.to_html(false).to_upper(), describe_pixel(x, y)])
				continue
			atlas.set_pixel(x, y, Color(1.0, 1.0, 1.0, float(index) / 255.0))
	if error_count > 0:
		if error_count > errors.size():
			errors.append("... and %d more." % (error_count - errors.size()))
		return {"ok": false, "image": null, "errors": errors, "error_count": error_count}
	_mirror_directions(atlas)
	return {"ok": true, "image": atlas, "errors": errors, "error_count": 0}

static func _nearest_slot(rgb: Vector3i, lookup: Array[Vector3i]) -> int:
	for index: int in range(1, lookup.size()):
		var reference: Vector3i = lookup[index]
		if (
			absi(rgb.x - reference.x) <= COLOR_TOLERANCE
			and absi(rgb.y - reference.y) <= COLOR_TOLERANCE
			and absi(rgb.z - reference.z) <= COLOR_TOLERANCE
		):
			return index
	return -1

static func _mirror_directions(atlas: Image) -> void:
	var frame: Vector2i = frame_size()
	for target: int in MIRROR_SOURCES:
		var source: int = MIRROR_SOURCES[target]
		for column: int in range(MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES):
			var origin_x: int = column * frame.x
			for y: int in range(frame.y):
				for x: int in range(frame.x):
					atlas.set_pixel(
						origin_x + x,
						target * frame.y + y,
						atlas.get_pixel(origin_x + frame.x - 1 - x, source * frame.y + y)
					)

# GIMP/Aseprite/Krita palette file with the slot names, so painters pick exact colours.
static func palette_gpl_text() -> String:
	var lines: PackedStringArray = PackedStringArray([
		"GIMP Palette",
		"Name: RetroRugbyCup players",
		"Columns: 3",
		"# Paint only with these colours. Each one is a palette slot the game recolours.",
	])
	for index: int in range(1, slot_count()):
		var color: Color = slot_color(index)
		lines.append("%3d %3d %3d\t%02d %s" % [color.r8, color.g8, color.b8, index, SLOT_NAMES[index]])
	return "\n".join(lines) + "\n"

# Imports the painted sheet from disk and writes the game atlas. Returns the import result.
static func import_file(sheet_path: String = "", output_path: String = "") -> Dictionary:
	var source: String = sheet_path if sheet_path != "" else paintable_path()
	var target: String = output_path if output_path != "" else atlas_path()
	var sheet: Image = Image.new()
	var load_error: Error = sheet.load(source)
	if load_error != OK:
		var missing: Array[String] = ["Could not load the painted sheet %s (error %d)." % [source, load_error]]
		return {"ok": false, "image": null, "errors": missing, "error_count": 1}
	var result: Dictionary = import_paintable(sheet)
	if not bool(result["ok"]):
		return result
	var image: Image = result["image"]
	var save_error: Error = image.save_png(target)
	if save_error != OK:
		var failed: Array[String] = ["Could not write the game atlas %s (error %d)." % [target, save_error]]
		return {"ok": false, "image": null, "errors": failed, "error_count": 1}
	return result
