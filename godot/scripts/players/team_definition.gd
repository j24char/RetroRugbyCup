class_name TeamDefinition
extends RefCounted

var id: String
var team_name: String
var nation_code: String
var primary_color: Color
var secondary_color: Color
var primary_kicker_id: String
var starters: Array[PlayerDefinition] = []
var bench: Array[PlayerDefinition] = []

static func from_dictionary(data: Dictionary) -> TeamDefinition:
	if not _has_valid_team_fields(data):
		push_error("PLY-05: Invalid team definition")
		return null
	var team: TeamDefinition = TeamDefinition.new()
	team.id = data["id"]
	team.team_name = data["name"]
	team.nation_code = data["nationCode"]
	team.primary_color = Color.from_string(data["primaryColor"], Color.TRANSPARENT)
	team.secondary_color = Color.from_string(data["secondaryColor"], Color.TRANSPARENT)
	team.primary_kicker_id = data["primaryKickerId"]
	for index: int in range(data["starters"].size()):
		var starter: PlayerDefinition = PlayerDefinition.from_dictionary(data["starters"][index], index + 1)
		if starter == null:
			return null
		team.starters.append(starter)
	for reserve_data: Variant in data["bench"]:
		if typeof(reserve_data) != TYPE_DICTIONARY:
			push_error("PLY-05: Invalid reserve player")
			return null
		var reserve: PlayerDefinition = PlayerDefinition.from_dictionary(reserve_data)
		if reserve == null:
			return null
		team.bench.append(reserve)
	return team

static func _has_valid_team_fields(data: Dictionary) -> bool:
	var required: Array[String] = [
		"id", "name", "nationCode", "primaryColor", "secondaryColor",
		"starters", "bench", "primaryKickerId"
	]
	for field: String in required:
		if not data.has(field):
			return false
	if typeof(data["id"]) != TYPE_STRING or typeof(data["name"]) != TYPE_STRING:
		return false
	if typeof(data["nationCode"]) != TYPE_STRING or typeof(data["primaryKickerId"]) != TYPE_STRING:
		return false
	if typeof(data["primaryColor"]) != TYPE_STRING or typeof(data["secondaryColor"]) != TYPE_STRING:
		return false
	if data["primaryColor"].is_empty() or data["secondaryColor"].is_empty():
		return false
	if typeof(data["starters"]) != TYPE_ARRAY or data["starters"].size() != 15:
		return false
	if typeof(data["bench"]) != TYPE_ARRAY or data["bench"].size() != 8:
		return false
	for index: int in range(data["starters"].size()):
		if typeof(data["starters"][index]) != TYPE_DICTIONARY:
			return false
	return true

func is_valid_squad() -> bool:
	if starters.size() != 15 or bench.size() != 8:
		return false
	for index: int in range(starters.size()):
		if starters[index].position_number != index + 1:
			return false
	return true
