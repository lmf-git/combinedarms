class_name HoldSpace
extends RefCounted
## The inside of an aircraft -- a hold, a flight deck, a cabin -- as one space
## that everything in it asks the same questions of: a man walking in it
## (`Walker._step_in_frame`), a grenade thrown down its length
## (`Firearm.Frag`) and a round fired in it (`Tracer`). They each had their
## own idea of where its walls were: the man had the floors, the grenade a
## copy of them that differed at the stairs (a grenade thrown from the flight
## deck stuck in the doorway at the top of them), and a round had none at all
## and went through the sides into the sky.
##
## In the hold node's own frame: y up off the hold floor, -z forward. The
## floors are its `walk` zones, the things standing on them its `solid`
## boxes, the ceiling the fuselage over them (`FlightDeck.roof_at`); the way
## out is the open ramp at the back and an open door in the side (`exit`).

## What is at a point: nothing to stop anything, the inside of a wall (floor,
## side, roof, crate), or outside the aircraft altogether.
enum { CLOSED, OPEN, OUT }

## How far the walk zones are kept off the walls for a man's body. A round or
## a grenade goes right up to them.
const BODY := 0.35

## The floor at `p` for a man whose feet are at `y` and who is `r` wide, or
## -INF where he cannot be: outside every floor, against the side of a step
## too high to take (`step`), or inside something standing there.
static func floor_at(hold: Node3D, owner: Node, p: Vector3, y: float, r: float, step: float) -> float:
	var best := -INF
	for zd in hold.get_meta("walk", []):
		var z: Dictionary = zd
		if p.x < float(z["x0"]) or p.x > float(z["x1"]) or p.z < float(z["z0"]) or p.z > float(z["z1"]):
			continue
		var span: float = maxf(float(z["z1"]) - float(z["z0"]), 0.001)
		var f: float = lerpf(float(z["y0"]), float(z["y1"]), (p.z - float(z["z0"])) / span)
		if f > y + step:
			# the side of a stair, at his height: a wall, not a way under it
			if f < y + 1.9:
				return -INF
			continue
		best = maxf(best, f)
	if best == -INF:
		return -INF
	# no way in under a ceiling lower than he can bend to -- except through
	# a doorway cut in the side, which is as high as a door
	var in_door: bool = _in_door(hold, p)
	if not in_door and FlightDeck.roof_at(hold, p) - best < 1.40:
		return -INF
	# and the doorway is a wall with the door shut in it
	if in_door and p.x < -hold.get_meta("half", Vector3.ONE).x - 0.02 and not _door_open(owner):
		return -INF
	for sd in hold.get_meta("solid", []):
		var c: Vector3 = sd[0]
		var sz: Vector3 = sd[1]
		if absf(p.x - c.x) < sz.x * 0.5 + r and absf(p.z - c.z) < sz.z * 0.5 + r \
				and c.y + sz.y * 0.5 > best + 0.35 and c.y - sz.y * 0.5 < best + 1.7:
			return -INF
	return best

static func _in_door(hold: Node3D, p: Vector3) -> bool:
	if not hold.has_meta("exit"):
		return false
	var ex: Dictionary = hold.get_meta("exit")
	var half: Vector3 = hold.get_meta("half", Vector3.ONE)
	return p.z > float(ex["z0"]) and p.z < float(ex["z1"]) and p.x < -half.x + 0.7

static func _door_open(owner: Node) -> bool:
	return is_instance_valid(owner) and bool(owner.get("cabin_door_open"))

static func _ramp_open(owner: Node) -> bool:
	return is_instance_valid(owner) and bool(owner.get("ramp_open"))

## What is at `p`, for something with no body to speak of: a round, a
## grenade. The floors run out to the walls (the man is kept `BODY` off
## them); over a floor and under the roof and outside anything standing there
## is open; off the end of the open ramp or out of the open door is outside.
static func at(hold: Node3D, owner: Node, p: Vector3) -> int:
	var half: Vector3 = hold.get_meta("half", Vector3(2.0, 2.2, 6.0))
	# the back: the ramp, open or shut
	if p.z > half.z:
		if not _ramp_open(owner):
			return CLOSED
		var run: float = float(hold.get_meta("ramp_len", half.z * 0.62))
		var tilt: float = Walker._ramp_tilt(hold, float(owner.get("ramp_anim")))
		var ry: float = -(p.z - half.z) * tan(tilt)
		if p.z > half.z + run or absf(p.x) > Walker._ramp_half(hold, (p.z - half.z) / run, half.x) + 0.3:
			return OUT
		if p.y < ry:
			return CLOSED
		# and no higher than the end of the hold's ceiling: up there is the
		# tail, not the open air behind the ramp
		var cap: float = FlightDeck.roof_at(hold, Vector3(p.x, p.y, half.z - 0.1))
		return CLOSED if cap < INF and p.y > cap else OPEN
	# out of an open side door
	if hold.has_meta("exit") and _in_door(hold, p):
		var ex: Dictionary = hold.get_meta("exit")
		if p.x < -half.x - 0.02:
			if not _door_open(owner):
				return CLOSED
			if p.x < float(ex["x"]):
				return OUT
	var best := -INF
	for zd in hold.get_meta("walk", []):
		var z: Dictionary = zd
		# (an end that is open to the next floor is not carried on past it)
		var pad: float = float(z.get("pad", BODY))
		if p.x < float(z["x0"]) - BODY or p.x > float(z["x1"]) + BODY \
				or p.z < float(z["z0"]) - pad or p.z > float(z["z1"]) + pad:
			continue
		# a room with a ceiling of its own is only as high as that
		if p.y > float(z.get("top", INF)):
			continue
		var span: float = maxf(float(z["z1"]) - float(z["z0"]), 0.001)
		var f: float = lerpf(float(z["y0"]), float(z["y1"]), clampf((p.z - float(z["z0"])) / span, 0.0, 1.0))
		if f <= p.y:
			best = maxf(best, f)
	if best == -INF:
		return CLOSED
	if p.y > FlightDeck.roof_at(hold, p):
		return CLOSED
	for sd in hold.get_meta("solid", []):
		var c: Vector3 = sd[0]
		var sz: Vector3 = sd[1]
		if absf(p.x - c.x) < sz.x * 0.5 and absf(p.z - c.z) < sz.z * 0.5 and absf(p.y - c.y) < sz.y * 0.5:
			return CLOSED
	return OPEN

## Along `a` to `b` (both in the hold's frame), from a point that is open:
## {"t": how far along the first wall is (1 for none), "n": the face it met,
## "out": it left the aircraft before meeting one}. From a point that is not
## open nothing is known and t is 1.
const STEP := 0.06

static func segment(hold: Node3D, owner: Node, a: Vector3, b: Vector3) -> Dictionary:
	var res := {"t": 1.0, "n": Vector3.ZERO, "out": false}
	if at(hold, owner, a) != OPEN:
		return res
	var span: float = a.distance_to(b)
	var n: int = clampi(int(ceil(span / STEP)), 1, 1500)
	var prev := a
	for i in range(1, n + 1):
		var t: float = float(i) / float(n)
		var q: Vector3 = a.lerp(b, t)
		var s: int = at(hold, owner, q)
		if s == OUT:
			res["t"] = t
			res["out"] = true
			return res
		if s == CLOSED:
			res["t"] = float(i - 1) / float(n)
			res["n"] = _face(hold, owner, prev, q)
			return res
		prev = q
	return res

## Which way the face between an open `p` and a closed `q` looks: the axis
## whose step alone shut it.
static func _face(hold: Node3D, owner: Node, p: Vector3, q: Vector3) -> Vector3:
	for ax in [1, 0, 2]:
		var r := q
		r[ax] = p[ax]
		if at(hold, owner, r) == OPEN:
			var nv := Vector3.ZERO
			nv[ax] = signf(p[ax] - q[ax]) if p[ax] != q[ax] else 1.0
			return nv
	return (p - q).normalized() if p != q else Vector3.UP
