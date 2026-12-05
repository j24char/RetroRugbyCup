extends GutTest

const SAMPLE_MATCH_PATH: String = "res://data/dev/sample_match_config.json"
const NATIONS_PATH: String = "res://data/dev/nations.json"

func test_ply_05_sample_squads_parse_with_positions_and_reserves() -> void:
	var sample: Dictionary = _load_json(SAMPLE_MATCH_PATH)
	var match_definition: MatchDefinition = MatchDefinition.from_dictionary(sample)
	assert_not_null(match_definition)
	for team: TeamDefinition in [match_definition.home, match_definition.away]:
		assert_true(team.is_valid_squad())
		assert_eq(team.starters.size(), 15)
		assert_eq(team.bench.size(), 8)
		for position: int in range(1, 16):
			assert_eq(team.starters[position - 1].position_number, position)
			assert_true(team.starters[position - 1].player_name != "")
		assert_gte(team.starters[0].skin_tone, 0)
		assert_lte(team.starters[0].skin_tone, 5)
		assert_gte(team.starters[0].hair_style, 1)
		assert_lte(team.starters[0].hair_style, 8)
		assert_gte(team.starters[0].hair_color, 0)
		assert_lte(team.starters[0].hair_color, 7)
		assert_gte(team.starters[0].facial_hair, 0)
		assert_lte(team.starters[0].facial_hair, 3)
	assert_eq(match_definition.home.starters[0].skin_tone, 2)
	assert_eq(match_definition.home.starters[0].hair_color, 1)
	assert_eq(match_definition.home.starters[0].facial_hair, 0)
	assert_eq(match_definition.away.starters[0].skin_tone, 1)
	assert_eq(match_definition.away.starters[0].hair_color, 2)
	assert_eq(match_definition.away.starters[0].facial_hair, 1)

func test_att_01_attribute_generation_is_seeded_and_variance_is_bounded() -> void:
	var first_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var second_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	first_rng.seed = 914
	second_rng.seed = 914
	for position: int in range(1, 16):
		var first: Dictionary = AttributeGenerator.generate(50, position, first_rng)
		var second: Dictionary = AttributeGenerator.generate(50, position, second_rng)
		assert_eq(first, second)
		var biases: Dictionary = AttributeGenerator.position_bias(position)
		for attribute: String in AttributeGenerator.ATTRIBUTE_NAMES:
			assert_lte(abs(first[attribute] - 50 - int(biases[attribute])), MatchConstants.PLAYER_ATTRIBUTE_VARIANCE)

func test_att_01_position_biases_and_rated_team_means() -> void:
	assert_gt(AttributeGenerator.position_bias(1)["strength"], AttributeGenerator.position_bias(1)["speed"])
	assert_gt(AttributeGenerator.position_bias(9)["passing"], AttributeGenerator.position_bias(9)["strength"])
	assert_gt(AttributeGenerator.position_bias(10)["kicking"], AttributeGenerator.position_bias(10)["speed"])
	assert_gt(AttributeGenerator.position_bias(11)["speed"], AttributeGenerator.position_bias(11)["strength"])
	assert_gt(AttributeGenerator.position_bias(12)["agility"], AttributeGenerator.position_bias(12)["passing"])
	var high_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var low_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	high_rng.seed = 7
	low_rng.seed = 7
	assert_gt(_squad_mean(85, high_rng), _squad_mean(55, low_rng))
	var nation_ratings: Dictionary = _load_json(NATIONS_PATH)
	assert_eq(int(nation_ratings["NZ"]["rating"]), MatchConstants.DEV_SAMPLE_HOME_RATING)
	assert_eq(int(nation_ratings["AU"]["rating"]), MatchConstants.DEV_SAMPLE_AWAY_RATING)

func test_frm_06_loads_all_positions_and_mirrors_attack_left() -> void:
	var path: String = "res://data/formations/dev_static.json"
	var right: Dictionary = FormationLoader.load_positions(
		path, 1, MatchConstants.FORMATION_HOME_ANCHOR_M
	)
	var left: Dictionary = FormationLoader.load_positions(
		path, -1, MatchConstants.FORMATION_AWAY_ANCHOR_M
	)
	assert_eq(right.size(), 15)
	assert_eq(left.size(), 15)
	assert_eq(right[10].x, 36.5)
	assert_eq(left[10].x, 63.5)
	for position: int in range(1, 16):
		assert_gte(right[position].x, MatchConstants.LEFT_DEAD_BALL_LINE_M)
		assert_lte(right[position].x, MatchConstants.RIGHT_DEAD_BALL_LINE_M)
		assert_gte(left[position].y, MatchConstants.TOP_TOUCHLINE_M)
		assert_lte(left[position].y, MatchConstants.BOTTOM_TOUCHLINE_M)

func _squad_mean(rating: int, rng: RandomNumberGenerator) -> float:
	var total: float = 0.0
	for position: int in range(1, 16):
		var attributes: Dictionary = AttributeGenerator.generate(rating, position, rng)
		for attribute: String in AttributeGenerator.ATTRIBUTE_NAMES:
			total += float(attributes[attribute])
	return total / 105.0

func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	assert_not_null(file)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	assert_true(typeof(parsed) == TYPE_DICTIONARY)
	return parsed
