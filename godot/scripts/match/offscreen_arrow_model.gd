class_name OffscreenArrowModel
extends RefCounted

static func evaluate(player_screen: Vector2, view_rect: Rect2, zoom: float = 1.0) -> Dictionary:
	var left: float = view_rect.position.x
	var top: float = view_rect.position.y
	var right: float = view_rect.end.x
	var bottom: float = view_rect.end.y
	if player_screen.x >= left and player_screen.x <= right and player_screen.y >= top and player_screen.y <= bottom:
		return {"visible": false}
	var edge: String = ""
	var edge_distance: float = INF
	if player_screen.x < left and left - player_screen.x < edge_distance:
		edge = "left"
		edge_distance = left - player_screen.x
	if player_screen.x > right and player_screen.x - right < edge_distance:
		edge = "right"
		edge_distance = player_screen.x - right
	if player_screen.y < top and top - player_screen.y < edge_distance:
		edge = "top"
		edge_distance = top - player_screen.y
	if player_screen.y > bottom and player_screen.y - bottom < edge_distance:
		edge = "bottom"
	var edge_position: Vector2 = Vector2(
		clampf(player_screen.x, left, right),
		clampf(player_screen.y, top, bottom)
	)
	var screen_delta: Vector2 = player_screen - edge_position
	var safe_zoom: float = maxf(zoom, 0.001)
	var meter_delta: Vector2 = Vector2(
		screen_delta.x / safe_zoom / MatchConstants.PX_PER_METER_X,
		screen_delta.y / safe_zoom / MatchConstants.PX_PER_METER_Y
	)
	return {
		"visible": true,
		"edge": edge,
		"screen_position": edge_position,
		"direction": screen_delta.normalized(),
		"distance_m": meter_delta.length()
	}
