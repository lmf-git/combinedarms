class_name FallenRubble
extends Node3D
## What a tower that fell over left lying in the street: great slabs of it, and
## of what it came down on, each one solid. A blast cuts them up -- it splits a
## slab into pieces no bigger than it reaches across and takes away the ones it
## is on -- so a street can be cleared of it, a charge at a time. And it does
## not lie still: what has lost what it was lying on drops, and what is piled
## up high or stands on its end gives way now and then, with a cloud of dust,
## until it is all lying low.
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
var _ticks := 0
var _check := 0
var _owner_town: Node = null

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
		Obstacles.remove(int(p[3]))
		_all_ids.erase(int(p[3]))
	pieces.clear()

## A slab `size` (across, up, along) turned to `yaw`, its middle over `at`:
## laid on whatever is under it there, and solid.
func add_piece(at: Vector3, size: Vector3, yaw: float, sty: Color) -> void:
	if pieces.size() >= CAP:
		return
	var foot: Vector3 = Vector3(at.x, _rest_y(at, size, yaw, -1), at.z)
	var id: int = Obstacles.add_box(foot, size.x * 0.5, size.y, size.z * 0.5, yaw)
	_all_ids[id] = true
	if is_instance_valid(_owner_town) and "_boxes" in _owner_town:
		_owner_town._boxes.append(id)
	pieces.append([foot, size, yaw, id, sty])
	_dirty = true

## The highest thing under a piece's footprint, it not counted.
func _rest_y(at: Vector3, size: Vector3, yaw: float, own: int) -> float:
	if own >= 0:
		Obstacles.remove(own)
	var b := Basis(Vector3.UP, yaw)
	var top := -INF
	for u in [-0.4, 0.0, 0.4]:
		for v in [-0.4, 0.0, 0.4]:
			var q: Vector3 = at + b * Vector3(size.x * float(u), 0.0, size.z * float(v))
			var g: float = Sim.height_at(q.x, q.z)
			top = maxf(top, maxf(g, Obstacles.floor_under(q.x, q.z, at.y + size.y + 60.0)))
	return top - 0.25

## A blast of reach `r` at `pos`: every fall's pieces it reaches cut up and the
## ones it is on taken away. On every machine, as every machine replays it.
static func blast_all(pos: Vector3, r: float) -> void:
	for f in live:
		if is_instance_valid(f):
			(f as FallenRubble).blast(pos, r)

func blast(pos: Vector3, r: float) -> void:
	if r < 1.0:
		return
	var hit := false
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
			Obstacles.remove(int(p[3]))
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
			Obstacles.remove(int(p[3]))
			_crumble_fx(mid, sz, p[4], pos)
		else:
			# knocked lower
			var low: Vector3 = Vector3(sz.x, sz.y * 0.6, sz.z)
			Obstacles.move_box(int(p[3]), p[0], low.x * 0.5, low.y, low.z * 0.5, float(p[2]))
			p[1] = low
			keep.append(p)
	pieces = keep
	if hit:
		_dirty = true
		_resettle()
		Effects.wake_near(pos, r + 20.0)

## How far `pos` is from the nearest point of a piece.
func _dist(p: Array, pos: Vector3) -> float:
	var b := Basis(Vector3.UP, float(p[2]))
	var sz: Vector3 = p[1]
	var lp: Vector3 = b.inverse() * (pos - (p[0] as Vector3))
	var q := Vector3(clampf(lp.x, -sz.x * 0.5, sz.x * 0.5), clampf(lp.y, 0.0, sz.y),
		clampf(lp.z, -sz.z * 0.5, sz.z * 0.5))
	return lp.distance_to(q)

## Each piece down onto whatever is under it now, lowest first, so a pile
## comes down in order.
func _resettle() -> void:
	pieces.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).y < (b[0] as Vector3).y)
	for p in pieces:
		var foot: Vector3 = p[0]
		var sz: Vector3 = p[1]
		var y: float = _rest_y(foot, sz, float(p[2]), int(p[3]))
		if y < foot.y - 0.3:
			if foot.y - y > 3.0:
				Effects.dust(get_tree().current_scene, Vector3(foot.x, y + 1.0, foot.z), 3)
			foot = Vector3(foot.x, y, foot.z)
			p[0] = foot
			_dirty = true
		Obstacles.move_box(int(p[3]), foot, sz.x * 0.5, sz.y, sz.z * 0.5, float(p[2]))

func _physics_process(_delta: float) -> void:
	_ticks += 1
	_check += 1
	# what lost what it lay on drops, a couple of times a second
	if _check >= 30:
		_check = 0
		_resettle()
	if _ticks >= SLUMP_TICKS:
		_ticks = 0
		_slump()
	if _dirty:
		_dirty = false
		_draw()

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
	Obstacles.remove(int(p[3]))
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
	_resettle()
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
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = NatureMeshes.crag_mesh(v) if rock else slab_mesh(v)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			add_child(mmi)
			mmi.global_transform = Transform3D.IDENTITY
			_mms.append(mmi)
	var lists: Array = [[], [], []]
	for p in pieces:
		lists[int(p[3]) % SHAPES].append(p)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p in pieces:
		lo = lo.min(p[0] as Vector3)
		hi = hi.max(p[0] as Vector3)
	for v in SHAPES:
		var mmi: MultiMeshInstance3D = _mms[v]
		var mm: MultiMesh = mmi.multimesh
		var l: Array = lists[v]
		mm.instance_count = l.size()
		for i in l.size():
			var p: Array = l[i]
			var sz: Vector3 = p[1]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(p[2])) * Basis.from_scale(sz), p[0]))
			# the concrete grey, a little of the paint it had on it
			var sty: Color = p[4]
			var c: Color = Color(1, 1, 1) if rock else Color(0.36, 0.34, 0.31).lerp(Color(sty.r, sty.g, sty.b) * 0.6, 0.2)
			mm.set_instance_color(i, c)
		if not pieces.is_empty():
			mmi.custom_aabb = AABB(lo - Vector3(40, 5, 40), hi - lo + Vector3(80, 50, 80))

static var _slabs: Array = []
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
	var n := 9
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
