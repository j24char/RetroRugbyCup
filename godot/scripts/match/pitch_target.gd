extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

var info_text: String = ""

func _draw() -> void:
    var radius: float = MatchConstants.PITCH_ART_PX * 1.2
    draw_circle(Vector2.ZERO, radius, PALETTE.target)
    draw_arc(Vector2.ZERO, radius + MatchConstants.PITCH_ART_PX * 0.6, 0.0, TAU, 16, PALETTE.line, MatchConstants.PITCH_ART_PX * 0.4, false)
    draw_string(ThemeDB.fallback_font, Vector2(radius * 2.0, -radius), info_text,
        HORIZONTAL_ALIGNMENT_LEFT, -1.0, MatchConstants.WORLD_LABEL_FONT_SIZE, PALETTE.text)
