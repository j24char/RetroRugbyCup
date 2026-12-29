extends GutTest

# Playtest changes (2026-12-15): two contextual buttons (INP-02), screen taps for rucks and
# scrums (INP-04), drop goal by double-tapping B (SCR-03), and kicked balls that are gathered
# off the ground are never knocked on (KIK-41).

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const BREAKDOWN_FIXTURES: String = "res://tests/scenarios/breakdown/"
const DROP_RANGE_X_M: float = 78.0
const OUT_OF_RANGE_X_M: float = 40.0
const GATHER_SEEDS: int = 12
const CHIP_TARGET_AHEAD_M: float = 12.0

var scene: Node2D
var controller: MatchController

func before_each() -> void:
	scene = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	controller = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)

func after_each() -> void:
	scene.queue_free()
	await get_tree().process_frame

func _open_play(carrier_x_m: float, seed_value: int = 7) -> RugbyPlayer:
	assert_true(MatchFlowScenarioRunner.apply(controller, {
		"id": "two-button",
		"requirement": "INP-02",
		"seed": seed_value,
		"start": "open_play",
		"userSide": "home",
		"parkPlayers": true,
		"carrier": {"team": "home", "positionNumber": 10, "positionM": [carrier_x_m, 35.0]}
	}))
	var carrier: RugbyPlayer = controller.match_flow.player_by_number("home", 10)
	controller.set_controlled_player(carrier)
	controller.is_defending = false
	return carrier

func _step(ticks: int) -> void:
	for _tick: int in range(ticks):
		MatchFlowScenarioRunner.step(controller)

func _tap_b(hold_ticks: int = 2) -> void:
	controller.input_source.emit_button("kick", true, controller.simulation_tick)
	_step(hold_ticks)
	controller.input_source.emit_button("kick", false, controller.simulation_tick)
	_step(1)

func test_a_and_b_follow_the_situation() -> void:
	_open_play(OUT_OF_RANGE_X_M)
	assert_eq(controller.flow.a_action(), TackleBreakdownFlow.ACTION_PASS, "carrier: A passes")
	assert_eq(controller.flow.b_action(), TackleBreakdownFlow.ACTION_KICK, "carrier: B kicks")
	var defender: RugbyPlayer = controller.match_flow.player_by_number("away", 7)
	controller.set_controlled_player(defender)
	controller.is_defending = true
	assert_eq(controller.flow.a_action(), TackleBreakdownFlow.ACTION_SWITCH, "defending: A switches")
	assert_eq(controller.flow.b_action(), TackleBreakdownFlow.ACTION_DIVE, "defending: B dives")
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	assert_eq(ui._buttons.size(), 2, "INP-02: two buttons")

func test_double_tap_b_in_range_drops_for_goal() -> void:
	_open_play(DROP_RANGE_X_M)
	assert_true(controller.is_drop_goal_available(controller.controlled_player))
	_tap_b()
	assert_true(controller.drop_tap_pending, "the first short tap waits for a second")
	assert_false(controller.kick_active_in_flight)
	_tap_b()
	assert_true(controller.kick_drop_pending, "the second tap drops the ball for a drop goal")
	assert_eq(controller.kick_context, KickContext.Value.DROP_GOAL)

func test_single_short_tap_in_range_still_kicks_after_the_window() -> void:
	_open_play(DROP_RANGE_X_M)
	_tap_b()
	assert_true(controller.drop_tap_pending)
	_step(SimTicks.from_seconds(MatchConstants.KICK_DOUBLE_TAP_S) + 2)
	assert_false(controller.drop_tap_pending)
	assert_false(controller.kick_drop_pending)
	assert_true(controller.kick_windup_ticks_remaining > 0 or controller.kick_active_in_flight, "the short kick goes")
	assert_eq(controller.kick_context, KickContext.Value.OPEN_PLAY)

func test_short_tap_out_of_range_kicks_at_once() -> void:
	_open_play(OUT_OF_RANGE_X_M)
	_tap_b()
	assert_false(controller.drop_tap_pending, "no drop goal possible: no waiting")
	assert_true(controller.kick_windup_ticks_remaining > 0 or controller.kick_active_in_flight)

# KIK-41 playtest fix: chip, let it land, pick it up - never a knock-on.
func test_gathering_a_landed_kick_is_never_a_knock_on() -> void:
	for seed_value: int in range(1, GATHER_SEEDS + 1):
		var kicker: RugbyPlayer = _open_play(OUT_OF_RANGE_X_M, seed_value)
		var target: Vector2 = kicker.position_m() + Vector2(CHIP_TARGET_AHEAD_M, 0.0)
		assert_true(controller.request_kick(kicker, KickType.Value.CHIP, target, KickContext.Value.OPEN_PLAY))
		var landed: bool = false
		for _tick: int in range(SimTicks.from_seconds(4.0)):
			_step(1)
			if controller.kick_active_in_flight and controller.ball.flight.stage != BallFlight.Stage.FLIGHT:
				landed = true
				break
		assert_true(landed, "seed %d: the chip lands" % seed_value)
		var chaser: RugbyPlayer = controller.match_flow.player_by_number("home", 13)
		chaser.global_position = controller.ball.global_position
		_step(2)
		assert_eq(controller.kick_last_outcome, "gathered", "seed %d" % seed_value)
		assert_eq(controller.ball.carrier, chaser)
		assert_ne(str(controller.referee.last_infraction.get("infraction", "")), RefereeModel.INF_KNOCK_ON, "seed %d: no knock-on" % seed_value)

func test_catches_on_the_full_rarely_end_in_a_knock_on() -> void:
	for skill: float in [40.0, 60.0, 80.0]:
		var attributes: Dictionary = {"speed": skill, "agility": skill, "strength": skill, "tackling": skill, "passing": skill, "kicking": skill, "stamina": skill}
		for height_m: float in [0.5, MatchConstants.CATCH_Z_MAX_M]:
			var drop_chance: float = 1.0 - KickModel.catch_probability(attributes, height_m)
			# Half the drops spill forward (KICK_SPILL_ANGLE_DEG = 180 either side).
			assert_lte(drop_chance * 0.5, 0.1, "skill %d height %.1f" % [skill, height_m])
	assert_eq(MatchConstants.KICK_SPILL_ANGLE_DEG, 180.0)

func test_scrum_push_moves_the_users_chance() -> void:
	var cpu: float = MatchFlow.scrum_cpu_taps("normal")
	assert_almost_eq(MatchFlow.scrum_lead(0, cpu), -1.0, 0.001, "no taps: the CPU pack wins the push")
	assert_almost_eq(MatchFlow.scrum_lead(int(cpu), cpu), 0.0, 0.5)
	assert_almost_eq(MatchFlow.scrum_lead(100, cpu), 1.0, 0.001)
	var feed: float = 0.8
	assert_gt(MatchFlow.scrum_probability_with_push(feed, true, 1.0), feed, "the user feeds and out-pushes")
	assert_lt(MatchFlow.scrum_probability_with_push(feed, true, -1.0), feed)
	assert_lt(MatchFlow.scrum_probability_with_push(feed, false, 1.0), feed, "the user defends the feed and out-pushes")
	assert_lte(MatchFlow.scrum_probability_with_push(feed, true, 1.0), MatchConstants.SCRUM_TAP_MAX_WIN)
	assert_gt(MatchFlow.scrum_cpu_taps("hard"), MatchFlow.scrum_cpu_taps("easy"))
	_open_play(OUT_OF_RANGE_X_M)
	assert_false(controller.match_flow.register_scrum_tap(), "a tap outside a scrum is not a push")

func test_tap_adds_a_player_to_the_ruck() -> void:
	var fixture: Dictionary = BreakdownScenarioRunner.load_fixture(BREAKDOWN_FIXTURES + "brk-25-control-after-attacking-tackle.json")
	fixture["scriptedInputs"] = []
	assert_true(BreakdownScenarioRunner.apply(controller, fixture))
	BreakdownScenarioRunner.step_ticks(controller, 10)
	var breakdown: BreakdownSystem = controller.flow.breakdown
	assert_true(breakdown.active)
	# Without the match AI a tap binds the nearest of the user's players who is already in the
	# breakdown zone (in a match the AI runs the next one in instead).
	var helper: RugbyPlayer = _player_by_number("home", 13)
	helper.global_position = PitchModel.meters_to_px(breakdown.model.bp_m - Vector2(1.5, 0.0))
	var before: int = breakdown.bound_players.size()
	controller.input_source.emit_button("tap", true, controller.simulation_tick)
	controller.input_source.emit_button("tap", false, controller.simulation_tick)
	BreakdownScenarioRunner.step_ticks(controller, 1)
	assert_eq(breakdown.bound_players.size(), before + 1, "INP-04: one tap, one more player in the ruck")
	assert_true(breakdown.bound_players.has(helper))

func _player_by_number(side: String, number: int) -> RugbyPlayer:
	var team: Team = controller.home_team if side == "home" else controller.away_team
	for player: RugbyPlayer in team.players:
		if player.player_definition.position_number == number:
			return player
	return null
