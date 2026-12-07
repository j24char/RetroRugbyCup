extends SceneTree

# M5 visual verification captures (docs/m5-visual-checklist.md).
#   godot --path godot -s scripts/tools/capture_m5_screenshots.gd
const SCREENSHOT_DIR: String = "res://../docs/screenshots/m5"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/match_flow/"

var controller: MatchController
var scene: Node2D
var ui: PlayersTestUI

func _initialize() -> void:
	call_deferred("_capture_all")

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	scene = MATCH_SCENE.instantiate()
	window.add_child(scene)
	await _settle(12)
	controller = scene.get_node("MatchController")
	ui = scene.get_node("HUD/PlayersTestUI")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	ui._control_panel.visible = false
	ui.set_overlay_visible(false)
	controller.camera.set_process(false)
	await _run("mf-02-user-must-kick-kickoff", func() -> bool: return bool(controller.match_flow.pending.get("ready", false)), 0.55, 12)
	await _save("00-kickoff-formations-and-meter.png")
	await _run("mf-04-try-right-and-conversion", func() -> bool: return controller.flow.state_machine.sub_state == "grounded", 1.3)
	await _save("01-try-dive-banner-scoreboard.png")
	await _run("mf-06-conversion-spot-perpendicular", func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.CONVERSION, 0.9, 45)
	await _save("02-conversion-perpendicular-spot.png")
	await _run("mf-09-carrier-into-touch-lineout", func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.BALL_IN_TOUCH, 1.3)
	await _save("03-touch-banner.png")
	await _run("mf-11-user-lineout-throw-jumper-1", func() -> bool: return bool(controller.match_flow.pending.get("ready", false)), 1.1)
	await _save("04-lineout-formation.png")
	await _run("mf-13-user-lineout-throw-jumper-3", func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.LINEOUT_IN_FLIGHT, 1.1, 14)
	await _save("05-lineout-throw-to-back-jumper.png")
	await _run("mf-18-open-kick-dead-in-goal-drop-out", func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.DROP_OUT_SETUP and bool(controller.match_flow.pending.get("ready", false)), 0.55)
	await _save("06-22m-drop-out.png")
	await _run("mf-19-drop-goal-scores", func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.DROP_GOAL_SCORED, 0.9)
	await _save("07-drop-goal-banner.png")
	await _run("mf-23-half-time-switch-ends-away-kicks-off", func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.HALF_TIME, 0.9)
	await _save("08-half-time.png")
	await _run("mf-24-full-time-regulation-result", func() -> bool: return controller.flow.state_machine.sub_state == "final", 0.9)
	await _save("09-full-time-result.png")
	await _run("mf-27-knockout-shootout", func() -> bool: return controller.flow.state_machine.state == MatchStateMachine.SHOOTOUT and controller.ball.state == MatchConstants.BALL_STATE_IN_FLIGHT, 0.7, 20)
	await _save("10-shootout-kick.png")
	scene.queue_free()
	await _settle(4)
	var viewer: Control = (load("res://scenes/dev/SpriteViewer.tscn") as PackedScene).instantiate()
	window.add_child(viewer)
	await _settle(30)
	var gallery_scroll: ScrollContainer = viewer._gallery.get_parent() as ScrollContainer
	gallery_scroll.scroll_vertical = int(viewer.m4_gallery_anchor.position.y) - 8
	await _settle(4)
	await _save("11-dive-animation-all-directions.png")
	quit()

func _run(fixture_id: String, condition: Callable, zoom: float, extra_ticks: int = 0) -> void:
	var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(FIXTURES + fixture_id + ".json")
	MatchFlowScenarioRunner.apply(controller, fixture)
	var ticks: int = 0
	while not condition.call() and ticks < 4000:
		MatchFlowScenarioRunner.step(controller)
		ticks += 1
	for _index: int in range(extra_ticks):
		MatchFlowScenarioRunner.step(controller)
	var focus: Vector2 = controller.ball.global_position
	if controller.ball.carrier != null:
		focus = controller.ball.carrier.global_position
	controller.camera.global_position = focus
	controller.camera.zoom = Vector2.ONE * zoom
	scene.match_hud.set_scoreboard(controller.match_flow.scoreboard_text())
	await _settle(3)

func _settle(count: int) -> void:
	for _frame: int in range(count):
		await process_frame

func _save(file_name: String) -> void:
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	if image.save_png(absolute_dir.path_join(file_name)) == OK:
		print("Saved M5 screenshot: ", file_name)
