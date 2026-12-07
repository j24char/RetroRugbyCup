class_name DevMatchAutopilot
extends RefCounted

# TEMPORARY (M5 soak and dev only; real AI replaces it in M7). Drives a match without user
# input so the restart flow can be exercised end to end:
#  - the nearest players of each team chase a loose ball (so kickoffs and kicks get gathered);
#  - the carrier runs at the opposition try line;
#  - after a seeded dwell it injects an event: a run-in try, a step into touch, an open-play kick,
#    a tackle, or a drop goal;
#  - it presses PICK UP for the user team after a short seeded wait.
# All randomness comes from its own seeded RNG, so a soak seed reproduces exactly.

const EVENTS: Array[String] = ["try", "touch", "kick", "tackle", "drop_goal"]

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var event_weights: Array[float] = [0.25, 0.2, 0.25, 0.25, 0.05]
var dwell_ticks: int = 0
var pickup_wait: int = 0
var injected: Dictionary = {}

func configure(seed_value: int, weights: Array[float] = []) -> void:
	rng.seed = seed_value
	if not weights.is_empty():
		event_weights = weights
	dwell_ticks = _roll_dwell()
	injected.clear()

func _roll_dwell() -> int:
	return rng.randi_range(SimTicks.from_seconds(0.5), SimTicks.from_seconds(3.0))

func _choose_event() -> String:
	var total: float = 0.0
	for weight: float in event_weights:
		total += weight
	var roll: float = rng.randf() * total
	for index: int in range(EVENTS.size()):
		roll -= event_weights[index]
		if roll <= 0.0:
			return EVENTS[index]
	return EVENTS[0]

func update(controller: MatchController) -> void:
	var machine: MatchStateMachine = controller.flow.state_machine
	if machine.state == MatchStateMachine.BREAKDOWN:
		if controller.flow.context_action() == TackleBreakdownFlow.ACTION_PICK_UP:
			pickup_wait -= 1
			if pickup_wait <= 0:
				controller.input_source.emit_button("context", true, controller.simulation_tick)
		else:
			pickup_wait = rng.randi_range(0, SimTicks.from_seconds(1.5))
		return
	if machine.state != MatchStateMachine.OPEN_PLAY:
		return
	var ball: Ball = controller.ball
	if ball.state == MatchConstants.BALL_STATE_CARRIED and ball.carrier != null:
		_drive_carrier(controller, ball.carrier)
	elif ball.state != MatchConstants.BALL_STATE_DEAD:
		_chase_ball(controller, ball.global_position)

func _chase_ball(controller: MatchController, target_px: Vector2) -> void:
	for side: String in ["home", "away"]:
		var team: Team = controller.home_team if side == "home" else controller.away_team
		var nearest: RugbyPlayer
		var nearest_distance: float = INF
		for player: RugbyPlayer in team.players:
			if not player.can_handle_ball():
				continue
			var distance: float = player.global_position.distance_to(target_px)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = player
		if nearest != null:
			nearest.set_move_command((target_px - nearest.global_position).normalized(), 1.0)

func _drive_carrier(controller: MatchController, carrier: RugbyPlayer) -> void:
	carrier.set_move_command(Vector2(float(carrier.attack_dir), 0.0), MatchConstants.DEV_CARRIER_RUN_MAGNITUDE)
	dwell_ticks -= 1
	if dwell_ticks > 0:
		return
	dwell_ticks = _roll_dwell()
	var event: String = _choose_event()
	injected[event] = int(injected.get(event, 0)) + 1
	var position_m: Vector2 = carrier.position_m()
	var dir: float = float(carrier.attack_dir)
	match event:
		"try":
			position_m.x = PitchModel.opp_try_line_x(Vector2(dir, 0.0)) - dir * 0.5
			carrier.global_position = PitchModel.meters_to_px(position_m)
		"touch":
			position_m.y = MatchConstants.TOP_TOUCHLINE_M if position_m.y < MatchConstants.GOAL_POST_CENTER_Y_M else MatchConstants.BOTTOM_TOUCHLINE_M
			carrier.global_position = PitchModel.meters_to_px(position_m)
		"kick":
			var depth: float = rng.randf_range(10.0, 45.0)
			var lateral: float = rng.randf_range(-25.0, 25.0)
			var kick_type: KickType.Value = [KickType.Value.GRUBBER, KickType.Value.CHIP, KickType.Value.TOUCH_FINDER][rng.randi_range(0, 2)]
			controller.request_kick(carrier, kick_type, position_m + Vector2(dir * depth, lateral), KickContext.Value.OPEN_PLAY)
		"tackle":
			var opponents: Team = controller.away_team if carrier.team_side == "home" else controller.home_team
			var tackler: RugbyPlayer = opponents.players[rng.randi_range(0, opponents.players.size() - 1)]
			if tackler.can_tackle():
				tackler.global_position = carrier.global_position + Vector2(dir * MatchConstants.PX_PER_METER_X * 0.8, 0.0)
				controller.flow.start_tackle(tackler, carrier, controller.simulation_tick)
		"drop_goal":
			var posts_x: float = PitchModel.opp_try_line_x(Vector2(dir, 0.0))
			carrier.global_position = PitchModel.meters_to_px(Vector2(posts_x - dir * 25.0, MatchConstants.GOAL_POST_CENTER_Y_M))
			var target: Vector2 = Vector2(posts_x + dir * 10.0, MatchConstants.GOAL_POST_CENTER_Y_M)
			controller.kick_drop_bounced = true
			controller.request_kick(carrier, KickType.Value.PLACE, target, KickContext.Value.DROP_GOAL)
			controller.kick_drop_bounced = false
