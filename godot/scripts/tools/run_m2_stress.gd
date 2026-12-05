extends SceneTree

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

var frame_target: int = 600

func _initialize() -> void:
	_parse_args()
	call_deferred("_run_stress")

func _parse_args() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--frames="):
			frame_target = int(argument.trim_prefix("--frames="))
	if frame_target < 120:
		push_error("DEV-14: Stress run must include at least 120 frames")
		quit(1)

func _run_stress() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	var scene: Node2D = MATCH_SCENE.instantiate()
	window.add_child(scene)
	for _frame: int in range(6):
		await process_frame
	var controller: MatchController = scene.get_node("MatchController")
	if controller.players.size() != 30:
		push_error("DEV-14: Stress test requires 30 spawned players")
		quit(1)
		return
	controller.set_stress_mode(true)
	var stress_button: Button = scene.get_node(
		"HUD/PlayersTestUI/MockAppPanel/Controls/Buttons/StressButton"
	) as Button
	stress_button.text = "Stress: On"
	print("M2_STRESS_START seed=%d players=%d frames=%d" % [
		controller.match_definition.seed,
		controller.players.size(),
		frame_target
	])
	for _frame: int in range(frame_target):
		await process_frame
	print(
		"M2_STRESS_RESULT seed=%d players=%d fps=%d avg_update_ms=%.4f worst_update_ms=%.4f" % [
			controller.match_definition.seed,
			controller.players.size(),
			Engine.get_frames_per_second(),
			controller.average_update_usec / 1000.0,
			float(controller.worst_update_usec) / 1000.0
		]
	)
	scene.queue_free()
	await process_frame
	quit(0)
