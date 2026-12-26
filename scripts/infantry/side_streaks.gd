class_name SideStreaks
extends RefCounted
## What the men of either side send for. `Killstreaks` is what a player earns and spends; this
## is the same list, earned and spent by everybody else. All of it was the player's alone:
## nothing ever came over the town that he had not called himself.
##
## A side's men earn together. Each kill that one of them or a crew of theirs makes is a step
## towards the next thing off the list -- which they are dealt, one after another, until
## all of it has been round, so that nothing is left out -- and the dearer it is on his
## ladder the more steps it takes, for a big side more than for a small one: something is sent for
## about once a minute whether there are six of them or sixteen. What a strike kills is no step
## to anything, or the side that was ahead would have the sky as well.
##
## It is used by what they know, which is where somebody has seen one of the others in the last few
## seconds (`CqbMatch._contacts`), and by a man who is alive and has a hand free; not onto their own.
## What comes then is what comes for the player (`Killstreaks.call_for`): from where that man stands,
## in as long, to be heard coming, run from, shot down or jammed.
##
## The host's business in a session. Not in a mission, where the story says what comes, nor on
## the range. `CqbMatch.ai_streaks` turns it off.

## It ends the match, for everybody: not theirs to send for.
const NOT_THEIRS := ["stratnuke"]
## Kills it takes in a side of `SIDE_OF` or fewer: so many, and so many more for each that it is up the ladder.
const STEP := 1.2
const STEP_UP := 0.22
const SIDE_OF := 5.0
## Nobody sends for anything in the first moments; and then not at once for the next thing.
const FIRST := 20.0
const GAP := Vector2(20.0, 32.0)
## What cannot be put to any use for this long is let go, and the next is on its way.
const PATIENCE := 45.0
## What comes out of the sky, whoever's it is, comes one at a time.
const HEAVY := ["mortar", "strike", "strafe", "carpet", "missile", "cruise", "wp", "heli", "chopper",
	"gunship", "tacnuke", "armour", "swarm"]
const APART := 8.0
## How old a sighting may be.
const FRESH := 7.0
## For what is put down on a place: how far round it the others are counted, how near it may be to
## their own, and how far off whoever sends for it is.
const PLACED := {"mortar": [24.0, 24.0, 30.0], "strike": [26.0, 26.0, 55.0],
	"missile": [28.0, 34.0, 45.0], "cruise": [16.0, 26.0, 40.0]}
## For what is laid along a line: how long, how near it may be to their own, how far off he is.
const LAID := {"strafe": [70.0, 12.0, 25.0], "carpet": [100.0, 24.0, 45.0], "wp": [80.0, 16.0, 30.0]}

var fight: CqbMatch = null
## By side: the kills towards the next, how many it takes, what it is, and what there is to be
## sent for and how long it has been waiting ([id, seconds]).
var kills := {0: 0, 1: 0}
var need := {0: 0, 1: 0}
var next := {0: "", 1: ""}
var ready := {0: [], 1: []}
## All that has been sent for, by side, for the harness.
var called := {0: [], 1: []}
## What came of the last call (`Killstreaks.Call.made`).
var made: Node = null
var _gap := {0: FIRST, 1: FIRST + 6.0}
var _apart := 0.0
var _t := 1.0
var _side := 0
## What each side has still to be dealt, kept from one match to the next.
static var _bag := {0: [], 1: []}

func _init(f: CqbMatch) -> void:
	fight = f

func on() -> bool:
	return CqbMatch.ai_streaks and not CqbMatch.scripted and not fight.range_mode and not NetLink.mirroring()

# ------------------------------------------------------------------- earning
## Somebody or something of side `lost` was put down by `by`.
func put_down(by: Node, lost: int) -> void:
	# (whoever is somebody's player has a ladder of his own)
	if by == null or by is StreakHand or by is Walker or by is NetMan or KillFeed.team_of(by) != 1 - lost \
			or not on() or fight.streaks.is_his(by):
		return
	var side: int = 1 - lost
	if String(next[side]) == "":
		_deal(side)
	kills[side] = int(kills[side]) + 1
	if int(kills[side]) >= int(need[side]):
		give(side, next[side])
		_deal(side)

## `side` has `id` to send for.
func give(side: int, id: String) -> void:
	(ready[side] as Array).append([id, 0.0])

func _deal(side: int) -> void:
	var bag: Array = _bag[side]
	if bag.is_empty():
		for k in Killstreaks.STREAK_POOL:
			if not NOT_THEIRS.has(String(k["id"])):
				bag.append(k)
		bag.shuffle()
	var it: Dictionary = bag.pop_back()
	next[side] = String(it["id"])
	kills[side] = 0
	need[side] = maxi(roundi((STEP + STEP_UP * float(it["at"]))
		* maxf(float(CqbMatch.side_size(side)) / SIDE_OF, 1.0)), 1)

# ------------------------------------------------------------------ spending
func tick(delta: float) -> void:
	if not on():
		return
	_apart = maxf(_apart - delta, 0.0)
	for s: int in ready:
		_gap[s] = maxf(float(_gap[s]) - delta, 0.0)
		for r: Array in ready[s]:
			r[1] = float(r[1]) + delta
	_t -= delta
	if _t <= 0.0:
		# one side and then the other
		_t = 0.6
		_side = 1 - _side
		_look(_side)

func _look(side: int) -> void:
	var have: Array = ready[side]
	if have.is_empty() or float(_gap[side]) > 0.0:
		return
	for r: Array in have.duplicate():
		var id: String = r[0]
		if Killstreaks.AIR_STREAKS.has(id) and float(Killstreaks.jammed[side]) > 0.0:
			r[1] = 0.0               # not while they are jammed: it will keep
			continue
		if HEAVY.has(id) and _apart > 0.0:
			continue
		if _use(side, id):
			have.erase(r)
			(called[side] as Array).append(id)
			_gap[side] = randf_range(GAP.x, GAP.y)
			if HEAVY.has(id):
				_apart = APART
			return
		if float(r[1]) > PATIENCE:
			have.erase(r)

## `id` sent for, if there is somebody to send for it and somewhere to put it.
func _use(side: int, id: String) -> bool:
	var ks: Killstreaks = fight.streaks
	match id:
		"uav":
			return float(ks.uav_left[side]) <= 0.0 and _send(side, id, _anyone(side))
		"cuav":
			return float(Killstreaks.jammed[1 - side]) <= 0.0 and _send(side, id, _anyone(side))
		"emp":
			return _send(side, id, _anyone(side))
		"gunship":
			return _send(side, "spectre", _anyone(side))
		"heli", "chopper":
			return ks.streak_helis().size() < 3 and _send(side, id, _anyone(side))
		"mortar", "strike", "missile", "cruise":
			return _on_them(side, id)
		"strafe", "carpet", "wp":
			return _down_a_line(side, id)
		"smoke":
			return _in_between(side)
		"supply", "vest":
			return _to_our_own(side, id)
		"dogs", "swarm":
			return _let_loose(side, id)
		"sentry", "hmg":
			return _set_up(side, id)
		"tacnuke":
			return _the_bomb(side)
		"armour":
			return _a_tank(side)
		"jugg":
			return _the_suit(side)
	return false

## `which` called in by `who` at `at`, with `x` as `Killstreaks._as_told` has it. `yaw`: which way he
## is looking, if that is not the way he happens to be.
func _send(side: int, which: String, who: Soldier, at := Vector3.INF, x := {}, yaw := INF) -> bool:
	made = null
	if who == null:
		return false
	var c := Killstreaks.Call.new()
	c.side = side
	c.by = fight.streaks.hand(side, who.callsign)
	c.from = who.global_position
	c.yaw = yaw if is_finite(yaw) else who.yaw
	if not fight.streaks.call_for(c, which, at if at != Vector3.INF else who.global_position, x):
		return false
	made = c.made
	Killstreaks.tell_of(side, who.callsign, which)
	return true

# -------------------------------------------------------------- who and where
## The men of a side who could send for something.
func _men(side: int) -> Array[Soldier]:
	var out: Array[Soldier] = []
	for n in fight.friends_of(side):
		if is_instance_valid(n) and n is Soldier and (n as Soldier).has_a_hand():
			out.append(n)
	return out

func _anyone(side: int) -> Soldier:
	var men := _men(side)
	return men[randi() % men.size()] if not men.is_empty() else null

## The nearest of them to `at` who is no nearer to it than `off`.
func _whoever(side: int, at: Vector3, off: float) -> Soldier:
	var best: Soldier = null
	var bd := INF
	for s in _men(side):
		var d: float = _flat(s.global_position, at)
		if d >= off and d < bd:
			bd = d
			best = s
	return best

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## How far `p` is from the line `a` to `b`, over the ground.
static func _off_line(p: Vector3, a: Vector3, b: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z)))

## Where the side knows the others to be.
func _known(side: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c in fight._contacts[side]:
		if float(c[1]) < FRESH:
			out.append(c[0])
	return out

## Is there nobody of `side`'s, and none of its armour, within `r` of the line `a` to `b`?
func _clear_of_ours(side: int, a: Vector3, b: Vector3, r: float) -> bool:
	for n in fight.friends_of(side):
		if is_instance_valid(n) and n.is_alive() and _off_line((n as Node3D).global_position, a, b) < r:
			return false
	for t in fight.armour_of(side):
		if _off_line(t.global_position, a, b) < r + 4.0:
			return false
	return true

# ---------------------------------------------------------------- one by one
## On whichever of the places they know of has the most of them about it.
func _on_them(side: int, id: String) -> bool:
	var how: Array = PLACED[id]
	var them := _known(side)
	var best := Vector3.INF
	var most := 0.0
	for p in them:
		if not _clear_of_ours(side, p, p, float(how[1])):
			continue
		var n: float = randf() * 0.9
		for q in them:
			if _flat(p, q) < float(how[0]):
				n += 1.0
		if n > most:
			most = n
			best = p
	return best != Vector3.INF and _send(side, id + "_at", _whoever(side, best, float(how[2])), best)

## Along one street or the other through one of those places: the one with the most of them
## along it.
func _down_a_line(side: int, id: String) -> bool:
	var how: Array = LAID[id]
	var them := _known(side)
	var half: float = float(how[0]) * 0.5
	var from := Vector3.INF
	var to := Vector3.INF
	var most := 0.0
	for p in them:
		for way: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var a: Vector3 = p - way * half
			var b: Vector3 = p + way * half
			if not _clear_of_ours(side, a, b, float(how[1])):
				continue
			var n: float = randf() * 0.9
			for q in them:
				if _off_line(q, a, b) < 14.0:
					n += 1.0
			if n > most:
				most = n
				var turned: bool = randf() < 0.5
				from = b if turned else a
				to = a if turned else b
	if from == Vector3.INF:
		return false
	return _send(side, id + "_at", _whoever(side, from.lerp(to, 0.5), float(how[2])), to, {id: from})

## Smoke across the way between some of theirs and whoever they are up against.
func _in_between(side: int) -> bool:
	for p in _known(side):
		var at := Vector3.ZERO
		var n := 0
		for s in _men(side):
			var d: float = _flat(s.global_position, p)
			if d > 24.0 and d < 85.0:
				at += s.global_position
				n += 1
		if n < 2:
			continue
		at /= float(n)
		var way := Vector3(p.x - at.x, 0.0, p.z - at.z)
		if way.length() < 20.0:
			continue
		var over: Vector3 = way.normalized().cross(Vector3.UP) * 28.0
		var mid: Vector3 = at + way * 0.5
		return _send(side, "smoke_at", _whoever(side, at, 0.0), mid + over, {"smoke": mid - over})
	return false

## A crate to those of its own who are the most in want of it, out of doors and out of sight of the others.
func _to_our_own(side: int, id: String) -> bool:
	var want := {}
	for s in _men(side):
		var n := 0.0
		if id == "vest":
			n = 1.0 if s.armour < 20.0 else 0.0
		else:
			n = (1.0 if s.health < 60.0 else 0.0) + (1.0 if s.is_short() else 0.0)
		var ft: int = fight.fireteam_of(s)
		want[ft] = float(want.get(ft, 0.0)) + n
	var them := _known(side)
	var best := Vector3.INF
	var most := 0.5
	for ft: int in want:
		if float(want[ft]) <= most:
			continue
		var at: Vector3 = fight.free_near(fight._middle_of(side, ft))
		if at == Vector3.INF or fight.indoors(at) or them.any(func(p: Vector3) -> bool: return _flat(p, at) < 30.0):
			continue
		most = float(want[ft])
		best = at
	return best != Vector3.INF and _send(side, id + "_at", _whoever(side, best, 0.0), best)

## Dogs and drones, from as near the others as anybody is; the drones only at somebody who has no
## roof over him.
func _let_loose(side: int, id: String) -> bool:
	for p in _known(side):
		if id == "swarm" and fight.indoors(p):
			continue
		var who := _whoever(side, p, 12.0)
		if who != null and _flat(who.global_position, p) < 110.0:
			return _send(side, id, who)
	return false

## A gun put down by somebody who has the others in front of him and a clear way to them for
## it; and the heavy one he gets on himself.
func _set_up(side: int, id: String) -> bool:
	var tries := 4
	var them := _known(side)
	var men := _men(side)
	men.shuffle()
	for s in men:
		if s.launcher != "" or s.suited or s.health < 50.0 or fight.indoors(s.global_position):
			continue
		for p in them:
			var d: float = _flat(s.global_position, p)
			if d < 22.0 or d > 95.0:
				continue
			var way: Vector3 = Vector3(p.x - s.global_position.x, 0.0, p.z - s.global_position.z).normalized()
			tries -= 1
			if Firearm.can_see(s.global_position + way * 1.6 + Vector3(0.0, 1.3, 0.0), p + Vector3(0.0, 1.4, 0.0)) \
					and _send(side, id, s, Vector3.INF, {}, atan2(-way.x, -way.z)):
				if id == "hmg" and made is GunPost:
					s.man_post(made as GunPost)
				return true
			if tries <= 0:
				return false
	return false

## The small warhead: on three of them or more, with next to none of its own near enough to go with them
## and no player of its own anywhere near.
func _the_bomb(side: int) -> bool:
	var r: float = Killstreaks.TAC_LETHAL
	var them := _known(side)
	for p in them:
		var n := 0
		for q in them:
			if _flat(p, q) < r * 0.7:
				n += 1
		if n < 3:
			continue
		var ours := 0
		for m in fight.friends_of(side):
			if not is_instance_valid(m) or not m.is_alive():
				continue
			var d: float = _flat((m as Node3D).global_position, p)
			if d < r * 1.1:
				ours += 1
			if d < r * 1.7 and not (m is Soldier):
				ours += 99
		if ours <= 2 and _send(side, "tacnuke_at", _whoever(side, p, r * 1.15), p):
			Sim.report("TACTICAL NUKE inbound — twelve seconds, get eighty metres clear of the mark", Sim.Ev.BAD)
			return true
	return false

## A tank at its own end of the town, crewed, if it has not enough of them as it is.
func _a_tank(side: int) -> bool:
	if fight.armour_of(side).size() >= 3:
		return false
	var c := Vector3(fight.centre.x, fight._ground(fight.centre.x, fight.centre.y), fight.centre.y)
	var at: Vector3 = fight.world.street_fight._cqb_vehicle_spot(c, side)
	if not _send(side, "armour_at", _anyone(side), at, {}, 0.0 if NetLink.local_team(side) == 0 else PI):
		return false
	if made is VehicleDrop:
		fight.tank_came((made as VehicleDrop).vehicle)
	return true

## Somebody who is up and about gets into it where he stands. One a side.
func _the_suit(side: int) -> bool:
	var who: Soldier = null
	for s in _men(side):
		if s.suited:
			return false
		if s.launcher == "" and s.health > 60.0 and (who == null or s.state == Soldier.FIGHT):
			who = s
	if who == null:
		return false
	who.suit_up()
	Killstreaks.tell_of(side, who.callsign, "jugg")
	return true
