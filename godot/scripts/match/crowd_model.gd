class_name CrowdModel
extends RefCounted

# Crowd in the stands (playtest 2026-12-29): a few frames of a pixel crowd in the two teams'
# colours, cycled so the fans bob. The home team fills most seats, more so the better it is;
# a good away team still brings a visible following. Pure functions, so they can be tested.

# Team strength: the mean of the starters' attributes (0-100). The payload carries no rating.
static func team_strength(team: TeamDefinition) -> float:
	if team == null or team.starters.is_empty():
		return MatchConstants.CROWD_DEFAULT_STRENGTH
	var total: float = 0.0
	var count: int = 0
	for player: PlayerDefinition in team.starters:
		for value: Variant in player.attributes().values():
			total += float(value)
			count += 1
	return total / float(maxi(count, 1))

# Shares of the seats: {"home", "away", "neutral"}, summing to 1. Home and away split the
# non-neutral seats by CROWD_HOME_WEIGHT x strength^2 against strength^2, with the away share
# kept between CROWD_AWAY_MIN_SHARE and CROWD_AWAY_MAX_SHARE of those seats.
static func shares(home_strength: float, away_strength: float) -> Dictionary:
	var home_weight: float = MatchConstants.CROWD_HOME_WEIGHT * pow(maxf(home_strength, 1.0), 2.0)
	var away_weight: float = pow(maxf(away_strength, 1.0), 2.0)
	var away_part: float = clampf(
		away_weight / (home_weight + away_weight),
		MatchConstants.CROWD_AWAY_MIN_SHARE,
		MatchConstants.CROWD_AWAY_MAX_SHARE
	)
	var fans: float = 1.0 - MatchConstants.CROWD_NEUTRAL_SHARE
	return {
		"home": fans * (1.0 - away_part),
		"away": fans * away_part,
		"neutral": MatchConstants.CROWD_NEUTRAL_SHARE
	}

# One fan per cell: who he supports and what he wears.
static func build_fans(
	home_kit: Array[Color],
	away_kit: Array[Color],
	seat_shares: Dictionary,
	seed_value: int
) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var columns: int = MatchConstants.CROWD_TILE_COLUMNS
	var rows: int = MatchConstants.CROWD_TILE_ROWS
	# Supporters sit together: each section leans home or away around the overall share.
	var section_count: int = ceili(float(columns) / float(MatchConstants.CROWD_SECTION_COLUMNS))
	var section_away: Array[float] = []
	var away_share: float = float(seat_shares["away"])
	var neutral_share: float = float(seat_shares["neutral"])
	# Factors average to 1, so the overall away share is kept.
	var factors: Array[float] = []
	var factor_total: float = 0.0
	for _section: int in range(section_count):
		var factor: float = rng.randf_range(1.0 - MatchConstants.CROWD_SECTION_SPREAD, 1.0 + MatchConstants.CROWD_SECTION_SPREAD)
		factors.append(factor)
		factor_total += factor
	for factor: float in factors:
		section_away.append(clampf(
			away_share * factor * float(section_count) / factor_total,
			0.0,
			1.0 - neutral_share
		))
	var fans: Array[Dictionary] = []
	for row: int in range(rows):
		for column: int in range(columns):
			var section: int = column / MatchConstants.CROWD_SECTION_COLUMNS
			var roll: float = rng.randf()
			var side: String = "home"
			if roll < neutral_share:
				side = "neutral"
			elif roll < neutral_share + section_away[section]:
				side = "away"
			var shirt: Color
			match side:
				"home":
					shirt = home_kit[0] if rng.randf() >= MatchConstants.CROWD_SECONDARY_SHIRT_CHANCE else home_kit[1]
				"away":
					shirt = away_kit[0] if rng.randf() >= MatchConstants.CROWD_SECONDARY_SHIRT_CHANCE else away_kit[1]
				_:
					shirt = MatchConstants.CROWD_NEUTRAL_COLORS[rng.randi_range(0, MatchConstants.CROWD_NEUTRAL_COLORS.size() - 1)]
			fans.append({
				"row": row,
				"column": column,
				"side": side,
				"shirt": shirt,
				"skin": MatchConstants.CROWD_SKIN_COLORS[rng.randi_range(0, MatchConstants.CROWD_SKIN_COLORS.size() - 1)],
				"hair": rng.randf() < MatchConstants.CROWD_HAIR_CHANCE,
				"phase": rng.randi_range(0, MatchConstants.CROWD_FRAME_COUNT - 1),
				"cheers": rng.randf() < MatchConstants.CROWD_CHEER_CHANCE,
				"empty": rng.randf() < MatchConstants.CROWD_EMPTY_SEAT_CHANCE
			})
	return fans

# The crowd frames (in art pixels). In frame f the fans whose phase is f stand up a pixel and
# some raise their arms, so cycling the frames makes the crowd bob.
static func build_frames(fans: Array[Dictionary]) -> Array[Image]:
	var frames: Array[Image] = []
	var cell_w: int = MatchConstants.CROWD_CELL_W_ART_PX
	var cell_h: int = MatchConstants.CROWD_CELL_H_ART_PX
	var width: int = MatchConstants.CROWD_TILE_COLUMNS * cell_w
	var height: int = MatchConstants.CROWD_TILE_ROWS * cell_h
	for frame: int in range(MatchConstants.CROWD_FRAME_COUNT):
		var image: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
		image.fill(MatchConstants.CROWD_STAND_COLOR)
		for row: int in range(MatchConstants.CROWD_TILE_ROWS):
			# Concrete step under each row.
			image.fill_rect(Rect2i(0, row * cell_h + cell_h - 1, width, 1), MatchConstants.CROWD_STEP_COLOR)
		for fan: Dictionary in fans:
			if bool(fan["empty"]):
				continue
			var row: int = int(fan["row"])
			# Alternate rows sit half a seat across, so the crowd does not look like a grid.
			var x: int = int(fan["column"]) * cell_w + (2 if row % 2 == 1 else 0)
			var y: int = row * cell_h
			var up: bool = int(fan["phase"]) == frame
			var lift: int = 1 if up else 0
			_draw_fan(image, x, y + 1 - lift, fan, up and bool(fan["cheers"]))
		frames.append(image)
	return frames

static func _draw_fan(image: Image, x: int, y: int, fan: Dictionary, arms_up: bool) -> void:
	var shirt: Color = fan["shirt"]
	var skin: Color = fan["skin"]
	# Head 2 x 2 (hair on top), body 4 x 2.
	_put(image, x + 1, y, MatchConstants.CROWD_HAIR_COLOR if bool(fan["hair"]) else skin)
	_put(image, x + 2, y, MatchConstants.CROWD_HAIR_COLOR if bool(fan["hair"]) else skin)
	_put(image, x + 1, y + 1, skin)
	_put(image, x + 2, y + 1, skin)
	for dx: int in range(4):
		_put(image, x + dx, y + 2, shirt)
		_put(image, x + dx, y + 3, shirt.darkened(0.25))
	if arms_up:
		_put(image, x, y, shirt)
		_put(image, x, y + 1, shirt)
		_put(image, x + 3, y, shirt)
		_put(image, x + 3, y + 1, shirt)

static func _put(image: Image, x: int, y: int, color: Color) -> void:
	var width: int = image.get_width()
	var wrapped_x: int = posmod(x, width)
	if y < 0 or y >= image.get_height():
		return
	image.set_pixel(wrapped_x, y, color)

# Where the stands are, in pitch meters: behind each touchline and behind each dead-ball line,
# leaving room for the advertising boards nearest the pitch.
static func stand_rects_m() -> Array[Rect2]:
	var left: float = MatchConstants.LEFT_DEAD_BALL_LINE_M - MatchConstants.BACKDROP_MARGIN_M
	var right: float = MatchConstants.RIGHT_DEAD_BALL_LINE_M + MatchConstants.BACKDROP_MARGIN_M
	var top: float = MatchConstants.TOP_TOUCHLINE_M - MatchConstants.BACKDROP_MARGIN_M
	var bottom: float = MatchConstants.BOTTOM_TOUCHLINE_M + MatchConstants.BACKDROP_MARGIN_M
	var gap: float = MatchConstants.CROWD_PITCH_GAP_M
	var end_gap: float = MatchConstants.CROWD_END_GAP_M
	return [
		Rect2(left, top, right - left, (MatchConstants.TOP_TOUCHLINE_M - gap) - top),
		Rect2(left, MatchConstants.BOTTOM_TOUCHLINE_M + gap, right - left, bottom - (MatchConstants.BOTTOM_TOUCHLINE_M + gap)),
		Rect2(left, MatchConstants.TOP_TOUCHLINE_M - gap, (MatchConstants.LEFT_DEAD_BALL_LINE_M - end_gap) - left, MatchConstants.BOTTOM_TOUCHLINE_M - MatchConstants.TOP_TOUCHLINE_M + gap * 2.0),
		Rect2(MatchConstants.RIGHT_DEAD_BALL_LINE_M + end_gap, MatchConstants.TOP_TOUCHLINE_M - gap, right - (MatchConstants.RIGHT_DEAD_BALL_LINE_M + end_gap), MatchConstants.BOTTOM_TOUCHLINE_M - MatchConstants.TOP_TOUCHLINE_M + gap * 2.0)
	]
