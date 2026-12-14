extends SceneTree

# The retired procedural art is drawn in the legacy 40 x 40 frames, then re-laid into the
# current frame size (PlayerPaintSheet.respace) before saving.
const FRAME_WIDTH: int = MatchConstants.LEGACY_PLAYER_SPRITE_FRAME_ART_PX
const FRAME_HEIGHT: int = MatchConstants.LEGACY_PLAYER_SPRITE_FRAME_ART_PX
const DIRECTION_COUNT: int = MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT
const ANIMATION_COUNT: int = MatchConstants.PLAYER_SPRITE_ANIMATION_COUNT
const AUTHORED_DIRECTIONS: Array[int] = [0, 1, 2, 3, 4]
const MIRROR_SOURCES: Dictionary = {5: 3, 6: 2, 7: 1}
const IDLE_FRAMES: int = MatchConstants.PLAYER_IDLE_FRAME_COUNT
const RUN_FRAMES: int = MatchConstants.PLAYER_RUN_FRAME_COUNT
const CARRY_FRAMES: int = MatchConstants.PLAYER_CARRY_FRAME_COUNT
const ATLAS_FRAMES: int = MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES
const ATLAS_PATH: String = "res://assets/sprites/players/player_indexed.png"

const PALETTE_INDEX: Dictionary = {
	"transparent": 0,
	"outline": 1,
	"outline_highlight": 2,
	"hair_1_shadow": 3,
	"hair_1_base": 4,
	"hair_1_highlight": 5,
	"hair_2_shadow": 6,
	"hair_2_base": 7,
	"hair_2_highlight": 8,
	"hair_3_shadow": 9,
	"hair_3_base": 10,
	"hair_3_highlight": 11,
	"facial_1_shadow": 12,
	"facial_1_base": 13,
	"facial_1_highlight": 14,
	"facial_2_shadow": 15,
	"facial_2_base": 16,
	"facial_2_highlight": 17,
	"skin_shadow": 18,
	"skin_base": 19,
	"skin_highlight": 20,
	"primary_shadow": 21,
	"primary_base": 22,
	"primary_highlight": 23,
	"secondary_shadow": 24,
	"secondary_base": 25,
	"secondary_highlight": 26,
	"shorts_shadow": 27,
	"shorts_base": 28,
	"shorts_highlight": 29,
	"socks_shadow": 30,
	"socks_base": 31,
	"boots_shadow": 32,
	"boots_base": 33,
	"ball_shadow": 34,
	"ball_base": 35,
	"ball_highlight": 36
}

const KICK_ANIMATION_END: int = 6
const SCRATCH_SIZE: int = 64
const SCRATCH_PIVOT: Vector2 = Vector2(32.0, 44.0)
const RUN_STRIDE: Array[int] = [-2, -1, 1, 2, 1, -1]
const RUN_BOB: Array[int] = [0, -1, 0, 1, 0, -1]

var atlas: Image

func _initialize() -> void:
	# The procedural generator is retired: the hand-painted sheet in art/players/ is the
	# source of truth (see docs/sprite-painting.md). Regenerating would discard that art.
	if FileAccess.file_exists(PlayerPaintSheet.paintable_path()) and not OS.get_cmdline_user_args().has("--force"):
		push_error("ART-06: generate_player_atlas.gd is retired; the player art is painted in %s. Run import_player_paintable.gd instead (or pass -- --force to overwrite the game atlas with the old procedural art)." % PlayerPaintSheet.paintable_path())
		quit(1)
		return
	atlas = Image.create(FRAME_WIDTH * ATLAS_FRAMES, FRAME_HEIGHT * DIRECTION_COUNT, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0.0, 0.0, 0.0, 0.0))
	_draw_authored_rows()
	_mirror_rows()
	atlas = PlayerPaintSheet.respace(atlas, FRAME_WIDTH, MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX, DIRECTION_COUNT)

	var absolute_path: String = ProjectSettings.globalize_path(ATLAS_PATH)
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("Could not create player sprite directory: %s (%s)" % [absolute_path.get_base_dir(), directory_error])
		quit(1)
		return
	var error: Error = atlas.save_png(absolute_path)
	if error != OK:
		push_error("Could not save player sprite atlas: %s (%s)" % [absolute_path, error])
		quit(1)
		return

	print("Generated indexed player sprite atlas: %d x %d (%d frames, %d directions)" % [
		atlas.get_width(),
		atlas.get_height(),
		ATLAS_FRAMES,
		DIRECTION_COUNT
	])
	quit()

func _draw_authored_rows() -> void:
	for direction: int in AUTHORED_DIRECTIONS:
		for frame: int in range(IDLE_FRAMES):
			_draw_frame(_frame_origin(direction, 0, frame), direction, "idle", frame)
		for frame: int in range(RUN_FRAMES):
			_draw_frame(_frame_origin(direction, 1, frame), direction, "run", frame)
			_draw_frame(_frame_origin(direction, 2, frame), direction, "carry", frame)
		for animation: int in range(3, KICK_ANIMATION_END):
			var animation_name: String = _kick_animation_name(animation)
			for frame: int in range(MatchConstants.PLAYER_KICK_FRAME_COUNT):
				_draw_frame(_frame_origin(direction, animation, frame), direction, animation_name, frame)
		for animation: int in range(KICK_ANIMATION_END, ANIMATION_COUNT):
			var m4_name: String = _m4_name(animation)
			for frame: int in range(_frame_count(animation)):
				_draw_m4_frame(_frame_origin(direction, animation, frame), direction, m4_name, frame)

func _mirror_rows() -> void:
	for target_direction: int in MIRROR_SOURCES:
		var source_direction: int = MIRROR_SOURCES[target_direction]
		for animation: int in range(ANIMATION_COUNT):
			for frame: int in range(_frame_count(animation)):
				var source: Vector2i = _frame_origin(source_direction, animation, frame)
				var target: Vector2i = _frame_origin(target_direction, animation, frame)
				for y: int in range(FRAME_HEIGHT):
					for x: int in range(FRAME_WIDTH):
						atlas.set_pixel(
							target.x + x,
							target.y + y,
							atlas.get_pixel(source.x + FRAME_WIDTH - 1 - x, source.y + y)
						)

func _draw_frame(origin: Vector2i, direction: int, animation: String, frame: int) -> void:
	if animation.begins_with("kick_"):
		_draw_kick_frame(origin, direction, animation, frame)
		return
	var is_moving: bool = animation != "idle"
	var phase: int = RUN_STRIDE[frame] if is_moving else 0
	var body_bob: int = RUN_BOB[frame] if animation == "run" else (1 if animation == "idle" and frame == 3 else 0)
	_draw_legs(origin, direction, phase)
	_draw_arms(origin, direction, phase, body_bob, animation == "carry", false)
	_draw_torso(origin, body_bob)
	_draw_arms(origin, direction, phase, body_bob, animation == "carry", true)
	_draw_head(origin, direction)
	if animation == "carry":
		_draw_rugby_ball(origin, direction)

func _draw_kick_frame(origin: Vector2i, direction: int, animation: String, frame: int) -> void:
	var phase: int = RUN_STRIDE[frame * 2]
	var body_bob: int = -1 if animation == "kick_drop" and frame == 1 else 0
	_draw_legs(origin, direction, phase)
	_draw_arms(origin, direction, phase, body_bob, false, false)
	_draw_torso(origin, body_bob)
	_draw_arms(origin, direction, phase, body_bob, false, true)
	_draw_head(origin, direction)
	var side_view: bool = direction == 2 or direction == 6
	var foot_x: int = 22 if side_view else (20 + phase)
	var foot_y: int = 28
	if frame == 0:
		foot_y = 30
	elif frame == 2:
		foot_x += 3
		foot_y = 25
	if animation == "kick_drop":
		foot_x += 2
		if frame == 0:
			foot_y -= 1
		elif frame == 2:
			foot_y += 1
	_box(origin, foot_x - 2, foot_y, 9, 6, "outline")
	_box(origin, foot_x - 1, foot_y + 1, 7, 4, "boots_shadow")
	_line(origin, foot_x, foot_y + 1, 5, "boots_base")
	var arm_x: int = 8 if side_view else 10
	var arm_raise: int = -4 if frame == 1 else -2
	if animation == "kick_place":
		arm_raise += 2
	elif animation == "kick_drop":
		arm_raise += 2 if frame == 0 else (-1 if frame == 2 else 0)
	if frame == 2:
		arm_raise -= 2
	_box(origin, arm_x, 13 + arm_raise, 5, 9, "outline")
	_box(origin, arm_x + 1, 14 + arm_raise, 3, 7, "primary_base")
	_pixel(origin, arm_x + 2, 20 + arm_raise, _color("skin_base"))
	if frame < MatchConstants.PLAYER_KICK_CONTACT_FRAME_INDEX:
		_draw_rugby_ball(origin, direction)

func _draw_legs(origin: Vector2i, direction: int, phase: int) -> void:
	var front_x: int = 14
	var back_x: int = 21
	if direction == 2 or direction == 6:
		front_x = 18
		back_x = 11
	_draw_leg(origin, back_x - phase, false)
	_draw_leg(origin, front_x + phase, true)

func _draw_leg(origin: Vector2i, x: int, foreground: bool) -> void:
	_box(origin, x, 27, 7, 13, "outline")
	_box(origin, x + 1, 28, 5, 5, "skin_shadow")
	_box(origin, x + 2, 28, 2, 4, "skin_base")
	_pixel(origin, x + 2, 29, _color("skin_highlight"))
	_box(origin, x + 1, 32, 5, 6, "socks_shadow")
	_box(origin, x + 2, 32, 3, 5, "socks_base")
	_line(origin, x + 2, 33, 3, "secondary_base")
	_box(origin, x, 37, 8, 3, "outline")
	_box(origin, x + 1, 38, 6, 1, "boots_base" if foreground else "boots_shadow")
	_pixel(origin, x + 4, 38, _color("outline_highlight"))

func _draw_arms(
	origin: Vector2i,
	direction: int,
	phase: int,
	body_bob: int,
	carrying: bool,
	foreground_pass: bool
) -> void:
	var is_side: bool = direction == 2 or direction == 6
	var left_x: int = 10 if not is_side else 9
	var right_x: int = 26 if not is_side else 25
	if carrying:
		if foreground_pass:
			_draw_arm(origin, 16, 18 + body_bob, true)
			_draw_arm(origin, 22, 18 + body_bob, true)
	else:
		if foreground_pass:
			_draw_arm(origin, right_x - phase, 15 + body_bob, false)
		else:
			_draw_arm(origin, left_x + phase, 15 + body_bob, false)

func _draw_arm(origin: Vector2i, x: int, y: int, carrying: bool) -> void:
	_box(origin, x, y, 5, 10, "outline")
	_box(origin, x + 1, y + 1, 3, 7, "primary_shadow")
	_line(origin, x + 1, y + 2, 3, "primary_base")
	_box(origin, x + 1, y + 8, 3, 4, "skin_base")
	_pixel(origin, x + (2 if carrying else 1), y + 9, _color("skin_highlight"))

func _draw_torso(origin: Vector2i, body_bob: int) -> void:
	var y: int = 15 + body_bob
	_box(origin, 12, y, 16, 13, "outline")
	_box(origin, 13, y + 1, 14, 11, "primary_shadow")
	_box(origin, 14, y + 1, 10, 10, "primary_base")
	_box(origin, 15, y + 2, 6, 8, "primary_highlight")
	_line(origin, 15, y + 2, 3, "secondary_highlight")
	_line(origin, 16, y + 4, 8, "secondary_base")
	_line(origin, 16, y + 7, 8, "secondary_base")
	_pixel(origin, 14, y + 3, _color("secondary_shadow"))
	_pixel(origin, 24, y + 3, _color("secondary_highlight"))
	_box(origin, 13, y + 10, 14, 5, "shorts_shadow")
	_box(origin, 14, y + 10, 12, 4, "shorts_base")
	_line(origin, 15, y + 11, 8, "shorts_highlight")
	_box(origin, 13, y + 10, 2, 4, "secondary_base")
	_box(origin, 25, y + 10, 2, 4, "secondary_base")
	_pixel(origin, 20, y + 13, _color("outline_highlight"))

func _draw_head(origin: Vector2i, direction: int) -> void:
	# Solid rounded-rectangle head: a one-pixel outline around a fully filled
	# 8x6 skin face. Every optional layer (hair styles 2-3, facial hair) is drawn
	# only inside the skin area, and the palette shader shows hidden layers as
	# skin, so no variant can leave a hole in the face.
	_box(origin, 15, 7, 10, 8, "outline")
	_pixel(origin, 15, 7, _color("transparent"))
	_pixel(origin, 24, 7, _color("transparent"))
	_box(origin, 16, 8, 8, 6, "skin_base")
	_line(origin, 16, 13, 8, "skin_shadow")
	_box(origin, 23, 9, 1, 4, "skin_shadow")
	_box(origin, 17, 9, 2, 1, "skin_highlight")
	_draw_hair_style(origin, direction, 1)
	if direction >= 2:
		# Side/front views only: in back views the always-visible crop covers
		# the head, and an optional style must never cut a hole into it.
		_draw_hair_style(origin, direction, 2)
		_draw_hair_style(origin, direction, 3)
	if direction == 3 or direction == 4:
		_pixel(origin, 18, 11, _color("outline"))
		_pixel(origin, 21, 11, _color("outline"))
	elif direction == 2:
		_pixel(origin, 22, 11, _color("outline"))
	if direction >= 2:
		_draw_facial_hair(origin, 1)
		_draw_facial_hair(origin, 2)

func _draw_hair_style(origin: Vector2i, direction: int, style: int) -> void:
	var base_index: int = 3 + (style - 1) * 3
	var shadow_name: String = _palette_name(base_index)
	var base_name: String = _palette_name(base_index + 1)
	var highlight_name: String = _palette_name(base_index + 2)
	if style == 1:
		# Always-visible crop: top of the head, plus the back of the head when
		# the player faces away from the camera.
		_line(origin, 16, 8, 8, shadow_name)
		_line(origin, 17, 8, 5, base_name)
		_line(origin, 18, 8, 2, highlight_name)
		_line(origin, 16, 9, 2, shadow_name)
		_pixel(origin, 23, 9, _color(shadow_name))
		if direction == 0:
			_box(origin, 16, 9, 8, 4, shadow_name)
			_box(origin, 17, 9, 6, 3, base_name)
			_line(origin, 18, 9, 3, highlight_name)
		elif direction == 1:
			_box(origin, 16, 9, 6, 3, shadow_name)
			_box(origin, 17, 9, 4, 2, base_name)
			_line(origin, 18, 9, 2, highlight_name)
	elif style == 2:
		_box(origin, 22, 10, 2, 3, shadow_name)
		_pixel(origin, 22, 10, _color(highlight_name))
		_pixel(origin, 23, 12, _color(base_name))
	else:
		_box(origin, 16, 10, 2, 3, shadow_name)
		_pixel(origin, 17, 10, _color(highlight_name))
		_pixel(origin, 16, 12, _color(base_name))

func _draw_facial_hair(origin: Vector2i, style: int) -> void:
	var base_index: int = 12 + (style - 1) * 3
	var shadow_name: String = _palette_name(base_index)
	var base_name: String = _palette_name(base_index + 1)
	var highlight_name: String = _palette_name(base_index + 2)
	# Mustache (row 12) and goatee (row 13) never overlap, so either one can be
	# hidden without erasing pixels of the other.
	var row: int = 12 if style == 1 else 13
	_line(origin, 18, row, 4, shadow_name)
	_pixel(origin, 19, row, _color(base_name))
	_pixel(origin, 20, row, _color(highlight_name))

func _draw_rugby_ball(origin: Vector2i, direction: int) -> void:
	var x: int = 22 if direction != 2 and direction != 6 else 24
	_box(origin, x, 18, 8, 6, "outline")
	_box(origin, x + 1, 19, 6, 4, "ball_base")
	_line(origin, x + 2, 19, 3, "ball_highlight")
	_pixel(origin, x + 4, 21, _color("ball_shadow"))

func _frame_origin(direction: int, animation: int, frame: int) -> Vector2i:
	var first_column: int = _first_column(animation)
	return Vector2i((first_column + frame) * FRAME_WIDTH, direction * FRAME_HEIGHT)

func _frame_count(animation: int) -> int:
	if animation >= KICK_ANIMATION_END:
		return int(PlayerSpriteFactory.M4_ANIMATIONS[animation - KICK_ANIMATION_END]["frames"])
	match animation:
		0:
			return IDLE_FRAMES
		1:
			return RUN_FRAMES
		2:
			return CARRY_FRAMES
		_:
			return MatchConstants.PLAYER_KICK_FRAME_COUNT

func _first_column(animation: int) -> int:
	if animation >= KICK_ANIMATION_END:
		return PlayerSpriteFactory.m4_animation_column(_m4_name(animation))
	match animation:
		0:
			return 0
		1:
			return IDLE_FRAMES
		2:
			return IDLE_FRAMES + RUN_FRAMES
		3:
			return IDLE_FRAMES + RUN_FRAMES + CARRY_FRAMES
		4:
			return IDLE_FRAMES + RUN_FRAMES + CARRY_FRAMES + MatchConstants.PLAYER_KICK_FRAME_COUNT
		5:
			return IDLE_FRAMES + RUN_FRAMES + CARRY_FRAMES + MatchConstants.PLAYER_KICK_FRAME_COUNT * 2
		_:
			push_error("ART-06: Unknown player animation index %d" % animation)
			return 0

func _m4_name(animation: int) -> String:
	return str(PlayerSpriteFactory.M4_ANIMATIONS[animation - KICK_ANIMATION_END]["name"])

# M4 poses are derived from the authored standing poses by nearest-neighbour rotation,
# so palette indices are preserved exactly (no blending). Grounded poses keep their
# lowest pixel on row 39, so the feet anchor stays the body base for Y-sorting.
func _draw_m4_frame(origin: Vector2i, direction: int, animation: String, frame: int) -> void:
	var lean_sign: float = 1.0 if direction >= 1 and direction <= 3 else (-1.0 if direction == 4 else 1.0)
	var base_pose: String = "idle"
	var base_frame: int = 0
	var angle_deg: float = 0.0
	var shift_x: int = 0
	var arm_extend: int = 0
	match animation:
		"tackle":
			base_pose = "run"
			base_frame = 3
			angle_deg = [12.0, 28.0, 42.0][frame] * lean_sign
		"fall_tackled":
			angle_deg = [-20.0, -45.0, -70.0, -90.0][frame] * lean_sign
		"fall_tackler":
			base_pose = "run"
			base_frame = 3
			angle_deg = [25.0, 50.0, 75.0, 90.0][frame] * lean_sign
		"grounded_ruck":
			angle_deg = 90.0 * lean_sign
			shift_x = [0, 1][frame]
		"get_up":
			angle_deg = [70.0, 40.0, 15.0][frame] * lean_sign
		"ruck_bind":
			angle_deg = 48.0 * lean_sign
			shift_x = [0, 1][frame]
		"fend":
			arm_extend = [4, 8][frame]
		"dive":
			base_pose = "carry"
			base_frame = 2
			angle_deg = [30.0, 62.0, 88.0][frame] * lean_sign
		"sidestep":
			base_pose = "run"
			base_frame = [1, 2, 4][frame]
			angle_deg = [-8.0, -16.0, -8.0][frame] * lean_sign
			shift_x = [-1, -3, -1][frame]
	var scratch: Image = Image.create(SCRATCH_SIZE, SCRATCH_SIZE, false, Image.FORMAT_RGBA8)
	scratch.fill(Color(0.0, 0.0, 0.0, 0.0))
	var saved_atlas: Image = atlas
	atlas = scratch
	var scratch_origin: Vector2i = Vector2i(12, 4)
	_draw_frame(scratch_origin, direction, base_pose, base_frame)
	if arm_extend > 0:
		_draw_fend_arm(scratch_origin, direction, arm_extend)
	atlas = saved_atlas
	var rotated: Image = _rotate_nearest(scratch, deg_to_rad(angle_deg))
	_blit_to_frame(rotated, origin, shift_x)

func _draw_fend_arm(origin: Vector2i, direction: int, extend: int) -> void:
	var side_view: bool = direction == 2 or direction == 6
	var x: int = 26 if side_view else 25
	_box(origin, x, 15, 5 + extend, 5, "outline")
	_box(origin, x + 1, 16, 3 + extend, 3, "primary_base")
	_box(origin, x + 2 + extend, 16, 2, 3, "skin_base")

func _rotate_nearest(source: Image, angle_rad: float) -> Image:
	var result: Image = Image.create(SCRATCH_SIZE, SCRATCH_SIZE, false, Image.FORMAT_RGBA8)
	result.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cos_a: float = cos(-angle_rad)
	var sin_a: float = sin(-angle_rad)
	for y: int in range(SCRATCH_SIZE):
		for x: int in range(SCRATCH_SIZE):
			var dx: float = float(x) + 0.5 - SCRATCH_PIVOT.x
			var dy: float = float(y) + 0.5 - SCRATCH_PIVOT.y
			var sx: int = floori(dx * cos_a - dy * sin_a + SCRATCH_PIVOT.x)
			var sy: int = floori(dx * sin_a + dy * cos_a + SCRATCH_PIVOT.y)
			if sx < 0 or sy < 0 or sx >= SCRATCH_SIZE or sy >= SCRATCH_SIZE:
				continue
			result.set_pixel(x, y, source.get_pixel(sx, sy))
	return result

func _blit_to_frame(source: Image, origin: Vector2i, shift_x: int) -> void:
	var min_x: int = SCRATCH_SIZE
	var max_x: int = -1
	var max_y: int = -1
	for y: int in range(SCRATCH_SIZE):
		for x: int in range(SCRATCH_SIZE):
			if source.get_pixel(x, y).a > 0.0:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < 0:
		return
	var offset_x: int = FRAME_WIDTH / 2 - (min_x + max_x + 1) / 2 + shift_x
	var offset_y: int = FRAME_HEIGHT - 1 - max_y
	for y: int in range(SCRATCH_SIZE):
		for x: int in range(SCRATCH_SIZE):
			var pixel: Color = source.get_pixel(x, y)
			if pixel.a <= 0.0:
				continue
			var tx: int = x + offset_x
			var ty: int = y + offset_y
			if tx < 0 or ty < 0 or tx >= FRAME_WIDTH or ty >= FRAME_HEIGHT:
				continue
			atlas.set_pixel(origin.x + tx, origin.y + ty, pixel)

func _kick_animation_name(animation: int) -> String:
	match animation:
		3:
			return "kick_punt"
		4:
			return "kick_place"
		5:
			return "kick_drop"
		_:
			push_error("ART-06: Unknown kick animation index %d" % animation)
			return "kick_place"

func _palette_name(index: int) -> String:
	for name: String in PALETTE_INDEX:
		if PALETTE_INDEX[name] == index:
			return name
	push_error("Unknown sprite palette index %d" % index)
	return "transparent"

func _box(origin: Vector2i, x: int, y: int, width: int, height: int, color_name: String) -> void:
	atlas.fill_rect(Rect2i(origin + Vector2i(x, y), Vector2i(width, height)), _color(color_name))

func _line(origin: Vector2i, x: int, y: int, width: int, color_name: String) -> void:
	_box(origin, x, y, width, 1, color_name)

func _pixel(origin: Vector2i, x: int, y: int, color: Color) -> void:
	atlas.set_pixel(origin.x + x, origin.y + y, color)

func _color(name: String) -> Color:
	var index: int = PALETTE_INDEX[name]
	if index == 0:
		return Color(0.0, 0.0, 0.0, 0.0)
	var encoded_index: float = float(index) / 255.0
	return Color(1.0, 1.0, 1.0, encoded_index)
