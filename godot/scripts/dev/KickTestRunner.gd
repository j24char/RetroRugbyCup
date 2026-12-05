class_name KickTestRunner
extends RefCounted

static var test_active: bool = false
static var test_context: KickContext.Value = KickContext.Value.OPEN_PLAY
static var attack_dir: int = 1
static var kicking: float = 75.0
static var difficulty: String = "normal"
static var grounding_y_m: float = MatchConstants.GOAL_POST_CENTER_Y_M
static var penalty_distance_m: float = MatchConstants.KICK_TEST_PENALTY_DISTANCE_DEFAULT_M

static func begin_test(
	context: KickContext.Value,
	direction: int,
	kicking_value: float,
	difficulty_value: String,
	grounding_y: float,
	penalty_distance: float = MatchConstants.KICK_TEST_PENALTY_DISTANCE_DEFAULT_M
) -> void:
	test_context = context
	attack_dir = -1 if direction < 0 else 1
	kicking = clampf(kicking_value, 0.0, 100.0)
	difficulty = difficulty_value
	grounding_y_m = clampf(
		grounding_y,
		MatchConstants.TOP_TOUCHLINE_M,
		MatchConstants.BOTTOM_TOUCHLINE_M
	)
	penalty_distance_m = clampf(
		penalty_distance,
		MatchConstants.KICK_TEST_PENALTY_DISTANCE_MIN_M,
		MatchConstants.KICK_TEST_PENALTY_DISTANCE_MAX_M
	)
	test_active = true

static func clear() -> void:
	test_active = false
