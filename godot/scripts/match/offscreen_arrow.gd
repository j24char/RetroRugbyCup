class_name OffscreenArrow
extends Control

var target: Node2D
var active_camera: Camera2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_target(player: Node2D, camera: Camera2D) -> void:
	target = player
	active_camera = camera
	queue_redraw()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if target == null or active_camera == null or not is_instance_valid(target):
		return
	var player_screen: Vector2 = get_viewport().get_canvas_transform() * target.global_position
	var result: Dictionary = OffscreenArrowModel.evaluate(
		player_screen,
		get_viewport_rect(),
		active_camera.zoom.x
	)
	if not result["visible"]:
		return
	var body_height: float = PlayerScaleModel.active_body_height_px
	var direction: Vector2 = result["direction"]
	var center: Vector2 = result["screen_position"] - direction * PlayerScaleModel.arrow_inset_px(body_height)
	var side: Vector2 = Vector2(-direction.y, direction.x) * PlayerScaleModel.arrow_half_width_px(body_height)
	var arrow_length: float = PlayerScaleModel.arrow_length_px(body_height)
	var tip: Vector2 = center + direction * arrow_length
	var base: Vector2 = center - direction * arrow_length * 0.55
	draw_colored_polygon(
		PackedVector2Array([tip, base + side, base - side]),
		MatchConstants.OFFSCREEN_ARROW_COLOR
	)
	var label_position: Vector2 = center + side * 1.6
	draw_string(
		ThemeDB.fallback_font,
		label_position,
		"%.1f m" % float(result["distance_m"]),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		PlayerScaleModel.arrow_font_size_px(body_height),
		MatchConstants.OFFSCREEN_ARROW_COLOR
	)
