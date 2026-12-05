extends Node2D

@onready var bridge: BridgeAPI = $BridgeAPI

var ball_x: float = 640.0
var ball_direction: float = 1.0

func _ready() -> void:
    bridge.receive_command({"type": "match.pause", "payload": null})
    bridge.receive_command({"type": "match.resume", "payload": null})

func _process(delta: float) -> void:
    if not bridge.paused:
        ball_x += ball_direction * 120.0 * delta
        if ball_x > 1240.0 or ball_x < 40.0:
            ball_direction *= -1.0
    queue_redraw()

func _draw() -> void:
    var pitch_width: float = MatchConstants.FIELD_WIDTH_PX
    var pitch_length: float = MatchConstants.FIELD_LENGTH_PX
    var scale_x: float = 1280.0 / pitch_length
    var scale_y: float = 720.0 / pitch_width
    var pitch: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
    draw_rect(pitch, Color("#2f8f46"))
    draw_line(Vector2(640.0, 0.0), Vector2(640.0, 720.0), Color("#f4f1dc"), 3.0)
    var dash_length: float = 12.0
    var dash_gap: float = 12.0
    var y: float = 0.0
    while y < 720.0:
        draw_line(Vector2(512.0 * scale_x, y), Vector2(512.0 * scale_x, minf(y + dash_length, 720.0)), Color("#f4f1dc"), 3.0)
        y += dash_length + dash_gap
    draw_circle(Vector2(ball_x, 360.0), 12.0, Color("#c85b35"))
