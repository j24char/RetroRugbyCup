extends GutTest

# Playtest 2026-12-29: the user sometimes ended up controlling the other team. CTL-01: the user
# only ever controls players of the selected team, whatever the CPU does (a CPU pass used to
# hand the user the CPU receiver).

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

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

func _team_players(side: String) -> Array[RugbyPlayer]:
	var result: Array[RugbyPlayer] = []
	for player: RugbyPlayer in controller.players:
		if player.team_side == side:
			result.append(player)
	return result

func test_a_cpu_pass_never_hands_the_user_the_receiver() -> void:
	controller.user_team = "home"
	var home_player: RugbyPlayer = _team_players("home")[9]
	controller.set_controlled_player(home_player)
	var away: Array[RugbyPlayer] = _team_players("away")
	var carrier: RugbyPlayer = away[8]
	var receiver: RugbyPlayer = away[9]
	receiver.global_position = carrier.global_position + Vector2(-MatchConstants.PX_PER_METER_X * 2.0, MatchConstants.PX_PER_METER_Y * 6.0)
	controller.dev_give_ball_to(carrier)
	assert_true(controller._launch_pass(carrier, {"target": {"player": receiver}, "target_distance_m": carrier.position_m().distance_to(receiver.position_m())}))
	assert_eq(controller.controlled_player.team_side, "home", "the user keeps a player of his own team")
	assert_ne(controller.controlled_player, receiver)
	assert_eq(controller.rejected_control_switches, 0, "the pass did not even try to switch")

func test_set_controlled_player_refuses_an_opponent() -> void:
	controller.user_team = "home"
	var home_player: RugbyPlayer = _team_players("home")[0]
	controller.set_controlled_player(home_player)
	controller.set_controlled_player(_team_players("away")[0])
	assert_eq(controller.controlled_player, home_player)
	assert_eq(controller.rejected_control_switches, 1)

func _play_and_check(user_side: String) -> void:
	var payload: Dictionary = controller.match_payload.duplicate(true)
	payload["halfLengthSeconds"] = 90
	payload["userSide"] = user_side
	assert_true(controller.load_match(payload))
	controller.rejected_control_switches = 0
	controller.match_flow.start_match(payload)
	controller.match_flow.write_result_file = false
	controller.match_flow.auto_kick_user_set_pieces = true
	controller.input_source.set_joystick(Vector2.ZERO, 0.0)
	assert_eq(controller.user_team, user_side)
	var wrong_ticks: int = 0
	var ticks: int = 0
	while not (controller.flow.state_machine.state == MatchStateMachine.FULL_TIME and controller.flow.state_machine.sub_state == "final") and ticks < SimTicks.from_seconds(260.0):
		MatchFlowScenarioRunner.step(controller)
		ticks += 1
		if controller.controlled_player != null and controller.controlled_player.team_side != user_side:
			wrong_ticks += 1
	assert_gt(ticks, SimTicks.from_seconds(60.0), "the match ran")
	assert_eq(wrong_ticks, 0, "%s: the user never controls the other team" % user_side)
	assert_eq(controller.rejected_control_switches, 0, "%s: nothing even tried to switch to the other team" % user_side)

func test_a_full_cpu_driven_match_never_switches_the_user_to_the_other_team_home() -> void:
	_play_and_check("home")

func test_a_full_cpu_driven_match_never_switches_the_user_to_the_other_team_away() -> void:
	_play_and_check("away")
