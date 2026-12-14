extends GutTest

# M8 statistics (PRD 12): STA-03 scripted scenarios (tests/scenarios/stats), the MatchResult
# shape against the shared bridge schema, STA-01 event-driven updates and the in-game panel.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const SCHEMA_PATH: String = "res://../schema/bridge.schema.json"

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

func test_sta_03_scripted_stat_scenarios() -> void:
	var paths: Array[String] = MatchFlowScenarioRunner.fixture_paths(MatchConstants.STATS_SCENARIO_DIR)
	assert_gte(paths.size(), 10)
	var covered: Dictionary = {}
	for path: String in paths:
		var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(path)
		var snapshot: Dictionary = MatchFlowScenarioRunner.run_headless(controller, fixture)
		var problems: Array[String] = MatchFlowScenarioRunner.compare(fixture["expected"], snapshot)
		assert_eq(problems, [] as Array[String], "%s: %s" % [str(fixture["id"]), str(snapshot["states"])])
		var expected: Dictionary = fixture["expected"]
		for table: String in ["playerStatsInclude", "teamStatsInclude"]:
			for owner: Variant in expected.get(table, {}):
				for rule: Variant in expected[table][owner]:
					covered[str(rule).trim_suffix("AtLeast").trim_suffix("AtMost")] = true
	# The PRD's STA-03 examples and the rest of section 12.
	for stat: String in ["tries", "tryAssists", "tacklesMade", "tacklesMissed", "tackleSuccessPercent", "scrumsWon", "scrumsLost",
			"metersGained", "carries", "lineBreaks", "passesCompleted", "penaltyGoalsMade", "penaltyGoalsAttempted",
			"conversionsAttempted", "penaltiesConceded", "ruckRetentionPercent"]:
		assert_true(covered.has(stat), "a stats fixture checks %s" % stat)

func _schema_def(name: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path(SCHEMA_PATH))
	var schema: Dictionary = JSON.parse_string(text)
	return schema["$defs"][name]

func _assert_matches_def(record: Dictionary, definition: Dictionary, label: String) -> void:
	var properties: Dictionary = definition["properties"]
	for key: Variant in definition["required"]:
		assert_true(record.has(str(key)), "%s has %s" % [label, str(key)])
	for key: Variant in record:
		assert_true(properties.has(str(key)), "%s: %s is in the schema" % [label, str(key)])
		if properties.has(str(key)) and str(properties[str(key)]["type"]) == "integer":
			assert_eq(typeof(record[key]), TYPE_INT, "%s: %s is an integer" % [label, str(key)])

func test_sta_02_full_time_result_matches_the_bridge_schema() -> void:
	var result: Dictionary = StatsFixtureMatch.play(controller, 3, 20.0)
	assert_false(result.is_empty(), "the CPU match finishes")
	var player_def: Dictionary = _schema_def("PlayerMatchStats")
	var team_def: Dictionary = _schema_def("TeamMatchStats")
	var player_stats: Dictionary = result["playerStats"]
	assert_eq(player_stats.size(), 46, "every player in both squads")
	for identifier: Variant in player_stats:
		_assert_matches_def(player_stats[identifier], player_def, str(identifier))
	for side: String in ["home", "away"]:
		_assert_matches_def(result["teamStats"][side], team_def, side)
		var team: Dictionary = result["teamStats"][side]
		assert_eq(int(team["finalScore"]), int(result[side]["points"]))
		assert_eq(int(team["tries"]), int(result[side]["tries"]))
		assert_between(float(team["possessionPercent"]), 0.0, 100.0)
		assert_between(float(team["tackleSuccessPercent"]), 0.0, 100.0)
	var possession: float = float(result["teamStats"]["home"]["possessionPercent"]) + float(result["teamStats"]["away"]["possessionPercent"])
	assert_almost_eq(possession, 100.0, 1.0, "possession splits the live-ball time")
	var tries: int = 0
	for identifier: Variant in player_stats:
		tries += int(player_stats[identifier]["tries"])
		assert_lte(float(player_stats[identifier]["minutesPlayed"]), MatchConstants.FULL_MATCH_MINUTES + 0.05, "minutes are playing time (no overrun)")
	assert_eq(tries, int(result["home"]["tries"]) + int(result["away"]["tries"]), "player tries add up to the team tries")

func test_sta_01_live_summary_is_at_most_once_a_second() -> void:
	var updates: Array[Dictionary] = []
	controller.match_flow.stats.stats_updated.connect(func(payload: Dictionary) -> void: updates.append(payload))
	MatchFlowScenarioRunner.apply(controller, MatchAISoak.fixture_for(5, 30.0, "normal"))
	var seconds: float = 12.0
	for _tick: int in range(SimTicks.from_seconds(seconds)):
		MatchFlowScenarioRunner.step(controller)
	assert_gt(updates.size(), 0, "match.stats is sent during live play")
	assert_lte(updates.size(), int(seconds) + 1, "no more than once a second")
	for payload: Dictionary in updates:
		for key: String in ["possession", "territory"]:
			assert_true(payload.has(key))
			assert_true((payload[key] as Dictionary).has("home") and (payload[key] as Dictionary).has("away"))

func test_interceptions_and_ruck_turnovers_count_as_turnovers_won() -> void:
	MatchFlowScenarioRunner.apply(controller, MatchFlowScenarioRunner.load_fixture("res://tests/scenarios/stats/sta-03-two-tackles-one-missed.json"))
	var stats: StatsTracker = controller.match_flow.stats
	var interceptor: RugbyPlayer = controller.match_flow.player_by_number("away", 13)
	stats._on_pass_status({"state": "intercepted", "interceptor": interceptor})
	assert_eq(int(stats.player_stats(interceptor.player_definition.id)["turnoversWon"]), 1)
	var picker: RugbyPlayer = controller.match_flow.player_by_number("away", 7)
	controller.flow.breakdown.last_resolution = {"picker_id": str(picker.name)}
	stats._on_turnover("away")
	assert_eq(int(stats.player_stats(picker.player_definition.id)["turnoversWon"]), 1)

func test_substitute_gets_his_own_stat_line() -> void:
	MatchFlowScenarioRunner.apply(controller, MatchFlowScenarioRunner.load_fixture("res://tests/scenarios/stats/sta-03-two-tackles-one-missed.json"))
	var flow: MatchFlow = controller.match_flow
	var six: RugbyPlayer = flow.player_by_number("away", 6)
	var starter_id: String = six.player_definition.id
	flow.stats._add(six, "tacklesMade", 1.0)
	var reserve: PlayerDefinition = flow.squad.available_reserves("away")[0]
	flow.squad.substitute(six, reserve)
	flow.stats._add(six, "tacklesMade", 1.0)
	assert_eq(int(flow.stats.player_stats(starter_id)["tacklesMade"]), 1)
	assert_eq(int(flow.stats.player_stats(reserve.id)["tacklesMade"]), 1)

func test_stats_panel_opens_at_full_time_and_on_f3() -> void:
	var panel: StatsPanel = scene.get_node("HUD/StatsPanel")
	MatchFlowScenarioRunner.apply(controller, MatchFlowScenarioRunner.load_fixture("res://tests/scenarios/stats/sta-06-line-break-meters-carries.json"))
	for _tick: int in range(120):
		MatchFlowScenarioRunner.step(controller)
	panel.toggle_live()
	assert_true(panel.is_open(), "F3 shows the stats so far")
	assert_gt(float(panel.shown_result["playerStats"]["home-12"]["metersGained"]), 0.0)
	panel.toggle_live()
	assert_false(panel.is_open())
	var result: Dictionary = StatsFixtureMatch.play(controller, 2, 15.0)
	assert_false(result.is_empty())
	assert_true(panel.is_open(), "the panel opens by itself at full time")
	assert_eq(panel.shown_result, result)
	assert_eq(StatsPanel.team_value({"scrumsWon": 2, "scrumsLost": 1}, "scrums", ""), "2 / 1")
	assert_eq(StatsPanel.team_value({"possessionPercent": 55.5}, "possessionPercent", "%"), "55.5%")
