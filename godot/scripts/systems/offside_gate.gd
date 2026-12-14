class_name OffsideGate
extends RefCounted

# BRK-02 / INF-01 hook. Joining is always allowed (the RUCK action never silently fails); in a
# real match the M6 RefereeManager judges the join and penalises a player who joins from the
# opposition side of their team's ruck offside line. Dev modes have no referee attached.
var referee: RefereeManager

func can_join(_player: RugbyPlayer, _breakdown: BreakdownModel) -> bool:
	return true

func on_join(player: RugbyPlayer, breakdown: BreakdownSystem, position_m: Vector2) -> void:
	if referee != null:
		referee.on_join(player, breakdown, position_m)
