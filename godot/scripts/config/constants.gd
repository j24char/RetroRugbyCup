class_name MatchConstants
extends RefCounted

const REFERENCE_VIEWPORT_WIDTH: int = 1920
const REFERENCE_VIEWPORT_HEIGHT: int = 1080
const PITCH_ART_PX: float = 3.0

const FIELD_WIDTH_PX: float = 980.0
const FIELD_LENGTH_PX: float = 2880.0
const PX_PER_METER_X: float = 24.0
const PX_PER_METER_Y: float = 14.0

const PITCH_METERS_LONG: float = 120.0
const PITCH_METERS_WIDE: float = 70.0
const LEFT_DEAD_BALL_LINE_M: float = -10.0
const LEFT_TRY_LINE_M: float = 0.0
const HALFWAY_LINE_M: float = 50.0
const RIGHT_TRY_LINE_M: float = 100.0
const RIGHT_DEAD_BALL_LINE_M: float = 110.0
const LINE_22_LEFT_M: float = 22.0
const LINE_10_LEFT_M: float = 40.0
const LINE_10_RIGHT_M: float = 60.0
const LINE_22_RIGHT_M: float = 78.0
const LINE_5_TOP_M: float = 5.0
const LINE_15_TOP_M: float = 15.0
const LINE_15_BOTTOM_M: float = 55.0
const LINE_5_BOTTOM_M: float = 65.0
const TOP_TOUCHLINE_M: float = 0.0
const BOTTOM_TOUCHLINE_M: float = 70.0

# Pitch markings (FLD-11, revised 2026-12-11 from the human's pitch guide). Dashes are laid
# from the start of each dashed range; across-pitch (vertical on screen) and along-pitch
# (horizontal) dashes differ so they read the same size on screen (14 vs 24 px per metre).
const DASH_LENGTH_M: float = 2.0
const DASH_GAP_M: float = 1.5
const DASH_ALONG_LENGTH_M: float = 1.5
const DASH_ALONG_GAP_M: float = 1.0
const LINE_5_LEFT_M: float = 5.0
const LINE_5_RIGHT_M: float = 95.0
# Half-length of the solid piece where a 5 m / 10 m line crosses the 5 m and 15 m lines.
const MARK_CROSS_HALF_M: float = 3.0
# Half-length of the 15 m-line hash marks on the 22 m, 10 m and halfway lines; the hashes on the
# 5 m lines run this far (doubled) into the field from the line.
const MARK_HASH_HALF_M: float = 2.5
# The 5 m lines' piece opposite the posts runs this far either side of the centre (y = 35).
const MARK_POST_PIECE_HALF_M: float = 6.0
# The 5 m-from-touch lines stop this short of halfway and have one piece across it.
const MARK_HALFWAY_PIECE_HALF_M: float = 2.0
const GOAL_POST_CENTER_Y_M: float = 35.0
const GOAL_POST_UPRIGHT_SPACING_M: float = 5.6
const GOAL_POST_CROSSBAR_HEIGHT_M: float = 3.0
const GOAL_POST_UPRIGHT_HEIGHT_M: float = 11.0
# Uprights rise almost straight up the screen (leaning this little out over the in-goal), with
# padding at the base. Their shadows fall across the in-goal at GOAL_POST_SHADOW_ANGLE_DEG from
# vertical, with the crossbar's shadow between them (FLD-12, from the human's pitch guide).
const GOAL_POST_LEAN_DEG: float = 3.0
const GOAL_POST_SHADOW_ANGLE_DEG: float = 30.0
const GOAL_POST_PAD_HEIGHT_M: float = 1.6
const GOAL_POST_PAD_THICKNESS_ART_PX: float = 3.0
const GOAL_POST_OUTLINE_ART_PX: float = 0.8
const GOAL_POST_SHADOW_LENGTH_FACTOR: float = 0.9
const GOAL_POST_HALF_SPACING_M: float = GOAL_POST_UPRIGHT_SPACING_M / 2.0
const GOAL_POST_BASE_RADIUS_ART_PX: float = 0.8

const GRASS_STRIPE_WIDTH_M: float = 10.0
const PITCH_GRASS_DETAIL_CELL_ART_PX: int = 18
const PITCH_GRASS_DETAIL_WIDTH_ART_PX: int = 2
const PITCH_GRASS_DETAIL_HEIGHT_ART_PX: int = 1
const PITCH_GRASS_DETAIL_PATTERN_MODULUS: int = 11
const BACKDROP_MARGIN_M: float = 20.0
# Crowd in the stands (playtest 2026-12-29; CrowdModel / CrowdStands).
const CROWD_FRAME_COUNT: int = 3
const CROWD_FPS: float = 5.0
const CROWD_TILE_COLUMNS: int = 48
const CROWD_TILE_ROWS: int = 8
const CROWD_CELL_W_ART_PX: int = 5
const CROWD_CELL_H_ART_PX: int = 6
const CROWD_SECTION_COLUMNS: int = 12
const CROWD_SECTION_SPREAD: float = 0.6
# Seat shares: home vs away split by CROWD_HOME_WEIGHT x strength^2 vs strength^2.
const CROWD_HOME_WEIGHT: float = 1.6
const CROWD_AWAY_MIN_SHARE: float = 0.12
const CROWD_AWAY_MAX_SHARE: float = 0.45
const CROWD_NEUTRAL_SHARE: float = 0.12
const CROWD_DEFAULT_STRENGTH: float = 70.0
const CROWD_SECONDARY_SHIRT_CHANCE: float = 0.25
const CROWD_HAIR_CHANCE: float = 0.6
const CROWD_CHEER_CHANCE: float = 0.35
const CROWD_EMPTY_SEAT_CHANCE: float = 0.04
# Stands start this far beyond the touchlines / dead-ball lines (boards sit in the gap).
const CROWD_PITCH_GAP_M: float = 3.5
# Advertising boards between the touchlines and the crowd.
const AD_BOARD_DISTANCE_M: float = 2.5
const CROWD_END_GAP_M: float = 3.0
const CROWD_STAND_COLOR: Color = Color("#26394A")
const CROWD_STEP_COLOR: Color = Color("#182735")
const CROWD_HAIR_COLOR: Color = Color("#2A1E18")
const CROWD_SKIN_COLORS: Array[Color] = [Color("#F1C7A5"), Color("#D9A07A"), Color("#B97B52"), Color("#8A5636"), Color("#5E3A24")]
const CROWD_NEUTRAL_COLORS: Array[Color] = [Color("#7D8A96"), Color("#A7A29A"), Color("#5B6670"), Color("#C9C2B4"), Color("#4C5A4F")]
const MARKING_THICKNESS_ART_PX: float = 2.0
const GOAL_POST_THICKNESS_ART_PX: float = 1.6
const METER_GRID_THICKNESS_ART_PX: float = 0.35
const METER_GRID_INTERVAL_M: float = 5.0
const METER_GRID_LABEL_INTERVAL_M: float = 10.0

const CAM_LERP: float = 6.0
const CAM_LOOKAHEAD_PX: float = 180.0
const CAM_BASE_ZOOM: float = 1.0
const CAM_ZOOM_LERP: float = 5.0
const CAM_FULL_PITCH_INSPECTION_ZOOM: float = 0.62
const CAM_KICK_ZOOM: float = CAM_FULL_PITCH_INSPECTION_ZOOM
const CAM_DETAIL_INSPECTION_ZOOM: float = 2.5
# Phones and tablets (human decision 2026-12-22, PRD proposal FLD-07/CAM-02): the camera sits
# closer and also follows the ball up and down, so the full pitch width is no longer always
# visible. Kicks pull out only a little. Desktop keeps the full-width camera.
const CAM_HANDHELD_ZOOM: float = 1.6
const CAM_HANDHELD_KICK_ZOOM: float = 1.25
# How far past each touchline the handheld camera may show: the boards and the front rows of
# the crowd (CROWD_PITCH_GAP_M).
const CAM_HANDHELD_TOUCH_MARGIN_M: float = 7.0
const DEV_TARGET_SPEED_PX_S: float = 420.0
const WINDOW_PRESET_HEIGHT: int = 1080
const WINDOW_PRESET_19_5_9_WIDTH: int = 2340
const WINDOW_PRESET_20_9_WIDTH: int = 2400
const WINDOW_PRESET_16_9_WIDTH: int = 1920
const WINDOW_PRESET_4_3_WIDTH: int = 1440

# 50 x 50 art frames (was 40 x 40 until 2026-12-10). The old art sits bottom-centred in the
# larger frames (offset 5, 10) until it is repainted at the new resolution.
const PLAYER_SPRITE_FRAME_WIDTH_ART_PX: int = 50
const PLAYER_SPRITE_FRAME_HEIGHT_ART_PX: int = 50
const LEGACY_PLAYER_SPRITE_FRAME_ART_PX: int = 40
# Feet-to-top height of the painted body in art pixels. Sets the on-screen scale
# (PLAYER_BODY_HEIGHT_PX / this). The current art is 32 px tall; when the sheet is
# repainted with taller bodies (up to ~45 px in a 50 px frame), raise this to match so
# players keep their on-screen size.
const SPRITE_ART_BODY_PX: float = 32.0
const PLAYER_SPRITE_DIRECTION_COUNT: int = 8
const PLAYER_SPRITE_ANIMATION_COUNT: int = 15
const PLAYER_SPRITE_ATLAS_FRAMES: int = 51
const PLAYER_BODY_HEIGHT_PX: float = 64.0
const PLAYER_DISPLAY_SCALE: float = PLAYER_BODY_HEIGHT_PX / SPRITE_ART_BODY_PX
const PLAYER_SPRITE_FEET_ANCHOR_X_ART_PX: float = 25.0
const PLAYER_SPRITE_FEET_ANCHOR_Y_ART_PX: float = 50.0
const PLAYER_BODY_HEIGHT_PRESETS_PX: Array[float] = [32.0, 48.0, 64.0, 96.0]
const PLAYER_DISPLAY_SCALE_PRESETS: Array[float] = [1.0, 1.5, 2.0, 3.0]
const PLAYER_PHYSICAL_REFERENCE_SCREEN_HEIGHT_PX: float = 1080.0
const PLAYER_PHYSICAL_REFERENCE_SCREEN_HEIGHT_MM: float = 65.0
const PLAYER_REFERENCE_HEIGHT_M: float = 1.85
const PX_PER_METER_Z: float = PLAYER_BODY_HEIGHT_PX / PLAYER_REFERENCE_HEIGHT_M
# Collision/hit box: shoulders (art row 15) to knees (art row 32), torso width (art x 12-28).
const PLAYER_HITBOX_TOP_ART_ROW: float = 25.0
const PLAYER_HITBOX_BOTTOM_ART_ROW: float = 42.0
const PLAYER_HITBOX_HALF_WIDTH_ART_PX: float = 8.0
const PLAYER_SHADOW_WIDTH_BODY_HEIGHT_RATIO: float = 1.0
const PLAYER_SHADOW_HEIGHT_BODY_HEIGHT_RATIO: float = 0.18
const PLAYER_SHADOW_Y_OFFSET_BODY_HEIGHT_RATIO: float = -0.05
const PLAYER_SHADOW_ALPHA: float = 0.28
const PLAYER_MARKER_FILL_ALPHA: float = 0.26
const PLAYER_MARKER_WIDTH_BODY_HEIGHT_RATIO: float = 2.0
const PLAYER_MARKER_HEIGHT_BODY_HEIGHT_RATIO: float = 0.42
const PLAYER_MARKER_LINE_BODY_HEIGHT_RATIO: float = 0.08
const PLAYER_MARKER_SEGMENTS: int = 16
const PLAYER_MARKER_PULSE_PERIOD_S: float = 2.2
const PLAYER_MARKER_PULSE_AMOUNT: float = 0.08
const PLAYER_NAME_GAP_BODY_HEIGHT_RATIO: float = 0.16
const PLAYER_STRIDE_LENGTH_BODY_HEIGHT_RATIO: float = 4.5
const PLAYER_IDLE_SPEED_THRESHOLD_PX_S: float = 2.0
const PLAYER_PALETTE_RAMP_MIN_CHANNEL: float = 0.05
const PLAYER_PALETTE_RAMP_MAX_CHANNEL: float = 0.95
const PLAYER_PALETTE_SHADOW_FACTOR: float = 0.58
const PLAYER_PALETTE_HIGHLIGHT_BLEND: float = 0.24
const PLAYER_IDLE_FRAME_COUNT: int = 4
const PLAYER_RUN_FRAME_COUNT: int = 6
const PLAYER_CARRY_FRAME_COUNT: int = 6
const PLAYER_KICK_FRAME_COUNT: int = 3
const PLAYER_KICK_ANIMATION_FPS: float = 12.0
const PLAYER_KICK_CONTACT_FRAME_INDEX: int = 1
const PLAYER_DIRECTIONS_AUTHORED: int = 5
const PLAYER_IDLE_ANIMATION_FPS: float = 2.0
const PLAYER_RUN_ANIMATION_FPS: float = 6.0

const BALL_WIDTH_BODY_HEIGHT_RATIO: float = 0.30
const BALL_HEIGHT_BODY_HEIGHT_RATIO: float = 0.14
const BALL_SHADOW_WIDTH_BODY_HEIGHT_RATIO: float = 0.30
const BALL_SHADOW_HEIGHT_BODY_HEIGHT_RATIO: float = 0.10
const BALL_SHADOW_ALPHA: float = 0.26
const BALL_APEX_SCALE_BONUS: float = 0.18
const BALL_SEAM_WIDTH_PX: float = 2.0
# The loose / kicked ball in art pixels (outline included), matching the ball painted into the
# carry frames; colours match the palette shader's ball and outline defaults.
const BALL_ART_SIZE: Vector2i = Vector2i(8, 6)
const BALL_ART_OUTLINE: Color = Color(0.10, 0.12, 0.16, 1.0)
const BALL_ART_SHADOW: Color = Color(0.38, 0.20, 0.08, 1.0)
const BALL_ART_BASE: Color = Color(0.72, 0.48, 0.20, 1.0)
const BALL_ART_HIGHLIGHT: Color = Color(0.94, 0.76, 0.42, 1.0)
const BALL_SEGMENTS: int = 16
const BALL_SPIN_FRAME_COUNT: int = 4
const BALL_SPIN_FPS: float = 14.0
const BALL_CARRY_Y_OFFSET_ART_PX: float = -19.0
const BALL_CARRY_X_OFFSETS_ART_PX: Array[float] = [6.0, 6.0, 8.0, 6.0, 6.0, -6.0, -8.0, -6.0]
const BALL_CARRYING_STATE: String = "carrying"
const BALL_STATE_CARRIED: String = "CARRIED"
const BALL_STATE_LOOSE: String = "LOOSE"
const BALL_STATE_IN_FLIGHT: String = "IN_FLIGHT"
const BALL_STATE_DEAD: String = "DEAD"
const BALL_PICKUP_MAX_HEIGHT_M: float = 0.25
const BALL_PICKUP_COOLDOWN_TICKS: int = 12
const PICKUP_RADIUS_M: float = 1.5
const PICKUP_DISTANCE_TIE_EPSILON_M: float = 0.0001
const CATCH_RADIUS_M: float = 1.8
const INTERCEPT_RADIUS_M: float = 0.9
const CATCH_Z_MAX_M: float = 2.5
const CATCH_PRESSURE_RADIUS_M: float = 4.0
const BALL_BOUNCE_COUNT: int = 3
const BALL_BOUNCE_DURATION_S: float = 0.34
const BALL_BOUNCE_HEIGHT_DECAY: float = 0.46
const BALL_BOUNCE_SPEED_DECAY: float = 0.62
# Fastest a ball may run on over the ground after it lands or is spilled (m/s).
const BALL_LANDING_MAX_SPEED_MPS: float = 12.0
const BALL_ROLL_FRICTION_PX_S2: float = 240.0
const BALL_ROLL_STOP_SPEED_PX_S: float = 6.0
const BALL_LOOSE_SPILL_SPEED_RATIO: float = 0.22
const BALL_FLIGHT_MIN_DURATION_S: float = 0.1
const BALL_DEV_IMPULSE_MIN_PX_S: float = 120.0
const BALL_DEV_IMPULSE_MAX_PX_S: float = 240.0
const BALL_GRUBBER_HOP_COUNT: int = 3
const BALL_GRUBBER_HOP_HEIGHT_M: float = 0.24
const BALL_GRUBBER_ROLL_FRICTION_PX_S2: float = 80.0
const BALL_GRUBBER_ROLL_STOP_SPEED_PX_S: float = 4.0

const KICK_APEX_HEIGHT_M: float = 12.0
const KICK_MAX_RANGE_BASE_M: float = 25.0
const KICK_MAX_RANGE_KICKING_SCALE_M: float = 0.45
# One 0 -> 100% fill of the placed-kick meter before it rolls over. Playtest fix (2026-12-14):
# the fill time depends on the kicker's `kicking` attribute, from SLOWEST at kicking 100 to
# FASTEST at kicking 0, so good kickers get more time to hit the sweet spot. [ASSUMPTION] range.
const KICK_METER_SWEEP_FASTEST_S: float = 0.9
const KICK_METER_SWEEP_SLOWEST_S: float = 1.6
const KICK_CHARGE_FULL_S: float = 1.2
const KICK_CHARGE_CYCLE_MULTIPLIER: float = 1.5
# SCR-03 / INP-02 B: inside drop-goal range a short B tap (held at most KICK_TAP_MAX_HOLD_S)
# waits KICK_DOUBLE_TAP_S for a second tap: a second tap drops for goal, otherwise the short
# kick goes as tapped. [ASSUMPTION]
const KICK_TAP_MAX_HOLD_S: float = 0.2
const KICK_DOUBLE_TAP_S: float = 0.3
const KICK_SWEET_SPOT: float = 0.85
const KICK_GRUBBER_CHARGE_MAX: float = 0.25
const KICK_CHIP_CHARGE_MAX: float = 0.60
const KICK_ACCURACY_POWER_ERROR_DEG: float = 12.0
const KICK_ACCURACY_DISTANCE_ERROR_DEG: float = 6.0
const KICK_ACCURACY_SKILL_BASE: float = 1.5
const KICK_DIFFICULTY_EASY_MULTIPLIER: float = 0.75
const KICK_DIFFICULTY_NORMAL_MULTIPLIER: float = 1.0
const KICK_DIFFICULTY_HARD_MULTIPLIER: float = 1.35
const KICK_FLIGHT_SPEED_MPS: float = 24.0
const KICK_GRUBBER_FLIGHT_SPEED_MPS: float = 16.0
const KICK_GRUBBER_HOP_DECAY: float = 0.55
const KICK_GRUBBER_POST_LANDING_BOUNCES: int = 2
const KICK_GRUBBER_POST_LANDING_SPEED_DECAY: float = 0.66
const KICK_ACCURACY_PREVIEW_CONE_SCALE: float = 1.0
const KICK_CONTACT_DELAY_S: float = 0.16
const KICK_CATCH_MIN_DISTANCE_M: float = 3.0
const KICK_ANIMATION_FPS: float = 12.0
const KICK_SFX_HZ: float = 92.0
const KICK_SFX_DURATION_S: float = 0.16
const KICK_SFX_SAMPLE_RATE: int = 22050
const KICK_SFX_AMPLITUDE: float = 0.28
const KICK_POST_FLASH_S: float = 0.45
const KICK_DROP_BOUNCE_S: float = 0.35
const KICK_DROP_BOUNCE_HEIGHT_M: float = 0.45
const KICK_DROP_GOAL_RANGE_M: float = 45.0
const KICK_KO_MIN_DISTANCE_M: float = 10.0
const KICK_CONV_DEFAULT_D_M: float = 12.0
const KICK_CONV_MIN_D_M: float = 2.0
const KICK_CONV_MAX_D_M: float = 40.0
const KICK_PENALTY_GOAL_RANGE_BASE_M: float = 30.0
const KICK_PENALTY_GOAL_RANGE_KICKING_SCALE_M: float = 0.3
const KICK_PENALTY_GOAL_MAX_ANGLE_DEG: float = 60.0
const KICK_PENALTY_ANGLE_EPSILON_DEG: float = 0.0001
const KICK_CONTEST_STRENGTH_WEIGHT: float = 0.4
const KICK_CONTEST_SPEED_WEIGHT: float = 0.3
const KICK_CONTEST_AGILITY_WEIGHT: float = 0.3
const KICK_CONTEST_MIN_CHANCE: float = 0.05
const KICK_CONTEST_MAX_CHANCE: float = 0.95
# KIK-41 playtest fix (2026-12-15): catches on the full are reliable (about 82-98%) and a dropped
# catch spills in any direction (KICK_SPILL_ANGLE_DEG either side of the catcher's attack
# direction), so roughly half the drops are knock-ons: about 1-9% of catches.
const KICK_CATCH_BASE_CHANCE: float = 0.85
const KICK_CATCH_SKILL_SCALE: float = 0.0025
const KICK_CATCH_HEIGHT_PENALTY: float = 0.05
const KICK_CATCH_MIN_CHANCE: float = 0.60
const KICK_CATCH_MAX_CHANCE: float = 0.98
const KICK_SPILL_ANGLE_DEG: float = 180.0
const KICK_SPILL_SPEED_PX_S: float = 110.0
const KICK_CONV_ADJUST_MPS: float = 8.0
const KICK_GOAL_Y_EPSILON_M: float = 0.0001
const KICK_PREVIEW_SEGMENTS: int = 20
const KICK_PREVIEW_LINE_WIDTH_PX: float = 3.0
const KICK_PREVIEW_ARC_DASH_LENGTH_PX: float = 10.0
const KICK_PREVIEW_ARC_GAP_LENGTH_PX: float = 7.0
const KICK_PREVIEW_LANDING_RADIUS_PX: float = 12.0
const KICK_METER_WIDTH_PX: float = 360.0
const KICK_METER_HEIGHT_PX: float = 26.0
const KICK_METER_SWEET_SPOT_WIDTH_PX: float = 5.0
const KICK_METER_MARGIN_PX: float = 24.0
# Press Start 2P (all game text, project gui/theme/custom_font) is a pixel font drawn without
# antialiasing: sizes are multiples of 8 so every font pixel is a whole number of screen pixels.
const KICK_METER_FONT_SIZE: int = 16
const PLAYER_NAME_FONT_SIZE: int = 16
const PLAYER_NAME_LABEL_WIDTH_PX: float = 320.0
const WORLD_LABEL_FONT_SIZE: int = 16
const KICK_TYPE_LABEL_GAP_PX: float = 6.0
const KICK_DEV_PANEL_WIDTH_PX: float = 400.0
const KICK_DEV_PANEL_HEIGHT_PX: float = 760.0
const KICK_DEV_CHASE_SPEED_RATIO: float = 0.72
const KICK_DEV_CHASE_PLAYER_COUNT: int = 3
const KICK_TEST_PENALTY_DISTANCE_MIN_M: float = 0.0
const KICK_TEST_PENALTY_DISTANCE_MAX_M: float = 80.0
const KICK_TEST_PENALTY_DISTANCE_DEFAULT_M: float = 45.0

const PASS_CONE_DEG: float = 50.0
const PASS_CONE_WIDENING_DEGREES: Array[float] = [PASS_CONE_DEG, 90.0, 180.0]
const PASS_TAP_MAX_S: float = 0.15
const PASS_HOLD_FULL_S: float = 0.60
const PASS_MIN_M: float = 5.0
const PASS_MAX_M: float = 30.0
const PASS_FORWARD_TOLERANCE_PX: float = 0.5 * PX_PER_METER_X
const PASS_SELECTION_TIE_EPSILON: float = 0.0001
const PASS_DIRECTION_EPSILON: float = 0.001
const PASS_SPEED_PX_S: float = 480.0
const PASS_SPEED_MIN_PX_S: float = 240.0
const PASS_SPEED_PASSING_SCALE: float = 2.0
const PASS_SPEED_DISTANCE_LOSS_PX_S_PER_M: float = 3.0
const PASS_ACCURACY_BASE_ERROR_DEG: float = 2.0
const PASS_ACCURACY_ATTRIBUTE_ERROR_DEG: float = 0.08
const PASS_ACCURACY_DISTANCE_EXPONENT: float = 0.75
const PASS_INTERCEPT_BASE_PROBABILITY: float = 0.02
const PASS_INTERCEPT_DISTANCE_SCALE: float = 0.32
const PASS_INTERCEPT_DEFENDER_ATTRIBUTE_SCALE: float = 0.35
const PASS_APEX_BASE_M: float = 0.5
const PASS_APEX_DISTANCE_SCALE_M: float = 0.02
const PASS_APEX_MAX_M: float = 1.5
const PASS_CATCH_BASE_CHANCE: float = 0.97
const PASS_CATCH_ACCURACY_PENALTY: float = 0.018
const PASS_CATCH_AGILITY_BONUS: float = 0.002
const PASS_CATCH_PRESSURE_PENALTY: float = 0.45
const PASS_MIN_CATCH_CHANCE: float = 0.25
const PASS_CANCEL_SHAKE_OFFSET_PX: float = 8.0
const PASS_CANCEL_SHAKE_STEP_S: float = 0.035
const PASS_CANCEL_BEEP_HZ: float = 240.0
const PASS_CANCEL_BEEP_DURATION_S: float = 0.12
const PASS_CANCEL_BEEP_SAMPLE_RATE: int = 22050
const PASS_CANCEL_BEEP_AMPLITUDE: float = 0.16
const PASS_HOLD_RING_WIDTH_PX: float = 4.0
const PASS_HOLD_RING_MARGIN_PX: float = 8.0
const PASS_TARGET_RING_RADIUS_BODY_RATIO: float = 0.58
const PASS_TARGET_RING_PULSE_PERIOD_S: float = 0.8
const PASS_TARGET_RING_WIDTH_PX: float = 3.0
const PASS_DEBUG_CONE_RADIUS_M: float = 30.0
const PASS_DEBUG_TARGET_MARKER_RADIUS_PX: float = 7.0
const PASS_DEBUG_LABEL_FONT_SIZE: int = 16
const PASS_DEBUG_LABEL_WIDTH_PX: float = 920.0
const PASS_DEBUG_LABEL_HEIGHT_PX: float = 720.0
const PASS_SUPPORT_STEER_GAIN: float = 2.5
const PASS_SUPPORT_MAX_SPEED_RATIO: float = 0.85
const PASS_TEST_SUPPORT_OFFSETS_M: Array[Vector2] = [
	Vector2(-5.0, -4.0), Vector2(-9.0, -10.0), Vector2(-13.0, -15.0),
	Vector2(-7.0, 5.0), Vector2(-12.0, 10.0), Vector2(-17.0, 15.0),
	Vector2(-20.0, -5.0), Vector2(-23.0, 7.0)
]
const PASS_TEST_DEFENSE_OFFSETS_M: Array[Vector2] = [
	Vector2(5.0, -12.0), Vector2(8.0, -6.0), Vector2(10.0, 0.0),
	Vector2(8.0, 6.0), Vector2(5.0, 12.0)
]
const PASS_SCENARIO_DIR: String = "res://tests/scenarios/passing"
const PASS_SCENARIO_MENU_WIDTH_PX: float = 680.0
const PASS_SCENARIO_MENU_HEIGHT_PX: float = 720.0
const PASS_SCENARIO_MENU_MARGIN_PX: float = 24.0
const PASS_SCENARIO_BUTTON_HEIGHT_PX: float = 48.0
const PASS_SCENARIO_LABEL_FONT_SIZE: int = 16
const PLAYER_BASE_SPEED_PX_S: float = 160.0
const PLAYER_SPEED_ATTRIBUTE_SCALE: float = 1.0
const PLAYER_BASE_ACCEL_PX_S2: float = 340.0
const PLAYER_AGILITY_ACCEL_SCALE: float = 4.6
const PLAYER_BASE_TURN_RATE_RAD_S: float = 3.0
const PLAYER_AGILITY_TURN_RATE_SCALE: float = 0.05
const PLAYER_CUT_SPEED_LOSS: float = 0.45
const PLAYER_MIN_CUT_SPEED_FACTOR: float = 0.55
const PLAYER_SPRINT_THRESHOLD: float = 0.70
const PLAYER_SPRINT_STAMINA_DRAIN_PER_S: float = 13.0
const PLAYER_STAMINA_RECOVERY_PER_S: float = 5.0
const PLAYER_STAMINA_PENALTY_MIN: float = 0.7
const PLAYER_STAMINA_PENALTY_FULL_AT: float = 60.0
const PLAYER_FACING_HYSTERESIS_RAD: float = 0.08
const PLAYER_SEPARATION_STEER: float = 0.65
const JOY_DEADZONE: float = 0.2
const JOY_RADIUS_PX: float = 120.0
const JOY_KNOB_RADIUS_PX: float = 42.0
const JOYSTICK_DRAW_SEGMENTS: int = 32
const JOYSTICK_RING_WIDTH_PX: float = 6.0
const CONTROL_BUTTON_DIAMETER_PX: float = 160.0
const CONTROL_EDGE_MARGIN_PX: float = 56.0
const CONTROL_BOTTOM_MARGIN_PX: float = 72.0
const GAMEPLAY_BUTTON_GAP_PX: float = 16.0
const GAMEPLAY_BUTTON_BORDER_PX: int = 5
const GAMEPLAY_BUTTON_FONT_SIZE: int = 16
# Playtest 2026-12-22: A flashes while PICK UP is available, so users see the 9 can recover.
const PICK_UP_FLASH_HZ: float = 3.0
const PICK_UP_FLASH_COLOR: Color = Color(0.98, 0.78, 0.18, 0.55)
const PICK_UP_FLASH_BORDER_PX: int = 8
# INP-02: B sits this many button diameters higher than A (diagonal pair).
const GAMEPLAY_BUTTON_B_RAISE: float = 0.6
const CONTROLS_SCALE_MIN: float = 0.75
const CONTROLS_SCALE_MAX: float = 1.5
const DEV_PANEL_TITLE_FONT_SIZE: int = 24
const DEV_OVERLAY_FONT_SIZE: int = 16
const KIT_MIN_CONTRAST_RATIO: float = 3.0
const OFFSCREEN_ARROW_INSET_BODY_HEIGHT_RATIO: float = 0.6
const OFFSCREEN_ARROW_HALF_WIDTH_BODY_HEIGHT_RATIO: float = 0.25
const OFFSCREEN_ARROW_LENGTH_BODY_HEIGHT_RATIO: float = 0.42
const OFFSCREEN_ARROW_FONT_BODY_HEIGHT_RATIO: float = 0.25
const OFFSCREEN_ARROW_COLOR: Color = Color(1.0, 0.88, 0.3)
const FORMATION_HOME_ANCHOR_M: Vector2 = Vector2(30.0, 35.0)
const FORMATION_AWAY_ANCHOR_M: Vector2 = Vector2(70.0, 35.0)
const PLACEHOLDER_BALL_M: Vector2 = Vector2(50.0, 35.0)
const PLAYER_SIMULATION_HZ: int = 60
const PLAYER_ATTRIBUTE_VARIANCE: int = 8
const DEV_SAMPLE_HOME_RATING: int = 85
const DEV_SAMPLE_AWAY_RATING: int = 55

const GODOT_STANDALONE_HALF_S: int = 60

# --- M4: tackles, breakdown, and ball recovery (PRD 7.11, Section 13) ---
const SIM_TICKS_PER_S: int = PLAYER_SIMULATION_HZ
const BALL_STATE_AT_BREAKDOWN: String = "ON_GROUND_AT_BREAKDOWN"

# TKL-01/02: tackle attempt and success model.
const TACKLE_RADIUS_M: float = 1.2
const TACKLE_USER_AUTO_RADIUS_M: float = 0.6
const TACKLE_BUTTON_RANGE_M: float = 2.5
const TACKLE_BUFFER_S: float = 0.3
const TACKLE_DURATION_S: float = 0.35
const TACKLE_CONTACT_S: float = 0.15
const TACKLE_CONTACT_REACH_M: float = 1.8
const TACKLE_LUNGE_SPEED_MPS: float = 5.0
# INP-02 B on defence (DIVE) with no carrier in reach: the dive lasts this long, then the player
# gets up (TACKLER_STUMBLE_S). Below DIVE_MIN_SPEED_MPS he dives the way he is facing.
const DIVE_DURATION_S: float = 0.4
const DIVE_MIN_SPEED_MPS: float = 0.5
const TACKLE_BASE_PROBABILITY: float = 0.70
const TACKLE_SKILL_SCALE: float = 0.60
const TACKLE_W_TACKLING: float = 0.60
const TACKLE_W_TACKLER_STRENGTH: float = 0.40
const TACKLE_W_CARRIER_STRENGTH: float = 0.40
const TACKLE_W_CARRIER_AGILITY: float = 0.35
const TACKLE_W_CARRIER_SPEED: float = 0.25
const TACKLE_FRONT_BONUS: float = 0.10
const TACKLE_SIDE_BONUS: float = 0.0
const TACKLE_REAR_BONUS: float = -0.15
const TACKLE_FRONT_MIN_COS: float = 0.5
const TACKLE_REAR_MAX_COS: float = -0.5
const TACKLE_EXTRA_TACKLER_BONUS: float = 0.12
const TACKLE_MIN_PROBABILITY: float = 0.15
const TACKLE_MAX_PROBABILITY: float = 0.95
const TACKLER_STUMBLE_S: float = 0.8
const GET_UP_S: float = 0.8
# TKL-04: landing offsets (meters, along attackDir and across the pitch).
const BALL_PLACEMENT_OFFSET_M: float = 0.6
const TACKLER_LANDING_OFFSET_X_M: float = 0.9
const TACKLER_LANDING_OFFSET_Y_M: float = 0.4

# TKL-03: evade.
const SIDESTEP_WINDOW_MIN_S: float = 0.10
const SIDESTEP_WINDOW_MAX_S: float = 0.30
const SIDESTEP_PERPENDICULAR_MAX_COS: float = 0.5
const SIDESTEP_IMPULSE_MPS: float = 3.0
const FEND_RANGE_M: float = 1.8
const FEND_FRONT_MIN_COS: float = 0.5
const FEND_WINDOW_S: float = 0.30
const FEND_BASE_PROBABILITY: float = 0.50
const FEND_STRENGTH_SCALE: float = 1.2
const FEND_MIN_PROBABILITY: float = 0.10
const FEND_MAX_PROBABILITY: float = 0.90
const EVADE_ANIMATION_S: float = 0.25

# ATT-02: stamina costs.
const STAMINA_COST_TACKLE: float = 4.0
const STAMINA_COST_TACKLED: float = 5.0
const STAMINA_COST_RUCK_JOIN: float = 2.0
const STAMINA_COST_RUCK_PER_S: float = 3.0

# TKL-10/11: rolling away.
const ROLL_AWAY_S: float = 1.5
const RUCK_CHANNEL_W_M: float = 2.0
const RUCK_CHANNEL_LENGTH_M: float = 5.0
const ROLL_AWAY_SPEED_MPS: float = 1.6
const ROLL_AWAY_CLEARANCE_M: float = 0.3
const ROLL_AWAY_ASSIST_DELAY_S: float = 0.2
const ROLL_AWAY_FAIL_EASY: float = 0.12
const ROLL_AWAY_FAIL_NORMAL: float = 0.06
const ROLL_AWAY_FAIL_HARD: float = 0.02
const ASSISTED_ROLL_AWAY_DEFAULT: bool = true

# BRK-01..08.
const BREAKDOWN_RADIUS_M: float = 3.0
const BRK_MIN_S: float = 0.6
const BRK_TIMEOUT_S: float = 6.0
# M4 soft-lock fix: PICK UP left unpressed this long while available -> the 9 picks up.
const BRK_USER_AUTO_PICKUP_S: float = 6.0
const TURNOVER_HOLD_S: float = 1.5
const BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED: bool = false
const BRK_BIND_SNAP_M: float = 1.2
const BRK_TIMER_BAR_WIDTH_PX: float = 72.0
const BRK_TIMER_BAR_HEIGHT_PX: float = 6.0
const BRK_TIMER_BAR_OFFSET_Y_PX: float = 96.0
const BRK_OVERLAY_LINE_WIDTH_PX: float = 3.0
const BRK_OVERLAY_SEGMENTS: int = 48

# REC-01..04.
const CPU_PICKUP_DELAY_MIN_S: float = 0.5
const CPU_PICKUP_DELAY_MAX_S: float = 2.0
const RECOVERY_ARRIVAL_SLACK_M: float = 0.6
const RECOVERY_ARRIVE_SLOWDOWN_M: float = 3.0
const RECOVERY_ARRIVE_MIN_MAGNITUDE: float = 0.2
const RECOVERY_DISTANCE_TIE_EPSILON_M: float = 0.0001

# CTL-01: defending control.
const CTL_SWITCH_HYSTERESIS_M: float = 2.0
const CTL_SWITCH_MIN_HOLD_S: float = 0.5
const CTL_MANUAL_SWITCH_HOLD_S: float = 1.5
const CTL_SWITCH_CYCLE_RESET_S: float = 1.0

# DEV-04/05: Breakdown Test and scenarios (temporary dev behaviors; replaced in M7).
const DEV_DEFENDER_REACTION_S: float = 0.25
const DEV_DEFENDER_CHASE_SPEED_RATIO: float = 1.0
const DEV_DEFENDER_ENGAGE_RADIUS_M: float = 6.0
const DEV_CARRIER_RUN_MAGNITUDE: float = 0.75
const DEV_DEFENDER_COUNT: int = 2
const DEV_JOINER_DEFAULT_DELAY_S: float = 0.4
const DEV_JOINER_SPEED_RATIO: float = 1.0
const BRK_TEST_CARRIER_START_M: Vector2 = Vector2(50.0, 35.0)
const BRK_TEST_MAX_JOINERS: int = 5
const BRK_SCENARIO_DIR: String = "res://tests/scenarios/breakdown"
const BRK_SOAK_SEQUENCES: int = 200
const BRK_SOAK_MAX_STATE_S: float = 15.0
const BRK_TEST_DEFAULT_ATTRIBUTE: int = 60
const BRK_TEST_PARK_START_M: Vector2 = Vector2(6.0, 2.0)
const BRK_TEST_PARK_SPACING_M: float = 2.0
const BRK_TEST_DEFAULT_MAX_S: float = 10.0

# --- M5: match flow (PRD 7.1-7.8, Section 13) ---
const OVERRUN_MAX_S: float = 10.0
const EXTRA_TIME_PERIOD_S: float = 60.0
const HALF_TIME_BREAK_S: float = 3.0
const SETUP_MAX_S: float = 3.0
const SETUP_ARRIVAL_SLACK_M: float = 0.4
const SETUP_JOG_MAGNITUDE: float = 0.8
const POINTS_TRY: int = 5
const POINTS_CONVERSION: int = 2
const POINTS_PENALTY_GOAL: int = 3
const POINTS_DROP_GOAL: int = 3
const TRY_DIVE_S: float = 0.35
const TRY_DIVE_DISTANCE_M: float = 1.2
const SCORE_CELEBRATION_S: float = 1.5
const BALL_IN_TOUCH_PAUSE_S: float = 1.0
const KICK_RESULT_SETTLE_S: float = 0.6
const CPU_SET_PIECE_DELAY_S: float = 0.8
const CPU_KICKOFF_MIN_DEPTH_M: float = 15.0
const CPU_KICKOFF_MAX_DEPTH_M: float = 30.0
const CPU_KICKOFF_MAX_LATERAL_M: float = 15.0
const CPU_DROPOUT_MIN_DEPTH_M: float = 25.0
const CPU_DROPOUT_MAX_DEPTH_M: float = 40.0
const LINEOUT_MIN_X_M: float = 5.0
const LINEOUT_MAX_X_M: float = 95.0
const LINEOUT_JUMPER_POSITIONS: Array[int] = [4, 5, 6]
# FRM-03 (playtest 2026-12-29): the line runs 1 / 4 / 3 / 5 / 7 / 6 every 2 m from 5 m to 15 m.
const LINEOUT_JUMPER_DISTANCES_M: Array[float] = [7.0, 11.0, 15.0]
const LINEOUT_WIN_CHANCES: Array[float] = [0.90, 0.80, 0.70]
const LINEOUT_STRENGTH_SCALE: float = 0.004
const LINEOUT_MIN_WIN_CHANCE: float = 0.4
const LINEOUT_MAX_WIN_CHANCE: float = 0.97
const LINEOUT_CPU_WEIGHTS: Array[float] = [0.5, 0.3, 0.2]
const LINEOUT_THROW_APEX_M: float = 3.2
const LINEOUT_THROW_FLIGHT_S: float = 0.55
# Each line stands 1 m back from the mark (was 0.5 m), so the two lines read clearly.
const LINEOUT_TEAM_GAP_M: float = 2.0
const SHOOTOUT_KICKS_EACH: int = 3
# SCR-02 CPU goal-kick probability: base + kicking - distance - angle, shifted by difficulty.
const CPU_GOAL_BASE: float = 0.55
const CPU_GOAL_KICKING_SCALE: float = 0.004
const CPU_GOAL_FREE_DISTANCE_M: float = 15.0
const CPU_GOAL_DISTANCE_PENALTY: float = 0.008
const CPU_GOAL_ANGLE_PENALTY_PER_DEG: float = 0.004
const CPU_GOAL_DIFFICULTY_SHIFT: Dictionary = {"easy": -0.08, "normal": 0.0, "hard": 0.08}
const CPU_GOAL_MIN: float = 0.1
const CPU_GOAL_MAX: float = 0.95
const CPU_GOAL_MISS_WIDE_M: float = 1.6
const SHOOTOUT_DISTANCE_M: float = 22.0
const FORMATION_DIR: String = "res://data/formations"
const MATCH_FLOW_SCENARIO_DIR: String = "res://tests/scenarios/match_flow"
const MATCH_FLOW_SOAK_MAX_STATE_S: float = 30.0
const HUD_SCOREBOARD_FONT_SIZE: int = 24
const HUD_BANNER_FONT_SIZE: int = 48
const HUD_BANNER_S: float = 1.6

# --- M6: referee, advantage, penalties, marks, scrums (PRD 7.12-7.14, Section 13) ---
# "Last played" offside reference (PRD 7.12): beyond this, a player is in an offside position.
const OFFSIDE_TOLERANCE_M: float = 0.5
# INF-01: a player must cross the ruck offside line by more than this to be penalised
# (absorbs separation jitter at the line); joiners are judged before the bind snap.
const RUCK_OFFSIDE_TOLERANCE_M: float = 0.5
# INF-01: the user-controlled player within this distance of the tackled player is in contact.
const RUCK_CONTACT_M: float = 2.0
# INF-02 kick chase.
const KICK_CHASE_RADIUS_M: float = 10.0
const KICK_CHASE_RECEIVER_CARRY_M: float = 5.0
# INF-03: the 9 counts as obstructed once it is within PICKUP_RADIUS_M of the ball.
# INF-05 tackle fumble probability [ASSUMPTION]: base + strength advantage of the tackler,
# reduced by the carrier's agility; spill direction biased along the impact.
const FUMBLE_TACKLE_BASE: float = 0.03
const FUMBLE_TACKLE_STRENGTH_SCALE: float = 0.004
const FUMBLE_TACKLE_AGILITY_SCALE: float = 0.0006
const FUMBLE_TACKLE_MIN: float = 0.0
const FUMBLE_TACKLE_MAX: float = 0.3
const FUMBLE_SPILL_SPEED_PX_S: float = 90.0
const FUMBLE_SPILL_SPREAD_DEG: float = 70.0
const FUMBLE_GROUND_S: float = 0.9
# INF-10 advantage.
const ADVANTAGE_S: float = 6.0
const ADVANTAGE_GAIN_M: float = 10.0
# INF-11 whistle pause before the penalty menu / scrum / free kick.
const WHISTLE_PAUSE_S: float = 1.2
const REFEREE_SIGNAL_S: float = 1.6
# Referee positioning: trails the ball on the defended side of the team in possession.
const REFEREE_TRAIL_M: float = 7.0
const REFEREE_SIDE_OFFSET_M: float = 6.0
const REFEREE_FOLLOW_SPEED_MPS: float = 7.5
const REFEREE_KIT_PRIMARY: Color = Color(0.1, 0.1, 0.11)
const REFEREE_KIT_SECONDARY: Color = Color(0.86, 0.75, 0.2)
# PEN-01 options and CPU choices (AI-11) [ASSUMPTION thresholds].
const PEN_RETREAT_M: float = 10.0
const CPU_PEN_GOAL_MIN_PROBABILITY: float = 0.5
const CPU_PEN_TAP_TRY_LINE_M: float = 10.0
const CPU_PEN_TOUCH_FORWARD_M: float = 25.0
const CPU_PEN_TOUCH_OUT_M: float = 3.0
# PEN-03 mark.
const MARK_WINDOW_S: float = 1.0
const CPU_MARK_PROBABILITY: Dictionary = {"easy": 0.3, "normal": 0.55, "hard": 0.8}
# SCM-01..05 scrums.
const SCRUM_ANIMATION_S: float = 3.0
const SCRUM_BASE_WIN: float = 0.80
const SCRUM_STRENGTH_SCALE: float = 0.005
const SCRUM_MIN_WIN: float = 0.55
const SCRUM_MAX_WIN: float = 0.95
# INP-04 scrum push (2026-12-15) [ASSUMPTION]: in a scrum involving the user's team, every tap
# during the bind adds push; the CPU pack pushes at a steady rate by difficulty. The tap lead
# (user taps - CPU taps) / SCRUM_TAP_FULL_LEAD, clamped to -1..1, moves the user's chance of
# winning the ball by up to SCRUM_TAP_MAX_SHIFT, within SCRUM_TAP_MIN_WIN..SCRUM_TAP_MAX_WIN.
const SCRUM_TAP_CPU_RATE_EASY: float = 3.0
const SCRUM_TAP_CPU_RATE_NORMAL: float = 4.0
const SCRUM_TAP_CPU_RATE_HARD: float = 5.0
const SCRUM_TAP_FULL_LEAD: float = 8.0
const SCRUM_TAP_MAX_SHIFT: float = 0.3
const SCRUM_TAP_MIN_WIN: float = 0.2
const SCRUM_TAP_MAX_WIN: float = 0.98
const SCRUM_MIN_TOUCH_M: float = 5.0
const SCRUM_MIN_TRY_LINE_M: float = 5.0
const SCRUM_BACKLINE_M: float = 5.0
const SCRUM_PACK_GAP_M: float = 0.6
const SCRUM_NINE_BASE_M: float = 1.5
# Depth of the No. 8's feet behind the mark in scrum_feeding.json (the base of the scrum).
const SCRUM_NUMBER_8_DEPTH_M: float = 3.4
const REFEREE_SCENARIO_DIR: String = "res://tests/scenarios/referee"
const RUCK_OFFSIDE_LINE_HALF_LENGTH_M: float = 12.0

# --- M7: AI positioning (PRD 9), injuries and substitutions (7.15), fatigue (7.16) ---
# AI movement: arrive slack, the distance at which a player walks instead of sprinting.
const AI_ARRIVE_SLACK_M: float = 0.6
const AI_JOG_DISTANCE_M: float = 4.0
const AI_JOG_MAGNITUDE: float = 0.55
# Playtest fix (2026-12-14): positioning arrival (AIModel.positioning_move). Stop inside STOP,
# stay stopped until the spot is RESUME away, slow down over the last SLOW metres, and brake
# (rather than circle) when the spot is behind a run faster than BRAKE_SPEED.
const AI_ARRIVE_STOP_M: float = 1.2
const AI_ARRIVE_RESUME_M: float = 2.5
const AI_ARRIVE_SLOW_M: float = 3.5
const AI_ARRIVE_MIN_MAGNITUDE: float = 0.2
const AI_ARRIVE_BRAKE_SPEED_MPS: float = 1.0
# Below PLAYER_SPRINT_THRESHOLD: AI positioning cruises without draining stamina.
const AI_CRUISE_MAGNITUDE: float = 0.68
# Defenders lead a moving carrier by up to this long; line defenders this close engage him.
const AI_INTERCEPT_MAX_S: float = 0.8
const AI_LINE_ENGAGE_M: float = 2.5
# AI-11 finishing: inside this range of the try line and this clear of cover, curve to the posts.
const AI_FINISH_RANGE_M: float = 20.0
const AI_FINISH_CLEAR_M: float = 6.0
const AI_FINISH_DEPTH_M: float = 6.0
const AI_FINISH_MAX_STEER: float = 1.2
const AI_TACKLE_ARM_M: float = 2.5
# AI-03: the 9 passes from the base after this hold with this probability.
const AI_NINE_HOLD_S: float = 0.15
const AI_NINE_PASS_PROBABILITY: float = 0.85
# AI soak stall detection in live play: the ball must move AI_SOAK_PROGRESS_M within this window.
const AI_SOAK_LIVE_STALL_S: float = 15.0
const AI_SOAK_PROGRESS_M: float = 3.0
# AI-04 echelon: depth behind the ball and lateral spacing per receiver.
const AI_ECHELON_FIRST_DEPTH_M: float = 3.5
const AI_ECHELON_DEPTH_STEP_M: float = 2.0
const AI_ECHELON_FIRST_WIDTH_M: float = 6.0
const AI_ECHELON_WIDTH_STEP_M: float = 7.0
const AI_FULLBACK_ATTACK_DEPTH_M: float = 14.0
const AI_BLIND_WING_DEPTH_M: float = 7.0
const AI_BLIND_WING_WIDTH_M: float = 12.0
const AI_NINE_DEPTH_M: float = 2.5
# AI-05: wingers stay 2 m inside touch.
const AI_WING_MIN_Y_M: float = 2.0
const AI_WING_MAX_Y_M: float = 68.0
const AI_FIELD_MARGIN_M: float = 1.0
# AI-06 forward pods (depth behind the ball, lateral offset).
const AI_POD_DEPTH_M: float = 4.0
const AI_POD_WIDTH_M: float = 9.0
const AI_ATTACK_RUCK_JOINERS: int = 2
const AI_JOIN_APPROACH_M: float = 1.8
# AI-07 defensive line: gap in front of the ball (from the attackers' view), line speed and
# the inside-shoulder offset toward y = 35.
const AI_DEF_LINE_GAP_M: float = 5.0
const AI_DEF_LINE_MIN_GAP_M: float = 1.5
const AI_DEF_LINE_SPEED_MPS: float = 2.5
const AI_INSIDE_SHOULDER_M: float = 0.8
const AI_DEF_CHASERS: int = 1
const AI_RUCK_LINE_BACK_M: float = 2.0
# AI-08 pillar and post, AI-09 pendulum.
const AI_PILLAR_OFFSET_Y_M: float = 2.5
const AI_FULLBACK_DEFENCE_DEPTH_M: float = 22.0
const AI_BLIND_WING_DEFENCE_DEPTH_M: float = 12.0
# AI-10 breakdown commitment by difficulty (extra defenders), AI-12 reaction time.
const AI_DEF_RUCK_COMMIT: Dictionary = {"easy": 1, "normal": 2, "hard": 4}
const AI_DEF_RUCK_JOIN_RADIUS_M: float = 8.0
const AI_TACKLE_REACTION_S: Dictionary = {"easy": 0.35, "normal": 0.2, "hard": 0.1}
# Kick contests: receivers and chasers per team.
const AI_KICK_RECEIVERS: int = 2
const AI_KICK_CHASERS: int = 2
const AI_LOOSE_BALL_CHASERS: int = 2
# AI-11 carrier decisions (cadence, pressure, pass, kick, drop goal) [ASSUMPTION tuning].
const AI_DECISION_S: float = 0.25
const AI_MIN_HOLD_S: float = 0.5
const AI_PRESSURE_M: float = 3.5
const AI_PASS_PROBABILITY: float = 0.55
const AI_PASS_MIN_M: float = 3.0
const AI_PASS_MAX_M: float = 18.0
const AI_PASS_MAX_DEPTH_M: float = 7.0
const AI_PASS_SPACE_CAP_M: float = 10.0
const AI_PASS_DEPTH_PENALTY: float = 0.6
const AI_TOUCH_DANGER_M: float = 5.0
const AI_EVADE_STEER: float = 0.6
const AI_KICK_OWN_HALF_DEPTH_M: float = 30.0
const AI_KICK_PRESSURE_M: float = 7.0
const AI_KICK_PROBABILITY: float = 0.35
const AI_TACTICAL_KICK_PROBABILITY: float = 0.02
const AI_DROP_GOAL_RANGE_M: float = 28.0
const AI_DROP_GOAL_MAX_OFFSET_Y_M: float = 14.0
const AI_DROP_GOAL_PROBABILITY: float = 0.03
const AI_RNG_SEED_OFFSET: int = 4241
# INJ-01..07 collisions and injuries.
const INJ_COLLISION_DOT: float = -0.75
const INJ_STRENGTH_DIFF: float = 25.0
const INJ_ROLL_NONE: float = 0.55
const INJ_ROLL_MINOR: float = 0.30
const INJ_SEVERITY: Array[float] = [0.60, 0.30, 0.10]
const INJ_CONTACT_M: float = 1.0
const INJ_MIN_SPEED_MPS: float = 1.5
const INJ_PAIR_COOLDOWN_S: float = 2.0
const INJ_RNG_SEED_OFFSET: int = 1543
const MINOR_KNOCK_S: float = 30.0
const MINOR_KNOCK_SPEED_FACTOR: float = 0.85
const MINOR_KNOCK_STAMINA_COST: float = 10.0
const MINOR_KNOCK_DRAIN_FACTOR: float = 1.5
# SUB-01..03.
const MAX_SUBS: int = 8
const CPU_SUB_STAMINA: float = 35.0
# CPU tactical subs stop while this many substitutions are left (kept for injuries).
const CPU_INJURY_RESERVES: int = 2
const OFF_FIELD_Y_M: float = -4.0
# FAT-02: rugby minutes credited per match (an 80-minute game).
const FULL_MATCH_MINUTES: float = 80.0
const REST_RECOVERY: float = 0.6
# M7 AI soak (60 s halves): plausible totals and penalty rates, scaled from the PRD's
# 20-60 points and the human's 1-12 penalties per 3-minute-half match.
const AI_SOAK_MIN_RATING: int = 55
const AI_SOAK_MAX_RATING: int = 90
const AI_SOAK_HALF_S: float = 60.0
const AI_SOAK_MIN_AVG_POINTS: float = 7.0
const AI_SOAK_MAX_AVG_POINTS: float = 20.0
# CPU-only soak matches: ruck offside is conceded only by the user-controlled player (INF-01
# playtest rule), so CPU-vs-CPU penalties come almost only from not rolling away. The human
# lowered this floor from 0.33 to 0.1 on 2026-12-11; the 4.0 ceiling is unchanged.
const AI_SOAK_MIN_AVG_PENALTIES: float = 0.1
const AI_SOAK_MAX_AVG_PENALTIES: float = 4.0
const AI_SOAK_MAX_AVG_SCRUM_OFFENCES: float = 3.3
const AI_UPDATE_BUDGET_USEC: int = 2000
const INJURY_SCENARIO_DIR: String = "res://tests/scenarios/injury"

# M8 statistics (PRD 12, STA-01..03).
const ASSIST_WINDOW_S: float = 5.0
# [ASSUMPTION] Line break: an opponent stood within this distance ahead of the carrier during the
# carry and none does any more (the PRD names LINE_BREAK_M without a value).
const LINE_BREAK_M: float = 10.0
const LINE_BREAK_CHECK_TICKS: int = 6
# A carry counts once the carrier has moved this far with the ball.
const CARRY_MIN_M: float = 1.0
# match.stats (possession / territory) is emitted at most once per this many seconds.
const STATS_UPDATE_INTERVAL_S: float = 1.0
const STATS_SCENARIO_DIR: String = "res://tests/scenarios/stats"
const RUCK_OFFSIDE_LINE_ALPHA: float = 0.45
const HUD_STATUS_FONT_SIZE: int = 24
const HUD_MENU_FONT_SIZE: int = 24
const HUD_SUBS_FONT_SIZE: int = 16
