extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var line_width: float = MatchConstants.MARKING_THICKNESS_ART_PX * MatchConstants.PITCH_ART_PX
    for line: Dictionary in PitchModel.markings():
        for segment: Dictionary in PitchModel.segments_for_line(line):
            draw_line(segment["start_px"], segment["end_px"], PALETTE.line, line_width, false)
