class_name CrowdStands
extends Node2D

# Draws the crowd (CrowdModel frames) in the stands around the pitch and cycles the frames so
# the fans bob. MatchScene calls configure() when the teams are known.

var frames: Array[ImageTexture] = []
var frame_index: int = 0
var seat_shares: Dictionary = {}
var _elapsed_s: float = 0.0

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if frames.is_empty():
		var neutral: Array[Color] = [MatchConstants.CROWD_NEUTRAL_COLORS[0], MatchConstants.CROWD_NEUTRAL_COLORS[1]]
		_build(neutral, neutral, CrowdModel.shares(MatchConstants.CROWD_DEFAULT_STRENGTH, MatchConstants.CROWD_DEFAULT_STRENGTH), 1)

# Kits as [shirt, second colour]. Uses its own RNG seed so the match RNG is untouched.
func configure(home: TeamDefinition, away: TeamDefinition, home_kit: Array[Color], away_kit: Array[Color], seed_value: int) -> void:
	_build(home_kit, away_kit, CrowdModel.shares(CrowdModel.team_strength(home), CrowdModel.team_strength(away)), seed_value)

func _build(home_kit: Array[Color], away_kit: Array[Color], shares_value: Dictionary, seed_value: int) -> void:
	seat_shares = shares_value
	frames.clear()
	for image: Image in CrowdModel.build_frames(CrowdModel.build_fans(home_kit, away_kit, shares_value, seed_value)):
		frames.append(ImageTexture.create_from_image(image))
	frame_index = 0
	queue_redraw()

func _process(delta: float) -> void:
	if frames.is_empty():
		return
	_elapsed_s += delta
	var next: int = int(_elapsed_s * MatchConstants.CROWD_FPS) % frames.size()
	if next != frame_index:
		frame_index = next
		queue_redraw()

func _draw() -> void:
	if frames.is_empty():
		return
	var texture: ImageTexture = frames[frame_index]
	var art: float = MatchConstants.PITCH_ART_PX
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * art)
	for rect_m: Rect2 in CrowdModel.stand_rects_m():
		var top_left: Vector2 = Vector2(AxisHelpers.m_to_px_x(rect_m.position.x), AxisHelpers.m_to_px_y(rect_m.position.y))
		var bottom_right: Vector2 = Vector2(AxisHelpers.m_to_px_x(rect_m.end.x), AxisHelpers.m_to_px_y(rect_m.end.y))
		# Snap to whole art pixels so the tiles line up with the pixel grid.
		var rect_art: Rect2 = Rect2((top_left / art).floor(), ((bottom_right - top_left) / art).floor())
		draw_texture_rect(texture, rect_art, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
