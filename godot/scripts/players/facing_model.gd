class_name FacingModel
extends RefCounted

const NORTH: int = 0
const NORTH_EAST: int = 1
const EAST: int = 2
const SOUTH_EAST: int = 3
const SOUTH: int = 4
const SOUTH_WEST: int = 5
const WEST: int = 6
const NORTH_WEST: int = 7
const DIRECTIONS: Array[Vector2] = [
	Vector2.UP, Vector2(0.70710678, -0.70710678), Vector2.RIGHT,
	Vector2(0.70710678, 0.70710678), Vector2.DOWN,
	Vector2(-0.70710678, 0.70710678), Vector2.LEFT,
	Vector2(-0.70710678, -0.70710678)
]

static func quantize(direction: Vector2, previous: int = -1) -> int:
	if direction.is_zero_approx():
		return previous
	var normalized_direction: Vector2 = direction.normalized()
	var best_direction: int = 0
	var best_dot: float = -INF
	for index: int in range(DIRECTIONS.size()):
		var dot_product: float = normalized_direction.dot(DIRECTIONS[index])
		if dot_product > best_dot:
			best_dot = dot_product
			best_direction = index
	if previous >= 0 and previous < DIRECTIONS.size():
		var previous_angle: float = absf(normalized_direction.angle_to(DIRECTIONS[previous]))
		var sector_limit: float = PI / 8.0 + MatchConstants.PLAYER_FACING_HYSTERESIS_RAD
		if previous_angle <= sector_limit:
			return previous
	return best_direction

static func idle_facing(attack_dir: int) -> int:
	return EAST if attack_dir >= 0 else WEST

static func direction_for_facing(facing: int) -> Vector2:
	if facing < 0 or facing >= DIRECTIONS.size():
		return Vector2.RIGHT
	return DIRECTIONS[facing]
