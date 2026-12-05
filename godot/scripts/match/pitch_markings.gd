extends Node2D

const PALETTE: PitchPalette = preload("res://resources/pitch_palette.tres")

func _draw() -> void:
    var line_width: float = MatchConstants.MARKING_THICKNESS_ART_PX * MatchConstants.PITCH_ART_PX
    for line: Dictionary in PitchModel.markings():
        if line["style"] == PitchModel.STYLE_SOLID:
            draw_line(line["start_px"], line["end_px"], PALETTE.line, line_width, false)
        else:
            for segment: Dictionary in PitchModel.dash_segments_for_line(line):
                draw_line(segment["start_px"], segment["end_px"], PALETTE.line, line_width, false)
