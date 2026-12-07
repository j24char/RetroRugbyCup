class_name Scoreboard
extends RefCounted

# PRD 7.2 scoring tallies and the MatchResult TeamResult shape (schema/bridge.schema.json).

const TYPE_TRY: String = "try"
const TYPE_CONVERSION: String = "conversion"
const TYPE_PENALTY_GOAL: String = "penalty_goal"
const TYPE_DROP_GOAL: String = "drop_goal"

var teams: Dictionary = {}
var shootout: Dictionary = {}
var events: Array[Dictionary] = []

func reset() -> void:
	teams = {"home": _empty(), "away": _empty()}
	shootout = {"home": [], "away": []}
	events.clear()

func _empty() -> Dictionary:
	return {"points": 0, "tries": 0, "conversions": 0, "penaltyGoals": 0, "dropGoals": 0}

static func points_for(score_type: String) -> int:
	match score_type:
		TYPE_TRY:
			return MatchConstants.POINTS_TRY
		TYPE_CONVERSION:
			return MatchConstants.POINTS_CONVERSION
		TYPE_PENALTY_GOAL:
			return MatchConstants.POINTS_PENALTY_GOAL
		TYPE_DROP_GOAL:
			return MatchConstants.POINTS_DROP_GOAL
	return 0

func add(team: String, score_type: String, tick: int) -> Dictionary:
	if teams.is_empty():
		reset()
	var record: Dictionary = teams[team]
	var points: int = points_for(score_type)
	record["points"] = int(record["points"]) + points
	match score_type:
		TYPE_TRY:
			record["tries"] = int(record["tries"]) + 1
		TYPE_CONVERSION:
			record["conversions"] = int(record["conversions"]) + 1
		TYPE_PENALTY_GOAL:
			record["penaltyGoals"] = int(record["penaltyGoals"]) + 1
		TYPE_DROP_GOAL:
			record["dropGoals"] = int(record["dropGoals"]) + 1
	var event: Dictionary = {
		"team": team, "type": score_type, "points": points,
		"home": int(teams["home"]["points"]), "away": int(teams["away"]["points"]), "tick": tick
	}
	events.append(event)
	return event

func points(team: String) -> int:
	if teams.is_empty():
		return 0
	return int(teams[team]["points"])

func is_level() -> bool:
	return points("home") == points("away")

func leader() -> String:
	if is_level():
		return "draw"
	return "home" if points("home") > points("away") else "away"

func team_result(team: String) -> Dictionary:
	if teams.is_empty():
		reset()
	return (teams[team] as Dictionary).duplicate()

# Shootout bookkeeping (MAT-04): 3 kicks each, then sudden death in pairs.
func record_shootout_kick(team: String, scored: bool) -> void:
	(shootout[team] as Array).append(scored)

func shootout_goals(team: String) -> int:
	return (shootout[team] as Array).count(true)

func shootout_winner() -> String:
	var home_kicks: int = (shootout["home"] as Array).size()
	var away_kicks: int = (shootout["away"] as Array).size()
	var home_goals: int = shootout_goals("home")
	var away_goals: int = shootout_goals("away")
	var regulation: int = MatchConstants.SHOOTOUT_KICKS_EACH
	if home_kicks <= regulation and away_kicks <= regulation:
		var home_left: int = regulation - home_kicks
		var away_left: int = regulation - away_kicks
		if home_goals > away_goals + away_left:
			return "home"
		if away_goals > home_goals + home_left:
			return "away"
		return ""
	if home_kicks == away_kicks and home_goals != away_goals:
		return "home" if home_goals > away_goals else "away"
	return ""
