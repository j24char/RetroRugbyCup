class_name Team
extends Node2D

var definition: TeamDefinition
var side: String
var attack_dir: int
var players: Array[RugbyPlayer] = []

func spawn(
	team_definition: TeamDefinition,
	team_side: String,
	direction: int,
	formation: Dictionary,
	entity_layer: Node2D,
	frames: SpriteFrames,
	primary_color: Color,
	secondary_color: Color
) -> void:
	if not team_definition.is_valid_squad() or formation.size() != 15:
		push_error("PLY-05/FRM-06: Cannot spawn an invalid team or formation")
		return
	definition = team_definition
	side = team_side
	attack_dir = 1 if direction >= 0 else -1
	for player_definition: PlayerDefinition in definition.starters:
		var player: RugbyPlayer = RugbyPlayer.new()
		player.name = "%s_%02d" % [side, player_definition.position_number]
		player.configure(
			player_definition,
			side,
			attack_dir,
			primary_color,
			secondary_color,
			frames
		)
		player.position = PitchModel.meters_to_px(formation[player_definition.position_number])
		entity_layer.add_child(player)
		players.append(player)
