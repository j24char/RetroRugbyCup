class_name PlayerScaleModel
extends RefCounted

static var active_body_height_px: float = MatchConstants.PLAYER_BODY_HEIGHT_PX

static func set_preset(preset_index: int) -> bool:
	if preset_index < 0 or preset_index >= MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.size():
		return false
	active_body_height_px = MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX[preset_index]
	return true

static func active_display_scale() -> float:
	return display_scale(active_body_height_px)

static func display_scale(body_height_px: float) -> float:
	return body_height_px / MatchConstants.SPRITE_ART_BODY_PX

# Hit/collision box relative to the feet anchor: from the shoulders to the knees of the sprite.
static func hitbox_rect_px(body_height_px: float) -> Rect2:
	var scale: float = display_scale(body_height_px)
	var feet_row: float = MatchConstants.PLAYER_SPRITE_FEET_ANCHOR_Y_ART_PX
	var top: float = -(feet_row - MatchConstants.PLAYER_HITBOX_TOP_ART_ROW) * scale
	var bottom: float = -(feet_row - MatchConstants.PLAYER_HITBOX_BOTTOM_ART_ROW) * scale
	var half_width: float = MatchConstants.PLAYER_HITBOX_HALF_WIDTH_ART_PX * scale
	return Rect2(Vector2(-half_width, top), Vector2(half_width * 2.0, bottom - top))

static func shadow_size_px(body_height_px: float) -> Vector2:
	return Vector2(
		body_height_px * MatchConstants.PLAYER_SHADOW_WIDTH_BODY_HEIGHT_RATIO,
		body_height_px * MatchConstants.PLAYER_SHADOW_HEIGHT_BODY_HEIGHT_RATIO
	)

static func shadow_y_offset_px(body_height_px: float) -> float:
	return body_height_px * MatchConstants.PLAYER_SHADOW_Y_OFFSET_BODY_HEIGHT_RATIO

static func marker_size_px(body_height_px: float) -> Vector2:
	return Vector2(
		body_height_px * MatchConstants.PLAYER_MARKER_WIDTH_BODY_HEIGHT_RATIO,
		body_height_px * MatchConstants.PLAYER_MARKER_HEIGHT_BODY_HEIGHT_RATIO
	)

static func marker_line_width_px(body_height_px: float) -> float:
	return body_height_px * MatchConstants.PLAYER_MARKER_LINE_BODY_HEIGHT_RATIO

static func stride_length_px(body_height_px: float) -> float:
	return body_height_px * MatchConstants.PLAYER_STRIDE_LENGTH_BODY_HEIGHT_RATIO

static func run_cycle_speed(current_speed_px_s: float, body_height_px: float) -> float:
	return current_speed_px_s / maxf(stride_length_px(body_height_px), 1.0)

static func name_label_gap_px(body_height_px: float) -> float:
	return body_height_px * MatchConstants.PLAYER_NAME_GAP_BODY_HEIGHT_RATIO

static func arrow_inset_px(body_height_px: float) -> float:
	return body_height_px * MatchConstants.OFFSCREEN_ARROW_INSET_BODY_HEIGHT_RATIO

static func arrow_half_width_px(body_height_px: float) -> float:
	return body_height_px * MatchConstants.OFFSCREEN_ARROW_HALF_WIDTH_BODY_HEIGHT_RATIO

static func arrow_length_px(body_height_px: float) -> float:
	return body_height_px * MatchConstants.OFFSCREEN_ARROW_LENGTH_BODY_HEIGHT_RATIO

static func arrow_font_size_px(body_height_px: float) -> int:
	return roundi(body_height_px * MatchConstants.OFFSCREEN_ARROW_FONT_BODY_HEIGHT_RATIO)

static func physical_height_mm(body_height_px: float) -> float:
	return (
		body_height_px
		/ MatchConstants.PLAYER_PHYSICAL_REFERENCE_SCREEN_HEIGHT_PX
		* MatchConstants.PLAYER_PHYSICAL_REFERENCE_SCREEN_HEIGHT_MM
	)

static func screen_height_percent(body_height_px: float) -> float:
	return body_height_px / MatchConstants.PLAYER_PHYSICAL_REFERENCE_SCREEN_HEIGHT_PX * 100.0

static func default_preset_index() -> int:
	return MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.find(
		MatchConstants.PLAYER_BODY_HEIGHT_PX
	)
