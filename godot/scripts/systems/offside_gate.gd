class_name OffsideGate
extends RefCounted

# BRK-02 / INF-01 hook. M6 will replace this with the real ruck-offside check; in M4 joining
# is always allowed and no penalty is ever awarded.
func can_join(_player: RugbyPlayer, _breakdown: BreakdownModel) -> bool:
	return true
