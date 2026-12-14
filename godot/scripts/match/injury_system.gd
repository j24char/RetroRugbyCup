class_name InjurySystem
extends RefCounted

# M7 collision injuries (PRD 7.15, INJ-01..07). Collisions are tackles (TKL-06, via
# TackleSystem.collision) and head-on bumps between opposing standing players inside
# INJ_CONTACT_M. A collision qualifies when both players are moving almost straight at each
# other (dot < INJ_COLLISION_DOT) and their Strength differs by INJ_STRENGTH_DIFF or more; the
# weaker player rolls 55% nothing / 30% Minor Knock / 15% Match Injury. A Match Injury takes the
# player out of play at once; MatchFlow asks for the substitution at the next whistle. Own seeded
# RNG (match seed + INJ_RNG_SEED_OFFSET).

signal injury_occurred(info: Dictionary)

const RESULT_NONE: String = "none"
const RESULT_MINOR: String = "minor_knock"
const RESULT_MATCH: String = "match_injury"

var controller: MatchController
var enabled: bool = false
var world_cup: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var pair_cooldown: Dictionary = {}
# Players with a Match Injury not yet substituted, per team (in the order they happened).
var pending: Dictionary = {"home": [], "away": []}
var events: Array[Dictionary] = []
# Fixtures: force the next qualifying collision's result ("none" | "minor_knock" | "match_injury").
var force_next: String = ""
# Fixtures: false = only scripted injuries (inflict / force_next), no random collision rolls.
var auto_rolls: bool = true
# INJ-06: matches missed per injured player id (World Cup only).
var injury_matches: Dictionary = {}

func configure(match_controller: MatchController) -> void:
	controller = match_controller
	controller.flow.tackle_system.collision.connect(_on_tackle_collision)

func start(seed_value: int, world_cup_mode: bool) -> void:
	enabled = true
	world_cup = world_cup_mode
	rng.seed = seed_value + MatchConstants.INJ_RNG_SEED_OFFSET
	pair_cooldown.clear()
	pending = {"home": [], "away": []}
	events.clear()
	force_next = ""
	auto_rolls = true
	injury_matches.clear()

func stop() -> void:
	enabled = false

static func qualifies(velocity_a_mps: Vector2, velocity_b_mps: Vector2, strength_a: float, strength_b: float) -> bool:
	if velocity_a_mps.length() < MatchConstants.INJ_MIN_SPEED_MPS or velocity_b_mps.length() < MatchConstants.INJ_MIN_SPEED_MPS:
		return false
	if velocity_a_mps.normalized().dot(velocity_b_mps.normalized()) >= MatchConstants.INJ_COLLISION_DOT:
		return false
	return absf(strength_a - strength_b) >= MatchConstants.INJ_STRENGTH_DIFF

# INJ-02: 55 / 30 / 15.
static func result_for_roll(roll: float) -> String:
	if roll < MatchConstants.INJ_ROLL_NONE:
		return RESULT_NONE
	# Snapped so 0.55 + 0.30 is exactly the 0.85 boundary (no float drift).
	if roll < snappedf(MatchConstants.INJ_ROLL_NONE + MatchConstants.INJ_ROLL_MINOR, 0.000001):
		return RESULT_MINOR
	return RESULT_MATCH

# INJ-06: 1, 2 or 3 matches with 60 / 30 / 10%.
static func severity_for_roll(roll: float) -> int:
	var cumulative: float = 0.0
	for index: int in range(MatchConstants.INJ_SEVERITY.size()):
		cumulative += MatchConstants.INJ_SEVERITY[index]
		if roll < cumulative:
			return index + 1
	return MatchConstants.INJ_SEVERITY.size()

static func velocity_mps(player: RugbyPlayer) -> Vector2:
	return Vector2(player.velocity.x / MatchConstants.PX_PER_METER_X, player.velocity.y / MatchConstants.PX_PER_METER_Y)

func _on_tackle_collision(payload: Dictionary) -> void:
	if not enabled:
		return
	var tackler: RugbyPlayer = _player_by_name(str(payload.get("tackler_id", "")))
	var carrier: RugbyPlayer = _player_by_name(str(payload.get("carrier_id", "")))
	if tackler == null or carrier == null:
		return
	check_collision(tackler, carrier, payload.get("tackler_velocity_mps", Vector2.ZERO), payload.get("carrier_velocity_mps", Vector2.ZERO), "tackle")

func _player_by_name(identifier: String) -> RugbyPlayer:
	for player: RugbyPlayer in controller.players:
		if str(player.name) == identifier:
			return player
	return null

# Per live tick: head-on bumps between opposing standing players (pairs on a cooldown).
func step(tick: int) -> void:
	if not enabled:
		return
	var home: Array[RugbyPlayer] = controller.home_team.players
	var away: Array[RugbyPlayer] = controller.away_team.players
	for a: RugbyPlayer in home:
		if a.off_field or a.is_injured or not a.is_standing_unbound():
			continue
		for b: RugbyPlayer in away:
			if b.off_field or b.is_injured or not b.is_standing_unbound():
				continue
			if a.position_m().distance_to(b.position_m()) > MatchConstants.INJ_CONTACT_M:
				continue
			var key: String = "%s|%s" % [a.name, b.name]
			if int(pair_cooldown.get(key, -1000000)) > tick:
				continue
			pair_cooldown[key] = tick + SimTicks.from_seconds(MatchConstants.INJ_PAIR_COOLDOWN_S)
			check_collision(a, b, velocity_mps(a), velocity_mps(b), "collision")

func check_collision(a: RugbyPlayer, b: RugbyPlayer, velocity_a: Vector2, velocity_b: Vector2, kind: String) -> String:
	if not enabled:
		return RESULT_NONE
	var strength_a: float = float(a.player_definition.strength)
	var strength_b: float = float(b.player_definition.strength)
	var forced: bool = not force_next.is_empty()
	if not forced and (not auto_rolls or not qualifies(velocity_a, velocity_b, strength_a, strength_b)):
		return RESULT_NONE
	var victim: RugbyPlayer = a if strength_a < strength_b else b
	var roll: float = rng.randf()
	var result: String = result_for_roll(roll)
	if forced:
		result = force_next
		force_next = ""
	return inflict(victim, result, kind, roll)

# Applies an injury result to a player (collision outcome, or scripted in fixtures).
func inflict(victim: RugbyPlayer, result: String, kind: String = "scripted", roll: float = -1.0) -> String:
	if not enabled or victim == null or victim.off_field:
		return RESULT_NONE
	var info: Dictionary = {"player": victim, "id": victim.player_definition.id, "team": victim.team_side, "result": result, "kind": kind, "roll": roll, "tick": controller.simulation_tick}
	match result:
		RESULT_MINOR:
			victim.apply_minor_knock()
		RESULT_MATCH:
			_match_injury(victim, info)
	if result != RESULT_NONE:
		events.append(info)
		injury_occurred.emit(info)
	return result

func _match_injury(victim: RugbyPlayer, info: Dictionary) -> void:
	if world_cup:
		var matches: int = severity_for_roll(rng.randf())
		injury_matches[victim.player_definition.id] = matches
		info["matches"] = matches
	if controller.ball.carrier == victim:
		# The ball goes loose where he falls (not a knock-on: it is dropped, not knocked forward).
		controller.ball.drop_at(victim.global_position, Vector2.ZERO)
		controller.hold_pickup_cooldown()
	if controller.flow.breakdown.active and (victim == controller.flow.breakdown.tackled or victim == controller.flow.breakdown.tackler or controller.flow.breakdown.bound_players.has(victim)):
		# Stays part of the breakdown until it resolves; marked injured now.
		victim.is_injured = true
	else:
		victim.injure_down()
	(pending[victim.team_side] as Array).append(victim)

# After a breakdown resolves, injured participants go down properly.
func settle_injured() -> void:
	for team: String in ["home", "away"]:
		for player: RugbyPlayer in pending[team]:
			if is_instance_valid(player) and player.is_injured and player.state != PlayerStates.INJURED_DOWN and not player.off_field and not PlayerStates.is_grounded(player.state) and not PlayerStates.is_bound(player.state):
				player.injure_down()

func has_pending(team: String) -> bool:
	return not (pending[team] as Array).is_empty()

func clear_pending(player: RugbyPlayer) -> void:
	for team: String in ["home", "away"]:
		(pending[team] as Array).erase(player)
