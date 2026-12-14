class_name DevSupportBehavior
extends RefCounted

# DEV-04 only; M7 replaces this scripted support with match AI.
func configure_formation(controller: MatchController) -> void:
	var carrier: RugbyPlayer = controller.controlled_player
	if carrier == null:
		return
	var origin_m: Vector2 = Vector2(MatchConstants.HALFWAY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M)
	carrier.global_position = PitchModel.meters_to_px(origin_m)
	for player: RugbyPlayer in controller.players:
		player.velocity = Vector2.ZERO
		player.is_injured = false
		player.off_field = false
		player.set_body_state(PlayerStates.IDLE)
		if player == carrier:
			continue
		if player.team_side == carrier.team_side:
			var teammate_index: int = _team_index(controller, player)
			if teammate_index < MatchConstants.PASS_TEST_SUPPORT_OFFSETS_M.size():
				var offset_m: Vector2 = MatchConstants.PASS_TEST_SUPPORT_OFFSETS_M[teammate_index]
				offset_m.x *= float(carrier.attack_dir)
				player.global_position = PitchModel.meters_to_px(origin_m + offset_m)
		else:
			var defender_index: int = _opponent_index(controller, player)
			if defender_index < MatchConstants.PASS_TEST_DEFENSE_OFFSETS_M.size():
				var offset_m: Vector2 = MatchConstants.PASS_TEST_DEFENSE_OFFSETS_M[defender_index]
				offset_m.x *= float(carrier.attack_dir)
				player.global_position = PitchModel.meters_to_px(origin_m + offset_m)
	controller.dev_give_ball_to(carrier)
	controller.dev_support_enabled = true
	controller.is_defending = false
	controller.set_camera_target_mode("ball")

func update(controller: MatchController) -> void:
	var carrier: RugbyPlayer = controller.controlled_player
	if carrier == null:
		return
	var team: Team = controller.home_team if carrier.team_side == "home" else controller.away_team
	for index: int in range(mini(
		MatchConstants.PASS_TEST_SUPPORT_OFFSETS_M.size(),
		team.players.size()
	)):
		var teammate: RugbyPlayer = team.players[index]
		if teammate == carrier:
			continue
		var offset_m: Vector2 = MatchConstants.PASS_TEST_SUPPORT_OFFSETS_M[index]
		offset_m.x *= float(carrier.attack_dir)
		var target_m: Vector2 = PitchModel.px_to_m(carrier.global_position) + offset_m
		var target_px: Vector2 = PitchModel.meters_to_px(target_m)
		var desired_velocity: Vector2 = carrier.velocity + (
			target_px - teammate.global_position
		) * MatchConstants.PASS_SUPPORT_STEER_GAIN
		var max_speed: float = (
			MatchConstants.PLAYER_BASE_SPEED_PX_S
			+ float(teammate.player_definition.speed) * MatchConstants.PLAYER_SPEED_ATTRIBUTE_SCALE
		) * MatchConstants.PASS_SUPPORT_MAX_SPEED_RATIO
		var magnitude: float = clampf(desired_velocity.length() / maxf(max_speed, 1.0), 0.0, 1.0)
		teammate.set_move_command(desired_velocity.normalized(), magnitude)

func _team_index(controller: MatchController, player: RugbyPlayer) -> int:
	var team: Team = controller.home_team if player.team_side == "home" else controller.away_team
	return team.players.find(player)

func _opponent_index(controller: MatchController, player: RugbyPlayer) -> int:
	return _team_index(controller, player)
