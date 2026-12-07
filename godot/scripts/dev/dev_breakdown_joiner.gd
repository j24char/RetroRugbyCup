class_name DevBreakdownJoiner
extends RefCounted

# TEMPORARY (M4 dev only, replaced by real AI in M7): scripted breakdown joiners.
# Schedule entries: {"team": "attack"|"defense", "atS": float, "mode": "run"|"instant",
#                    "positionNumber": int (optional)}.
#  - "run": after atS the chosen player runs to BP and presses RUCK on entering the zone.
#  - "instant": at exactly atS the player is placed inside the zone and binds (tick-exact fixtures).

var schedule: Array[Dictionary] = []
var _assignments: Array[Dictionary] = []
var _start_tick: int = 0

func configure(entries: Array) -> void:
	schedule.clear()
	for entry: Variant in entries:
		if typeof(entry) == TYPE_DICTIONARY:
			schedule.append((entry as Dictionary).duplicate())
	_assignments.clear()

func reset() -> void:
	_assignments.clear()

func on_breakdown_started(flow: TackleBreakdownFlow, tick: int) -> void:
	_start_tick = tick
	_assignments.clear()
	var used: Array[RugbyPlayer] = []
	for entry: Dictionary in schedule:
		var team: String = flow.breakdown.attacking_team() if str(entry.get("team", "attack")) == "attack" else flow.breakdown.defending_team()
		var player: RugbyPlayer = _choose(flow, team, entry, used)
		if player == null:
			continue
		used.append(player)
		_assignments.append({
			"player": player,
			"due_tick": tick + SimTicks.from_seconds(float(entry.get("atS", MatchConstants.DEV_JOINER_DEFAULT_DELAY_S))),
			"mode": str(entry.get("mode", "run")),
			"joined": false
		})

func _choose(flow: TackleBreakdownFlow, team: String, entry: Dictionary, used: Array[RugbyPlayer]) -> RugbyPlayer:
	var wanted: int = int(entry.get("positionNumber", 0))
	var best: RugbyPlayer
	var best_distance: float = INF
	for player: RugbyPlayer in flow.team_players(team):
		if used.has(player) or player == flow.breakdown.recoverer or not player.is_standing_unbound():
			continue
		if player == flow.controller.controlled_player and wanted == 0:
			continue
		var number: int = player.player_definition.position_number
		if wanted > 0:
			if number == wanted:
				return player
			continue
		# The 9 never auto-joins the ruck (REC-01 design decision).
		if number == 9:
			continue
		var distance: float = player.position_m().distance_to(flow.breakdown.model.bp_m)
		if distance < best_distance:
			best_distance = distance
			best = player
	return best

func update(flow: TackleBreakdownFlow, tick: int) -> void:
	for assignment: Dictionary in _assignments:
		if bool(assignment["joined"]):
			continue
		var player: RugbyPlayer = assignment["player"]
		if tick < int(assignment["due_tick"]) or not player.is_standing_unbound():
			continue
		var bp_m: Vector2 = flow.breakdown.model.bp_m
		if str(assignment["mode"]) == "instant":
			var team_sign: float = -1.0 if player.team_side == flow.breakdown.attacking_team() else 1.0
			var offset: Vector2 = Vector2(team_sign * float(flow.breakdown.model.attack_dir), 0.0) * MatchConstants.BRK_BIND_SNAP_M
			var lateral: float = (float(_assignments.find(assignment) % 3) - 1.0) * 0.8
			player.global_position = PitchModel.meters_to_px(bp_m + offset + Vector2(0.0, lateral))
		if flow.breakdown.join(player):
			assignment["joined"] = true
			player.set_move_command(Vector2.ZERO, 0.0)
			continue
		var offset_px: Vector2 = PitchModel.meters_to_px(bp_m) - player.global_position
		player.set_move_command(offset_px.normalized(), MatchConstants.DEV_JOINER_SPEED_RATIO)
