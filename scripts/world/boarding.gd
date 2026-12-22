class_name Boarding
extends RefCounted
## One man getting into one aircraft: the way in that aircraft really has,
## walked, climbed and sat down in.
##
## Everything is in the aircraft's own frame, and the man is its child, so the
## same thing serves on the apron and in the seat of one that is flying. The
## way in is read off the airframe: an airliner's stairs, door and aisle, a
## freighter's ramp, hold and flight deck stairs, a light aeroplane's side
## door, a fighter's ladder and sill. Inside, the way is found over the same
## floors and round the same things a man walks (`HoldSpace.floor_at`).
##
## On his feet he is walked by `Pilot.animate`. Climbing, stepping over and
## sitting he is keyed: where his hips, feet and hands are at each moment
## (`Pilot.pose_keyed` reaches them), so his weight goes down onto the seat
## with his feet on the floor instead of sliding into it already sat.

const WALK := 1.7
const JOG := 3.3
const HIP := 0.92
const RUNG := 0.30

var jet: Aircraft
var pilot: Pilot
var cam: Camera3D
var done := false

var _legs: Array = []
var _i := 0
var _t := 0.0                    # into this leg: metres walked, or seconds
var _keys: Array = []
var _inside: Node3D = null
var _ramp_was := false
var _kind := ""
var _seat := Vector3.ZERO        # his hips, sat
var _ground := 0.0               # the apron, in the aircraft's frame
var _trail: Array = []
var _shot := ""
var _cam_at := Vector3.INF
var _look := Vector3.ZERO
var _clock := 0.0

## `from`: where he is, in the world; INF for the walk out from the line.
## `aboard`: he is inside it already, stood up out of his seat.
func _init(j: Aircraft, p: Pilot, c: Camera3D, from: Vector3, aboard: bool) -> void:
	jet = j
	pilot = p
	cam = c
	_seat = jet.seat_offset()
	_inside = jet.interior()
	var o: Vector3 = jet.global_position
	_ground = jet.to_local(Vector3(o.x, Sim.height_at(o.x, o.z), o.z)).y
	var sh: Dictionary = jet.spec.get("shape", {})
	if _inside != null and _inside.has_meta("exit"):
		_kind = "stairs"
	elif _inside != null:
		_kind = "ramp"
	elif (sh.get("windows", {}) as Dictionary).has("door"):
		_kind = "side"
	else:
		_kind = "ladder"
	var start: Vector3 = jet.to_local(from) if from != Vector3.INF else Vector3.INF
	if aboard and _inside != null:
		_aisle(_inside.to_local(from), "deck")
		_legs.append({"k": "deck", "cam": "deck"})
	else:
		call("_by_" + _kind, start)
	var first: Vector3 = ((_legs[0]["pts"] as Array)[0]) if _legs[0].has("pts") else _seat
	pilot.position = first
	_step(0.0)

func finish() -> void:
	if not is_instance_valid(jet):
		return
	if _kind == "ramp" and jet.on_ground:
		jet.ramp_open = _ramp_was
	if _kind == "side":
		jet.cabin_door_open = false

# ------------------------------------------------------------- the ways in

func _by_stairs(start: Vector3) -> void:
	var sp: Dictionary = jet.stairs_points()
	var foot: Vector3 = jet.to_local(sp["foot"])
	var top: Vector3 = jet.to_local(sp["top"])
	foot.y = _ground
	if start == Vector3.INF:
		start = foot + Vector3(-13.0, 0.0, 6.0)
	_apron(start, foot)
	_legs.append({"k": "walk", "pts": [foot, top], "cam": "wide", "on": "treads"})
	var half: Vector3 = _inside.get_meta("half")
	var door := Vector3(-half.x + 0.45, 0.0, _inside.to_local(jet.to_global(top)).z)
	_legs.append({"k": "walk", "pts": [top, _of(door)], "cam": "wide", "on": "treads"})
	_aisle(door)
	_legs.append({"k": "deck", "cam": "deck"})

func _by_ramp(start: Vector3) -> void:
	_ramp_was = jet.ramp_open
	jet.ramp_open = true
	var half: Vector3 = _inside.get_meta("half", Vector3(2, 2, 6))
	var run: float = float(_inside.get_meta("ramp_len", half.z * 0.62)) * 0.97
	var hinge: Vector3 = _of(Vector3(0.0, 0.0, half.z))
	# down it to its end, or to where it meets the ground
	var drop: float = tan(Walker.RAMP_ANGLE)
	run = minf(run, maxf(hinge.y - _ground, 0.2) / drop)
	var end := Vector3(0.0, _ground, hinge.z + run)
	if start == Vector3.INF:
		start = end + Vector3(-5.0, 0.0, 12.0)
	var pts: Array = [start]
	if start.z < end.z + 0.6:
		# round the tail to it, clear of the sides
		var wide: float = 1.7
		for s in jet.spec["shape"]["sections"]:
			wide = maxf(wide, float(s[1]) + 1.7)
		var sd: float = 1.0 if start.x > 0.0 else -1.0
		if absf(start.x) < wide:
			pts.append(Vector3(sd * wide, _ground, start.z))
		pts.append(Vector3(sd * wide, _ground, end.z + 0.8))
	pts.append(end + Vector3(0.0, 0.0, 0.9))
	_legs.append({"k": "walk", "pts": pts, "cam": "wide", "on": "ground"})
	_legs.append({"k": "walk", "pts": [pts[pts.size() - 1], end, hinge], "cam": "wide", "on": "line"})
	_aisle(Vector3(0.0, 0.0, half.z - 0.1))
	_legs.append({"k": "deck", "cam": "deck"})

func _by_ladder(start: Vector3) -> void:
	var foot: Vector3 = jet.ladder_offset()
	foot.y = _ground
	if start == Vector3.INF:
		start = foot + Vector3(-13.0, 0.0, 7.0)
	_apron(start, foot)
	_legs.append({"k": "ladder", "cam": "near"})

func _by_side(start: Vector3) -> void:
	var foot := Vector3(-(_half_at(_seat.y) + 0.62), _ground, _seat.z + 0.10)
	if start == Vector3.INF:
		start = foot + Vector3(-9.0, 0.0, 6.0)
	_apron(start, foot)
	_legs.append({"k": "side", "cam": "near"})

## Over the apron to a place on the left of the aircraft: round the nose if
## he is on the other side of it.
func _apron(start: Vector3, to: Vector3) -> void:
	var pts: Array = [start]
	if start.x > 0.0:
		var secs: Array = jet.spec["shape"]["sections"]
		var nose: float = float(secs[0][0]) - 1.6
		if start.z > nose:
			pts.append(Vector3(maxf(start.x, 2.5), _ground, minf(nose + 1.0, start.z)))
		pts.append(Vector3(0.0, _ground, nose))
		pts.append(Vector3(minf(to.x, -1.5), _ground, minf(nose + 1.0, to.z)))
	pts.append(to)
	_legs.append({"k": "walk", "pts": pts, "cam": "wide", "on": "ground"})

func _of(p: Vector3) -> Vector3:
	return jet.to_local(_inside.to_global(p))

## Where he stands before he gets into the seat: between the two, behind the
## pedestal.
func _behind() -> Vector3:
	var fd: Dictionary = FlightDeck.deck_of(jet.spec)
	return Vector3(0.0, float(fd["floor"]), float(fd["hips_z"]) + 0.72)

## From `at` (in the frame of the inside) forward to the flight deck.
func _aisle(at: Vector3, shot := "trail") -> void:
	var goal: Vector3 = _inside.to_local(jet.to_global(_behind()))
	var pts: Array = route(_inside, jet, at, goal)
	if pts.is_empty():
		pts = [at, goal]
	var out: Array = []
	for p in pts:
		out.append(_of(p))
	_legs.append({"k": "walk", "pts": out, "cam": shot, "on": "floor"})

## A way over the floors of `frame` from `a` to `b`, round what stands on
## them: a search over quarter-metre squares, then pulled straight.
static func route(frame: Node3D, owner: Node, a: Vector3, b: Vector3) -> Array:
	const G := 0.25
	const NEAR := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	# a square and which level of it: the floor goes on underneath a tall
	# flight of stairs, and that is not the same place as the tread over it
	var goal := Vector2i(roundi((b.x - a.x) / G), roundi((b.z - a.z) / G))
	var first := Vector3i(0, roundi(a.y), 0)
	var g := {first: 0.0}
	var ys := {first: a.y}
	var via := {}
	var shut := {}
	var open: Array = [[Vector2(goal).length(), first]]
	var last := first
	var found := false
	while not open.is_empty() and shut.size() < 6000:
		var bi := 0
		for i in range(1, open.size()):
			if float(open[i][0]) < float(open[bi][0]):
				bi = i
		var c: Vector3i = open[bi][1]
		open.remove_at(bi)
		if shut.has(c):
			continue
		shut[c] = true
		if (Vector2i(c.x, c.z) - goal).length_squared() <= 1 and absf(float(ys[c]) - b.y) < 0.5:
			found = true
			last = c
			break
		for d: Vector2i in NEAR:
			var p := Vector3(a.x + float(c.x + d.x) * G, float(ys[c]), a.z + float(c.z + d.y) * G)
			var f: float = HoldSpace.floor_at(frame, owner, p, p.y, 0.20, 0.5)
			if f == -INF or absf(f - p.y) > 0.5:
				continue
			var n := Vector3i(c.x + d.x, roundi(f), c.z + d.y)
			if shut.has(n):
				continue
			var cost: float = float(g[c]) + Vector2(d).length()
			if cost < float(g.get(n, INF)):
				g[n] = cost
				ys[n] = f
				via[n] = c
				open.append([cost + Vector2(goal - Vector2i(n.x, n.z)).length(), n])
	if not found:
		return []
	var raw: Array = [b]
	var k: Vector3i = last
	while via.has(k):
		raw.push_front(Vector3(a.x + float(k.x) * G, float(ys[k]), a.z + float(k.z) * G))
		k = via[k]
	raw.push_front(a)
	var out: Array = [a]
	var at := 0
	while at < raw.size() - 1:
		var to: int = raw.size() - 1
		while to > at + 1 and not _clear(frame, owner, raw[at], raw[to]):
			to -= 1
		out.append(raw[to])
		at = to
	return out

## Straight from `a` to `b` on one slope, with nothing in the way.
static func _clear(frame: Node3D, owner: Node, a: Vector3, b: Vector3) -> bool:
	var n: int = maxi(int(a.distance_to(b) / 0.12), 1)
	var y: float = a.y
	for i in range(1, n + 1):
		var p: Vector3 = a.lerp(b, float(i) / float(n))
		var f: float = HoldSpace.floor_at(frame, owner, Vector3(p.x, y, p.z), y, 0.20, 0.5)
		if f == -INF or absf(f - p.y) > 0.14:
			return false
		y = f
	return true

# ---------------------------------------------------------------- each frame

## Held still between steps by a test that makes them itself (`advance`).
var held := false
var miss := Vector2.ZERO

func tick(delta: float) -> void:
	if not held:
		advance(delta)

func advance(delta: float) -> void:
	if done or not is_instance_valid(jet) or not is_instance_valid(pilot):
		done = true
		return
	_clock += delta
	_step(delta)
	_film(delta)

func _step(delta: float) -> void:
	if _i >= _legs.size():
		done = not jet.has_canopy() or jet.canopy_anim <= 0.01
		return
	var leg: Dictionary = _legs[_i]
	if _keys.is_empty():
		_settle()
	if String(leg["k"]) == "walk":
		_walk(leg, delta)
		return
	if _keys.is_empty():
		_keys = [_now()]
		call("_keys_" + String(leg["k"]))
		_t = 0.0
	_t += delta
	if String(leg["k"]) == "side":
		# shut after him as he settles
		var all := 0.0
		for key in _keys:
			all += float(key["t"])
		if all - _t < 1.3:
			jet.cabin_door_open = false
	var left: float = _t
	for n in range(1, _keys.size()):
		var d: float = _keys[n]["t"]
		if left < d or n == _keys.size() - 1:
			_pose(_keys[n - 1], _keys[n], clampf(left / d, 0.0, 1.0), delta)
			if left >= d:
				_i += 1
				if jet.canopy_open:
					jet.set_canopy(false)
			return
		left -= d

## The apron again, in the aircraft's frame: it goes down on its legs after it
## is put there, and a way planned before that led under the ground.
func _settle() -> void:
	var o: Vector3 = jet.global_position
	var now: float = jet.to_local(Vector3(o.x, Sim.height_at(o.x, o.z), o.z)).y
	if absf(now - _ground) < 0.004:
		return
	for l in _legs:
		var pts: Array = l.get("pts", [])
		for n in pts.size():
			if absf((pts[n] as Vector3).y - _ground) < 0.001:
				pts[n] = Vector3(pts[n].x, now, pts[n].z)
	_ground = now

func _length(pts: Array) -> float:
	var l := 0.0
	for n in range(1, pts.size()):
		l += (pts[n] as Vector3).distance_to(pts[n - 1])
	return l

func _walk(leg: Dictionary, delta: float) -> void:
	var pts: Array = leg["pts"]
	var total: float = _length(pts)
	var on: String = leg["on"]
	var pace: float = JOG if on == "ground" and total > 17.0 and total - _t > 2.0 else WALK
	_t += delta * pace
	var left: float = minf(_t, total)
	var p: Vector3 = pts[pts.size() - 1]
	var dir := Vector3.ZERO
	for n in range(1, pts.size()):
		var a: Vector3 = pts[n - 1]
		var b: Vector3 = pts[n]
		var d: float = a.distance_to(b)
		dir = b - a
		if left <= d:
			p = a.lerp(b, left / maxf(d, 0.001))
			break
		left -= d
	if on == "ground":
		p.y = _ground_at(p)
	var stoop := 0.0
	if on == "floor":
		var lp: Vector3 = _inside.to_local(jet.to_global(p))
		stoop = FlightDeck.stoop_at(_inside, lp, lp.y)
	pilot.in_stoop = stoop
	pilot.position = p
	var flat := Vector2(dir.x, dir.z)
	if flat.length() > 0.01:
		var want: float = atan2(-flat.x, -flat.y)
		pilot.rotation = Vector3(0.0, lerp_angle(pilot.rotation.y, want,
			1.0 if delta <= 0.0 else 1.0 - exp(-delta * 8.0)), 0.0)
	pilot.in_move = Vector2(0.0, pace)
	pilot.in_foot_ik = true
	pilot.floor_fn = _under
	pilot.animate(delta)
	if _t >= total:
		_t = 0.0
		_i += 1

func _ground_at(p: Vector3) -> float:
	var w: Vector3 = jet.to_global(p)
	return jet.to_local(Vector3(w.x, Sim.height_at(w.x, w.z), w.z)).y

## The floor under a foot at `at` (world), whatever he is walking on.
func _under(at: Vector3) -> float:
	if not is_instance_valid(jet) or _i >= _legs.size():
		return at.y
	var on: String = String(_legs[_i].get("on", "ground"))
	if on == "ground":
		return Sim.height_at(at.x, at.z)
	if on == "treads":
		var y: float = jet.stair_tread(at)
		return y if not is_nan(y) else pilot.global_position.y
	if on == "floor" and is_instance_valid(_inside):
		var t: float = FlightDeck.treads_at(_inside.global_transform, _inside.get_meta("treads", []), at)
		if not is_nan(t) and absf(t - pilot.global_position.y) < 0.4:
			return t
	return pilot.global_position.y

# ------------------------------------------------------------------ the keys

## A key: seconds to get to it, hips, yaw, lean (forward is negative), left
## and right foot (the sole), left and right hand (INF: at his side), and how
## high a foot on its way has to clear.
func _key(t: float, hips: Vector3, yaw: float, lean: float, fl: Vector3, fr: Vector3,
		hl := Vector3.INF, hr := Vector3.INF, over := -INF) -> void:
	_keys.append({"t": t, "hips": hips, "yaw": yaw, "lean": lean, "fl": fl, "fr": fr,
		"hl": hl, "hr": hr, "over": over})

## How he is stood this moment, for the first key to start from.
func _now() -> Dictionary:
	var up := Vector3(0.0, Pilot.SOLE, 0.0)
	return {"t": 0.0, "hips": jet.to_local(pilot.hips.global_position), "yaw": pilot.rotation.y,
		"lean": pilot.torso.rotation.x, "fl": jet.to_local(pilot.foot_l.global_position) - up,
		"fr": jet.to_local(pilot.foot_r.global_position) - up, "hl": Vector3.INF, "hr": Vector3.INF,
		"over": -INF}

func _pose(a: Dictionary, b: Dictionary, f: float, delta: float) -> void:
	var s: float = smoothstep(0.0, 1.0, f)
	var feet: Array = []
	for k in ["fl", "fr"]:
		var p0: Vector3 = a[k]
		var p1: Vector3 = b[k]
		var p: Vector3 = p0.lerp(p1, s)
		if p0.distance_to(p1) > 0.04:
			# up, over and down, not dragged through what is between
			var top: float = maxf(maxf(p0.y, p1.y) + 0.05, float(b["over"]))
			p.y += maxf(top - (p0.y + p1.y) * 0.5, 0.0) * sin(PI * s)
		feet.append(jet.to_global(p))
	var hands: Array = []
	for k in ["hl", "hr"]:
		var w0: float = 0.0 if a[k] == Vector3.INF else 1.0
		var w1: float = 0.0 if b[k] == Vector3.INF else 1.0
		var h0: Vector3 = a[k] if w0 > 0.0 else b[k]
		var h1: Vector3 = b[k] if w1 > 0.0 else a[k]
		var w: float = lerpf(w0, w1, s)
		hands.append([jet.to_global(h0.lerp(h1, s)) if w > 0.0 else Vector3.ZERO, w])
	pilot.rotation = Vector3(0.0, lerp_angle(float(a["yaw"]), float(b["yaw"]), s), 0.0)
	var hips: Vector3 = (a["hips"] as Vector3).lerp(b["hips"], s)
	pilot.position = hips - Vector3(0.0, HIP * pilot.scale.y, 0.0)
	pilot.pose_keyed(lerpf(float(a["lean"]), float(b["lean"]), s), feet, hands, delta)
	if held:
		# how far short his feet and his hands come of where they should be
		miss = Vector2.ZERO
		for n in 2:
			var boot: Node3D = pilot.foot_l if n == 0 else pilot.foot_r
			miss.x = maxf(miss.x, boot.global_position.distance_to((feet[n] as Vector3) + pilot.global_basis.y * Pilot.SOLE))
			if float(hands[n][1]) >= 1.0:
				var fore: Node3D = pilot.fore_l if n == 0 else pilot.fore_r
				miss.y = maxf(miss.y, (fore.global_transform * Vector3(0.0, -Pilot.ARM_2, 0.0)).distance_to(hands[n][0]))

## Down into a seat from standing in front of it, and settled.
func _sit(floor_y: float, reach: float, rest: float, side: float) -> void:
	var fl := Vector3(_seat.x - 0.11, floor_y, _seat.z - reach)
	var fr := Vector3(_seat.x + 0.11, floor_y, _seat.z - reach)
	var arms := Vector3(rest, 0.12, -0.06)
	var al: Vector3 = _seat + Vector3(-arms.x, arms.y, arms.z)
	var ar: Vector3 = _seat + Vector3(arms.x, arms.y, arms.z)
	# bent forward as his weight goes back, upright once it is down
	_key(0.75, _seat + Vector3(0.0, 0.05, -0.05), 0.0, -0.42, fl, fr, al, ar)
	_key(0.45, _seat, 0.0, 0.04, fl, fr, al, ar)
	# and his hands to the controls
	_key(0.6, _seat, 0.0, -0.14, fl, fr, _seat + Vector3(-0.20, 0.17, -0.34),
		_seat + Vector3(0.20 * side, 0.17, -0.34))
	_key(0.35, _seat, 0.0, -0.14, fl, fr, _seat + Vector3(-0.20, 0.17, -0.34),
		_seat + Vector3(0.20 * side, 0.17, -0.34))

## A flight deck: in between the seats, a hand on the back of each, one leg
## over the end of the pedestal and then the other, and down.
func _keys_deck() -> void:
	var fd: Dictionary = FlightDeck.deck_of(jet.spec)
	var fl_y: float = fd["floor"]
	var x: float = _seat.x
	var z: float = _seat.z
	var back := Vector3(x + 0.16, _seat.y + 0.68, z + 0.30)
	var other := Vector3(-x - 0.16, _seat.y + 0.68, z + 0.30)
	var well := Vector3(x, fl_y, z - 0.40)
	_key(0.55, Vector3(-0.03, fl_y + 0.88, z + 0.44), 0.0, -0.16,
		Vector3(-0.10, fl_y, z + 0.36), Vector3(0.09, fl_y, z + 0.50), back, other)
	_key(0.75, Vector3(x * 0.48, fl_y + 0.77, z - 0.02), 0.12, -0.34,
		well + Vector3(0.02, 0.0, 0.06), Vector3(0.0, fl_y, z + 0.30), Vector3.INF, back, _seat.y + 0.14)
	_key(0.75, Vector3(x + 0.02, fl_y + 0.78, z - 0.20), 0.0, -0.36,
		well + Vector3(-0.10, 0.0, 0.0), well + Vector3(0.12, 0.0, 0.02),
		Vector3(x - 0.29, _seat.y + 0.14, z - 0.10), back, _seat.y + 0.14)
	_sit(fl_y, 0.52, 0.29, 1.0)

## A fighter: up the ladder a rung at a time, a leg over the sill onto the
## seat, the other after it, turned to face forward, and down into it.
func _keys_ladder() -> void:
	var lad: Dictionary = jet.ladder_line()
	var top: Vector3 = lad["top"]
	var bot: Vector3 = lad["foot"]
	bot.y = _ground
	var sill: Vector3 = lad["sill"]
	var z: float = top.z
	var face := -PI * 0.5
	var at := func(y: float) -> float:
		return lerpf(bot.x, top.x, clampf(inverse_lerp(bot.y, top.y, y), 0.0, 1.0))
	var rung := func(y: float, dz: float) -> Vector3:
		return Vector3(float(at.call(y)) - 0.03, y, z + dz)
	var grip := func(y: float, dz: float) -> Vector3:
		return Vector3(float(at.call(minf(y, top.y))) - 0.02, minf(y, top.y + 0.03), z + dz)
	# the rungs, down from the top one
	var ys: Array = []
	var down: float = top.y - 0.66
	while down > bot.y + 0.12:
		ys.push_front(down)
		down -= RUNG
	var fl := Vector3(bot.x - 0.24, bot.y, z - 0.11)
	var fr := Vector3(bot.x - 0.24, bot.y, z + 0.11)
	var hl: Vector3 = grip.call(bot.y + 1.40, -0.17)
	var hr: Vector3 = grip.call(bot.y + 1.25, 0.17)
	_key(0.45, Vector3(bot.x - 0.36, bot.y + 0.90, z), face, -0.10, fl, fr, hl, hr)
	for n in ys.size():
		var ry: float = ys[n]
		if n % 2 == 0:
			fr = rung.call(ry, 0.10)
			hl = grip.call(ry + 1.42, -0.17)
		else:
			fl = rung.call(ry, -0.10)
			hr = grip.call(ry + 1.42, 0.17)
		var hy: float = minf(fl.y, fr.y) + 0.86
		_key(0.34, Vector3(float(at.call(hy)) - 0.33, hy, z), face, -0.12, fl, fr, hl, hr)
	if not ys.is_empty():
		var ty: float = ys[ys.size() - 1]
		fl = rung.call(ty, -0.10)
		fr = rung.call(ty, 0.10)
		_key(0.34, Vector3(float(at.call(ty + 0.86)) - 0.30, ty + 0.88, z), face, -0.16, fl, fr,
			top + Vector3(0.0, 0.03, -0.20), top + Vector3(0.0, 0.03, 0.20))
	# over the shoulder of the fuselage, where the ladder cannot reach the sill
	var gap: float = sill.x - top.x
	if gap > 0.95:
		var steps: int = maxi(ceili(gap / 0.42), 1)
		for n in steps + 1:
			var fx: float = top.x + 0.12 + (gap - 0.24) * float(n) / float(steps)
			var on := Vector3(fx, jet.skin_top(fx, z), z)
			if n % 2 == 0:
				fr = on + Vector3(0.0, 0.0, 0.10)
			else:
				fl = on + Vector3(0.0, 0.0, -0.10)
			_key(0.42, Vector3(fx - 0.12, on.y + 0.74, z), face, -0.45, fl, fr,
				Vector3(minf(fx + 0.5, sill.x), sill.y + 0.03, z - 0.25), Vector3.INF)
	# onto the seat
	var floor_y: float = jet.cockpit_offset().y - 0.96
	var pan: float = _seat.y
	var clear: float = sill.y + 0.10
	var w: float = absf(sill.x)
	var ls := Vector3(-w, sill.y + 0.02, _seat.z - 0.30)
	var rs := Vector3(w, sill.y + 0.02, _seat.z - 0.22)
	# a boot on the shoulder beside it first, then the other leg in
	var ledge := Vector3(sill.x - 0.10, 0.0, z - 0.06)
	ledge.y = maxf(jet.skin_top(ledge.x, z), sill.y - 0.30)
	var rim := Vector3(sill.x, sill.y + 0.03, z + 0.26)
	_key(0.65, Vector3(ledge.x - 0.20, ledge.y + 0.62, z), face, -0.55, ledge, fr, ls, rim, sill.y + 0.02)
	_key(0.75, Vector3(sill.x * 0.62, minf(ledge.y + 0.72, pan + 0.86), _seat.z), face * 0.55, -0.45, ledge,
		Vector3(0.06, pan, _seat.z - 0.04), ls, rim, clear)
	_key(0.75, Vector3(-0.02, pan + 0.80, _seat.z - 0.04), 0.0, -0.45, Vector3(-0.11, pan, _seat.z - 0.06),
		Vector3(0.10, pan, _seat.z - 0.04), ls, rs, clear)
	_key(0.45, Vector3(0.0, pan + 0.62, _seat.z - 0.12), 0.0, -0.45, Vector3(-0.11, pan, _seat.z - 0.06),
		Vector3(0.12, floor_y, _seat.z - 0.42), ls, rs)
	_key(0.45, Vector3(0.0, pan + 0.46, _seat.z - 0.14), 0.0, -0.45, Vector3(-0.12, floor_y, _seat.z - 0.42),
		Vector3(0.12, floor_y, _seat.z - 0.42), ls, rs)
	_sit(floor_y, 0.52, 0.30, 1.0)

## A light aeroplane or a helicopter, by the door beside the seat: a foot on
## the step, the other in, ducked under the roof onto the seat, and the last
## leg in after him.
func _keys_side() -> void:
	var floor_y: float = jet.cockpit_offset().y - 0.96
	var w: float = _half_at(_seat.y)
	var z: float = _seat.z
	var step := Vector3(-w - 0.12, (_ground + floor_y) * 0.5, z - 0.10)
	var fl := Vector3(-w - 0.50, _ground, z - 0.02)
	var fr := Vector3(-w - 0.52, _ground, z + 0.20)
	var frame := Vector3(-w, _seat.y + 0.50, z - 0.30)
	var post := Vector3(-w, _seat.y + 0.46, z + 0.36)
	jet.cabin_door_open = true
	# the door out of the way first
	_key(1.3, Vector3(-w - 0.52, _ground + 0.91, z + 0.09), -PI * 0.5, -0.04, fl, fr)
	_key(0.6, Vector3(-w - 0.42, _ground + 0.94, z + 0.04), -PI * 0.42, -0.20, step, fr, frame, post)
	_key(0.75, Vector3(-w - 0.06, minf(floor_y + 0.42, step.y + 0.80), z), -PI * 0.30, -0.70, step,
		Vector3(-0.14, floor_y, z - 0.30), frame, post, floor_y + 0.12)
	_key(0.7, _seat + Vector3(-0.12, 0.05, 0.0), -PI * 0.16, -0.50, Vector3(-w + 0.10, floor_y, z - 0.30),
		Vector3(0.10, floor_y, z - 0.40), frame, Vector3.INF, floor_y + 0.12)
	_key(0.6, _seat, 0.0, -0.20, Vector3(-0.11, floor_y, z - 0.46), Vector3(0.12, floor_y, z - 0.46),
		frame, _seat + Vector3(0.28, 0.10, 0.0), floor_y + 0.10)
	_sit(floor_y, 0.52, 0.28, 1.0)

## Half the fuselage's width beside the seat at height `y`.
func _half_at(y: float) -> float:
	var st: Array = MeshKit.smooth_sections(jet.spec["shape"]["sections"])
	return JetFactory._half_width(JetFactory._section_at(st, _seat.z), y, 0.0)

# -------------------------------------------------------------- the camera

## From out on the apron to begin with, in close for the climb, behind him
## down a cabin or a hold, and from by the windscreen as he takes the seat.
func _film(delta: float) -> void:
	var shot: String = String(_legs[mini(_i, _legs.size() - 1)]["cam"])
	var man: Vector3 = jet.to_local(pilot.hips.global_position)
	if _trail.is_empty() or (_trail[_trail.size() - 1] as Vector3).distance_to(man) > 0.1:
		_trail.append(man)
	var at: Vector3
	var look: Vector3
	var fov := 48.0
	match shot:
		"wide":
			var reach: float = maxf(float(jet.spec["span"]), 14.0)
			var out: float = clampf(reach * 0.55, 8.0, 17.0)
			look = man + Vector3(0.0, 0.3, 0.0)
			var aft: float = 0.75 if _kind == "ramp" else -0.70
			at = man + Vector3(-out, out * 0.32, out * aft)
		"near":
			look = man.lerp(_seat, 0.35) + Vector3(0.0, 0.25, 0.0)
			at = _seat + (Vector3(-3.4, 1.0, 2.6) if _kind == "side" else Vector3(-4.3, 1.7, -3.2))
		"trail":
			fov = 66.0
			look = man + Vector3(0.0, 0.35, 0.0)
			var k: int = _trail.size() - 1
			while k > 0 and (_trail[k] as Vector3).distance_to(man) < 1.9:
				k -= 1
			at = (_trail[k] as Vector3) + Vector3(0.0, 0.72, 0.0)
		_:
			fov = 74.0
			var fd: Dictionary = FlightDeck.deck_of(jet.spec)
			var z: float = float(fd["panel_z"]) + 0.42
			var sec: Array = JetFactory._section_at(MeshKit.smooth_sections(jet.spec["shape"]["sections"]), z)
			var y: float = minf(float(fd["floor"]) + 1.45, float(sec[3]) + float(sec[2]) - 0.24)
			at = Vector3(clampf(JetFactory._half_width(sec, y, 0.0) - 0.22, 0.05, 0.75), y, z)
			look = Vector3(_seat.x * 0.75, float(fd["floor"]) + 0.85, _seat.z + 0.22)
	# a cut to go in or out of doors; otherwise it moves with him
	var soft: float = 1.0 - exp(-delta * 3.5)
	var cut: bool = _cam_at == Vector3.INF or (shot != _shot and (shot in ["trail", "deck"]))
	_shot = shot
	_cam_at = at if cut else _cam_at.lerp(at, soft)
	_look = look if cut else _look.lerp(look, 1.0 - exp(-delta * 7.0))
	if shot in ["wide", "near"]:
		var g: float = _ground_at(_cam_at) + 0.5
		_cam_at.y = maxf(_cam_at.y, g)
	cam.fov = fov if cut else lerpf(cam.fov, fov, soft)
	cam.position = _cam_at
	cam.look_at(jet.to_global(_look), jet.global_basis.y)
