class_name StreakHand
extends Node
## Whoever called a strike in, for as long as anything of it may still kill somebody.
##
## By the time it lands the man who called it may be dead and gone, or, if it was the
## player of this machine, have climbed into something. So this is told off for the kills
## instead, and stays with the match: `Killstreaks.whose` says who it stands for. (And it
## stands nowhere: whoever is left alive by a bomb has been told where the bomb came down,
## not where the man is who asked for it.)

var team := 0
## His name in the kill feed; "" for the player of this machine.
var callsign := ""
## The player of another machine he is, in a session; 0 if he is not.
var peer := 0

func display_name() -> String:
	if callsign != "":
		return callsign
	return Sim.net.name_of(Sim.net.my_id) if Sim.net != null and Sim.net.active else "YOU"
