class_name DevDefenderBehavior
extends RefCounted

# TEMPORARY (M4 dev only, replaced by real AI in M7): listed defenders chase the carrier and
# attempt a tackle once they have been inside TACKLE_RADIUS for the reaction delay.

var defenders: Array[RugbyPlayer] = []
var reaction_ticks: int = SimTicks.from_seconds(MatchConstants.DEV_DEFENDER_REACTION_S)
var chase_speed_ratio: float = MatchConstants.DEV_DEFENDER_CHASE_SPEED_RATIO
# Soak/autopilot only: also drive the user-controlled defender (stands in for user input).
var drive_controlled: bool = false
var _in_range_since: Dictionary = {}

func configure(defender_list: Array[RugbyPlayer], reaction_s: float = MatchConstants.DEV_DEFENDER_REACTION_S) -> void:
	defenders = defender_list.duplicate()
	reaction_ticks = SimTicks.from_seconds(reaction_s)
	_in_range_since.clear()

func reset() -> void:
	_in_range_since.clear()

func update(flow: TackleBreakdownFlow, tick: int) -> void:
	var carrier: RugbyPlayer = flow.current_carrier()
	for defender: RugbyPlayer in defenders:
		if defender == flow.controller.controlled_player and not drive_controlled:
			continue
		if carrier == null or carrier.team_side == defender.team_side or not defender.can_tackle():
			if defender.state != PlayerStates.TACKLING:
				defender.set_move_command(Vector2.ZERO, 0.0)
			_in_range_since.erase(defender.name)
			continue
		var offset: Vector2 = carrier.global_position - defender.global_position
		defender.set_move_command(offset.normalized(), chase_speed_ratio)
		var distance_m: float = defender.position_m().distance_to(carrier.position_m())
		# The reaction clock starts once the carrier is within the engage radius, so a head-on
		# closing speed does not let the carrier slip through the tackle radius untouched.
		if distance_m > MatchConstants.DEV_DEFENDER_ENGAGE_RADIUS_M:
			_in_range_since.erase(defender.name)
			continue
		if not _in_range_since.has(defender.name):
			_in_range_since[defender.name] = tick
		if distance_m <= MatchConstants.TACKLE_RADIUS_M and tick - int(_in_range_since[defender.name]) >= reaction_ticks:
			if flow.start_tackle(defender, carrier, tick):
				_in_range_since.clear()
				return
