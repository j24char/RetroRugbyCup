class_name ControlSelectionModel
extends RefCounted

static func nearest_player_index(
	positions: Array[Vector2],
	sides: Array[String],
	team_side: String,
	ball_position: Vector2
) -> int:
	if positions.size() != sides.size():
		push_error("CTL-01: Player positions and sides must have equal length")
		return -1
	var nearest_index: int = -1
	var nearest_distance_squared: float = INF
	for index: int in range(positions.size()):
		if sides[index] != team_side:
			continue
		var distance_squared: float = positions[index].distance_squared_to(ball_position)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_index = index
	return nearest_index
