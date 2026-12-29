class_name RugbyPlayer
extends CharacterBody2D

const STATE_IDLE: String = PlayerStates.IDLE
const STATE_RUNNING: String = PlayerStates.RUNNING

var player_definition: PlayerDefinition
var team_side: String = "home"
var attack_dir: int = 1
var shirt_primary: Color = Color.WHITE
var shirt_secondary: Color = Color.BLACK
var animation_frames: SpriteFrames
var current_stamina: float = 100.0
var facing: int = FacingModel.EAST
# Set by MatchFlow while the player stands on his set-piece mark (FRM-03/07).
var holding_mark: bool = false
var state: String = STATE_IDLE
var controlled: bool = false
# Playtest fix (2026-12-14): a point (metres) to face while standing still, set each tick by
# the AI for players holding their spot; used once and cleared, so set pieces are unaffected.
var face_point_m: Variant = null
# Playtest fix (2026-12-14): names only over the controlled player and the ball carrier
# unless the debug overlay (F1) asks for all of them.
static var show_all_names: bool = false
# M4: the M3a placeholder flag is now derived from the real body state (TKL-04).
var is_grounded: bool:
	get:
		return PlayerStates.is_grounded(state)
	set(value):
		if value and not PlayerStates.is_grounded(state):
			set_body_state(PlayerStates.GROUNDED_TACKLED)
		elif not value and PlayerStates.is_grounded(state):
			set_body_state(PlayerStates.IDLE)
var is_injured: bool = false
# M7: INJ-03 Minor Knock debuff ticks remaining; SUB-01 off the pitch (substituted or injured
# with no reserve left).
var minor_knock_ticks: int = 0
var off_field: bool = false
var state_ticks: int = 0
var state_timer_ticks: int = 0
var show_hitbox: bool = false
var last_update_usec: int = 0
var _input_direction: Vector2 = Vector2.ZERO
var _input_magnitude: float = 0.0
var _sprite: AnimatedSprite2D
var _name_label: Label
var _shadow: Polygon2D
var _hitbox_shape: RectangleShape2D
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
	if carrying and PlayerStates.is_standing(state):
		_change_state(PlayerStates.CARRYING)
	elif not carrying and state == PlayerStates.CARRYING:
		_change_state(PlayerStates.IDLE)

# M4 body-state API. duration_ticks > 0 makes the state timed (stumble, get-up, lunge).
func set_body_state(new_state: String, duration_ticks: int = 0) -> void:
	if not PlayerStates.ALL.has(new_state):
		push_error("TKL-04: Unknown player state " + new_state)
		return
	# M7 INJ-04/05: an injured player stays down (and an off-field one stays off) until a
	# substitution replaces him; set pieces and restarts must not stand him back up. While part of
	# a breakdown he may still be bound / grounded until it resolves.
	if off_field or (is_injured and PlayerStates.is_standing(new_state)):
		new_state = PlayerStates.INJURED_DOWN
	_change_state(new_state)
	state_timer_ticks = maxi(duration_ticks, 0)
	if not PlayerStates.can_move(new_state):
		velocity = Vector2.ZERO
		_input_direction = Vector2.ZERO
		_input_magnitude = 0.0
	_action_animation_ticks_remaining = 0
	_update_animation()

# Called once per fixed tick by MatchController so timed states are deterministic.
func advance_state_timer() -> void:
	state_ticks += 1
	if state_timer_ticks <= 0:
		return
	state_timer_ticks -= 1
	if state_timer_ticks == 0 and (state == PlayerStates.STUMBLING or state == PlayerStates.GETTING_UP):
		set_body_state(PlayerStates.IDLE)

func is_bound() -> bool:
	return PlayerStates.is_bound(state)

func is_down_or_bound() -> bool:
	return PlayerStates.is_grounded(state) or PlayerStates.is_bound(state) or state == PlayerStates.GETTING_UP or state == PlayerStates.INJURED_DOWN

func can_handle_ball() -> bool:
	return PlayerStates.can_handle_ball(state) and not is_injured

func can_tackle() -> bool:
	return PlayerStates.can_tackle(state) and not is_injured

func is_standing_unbound() -> bool:
	return PlayerStates.is_standing(state) and not is_injured

func position_m() -> Vector2:
	return PitchModel.px_to_m(global_position)

func drain_stamina(amount: float) -> void:
	current_stamina = clampf(current_stamina - amount, 0.0, 100.0)

func play_action_animation(animation_base: String, seconds: float) -> void:
	if _sprite == null or animation_frames == null:
		return
	var animation_name: String = animation_base + "_" + PlayerSpriteFactory.DIRECTIONS[facing]
	if not animation_frames.has_animation(animation_name):
		push_error("ART-06: Missing animation " + animation_name)
		return
	_action_animation_ticks_remaining = SimTicks.from_seconds(seconds)
	_sprite.speed_scale = 1.0
	_sprite.play(animation_name)

# INJ-03: a Minor Knock (stays on, slower, more tired for MINOR_KNOCK_S).
func apply_minor_knock() -> void:
	minor_knock_ticks = SimTicks.from_seconds(MatchConstants.MINOR_KNOCK_S)
	drain_stamina(MatchConstants.MINOR_KNOCK_STAMINA_COST)

# INJ-04: a Match Injury; the player goes down and is out of play until substituted.
func injure_down() -> void:
	is_injured = true
	set_move_command(Vector2.ZERO, 0.0)
	set_body_state(PlayerStates.INJURED_DOWN)

# SUB-03: a reserve takes this player's position slot (the node, its kit and its place in the
# team), with its own ratings, look, name and starting stamina.
func apply_definition(definition: PlayerDefinition, starting_stamina: float) -> void:
	var number: int = player_definition.position_number
	player_definition = definition
	player_definition.position_number = number
	current_stamina = starting_stamina
	is_injured = false
	off_field = false
	visible = true
	minor_knock_ticks = 0
	velocity = Vector2.ZERO
	set_move_command(Vector2.ZERO, 0.0)
	set_body_state(PlayerStates.IDLE)
	if _sprite != null:
		_sprite.material = PlayerSpriteFactory.create_material(player_definition, shirt_primary, shirt_secondary)
	if _name_label != null:
		_name_label.text = "%02d %s" % [player_definition.position_number, player_definition.player_name]

# INJ-05: an injured player with no reserve left leaves the pitch; the team plays one short.
func send_off_field(position_m: Vector2) -> void:
	off_field = true
	is_injured = true
	set_body_state(PlayerStates.INJURED_DOWN)
	global_position = PitchModel.meters_to_px(position_m)
	visible = false

func _change_state(new_state: String) -> void:
	if state != new_state:
		state_ticks = 0
	state = new_state

func passing_candidate_data() -> Dictionary:
	return {
		"id": name,
		"team_side": team_side,
		"position_px": global_position,
		"grounded": not can_handle_ball(),
		"injured": is_injured,
		"agility": player_definition.agility,
		"speed": player_definition.speed,
		"velocity_px_s": velocity,
		"player": self
	}

func set_debug_hitbox(visible: bool) -> void:
	show_hitbox = visible
	# Draw the debug box over the sprite so the shoulders-to-knees extent is visible.
	if _sprite != null:
		_sprite.show_behind_parent = visible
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
	if _name_label != null:
		_name_label.visible = name_label_shown()

func name_label_shown() -> bool:
	return show_all_names or controlled or state == PlayerStates.CARRYING

func _physics_process(delta: float) -> void:
	var update_start_usec: int = Time.get_ticks_usec()
	if player_definition == null:
		push_error("PLY-05: RugbyPlayer requires a player definition")
		set_physics_process(false)
		return
	if not PlayerStates.can_move(state):
		if state == PlayerStates.TACKLING:
			# TKL-01: the lunge velocity is set by TackleSystem.
			global_position += velocity * delta
		else:
			velocity = Vector2.ZERO
		_tick_action_animation()
		last_update_usec = Time.get_ticks_usec() - update_start_usec
		return
	# FRM-03 (playtest 2026-12-29): a player standing on his set-piece mark is not pushed off it
	# by teammates, so lineout lines stay straight.
	var separation_direction: Vector2 = Vector2.ZERO if holding_mark else _separation_direction()
	# TKL-03: a stumbling tackler ignores input until TACKLER_STUMBLE_S expires.
	var input_scale: float = 0.0 if state == PlayerStates.STUMBLING else 1.0
	var steering: Vector2 = _input_direction * _input_magnitude * input_scale + separation_direction * MatchConstants.PLAYER_SEPARATION_STEER
	var steering_magnitude: float = minf(steering.length(), 1.0)
	var attributes: Dictionary = player_definition.attributes()
	if minor_knock_ticks > 0:
		# INJ-03: a Minor Knock slows the player and drains stamina faster for MINOR_KNOCK_S.
		minor_knock_ticks -= 1
		attributes["speed"] = float(attributes["speed"]) * MatchConstants.MINOR_KNOCK_SPEED_FACTOR
	var result: Dictionary = MovementModel.simulate_step(
		velocity,
		steering.normalized() if steering_magnitude > 0.0 else Vector2.ZERO,
		steering_magnitude,
		attributes,
		current_stamina,
		delta
	)
	velocity = result["velocity"]
	var new_stamina: float = result["stamina"]
	if minor_knock_ticks > 0 and new_stamina < current_stamina:
		new_stamina = current_stamina - (current_stamina - new_stamina) * MatchConstants.MINOR_KNOCK_DRAIN_FACTOR
	current_stamina = clampf(new_stamina, 0.0, 100.0)
	global_position += velocity * delta
	var meters_position: Vector2 = PitchModel.px_to_m(global_position)
	global_position = PitchModel.meters_to_px(PitchModel.clamp_to_pitch(meters_position, 0.0))
	if face_point_m != null and velocity.length() <= MatchConstants.PLAYER_IDLE_SPEED_THRESHOLD_PX_S:
		var look_px: Vector2 = PitchModel.meters_to_px(face_point_m) - global_position
		facing = FacingModel.quantize(look_px, facing) if look_px.length_squared() > 1.0 else facing
	elif velocity.length_squared() > 0.01:
		facing = FacingModel.quantize(velocity, facing)
	else:
		facing = FacingModel.idle_facing(attack_dir)
	face_point_m = null
	if PlayerStates.is_locomotion(state):
		_change_state(
			STATE_RUNNING
			if velocity.length() > MatchConstants.PLAYER_IDLE_SPEED_THRESHOLD_PX_S
			else STATE_IDLE
		)
	_tick_action_animation()
	if show_hitbox:
		queue_redraw()
	last_update_usec = Time.get_ticks_usec() - update_start_usec

func _tick_action_animation() -> void:
	if _action_animation_ticks_remaining > 0:
		_action_animation_ticks_remaining -= 1
		if _action_animation_ticks_remaining == 0:
			_update_animation()
	else:
		_update_animation()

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
		draw_rect(
			PlayerScaleModel.hitbox_rect_px(PlayerScaleModel.active_body_height_px),
			Color(1.0, 0.2, 0.1, 0.8),
			false,
			MatchConstants.PITCH_ART_PX * 0.66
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
	_name_label.size = Vector2(MatchConstants.PLAYER_NAME_LABEL_WIDTH_PX, 32.0)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", MatchConstants.PLAYER_NAME_FONT_SIZE)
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
	_hitbox_shape = RectangleShape2D.new()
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
		-MatchConstants.PLAYER_NAME_LABEL_WIDTH_PX * 0.5,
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
	var hitbox: Rect2 = PlayerScaleModel.hitbox_rect_px(body_height)
	_hitbox_shape.size = hitbox.size
	_hitbox_node.position = hitbox.get_center()
	_applied_body_height_px = body_height
	queue_redraw()

func _separation_direction() -> Vector2:
	# Players push apart only while their shoulders-to-knees boxes overlap.
	var total: Vector2 = Vector2.ZERO
	var hitbox: Rect2 = PlayerScaleModel.hitbox_rect_px(PlayerScaleModel.active_body_height_px)
	var own_box: Rect2 = Rect2(global_position + hitbox.position, hitbox.size)
	for node: Node in get_tree().get_nodes_in_group("rugby_players"):
		if node == self or not node is RugbyPlayer:
			continue
		# M4: grounded and ruck-bound players do not block movement, and opponents do not
		# separate (contact between a carrier and a tackler must be possible; TKL-01).
		var other: RugbyPlayer = node as RugbyPlayer
		if other.is_grounded or other.is_bound() or other.team_side != team_side:
			continue
		var other_box: Rect2 = Rect2(other.global_position + hitbox.position, hitbox.size)
		var overlap: Rect2 = own_box.intersection(other_box)
		if overlap.size.x <= 0.0 or overlap.size.y <= 0.0:
			continue
		var offset: Vector2 = global_position - other.global_position
		if offset.is_zero_approx():
			offset = Vector2.RIGHT if str(name) > str(other.name) else Vector2.LEFT
		total += offset.normalized() * (overlap.get_area() / hitbox.get_area())
	if total.is_zero_approx():
		return Vector2.ZERO
	return total.normalized()

func _update_animation() -> void:
	if _sprite == null or animation_frames == null:
		return
	var suffix: String = PlayerSpriteFactory.DIRECTIONS[facing]
	var state_animation: String = PlayerSpriteFactory.state_animation(state)
	if not state_animation.is_empty():
		_sprite.speed_scale = 1.0
		var state_name: String = state_animation + "_" + suffix
		if _sprite.animation != state_name and animation_frames.has_animation(state_name):
			_sprite.play(state_name)
		return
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
