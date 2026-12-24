class_name FallenRubble
extends Node3D
## What a tower that fell over left lying in the street: great slabs of it, and
## of what it came down on, each one solid. A blast cuts them up -- it splits a
## slab into pieces no bigger than it reaches across and takes away the ones it
## is on -- so a street can be cleared of it, a charge at a time. And it does
## not lie still for a blast: what has lost what it was lying on drops, and for
## a while after, what is piled up high or stands on its end gives way, with a
## cloud of dust. Left alone, it lies where it fell.
##
## All of it decided the same on every machine: where the slabs lie is worked
## out from where the tower lay, not thrown; the blasts that cut them are the
## blasts every machine replays (`Scenery.damage_area`); and they give way in
## turn on the tick count, most unstable first. Drawn as one multimesh for the
## lot, so a tower's worth costs a draw.

static var live: Array = []
## Every box a piece of any of them is solid with.
static var _all_ids: Dictionary = {}

static func owns(id: int) -> bool:
	return _all_ids.has(id)

## Broken rock, not concrete: drawn as the crags are (`Crags`).
var rock := false

## Never more pieces than this for one fall: past it, a blast takes pieces
## away rather than cutting them smaller.
const CAP := 260
## Ticks between one piece giving way and the next (60 a second).
const SLUMP_TICKS := 600
## A piece this high off the ground, or this much higher than it is broad,
## is not lying still yet.
const UNSTABLE := 1.6

## Each piece: [foot centre (world), size (x across, y up, z along, in its
## own frame), yaw, obstacle id, style]
var pieces: Array = []
var _dirty := true
## How many more times it gives way (`_slump`): so many after each blast.
var _stirred := 0
const STIR := 3
## The pieces still dropping to where they lie, as drawn: id -> [height, speed].
var _air := {}
## The pieces just laid, as drawn: id -> how long ago. Each comes up out of the
## ground as what it was goes down into it (`BuildingShell.TowerFall`); solid
## there from the first.
var _rise := {}
const RISE := 1.7
var _ticks := 0
var _check := 0
var _owner_town: Node = null
## What has changed near it that it has not looked at yet, as rectangles of
## ground (`ground_moved`), and how far through the field's own changes it has
## read (`Obstacles.edits`) and the bridges' (`RoadNet.cut_gen`).
var _moved: Array[Rect2] = []
var _seen := -1
var _cuts := -1

static func make(parent: Node, town: Node) -> FallenRubble:
	var r := FallenRubble.new()
	r.name = "FallenRubble"
	r._owner_town = town
	parent.add_child(r)
	return r

func _ready() -> void:
	top_level = true
	live.append(self)

func _exit_tree() -> void:
	live.erase(self)
	for p in pieces:
		_forget(p)
	pieces.clear()

## A slab `size` (across, up, along) turned to `yaw`, its middle over `at`:
## laid on whatever is under it there, and solid.
func add_piece(at: Vector3, size: Vector3, yaw: float, sty: Color) -> void:
	if pieces.size() >= CAP:
		return
	var foot: Vector3 = Vector3(at.x, _rest_y(at, size, yaw, -1, true), at.z)
	var id: int = Obstacles.add_box(foot, size.x * 0.5, size.y, size.z * 0.5, yaw)
	_all_ids[id] = true
	if is_instance_valid(_owner_town) and "_boxes" in _owner_town:
		_owner_town._boxes.append(id)
	pieces.append([foot, size, yaw, id, sty])
	_solid(pieces[-1])
	_rise[id] = 0.0
	_dirty = true

# ----------------------------------------------------- solid as it is drawn
## A slab is drawn torn: lower towards its edges, and those bitten into. Solid
## as one whole box it was a wall of air metres high all round, so it is solid
## in blocks, each as high as what is drawn there: its own box (piece[3]) is
## the first of them, and the rest are here, piece[3] -> [ids].
var _more := {}
## About how big a block of it is, and the most of them along a side.
const FIT := 3.0
const FIT_MOST := 5

## Which of the shapes a piece is drawn in: from its size and how it lies, so
## it is the same one -- and as solid -- on every machine.
func _shape_of(p: Array) -> int:
	if p.size() > 5:
		return int(p[5][2])
	var sz: Vector3 = p[1]
	return absi(hash(Vector3i(roundi(sz.x * 10.0), roundi(sz.z * 10.0), roundi(float(p[2]) * 200.0)))) % SHAPES

## The blocks shape `v` is solid in, `nx` by `nz`, of a slab a metre each way:
## [middle x, middle z, half x, half z, height] each.
static var _fits := {}
static func fit(v: int, nx: int, nz: int) -> Array:
	var key := Vector3i(v, nx, nz)
	if _fits.has(key):
		return _fits[key]
	slab_mesh(v)
	var tops: PackedFloat32Array = _tops[v]
	var bites: Array = _bites[v]
	var out: Array = []
	for i in nx:
		for j in nz:
			var a := Vector2(float(i) / nx, float(j) / nz)
			var b := Vector2(float(i + 1) / nx, float(j + 1) / nz)
			var sum := 0.0
			var n := 0
			for x in range(floori(a.x * DRAWN), ceili(b.x * DRAWN) + 1):
				for z in range(floori(a.y * DRAWN), ceili(b.y * DRAWN) + 1):
					sum += tops[x * (DRAWN + 1) + z]
					n += 1
			# in from whichever edges it is at, by what is bitten out of them there
			var lo: Vector2 = a - Vector2(0.5, 0.5)
			var hi: Vector2 = b - Vector2(0.5, 0.5)
			var mean := func(side: int, from: float, to: float) -> float:
				var s := 0.0
				var m := 0
				for k in range(floori(from * DRAWN), ceili(to * DRAWN) + 1):
					# (two of the sides are drawn the other way along)
					s += (bites[side] as PackedFloat32Array)[k if side < 2 else DRAWN - k]
					m += 1
				return s / maxi(m, 1)
			if j == 0:
				lo.y += mean.call(0, a.x, b.x)
			if i == nx - 1:
				hi.x -= mean.call(1, a.y, b.y)
			if j == nz - 1:
				hi.y -= mean.call(2, a.x, b.x)
			if i == 0:
				lo.x += mean.call(3, a.y, b.y)
			out.append([(lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, maxf(hi.x - lo.x, 0.02) * 0.5,
				maxf(hi.y - lo.y, 0.02) * 0.5, sum / maxi(n, 1)])
	_fits[key] = out
	return out

## Piece `p` put in the field where it lies, as it is drawn.
func _solid(p: Array) -> void:
	var id: int = p[3]
	var foot: Vector3 = p[0]
	var sz: Vector3 = p[1]
	var yaw: float = p[2]
	if rock:
		Obstacles.move_box(id, foot, sz.x * 0.5, sz.y, sz.z * 0.5, yaw)
		return
	var blocks: Array = fit(_shape_of(p), clampi(roundi(sz.x / FIT), 1, FIT_MOST), clampi(roundi(sz.z / FIT), 1, FIT_MOST))
	var ids: Array = _more.get(id, [])
	while ids.size() > blocks.size() - 1:
		var spare: int = ids.pop_back()
		Obstacles.remove(spare)
		_all_ids.erase(spare)
	var b := Basis(Vector3.UP, yaw)
	for k in blocks.size():
		var f: Array = blocks[k]
		var at: Vector3 = foot + b * Vector3(float(f[0]) * sz.x, 0.0, float(f[1]) * sz.z)
		if k > 0 and ids.size() < k:
			var nid: int = Obstacles.add_box(at, float(f[2]) * sz.x, float(f[4]) * sz.y, float(f[3]) * sz.z, yaw)
			ids.append(nid)
			_all_ids[nid] = true
			if is_instance_valid(_owner_town) and "_boxes" in _owner_town:
				_owner_town._boxes.append(nid)
			continue
		Obstacles.move_box(id if k == 0 else int(ids[k - 1]), at, float(f[2]) * sz.x, float(f[4]) * sz.y, float(f[3]) * sz.z, yaw)
	_more[id] = ids

## All of a piece's blocks out of the field.
func _unsolid(id: int) -> void:
	for k in _blocks_of(id):
		Obstacles.remove(k)

func _blocks_of(id: int) -> PackedInt32Array:
	var ids := PackedInt32Array([id])
	for k in _more.get(id, []):
		ids.append(int(k))
	return ids

## The highest thing under a piece's footprint, it not counted.
## `low`: a slab of a tower being laid. What it came down on is still on its
## way down, and it is not to be laid up on the roof of that and dropped after:
## only what lies low counts, a heap or another slab.
const LIE_LOW := 6.0

func _rest_y(at: Vector3, size: Vector3, yaw: float, own: int, low := false) -> float:
	var ids := _blocks_of(own) if own >= 0 else PackedInt32Array()
	var was := Obstacles.hush(ids)
	var b := Basis(Vector3.UP, yaw)
	var top := -INF
	for u in [-0.4, 0.0, 0.4]:
		for v in [-0.4, 0.0, 0.4]:
			var q: Vector3 = at + b * Vector3(size.x * float(u), 0.0, size.z * float(v))
			var g: float = Sim.height_at(q.x, q.z)
			top = maxf(top, maxf(g, Obstacles.floor_under(q.x, q.z, (g + LIE_LOW) if low else (at.y + (size.y * 0.5 if rock else size.y + 60.0)))))
	Obstacles.unhush(ids, was)
	return top - 0.25

## A blast of reach `r` at `pos`: every fall's pieces it reaches cut up and the
## ones it is on taken away. On every machine, as every machine replays it.
static func blast_all(pos: Vector3, r: float, concrete_only := false) -> void:
	for f in live:
		if is_instance_valid(f) and not (concrete_only and (f as FallenRubble).rock):
			(f as FallenRubble).blast(pos, r)

func blast(pos: Vector3, r: float) -> void:
	if r < 1.0:
		return
	if rock:
		_blast_rock(pos, r)
		return
	var hit := false
	var near: bool = pieces.any(func(p: Array) -> bool: return _dist(p, pos) < r)
	if near:
		_stirred = STIR
	var keep: Array = []
	var cut: float = maxf(2.5, r * 0.9)
	var queue: Array = pieces.duplicate()
	pieces.clear()
	while not queue.is_empty():
		var p: Array = queue.pop_back()
		var d: float = _dist(p, pos)
		if d > r:
			keep.append(p)
			continue
		hit = true
		var sz: Vector3 = p[1]
		var longest: float = maxf(sz.x, sz.z)
		if longest > cut and keep.size() + queue.size() < CAP:
			# split across its longest side, and see to each half
			_forget(p)
			var b := Basis(Vector3.UP, float(p[2]))
			var ax: Vector3 = Vector3(1, 0, 0) if sz.x >= sz.z else Vector3(0, 0, 1)
			var hs: Vector3 = sz - ax * (sz.dot(ax) * 0.5)
			for sgn in [-1.0, 1.0]:
				var c: Vector3 = (p[0] as Vector3) + b * (ax * sz.dot(ax) * 0.25 * float(sgn))
				var id: int = Obstacles.add_box(c, hs.x * 0.5, hs.y, hs.z * 0.5, float(p[2]))
				_all_ids[id] = true
				if is_instance_valid(_owner_town) and "_boxes" in _owner_town:
					_owner_town._boxes.append(id)
				queue.append([c, hs, p[2], id, p[4]])
			continue
		var mid: Vector3 = (p[0] as Vector3) + Vector3(0, sz.y * 0.5, 0)
		if mid.distance_to(pos) < r * 0.8 or sz.y < 1.2:
			# blown away: lumps and dust where it was
			_forget(p)
			_crumble_fx(mid, sz, p[4], pos)
		else:
			# knocked lower
			var low: Vector3 = Vector3(sz.x, sz.y * 0.6, sz.z)
			p[1] = low
			keep.append(p)
	pieces = keep
	if hit:
		_dirty = true
		_resettle(pos, r + 20.0)
		Effects.wake_near(pos, r + 20.0)

## How far `pos` is from the nearest point of a piece.
func _dist(p: Array, pos: Vector3) -> float:
	var b := Basis(Vector3.UP, float(p[2]))
	var sz: Vector3 = p[1]
	var lp: Vector3 = b.inverse() * (pos - (p[0] as Vector3))
	var q := Vector3(clampf(lp.x, -sz.x * 0.5, sz.x * 0.5), clampf(lp.y, 0.0, sz.y),
		clampf(lp.z, -sz.z * 0.5, sz.z * 0.5))
	return lp.distance_to(q)

## The ground has gone down within `reach` of `at` (`Craters.dig`): whatever
## lies there may have lost what it was lying on.
static func ground_moved(at: Vector3, reach: float) -> void:
	for f in live:
		if is_instance_valid(f):
			(f as FallenRubble)._moved.append(Rect2(at.x - reach, at.z - reach, reach * 2.0, reach * 2.0))

## Whatever has lost what it lay on, down onto what is under it now: only what
## lies where something has changed since this last looked. It was every piece
## of it, twice a second for as long as it lay there, each taken out of the
## field and put back whether it had moved or not -- a tenth of a second at a
## time for a tower's worth. And each putting back was a change to the field,
## so the men's routes round it were surveyed again as often (`CqbMatch.
## _refresh_routes`, `Nav._sync`), and each was filed in its squares once more,
## until a round flown past it was tested against the same slab a thousand times.
func _settle_changed() -> void:
	var cut: bool = _cuts != Sim.roads.cut_gen
	_cuts = Sim.roads.cut_gen
	if _seen == Obstacles.edit_count() and _moved.is_empty() and not cut:
		return
	var seen: int = _seen
	var moved := _moved
	_seen = Obstacles.edit_count()
	_moved = []
	if pieces.is_empty():
		return
	if seen < Obstacles.edit_base or cut:
		# just laid, fallen behind, or a bridge down: all of it
		_resettle()
		return
	var all := _under(pieces[0])
	for p in pieces:
		all = all.merge(_under(p))
	# the squares of ground, under any of it, where something is not as it was
	var touched := {}
	for k in range(seen - Obstacles.edit_base, Obstacles.edits.size()):
		_touch(touched, Obstacles.edits[k], all)
	for m in moved:
		_touch(touched, m, all)
	if not touched.is_empty():
		_resettle(Vector3.ZERO, INF, touched)

## The ground a piece may lie over, whichever way it is turned.
static func _under(p: Array) -> Rect2:
	var foot: Vector3 = p[0]
	var r: float = Vector2((p[1] as Vector3).x, (p[1] as Vector3).z).length() * 0.5
	return Rect2(foot.x - r, foot.z - r, r * 2.0, r * 2.0)

## The side of a square of ground, metres.
const LOOK := 8.0

static func _touch(squares: Dictionary, what: Rect2, within: Rect2) -> void:
	if not what.intersects(within, true):
		return
	var r: Rect2 = what.intersection(within)
	for j in range(floori(r.position.y / LOOK), floori(r.end.y / LOOK) + 1):
		for i in range(floori(r.position.x / LOOK), floori(r.end.x / LOOK) + 1):
			squares[Vector2i(i, j)] = true

static func _touched(squares: Dictionary, r: Rect2) -> bool:
	for j in range(floori(r.position.y / LOOK), floori(r.end.y / LOOK) + 1):
		for i in range(floori(r.position.x / LOOK), floori(r.end.x / LOOK) + 1):
			if squares.has(Vector2i(i, j)):
				return true
	return false

## Each piece down onto whatever is under it now, lowest first, so a pile
## comes down in order. Only those within `reach` of `about`, and only those over
## any of the squares of ground `on`, if it is given any.
func _resettle(about := Vector3.ZERO, reach := INF, on := {}) -> void:
	var loose: Array = []
	pieces.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).y < (b[0] as Vector3).y)
	for p in pieces:
		var foot: Vector3 = p[0]
		var sz: Vector3 = p[1]
		if Vector2(foot.x - about.x, foot.z - about.z).length() > reach + maxf(sz.x, sz.z) * 0.5:
			continue
		if not on.is_empty() and not _touched(on, _under(p)):
			continue
		var y: float = _rest_y(foot, sz, float(p[2]), int(p[3]))
		if rock and y < foot.y - 0.3:
			# nothing under it: it falls, and rolls where it will, and what
			# was lying on it finds nothing there
			_unsolid(int(p[3]))
			loose.append(p)
			continue
		if y < foot.y - 0.3:
			# solid there at once; seen to drop there
			if not _air.has(int(p[3])):
				_air[int(p[3])] = [foot.y, 0.0, foot.y - y > 3.0]
			foot = Vector3(foot.x, y, foot.z)
			p[0] = foot
			_dirty = true
		_solid(p)
	for p in loose:
		_let_go(p, Vector3.ZERO, Vector3.ZERO)

# ------------------------------------------------------------ rock in motion
## A lump of rock on the move: thrown, tumbling, rolling down the hill it is
## on, knocking into the others, till it comes to rest on one of its faces and
## is a piece like any other. Stepped a tick at a time from what threw it, with
## nothing random in it, so it goes the same way on every machine.
class Lump:
	var at: Vector3
	var size: Vector3
	var q := Quaternion.IDENTITY
	var vel: Vector3
	var spin: Vector3
	var shape := 0
	var sty: Color
	var r := 1.0
	var t := 0.0
	var still := 0.0

var flying: Array[Lump] = []
var _fly_mms: Array = []
const G := 9.81
## Longer than this on the move and it stops the next time it touches ground.
const FLY_FOR := 14.0

## Throw a lump of rock `size`, its middle at `at`.
func throw_lump(at: Vector3, size: Vector3, q: Quaternion, vel: Vector3, spin: Vector3, shape: int, sty: Color) -> void:
	if pieces.size() + flying.size() >= CAP:
		if pieces.is_empty():
			return
		# the one that has lain there longest makes room
		_forget(pieces.pop_front())
		_dirty = true
	var l := Lump.new()
	l.at = at
	l.size = size
	l.q = q
	l.vel = vel
	l.spin = spin
	l.shape = shape % SHAPES
	l.sty = sty
	l.r = (size.x + size.y + size.z) / 6.0 * 0.9
	flying.append(l)

func _forget(p: Array) -> void:
	_unsolid(int(p[3]))
	_all_ids.erase(int(p[3]))
	for k in _more.get(int(p[3]), []):
		_all_ids.erase(int(k))
	_more.erase(int(p[3]))

## A piece lying still is on the move again.
func _let_go(p: Array, vel: Vector3, spin: Vector3) -> void:
	pieces.erase(p)
	_forget(p)
	_dirty = true
	var sz: Vector3 = p[1]
	var mid: Vector3 = (p[0] as Vector3) + Vector3(0, sz.y * 0.5, 0)
	if p.size() > 5:
		throw_lump(mid, p[5][1], p[5][0], vel, spin, p[5][2], p[4])
	else:
		throw_lump(mid, sz, Quaternion(Vector3.UP, float(p[2])), vel, spin, int(p[3]), p[4])

## How far a lump reaches from its middle along `n`, turned as it is: less
## than its box's corners, which it has not got.
static func _reach(l: Lump, n: Vector3) -> float:
	var b := Basis(l.q)
	return 0.86 * 0.5 * (absf(b.x.dot(n)) * l.size.x + absf(b.y.dot(n)) * l.size.y + absf(b.z.dot(n)) * l.size.z)

func _step_lumps(dt: float) -> void:
	for l in flying:
		l.t += dt
		l.vel.y -= G * dt
		var was: Vector3 = l.at
		l.at += l.vel * dt
		if l.spin.length_squared() > 1e-6:
			l.q = (Quaternion(l.spin.normalized(), l.spin.length() * dt) * l.q).normalized()
		# a wall, or rock still standing, in the way of it
		if Vector2(l.vel.x, l.vel.z).length_squared() > 1.0:
			var ahead: Vector3 = Vector3(l.vel.x, 0.0, l.vel.z).normalized() * l.r * 0.5
			var wall: int = Obstacles.blocks(l.at + ahead, 0.1)
			if wall >= 0 and Obstacles.blocks(was + ahead, 0.1) != wall and not _all_ids.has(wall):
				l.at.x = was.x
				l.at.z = was.z
				l.vel = Vector3(-l.vel.x * 0.3, l.vel.y, -l.vel.z * 0.3)
				l.spin *= 0.5
		var g: float = Sim.height_at(l.at.x, l.at.z)
		var top: float = Obstacles.floor_under(l.at.x, l.at.z, l.at.y)
		var n := Vector3.UP
		if top > g:
			g = top
		elif l.at.y - g < l.r * 2.5:
			n = Sim.normal_at(l.at.x, l.at.z)
		var gap: float = (l.at.y - g) * n.y - _reach(l, n)
		if gap > 0.0:
			l.still = 0.0
			continue
		l.at += n * minf(-gap, 0.25 + l.r * 0.2)
		var into: float = l.vel.dot(n)
		if into < 0.0:
			if into < -5.0:
				_thud(l, -into)
			l.vel -= n * into * (1.22 if into < -1.5 else 1.0)
		# rubbing along the ground, and turned by it: a lump rolls, badly
		var along: Vector3 = l.vel - n * l.vel.dot(n)
		var slow: float = along.length()
		var drag: float = G * n.y * (0.30 if slow > 1.5 else 0.55) * dt
		l.vel -= along.normalized() * minf(drag, slow)
		l.spin = l.spin.lerp(n.cross(along) / maxf(l.r, 0.2), clampf(dt * 9.0, 0.0, 1.0))
		# and slow, it goes over onto the face it is nearest to lying on
		var b := Basis(l.q)
		var up_i := 0
		for i in 3:
			if absf(b[i].dot(n)) > absf(b[up_i].dot(n)):
				up_i = i
		var face: Vector3 = b[up_i] * signf(b[up_i].dot(n))
		var off: float = face.angle_to(n)
		if slow < 2.2:
			var ax: Vector3 = face.cross(n)
			if ax.length() > 1e-4:
				l.q = (Quaternion(ax.normalized(), minf(off, dt * 3.0)) * l.q).normalized()
			l.spin *= maxf(1.0 - dt * 6.0, 0.0)
		l.still = l.still + dt if (slow < 0.5 and off < 0.12) or l.t > FLY_FOR else 0.0
	# into each other, and into the ones already lying there
	for i in flying.size():
		var a: Lump = flying[i]
		for k in range(i + 1, flying.size()):
			var c: Lump = flying[k]
			var d: Vector3 = c.at - a.at
			var need: float = a.r + c.r
			if d.length_squared() >= need * need:
				continue
			var gap2: float = d.length()
			var nn: Vector3 = d / gap2 if gap2 > 0.01 else Vector3(0.6, 0.0, 0.8)
			var ma: float = a.r * a.r * a.r
			var mc: float = c.r * c.r * c.r
			var fa: float = mc / (ma + mc)
			# apart by degrees: they start packed in the shape of the rock
			var push: float = minf(need - gap2, dt * 6.0)
			a.at -= nn * push * fa
			c.at += nn * push * (1.0 - fa)
			var closing: float = (c.vel - a.vel).dot(nn)
			if closing < 0.0:
				a.vel += nn * closing * 1.15 * fa
				c.vel -= nn * closing * 1.15 * (1.0 - fa)
			if minf(a.still, c.still) <= 0.0 and closing < -1.0:
				a.still = 0.0
				c.still = 0.0
		for p in pieces:
			var ps: Vector3 = p[1]
			var pm: Vector3 = (p[0] as Vector3) + Vector3(0, ps.y * 0.5, 0)
			var pr: float = (ps.x + ps.y + ps.z) / 6.0 * 0.9
			var dp: Vector3 = a.at - pm
			var np: float = a.r + pr
			if dp.length_squared() >= np * np or dp.length_squared() < 1e-4:
				continue
			var dn: Vector3 = dp.normalized()
			a.at += dn * minf(np - dp.length(), dt * 4.0)
			var vn: float = a.vel.dot(dn)
			if vn < 0.0:
				a.vel -= dn * vn * 1.1
	for i in range(flying.size() - 1, -1, -1):
		if flying[i].still > 0.35:
			var done: Lump = flying[i]
			flying.remove_at(i)
			_come_to_rest(done)

## Down for good: solid now, and lying the way it stopped.
func _come_to_rest(l: Lump) -> void:
	var b := Basis(l.q)
	var up_i := 0
	for i in 3:
		if absf(b[i].y) > absf(b[up_i].y):
			up_i = i
	var x_i: int = (up_i + 1) % 3
	var z_i: int = (up_i + 2) % 3
	var side: Vector3 = b[x_i]
	var box := Vector3(l.size[x_i], l.size[up_i], l.size[z_i])
	var yaw: float = atan2(-side.z, side.x)
	var foot := Vector3(l.at.x, l.at.y - box.y * 0.43, l.at.z)
	var id: int = Obstacles.add_box(foot, box.x * 0.42, box.y * 0.9, box.z * 0.42, yaw)
	_all_ids[id] = true
	pieces.append([foot, box, yaw, id, l.sty, [l.q, l.size, l.shape]])
	_dirty = true

func _thud(l: Lump, hard: float) -> void:
	var world: Node = get_tree().current_scene
	if world == null or l.r < 0.6:
		return
	Effects.dust(world, l.at - Vector3(0, l.r, 0), l.r * 1.5)
	Sfx.play_at(world, "thump", l.at, clampf(-10.0 + hard + l.r * 2.0, -10.0, 4.0), clampf(1.1 - l.r * 0.15, 0.5, 1.1), 700.0)

## A blast on broken rock: the lumps it reaches are thrown, the big ones in
## two, and what is small and right on it is gone to gravel.
func _blast_rock(pos: Vector3, r: float) -> void:
	for l in flying:
		var df: Vector3 = l.at - pos
		# (not the ones this same blast has just broken off and thrown)
		if l.t > 0.1 and df.length() < r * 1.5:
			l.vel += (df.normalized() + Vector3(0, 0.5, 0)) * _kick(r, df.length(), l.r)
	for p in pieces.duplicate():
		var d: float = _dist(p, pos)
		if d > r:
			continue
		var sz: Vector3 = p[1]
		var mid: Vector3 = (p[0] as Vector3) + Vector3(0, sz.y * 0.5, 0)
		var away: Vector3 = mid - pos
		away.y = maxf(away.y, 0.0)
		away = (away.normalized() if away.length() > 0.05 else Vector3.UP) + Vector3(0, 0.6, 0)
		var lump_r: float = (sz.x + sz.y + sz.z) / 6.0
		var v: Vector3 = away * _kick(r, d, lump_r)
		if lump_r < 0.55 and d < r * 0.6:
			pieces.erase(p)
			_forget(p)
			_dirty = true
			_crumble_fx(mid, sz, p[4], pos)
			continue
		if lump_r < 0.8 or d > r * 0.6:
			_let_go(p, v, v.cross(Vector3.DOWN) / maxf(lump_r, 0.3) * 0.5)
			continue
		pieces.erase(p)
		_forget(p)
		_dirty = true
		var b := Basis(Vector3.UP, float(p[2]))
		var ax: Vector3 = Vector3(1, 0, 0) if sz.x >= sz.z else Vector3(0, 0, 1)
		var hs: Vector3 = sz - ax * (sz.dot(ax) * 0.45)
		for sgn: float in [-1.0, 1.0]:
			var out: Vector3 = b * ax * sgn
			throw_lump(mid + out * sz.dot(ax) * 0.26, hs, Quaternion(b), v + out * 2.0,
				(v + out * 2.0).cross(Vector3.DOWN) / maxf(lump_r, 0.3) * 0.6, int(p[3]) + int(sgn > 0.0), p[4])
	_resettle()
	Effects.wake_near(pos, r + 20.0)

## How fast a blast of reach `r`, `d` away, throws a lump: a big one hardly.
static func _kick(r: float, d: float, lump_r: float) -> float:
	return clampf(r * 0.8 * (1.0 - clampf(d / (r * 1.5), 0.0, 1.0)) / pow(maxf(lump_r, 0.6), 1.5), 0.0, 8.0)

func _draw_flying() -> void:
	if _fly_mms.is_empty():
		if flying.is_empty():
			return
		for v in SHAPES:
			_fly_mms.append(_new_mm(v))
	var n: Array = [0, 0, 0]
	for l in flying:
		n[l.shape] += 1
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for l in flying:
		lo = lo.min(l.at)
		hi = hi.max(l.at)
	for v in SHAPES:
		MeshKit.set_count((_fly_mms[v] as MultiMeshInstance3D).multimesh, n[v])
		if not flying.is_empty():
			(_fly_mms[v] as MultiMeshInstance3D).custom_aabb = AABB(lo - Vector3.ONE * 15.0, hi - lo + Vector3.ONE * 30.0)
	n = [0, 0, 0]
	for l in flying:
		var mm: MultiMesh = (_fly_mms[l.shape] as MultiMeshInstance3D).multimesh
		mm.set_instance_transform(n[l.shape], _lump_xf(l.at, l.q, l.size))
		mm.set_instance_color(n[l.shape], Color.WHITE)
		n[l.shape] += 1

## Where the mesh of a lump goes, given its middle: it stands on its foot.
static func _lump_xf(mid: Vector3, q: Quaternion, size: Vector3) -> Transform3D:
	var b := Basis(q)
	return Transform3D(b * Basis.from_scale(size), mid - b.y * size.y * 0.5)

func _new_mm(v: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = NatureMeshes.crag_mesh(v) if rock else slab_mesh(v)
	var mmi := MultiMeshInstance3D.new()
	# which lump is which in it changes as they come to rest: drawn part way
	# from one's place to another's they streaked across the hill
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.multimesh = mm
	add_child(mmi)
	mmi.global_transform = Transform3D.IDENTITY
	return mmi

func _physics_process(delta: float) -> void:
	if not flying.is_empty():
		_step_lumps(delta)
		_draw_flying()
	_ticks += 1
	_check += 1
	# what lost what it lay on drops, a few times a second
	if _check >= 30:
		_check = 0
		_settle_changed()
	if _ticks >= SLUMP_TICKS and not rock:
		_ticks = 0
		if _stirred > 0:
			_stirred -= 1
			_slump()
	if not _air.is_empty():
		_drop_drawn(delta)
	if not _rise.is_empty():
		for id in _rise.keys():
			_rise[id] = float(_rise[id]) + delta
			if float(_rise[id]) >= RISE:
				_rise.erase(id)
		_dirty = true
	if _dirty:
		_dirty = false
		_draw()

func _drop_drawn(delta: float) -> void:
	var still := {}
	for p in pieces:
		var a: Variant = _air.get(int(p[3]))
		if a == null:
			continue
		a[1] = float(a[1]) + G * delta
		a[0] = float(a[0]) - float(a[1]) * delta
		var foot: Vector3 = p[0]
		if float(a[0]) > foot.y:
			still[int(p[3])] = a
		elif bool(a[2]):
			Effects.dust(get_tree().current_scene, foot + Vector3.UP, 3)
	_air = still
	_dirty = true

## The least stable piece gives way: it breaks in two, lower and spread,
## and comes down onto whatever is under it.
func _slump() -> void:
	var worst := -1
	var worst_v := UNSTABLE
	for i in pieces.size():
		var q: Array = pieces[i]
		var qf: Vector3 = q[0]
		var qs: Vector3 = q[1]
		var g: float = Sim.height_at(qf.x, qf.z)
		var v: float = (qf.y - g) + maxf(0.0, qs.y - 0.8 * minf(qs.x, qs.z))
		if v > worst_v:
			worst_v = v
			worst = i
	if worst < 0:
		return
	var p: Array = pieces[worst]
	pieces.remove_at(worst)
	_forget(p)
	var sz: Vector3 = p[1]
	var b := Basis(Vector3.UP, float(p[2]))
	var ax: Vector3 = Vector3(1, 0, 0) if sz.x >= sz.z else Vector3(0, 0, 1)
	var hs: Vector3 = sz - ax * (sz.dot(ax) * 0.5)
	hs.y *= 0.7
	var foot: Vector3 = p[0]
	for sgn in [-1.0, 1.0]:
		var c: Vector3 = foot + b * (ax * sz.dot(ax) * 0.33 * float(sgn))
		var id: int = Obstacles.add_box(c, hs.x * 0.5, hs.y, hs.z * 0.5, float(p[2]))
		_all_ids[id] = true
		if is_instance_valid(_owner_town) and "_boxes" in _owner_town:
			_owner_town._boxes.append(id)
		pieces.append([c, hs, p[2], id, p[4]])
	_resettle(foot, maxf(sz.x, sz.z) + 20.0)
	Effects.wake_near(foot, maxf(sz.x, sz.z) + 4.0)
	var world: Node = get_tree().current_scene
	CollapseDust.burst(world, Transform3D(b, Vector3(foot.x, Sim.height_at(foot.x, foot.z), foot.z)),
		Vector2(sz.x * 0.5, sz.z * 0.5), 0.0, maxf(foot.y - Sim.height_at(foot.x, foot.z), 0.0) + sz.y,
		0.35)
	Sfx.play_at(world, "thump", foot + Vector3(0, sz.y * 0.5, 0), 3.0, randf_range(0.5, 0.7), 900.0)
	_dirty = true

func _crumble_fx(mid: Vector3, sz: Vector3, sty: Color, from: Vector3) -> void:
	var world: Node = get_tree().current_scene
	if world == null:
		return
	CollapseDust.burst(world, Transform3D(Basis.IDENTITY, Vector3(mid.x, mid.y - sz.y * 0.5, mid.z)),
		Vector2(sz.x * 0.5, sz.z * 0.5), 0.0, sz.y + 2.0, 0.3)
	var away: Vector3 = (mid - from)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	for k in 3:
		var ls := Vector3(randf_range(0.8, 1.8), randf_range(0.6, 1.2), randf_range(0.8, 1.8))
		var dbr := Effects.Debris.new()
		var lm: MultiMeshInstance3D = BuildingShell.block_drawn(ls, sty)
		lm.position = Vector3(0, -ls.y * 0.5, 0)
		dbr.add_child(lm)
		world.add_child(dbr)
		dbr.global_position = mid + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1))
		dbr.reset_physics_interpolation()
		dbr.vel = away * randf_range(3.0, 7.0) + Vector3(0, randf_range(2.0, 5.0), 0)
		dbr.spin = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		dbr.lie = ls
		dbr.rest_offset = ls.y * 0.5
		dbr.life = 40.0

## All of it drawn as broken concrete, three shapes of slab between them,
## one multimesh each: redrawn only when something has moved.
const SHAPES := 3
var _mms: Array = []

func _draw() -> void:
	if _mms.is_empty():
		for v in SHAPES:
			_mms.append(_new_mm(v))
	var lists: Array = [[], [], []]
	for p in pieces:
		lists[_shape_of(p)].append(p)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p in pieces:
		lo = lo.min(p[0] as Vector3)
		hi = hi.max(p[0] as Vector3)
	for v in SHAPES:
		var mmi: MultiMeshInstance3D = _mms[v]
		var mm: MultiMesh = mmi.multimesh
		var l: Array = lists[v]
		MeshKit.set_count(mm, l.size())
		for i in l.size():
			var p: Array = l[i]
			var sz: Vector3 = p[1]
			var ft: Vector3 = p[0]
			if _air.has(int(p[3])):
				ft.y = maxf(ft.y, float(_air[int(p[3])][0]))
			if _rise.has(int(p[3])):
				ft.y -= sz.y * 1.1 * (1.0 - smoothstep(0.0, 1.0, float(_rise[int(p[3])]) / RISE))
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(p[2])) * Basis.from_scale(sz), ft) if p.size() < 6 \
				else _lump_xf((p[0] as Vector3) + Vector3(0, sz.y * 0.43, 0), p[5][0], p[5][1]))
			# the concrete grey, a little of the paint it had on it
			var sty: Color = p[4]
			var c: Color = Color(1, 1, 1) if rock else Color(0.36, 0.34, 0.31).lerp(Color(sty.r, sty.g, sty.b) * 0.6, 0.2)
			mm.set_instance_color(i, c)
		if not pieces.is_empty():
			mmi.custom_aabb = AABB(lo - Vector3(40, 5, 40), hi - lo + Vector3(80, 50, 80))

static var _slabs: Array = []
## What is drawn of each shape: how high its top is at every corner of the
## `DRAWN` squares a side it is made of, and how far each edge is bitten in.
const DRAWN := 9
static var _tops := {}
static var _bites := {}
static var _slab_mat: StandardMaterial3D = null

## A slab of broken concrete a metre each way, standing on its foot at the
## origin: its top torn and uneven, the floor it was showing as a level at
## the top of its sides, its edges bitten off, lumps of it lying on it, ends
## of bar sticking out of the breaks. Shaded darker in the cracks.
static func slab_mesh(v: int) -> ArrayMesh:
	if _slabs.size() > v and _slabs[v] != null:
		return _slabs[v]
	if _slab_mat == null:
		_slab_mat = StandardMaterial3D.new()
		_slab_mat.vertex_color_use_as_albedo = true
		_slab_mat.roughness = 0.97
		_slab_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var noise := FastNoiseLite.new()
	noise.seed = 811 + v * 97
	noise.frequency = 2.3
	noise.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 5501 + v * 31
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := DRAWN
	# the height of the top at a point of the unit square, and how far in the
	# edge is bitten there
	var top := func(x: float, z: float) -> float:
		var e: float = minf(0.5 - absf(x), 0.5 - absf(z))
		var edge: float = clampf(1.0 - e / 0.18, 0.0, 1.0)
		return clampf(0.82 + noise.get_noise_2d(x * 3.0, z * 3.0) * 0.22 - edge * 0.3
			- maxf(noise.get_noise_2d(x * 9.0 + 40.0, z * 9.0) - 0.25, 0.0) * 0.6, 0.15, 1.0)
	var bite := func(t: float, side: int) -> float:
		return maxf(noise.get_noise_2d(t * 5.0 + float(side) * 17.0, 3.0), 0.0) * 0.16
	var shade := func(y: float, k: float) -> Color:
		var g: float = clampf(0.72 + k * 0.4 + (y - 0.6) * 0.25, 0.35, 1.0)
		return Color(g, g, g)
	var hs := PackedFloat32Array()
	for i in n + 1:
		for j in n + 1:
			hs.append(top.call(float(i) / n - 0.5, float(j) / n - 0.5))
	_tops[v] = hs
	var bs: Array = []
	for side in 4:
		var row := PackedFloat32Array()
		for i in n + 1:
			row.append(bite.call(float(i) / n - 0.5, side))
		bs.append(row)
	_bites[v] = bs
	# the top
	for i in n:
		for j in n:
			var x0: float = float(i) / n - 0.5
			var x1: float = float(i + 1) / n - 0.5
			var z0: float = float(j) / n - 0.5
			var z1: float = float(j + 1) / n - 0.5
			var q := [Vector3(x0, top.call(x0, z0), z0), Vector3(x1, top.call(x1, z0), z0),
				Vector3(x1, top.call(x1, z1), z1), Vector3(x0, top.call(x0, z1), z1)]
			for tri in [[0, 2, 1], [0, 3, 2]]:
				for k in tri:
					var p: Vector3 = q[k]
					st.set_color(shade.call(p.y, noise.get_noise_2d(p.x * 7.0, p.z * 7.0)))
					st.add_vertex(p)
	# the sides: the slab's edge round, bitten into, up to where the top is
	for side in 4:
		for i in n:
			var t0: float = float(i) / n - 0.5
			var t1: float = float(i + 1) / n - 0.5
			var a: Vector3
			var b: Vector3
			match side:
				0: a = Vector3(t0, 0, -0.5); b = Vector3(t1, 0, -0.5)
				1: a = Vector3(0.5, 0, t0); b = Vector3(0.5, 0, t1)
				2: a = Vector3(-t0, 0, 0.5); b = Vector3(-t1, 0, 0.5)
				_: a = Vector3(-0.5, 0, -t0); b = Vector3(-0.5, 0, -t1)
			var inward: Vector3 = -Vector3(a.x if side % 2 == 1 else 0.0, 0, a.z if side % 2 == 0 else 0.0).normalized()
			var ba: float = bite.call(t0, side)
			var bb: float = bite.call(t1, side)
			var a2: Vector3 = a + inward * ba
			var b2: Vector3 = b + inward * bb
			var ha: float = top.call(clampf(a.x, -0.5, 0.5), clampf(a.z, -0.5, 0.5))
			var hb: float = top.call(clampf(b.x, -0.5, 0.5), clampf(b.z, -0.5, 0.5))
			var quad := [Vector3(a2.x, 0, a2.z), Vector3(b2.x, 0, b2.z),
				Vector3(b2.x, hb, b2.z), Vector3(a2.x, ha, a2.z)]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for k in tri:
					var p: Vector3 = quad[k]
					# the floor slab it was: a darker level band near the top
					var band: float = -0.25 if absf(p.y - 0.62) < 0.06 else 0.0
					st.set_color(shade.call(p.y * 0.7, -0.2 + band + noise.get_noise_2d(p.x * 6.0 + p.z * 6.0, p.y * 6.0) * 0.6))
					st.add_vertex(p)
	# lumps lying on it
	for k in 9:
		var cx: float = rng.randf_range(-0.38, 0.38)
		var cz: float = rng.randf_range(-0.38, 0.38)
		var s := Vector3(rng.randf_range(0.06, 0.16), rng.randf_range(0.05, 0.12), rng.randf_range(0.06, 0.16))
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
		var c := Vector3(cx, top.call(cx, cz) + s.y * 0.3, cz)
		_lump(st, b, s, c, Color(0.8, 0.78, 0.74) * rng.randf_range(0.75, 1.0))
	# bar out of the breaks
	for k in 6:
		var side2: int = k % 4
		var t: float = rng.randf_range(-0.4, 0.4)
		var o: Vector3 = [Vector3(t, 0.55, -0.5), Vector3(0.5, 0.55, t), Vector3(t, 0.55, 0.5), Vector3(-0.5, 0.55, t)][side2]
		var out: Vector3 = Vector3(o.x if side2 % 2 == 1 else 0.0, rng.randf_range(0.0, 0.3), o.z if side2 % 2 == 0 else 0.0).normalized()
		_lump(st, Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT), Vector3(0.012, 0.012, 0.16),
			o + out * 0.07, Color(0.32, 0.22, 0.17))
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, _slab_mat)
	while _slabs.size() <= v:
		_slabs.append(null)
	_slabs[v] = m
	return m

static func _lump(st: SurfaceTool, b: Basis, s: Vector3, c: Vector3, col: Color) -> void:
	var corners: Array = []
	for i in 8:
		corners.append(c + b * Vector3(s.x if i & 1 else -s.x, s.y if i & 2 else -s.y, s.z if i & 4 else -s.z))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for k in tri:
				st.set_color(col)
				st.add_vertex(corners[f[k]])
