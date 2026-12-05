class_name PlayerDefinition
extends RefCounted

var id: String
var player_name: String
var position_number: int
var speed: int
var agility: int
var strength: int
var tackling: int
var passing: int
var kicking: int
var stamina: int
var fatigue: int
var injured_matches_remaining: int
var skin_tone: int
var hair_style: int
var hair_color: int
var facial_hair: int

static func from_dictionary(data: Dictionary, squad_position: int = 0) -> PlayerDefinition:
	if not _has_valid_player_fields(data):
		push_error("PLY-05: Invalid player definition")
		return null
	var player: PlayerDefinition = PlayerDefinition.new()
	player.id = data["id"]
	player.player_name = data["name"]
	player.position_number = squad_position
	player.speed = int(data["speed"])
	player.agility = int(data["agility"])
	player.strength = int(data["strength"])
	player.tackling = int(data["tackling"])
	player.passing = int(data["passing"])
	player.kicking = int(data["kicking"])
	player.stamina = int(data["stamina"])
	player.fatigue = int(data["fatigue"])
	player.injured_matches_remaining = int(data["injuredMatchesRemaining"])
	player.skin_tone = int(data["skinTone"])
	player.hair_style = int(data["hairStyle"])
	player.hair_color = int(data["hairColor"])
	player.facial_hair = int(data["facialHair"])
	return player

static func _has_valid_player_fields(data: Dictionary) -> bool:
	var required: Array[String] = [
		"id", "name", "speed", "agility", "strength", "tackling", "passing",
		"kicking", "stamina", "fatigue", "injuredMatchesRemaining", "skinTone",
		"hairStyle", "hairColor", "facialHair"
	]
	for field: String in required:
		if not data.has(field):
			return false
	if typeof(data["id"]) != TYPE_STRING or typeof(data["name"]) != TYPE_STRING:
		return false
	var attributes: Array[String] = ["speed", "agility", "strength", "tackling", "passing", "kicking", "stamina"]
	for attribute: String in attributes:
		if not _is_integer(data[attribute]) or data[attribute] < 1 or data[attribute] > 100:
			return false
	if not _is_integer(data["fatigue"]) or data["fatigue"] < 0 or data["fatigue"] > 100:
		return false
	if not _is_integer(data["injuredMatchesRemaining"]) or data["injuredMatchesRemaining"] < 0:
		return false
	if not _is_integer(data["skinTone"]) or data["skinTone"] < 0 or data["skinTone"] > 5:
		return false
	if not _is_integer(data["hairStyle"]) or data["hairStyle"] < 1 or data["hairStyle"] > 8:
		return false
	if not _is_integer(data["hairColor"]) or data["hairColor"] < 0 or data["hairColor"] > 7:
		return false
	if not _is_integer(data["facialHair"]) or data["facialHair"] < 0 or data["facialHair"] > 3:
		return false
	return true

static func _is_integer(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	return typeof(value) == TYPE_FLOAT and is_equal_approx(float(value), roundf(float(value)))

func attributes() -> Dictionary:
	return {
		"speed": speed,
		"agility": agility,
		"strength": strength,
		"tackling": tackling,
		"passing": passing,
		"kicking": kicking,
		"stamina": stamina
	}
