class_name Wayside
extends RefCounted
## What stands along the roads and is not a town: petrol stations and service
## areas, and the launch base with the road out to it.
##
## Decided last of everything that has a place on the map -- after the towns,
## the trunk roads and the aerodromes, and from nothing but them -- so that none
## of those is anywhere else for its being there, and so that it comes out the
## same on every machine. This says where each one is, what ground is levelled
## for it, where its roads run and what has to keep out of its way; what stands
## on it is built by `LaunchBase` and `WaysideMeshes`, to be seen from far off, and
## stood up in all its parts by `WaySet` once somebody is near.
##
## A place here has a frame of its own. A stop's: x along the road the way the
## traffic on that side of it goes, z away from it to the right, the road's own
## centreline at z = 0. The base's: x and z as the chart's, both turned about
## if it lies west of the field, so that its gate always looks at the field and
## its pads are always on the far side.

const KEY := "wayside"

var sc: Scenery
## {"c": the middle, "r": how far out it is level, "y": at what height (in the
## flat frame, as a town's), "m": 1, or -1 where it is turned about, "road": the
## centreline from the gate to the trunk road, "ys": its heights}, or empty if
## there is nowhere to put one.
var base: Dictionary = {}
## A stop each: {"at": where on the road's centreline, "d": along the road,
## "big": a service area and not a petrol station, "y": the road's height there,
## "g": its gradient along `d`, "who": whose country, "name": what it is called}.
var stops: Array = []
## Where each is as the towns' are told (`Scenery.sites`): {"c", "r", "name",
## "faction", "way": which stop, or -1 for the base}. What stands on one is
## stood up as somebody comes near it, as a town's is (`StreetFight`).
var places: Array = []
## The same as they were laid out, in the chart the world was built on.
var _base_laid: Dictionary = {}
var _stops_laid: Array = []
var _places_laid := PackedVector2Array()
## Which stops are about a square of country, `CELL` across.
var _cells: Dictionary = {}
const CELL := 1024.0
## What each stop is seen as from far off (`WaysideMeshes.stand_far`), hidden
## while somebody is near enough for all of it to stand there (`WaySet`).
var far: Array = []

func _init(scenery: Scenery) -> void:
	sc = scenery

## Work it all out, or read it back, and make the ground and the roads know.
func plan() -> void:
	var t0 := Time.get_ticks_msec()
	var got: Variant = WorldBake.get_baked(KEY)
	if got is Dictionary:
		base = ((got as Dictionary)["base"] as Dictionary).duplicate(true)
		stops = ((got as Dictionary)["stops"] as Array).duplicate(true)
	else:
		base = _site_base()
		stops = _site_stops()
		WorldBake.put(KEY, {"base": base.duplicate(true), "stops": stops.duplicate(true)})
	_lay()
	_note()
	if Sim.roads.debug_roads:
		print("[wayside] %s, %d stops, %d of them service areas (%d ms)" % [
			"a launch base at %s" % str(base["c"]) if not base.is_empty() else "no launch base",
			stops.size(), stops.reduce(func(n: int, s: Dictionary) -> int: return n + int(s["big"]), 0),
			Time.get_ticks_msec() - t0])

# ------------------------------------------------------------- the launch base
## How far out the base is level, and how far out from it nothing grows.
const BASE_R := 400.0
const BASE_CLEAR := 660.0
## Its fence: half its length along x and along z, and how much is cut off each
## corner, all of it inside `BASE_R`.
const FENCE := Vector2(340.0, 290.0)
const FENCE_CUT := 92.0
## Half the width of the road out to it. Over six, so that it is painted as a
## road is, edge lines and all.
const BASE_ROAD_HALF := 6.5
## The steepest it is built, and how far its bed may be dug in or banked up.
const BASE_GRADE := 0.065
const BASE_CUT := 9.0
const BASE_FILL := 7.0

## Somewhere for it: level, dry, clear of everything, not far from the field and
## not on the way in to it, east for choice -- the way a rocket goes -- and with
## a road that can be got out to it.
func _site_base() -> Dictionary:
	var roads := Sim.roads
	var pts := PackedVector2Array()
	const STEP := 200.0
	const OUT := 7000.0
	var n := int(OUT / STEP)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var q := Vector2(float(i), float(j)) * STEP
			if q.length() <= OUT and _base_clear(q):
				pts.append(q)
	if pts.is_empty():
		return {}
	# clear of every road there is, the shoulder of it as well
	var road_d: PackedFloat32Array = roads.road_distances(pts, BASE_R + 120.0)
	var near := PackedVector2Array()
	for i in pts.size():
		if road_d[i] >= BASE_R + 90.0:
			near.append(pts[i])
	if near.is_empty():
		return {}
	var radii := PackedFloat64Array()
	radii.resize(near.size())
	radii.fill(BASE_R)
	var rough: PackedFloat64Array = roads.site_roughness_many(near, radii)
	var out_to: PackedVector2Array = roads.nearest_trunk_many(near)
	var tries: Array = []
	for i in near.size():
		var q: Vector2 = near[i]
		# out of the field's way, and near enough to be seen from it
		var cost: float = float(rough[i]) * 260.0 + absf(absf(q.x) - 3300.0) * 0.005 \
			+ absf(q.y) * 0.0008 + (4.0 if q.x < 0.0 else 0.0) + q.distance_to(out_to[i]) * 0.001
		tries.append([cost, q])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# the ground itself, for the likeliest: how far it would have to be moved
	var short: Array = []
	for t in tries.slice(0, 90):
		var q: Vector2 = t[1]
		var lo := INF
		var hi := -INF
		var sum := 0.0
		var k := 0
		var wet := false
		for a in range(-4, 5):
			for b in range(-4, 5):
				var p: Vector2 = q + Vector2(float(a), float(b)) * BASE_R * 0.32
				if p.distance_to(q) > BASE_R * 1.3:
					continue
				var h: float = Sim.survey_height_at(p.x, p.y)
				if h < Sim.sea_at(p.x, p.y) + Sim.planet_drop(p.x, p.y) + 3.0:
					wet = true
				lo = minf(lo, h)
				hi = maxf(hi, h)
				sum += h
				k += 1
		if wet:
			continue
		short.append([float(t[0]) + (hi - lo) * 0.55, q, sum / float(k)])
	short.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# and of those the one with the best road out
	var best := {}
	var best_cost := INF
	for s in short.slice(0, 7):
		var q: Vector2 = s[1]
		var m: float = 1.0 if q.x >= 0.0 else -1.0
		var there := {"c": q, "r": BASE_R, "y": float(s[2]), "m": m}
		if float(s[0]) >= best_cost:
			break
		if not _road_out(there):
			continue
		var cost: float = float(s[0]) + float(there["cost"]) * 0.0015
		there.erase("cost")
		if cost < best_cost:
			best_cost = cost
			best = there
	return best

## Clear of all that is known about before the ground is asked.
func _base_clear(q: Vector2) -> bool:
	if not Sim.town_clear(q, BASE_R):
		return false
	# nothing two hundred metres high under the way in to the runway
	if absf(q.x) < 1300.0 and absf(q.y) < 10000.0:
		return false
	# nor its platform's shoulder on an aerodrome's own ground (`World::over`)
	for fd in Sim.fields:
		if Sim.rect_gap(Sim.field_local(fd, q.x, q.y), Vector2(990.0, 1990.0)) < BASE_R * 1.6:
			return false
	for t in sc.sites:
		if q.distance_to(t["c"] as Vector2) < float(t["r"]) * 1.2 + BASE_R + 350.0:
			return false
	if q.distance_to(Scenery.DEPOT) < 350.0 + BASE_R + 200.0:
		return false
	for route in Scenery.PYLON_ROUTES:
		for i in (route as Array).size() - 1:
			if Sim.roads.seg_dist(q, route[i], route[i + 1]) < BASE_R + 130.0:
				return false
	for mast: Vector2 in Scenery.MASTS:
		if q.distance_to(mast) < BASE_R + 110.0:
			return false
	for i in 9:
		if q.distance_to(Scenery.turbine_at(i)) < BASE_R + 140.0:
			return false
	return true

## A point of the base, on the chart.
func base_at(x: float, z: float) -> Vector2:
	return (base["c"] as Vector2) + _base_turn(base, Vector2(x, z))

## A way across it, the same.
static func _base_turn(b: Dictionary, v: Vector2) -> Vector2:
	# (once the chart has moved the base is turned with the country it stands in)
	var ax: Vector2 = b.get("ax", Vector2(1.0, 0.0))
	return (ax * v.x + Vector2(-ax.y, ax.x) * v.y) * float(b["m"])

## The road from the base's gate to the nearest trunk road it can be got to:
## `road`, `ys` and what it cost put into `b`. Whether there is one.
##
## Looked for on a grid of its own (`Track`): the network's router works in
## squares of four hundred metres, which is most of the way there.
func _road_out(b: Dictionary) -> bool:
	var c: Vector2 = b["c"]
	var gate: Vector2 = c + _base_turn(b, Vector2(-FENCE.x, 0.0))
	var clear: Vector2 = c + _base_turn(b, Vector2(-BASE_R * 1.12, 0.0))
	var goal: Vector2 = Sim.roads.nearest_trunk_many(PackedVector2Array([clear]))[0]
	if clear.distance_to(goal) > 4500.0:
		return false
	var got: PackedVector2Array = Track.find(clear, goal, self, b)
	if got.size() < 2:
		return false
	# it ends at the first road it comes to, whichever that is
	var line := PackedVector2Array([gate])
	var met := {}
	for i in got.size() - 1:
		met = _first_met(got[i], got[i + 1])
		line.append(got[i])
		if not met.is_empty():
			line.append(met["p"])
			break
	if met.is_empty():
		met = _on_trunk(goal)
		line.append(goal)
	if met.is_empty() or bool(met["over"]):
		return false
	line = _rounded(line)
	var cost := 0.0
	var ys := PackedFloat32Array()
	var ground := PackedFloat32Array()
	for p in line:
		# (as the base's platform will leave it)
		ground.append(lerpf(float(b["y"]), Sim.survey_height_at(p.x, p.y),
			smoothstep(BASE_R * 1.06, BASE_R * 1.60, p.distance_to(c))))
	ys = _graded(line, ground, float(b["y"]), float(met["y"]), c)
	for i in line.size() - 1:
		var run: float = line[i].distance_to(line[i + 1])
		cost += run * (1.0 + 0.12 * absf(ys[i] - ground[i]))
		if absf(ys[i + 1] - ys[i]) > run * BASE_GRADE * 1.35:
			cost += 4000.0
	b["road"] = line
	b["ys"] = ys
	b["cost"] = cost
	return true

## Where a stretch of track first meets a trunk road: {"p", "y": the road's
## height there, "over": whether the road is on a bridge or in a tunnel}.
func _first_met(from: Vector2, to: Vector2) -> Dictionary:
	var best := {}
	var bd := INF
	var lo := Vector2(minf(from.x, to.x), minf(from.y, to.y))
	var hi := Vector2(maxf(from.x, to.x), maxf(from.y, to.y))
	for li in Sim.roads.trunk_lines.size():
		var pl: PackedVector2Array = Sim.roads.trunk_lines[li]
		for i in pl.size() - 1:
			var a: Vector2 = pl[i]
			var b: Vector2 = pl[i + 1]
			if maxf(a.x, b.x) < lo.x or minf(a.x, b.x) > hi.x or maxf(a.y, b.y) < lo.y or minf(a.y, b.y) > hi.y:
				continue
			var x: Variant = Geometry2D.segment_intersects_segment(from, to, a, b)
			if x == null:
				continue
			var d: float = from.distance_to(x as Vector2)
			if d < bd:
				bd = d
				best = _station(li, i, x as Vector2)
	return best

## The same for a point that is on one.
func _on_trunk(p: Vector2) -> Dictionary:
	var best := {}
	var bd := 3.0
	for li in Sim.roads.trunk_lines.size():
		var pl: PackedVector2Array = Sim.roads.trunk_lines[li]
		for i in pl.size() - 1:
			if absf(pl[i].x - p.x) > 80.0 or absf(pl[i].y - p.y) > 80.0:
				continue
			var d: float = Sim.roads.seg_dist(p, pl[i], pl[i + 1])
			if d < bd:
				bd = d
				best = _station(li, i, p)
	return best

func _station(li: int, i: int, p: Vector2) -> Dictionary:
	var pl: PackedVector2Array = Sim.roads.trunk_lines[li]
	var pf: PackedFloat32Array = Sim.roads.road_prof[li]
	var run: float = maxf(pl[i].distance_to(pl[i + 1]), 0.01)
	return {"p": p, "y": lerpf(pf[i], pf[i + 1], clampf(pl[i].distance_to(p) / run, 0.0, 1.0)),
		"over": Sim.roads.in_structure(li, i) or Sim.roads.in_structure(li, i + 1)}

## A track's corners taken off, and stations put along it thirty metres apart.
static func _rounded(line: PackedVector2Array) -> PackedVector2Array:
	var cur := line
	for turn in 3:
		var next := PackedVector2Array([cur[0]])
		for i in cur.size() - 1:
			var a: Vector2 = cur[i]
			var b: Vector2 = cur[i + 1]
			var run: float = a.distance_to(b)
			# a corner is cut within sixty metres of itself, so that a long
			# straight stays a straight
			var bite: float = minf(run * 0.25, 60.0 / float(1 << turn))
			var u: Vector2 = (b - a) / maxf(run, 0.01)
			if i > 0:
				next.append(a + u * bite)
			if i < cur.size() - 2:
				next.append(b - u * bite)
		next.append(cur[cur.size() - 1])
		cur = next
	var out := PackedVector2Array([cur[0]])
	const EVERY := 30.0
	var left := EVERY
	for i in cur.size() - 1:
		var a: Vector2 = cur[i]
		var b: Vector2 = cur[i + 1]
		var run: float = a.distance_to(b)
		var s := left
		while s < run:
			out.append(a.lerp(b, s / run))
			s += EVERY
		left = s - run
	var last: Vector2 = cur[cur.size() - 1]
	if out[out.size() - 1].distance_to(last) < EVERY * 0.5 and out.size() > 1:
		out[out.size() - 1] = last
	else:
		out.append(last)
	return out

## The heights a track is built to: level across the base, at the road's own
## height where it joins it, between the two as the ground goes, with the humps
## taken off and the dips filled.
func _graded(line: PackedVector2Array, ground: PackedFloat32Array, from: float, to: float,
		c: Vector2) -> PackedFloat32Array:
	var n := line.size()
	var ys := ground.duplicate()
	var held := 0
	while held < n - 2 and line[held].distance_to(c) < BASE_R * 1.08:
		ys[held] = from
		held += 1
	held = maxi(held, 1)
	ys[0] = from
	ys[n - 1] = to
	for turn in 160:
		for i in range(held, n - 1):
			ys[i] = lerpf(ys[i], (ys[i - 1] + ys[i + 1]) * 0.5, 0.6)
			ys[i] = clampf(ys[i], ground[i] - BASE_CUT, ground[i] + BASE_FILL)
		# what is still too steep is eased from both ends
		for i in range(held, n - 1):
			var most: float = line[i].distance_to(line[i - 1]) * BASE_GRADE
			ys[i] = clampf(ys[i], ys[i - 1] - most, ys[i - 1] + most)
		for i in range(n - 2, held - 1, -1):
			var most: float = line[i].distance_to(line[i + 1]) * BASE_GRADE
			ys[i] = clampf(ys[i], ys[i + 1] - most, ys[i + 1] + most)
	return ys

## The way for a track over open country, on a grid of fifty metre squares: what
## a metre of it costs goes up with how steep it is, and water, the aerodrome
## and the towns are not to be crossed at all.
class Track extends AStarGrid2D:
	const CELL := 50.0
	var _h := PackedFloat32Array()
	var _n := 0

	static func find(a: Vector2, b: Vector2, w: Wayside, there: Dictionary) -> PackedVector2Array:
		var t := Track.new()
		var mid: Vector2 = (a + b) * 0.5
		var half: float = maxf(absf(a.x - b.x), absf(a.y - b.y)) * 0.5 + 900.0
		t._n = int(ceil(half * 2.0 / CELL)) + 1
		var x0: float = snappedf(mid.x - half, CELL)
		var z0: float = snappedf(mid.y - half, CELL)
		var at := PackedVector2Array()
		at.resize(t._n * t._n)
		for j in t._n:
			for i in t._n:
				at[j * t._n + i] = Vector2(x0 + float(i) * CELL, z0 + float(j) * CELL)
		t._h = Sim.native.grounds_at_globe(at) if Sim.globe else Sim.native.grounds_at(at, Sim.G_ALL)
		t.region = Rect2i(0, 0, t._n, t._n)
		t.cell_size = Vector2.ONE * CELL
		t.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
		t.update()
		var from := Vector2i(((a - Vector2(x0, z0)) / CELL).round())
		var to := Vector2i(((b - Vector2(x0, z0)) / CELL).round())
		var c: Vector2 = there["c"]
		for j in t._n:
			for i in t._n:
				var k: int = j * t._n + i
				var p: Vector2 = at[k]
				var h: float = t._h[k]
				if h < Sim.sea_at(p.x, p.y) + 2.0 or not Sim.clear_of_airfield(p.x, p.y) \
						or p.distance_to(c) < BASE_R * 1.05 or w._in_town(p):
					t.set_point_solid(Vector2i(i, j))
				# (in the flat frame, like everything a road is laid by)
				t._h[k] = h + Sim.planet_drop(p.x, p.y) if Sim.globe else h
		t.set_point_solid(from, false)
		t.set_point_solid(to, false)
		var ids: Array[Vector2i] = t.get_id_path(from, to)
		if ids.size() < 2:
			return PackedVector2Array()
		var raw := PackedVector2Array([a])
		for id in ids.slice(1, ids.size() - 1):
			raw.append(at[id.y * t._n + id.x])
		raw.append(b)
		return t._straight(raw, x0, z0)

	func _slope_cost(run: float, climb: float) -> float:
		var g: float = absf(climb) / run
		var over: float = maxf(g - BASE_GRADE * 0.8, 0.0)
		return run * (1.0 + g * g * 90.0 + over * over * 5000.0)

	func _compute_cost(a: Vector2i, b: Vector2i) -> float:
		return _slope_cost(Vector2(b - a).length() * CELL, _h[b.y * _n + b.x] - _h[a.y * _n + a.x])

	func _estimate_cost(a: Vector2i, b: Vector2i) -> float:
		return Vector2(b - a).length() * CELL

	func _height(p: Vector2, x0: float, z0: float) -> float:
		var u: float = clampf((p.x - x0) / CELL, 0.0, float(_n) - 1.001)
		var v: float = clampf((p.y - z0) / CELL, 0.0, float(_n) - 1.001)
		var i := int(u)
		var j := int(v)
		return lerpf(lerpf(_h[j * _n + i], _h[j * _n + i + 1], u - float(i)),
			lerpf(_h[(j + 1) * _n + i], _h[(j + 1) * _n + i + 1], u - float(i)), v - float(j))

	func _leg(a: Vector2, b: Vector2, x0: float, z0: float) -> float:
		var d: float = a.distance_to(b)
		var n: int = maxi(1, int(ceil(d / 25.0)))
		var cost := 0.0
		var was: float = _height(a, x0, z0)
		for k in range(1, n + 1):
			var p: Vector2 = a.lerp(b, float(k) / float(n))
			if is_point_solid(Vector2i(((p - Vector2(x0, z0)) / CELL).round())):
				return INF
			var h: float = _height(p, x0, z0)
			cost += _slope_cost(d / float(n), h - was)
			was = h
		return cost

	## The bends that earn nothing taken out.
	func _straight(pts: PackedVector2Array, x0: float, z0: float) -> PackedVector2Array:
		var out := PackedVector2Array([pts[0]])
		var i := 0
		while i < pts.size() - 1:
			var next := i + 1
			var along: float = _leg(pts[i], pts[i + 1], x0, z0)
			for j in range(i + 2, pts.size()):
				along += _leg(pts[j - 1], pts[j], x0, z0)
				if _leg(pts[i], pts[j], x0, z0) <= along * 1.06:
					next = j
			out.append(pts[next])
			i = next
		return out

# ------------------------------------------------------------------- the stops
## A petrol station and a service area: how long the forecourt is, half how deep,
## and how far its middle is from the road's.
const SMALL := {"len": 52.0, "half": 17.0, "out": 34.0}
const BIG := {"len": 128.0, "half": 36.0, "out": 53.0}
static func plot(s: Dictionary) -> Dictionary:
	return BIG if bool(s["big"]) else SMALL

## How far from one to the next, by how far it is to the nearest town (or the
## field): thick on the ground where people live, a long way between them where
## they do not.
const GAP_NEAR := 2100.0
const GAP_FAR := 6800.0
## No two nearer than this, whatever roads they are on.
const APART := 1300.0

func _site_stops() -> Array:
	var roads := Sim.roads
	var out: Array = []
	var filed := {}
	for li in roads.trunk_lines.size():
		var pl: PackedVector2Array = roads.trunk_lines[li]
		if pl.size() < 16:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([roundi(pl[0].x), roundi(pl[0].y), pl.size()])
		var want: float = _gap(pl[0]) * rng.randf_range(0.25, 0.8)
		var big: bool = rng.randf() < 0.3
		var side: float = 1.0 if rng.randf() < 0.5 else -1.0
		var run := 0.0
		var i := 5
		while i < pl.size() - 5:
			run += pl[i].distance_to(pl[i - 1])
			if run >= want:
				var got := {}
				# a service area wants more room than there often is: after a
				# mile of looking for some, a petrol station does
				for as_big in ([true, false] if big and run < want + 1600.0 else [false]):
					if as_big == false and big and run < want + 1600.0:
						continue
					for s in [side, -side]:
						got = _stop_at(li, i, s, as_big)
						if not got.is_empty():
							break
				if not got.is_empty() and _file(filed, got["at"]):
					got["name"] = _stop_name(got)
					out.append(got)
					run = 0.0
					want = _gap(got["at"]) * rng.randf_range(0.7, 1.35)
					big = rng.randf() < 0.3
					side = 1.0 if rng.randf() < 0.5 else -1.0
					i += 8
					continue
			i += 1
	return out

func _gap(p: Vector2) -> float:
	var near: float = p.length() - 3000.0
	for t in sc.sites:
		near = minf(near, p.distance_to(t["c"] as Vector2) - float(t["r"]))
	return lerpf(GAP_NEAR, GAP_FAR, smoothstep(1500.0, 11000.0, near))

## Down on a list of where they are, unless there is one too near.
func _file(filed: Dictionary, p: Vector2) -> bool:
	var cell := Vector2i((p / APART).floor())
	for i in range(-1, 2):
		for j in range(-1, 2):
			for q: Vector2 in filed.get(cell + Vector2i(i, j), []):
				if p.distance_to(q) < APART:
					return false
	if not filed.has(cell):
		filed[cell] = []
	(filed[cell] as Array).append(p)
	return true

## Whether one can stand at station `i` of a road, on this side of it: on the
## road itself and not a bridge, where it is straight and nearly level, with room
## and level ground beside it.
func _stop_at(li: int, i: int, side: float, big: bool) -> Dictionary:
	var roads := Sim.roads
	var pl: PackedVector2Array = roads.trunk_lines[li]
	var pf: PackedFloat32Array = roads.road_prof[li]
	var k: int = 3 if big else 2
	if i < k + 1 or i + k + 1 >= pl.size():
		return {}
	for j in range(i - k - 1, i + k + 2):
		if roads.in_structure(li, j):
			return {}
	var at: Vector2 = pl[i]
	var a: Vector2 = (at - pl[i - k]).normalized()
	var b: Vector2 = (pl[i + k] - at).normalized()
	if a.dot(b) < (0.997 if big else 0.994):
		return {}
	var d: Vector2 = (a + b).normalized()
	for j in range(i - k, i + k + 1):
		if absf((pl[j] - at).dot(Vector2(-d.y, d.x))) > (2.0 if big else 2.5):
			return {}
	var reach: float = pl[i - k].distance_to(pl[i + k])
	var g: float = (pf[i + k] - pf[i - k]) / maxf(reach, 1.0)
	if absf(g) > (0.016 if big else 0.026):
		return {}
	for j in range(i - k, i + k + 1):
		if absf(pf[j] - pf[i] - g * (pl[j] - at).dot(d)) > 0.7:
			return {}
	# the traffic on its side of the road goes this way, with it on the right
	d *= side
	g *= side
	var n := Vector2(-d.y, d.x)
	var pt: Dictionary = BIG if big else SMALL
	var deep: float = float(pt["out"]) + float(pt["half"])
	var mid: Vector2 = at + n * float(pt["out"])
	for t in sc.sites:
		if mid.distance_to(t["c"] as Vector2) < float(t["r"]) * 1.15 + 130.0 + deep:
			return {}
	for fd in Sim.fields:
		var l: Vector2 = Sim.field_local(fd, mid.x, mid.y)
		if Sim.rect_gap(l, Vector2(950.0, 2600.0)) < 120.0 and l.length() > 0.0 \
				and not _by_the_bypass(l) or Sim.rect_gap(l, Vector2(260.0, 5200.0)) < 160.0:
			return {}
	if mid.distance_to(Scenery.DEPOT) < 420.0 + deep:
		return {}
	if not base.is_empty():
		if mid.distance_to(base["c"] as Vector2) < BASE_R * 1.6 + deep:
			return {}
		for p in (base["road"] as PackedVector2Array):
			if mid.distance_to(p) < deep + 60.0:
				return {}
	# the ground beside it, and no other road over it
	var pts := PackedVector2Array()
	var lat := PackedFloat32Array()
	var along := PackedFloat32Array()
	var half_l: float = float(pt["len"]) * 0.5
	for u: float in [-half_l - 28.0, -half_l * 0.5, 0.0, half_l * 0.5, half_l + 28.0]:
		for v: float in [18.0, float(pt["out"]), deep, deep + 14.0]:
			pts.append(at + d * u + n * v)
			lat.append(v)
			along.append(u)
	var off := 0.0
	var worst := 0.0
	for q in pts.size():
		var p: Vector2 = pts[q]
		var h: float = Sim.survey_height_at(p.x, p.y)
		if h < Sim.sea_at(p.x, p.y) + Sim.planet_drop(p.x, p.y) + 2.0:
			return {}
		var dy: float = absf(h - pf[i] - g * along[q])
		off += dy
		worst = maxf(worst, dy)
	if worst > (6.0 if big else 4.5) or off / float(pts.size()) > (2.6 if big else 2.0):
		return {}
	var away: PackedFloat32Array = roads.road_distances(pts, deep + 40.0)
	for q in pts.size():
		if away[q] < lat[q] - 4.0:
			return {}
	return {"at": at, "d": d, "big": big, "y": pf[i], "g": g,
		"who": whose(at)}

## Whose a place is: the country's whose aerodrome is near it, and where there is
## none that whoever's ground it is.
static func whose(at: Vector2) -> String:
	var best := ""
	var bd := 90000.0
	for fd in Sim.fields:
		var who := String((fd as Dictionary).get("who", ""))
		var d: float = at.distance_to(fd["at"] as Vector2)
		if who != "" and d < bd:
			bd = d
			best = who
	return best if best != "" else Sim.region_faction(at.x, at.y)

## Beside the road that runs down the east of the home field, which is inside
## the ground kept clear for it: there is room there on the side away from it.
func _by_the_bypass(l: Vector2) -> bool:
	return l.x > 985.0 and absf(l.y) < 3300.0

## A service area goes by the name of the nearest place.
func _stop_name(s: Dictionary) -> String:
	if not bool(s["big"]):
		return ""
	var best := ""
	var bd := INF
	for t in sc.sites:
		var d: float = (s["at"] as Vector2).distance_to(t["c"] as Vector2)
		if d < bd:
			bd = d
			best = String(t["name"])
	return best

func _in_town(p: Vector2) -> bool:
	for t in sc.sites:
		if p.distance_to(t["c"] as Vector2) < float(t["r"]) * 1.12:
			return true
	return false

# ---------------------------------------------------------------- on the ground
## A point of stop `s`, on the chart.
static func stop_at(s: Dictionary, x: float, z: float) -> Vector2:
	var d: Vector2 = s["d"]
	return (s["at"] as Vector2) + d * x + Vector2(-d.y, d.x) * z

## The made height there, in the flat frame: the road's own, carried out level
## across from it.
static func stop_y(s: Dictionary, x: float) -> float:
	return float(s["y"]) + float(s["g"]) * x

## What the ground has to be told: the base's level, the banks of its road and
## of every forecourt, and where there is a road to keep off.
func _lay() -> void:
	var roads := Sim.roads
	var legs: Array = []
	var lines: Array = []
	if not base.is_empty():
		# (a list of its own: the towns' goes to disk as it is, and this one's
		# platform would be on it twice at the next start)
		var pads: Array = roads.town_pads.duplicate()
		pads.append({"c": base["c"], "r": base["r"], "y": base["y"], "site": true, "grass": true, "over": true})
		roads.town_pads = pads
		roads.push_world()
		var line: PackedVector2Array = base["road"]
		var ys: PackedFloat32Array = base["ys"]
		for i in line.size() - 1:
			legs.append(_bank(line[i], line[i + 1], ys[i], ys[i + 1], BASE_ROAD_HALF))
			lines.append([line[i], line[i + 1]])
	for s in stops:
		var pt := plot(s)
		var half_l: float = float(pt["len"]) * 0.5
		var out: float = pt["out"]
		var half: float = pt["half"]
		# the verge and the way in and out, up against the road...
		legs.append(_bank(stop_at(s, -half_l - 30.0, 13.0), stop_at(s, half_l + 30.0, 13.0),
			stop_y(s, -half_l - 30.0), stop_y(s, half_l + 30.0), 7.0))
		# ...and the forecourt
		legs.append(_bank(stop_at(s, -half_l, out), stop_at(s, half_l, out),
			stop_y(s, -half_l), stop_y(s, half_l), half))
		# Paved right across. A road is a line and seven metres either side of
		# it, to whatever asks (grip, trees, somewhere to build), so a yard is
		# lines, one beside the next.
		var z: float = out - half + 6.0
		while z < out + half - 1.0:
			lines.append([stop_at(s, -half_l + 5.0, z), stop_at(s, half_l - 5.0, z)])
			z += 13.0
	roads.set_wayside(legs)
	roads.register_segments(roads.segments + lines)

func _bank(a: Vector2, b: Vector2, ya: float, yb: float, half: float) -> Array:
	return [a, b, ya, yb, Sim.roads.natural_height_at(a.x, a.y) + Sim.planet_drop(a.x, a.y),
		Sim.roads.natural_height_at(b.x, b.y) + Sim.planet_drop(b.x, b.y),
		Sim.roads.LEG_APPROACH, half]

# ------------------------------------------------------------ where they are
## Written down for whoever asks: as laid out, for the chart to be moved under
## it, and by where it is.
func _note() -> void:
	_base_laid = base.duplicate(true)
	_stops_laid = stops.duplicate(true)
	places.clear()
	_cells.clear()
	for i in stops.size():
		var s: Dictionary = stops[i]
		var pt := plot(s)
		var c: Vector2 = stop_at(s, 0.0, float(pt["out"]))
		places.append({"c": c, "r": float(pt["len"]) * 0.5 + 16.0, "way": i, "place": i, "faction": String(s["who"]),
			"name": "%s services" % String(s["name"]) if bool(s["big"]) else "Petrol station"})
		var lo := Vector2i(((c - Vector2.ONE * 130.0) / CELL).floor())
		var hi := Vector2i(((c + Vector2.ONE * 130.0) / CELL).floor())
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				var k := Vector2i(x, z)
				if not _cells.has(k):
					_cells[k] = []
				(_cells[k] as Array).append(i)
	if not base.is_empty():
		var bc: Vector2 = base["c"]
		places.append({"c": bc, "r": BASE_R, "way": -1, "place": stops.size(), "name": "Launch base",
			"faction": whose(bc)})
		# (kept clear of by whatever is sited after this, a mission's camp, and
		# a post of the army's to whoever is looking for one)
		Sim.keep_out = Sim.keep_out.filter(func(k: Array) -> bool: return (k[0] as Vector2) == Scenery.DEPOT)
		if Sim.keep_out.is_empty():
			Sim.keep_out = [[Scenery.DEPOT, 350.0]]
		Sim.keep_out.append([bc, BASE_R])
	_places_laid.clear()
	for p in places:
		_places_laid.append(p["c"])
	sc.places = sc.sites + places

## The chart has moved, and all of it with it (`Scenery.rechart`): `carry` takes
## a point from where it was laid out to where that is now.
func rechart(carry: Callable) -> void:
	if not base.is_empty():
		var c: Vector2 = carry.call(_base_laid["c"])
		base["c"] = c
		base["ax"] = ((carry.call((_base_laid["c"] as Vector2) + Vector2(200.0, 0.0)) as Vector2) - c).normalized()
		var line := PackedVector2Array()
		for p in (_base_laid["road"] as PackedVector2Array):
			line.append(carry.call(p))
		base["road"] = line
		for k in Sim.keep_out:
			if float(k[1]) == BASE_R:
				k[0] = c
	for i in stops.size():
		var s: Dictionary = _stops_laid[i]
		var at: Vector2 = carry.call(s["at"])
		stops[i]["at"] = at
		stops[i]["d"] = ((carry.call((s["at"] as Vector2) + (s["d"] as Vector2) * 100.0) as Vector2) - at).normalized()
	for i in places.size():
		places[i]["c"] = carry.call(_places_laid[i])

## Whether `p` (where the world was built) is somewhere of these: nothing
## grows there, and nobody else builds there. `r`, how much room is asked for
## past the edge of it. Asked by the workers that lay out the woods too: it
## changes nothing.
func bare(p: Vector2, r := 0.0) -> bool:
	if not _base_laid.is_empty():
		# (an edge like the edge of a wood, not one drawn with a compass)
		var d: float = p.distance_to(_base_laid["c"])
		if d < BASE_CLEAR + 130.0 + r and d < BASE_CLEAR + r \
				+ 130.0 * Scenery._scat_clump.get_noise_2d(p.x * 2.2 + 900.0, p.y * 2.2):
			return true
	return stop_on(p, 10.0 + r) >= 0

## Whether `p` (where the world was built) is on one of them, or within `r`:
## `bare`, without the clearing.
func taken(p: Vector2, r := 0.0) -> bool:
	return in_base(p, 60.0 + r) or stop_on(p, r) >= 0

## The stop whose plot `p` is on, or within `r` of (where the world was built):
## -1 for none.
func stop_on(p: Vector2, r := 0.0) -> int:
	for i: int in _cells.get(Vector2i((p / CELL).floor()), []):
		var s: Dictionary = _stops_laid[i]
		var pt := plot(s)
		var q: Vector2 = p - (s["at"] as Vector2)
		var d: Vector2 = s["d"]
		if absf(q.dot(d)) < float(pt["len"]) * 0.5 + 14.0 + r and q.dot(Vector2(-d.y, d.x)) > -r \
				and q.dot(Vector2(-d.y, d.x)) < float(pt["out"]) + float(pt["half"]) + r:
			return i
	return -1

## Whether `p` (where the world was built) is inside the launch base's fence.
func in_base(p: Vector2, r := 0.0) -> bool:
	if _base_laid.is_empty():
		return false
	var q: Vector2 = p - (_base_laid["c"] as Vector2)
	return absf(q.x) < FENCE.x + r and absf(q.y) < FENCE.y + r

## What floor `k` of the building at `at` (in the chart there is now) is used
## for: "" if it is none of these.
func use_at(at: Vector3, k: int) -> String:
	var b: Vector3 = Sim.world_to_boot(at)
	var p := Vector2(b.x, b.z)
	if stop_on(p) >= 0:
		return "shop" if k == 0 else "office"
	if in_base(p):
		return LaunchBase.use_at((p - (_base_laid["c"] as Vector2)) * float(_base_laid["m"]))
	return ""

## A point of the chart there is now, in the base's own frame.
func to_base(p: Vector2) -> Vector2:
	var ax: Vector2 = _base_turn(base, Vector2(1.0, 0.0))
	var q: Vector2 = p - (base["c"] as Vector2)
	return Vector2(q.dot(ax), q.dot(Vector2(-ax.y, ax.x)))

## How the base is turned, about the vertical.
func base_yaw() -> float:
	var ax: Vector2 = _base_turn(base, Vector2(1.0, 0.0))
	return atan2(-ax.y, ax.x)

static func stop_yaw(s: Dictionary) -> float:
	var d: Vector2 = s["d"]
	return atan2(-d.y, d.x)

## Stop `s` as something is put down on it: x along the road, z away from it, and
## leaning as its ground does -- upright things upright, and what is level along
## it as level as the road.
static func stop_xf(s: Dictionary) -> Transform3D:
	var pt := plot(s)
	var hl: float = float(pt["len"]) * 0.5 - 6.0
	var out: float = pt["out"]
	var deep: float = float(pt["half"]) - 4.0
	var h := func(x: float, z: float) -> float:
		var p: Vector2 = stop_at(s, x, z)
		return Sim.height_at(p.x, p.y)
	var gx: float = (float(h.call(hl, out)) - float(h.call(-hl, out))) / (2.0 * hl)
	var gz: float = (float(h.call(0.0, out + deep)) - float(h.call(0.0, out - deep))) / (2.0 * deep)
	var mid: float = (float(h.call(hl, out)) + float(h.call(-hl, out)) + float(h.call(0.0, out + deep))
		+ float(h.call(0.0, out - deep))) * 0.25
	var d: Vector2 = s["d"]
	var at: Vector2 = s["at"]
	return Transform3D(Basis(Vector3(d.x, gx, d.y), Vector3.UP, Vector3(-d.y, gz, d.x)),
		Vector3(at.x, mid - gz * out, at.y))

# --------------------------------------------------------------- the forecourt
## What stands where on one, in its own frame (z from the middle of the road):
## {"canopies": [middle, size, [column, ...], [pump, ...]] each, "shops": [middle,
## wide, deep, high] each, "bays": rows of them, [x of the first's edge, how many,
## wide, long, z] each, "sign", "lamps", "bins", "air", "gas", "seats", "flip": -1
## for the half of them that are the other way round (x of the bays is not yet)}.
static var _plans: Dictionary = {}
static func layout(s: Dictionary) -> Dictionary:
	var big: bool = s["big"]
	var flip: float = -1.0 if fposmod(float(s["y"]) * 7.31, 1.0) < 0.5 else 1.0
	var key := "%s%d" % [big, int(flip)]
	if _plans.has(key):
		return _plans[key]
	var f := Vector2(flip, 1.0)
	var out := {}
	if big:
		out = {
			"canopies": [_canopy(Vector2(-30.0, 32.0), Vector2(42.0, 17.0), 3, [-45.0, -35.0, -25.0, -15.0], f),
				_canopy(Vector2(38.0, 31.0), Vector2(22.0, 16.0), 2, [33.0, 43.0], f)],
			"shops": [[Vector2(-24.0, 71.0) * f, 44.0, 20.0, 6.6], [Vector2(43.0, 77.0) * f, 26.0, 14.0, 9.7]],
			"bays": [[-59.0, 21, 3.0, 5.4, 51.7], [14.0, 8, 5.6, 17.0, 55.0]],
			"sign": Vector2(-60.0, 12.5),
			"lamps": [Vector2(-62.0, 20.0), Vector2(-4.0, 20.0), Vector2(62.0, 20.0), Vector2(-62.0, 56.0),
				Vector2(10.0, 44.5), Vector2(62.0, 66.0), Vector2(6.0, 86.0)].map(func(v: Vector2) -> Vector2: return v * f),
			"bins": [Vector2(-34.0, 59.6) * f, Vector2(-12.0, 59.6) * f, Vector2(12.0, 72.0) * f],
			"air": Vector2(9.0, 47.0) * f, "gas": Vector2(0.4, 66.0) * f,
			"seats": [Vector2(10.0, 78.0) * f, Vector2(15.0, 78.0) * f, Vector2(20.0, 78.0) * f, Vector2(12.5, 84.0) * f],
		}
	else:
		out = {
			"canopies": [_canopy(Vector2(0.0, 29.6), Vector2(23.0, 16.0), 2, [-5.0, 5.0], f)],
			"shops": [[Vector2(-10.0, 44.6) * f, 18.0, 12.4, 6.4]],
			"bays": [[4.0, 6, 3.0, 5.4, 47.7]],
			"sign": Vector2(-22.0, 12.5),
			"lamps": [Vector2(-24.5, 19.0), Vector2(24.5, 19.0), Vector2(24.5, 49.5)].map(func(v: Vector2) -> Vector2: return v * f),
			"bins": [Vector2(-18.0, 37.7) * f, Vector2(-1.6, 37.7) * f],
			"air": Vector2(23.4, 40.5) * f, "gas": Vector2(0.3, 43.0) * f,
			"seats": [],
		}
	out["flip"] = flip
	_plans[key] = out
	return out

## A roof `size` across at `c` over two rows of pumps, one to each `at` along
## the row, on `n` columns a row.
static func _canopy(c: Vector2, size: Vector2, n: int, at: Array, f: Vector2) -> Array:
	var cols: Array = []
	var pumps: Array = []
	for row: float in [-3.0, 3.0]:
		for i in n:
			cols.append(Vector2(c.x + (size.x * 0.5 - 3.6) * (2.0 * float(i) / float(n - 1) - 1.0), c.y + row) * f)
		for x: float in at:
			pumps.append(Vector2(x, c.y + row) * f)
	return [c * f, size, cols, pumps]

# ------------------------------------------------------------ painted on it
## The yards and the lines on them, for the painter of the roads
## (`raster.rs`, eight numbers each).
const YARD := 5.0
const MARK := 6.0
## Half as wide as a line is painted: the near picture of the ground is a quarter
## of a metre to a dot, and one any finer is a row of specks.
const LINE := 0.10

func paint() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var put := func(a: Vector2, b: Vector2, half: float, what: float) -> void:
		out.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, half, 0.0, 0.0, what]))
	if not base.is_empty():
		var line: PackedVector2Array = base["road"]
		var ys: PackedFloat32Array = base["ys"]
		for i in line.size() - 1:
			out.append_array(PackedFloat32Array([line[i].x, line[i].y, line[i + 1].x, line[i + 1].y,
				BASE_ROAD_HALF, ys[i], ys[i + 1], 0.0]))
		LaunchBase.paint(func(a: Vector2, b: Vector2, half: float, what: float) -> void:
			put.call(base_at(a.x, a.y), base_at(b.x, b.y), half, what))
	for s in stops:
		var pt := plot(s)
		var hl: float = float(pt["len"]) * 0.5
		var near: float = float(pt["out"]) - float(pt["half"])
		var at := func(x: float, z: float) -> Vector2: return stop_at(s, x, z)
		put.call(at.call(-hl, pt["out"]), at.call(hl, pt["out"]), pt["half"], YARD)
		# in at one end and out at the other, off the road at a slant
		for e: float in [-1.0, 1.0]:
			put.call(at.call(e * (hl + 15.0), 4.2), at.call(e * (hl - 8.0), near + 7.0), 4.3, YARD)
		# where to stop on the way out, and the way in
		put.call(at.call(hl + 0.4, 11.6), at.call(hl + 6.4, 18.0), 0.16, MARK)
		_arrow(put, at.call(-hl + 9.0, near + 5.0), at.call(-hl + 14.5, near + 5.0))
		var lay := layout(s)
		for b: Array in lay["bays"]:
			for i in int(b[1]) + 1:
				var x: float = (float(b[0]) + float(b[2]) * float(i)) * float(lay["flip"])
				put.call(at.call(x, float(b[4]) - float(b[3]) * 0.5), at.call(x, float(b[4]) + float(b[3]) * 0.5), LINE, MARK)
	return out

## An arrow on the ground from `a` to `b`.
static func _arrow(put: Callable, a: Vector2, b: Vector2) -> void:
	var d: Vector2 = (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	put.call(a, b, 0.09, MARK)
	for e: float in [-1.0, 1.0]:
		put.call(b + d * 0.12, b - d * 1.3 + n * e * 0.75, 0.09, MARK)

## The buildings, as a town's are given (`Scenery._town_build`): three lists,
## a kind of block each.
func blocks() -> Array:
	var out: Array = [[], [], []]
	for s in stops:
		for b in (layout(s)["shops"] as Array):
			var p: Vector2 = stop_at(s, (b[0] as Vector2).x, (b[0] as Vector2).y)
			_block(out, p, stop_yaw(s), Vector3(b[1], b[3], b[2]))
	if not base.is_empty():
		for b in LaunchBase.BLOCKS:
			_block(out, base_at(b[0], b[1]), base_yaw(), Vector3(b[2], b[4], b[3]))
	return out

static func _block(out: Array, p: Vector2, yaw: float, size: Vector3) -> void:
	(out[posmod(hash(Vector2i(p.round())), 3)] as Array).append(Transform3D(
		Basis(Vector3.UP, yaw) * Basis.from_scale(size), Vector3(p.x, Sim.height_at(p.x, p.y) - 0.5, p.y)))
