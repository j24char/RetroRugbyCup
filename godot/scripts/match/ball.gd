class_name Ball
extends Node2D

signal picked_up(player: RugbyPlayer)
signal released
signal landed
signal bounced
signal stopped
signal entered_touch(point: Vector2)
signal entered_in_goal(side: String)
signal went_dead
signal ball_spilled(direction: String, team: String)

var state: String = MatchConstants.BALL_STATE_LOOSE
var carrier: RugbyPlayer
var flight: BallFlight = BallFlight.new()
var height_m: float = 0.0
var _shadow: BallShadow
var _visible_in_world: bool = true
var _spin_phase: float = 0.0
# The ball only spins while it is travelling after a kick. Passes, lineout throws,
# spills, drops and a ball lying still on the ground never spin.
var spin_from_kick: bool = false
var _last_zone: String = PitchModel.ZONE_PLAY_AREA
var _dead_emitted: bool = false

func _ready() -> void:
	z_index = 0
	_shadow = BallShadow.new()
	_shadow.name = "BallShadow"
	_shadow.z_index = -1
	add_child(_shadow)

func carry_by(player: RugbyPlayer, emit_pickup: bool = true) -> void:
	spin_from_kick = false
	if player == null:
		push_error("CTL-02: A carried ball requires a player")
		return
	if is_instance_valid(carrier) and carrier != player:
		carrier.set_carrying_placeholder(false)
	carrier = player
	state = MatchConstants.BALL_STATE_CARRIED
	player.set_carrying_placeholder(true)
	update_carried_position()
	_visible_in_world = false
	_shadow.visible = false
	queue_redraw()
	if emit_pickup:
		picked_up.emit(player)

func update_carried_position() -> void:
	if carrier == null:
		return
	var body_scale: float = PlayerScaleModel.active_display_scale()
	var x_offset: float = (
		MatchConstants.BALL_CARRY_X_OFFSETS_ART_PX[carrier.facing] * body_scale
	)
	var y_offset: float = MatchConstants.BALL_CARRY_Y_OFFSET_ART_PX * body_scale
	global_position = carrier.global_position + Vector2(x_offset, y_offset)
	height_m = 0.0

func release_to(
	target_px: Vector2,
	apex_m: float,
	duration_s: float,
	hop_count: int = 1,
	hop_decay: float = 1.0,
	post_landing_bounces: int = MatchConstants.BALL_BOUNCE_COUNT,
	post_landing_height_decay: float = MatchConstants.BALL_BOUNCE_HEIGHT_DECAY,
	post_landing_speed_decay: float = MatchConstants.BALL_BOUNCE_SPEED_DECAY,
	roll_friction_px_s2: float = MatchConstants.BALL_ROLL_FRICTION_PX_S2
) -> bool:
	if state != MatchConstants.BALL_STATE_CARRIED or carrier == null:
		return false
	spin_from_kick = false
	var previous_carrier: RugbyPlayer = carrier
	var origin_px: Vector2 = previous_carrier.global_position
	previous_carrier.set_carrying_placeholder(false)
	carrier = null
	global_position = origin_px
	if not flight.start_flight(
		origin_px,
		target_px,
		apex_m,
		duration_s,
		hop_count,
		hop_decay,
		post_landing_bounces,
		post_landing_height_decay,
		post_landing_speed_decay,
		roll_friction_px_s2
	):
		state = MatchConstants.BALL_STATE_LOOSE
		_visible_in_world = true
		_shadow.visible = true
		return false
	state = MatchConstants.BALL_STATE_IN_FLIGHT
	_visible_in_world = true
	_shadow.visible = true
	released.emit()
	queue_redraw()
	return true

func release_from_ground(
	origin_px: Vector2,
	target_px: Vector2,
	apex_m: float,
	duration_s: float,
	hop_count: int = 1,
	hop_decay: float = 1.0,
	post_landing_bounces: int = MatchConstants.BALL_BOUNCE_COUNT,
	post_landing_height_decay: float = MatchConstants.BALL_BOUNCE_HEIGHT_DECAY,
	post_landing_speed_decay: float = MatchConstants.BALL_BOUNCE_SPEED_DECAY,
	roll_friction_px_s2: float = MatchConstants.BALL_ROLL_FRICTION_PX_S2
) -> bool:
	if state != MatchConstants.BALL_STATE_LOOSE:
		return false
	spin_from_kick = false
	global_position = origin_px
	if not flight.start_flight(
		origin_px,
		target_px,
		apex_m,
		duration_s,
		hop_count,
		hop_decay,
		post_landing_bounces,
		post_landing_height_decay,
		post_landing_speed_decay,
		roll_friction_px_s2
	):
		return false
	state = MatchConstants.BALL_STATE_IN_FLIGHT
	height_m = 0.0
	_visible_in_world = true
	_shadow.visible = true
	_dead_emitted = false
	released.emit()
	queue_redraw()
	return true

func begin_drop_bounce(position_px: Vector2, duration_s: float, height_m_value: float) -> bool:
	spin_from_kick = false
	if carrier != null:
		carrier.set_carrying_placeholder(false)
	carrier = null
	global_position = position_px
	var started: bool = flight.start_flight(
		position_px,
		position_px,
		height_m_value,
		duration_s,
		1,
		1.0,
		0,
		0.0,
		0.0,
		MatchConstants.BALL_GRUBBER_ROLL_FRICTION_PX_S2
	)
	if not started:
		return false
	state = MatchConstants.BALL_STATE_IN_FLIGHT
	height_m = 0.0
	_visible_in_world = true
	_shadow.visible = true
	_dead_emitted = false
	queue_redraw()
	return true

func drop_at(position_px: Vector2, velocity_px_s: Vector2) -> void:
	# KIK-04: a ball that touches the ground (a spilled catch, a bounce off a player) never
	# leaves faster than it arrived, less the bounce loss.
	var airborne: bool = flight.stage == BallFlight.Stage.FLIGHT or flight.stage == BallFlight.Stage.BOUNCING
	if carrier == null and airborne and state != MatchConstants.BALL_STATE_DEAD:
		var limit: float = flight.ground_speed_px_s() * MatchConstants.BALL_BOUNCE_SPEED_DECAY
		if velocity_px_s.length() > limit:
			velocity_px_s = velocity_px_s.normalized() * limit if limit > 0.0 else Vector2.ZERO
		velocity_px_s = BallFlight.clamp_ground_speed(velocity_px_s)
	spin_from_kick = false
	if carrier != null:
		carrier.set_carrying_placeholder(false)
	carrier = null
	global_position = position_px
	flight.start_rolling(position_px, velocity_px_s)
	state = MatchConstants.BALL_STATE_LOOSE
	height_m = 0.0
	_visible_in_world = true
	_shadow.visible = true
	queue_redraw()

# TKL-04: the ball is placed on the ground at the breakdown; it is not LOOSE, so it can
# only be taken by the recovery / turnover rules (never by the loose-ball auto-pickup).
func place_at_breakdown(position_px: Vector2) -> void:
	spin_from_kick = false
	if carrier != null:
		var previous_carrier: RugbyPlayer = carrier
		carrier = null
		previous_carrier.set_carrying_placeholder(false)
	global_position = position_px
	flight.start_rolling(position_px, Vector2.ZERO)
	state = MatchConstants.BALL_STATE_AT_BREAKDOWN
	height_m = 0.0
	_visible_in_world = true
	_shadow.visible = true
	_shadow.refresh()
	queue_redraw()

func advance(delta: float) -> void:
	if state == MatchConstants.BALL_STATE_CARRIED:
		update_carried_position()
		return
	if state == MatchConstants.BALL_STATE_AT_BREAKDOWN:
		return
	if state == MatchConstants.BALL_STATE_DEAD:
		return
	var events: Array[String] = flight.step(delta)
	global_position = flight.position_px
	height_m = flight.height_m
	if spin_from_kick and flight.stage == BallFlight.Stage.STOPPED:
		spin_from_kick = false
	if is_spinning():
		_spin_phase = fposmod(
			_spin_phase + MatchConstants.BALL_SPIN_FPS * TAU / MatchConstants.BALL_SPIN_FRAME_COUNT * delta,
			TAU
		)
	if state == MatchConstants.BALL_STATE_IN_FLIGHT and flight.stage != BallFlight.Stage.FLIGHT:
		state = MatchConstants.BALL_STATE_LOOSE
	for event: String in events:
		match event:
			"landed":
				landed.emit()
			"bounced":
				bounced.emit()
			"stopped":
				stopped.emit()
	_shadow.refresh()
	queue_redraw()

func mark_dead() -> void:
	spin_from_kick = false
	state = MatchConstants.BALL_STATE_DEAD
	height_m = 0.0
	_shadow.visible = false
	if not _dead_emitted:
		_dead_emitted = true
		went_dead.emit()

func mark_touch() -> void:
	entered_touch.emit(global_position)

func mark_in_goal(side: String) -> void:
	entered_in_goal.emit(side)

func set_zone(zone: String) -> void:
	_last_zone = zone

func reset_for_match(position_px: Vector2) -> void:
	spin_from_kick = false
	if is_instance_valid(carrier):
		carrier.set_carrying_placeholder(false)
	carrier = null
	state = MatchConstants.BALL_STATE_LOOSE
	global_position = position_px
	flight.start_rolling(position_px, Vector2.ZERO)
	height_m = 0.0
	_visible_in_world = true
	_dead_emitted = false
	_last_zone = PitchModel.ZONE_PLAY_AREA
	_shadow.visible = true
	queue_redraw()

func previous_zone() -> String:
	return _last_zone

func is_low_enough_for_pickup() -> bool:
	return height_m <= MatchConstants.BALL_PICKUP_MAX_HEIGHT_M

# Marks the current flight as a kick, so the ball spins until it comes to rest.
func mark_kicked() -> void:
	if state == MatchConstants.BALL_STATE_IN_FLIGHT:
		spin_from_kick = true

func is_spinning() -> bool:
	return spin_from_kick and flight.stage != BallFlight.Stage.STOPPED

func spin_phase() -> float:
	return _spin_phase

func is_visible_in_world() -> bool:
	return _visible_in_world

func _draw() -> void:
	if not _visible_in_world or state == MatchConstants.BALL_STATE_DEAD:
		return
	var apex_fraction: float = 0.0
	if flight.apex_height_m > 0.0:
		apex_fraction = clampf(height_m / flight.apex_height_m, 0.0, 1.0)
	var scale_factor: float = 1.0 + MatchConstants.BALL_APEX_SCALE_BONUS * apex_fraction
	var center: Vector2 = Vector2(0.0, -height_m * MatchConstants.PX_PER_METER_Z)
	# ART-06: the loose / kicked ball is drawn in the same chunky art pixels as the ball the
	# carriers hold in their sprites (one art pixel = the player display scale), with the same
	# outline and ball palette, so it does not look sharper once it leaves the player's hands.
	var art_px: float = PlayerScaleModel.active_display_scale()
	for cell: Dictionary in pixel_ball_cells(scale_factor, _spin_phase):
		var position_art: Vector2i = cell["cell"]
		draw_rect(
			Rect2(center + Vector2(position_art) * art_px, Vector2(art_px, art_px)),
			cell["color"]
		)

# The ball as art-pixel cells around its centre: {"cell": Vector2i, "color": Color}. A rotated
# ellipse (BALL_ART_SIZE, the carried ball's size including its outline) rasterised to whole
# art pixels: outline on the rim, highlight on the upper body, a shadow lace in the middle.
static func pixel_ball_cells(scale_factor: float, spin: float) -> Array[Dictionary]:
	var radii: Vector2 = Vector2(MatchConstants.BALL_ART_SIZE) * 0.5 * scale_factor
	var reach: int = ceili(maxf(radii.x, radii.y)) + 1
	var inside: Dictionary = {}
	# Cell (x, y) covers art pixel [x, x + 1) x [y, y + 1); its centre is tested, so an even
	# 8 x 6 ball is symmetric about the ball's centre.
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var local: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5).rotated(-spin)
			if pow(local.x / radii.x, 2.0) + pow(local.y / radii.y, 2.0) <= 1.0:
				inside[Vector2i(x, y)] = local
	var cells: Array[Dictionary] = []
	for cell: Vector2i in inside:
		var local: Vector2 = inside[cell]
		var color: Color = MatchConstants.BALL_ART_BASE
		var rim: bool = false
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not inside.has(cell + step):
				rim = true
		if rim:
			color = MatchConstants.BALL_ART_OUTLINE
		elif local.y < -radii.y * 0.3 and local.x < radii.x * 0.4:
			color = MatchConstants.BALL_ART_HIGHLIGHT
		elif local.x >= 0.0 and local.x < 1.0 and local.y >= 0.0 and local.y < 1.0:
			color = MatchConstants.BALL_ART_SHADOW
		cells.append({"cell": cell, "color": color})
	return cells
