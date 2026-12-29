class_name SquadManager
extends RefCounted

# M7 substitutions and fatigue bookkeeping (PRD 7.15 SUB-01..03, 7.16 FAT-01..05).
#  - Up to MAX_SUBS substitutions per team from the 8 reserves; a substitute takes the slot
#    (node, kit, position number) of the player replaced; a replaced player cannot return.
#  - Minutes on the pitch are counted while the match clock runs and credited as rugby
#    minutes (an 80-minute match); stamina at the end gives fatigueEnd = 100 - stamina.
#  - MatchResult.squadUpdates covers every player in both squads (FAT-04); reserves who did
#    not play end with fatigue 0 (FAT-02).

var controller: MatchController
var world_cup: bool = false
var subs_used: Dictionary = {"home": 0, "away": 0}
var bench: Dictionary = {"home": [], "away": []}
var replaced_ids: Dictionary = {"home": [], "away": []}
var clock_ticks_on_field: Dictionary = {}
var stamina_at_exit: Dictionary = {}
var history: Array[Dictionary] = []

func configure(match_controller: MatchController) -> void:
	controller = match_controller

func team_definition(team: String) -> TeamDefinition:
	if controller.match_definition == null:
		return null
	return controller.match_definition.home if team == "home" else controller.match_definition.away

func team_players(team: String) -> Array[RugbyPlayer]:
	return (controller.home_team if team == "home" else controller.away_team).players

# FAT-02 / FAT-03: World Cup matches start from carried-over fatigue; exhibitions at full stamina.
func starting_stamina(definition: PlayerDefinition) -> float:
	return MovementModel.initial_stamina(float(definition.fatigue)) if world_cup else 100.0

# A new match: the starting XV back in their slots, a full bench, nobody substituted.
func start(world_cup_mode: bool) -> void:
	world_cup = world_cup_mode
	subs_used = {"home": 0, "away": 0}
	replaced_ids = {"home": [], "away": []}
	clock_ticks_on_field.clear()
	stamina_at_exit.clear()
	history.clear()
	for team: String in ["home", "away"]:
		var definition: TeamDefinition = team_definition(team)
		if definition == null:
			continue
		# SQD-02: a reserve still injured from an earlier World Cup match cannot come on.
		bench[team] = definition.bench.filter(func(reserve: PlayerDefinition) -> bool: return reserve.injured_matches_remaining <= 0)
		for player: RugbyPlayer in team_players(team):
			var number: int = slot_of(player)
			var starter: PlayerDefinition = definition.starters[number - 1]
			starter.position_number = number
			player.apply_definition(starter, starting_stamina(starter))

# The node's original shirt slot ("home_09" -> 9); numbers can be swapped by send_off_short.
static func slot_of(player: RugbyPlayer) -> int:
	return int(str(player.name).get_slice("_", 1))

func available_reserves(team: String) -> Array:
	return bench[team]

func can_substitute(team: String) -> bool:
	return int(subs_used[team]) < MatchConstants.MAX_SUBS and not (bench[team] as Array).is_empty()

# SUB-01..03. Returns false if the swap is not allowed.
func substitute(player: RugbyPlayer, reserve: PlayerDefinition, reason: String = "tactical") -> bool:
	var team: String = player.team_side
	if not can_substitute(team) or not (bench[team] as Array).has(reserve):
		return false
	var outgoing: PlayerDefinition = player.player_definition
	stamina_at_exit[outgoing.id] = player.current_stamina
	(replaced_ids[team] as Array).append(outgoing.id)
	(bench[team] as Array).erase(reserve)
	subs_used[team] = int(subs_used[team]) + 1
	player.apply_definition(reserve, starting_stamina(reserve))
	history.append({"team": team, "slot": outgoing.position_number, "off": outgoing.id, "on": reserve.id, "reason": reason, "tick": controller.simulation_tick})
	return true

# CPU choice of reserve: the best overall rating left on the bench.
static func best_reserve(reserves: Array) -> PlayerDefinition:
	var best: PlayerDefinition
	var best_score: float = -INF
	for reserve: PlayerDefinition in reserves:
		var score: float = float(reserve.speed + reserve.agility + reserve.strength + reserve.tackling + reserve.passing + reserve.kicking + reserve.stamina)
		if score > best_score:
			best_score = score
			best = reserve
	return best

# INJ-05: no reserve left. The injured player leaves and the team plays one short. If he held a
# key role (front five, 9, 10...) the nearest spare outside back takes over that number so set
# pieces stay complete; the empty slot is always a wing or centre where possible.
const SPARE_NUMBERS: Array[int] = [14, 11, 13, 12, 15]

func send_off_short(player: RugbyPlayer) -> void:
	var team: String = player.team_side
	var number: int = player.player_definition.position_number
	if not SPARE_NUMBERS.has(number) or number == 15:
		for spare_number: int in SPARE_NUMBERS:
			var spare: RugbyPlayer = _on_field(team, spare_number)
			if spare == null or spare == player or spare.is_injured:
				continue
			spare.player_definition.position_number = number
			player.player_definition.position_number = spare_number
			break
	stamina_at_exit[player.player_definition.id] = player.current_stamina
	var at: Vector2 = player.position_m()
	player.send_off_field(Vector2(at.x, MatchConstants.OFF_FIELD_Y_M))
	history.append({"team": team, "slot": number, "off": player.player_definition.id, "on": "", "reason": "injury_no_reserve", "tick": controller.simulation_tick})

func _on_field(team: String, number: int) -> RugbyPlayer:
	for player: RugbyPlayer in team_players(team):
		if not player.off_field and player.player_definition.position_number == number:
			return player
	return null

func on_field_count(team: String) -> int:
	var count: int = 0
	for player: RugbyPlayer in team_players(team):
		if not player.off_field:
			count += 1
	return count

# INJ-04 (CPU side, or a user whose menu is closed with an injured player still on): replace each
# injured player with the best reserve, or play short when none is left.
func replace_injured(team: String, injured: Array) -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	for player: RugbyPlayer in injured:
		if not is_instance_valid(player) or player.off_field or not player.is_injured:
			continue
		var outgoing: String = player.player_definition.id
		if can_substitute(team):
			var reserve: PlayerDefinition = best_reserve(bench[team])
			substitute(player, reserve, "injury")
			done.append({"off": outgoing, "on": reserve.id})
		else:
			send_off_short(player)
			done.append({"off": outgoing, "on": ""})
	return done

# CPU tactical substitutions at a stoppage: tired players (stamina < CPU_SUB_STAMINA) come off.
func cpu_tactical_subs(team: String) -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	for player: RugbyPlayer in team_players(team):
		if player.off_field or player.is_injured or player.current_stamina >= MatchConstants.CPU_SUB_STAMINA:
			continue
		# Keep reserves back for injuries; one tactical change per team per stoppage.
		if not can_substitute(team) or int(subs_used[team]) >= MatchConstants.MAX_SUBS - MatchConstants.CPU_INJURY_RESERVES or not done.is_empty():
			break
		var outgoing: String = player.player_definition.id
		var reserve: PlayerDefinition = best_reserve(bench[team])
		substitute(player, reserve, "tactical")
		done.append({"off": outgoing, "on": reserve.id})
	return done

# Per tick while the match clock runs: minutes for everyone on the pitch.
func tick() -> void:
	for player: RugbyPlayer in controller.players:
		if player.off_field:
			continue
		var identifier: String = player.player_definition.id
		clock_ticks_on_field[identifier] = int(clock_ticks_on_field.get(identifier, 0)) + 1

# FAT-02 / FAT-04 / INJ-06: MatchResult.squadUpdates keyed by player id.
func squad_updates(regulation_ticks: int, injury_matches: Dictionary) -> Dictionary:
	var updates: Dictionary = {}
	var final_stamina: Dictionary = stamina_at_exit.duplicate()
	for player: RugbyPlayer in controller.players:
		final_stamina[player.player_definition.id] = player.current_stamina
	for team: String in ["home", "away"]:
		var definition: TeamDefinition = team_definition(team)
		if definition == null:
			continue
		var everyone: Array[PlayerDefinition] = []
		everyone.append_array(definition.starters)
		everyone.append_array(definition.bench)
		for player_definition: PlayerDefinition in everyone:
			var identifier: String = player_definition.id
			var ticks: int = int(clock_ticks_on_field.get(identifier, 0))
			var played: bool = ticks > 0 or final_stamina.has(identifier) and not (bench[team] as Array).has(player_definition)
			var stamina_end: float = float(final_stamina.get(identifier, 100.0))
			updates[identifier] = {
				"fatigueEnd": int(round(100.0 - stamina_end)) if played else 0,
				"newInjuryMatches": int(injury_matches.get(identifier, 0)),
				"minutes": snappedf(float(ticks) / float(maxi(regulation_ticks, 1)) * MatchConstants.FULL_MATCH_MINUTES, 0.1)
			}
	return updates

# FAT-02: fatigue carried into the next tournament match.
static func fatigue_next(fatigue_end: float) -> float:
	return fatigue_end * (1.0 - MatchConstants.REST_RECOVERY)
