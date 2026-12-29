extends GutTest

# Playtest 2026-12-22: shirts kept the template navy because the material set
# "shirt_primary_base" while the shader's uniform was named "shirt_primary". Every parameter the
# factory sets must exist in the shader, and the shirt base slots must take the team colours.

func _player() -> PlayerDefinition:
	var player: PlayerDefinition = PlayerDefinition.new()
	player.skin_tone = 1
	player.hair_color = 2
	player.hair_style = 1
	player.facial_hair = 0
	return player

func _uniform_names() -> Array[String]:
	var names: Array[String] = []
	for uniform: Dictionary in PlayerSpriteFactory.PLAYER_SHADER.get_shader_uniform_list():
		names.append(str(uniform["name"]))
	return names

func test_every_kit_parameter_is_a_shader_uniform() -> void:
	var names: Array[String] = _uniform_names()
	for prefix: String in ["skin", "hair", "facial_hair", "shirt_primary", "shirt_secondary", "shorts"]:
		for suffix: String in ["_shadow", "_base", "_highlight"]:
			assert_has(names, prefix + suffix, "the shader reads " + prefix + suffix)

func test_shirt_base_slots_take_the_team_colours() -> void:
	var red: Color = Color("#D52B1E")
	var white: Color = Color("#FFFFFF")
	var material: ShaderMaterial = PlayerSpriteFactory.create_material(_player(), red, white)
	var primary_ramp: Array[Color] = PlayerSpriteFactory.color_ramp(red)
	var secondary_ramp: Array[Color] = PlayerSpriteFactory.color_ramp(white)
	assert_eq(material.get_shader_parameter("shirt_primary_base"), primary_ramp[1])
	assert_eq(material.get_shader_parameter("shirt_secondary_base"), secondary_ramp[1])

# Playtest 2026-12-29: shorts are the secondary colour (they were a darker primary).
func test_shorts_take_the_secondary_colour() -> void:
	var red: Color = Color("#D52B1E")
	var white: Color = Color("#FFFFFF")
	var material: ShaderMaterial = PlayerSpriteFactory.create_material(_player(), red, white)
	var secondary_ramp: Array[Color] = PlayerSpriteFactory.color_ramp(white)
	assert_eq(material.get_shader_parameter("shorts_base"), secondary_ramp[1])
	assert_eq(material.get_shader_parameter("shorts_shadow"), secondary_ramp[0])
	var referee: ShaderMaterial = PlayerSpriteFactory.create_material(
		_player(), MatchConstants.REFEREE_KIT_PRIMARY, MatchConstants.REFEREE_KIT_SECONDARY, MatchConstants.REFEREE_KIT_PRIMARY
	)
	assert_eq(referee.get_shader_parameter("shorts_base"), PlayerSpriteFactory.color_ramp(MatchConstants.REFEREE_KIT_PRIMARY)[1], "the referee keeps dark shorts")
