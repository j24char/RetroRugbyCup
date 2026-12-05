class_name DevChaseBehavior
extends RefCounted

func update(controller: MatchController, target_px: Vector2) -> void:
	for side: String in ["home", "away"]:
		var team: Team = controller.home_team if side == "home" else controller.away_team
		var ranked: Array[Dictionary] = []
		for player: RugbyPlayer in team.players:
			if player.is_grounded or player.is_injured:
				continue
			ranked.append({
				"player": player,
				"distance": PassingSystem.distance_m_between_px(player.global_position, target_px)
			})
		ranked.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
			return float(left["distance"]) < float(right["distance"])
		)
		for index: int in range(team.players.size()):
			var player: RugbyPlayer = team.players[index]
			var chase_index: int = -1
			for ranked_index: int in range(mini(
				MatchConstants.KICK_DEV_CHASE_PLAYER_COUNT,
				ranked.size()
			)):
				if ranked[ranked_index]["player"] == player:
					chase_index = ranked_index
					break
			if chase_index < 0:
				player.set_move_command(Vector2.ZERO, 0.0)
				continue
			var direction_px: Vector2 = target_px - player.global_position
			var speed_limit: float = (
				MatchConstants.PLAYER_BASE_SPEED_PX_S
				+ float(player.player_definition.speed)
				* MatchConstants.PLAYER_SPEED_ATTRIBUTE_SCALE
			) * MatchConstants.KICK_DEV_CHASE_SPEED_RATIO
			var magnitude: float = clampf(
				direction_px.length() / maxf(speed_limit, 1.0),
				0.0,
				1.0
			)
			player.set_move_command(direction_px.normalized(), magnitude)

func clear(controller: MatchController) -> void:
	for player: RugbyPlayer in controller.players:
		player.set_move_command(Vector2.ZERO, 0.0)
