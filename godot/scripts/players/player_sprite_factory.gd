class_name PlayerSpriteFactory
extends RefCounted

const ATLAS_PATH: String = "res://assets/sprites/players/player_indexed.png"
const PLAYER_SHADER: Shader = preload("res://assets/sprites/player_palette.gdshader")
const DIRECTIONS: Array[String] = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const SKIN_COLORS: Array[Color] = [
	Color(0.96, 0.79, 0.63), Color(0.81, 0.58, 0.41), Color(0.64, 0.42, 0.29),
	Color(0.45, 0.28, 0.19), Color(0.30, 0.19, 0.14), Color(0.17, 0.11, 0.09)
]
const HAIR_COLORS: Array[Color] = [
	Color(0.08, 0.06, 0.05), Color(0.19, 0.11, 0.07), Color(0.34, 0.19, 0.10),
	Color(0.48, 0.22, 0.10), Color(0.78, 0.60, 0.28), Color(0.88, 0.76, 0.51),
	Color(0.47, 0.48, 0.49), Color(0.62, 0.19, 0.13)
]

# M4 (ART-06): appended after the kick columns. name, frames, fps, loop.
const M4_ANIMATIONS: Array[Dictionary] = [
	{"name": "tackle", "frames": 3, "fps": 12.0, "loop": false},
	{"name": "fall_tackled", "frames": 4, "fps": 12.0, "loop": false},
	{"name": "fall_tackler", "frames": 4, "fps": 12.0, "loop": false},
	{"name": "grounded_ruck", "frames": 2, "fps": 4.0, "loop": true},
	{"name": "get_up", "frames": 3, "fps": 4.0, "loop": false},
	{"name": "ruck_bind", "frames": 2, "fps": 3.0, "loop": true},
	{"name": "fend", "frames": 2, "fps": 8.0, "loop": false},
	{"name": "sidestep", "frames": 3, "fps": 12.0, "loop": false},
	# M5 (SCR-01): try dive / grounding, ball held to the ground on the last frame.
	{"name": "dive", "frames": 3, "fps": 9.0, "loop": false}
]
const M4_FIRST_COLUMN: int = 25

static func m4_animation_column(animation_name: String) -> int:
	var column: int = M4_FIRST_COLUMN
	for animation: Dictionary in M4_ANIMATIONS:
		if str(animation["name"]) == animation_name:
			return column
		column += int(animation["frames"])
	return -1

# Body-state animations override locomotion (TKL-04, BRK-02, REC-03).
static func state_animation(state: String) -> String:
	match state:
		PlayerStates.TACKLING, PlayerStates.STUMBLING:
			return "tackle"
		PlayerStates.GROUNDED_TACKLED:
			return "fall_tackled"
		PlayerStates.GROUNDED_TACKLER:
			return "fall_tackler"
		PlayerStates.GROUNDED_ROLLED:
			return "grounded_ruck"
		PlayerStates.RUCK_BOUND:
			return "ruck_bind"
		PlayerStates.GETTING_UP:
			return "get_up"
		PlayerStates.INJURED_DOWN:
			return "grounded_ruck"
	return ""

static func load_texture() -> Texture2D:
	# Read the PNG bytes ourselves (not the imported texture: its alpha channel holds palette
	# slots). The web export ships the raw file through the preset's include filter.
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(ATLAS_PATH)
	var image: Image = Image.new()
	var result: Error = image.load_png_from_buffer(bytes) if not bytes.is_empty() else ERR_FILE_NOT_FOUND
	if result != OK:
		push_error("ART-06: Indexed player atlas is missing; run generate_player_atlas.gd")
		return null
	return ImageTexture.create_from_image(image)

static func build_frames(texture: Texture2D) -> SpriteFrames:
	if texture == null:
		push_error("ART-06: Cannot create player frames without an atlas texture")
		return null
	var frames: SpriteFrames = SpriteFrames.new()
	frames.clear_all()
	frames.remove_animation("default")
	for direction_index: int in range(DIRECTIONS.size()):
		var suffix: String = DIRECTIONS[direction_index]
		_add_animation(
			frames,
			texture,
			"idle_" + suffix,
			direction_index,
			0,
			MatchConstants.PLAYER_IDLE_FRAME_COUNT,
			MatchConstants.PLAYER_IDLE_ANIMATION_FPS
		)
		_add_animation(
			frames,
			texture,
			"run_" + suffix,
			direction_index,
			MatchConstants.PLAYER_IDLE_FRAME_COUNT,
			MatchConstants.PLAYER_RUN_FRAME_COUNT,
			MatchConstants.PLAYER_RUN_ANIMATION_FPS
		)
		_add_animation(
			frames,
			texture,
			"carry_" + suffix,
			direction_index,
			MatchConstants.PLAYER_IDLE_FRAME_COUNT + MatchConstants.PLAYER_RUN_FRAME_COUNT,
			MatchConstants.PLAYER_CARRY_FRAME_COUNT,
			MatchConstants.PLAYER_RUN_ANIMATION_FPS
		)
		_add_animation(
			frames,
			texture,
			"kick_punt_" + suffix,
			direction_index,
			MatchConstants.PLAYER_IDLE_FRAME_COUNT
				+ MatchConstants.PLAYER_RUN_FRAME_COUNT
				+ MatchConstants.PLAYER_CARRY_FRAME_COUNT,
			MatchConstants.PLAYER_KICK_FRAME_COUNT,
			MatchConstants.PLAYER_KICK_ANIMATION_FPS,
			false
		)
		_add_animation(
			frames,
			texture,
			"kick_place_" + suffix,
			direction_index,
			MatchConstants.PLAYER_IDLE_FRAME_COUNT
				+ MatchConstants.PLAYER_RUN_FRAME_COUNT
				+ MatchConstants.PLAYER_CARRY_FRAME_COUNT
				+ MatchConstants.PLAYER_KICK_FRAME_COUNT,
			MatchConstants.PLAYER_KICK_FRAME_COUNT,
			MatchConstants.PLAYER_KICK_ANIMATION_FPS,
			false
		)
		_add_animation(
			frames,
			texture,
			"kick_drop_" + suffix,
			direction_index,
			MatchConstants.PLAYER_IDLE_FRAME_COUNT
				+ MatchConstants.PLAYER_RUN_FRAME_COUNT
				+ MatchConstants.PLAYER_CARRY_FRAME_COUNT
				+ MatchConstants.PLAYER_KICK_FRAME_COUNT * 2,
			MatchConstants.PLAYER_KICK_FRAME_COUNT,
			MatchConstants.PLAYER_KICK_ANIMATION_FPS,
			false
		)
		for animation: Dictionary in M4_ANIMATIONS:
			_add_animation(
				frames,
				texture,
				str(animation["name"]) + "_" + suffix,
				direction_index,
				m4_animation_column(str(animation["name"])),
				int(animation["frames"]),
				float(animation["fps"]),
				bool(animation["loop"])
			)
	return frames

# ART-02 kit: shirt = primary, shorts = secondary (playtest 2026-12-29), socks = secondary.
# shorts_override lets the referee keep dark shorts.
static func create_material(
	player: PlayerDefinition,
	primary: Color,
	secondary: Color,
	shorts_override: Variant = null
) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = PLAYER_SHADER
	var skin_index: int = clampi(player.skin_tone, 0, SKIN_COLORS.size() - 1)
	var hair_index: int = clampi(player.hair_color, 0, HAIR_COLORS.size() - 1)
	_set_ramp(material, "skin", SKIN_COLORS[skin_index])
	_set_ramp(material, "hair", HAIR_COLORS[hair_index])
	_set_ramp(material, "facial_hair", HAIR_COLORS[hair_index])
	_set_ramp(material, "shirt_primary", primary)
	_set_ramp(material, "shirt_secondary", secondary)
	_set_ramp(material, "shorts", shorts_override as Color if shorts_override is Color else secondary)
	var socks: Array[Color] = color_ramp(secondary)
	material.set_shader_parameter("socks_shadow", socks[0])
	material.set_shader_parameter("socks_base", socks[1])
	material.set_shader_parameter("boots_shadow", Color(0.04, 0.04, 0.05))
	material.set_shader_parameter("boots_base", Color(0.16, 0.14, 0.12))
	material.set_shader_parameter("hair_style", posmod(player.hair_style - 1, 3) + 1)
	material.set_shader_parameter(
		"facial_hair",
		0 if player.facial_hair == 0 else posmod(player.facial_hair - 1, 2) + 1
	)
	return material

static func color_ramp(base: Color) -> Array[Color]:
	var ramp_base: Color = Color(
		clampf(
			base.r,
			MatchConstants.PLAYER_PALETTE_RAMP_MIN_CHANNEL,
			MatchConstants.PLAYER_PALETTE_RAMP_MAX_CHANNEL
		),
		clampf(
			base.g,
			MatchConstants.PLAYER_PALETTE_RAMP_MIN_CHANNEL,
			MatchConstants.PLAYER_PALETTE_RAMP_MAX_CHANNEL
		),
		clampf(
			base.b,
			MatchConstants.PLAYER_PALETTE_RAMP_MIN_CHANNEL,
			MatchConstants.PLAYER_PALETTE_RAMP_MAX_CHANNEL
		),
		base.a
	)
	var shadow: Color = Color(
		ramp_base.r * MatchConstants.PLAYER_PALETTE_SHADOW_FACTOR,
		ramp_base.g * MatchConstants.PLAYER_PALETTE_SHADOW_FACTOR,
		ramp_base.b * MatchConstants.PLAYER_PALETTE_SHADOW_FACTOR,
		base.a
	)
	var highlight: Color = Color(
		lerpf(
			ramp_base.r,
			1.0,
			MatchConstants.PLAYER_PALETTE_HIGHLIGHT_BLEND
		),
		lerpf(
			ramp_base.g,
			1.0,
			MatchConstants.PLAYER_PALETTE_HIGHLIGHT_BLEND
		),
		lerpf(
			ramp_base.b,
			1.0,
			MatchConstants.PLAYER_PALETTE_HIGHLIGHT_BLEND
		),
		base.a
	)
	return [shadow, ramp_base, highlight]

static func _set_ramp(material: ShaderMaterial, prefix: String, base: Color) -> void:
	var ramp: Array[Color] = color_ramp(base)
	material.set_shader_parameter(prefix + "_shadow", ramp[0])
	material.set_shader_parameter(prefix + "_base", ramp[1])
	material.set_shader_parameter(prefix + "_highlight", ramp[2])

static func _add_animation(
	frames: SpriteFrames,
	texture: Texture2D,
	animation_name: String,
	direction: int,
	first_column: int,
	frame_count: int,
	fps: float,
	loop: bool = true
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, fps)
	frames.set_animation_loop(animation_name, loop)
	for frame_index: int in range(frame_count):
		var atlas_frame: AtlasTexture = AtlasTexture.new()
		atlas_frame.atlas = texture
		atlas_frame.filter_clip = true
		atlas_frame.region = Rect2(
			(first_column + frame_index) * MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX,
			direction * MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX,
			MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX,
			MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
		)
		frames.add_frame(animation_name, atlas_frame)
