class_name RugbyPlayer
extends CharacterBody2D

const STATE_IDLE: String = "idle"
const STATE_RUNNING: String = "running"

var player_definition: PlayerDefinition
var team_side: String = "home"
var attack_dir: int = 1
var shirt_primary: Color = Color.WHITE
var shirt_secondary: Color = Color.BLACK
var animation_frames: SpriteFrames
var current_stamina: float = 100.0
var facing: int = FacingModel.EAST
var state: String = STATE_IDLE
var controlled: bool = false
var is_grounded: bool = false
var is_injured: bool = false
var show_hitbox: bool = false
var last_update_usec: int = 0
var _input_direction: Vector2 = Vector2.ZERO
var _input_magnitude: float = 0.0
var _sprite: AnimatedSprite2D
var _name_label: Label
var _shadow: Polygon2D
var _hitbox_shape: CircleShape2D
var _hitbox_node: CollisionShape2D
var _applied_body_height_px: float = -1.0
var _action_animation_ticks_remaining: int = 0

func configure(
	definition: PlayerDefinition,
	side: String,
	direction: int,
	primary_color: Color,
	secondary_color: Color,
	frames: SpriteFrames
) -> void:
	player_definition = definition
	team_side = side
	attack_dir = 1 if direction >= 0 else -1
	shirt_primary = primary_color
	shirt_secondary = secondary_color
	animation_frames = frames
	current_stamina = MovementModel.initial_stamina(definition.fatigue)
	facing = FacingModel.idle_facing(attack_dir)

func set_move_command(direction: Vector2, magnitude: float) -> void:
	_input_direction = direction.normalized() if not direction.is_zero_approx() else Vector2.ZERO
	_input_magnitude = clampf(magnitude, 0.0, 1.0)

func set_carrying_placeholder(carrying: bool) -> void:
	state = MatchConstants.BALL_CARRYING_STATE if carrying else STATE_IDLE

func passing_candidate_data() -> Dictionary:
	return {
		"id": name,
		"team_side": team_side,
		"position_px": global_position,
		"grounded": is_grounded,
		"injured": is_injured,
		"agility": player_definition.agility,
		"speed": player_definition.speed,
		"velocity_px_s": velocity,
		"player": self
	}

func set_debug_hitbox(visible: bool) -> void:
	show_hitbox = visible
	queue_redraw()

func _ready() -> void:
	add_to_group("rugby_players")
	collision_layer = 0
	collision_mask = 0
	_build_visuals()
	_build_shadow()
	_build_hitbox()
	_sync_scale()

func _process(_delta: float) -> void:
	_sync_scale()

func _physics_process(delta: float) -> void:
	var update_start_usec: int = Time.get_ticks_usec()
	if player_definition == null:
		push_error("PLY-05: RugbyPlayer requires a player definition")
		set_physics_process(false)
		return
	if is_grounded:
		velocity = Vector2.ZERO
		last_update_usec = Time.get_ticks_usec() - update_start_usec
		return
	var separation_direction: Vector2 = _separation_direction()
	var steering: Vector2 = _input_direction * _input_magnitude + separation_direction * MatchConstants.PLAYER_SEPARATION_STEER
	var steering_magnitude: float = minf(steering.length(), 1.0)
	var result: Dictionary = MovementModel.simulate_step(
		velocity,
		steering.normalized() if steering_magnitude > 0.0 else Vector2.ZERO,
		steering_magnitude,
		player_definition.attributes(),
		current_stamina,
		delta
	)
	velocity = result["velocity"]
	current_stamina = result["stamina"]
	global_position += velocity * delta
	var meters_position: Vector2 = PitchModel.px_to_m(global_position)
	global_position = PitchModel.meters_to_px(PitchModel.clamp_to_pitch(meters_position, 0.0))
	if velocity.length_squared() > 0.01:
		facing = FacingModel.quantize(velocity, facing)
	else:
		facing = FacingModel.idle_facing(attack_dir)
	if state != MatchConstants.BALL_CARRYING_STATE:
		state = (
			STATE_RUNNING
			if velocity.length() > MatchConstants.PLAYER_IDLE_SPEED_THRESHOLD_PX_S
			else STATE_IDLE
		)
	if _action_animation_ticks_remaining > 0:
		_action_animation_ticks_remaining -= 1
		if _action_animation_ticks_remaining == 0:
			_update_animation()
	else:
		_update_animation()
	if show_hitbox:
		queue_redraw()
	last_update_usec = Time.get_ticks_usec() - update_start_usec

func play_kick_animation(kick_animation: String) -> void:
	if _sprite == null or animation_frames == null:
		return
	var animation_name: String = kick_animation + "_" + PlayerSpriteFactory.DIRECTIONS[facing]
	if not animation_frames.has_animation(animation_name):
		push_error("ART-06: Missing kick animation " + animation_name)
		return
	_action_animation_ticks_remaining = ceili(
		float(MatchConstants.PLAYER_KICK_FRAME_COUNT)
		/ MatchConstants.PLAYER_KICK_ANIMATION_FPS
		* MatchConstants.PLAYER_SIMULATION_HZ
	)
	_sprite.speed_scale = 1.0
	_sprite.play(animation_name)

func _draw() -> void:
	if show_hitbox:
		draw_arc(
			Vector2(0.0, -PlayerScaleModel.hitbox_radius_px(PlayerScaleModel.active_body_height_px)),
			PlayerScaleModel.hitbox_radius_px(PlayerScaleModel.active_body_height_px),
			0.0,
			TAU,
			24,
			Color(1.0, 0.2, 0.1, 0.8),
			MatchConstants.PITCH_ART_PX
		)

func _build_visuals() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = animation_frames
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.material = PlayerSpriteFactory.create_material(player_definition, shirt_primary, shirt_secondary)
	add_child(_sprite)
	_name_label = Label.new()
	_name_label.text = "%02d %s" % [player_definition.position_number, player_definition.player_name]
	_name_label.position = Vector2.ZERO
	_name_label.size = Vector2(150.0, 32.0)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 17)
	_name_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.86))
	_name_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.06, 0.08))
	_name_label.add_theme_constant_override("shadow_offset_x", 2)
	_name_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_name_label)

func _build_shadow() -> void:
	_shadow = Polygon2D.new()
	_shadow.color = Color(0.04, 0.05, 0.04, MatchConstants.PLAYER_SHADOW_ALPHA)
	_shadow.z_index = -1
	add_child(_shadow)

func _build_hitbox() -> void:
	var area: Area2D = Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	_hitbox_node = CollisionShape2D.new()
	_hitbox_shape = CircleShape2D.new()
	_hitbox_node.shape = _hitbox_shape
	area.add_child(_hitbox_node)
	add_child(area)

func _sync_scale() -> void:
	var body_height: float = PlayerScaleModel.active_body_height_px
	if is_equal_approx(body_height, _applied_body_height_px):
		return
	var display_scale: float = PlayerScaleModel.display_scale(body_height)
	_sprite.scale = Vector2.ONE * display_scale
	_sprite.position = Vector2(
		0.0,
		-MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX * display_scale / 2.0
	)
	_name_label.position = Vector2(
		-75.0,
		-body_height - PlayerScaleModel.name_label_gap_px(body_height) - _name_label.size.y
	)
	var shadow_size: Vector2 = PlayerScaleModel.shadow_size_px(body_height)
	var shadow_points: PackedVector2Array = PackedVector2Array()
	for index: int in range(MatchConstants.PLAYER_MARKER_SEGMENTS):
		var angle: float = TAU * float(index) / float(MatchConstants.PLAYER_MARKER_SEGMENTS)
		shadow_points.append(Vector2(
			cos(angle) * shadow_size.x / 2.0,
			sin(angle) * shadow_size.y / 2.0
		))
	_shadow.polygon = shadow_points
	_shadow.position.y = PlayerScaleModel.shadow_y_offset_px(body_height)
	_hitbox_shape.radius = PlayerScaleModel.hitbox_radius_px(body_height)
	_hitbox_node.position.y = -body_height / 2.0
	_applied_body_height_px = body_height
	queue_redraw()

func _separation_direction() -> Vector2:
	var total: Vector2 = Vector2.ZERO
	var separation_radius: float = PlayerScaleModel.separation_radius_px(
		PlayerScaleModel.active_body_height_px
	)
	for node: Node in get_tree().get_nodes_in_group("rugby_players"):
		if node == self or not node is RugbyPlayer:
			continue
		var offset: Vector2 = global_position - (node as RugbyPlayer).global_position
		var distance: float = offset.length()
		if distance > 0.0 and distance < separation_radius:
			total += offset / distance * (1.0 - distance / separation_radius)
	if total.is_zero_approx():
		return Vector2.ZERO
	return total.normalized()

func _update_animation() -> void:
	if _sprite == null or animation_frames == null:
		return
	var suffix: String = PlayerSpriteFactory.DIRECTIONS[facing]
	var speed: float = velocity.length()
	var animation_name: String = "idle_" + suffix
	if speed > MatchConstants.PLAYER_IDLE_SPEED_THRESHOLD_PX_S:
		animation_name = "carry_" + suffix if state == MatchConstants.BALL_CARRYING_STATE else "run_" + suffix
		_sprite.speed_scale = PlayerScaleModel.run_cycle_speed(
			speed,
			PlayerScaleModel.active_body_height_px
		)
	else:
		_sprite.speed_scale = 1.0
	if _sprite.animation != animation_name:
		_sprite.play(animation_name)
