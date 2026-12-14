class_name StatsPanel
extends Control

# M8 (PRD 11.4 post-match "key stats", 12): the match statistics in the standalone game. It
# opens by itself at full time with the final MatchResult, and F3 toggles a live view during
# the match. Team stats side by side, then the leaders (tries, tackles, metres).

const TEAM_ROWS: Array[Array] = [
	["Score", "finalScore", ""],
	["Tries", "tries", ""],
	["Possession", "possessionPercent", "%"],
	["Territory", "territoryPercent", "%"],
	["Metres gained", "totalMetersGained", " m"],
	["Tackles made", "tacklesMade", ""],
	["Tackle success", "tackleSuccessPercent", "%"],
	["Ruck retention", "ruckRetentionPercent", "%"],
	["Penalties conceded", "penaltiesConceded", ""],
	["Scrums won / lost", "scrums", ""],
	["Lineouts won / lost", "lineouts", ""]
]
const LEADER_STATS: Array[Array] = [["Tries", "tries"], ["Tackles", "tacklesMade"], ["Metres", "metersGained"]]
const LEADERS_SHOWN: int = 3
const NO_LEADER_TEXT: String = "-"

var flow: MatchFlow
var _panel: PanelContainer
var _title: Label
var _table: GridContainer
var _leaders: GridContainer
var shown_result: Dictionary = {}

func setup(match_flow: MatchFlow) -> void:
	flow = match_flow
	flow.full_time_reached.connect(func(result: Dictionary) -> void: open(result, true))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -620.0
	_panel.offset_right = 620.0
	_panel.offset_top = -380.0
	_panel.offset_bottom = 380.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.11, 0.94)
	style.border_color = Color(1.0, 0.88, 0.3)
	style.set_border_width_all(4)
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	_panel.add_child(column)
	_title = _label(MatchConstants.HUD_MENU_FONT_SIZE, Color(1.0, 0.88, 0.3))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_table = GridContainer.new()
	_table.columns = 3
	_table.add_theme_constant_override("h_separation", 40)
	_table.add_theme_constant_override("v_separation", 8)
	column.add_child(_table)
	var leaders_title: Label = _label(MatchConstants.HUD_SUBS_FONT_SIZE, Color(1.0, 0.88, 0.3))
	leaders_title.text = "LEADERS"
	column.add_child(leaders_title)
	_leaders = GridContainer.new()
	_leaders.columns = LEADER_STATS.size()
	_leaders.add_theme_constant_override("h_separation", 40)
	_leaders.add_theme_constant_override("v_separation", 8)
	column.add_child(_leaders)
	var close: Button = Button.new()
	close.text = "CLOSE"
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.add_theme_font_size_override("font_size", MatchConstants.HUD_SUBS_FONT_SIZE)
	close.pressed.connect(func() -> void: close_panel())
	column.add_child(close)
	_panel.visible = false

func _label(font_size: int, color: Color = Color(0.93, 0.94, 0.96)) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func is_open() -> bool:
	return _panel.visible

func close_panel() -> void:
	_panel.visible = false

# F3: the live numbers so far, or close if open.
func toggle_live() -> void:
	if _panel.visible:
		close_panel()
		return
	if flow == null or not flow.enabled:
		return
	open(flow.build_result(), false)

func open(result: Dictionary, final: bool) -> void:
	shown_result = result
	var names: Dictionary = _team_names()
	_title.text = "%s  %s - %s  %s%s" % [
		names["home"], str(result["home"]["points"]), str(result["away"]["points"]), names["away"],
		"   FULL TIME" if final else "   (so far)"
	]
	for child: Node in _table.get_children() + _leaders.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	for header: String in ["", names["home"], names["away"]]:
		_table.add_child(_header(header))
	var team_stats: Dictionary = result.get("teamStats", {})
	for row: Array in TEAM_ROWS:
		_table.add_child(_cell(str(row[0])))
		for side: String in ["home", "away"]:
			_table.add_child(_cell(team_value(team_stats.get(side, {}), str(row[1]), str(row[2]))))
	for stat: Array in LEADER_STATS:
		_leaders.add_child(_header(str(stat[0])))
	var columns: Array = []
	for stat: Array in LEADER_STATS:
		columns.append(leaders(result.get("playerStats", {}), str(stat[1]), LEADERS_SHOWN))
	for rank: int in range(LEADERS_SHOWN):
		for index: int in range(columns.size()):
			var entries: Array = columns[index]
			var text: String = ""
			if rank < entries.size():
				text = leader_text(entries[rank])
			elif rank == 0:
				text = NO_LEADER_TEXT
			_leaders.add_child(_cell(text))
	_panel.visible = true

func _header(text: String) -> Label:
	var label: Label = _label(MatchConstants.HUD_SUBS_FONT_SIZE, Color(0.7, 0.8, 1.0))
	label.text = text
	return label

func _cell(text: String) -> Label:
	var label: Label = _label(MatchConstants.HUD_SUBS_FONT_SIZE)
	label.text = text
	return label

static func team_value(stats: Dictionary, key: String, suffix: String) -> String:
	match key:
		"scrums":
			return "%d / %d" % [int(stats.get("scrumsWon", 0)), int(stats.get("scrumsLost", 0))]
		"lineouts":
			return "%d / %d" % [int(stats.get("lineoutsWon", 0)), int(stats.get("lineoutsLost", 0))]
	var value: Variant = stats.get(key, 0)
	if typeof(value) == TYPE_FLOAT and not is_equal_approx(float(value), roundf(float(value))):
		return "%.1f%s" % [float(value), suffix]
	return "%d%s" % [int(round(float(value))), suffix]

# The top `count` players for a stat (ties by id order), skipping zeros.
func leaders(player_stats: Dictionary, key: String, count: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for identifier: String in player_stats:
		var value: float = float(player_stats[identifier].get(key, 0))
		if value > 0.0:
			entries.append({"id": identifier, "value": value, "name": _player_name(identifier)})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["value"]) > float(b["value"]) or (is_equal_approx(float(a["value"]), float(b["value"])) and str(a["id"]) < str(b["id"]))
	)
	return entries.slice(0, count)

static func leader_text(entry: Dictionary) -> String:
	var value: float = float(entry["value"])
	var shown: String = "%d" % int(value) if is_equal_approx(value, roundf(value)) else "%.1f" % value
	return "%s  %s" % [str(entry["name"]), shown]

func _team_names() -> Dictionary:
	var names: Dictionary = {"home": "HOME", "away": "AWAY"}
	if flow != null:
		for side: String in ["home", "away"]:
			var definition: TeamDefinition = flow.squad.team_definition(side)
			if definition != null:
				names[side] = definition.team_name
	return names

func _player_name(identifier: String) -> String:
	if flow != null:
		for side: String in ["home", "away"]:
			var definition: TeamDefinition = flow.squad.team_definition(side)
			if definition == null:
				continue
			for player_definition: PlayerDefinition in definition.starters + definition.bench:
				if player_definition.id == identifier:
					return player_definition.player_name
	return identifier
