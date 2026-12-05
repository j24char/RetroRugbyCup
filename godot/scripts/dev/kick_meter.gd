class_name KickMeter
extends Control

var value: float = 0.0
var locked: bool = false
var charge_mode: bool = false

func set_value(next_value: float, is_locked: bool, is_charge_mode: bool) -> void:
	value = clampf(next_value, 0.0, 1.0)
	locked = is_locked
	charge_mode = is_charge_mode
	queue_redraw()

func clear() -> void:
	value = 0.0
	locked = false
	charge_mode = false
	queue_redraw()

func _draw() -> void:
	var bounds: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(bounds, Color(0.06, 0.09, 0.13, 0.92), true)
	draw_rect(bounds, Color(0.92, 0.87, 0.63), false, MatchConstants.GAMEPLAY_BUTTON_BORDER_PX)
	var sweet_x: float = size.x * MatchConstants.KICK_SWEET_SPOT
	draw_line(
		Vector2(sweet_x, 0.0),
		Vector2(sweet_x, size.y),
		Color(0.47, 0.94, 0.58),
		MatchConstants.KICK_METER_SWEET_SPOT_WIDTH_PX
	)
	var cursor_x: float = size.x * value
	var cursor_color: Color = Color(1.0, 0.83, 0.38) if not locked else Color(1.0, 0.38, 0.24)
	draw_rect(
		Rect2(Vector2(cursor_x - MatchConstants.KICK_METER_SWEET_SPOT_WIDTH_PX * 0.5, 0.0),
			Vector2(MatchConstants.KICK_METER_SWEET_SPOT_WIDTH_PX, size.y)),
		cursor_color,
		true
	)
	var display_text: String = "%s %.0f%%" % [
		"CHARGE" if charge_mode else "POWER",
		value * 100.0
	]
	if locked:
		display_text += " LOCKED"
	draw_string(
		ThemeDB.fallback_font,
		Vector2(MatchConstants.KICK_METER_MARGIN_PX, size.y - MatchConstants.KICK_METER_MARGIN_PX * 0.2),
		display_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		MatchConstants.GAMEPLAY_BUTTON_FONT_SIZE,
		Color.WHITE
	)
