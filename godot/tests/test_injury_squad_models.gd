extends GutTest

# M7 injuries, substitutions and fatigue (PRD 7.15 INJ-01..07 / SUB-01..03, 7.16 FAT-01..05):
# the pure rules, then the live pieces on a loaded match.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func test_inj_01_collision_qualifies_only_head_on_with_a_strength_gap() -> void:
	var at: Vector2 = Vector2(5.0, 0.0)
	var back: Vector2 = Vector2(-5.0, 0.0)
	assert_true(InjurySystem.qualifies(at, back, 60.0, 90.0), "head-on, 30 strength apart")
	assert_false(InjurySystem.qualifies(at, back, 70.0, 90.0), "strength gap under INJ_STRENGTH_DIFF")
	assert_false(InjurySystem.qualifies(at, Vector2(0.0, 5.0), 60.0, 90.0), "not head-on")
	assert_false(InjurySystem.qualifies(Vector2(0.5, 0.0), back, 60.0, 90.0), "one player barely moving")

func test_inj_02_outcome_split_55_30_15() -> void:
	assert_eq(InjurySystem.result_for_roll(0.0), InjurySystem.RESULT_NONE)
	assert_eq(InjurySystem.result_for_roll(0.5499), InjurySystem.RESULT_NONE)
	assert_eq(InjurySystem.result_for_roll(0.55), InjurySystem.RESULT_MINOR)
	assert_eq(InjurySystem.result_for_roll(0.8499), InjurySystem.RESULT_MINOR)
	assert_eq(InjurySystem.result_for_roll(0.85), InjurySystem.RESULT_MATCH)
	assert_eq(InjurySystem.result_for_roll(0.999), InjurySystem.RESULT_MATCH)
	var counts: Dictionary = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for _index: int in range(20000):
		var result: String = InjurySystem.result_for_roll(rng.randf())
		counts[result] = int(counts.get(result, 0)) + 1
	assert_almost_eq(float(counts[InjurySystem.RESULT_MATCH]) / 20000.0, 0.15, 0.01)
	assert_almost_eq(float(counts[InjurySystem.RESULT_MINOR]) / 20000.0, 0.30, 0.01)

func test_inj_06_severity_split_60_30_10() -> void:
	assert_eq(InjurySystem.severity_for_roll(0.0), 1)
	assert_eq(InjurySystem.severity_for_roll(0.59), 1)
	assert_eq(InjurySystem.severity_for_roll(0.6), 2)
	assert_eq(InjurySystem.severity_for_roll(0.89), 2)
	assert_eq(InjurySystem.severity_for_roll(0.9), 3)

func test_sub_cpu_picks_the_best_reserve() -> void:
	var weak: PlayerDefinition = PlayerDefinition.new()
	weak.speed = 50
	var strong: PlayerDefinition = PlayerDefinition.new()
	strong.speed = 90
	assert_eq(SquadManager.best_reserve([weak, strong]), strong)

func test_fat_02_carried_fatigue_recovers_between_matches() -> void:
	assert_almost_eq(SquadManager.fatigue_next(50.0), 50.0 * (1.0 - MatchConstants.REST_RECOVERY), 0.001)
	assert_almost_eq(MovementModel.initial_stamina(30.0), 70.0, 0.001)

func _loaded() -> MatchController:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	return controller

func test_inj_03_minor_knock_slows_and_tires() -> void:
	var controller: MatchController = await _loaded()
	var player: RugbyPlayer = controller.home_team.players[11]
	player.current_stamina = 100.0
	player.apply_minor_knock()
	assert_eq(player.minor_knock_ticks, SimTicks.from_seconds(MatchConstants.MINOR_KNOCK_S))
	assert_almost_eq(player.current_stamina, 100.0 - MatchConstants.MINOR_KNOCK_STAMINA_COST, 0.001)

func test_inj_04_injured_player_stays_down_until_replaced() -> void:
	var controller: MatchController = await _loaded()
	var player: RugbyPlayer = controller.home_team.players[5]
	player.injure_down()
	player.set_body_state(PlayerStates.IDLE)
	assert_eq(player.state, PlayerStates.INJURED_DOWN, "set pieces cannot stand him back up")
	assert_false(player.can_handle_ball())
	assert_false(player.can_tackle())
	var reserve: PlayerDefinition = controller.match_definition.home.bench[0]
	player.apply_definition(reserve, 100.0)
	assert_false(player.is_injured)
	assert_eq(player.state, PlayerStates.IDLE)
	assert_eq(player.player_definition.position_number, 6, "the reserve takes the slot's number")

func test_sub_03_squad_limits_and_no_return() -> void:
	var controller: MatchController = await _loaded()
	var squad: SquadManager = controller.match_flow.squad
	squad.start(false)
	var team: TeamDefinition = controller.match_definition.home
	var ten: RugbyPlayer = controller.match_flow.player_by_number("home", 10)
	var original: PlayerDefinition = ten.player_definition
	assert_true(squad.substitute(ten, team.bench[0]))
	assert_false(squad.available_reserves("home").has(original), "a replaced player never rejoins the bench")
	assert_false(squad.substitute(ten, team.bench[0]), "a used reserve cannot come on twice")
	for number: int in range(1, 8):
		assert_true(squad.substitute(controller.match_flow.player_by_number("home", number), squad.available_reserves("home")[0]))
	assert_eq(int(squad.subs_used["home"]), MatchConstants.MAX_SUBS)
	assert_false(squad.can_substitute("home"), "8 changes is the limit")
	squad.start(false)
	assert_eq(controller.match_flow.player_by_number("home", 10).player_definition, original, "a new match restores the starting XV")
	assert_eq(squad.available_reserves("home").size(), 8)

func test_fat_03_exhibition_full_stamina_world_cup_carries_fatigue() -> void:
	var controller: MatchController = await _loaded()
	var squad: SquadManager = controller.match_flow.squad
	var definition: PlayerDefinition = controller.match_definition.home.starters[0]
	definition.fatigue = 40
	squad.start(false)
	assert_almost_eq(controller.match_flow.player_by_number("home", 1).current_stamina, 100.0, 0.001)
	squad.start(true)
	assert_almost_eq(controller.match_flow.player_by_number("home", 1).current_stamina, 60.0, 0.001)
	definition.fatigue = 0

func test_fat_04_squad_updates_cover_every_player() -> void:
	var controller: MatchController = await _loaded()
	var squad: SquadManager = controller.match_flow.squad
	squad.start(false)
	for _tick: int in range(600):
		squad.tick()
	var updates: Dictionary = squad.squad_updates(SimTicks.from_seconds(120.0), {})
	assert_eq(updates.size(), 46, "23 per squad")
	var starter: Dictionary = updates[controller.match_definition.home.starters[0].id]
	assert_almost_eq(float(starter["minutes"]), 10.0 / 120.0 * 80.0, 0.1)
	var unused: Dictionary = updates[controller.match_definition.home.bench[0].id]
	assert_eq(int(unused["fatigueEnd"]), 0)
	assert_eq(float(unused["minutes"]), 0.0)
	for key: String in ["fatigueEnd", "newInjuryMatches", "minutes"]:
		assert_true(starter.has(key), "schema field " + key)
