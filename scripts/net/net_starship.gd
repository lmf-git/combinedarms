class_name NetStarship
extends Node
## The starship, one of it, on every machine in the session.
##
## Each machine stood its own on the pad and flew it alone: nobody else could
## see it, and every player sat in a different one in the same place. There is
## one now. One machine flies it -- the `keeper`, whoever was last in its seat
## -- and says where it is twenty times a second; on all the others the same
## ship, with the same inside to walk about in, is put where they are told
## (`Starship._follow`). So a passenger is aboard his own copy: his floor, his
## walls, his view of the planet going by are worked out on his own machine,
## and only the ship's way through space comes over the wire.
##
## What is sent is the ship's state in the planet's own numbers, not the
## world's. Two machines need not have their charts in the same place, and out
## of the air the ship is not at a place in the world at all (`Sim.space_frame`).
## For the same reason whoever and whatever is aboard goes over in the ship's
## frame: `HOLD` for a man on his feet in it, `SEAT` for the one flying it.
##
## The seat is the host's to give: two men sitting down at once are one pilot
## and one who is told it is taken. A pilot who gets up still keeps the ship --
## it needs somebody to fly it while it looks after itself -- until another
## takes the seat, or he leaves the session and the host has it.
##
## A child of `NetLink` (as "Starship"), so its RPCs have the same path on every
## peer. A client sends to the host, which passes it on.

## For `NetLink.net_foot`'s `in_hold_of`, where a player's id would be.
const HOLD := -1
const SEAT := -2
## Who keeps the ship and who is flying it is said again this often, for
## anyone who joined, or was still loading the match, when it changed.
const SAY := 1.0

var link: NetLink
## The peer whose machine flies it.
var keeper := 1
## The peer in its seat, or 0.
var pilot := 0
var _say_t := 0.0
var _asked := false
## Other players' things in the world put out of sight while this machine is in
## the space frame, where their places would be a few kilometres off the ship.
var _hidden: Array = []

func _init(l: NetLink) -> void:
	link = l
	name = "Starship"

func ship() -> Starship:
	if link.world == null:
		return null
	var r: Variant = link.world.get("rocket")
	return r as Starship if is_instance_valid(r) else null

func hold() -> Node3D:
	var s := ship()
	return s.hold_node() if s != null else null

## Whether this machine is the one that flies it.
func mine() -> bool:
	return not link.active or keeper == link.my_id

## A new match, or the end of the session: the host's, and nobody in it.
func reset() -> void:
	keeper = 1
	pilot = 0
	_asked = false
	_hidden.clear()

## The hold the man at this keyboard is on his feet in, if it is the ship's.
func frame_of_mine() -> Node3D:
	var w: Variant = link.world.get("walker") if link.world != null else null
	if is_instance_valid(w) and (w as Walker).frame != null and (w as Walker).frame_owner is Starship:
		return (w as Walker).frame
	return null

# ------------------------------------------------------------------ the seat
## He wants to sit down in it. True if he may, now; a client has to ask, and is
## put in the seat when the host says so (`_crew`).
func claim() -> bool:
	if not link.active or pilot == link.my_id:
		return true
	if pilot != 0:
		_taken()
		return false
	if link.is_host:
		_crew(link.my_id, link.my_id)
		_tell()
		return true
	_asked = true
	rpc_id(1, "net_seat", true)
	return false

## Up out of it.
func let_go() -> void:
	_asked = false
	if not link.active or pilot != link.my_id:
		return
	pilot = 0
	if link.is_host:
		_tell()
	else:
		rpc_id(1, "net_seat", false)

func _taken() -> void:
	Sim.report("%s is flying it" % link.name_of(pilot), Sim.Ev.BAD)

@rpc("any_peer", "call_remote", "reliable")
func net_seat(want: bool) -> void:
	if not link.is_host:
		return
	var id: int = multiplayer.get_remote_sender_id()
	if not want:
		if pilot == id:
			pilot = 0
			_tell()
	elif pilot == 0 or pilot == id:
		_crew(id, id)
		_tell()
	else:
		rpc_id(id, "net_crew", keeper, pilot)

## The host's word on it, to everybody.
func _tell() -> void:
	_say_t = 0.0
	rpc("net_crew", keeper, pilot)

@rpc("authority", "call_remote", "reliable")
func net_crew(k: int, p: int) -> void:
	_crew(k, p)

func _crew(k: int, p: int) -> void:
	var was: int = keeper
	keeper = k
	pilot = p
	var s := ship()
	if s == null:
		return
	if was != k and k != link.my_id:
		s.hand_over()
	if _asked and p != 0:
		_asked = false
		if p == link.my_id:
			link.world.missions.enter_rocket()
		else:
			_taken()
	elif s.occupied and p != link.my_id and s.alive:
		# somebody else has it by the host's word
		link.world.missions.leave_rocket()

## A player has gone: whatever he had is the host's.
func left(id: int) -> void:
	if not link.is_host or (id != keeper and id != pilot):
		return
	_crew(link.my_id if id == keeper else keeper, 0 if id == pilot else pilot)
	_tell()

# ------------------------------------------------------------- where it is
## Twenty times a second, from the machine that flies it (`NetLink._send`).
func publish(delta: float) -> void:
	var s := ship()
	if s == null:
		return
	if link.is_host:
		# he was in it before anybody joined
		if s.occupied and pilot == 0:
			_crew(link.my_id, link.my_id)
		_say_t += delta
		if _say_t >= SAY:
			_tell()
	if mine():
		_out(link.my_id, s.net_state())

func _out(who: int, state: Array) -> void:
	if not link.is_host:
		rpc_id(1, "net_ship", who, state)
		return
	for pid in multiplayer.get_peers():
		if pid != who:
			rpc_id(pid, "net_ship", who, state)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_ship(who: int, state: Array) -> void:
	var from: int = multiplayer.get_remote_sender_id()
	if link.is_host:
		# only from the one who has it: the last few from the one before him
		# arrive after it has changed hands
		if who != keeper or from != who:
			return
		_out(who, state)
	elif from != 1 or who != keeper or who == link.my_id:
		return
	var s := ship()
	if s != null and state.size() == Starship.NET_FIELDS:
		s.net_take(state)

# ------------------------------------------------------------------ the ramp
## Its switch is on the wall for anybody aboard: done by the machine that has
## the ship, and seen here when it says so.
func ask_ramp() -> void:
	if link.is_host:
		_ramp()
	else:
		rpc_id(1, "net_ramp")

@rpc("any_peer", "call_remote", "reliable")
func net_ramp() -> void:
	_ramp()

func _ramp() -> void:
	if mine():
		var s := ship()
		if s != null and s.alive:
			s.toggle_ramp()
	elif link.is_host:
		rpc_id(keeper, "net_ramp")

## The gear, the same way: worked by the machine that has the ship.
func ask_gear() -> void:
	if link.is_host:
		_gear()
	else:
		rpc_id(1, "net_gear")

@rpc("any_peer", "call_remote", "reliable")
func net_gear() -> void:
	_gear()

func _gear() -> void:
	if mine():
		var s := ship()
		if s != null and s.alive:
			s.toggle_gear()
	elif link.is_host:
		rpc_id(keeper, "net_gear")

# -------------------------------------------------------------- other people
## The machine the ship is seen out of the air from has the planet drawn round
## it: an aeroplane at its own place in the world would be hanging beside it.
func tick() -> void:
	if not Sim.space_frame:
		for n in _hidden:
			if is_instance_valid(n):
				(n as Node3D).visible = true
		_hidden.clear()
		return
	var h := hold()
	for d: Dictionary in [link.ghosts, link.veh_ghosts, link.ai_ghosts, link.foot_ghosts]:
		for id in d:
			var v: Variant = d[id]
			if not is_instance_valid(v) or not (v as Node3D).visible:
				continue
			var g := v as Node3D
			if bool(g.get_meta("net_ship", false)) or (h != null and h.is_ancestor_of(g)):
				continue
			g.visible = false
			_hidden.append(g)
