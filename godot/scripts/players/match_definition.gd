class_name MatchDefinition
extends RefCounted

var seed: int
var user_side: String
var home: TeamDefinition
var away: TeamDefinition

static func from_dictionary(data: Dictionary) -> MatchDefinition:
	if not data.has("seed") or not _is_integer(data["seed"]):
		push_error("PLY-05: Match config has no integer seed")
		return null
	if not data.has("userSide") or typeof(data["userSide"]) != TYPE_STRING:
		push_error("PLY-05: Match config has no userSide")
		return null
	if data["userSide"] != "home" and data["userSide"] != "away":
		push_error("PLY-05: Match config userSide must be home or away")
		return null
	if not data.has("home") or not data.has("away"):
		push_error("PLY-05: Match config needs home and away teams")
		return null
	if typeof(data["home"]) != TYPE_DICTIONARY or typeof(data["away"]) != TYPE_DICTIONARY:
		push_error("PLY-05: Match config teams must be objects")
		return null
	var definition: MatchDefinition = MatchDefinition.new()
	definition.seed = int(data["seed"])
	definition.user_side = data["userSide"]
	definition.home = TeamDefinition.from_dictionary(data["home"])
	definition.away = TeamDefinition.from_dictionary(data["away"])
	if definition.home == null or definition.away == null:
		return null
	return definition

static func _is_integer(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	return typeof(value) == TYPE_FLOAT and is_equal_approx(float(value), roundf(float(value)))
