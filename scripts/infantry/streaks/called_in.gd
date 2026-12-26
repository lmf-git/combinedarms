class_name CalledIn
extends Node3D
## Whatever comes of a killstreak and goes off: the runs over the town and what they let
## go, the mortars' rounds, the cruise missile, the small drones, the fire. Whose it is, who
## is told off for whoever it kills, and whether it is only there to be looked at.

## The fight it was called in on; null for one that was lit or thrown outside any.
var arena: CqbMatch = null
## The side that called it, in this machine's frame: the one it is not meant for.
var team := 0
## Who whatever it kills is put down to: see `StreakHand`.
var owner_node: Node = null
## A picture of one that was called on another machine: it flies and goes off here as it
## does there, and hurts nobody. See `Killstreaks.call_picture`.
var picture := false

## `n` comes of this one: called by the same man, for the same side.
func pass_on(n: CalledIn) -> void:
	n.arena = arena
	n.team = team
	n.owner_node = owner_node
	n.picture = picture
