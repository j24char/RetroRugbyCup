class_name KitContrast
extends RefCounted

static func contrast_ratio(first: Color, second: Color) -> float:
	var first_luminance: float = _relative_luminance(first)
	var second_luminance: float = _relative_luminance(second)
	var lighter: float = maxf(first_luminance, second_luminance)
	var darker: float = minf(first_luminance, second_luminance)
	return (lighter + 0.05) / (darker + 0.05)

static func requires_swap(home_primary: Color, away_primary: Color) -> bool:
	return ratio_needs_swap(contrast_ratio(home_primary, away_primary))

static func ratio_needs_swap(ratio: float) -> bool:
	return ratio < MatchConstants.KIT_MIN_CONTRAST_RATIO

static func away_primary(home_primary: Color, away_primary_color: Color, away_secondary: Color) -> Color:
	if requires_swap(home_primary, away_primary_color):
		return away_secondary
	return away_primary_color

static func _relative_luminance(color: Color) -> float:
	return 0.2126 * _linear_channel(color.r) + 0.7152 * _linear_channel(color.g) + 0.0722 * _linear_channel(color.b)

static func _linear_channel(channel: float) -> float:
	if channel <= 0.04045:
		return channel / 12.92
	return pow((channel + 0.055) / 1.055, 2.4)
