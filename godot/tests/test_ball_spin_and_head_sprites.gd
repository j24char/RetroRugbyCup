extends GutTest

# Regressions for the human playtest report after M5:
#  1. player heads had holes (unselected hairstyle / facial-hair pixels rendered transparent);
#     the head must be a solid (rounded) rectangle;
#  2. the ball must spin only while travelling after a kick: never for passes, lineout
#     throws, spills, or a ball lying still on the ground.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const ATLAS_PATH: String = "res://assets/sprites/players/player_indexed.png"
const SHADER_PATH: String = "res://assets/sprites/player_palette.gdshader"
# Head box of the current art, painted in 40 x 40 frames and re-laid bottom-centred into the
# larger frames (offset ((50 - 40) / 2, 50 - 40)). Update when the heads are repainted.
const ART_OFFSET_X: int = (MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX - MatchConstants.LEGACY_PLAYER_SPRITE_FRAME_ART_PX) / 2
const ART_OFFSET_Y: int = MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX - MatchConstants.LEGACY_PLAYER_SPRITE_FRAME_ART_PX
const HEAD_LEFT: int = 15 + ART_OFFSET_X
const HEAD_RIGHT: int = 24 + ART_OFFSET_X
const HEAD_TOP: int = 7 + ART_OFFSET_Y
const HEAD_BOTTOM: int = 14 + ART_OFFSET_Y
# Standing poses: idle, run, carry and the three kick animations (rotated M4 poses excluded).
const STANDING_FRAME_COLUMNS: int = (
	MatchConstants.PLAYER_IDLE_FRAME_COUNT
	+ MatchConstants.PLAYER_RUN_FRAME_COUNT
	+ MatchConstants.PLAYER_CARRY_FRAME_COUNT
	+ MatchConstants.PLAYER_KICK_FRAME_COUNT * 3
)

func _index(image: Image, x: int, y: int) -> int:
	return roundi(image.get_pixel(x, y).a * 255.0)

func test_art_head_is_a_solid_rounded_rectangle_in_every_standing_frame() -> void:
	var image: Image = Image.new()
	assert_eq(image.load(ProjectSettings.globalize_path(ATLAS_PATH)), OK)
	var width: int = MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
	var height: int = MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
	var corners: Array[Vector2i] = [Vector2i(HEAD_LEFT, HEAD_TOP), Vector2i(HEAD_RIGHT, HEAD_TOP)]
	for direction: int in range(MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT):
		for column: int in range(STANDING_FRAME_COLUMNS):
			var origin: Vector2i = Vector2i(column * width, direction * height)
			var holes: int = 0
			var stray_optional: int = 0
			for y: int in range(HEAD_TOP, HEAD_BOTTOM + 1):
				for x: int in range(HEAD_LEFT, HEAD_RIGHT + 1):
					var index: int = _index(image, origin.x + x, origin.y + y)
					if corners.has(Vector2i(x, y)):
						continue
					if index == 0:
						holes += 1
					# Optional layers (hairstyles 2-3: 6-11, facial hair: 12-17) must sit
					# strictly inside the face so hiding them never changes the outline.
					var inside_face: bool = x > HEAD_LEFT and x < HEAD_RIGHT and y > HEAD_TOP and y < HEAD_BOTTOM
					if index >= 6 and index <= 17 and not inside_face:
						stray_optional += 1
			assert_eq(holes, 0, "dir %d col %d: head has no transparent pixels" % [direction, column])
			assert_eq(stray_optional, 0, "dir %d col %d: optional hair stays inside the face" % [direction, column])
			for corner: Vector2i in corners:
				assert_eq(_index(image, origin.x + corner.x, origin.y + corner.y), 0, "rounded top corner")

func test_art_shader_shows_unselected_hair_as_skin_not_holes() -> void:
	var shader: Shader = load(SHADER_PATH)
	var code: String = shader.code
	assert_eq(code.count("COLOR = skin_base;"), 2, "hidden hairstyle and facial-hair pixels fall back to skin")

func _make_ball() -> Ball:
	var ball: Ball = Ball.new()
	add_child_autofree(ball)
	return ball

func _phase_changes(ball: Ball, ticks: int) -> int:
	var changes: int = 0
	var previous: float = ball.spin_phase()
	for _tick: int in range(ticks):
		ball.advance(1.0 / MatchConstants.PLAYER_SIMULATION_HZ)
		if not is_equal_approx(ball.spin_phase(), previous):
			changes += 1
		previous = ball.spin_phase()
	return changes

func test_ball_loose_still_ball_does_not_spin() -> void:
	var ball: Ball = _make_ball()
	ball.reset_for_match(Vector2(400.0, 300.0))
	assert_eq(_phase_changes(ball, 120), 0)
	ball.drop_at(Vector2(400.0, 300.0), Vector2.ZERO)
	assert_eq(_phase_changes(ball, 120), 0)

func test_ball_spilled_rolling_ball_does_not_spin() -> void:
	var ball: Ball = _make_ball()
	ball.drop_at(Vector2(400.0, 300.0), Vector2(120.0, 0.0))
	assert_false(ball.is_spinning())
	assert_eq(_phase_changes(ball, 60), 0)

func test_ball_ground_launch_without_kick_does_not_spin_until_marked() -> void:
	var ball: Ball = _make_ball()
	ball.reset_for_match(Vector2(400.0, 300.0))
	assert_true(ball.release_from_ground(Vector2(400.0, 300.0), Vector2(900.0, 300.0), 6.0, 1.5))
	assert_eq(_phase_changes(ball, 10), 0, "a non-kick launch (e.g. a throw) does not spin")
	ball.mark_kicked()
	assert_gt(_phase_changes(ball, 30), 25, "a kicked ball spins while travelling")
	_phase_changes(ball, 60 * 12)
	assert_eq(ball.flight.stage, BallFlight.Stage.STOPPED)
	assert_false(ball.spin_from_kick, "the kick spin ends once the ball comes to rest")
	assert_eq(_phase_changes(ball, 60), 0, "a stopped ball does not spin")

func test_ball_pass_does_not_spin_but_kick_does() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	# Pass flight (release_to from a carrier is the passing path).
	var passer: RugbyPlayer = controller.home_team.players[8]
	controller.ball.carry_by(passer, false)
	assert_true(controller.ball.release_to(passer.global_position + Vector2(-200.0, 60.0), 1.0, 0.6))
	assert_false(controller.ball.is_spinning(), "a pass never spins")
	assert_eq(_phase_changes(controller.ball, 30), 0)
	# Live kick through the real input path.
	assert_true(controller.configure_kick_test(KickContext.Value.OPEN_PLAY, 1, 80.0, "normal", MatchConstants.GOAL_POST_CENTER_Y_M))
	controller.input_source.emit_button("kick", true, controller.simulation_tick)
	BreakdownScenarioRunner.step_ticks(controller, 40)
	controller.input_source.emit_button("kick", false, controller.simulation_tick)
	var spun: int = 0
	for _tick: int in range(30):
		var before: float = controller.ball.spin_phase()
		BreakdownScenarioRunner.step_ticks(controller, 1)
		if not is_equal_approx(controller.ball.spin_phase(), before):
			spun += 1
	assert_eq(controller.ball.state, MatchConstants.BALL_STATE_IN_FLIGHT)
	assert_true(controller.ball.spin_from_kick, "the kicked ball is flagged to spin")
	assert_gt(spun, 15, "the kicked ball spins in flight")
	scene.queue_free()
	await get_tree().process_frame
