extends SceneTree

# M4 visual verification captures (docs/m4-visual-checklist.md).
#   godot --path godot -s scripts/tools/capture_m4_screenshots.gd
const SCREENSHOT_DIR: String = "res://../docs/screenshots/m4"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/breakdown/"
const ZOOM: float = 1.6

var controller: MatchController
var ui: PlayersTestUI
var scene: Node2D

func _initialize() -> void:
	call_deferred("_capture_all")

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	scene = MATCH_SCENE.instantiate()
	window.add_child(scene)
	await _settle_frames(12)
	controller = scene.get_node("MatchController")
	ui = scene.get_node("HUD/PlayersTestUI")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	ui._control_panel.visible = false
	ui._button_layer.visible = true
	ui._joystick.visible = true
	controller.camera.set_process(false)
	ui.set_overlay_visible(false)
	_set_debug_overlays(false)

	# 00: tackle lunge in progress (before contact).
	_apply("brk-14-tackle-roll-strong-tackler")
	BreakdownScenarioRunner.step_ticks(controller, 5)
	await _shot("00-tackle-in-progress.png")
	# 01: both players grounded, ball placed at BP with the offset.
	_apply("brk-right-01-nine-recovers-cpu")
	BreakdownScenarioRunner.step_ticks(controller, 16)
	await _shot("01-both-grounded-ball-placed.png")
	# 02: breakdown ellipse, ruck channel, BP marker (dev overlay) with a tackler still in the channel.
	_apply("brk-22-no-roll-away-recorded")
	BreakdownScenarioRunner.step_ticks(controller, 30)
	_set_debug_overlays(true)
	await _shot("02-breakdown-ellipse-and-ruck-channel.png")
	# 03: bound players with N_att / N_def counts (HUD debug text on).
	_apply("brk-07-dip-at-1-4s-resets-timer")
	BreakdownScenarioRunner.step_ticks(controller, 9 + 40)
	_set_debug_overlays(true)
	ui.set_overlay_visible(true)
	await _shot("03-bound-players-and-counts.png")
	ui.set_overlay_visible(false)
	# 04: turnover timer bar at about 1.0 s (60 of 90 ticks), release-style bar only.
	_apply("brk-right-06-turnover-two-on-none")
	BreakdownScenarioRunner.step_ticks(controller, 9 + 60)
	_set_debug_overlays(false)
	await _shot("04-turnover-timer-bar-1s.png")
	# 05: turnover resolving: defender has the ball, grounded pair getting up.
	BreakdownScenarioRunner.step_ticks(controller, 32)
	await _shot("05-turnover-resolving.png")
	# 06: the 9 at the ball with the PICK UP button active.
	_apply("brk-right-05-user-pickup")
	BreakdownScenarioRunner.step_ticks(controller, 80)
	_set_debug_overlays(true)
	await _shot("06-nine-recovering-pick-up-button.png")
	# 07: the 10 recovering because the 9 was tackled.
	_apply("brk-right-02-nine-tackled-ten-recovers")
	BreakdownScenarioRunner.step_ticks(controller, 60)
	_set_debug_overlays(true)
	await _shot("07-ten-recovers-when-nine-tackled.png")
	# 08: sidestep (evade succeeded, tackler stumbling).
	_apply("brk-16-sidestep-in-window")
	BreakdownScenarioRunner.step_ticks(controller, 30)
	_set_debug_overlays(false)
	await _shot("08-sidestep-tackler-stumbles.png")
	# 09: fend / hand-off.
	_apply("brk-18-fend-strong-carrier")
	BreakdownScenarioRunner.step_ticks(controller, 16)
	await _shot("09-fend-hand-off.png")
	# 10: roll-away: assisted tackler leaving the ruck channel.
	_apply("brk-20-assisted-roll-away")
	BreakdownScenarioRunner.step_ticks(controller, 9 + 45)
	_set_debug_overlays(true)
	await _shot("10-roll-away-out-of-channel.png")
	# 12: shoulders-to-knees hit/collision boxes (Hitboxes toggle) on a group of players.
	_apply("brk-08-equal-numbers-no-turnover")
	BreakdownScenarioRunner.step_ticks(controller, 4)
	for player: RugbyPlayer in controller.players:
		player.set_debug_hitbox(true)
	controller.camera.global_position = controller.controlled_player.global_position
	controller.camera.zoom = Vector2.ONE * 2.4
	await _settle_frames(3)
	await _save_capture("12-hitbox-shoulders-to-knees.png")
	for player: RugbyPlayer in controller.players:
		player.set_debug_hitbox(false)
	scene.queue_free()
	await _settle_frames(4)
	var sprite_viewer: Control = (load("res://scenes/dev/SpriteViewer.tscn") as PackedScene).instantiate()
	window.add_child(sprite_viewer)
	await _settle_frames(30)
	var gallery_scroll: ScrollContainer = sprite_viewer._gallery.get_parent() as ScrollContainer
	gallery_scroll.scroll_vertical = int(sprite_viewer.m4_gallery_anchor.position.y) - 8
	await _settle_frames(4)
	await _save_capture("11-m4-animations-all-directions.png")
	quit()

func _apply(fixture_id: String) -> void:
	var fixture: Dictionary = BreakdownScenarioRunner.load_fixture(FIXTURES + fixture_id + ".json")
	BreakdownScenarioRunner.apply(controller, fixture)
	ui.set_kick_status({"state": "idle"})
	_set_debug_overlays(false)

func _set_debug_overlays(visible: bool) -> void:
	var ground: BreakdownOverlay = scene.get_node("RuckOffsideOverlay/BreakdownGroundOverlay")
	var bar: BreakdownOverlay = scene.get_node("BreakdownBarOverlay")
	ground.debug_visible = visible
	bar.debug_visible = visible

func _shot(file_name: String) -> void:
	var focus: Vector2 = controller.ball.global_position
	if controller.flow.breakdown.active:
		focus = PitchModel.meters_to_px(controller.flow.breakdown.model.bp_m)
	controller.camera.global_position = focus
	controller.camera.zoom = Vector2.ONE * ZOOM
	await _settle_frames(3)
	await _save_capture(file_name)

func _settle_frames(count: int) -> void:
	for _frame: int in range(count):
		await process_frame

func _save_capture(file_name: String) -> void:
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	var result: Error = image.save_png(absolute_dir.path_join(file_name))
	if result != OK:
		push_error("DEV-14: Could not save M4 screenshot: " + file_name)
	else:
		print("Saved M4 screenshot: ", file_name)
