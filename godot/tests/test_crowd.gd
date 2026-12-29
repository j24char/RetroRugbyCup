extends GutTest

# Playtest 2026-12-29: a crowd in the stands, bobbing, in the teams' colours. The home team
# dominates, more so the better it is; a good away team still has a visible following.

const RED: Color = Color("#D52B1E")
const WHITE: Color = Color("#FFFFFF")
const GREEN: Color = Color("#007A4D")
const GOLD: Color = Color("#F2B820")

func _count(fans: Array[Dictionary], side: String) -> int:
	var total: int = 0
	for fan: Dictionary in fans:
		if fan["side"] == side:
			total += 1
	return total

func test_shares_favour_the_home_team_and_scale_with_strength() -> void:
	var even: Dictionary = CrowdModel.shares(80.0, 80.0)
	assert_almost_eq(float(even["home"]) + float(even["away"]) + float(even["neutral"]), 1.0, 0.0001)
	assert_gt(float(even["home"]), float(even["away"]), "equal teams: the home crowd is bigger")
	var strong_home: Dictionary = CrowdModel.shares(90.0, 60.0)
	var weak_home: Dictionary = CrowdModel.shares(60.0, 60.0)
	assert_gt(float(strong_home["home"]), float(weak_home["home"]), "a better home team fills more seats")
	var good_away: Dictionary = CrowdModel.shares(60.0, 90.0)
	assert_gt(float(good_away["home"]), float(good_away["away"]), "home stays dominant")
	assert_gt(float(good_away["away"]), float(CrowdModel.shares(60.0, 60.0)["away"]), "a good away team brings more fans")
	var weak_away: Dictionary = CrowdModel.shares(95.0, 40.0)
	assert_gte(float(weak_away["away"]) / (1.0 - MatchConstants.CROWD_NEUTRAL_SHARE), MatchConstants.CROWD_AWAY_MIN_SHARE - 0.0001, "even a weak away team has some fans")

func test_fans_wear_the_teams_colours_in_about_the_right_shares() -> void:
	var seat_shares: Dictionary = CrowdModel.shares(85.0, 85.0)
	var fans: Array[Dictionary] = CrowdModel.build_fans([RED, WHITE], [GREEN, GOLD], seat_shares, 7)
	assert_eq(fans.size(), MatchConstants.CROWD_TILE_COLUMNS * MatchConstants.CROWD_TILE_ROWS)
	var home: int = _count(fans, "home")
	var away: int = _count(fans, "away")
	assert_gt(home, away)
	assert_gt(away, fans.size() / 6, "the away following is visible")
	for fan: Dictionary in fans:
		var shirt: Color = fan["shirt"]
		match fan["side"]:
			"home":
				assert_true(shirt == RED or shirt == WHITE)
			"away":
				assert_true(shirt == GREEN or shirt == GOLD)

func test_frames_differ_so_the_crowd_bobs_and_are_deterministic() -> void:
	var fans: Array[Dictionary] = CrowdModel.build_fans([RED, WHITE], [GREEN, GOLD], CrowdModel.shares(80.0, 70.0), 3)
	var frames: Array[Image] = CrowdModel.build_frames(fans)
	assert_eq(frames.size(), MatchConstants.CROWD_FRAME_COUNT)
	assert_ne(frames[0].get_data(), frames[1].get_data(), "fans move between frames")
	assert_ne(frames[1].get_data(), frames[2].get_data())
	var again: Array[Image] = CrowdModel.build_frames(CrowdModel.build_fans([RED, WHITE], [GREEN, GOLD], CrowdModel.shares(80.0, 70.0), 3))
	assert_eq(frames[0].get_data(), again[0].get_data(), "same seed, same crowd")

func test_stands_stay_off_the_pitch_and_inside_the_backdrop() -> void:
	for rect: Rect2 in CrowdModel.stand_rects_m():
		var on_pitch: Rect2 = Rect2(MatchConstants.LEFT_DEAD_BALL_LINE_M, MatchConstants.TOP_TOUCHLINE_M, MatchConstants.RIGHT_DEAD_BALL_LINE_M - MatchConstants.LEFT_DEAD_BALL_LINE_M, MatchConstants.BOTTOM_TOUCHLINE_M - MatchConstants.TOP_TOUCHLINE_M)
		assert_false(rect.intersects(on_pitch), "stand %s is off the playing area" % str(rect))
		assert_gt(rect.size.x, 0.0)
		assert_gt(rect.size.y, 0.0)

func test_the_match_crowd_uses_the_match_teams() -> void:
	var scene: Node2D = (load("res://scenes/MatchScene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var crowd: CrowdStands = scene.get_node("PitchLayer/Crowd") as CrowdStands
	assert_not_null(crowd)
	await get_tree().create_timer(0.3).timeout
	assert_eq(crowd.frames.size(), MatchConstants.CROWD_FRAME_COUNT)
	assert_false(crowd.seat_shares.is_empty())
