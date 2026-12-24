class_name DeckPlan
extends RefCounted
## Where a man can walk on something with more than one floor and no town
## under it -- a ship -- and how he gets from one part of it to another.
##
## The street fight finds its way on a grid laid over the ground (`CqbMatch`),
## one level, the ground's. A ship is decks over decks over the sea: the grid
## under one is forty metres of water, and the hold is under the deck you are
## standing on. So the walkable parts are written down as they are built:
## floors as rectangles (each one clear inside, so a straight line across it is
## a walk), and flights of stairs between them. Rectangles that touch on one
## level are joined where they touch; a doorway is a rectangle the width of
## the wall, touching the room either side.
##
## A route is a run of areas, worked out once for every pair when the plan is
## finished (`seal`), and walked through the openings between them. Every
## point of it carries its height, the way a route up a building's stairs does
## (`BuildingShell.route`), so a man knows a point on the deck from the same
## point in the hold under it.

## [x0, z0, x1, z1, y0, y1, axis] each: the rectangle on the ground plane, and
## the floor's height. A flat floor has y0 == y1 and axis 0; a flight rises
## from y0 to y1 along x (axis 1) or z (axis 2), from the low side to the high.
var areas: Array = []
## [area a, area b, point in a, point in b] each.
var portals: Array = []
## Per area: [portal index, ...].
var _by_area: Array = []
## next hop from area i toward area j: _next[i][j], -1 if there is no way.
var _next: Array = []
var _sealed := false
## Where the frame the plan is written in is, in the world, and which way it
## faces. Everything is kept in that frame -- a ship's own -- and every
## question asked in the world is carried into it, so a ship under way, turning
## as she goes, moves her plan by moving this alone. Level: a ship's roll is
## drawn, not walked (`CargoShip`).
var frame := Transform3D.IDENTITY
var _inv := Transform3D.IDENTITY

func set_frame(xf: Transform3D) -> void:
	frame = xf
	_inv = xf.affine_inverse()

## How close two edges have to be to be one edge, and how much of them has to
## be shared to be a way through.
## Next to nothing: two rooms either side of a wall are a wall's thickness
## apart, and at 0.3 every room was joined to the next straight through the
## wall between them -- the men walked at the wall. Where there is a way
## through, its doorway is a rectangle filling the wall, edge to edge.
const TOUCH := 0.05
const MIN_GAP := 0.8
## An opening wider than this gets one way through for every so many metres
## of it: a deck the width of the ship joined to the next across its whole
## width is not walked through the middle of the join.
const SPAN := 6.0
## How far either side of an opening its two points are.
const STEP := 0.55

func floor_rect(x0: float, z0: float, x1: float, z1: float, y: float) -> int:
	areas.append([minf(x0, x1), minf(z0, z1), maxf(x0, x1), maxf(z0, z1), y, y, 0])
	return areas.size() - 1

## A flight from `low` up to `high`, `half_w` either side of the line between
## them. The line runs along x or along z.
func flight(low: Vector3, high: Vector3, half_w: float) -> int:
	var along_x: bool = absf(high.x - low.x) > absf(high.z - low.z)
	var a: Array
	if along_x:
		a = [minf(low.x, high.x), low.z - half_w, maxf(low.x, high.x), low.z + half_w,
			low.y, high.y, 1 if high.x > low.x else -1]
	else:
		a = [low.x - half_w, minf(low.z, high.z), low.x + half_w, maxf(low.z, high.z),
			low.y, high.y, 2 if high.z > low.z else -2]
	areas.append(a)
	var id: int = areas.size() - 1
	# each end into whatever floor is beyond it, at its height
	var dir: Vector3 = Vector3(high.x - low.x, 0.0, high.z - low.z).normalized()
	_end_link(id, low, -dir)
	_end_link(id, high, dir)
	return id

func _end_link(id: int, end: Vector3, out: Vector3) -> void:
	var beyond: Vector3 = end + out * (STEP + 0.15)
	for k in areas.size():
		if k == id or _is_flight(k):
			continue
		var a: Array = areas[k]
		if absf(float(a[4]) - end.y) > 0.35:
			continue
		if _inside2(a, beyond.x, beyond.z, 0.0):
			portals.append([id, k, Vector3(end.x - out.x * 0.35, end.y, end.z - out.z * 0.35),
				Vector3(beyond.x, end.y, beyond.z)])
			return

func _is_flight(k: int) -> bool:
	return int(areas[k][6]) != 0

## The floor's height at (x, z) in area `k`.
func y_at(k: int, x: float, z: float) -> float:
	var a: Array = areas[k]
	var ax: int = int(a[6])
	if ax == 0:
		return float(a[4])
	var t: float
	if absi(ax) == 1:
		t = (x - float(a[0])) / maxf(float(a[2]) - float(a[0]), 0.01)
	else:
		t = (z - float(a[1])) / maxf(float(a[3]) - float(a[1]), 0.01)
	if ax < 0:
		t = 1.0 - t
	return lerpf(float(a[4]), float(a[5]), clampf(t, 0.0, 1.0))

static func _inside2(a: Array, x: float, z: float, inset: float) -> bool:
	return x >= float(a[0]) + inset and x <= float(a[2]) - inset \
		and z >= float(a[1]) + inset and z <= float(a[3]) - inset

## Join everything that touches, and work out every route.
func seal() -> void:
	for i in areas.size():
		if _is_flight(i):
			continue
		for j in range(i + 1, areas.size()):
			if _is_flight(j):
				continue
			_join(i, j)
	_by_area = []
	for i in areas.size():
		_by_area.append([])
	for p in portals.size():
		(_by_area[int(portals[p][0])] as Array).append(p)
		(_by_area[int(portals[p][1])] as Array).append(p)
	_routes()
	_sealed = true

func _join(i: int, j: int) -> void:
	var a: Array = areas[i]
	var b: Array = areas[j]
	if absf(float(a[4]) - float(b[4])) > 0.35:
		return
	var y: float = float(a[4])
	# side by side along x: a's right edge on b's left, or the other way
	for pair in [[a, b, i, j], [b, a, j, i]]:
		var l: Array = pair[0]
		var r: Array = pair[1]
		if absf(float(l[2]) - float(r[0])) <= TOUCH:
			var z0: float = maxf(float(l[1]), float(r[1]))
			var z1: float = minf(float(l[3]), float(r[3]))
			if z1 - z0 >= MIN_GAP:
				var x: float = (float(l[2]) + float(r[0])) * 0.5
				for zc in _spread(z0, z1):
					portals.append([pair[2], pair[3], Vector3(x - STEP, y, zc), Vector3(x + STEP, y, zc)])
		if absf(float(l[3]) - float(r[1])) <= TOUCH:
			var x0: float = maxf(float(l[0]), float(r[0]))
			var x1: float = minf(float(l[2]), float(r[2]))
			if x1 - x0 >= MIN_GAP:
				var z: float = (float(l[3]) + float(r[1])) * 0.5
				for xc in _spread(x0, x1):
					portals.append([pair[2], pair[3], Vector3(xc, y, z - STEP), Vector3(xc, y, z + STEP)])

## Where along a shared edge from `u0` to `u1` the ways through are.
static func _spread(u0: float, u1: float) -> Array:
	var n: int = maxi(1, int((u1 - u0) / SPAN))
	var out: Array = []
	for k in n:
		out.append(lerpf(u0, u1, (float(k) + 0.5) / float(n)))
	return out

func _centre(k: int) -> Vector3:
	var a: Array = areas[k]
	var x: float = (float(a[0]) + float(a[2])) * 0.5
	var z: float = (float(a[1]) + float(a[3])) * 0.5
	return Vector3(x, y_at(k, x, z), z)

## Shortest hops between every pair of areas, by the distance between the
## openings: a Dijkstra from each, over a graph of a hundred or so.
func _routes() -> void:
	var n: int = areas.size()
	var nbr: Array = []
	for i in n:
		nbr.append({})
	for p in portals:
		var a: int = int(p[0])
		var b: int = int(p[1])
		var cost: float = _centre(a).distance_to(p[2]) + _centre(b).distance_to(p[3]) + 0.5
		if not (nbr[a] as Dictionary).has(b) or float(nbr[a][b]) > cost:
			nbr[a][b] = cost
			nbr[b][a] = cost
	_next = []
	for src in n:
		var dist := PackedFloat32Array()
		dist.resize(n)
		dist.fill(1e30)
		var first := PackedInt32Array()
		first.resize(n)
		first.fill(-1)
		var done := PackedByteArray()
		done.resize(n)
		dist[src] = 0.0
		first[src] = src
		for _it in n:
			var u := -1
			var best := 1e30
			for k in n:
				if done[k] == 0 and dist[k] < best:
					best = dist[k]
					u = k
			if u < 0:
				break
			done[u] = 1
			for v in (nbr[u] as Dictionary):
				var nd: float = dist[u] + float(nbr[u][v])
				if nd < dist[v]:
					dist[v] = nd
					first[v] = v if u == src else first[u]
		_next.append(first)

# ------------------------------------------------------------------ asking
## The area (x, z) is in, at the height nearest `y`; -1 for none. A man is in
## an area when his feet are on it or a little above or below it.
func area_at(p: Vector3) -> int:
	return _area_l(_inv * p)

func _area_l(p: Vector3) -> int:
	var best := -1
	var bd := 1e9
	for k in areas.size():
		var a: Array = areas[k]
		if not _inside2(a, p.x, p.z, -0.05):
			continue
		var dy: float = p.y - y_at(k, p.x, p.z)
		if dy < -1.2 or dy > 2.2:
			continue
		if absf(dy) < bd:
			bd = absf(dy)
			best = k
	return best

## The nearest place a man can stand to `p`, on the level `p` is at (or the
## nearest level to it). INF if there is no floor at all.
func free_near(p: Vector3, inset := 0.5) -> Vector3:
	var q: Vector3 = _free_l(_inv * p, inset)
	return frame * q if q != Vector3.INF else q

func _free_l(p: Vector3, inset := 0.5) -> Vector3:
	var k: int = _area_l(p)
	if k >= 0 and not _is_flight(k):
		var a: Array = areas[k]
		var x: float = clampf(p.x, float(a[0]) + inset, float(a[2]) - inset)
		var z: float = clampf(p.z, float(a[1]) + inset, float(a[3]) - inset)
		return Vector3(x, y_at(k, x, z), z)
	var best := Vector3.INF
	var bd := 1e9
	for j in areas.size():
		if _is_flight(j):
			continue
		var a: Array = areas[j]
		var x: float = clampf(p.x, float(a[0]) + inset, float(a[2]) - inset)
		var z: float = clampf(p.z, float(a[1]) + inset, float(a[3]) - inset)
		var y: float = float(a[4])
		var d: float = Vector2(x - p.x, z - p.z).length() + absf(y - p.y) * 3.0
		if d < bd:
			bd = d
			best = Vector3(x, y, z)
	return best

## The way from `from` to `to`, as points with their heights: through the
## openings between the areas, then to `to`. Just `to` when both are in one
## area or there is no way (he walks at it, and the usual getting-unstuck
## takes over).
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out: PackedVector3Array = _route_l(_inv * from, _inv * to)
	for i in out.size():
		out[i] = frame * out[i]
	return out

func _route_l(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a: int = _area_l(from)
	var b: int = _area_l(to)
	if a < 0:
		var f: Vector3 = _free_l(from)
		a = _area_l(f) if f != Vector3.INF else -1
	if b < 0:
		var t2: Vector3 = _free_l(to)
		if t2 != Vector3.INF:
			to = t2
			b = _area_l(to)
	if a < 0 or b < 0 or a == b or not _sealed:
		out.append(to)
		return out
	var here: Vector3 = from
	var at: int = a
	var skip_in := false
	var guard := 0
	while at != b and guard < 64:
		guard += 1
		var nx: int = int((_next[at] as PackedInt32Array)[b])
		if nx < 0 or nx == at:
			break
		# of the openings from this area into the next, the nearest
		var bp := -1
		var bd := 1e9
		for pi in (_by_area[at] as Array):
			var p: Array = portals[pi]
			var into: int = int(p[1]) if int(p[0]) == at else int(p[0])
			if into != nx:
				continue
			var near: Vector3 = p[2] if int(p[0]) == at else p[3]
			var d: float = here.distance_to(near) + near.distance_to(to) * 0.35
			if d < bd:
				bd = d
				bp = pi
		if bp < 0:
			break
		# A step short of the opening and a step beyond it: square through
		# it, not cutting the corner of the frame. Not both sides of a
		# doorway, though -- it is a wall thick, and its far side is behind
		# the near side of the next opening: he went through and back and
		# through again, and stuck in the frame. Into a thin area only the
		# step short; out of one only the step beyond.
		var pr: Array = portals[bp]
		var p_in: Vector3 = pr[2] if int(pr[0]) == at else pr[3]
		var p_out: Vector3 = pr[3] if int(pr[0]) == at else pr[2]
		var thin: bool = _thin(nx)
		if not skip_in:
			out.append(p_in)
		if not thin:
			out.append(p_out)
		skip_in = thin
		here = p_out
		at = nx
	out.append(to)
	return out

## Too narrow to stand a step inside from both edges: a doorway, a lobby.
func _thin(k: int) -> bool:
	var a: Array = areas[k]
	if _is_flight(k):
		return false
	# a landing a flight comes up onto and the next goes on from is narrow,
	# but it is walked along, not through: square into it and out again, or
	# he cuts from the head of one flight to the foot of the next across the
	# well between them
	for pi in (_by_area[k] as Array):
		var p: Array = portals[pi]
		if _is_flight(int(p[0])) or _is_flight(int(p[1])):
			return false
	return minf(float(a[2]) - float(a[0]), float(a[3]) - float(a[1])) < STEP * 2.0 + 0.2

## Somewhere near `from`, on his own level or the next one over, that a round
## from `threat` (and from each of `others`) cannot reach a man kneeling at:
## the deck's answer to `CqbMatch.find_cover`.
func find_cover(from: Vector3, threat: Vector3, others: Array = []) -> Vector3:
	var tried := 0
	for p in _near_by(from, threat, 6.0):
		if Firearm.can_see(p + Vector3(0, 1.1, 0), threat):
			continue
		tried += 1
		if tried > 24:
			break
		if not CqbMatch.covered_from(p, threat):
			continue
		var ok := true
		for o in others:
			if (o as Vector3).distance_to(p) < 5.0 or not CqbMatch.covered_from(p, o):
				ok = false
				break
		if ok:
			return p
	return Vector3.INF

## Places near `from` with a clear way to `mark` for a man standing there, the nearest
## first: the deck's answer to `CqbMatch.find_shot`.
func shots_at(from: Vector3, mark: Vector3, reach: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var tried := 0
	for p in _near_by(from, mark, 3.0):
		tried += 1
		if tried > 40 or out.size() >= 4:
			break
		if p.distance_to(mark) <= reach and Firearm.can_see(p + Vector3(0, 1.5, 0), mark):
			out.append(p)
	return out

## Places to stand near `from`, on his own level or the next one over, no nearer than
## `least` to `mark`: the nearest first.
func _near_by(from: Vector3, mark: Vector3, least: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var k: int = _area_l(_inv * from)
	if k < 0:
		return out
	var look: Array = [k]
	for pi in (_by_area[k] as Array):
		var p: Array = portals[pi]
		var o: int = int(p[1]) if int(p[0]) == k else int(p[0])
		if not look.has(o) and not _is_flight(o):
			look.append(o)
	var cand: Array = []
	for j in look:
		var a: Array = areas[j]
		var x: float = float(a[0]) + 0.6
		while x <= float(a[2]) - 0.6:
			var z: float = float(a[1]) + 0.6
			while z <= float(a[3]) - 0.6:
				var p: Vector3 = frame * Vector3(x, y_at(j, x, z), z)
				var d: float = p.distance_to(from)
				if d < 22.0 and p.distance_to(mark) > least:
					cand.append([d + p.distance_to(mark) * 0.05, p])
				z += 1.6
			x += 1.6
	cand.sort_custom(func(u, v) -> bool: return float(u[0]) < float(v[0]))
	for c in cand:
		out.append(c[1])
	return out

## Whether `p` is on the plan at all, near enough: what the fight's `covers`
## asks of the street grid.
func covers(p: Vector3) -> bool:
	return free_near(p).distance_to(p) < 30.0
