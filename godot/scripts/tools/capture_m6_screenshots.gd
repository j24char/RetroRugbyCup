extends SceneTree

# M6 visual verification captures (docs/m6-visual-checklist.md).
#   godot --path godot -s scripts/tools/capture_m6_screenshots.gd
const SCREENSHOT_DIR: String = "res://../docs/screenshots/m6"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/referee/"

var controller: MatchController
var scene: Node2D
var ui: PlayersTestUI

func _initialize() -> void:
	call_deferred("_capture_all")

func _sm() -> MatchStateMachine:
	return controller.flow.state_machine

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
	await _run("ref-10-knock-on-advantage-gained-play-on", func() -> bool: return controller.referee.has_advantage(), 1.2, 20)
	await _save("00-knock-on-advantage-banner-and-status.png")
	await _run("ref-01-user-offside-contact-penalty", func() -> bool: return controller.flow.breakdown.active and not controller.referee.ruck_lines.is_empty(), 1.5, 50)
	await _save("01-ruck-offside-lines-and-referee.png")
	await _run("ref-01-user-offside-contact-penalty", func() -> bool: return _sm().state == MatchStateMachine.PENALTY_AWARDED, 1.4, 10)
	await _save("02-whistle-referee-arm-signal.png")
	await _run("ref-23-penalty-menu-pauses-clock", func() -> bool: return _sm().state == MatchStateMachine.PENALTY_OPTIONS, 0.8, 5)
	await _save("03-penalty-options-menu.png")
	await _run("ref-31-penalty-tap-defenders-10m", func() -> bool: return _sm().state == MatchStateMachine.TAP, 0.9, 5)
	await _save("04-tap-defenders-10m-back.png")
	await _run("ref-26-penalty-goal-user-scores", func() -> bool: return _sm().state == MatchStateMachine.KICK_AT_GOAL and controller.ball.state == MatchConstants.BALL_STATE_IN_FLIGHT, 0.8, 18)
	await _save("05-penalty-goal-in-flight.png")
	await _run("ref-29-penalty-kick-to-touch-own-throw", func() -> bool: return _sm().state == MatchStateMachine.BALL_IN_TOUCH, 0.9, 10)
	await _save("06-penalty-kicked-to-touch.png")
	await _run("ref-07-knock-on-no-gain-scrum-won", func() -> bool: return _sm().state == MatchStateMachine.SCRUM_RESOLUTION, 1.6, 30)
	await _save("07-scrum-packs-bound.png")
	await _run("ref-07-knock-on-no-gain-scrum-won", func() -> bool: return _sm().sub_state == "scrum_won", 1.4, 6)
	await _save("08-scrum-won-nine-has-ball.png")
	await _run("ref-36-mark-called-free-kick-options", func() -> bool: return _sm().state == MatchStateMachine.MARK_CALLED, 1.0, 10)
	await _save("09-mark-called.png")
	await _run("ref-36-mark-called-free-kick-options", func() -> bool: return _sm().state == MatchStateMachine.FREE_KICK_OPTIONS, 0.8, 5)
	await _save("10-free-kick-options-menu.png")
	await _run("ref-13-tackle-fumble-forward-knock-on", func() -> bool: return controller.referee.has_advantage(), 1.5, 8)
	await _save("11-tackle-fumble-knock-on.png")
	await _run("ref-15-kick-chase-offside-penalty", func() -> bool: return controller.referee.has_advantage(), 1.0, 10)
	await _save("12-kick-chase-offside.png")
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
		print("Saved M6 screenshot: ", file_name)
