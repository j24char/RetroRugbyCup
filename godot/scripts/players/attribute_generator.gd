class_name AttributeGenerator
extends RefCounted

const ATTRIBUTE_NAMES: Array[String] = [
	"speed", "agility", "strength", "tackling", "passing", "kicking", "stamina"
]

static func generate(rating: int, position: int, rng: RandomNumberGenerator) -> Dictionary:
	if rating < 1 or rating > 100 or position < 1 or position > 15 or rng == null:
		push_error("ATT-01: Attribute generation inputs are invalid")
		return {}
	var bias: Dictionary = position_bias(position)
	var generated: Dictionary = {}
	for attribute: String in ATTRIBUTE_NAMES:
		var variance: int = rng.randi_range(
			-MatchConstants.PLAYER_ATTRIBUTE_VARIANCE,
			MatchConstants.PLAYER_ATTRIBUTE_VARIANCE
		)
		generated[attribute] = clampi(rating + int(bias[attribute]) + variance, 1, 100)
	return generated

static func position_bias(position: int) -> Dictionary:
	var bias: Dictionary = {
		"speed": 0, "agility": 0, "strength": 0, "tackling": 0,
		"passing": 0, "kicking": 0, "stamina": 0
	}
	if position >= 1 and position <= 3:
		bias["strength"] = 12
		bias["tackling"] = 8
	elif position == 4 or position == 5:
		bias["strength"] = 15
		bias["tackling"] = 10
	elif position == 6 or position == 7:
		bias["strength"] = 8
		bias["tackling"] = 12
	elif position == 8:
		bias["strength"] = 10
		bias["tackling"] = 8
	elif position == 9:
		bias["passing"] = 16
	elif position == 10:
		bias["passing"] = 15
		bias["kicking"] = 15
	elif position == 11 or position == 14:
		bias["speed"] = 18
	elif position == 12 or position == 13:
		bias["agility"] = 10
		bias["strength"] = 6
		bias["tackling"] = 8
	elif position == 15:
		bias["speed"] = 6
		bias["kicking"] = 12
	return bias

static func generate_squad(rating: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for position: int in range(1, 16):
		result.append(generate(rating, position, rng))
	return result
