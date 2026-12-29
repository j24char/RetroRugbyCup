class_name RefereeView
extends Node2D

# INF-11: the on-pitch referee. Uses the shared player sprite sheet in a neutral black kit
# (no new art), trails the ball on the defended side of the team in possession, and on every
# whistle shows a whistle icon and an arm signal toward the team awarded the restart while
# facing the mark. Purely visual: not in the player list, never counted, never collides.

var controller: MatchController
var facing: int = FacingModel.SOUTH
var _sprite: AnimatedSprite2D
var _signal_ticks: int = 0
var _signal_dir: Vector2 = Vector2.RIGHT
var _signal_text: String = ""
var _velocity_px: Vector2 = Vector2.ZERO
var _applied_body_height_px: float = -1.0

func setup(match_controller: MatchController) -> void:
	controller = match_controller
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = PlayerSpriteFactory.build_frames(PlayerSpriteFactory.load_texture())
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var definition: PlayerDefinition = PlayerDefinition.new()
	definition.skin_tone = 2
	definition.hair_color = 0
	definition.hair_style = 1
	definition.facial_hair = 0
	_sprite.material = PlayerSpriteFactory.create_material(
		definition, MatchConstants.REFEREE_KIT_PRIMARY, MatchConstants.REFEREE_KIT_SECONDARY,
		MatchConstants.REFEREE_KIT_PRIMARY
	)
	add_child(_sprite)
	var flow: MatchFlow = controller.match_flow
	flow.referee_signal.connect(_on_referee_signal)
	visible = false

func _sync_scale() -> void:
	var body_height: float = PlayerScaleModel.active_body_height_px
	if is_equal_approx(body_height, _applied_body_height_px):
		return
	var display_scale: float = PlayerScaleModel.display_scale(body_height)
	_sprite.scale = Vector2.ONE * display_scale
	_sprite.position = Vector2(0.0, -MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX * display_scale / 2.0)
	_applied_body_height_px = body_height

func _on_referee_signal(kind: String, mark_m: Vector2, team: String) -> void:
	var mark_px: Vector2 = PitchModel.meters_to_px(mark_m)
	global_position = mark_px + Vector2(0.0, -MatchConstants.REFEREE_SIDE_OFFSET_M * 0.5 * MatchConstants.PX_PER_METER_Y)
	var team_dir: int = int(controller.attack_dir_by_team.get(team, 1))
	_signal_dir = Vector2(float(team_dir), -0.6).normalized()
	facing = FacingModel.quantize(Vector2(0.0, 1.0), facing)
	_signal_text = kind.to_upper()
	_signal_ticks = SimTicks.from_seconds(MatchConstants.REFEREE_SIGNAL_S)
	queue_redraw()

func target_px() -> Vector2:
	var ball_px: Vector2 = controller.ball_position
	var team: String = controller.team_in_possession
	var dir: int = int(controller.attack_dir_by_team.get(team, 1)) if not team.is_empty() else 1
	var side_sign: float = 1.0 if PitchModel.px_to_m(ball_px).y < MatchConstants.GOAL_POST_CENTER_Y_M else -1.0
	var offset_m: Vector2 = Vector2(-float(dir) * MatchConstants.REFEREE_TRAIL_M, side_sign * MatchConstants.REFEREE_SIDE_OFFSET_M)
	var target_m: Vector2 = PitchModel.clamp_to_pitch(PitchModel.px_to_m(ball_px) + offset_m, 1.0)
	return PitchModel.meters_to_px(target_m)

func _physics_process(delta: float) -> void:
	if controller == null or _sprite == null:
		return
	visible = controller.match_flow.enabled
	if not visible:
		return
	_sync_scale()
	if _signal_ticks > 0:
		_signal_ticks -= 1
		_velocity_px = Vector2.ZERO
		if _signal_ticks == 0:
			queue_redraw()
	else:
		var to_target: Vector2 = target_px() - global_position
		var speed_px: float = MatchConstants.REFEREE_FOLLOW_SPEED_MPS * MatchConstants.PX_PER_METER_X
		if to_target.length() > speed_px * delta:
			_velocity_px = to_target.normalized() * speed_px
			global_position += _velocity_px * delta
			facing = FacingModel.quantize(_velocity_px, facing)
		else:
			_velocity_px = Vector2.ZERO
			facing = FacingModel.quantize(controller.ball_position - global_position, facing)
	var suffix: String = PlayerSpriteFactory.DIRECTIONS[facing]
	var animation_name: String = ("run_" if _velocity_px.length() > MatchConstants.PLAYER_IDLE_SPEED_THRESHOLD_PX_S else "idle_") + suffix
	if _sprite.animation != animation_name:
		_sprite.play(animation_name)

func is_signalling() -> bool:
	return _signal_ticks > 0

func _draw() -> void:
	if _signal_ticks <= 0:
		return
	var body_height: float = PlayerScaleModel.active_body_height_px
	var shoulder: Vector2 = Vector2(0.0, -body_height * 0.72)
	var arm_end: Vector2 = shoulder + _signal_dir * body_height * 0.55
	draw_line(shoulder, arm_end, Color(0.95, 0.85, 0.65), maxf(3.0, body_height * 0.08))
	# Whistle icon: a small silver body with a ring, above the referee's head.
	var icon: Vector2 = Vector2(body_height * 0.35, -body_height * 1.25)
	draw_circle(icon, body_height * 0.13, Color(0.82, 0.84, 0.88))
	draw_rect(Rect2(icon + Vector2(-body_height * 0.3, -body_height * 0.06), Vector2(body_height * 0.3, body_height * 0.12)), Color(0.82, 0.84, 0.88))
	draw_arc(icon, body_height * 0.2, 0.0, TAU, 16, Color(0.1, 0.1, 0.12), 2.0)
