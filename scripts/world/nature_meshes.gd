class_name NatureMeshes
extends RefCounted
## The trees and rocks of the open country, as they are drawn: a broadleaf with
## a trunk that leans and forks into boughs, each bough ending in a clump of
## leaves, the clumps lit lighter on top and darker under; a pine of ragged,
## drooping tiers; a rock broken and weathered, darker in its cracks, with
## lichen on its top. The same sizes as before (`Scenery.SCAT_TALL`,
## `SCAT_CROWN`), so the boxes that make them solid still fit them.
##
## They were lathe turnings -- a stick and a spinning top -- and there are a
## few hundred thousand of them, so each carries its own coarser shapes for
## when it is further off (`ImporterMesh.generate_lods`), the clumps and the
## tiers each built from few enough faces that a wood at a kilometre costs
## what the turnings did.

## How soon they go to those coarser shapes, against the usual: each is let be two
## pixels out where a wall is let be one. It is the ragged edge of a tree.
const DETAIL := 0.5

static var _cache := {}

static func tree() -> ArrayMesh:
	if not _cache.has("tree"):
		_cache["tree"] = _broadleaf(20260901)
	return (_cache["tree"] as ArrayMesh).duplicate(true)

static func pine() -> ArrayMesh:
	if not _cache.has("pine"):
		_cache["pine"] = _conifer(20260902)
	return (_cache["pine"] as ArrayMesh).duplicate(true)

static func rock() -> ArrayMesh:
	if not _cache.has("rock"):
		_cache["rock"] = _boulder(20260903, Vector3(2.6, 1.55, 2.2))
	return (_cache["rock"] as ArrayMesh).duplicate(true)

static func _mat(base: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	# leaves are seen from under as well, and the tiers of a pine are open
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## A tapered tube from `a` to `b`, radius `ra` to `rb`, `seg` sides.
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, seg: int,
		col_a: Color, col_b: Color) -> void:
	var ax: Vector3 = (b - a).normalized()
	var u: Vector3 = ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = ax.cross(u)
	for i in seg:
		var t0: float = TAU * float(i) / seg
		var t1: float = TAU * float(i + 1) / seg
		var d0: Vector3 = u * cos(t0) + v * sin(t0)
		var d1: Vector3 = u * cos(t1) + v * sin(t1)
		var q: Array = [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
		var n: Array = [d0, d1, d1, d0]
		var c: Array = [col_a, col_a, col_b, col_b]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n[k])
			st.set_color(c[k])
			st.add_vertex(q[k])

## A lump of leaves, or of rock: a twelve-pointed ball pushed in and out, `r`
## each way, round `c`. Lighter where it faces up and out, darker under.
static func _clump(st: SurfaceTool, c: Vector3, r: Vector3, rng: RandomNumberGenerator,
		rough: float, lo: float, hi: float, sub := 0) -> void:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var vs: Array = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var fs: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
		[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for i in vs.size():
		vs[i] = (vs[i] as Vector3).normalized()
	for _s in sub:
		var mids := {}
		var nf: Array = []
		for f in fs:
			var m: Array = []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var key: int = mini(a, b) * 4096 + maxi(a, b)
				if not mids.has(key):
					vs.append(((vs[a] as Vector3) + (vs[b] as Vector3)).normalized())
					mids[key] = vs.size() - 1
				m.append(mids[key])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		fs = nf
	var push: Array = []
	var jit: Array = []
	for i in vs.size():
		push.append(1.0 + rng.randf_range(-rough, rough))
		jit.append(rng.randf_range(0.92, 1.08))
	var pts: Array = []
	for i in vs.size():
		var d: Vector3 = vs[i]
		pts.append(c + Vector3(d.x * r.x, d.y * r.y, d.z * r.z) * float(push[i]))
	for f in fs:
		var ids: Array = [f[0], f[1], f[2]]
		var a: Vector3 = pts[ids[0]]
		var b: Vector3 = pts[ids[1]]
		var cc: Vector3 = pts[ids[2]]
		var nrm: Vector3 = (b - a).cross(cc - a).normalized()
		# wound the way the engine draws the front of a face
		if nrm.dot((a + b + cc) / 3.0 - c) > 0.0:
			ids = [ids[0], ids[2], ids[1]]
		for vi in ids:
			var p: Vector3 = pts[vi]
			# soft: the normal of the ball, not of the facet, so a clump is a
			# clump of leaves; and the same at every face a point is a corner
			# of, so the coarser shapes can be made from it
			var dir: Vector3 = (vs[vi] as Vector3)
			var sn: Vector3 = Vector3(dir.x / r.x, dir.y / r.y, dir.z / r.z).normalized()
			var g: float = lerpf(lo, hi, clampf(dir.y * 0.5 + 0.5, 0.0, 1.0)) * float(jit[vi])
			st.set_normal(sn)
			st.set_color(Color(g, g, g))
			st.add_vertex(p)

static func _lod(st: SurfaceTool, st2: SurfaceTool, m1: Material, m2: Material) -> ArrayMesh:
	var im := ImporterMesh.new()
	st.index()
	var a1: Array = st.commit_to_arrays()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a1, [], {}, m1)
	if st2 != null:
		st2.index()
		var a2: Array = st2.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a2, [], {}, m2)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

## About 8.3 m tall, its crown 3.6 m out.
static func _broadleaf(sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.7, 0.7, 0.7)
	var pale := Color(1.05, 1.05, 1.05)
	# the trunk, leaning a little, in two lengths
	var foot := Vector3(0, -0.3, 0)
	var knee := Vector3(0.12, 2.6, 0.05)
	var fork := Vector3(0.05, 4.1, -0.08)
	_limb(bark, foot, knee, 0.46, 0.36, 7, dark, Color.WHITE)
	_limb(bark, knee, fork, 0.36, 0.28, 7, Color.WHITE, Color.WHITE)
	var ends: Array = []
	var n_b := 5
	for i in n_b:
		var a: float = TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / n_b
		var out: float = rng.randf_range(1.6, 2.5)
		var mid := fork + Vector3(cos(a) * out * 0.5, rng.randf_range(0.8, 1.4), sin(a) * out * 0.5)
		var tip := fork + Vector3(cos(a) * out, rng.randf_range(1.9, 2.7), sin(a) * out)
		_limb(bark, fork, mid, 0.2, 0.13, 5, Color.WHITE, pale)
		_limb(bark, mid, tip, 0.13, 0.05, 4, pale, pale)
		ends.append(tip)
	# leaves: a clump at every bough's end, and the crown's middle filled
	for e in ends:
		var p: Vector3 = e
		_clump(leaf, p + Vector3(0, 0.4, 0), Vector3(1.55, 1.25, 1.55) * rng.randf_range(0.85, 1.1),
			rng, 0.22, 0.55, 1.15, 1)
	_clump(leaf, fork + Vector3(0, 2.6, 0), Vector3(2.0, 1.7, 2.0), rng, 0.18, 0.6, 1.2, 1)
	_clump(leaf, fork + Vector3(0, 1.4, 0), Vector3(1.7, 1.1, 1.7), rng, 0.2, 0.45, 0.85, 1)
	return _lod(bark, leaf, _mat(Color(0.25, 0.19, 0.14)), _mat(Color(0.17, 0.30, 0.13)))

## About 12 m tall, its lowest tier 2.7 m out.
static func _conifer(sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limb(bark, Vector3(0, -0.3, 0), Vector3(0, 11.0, 0), 0.36, 0.06, 6,
		Color(0.75, 0.75, 0.75), Color.WHITE)
	# tiers, each a ragged drooping skirt: its points hang lower than where
	# they leave the trunk, every other one shorter
	var tiers := 7
	for k in tiers:
		var f: float = float(k) / float(tiers - 1)
		var y0: float = lerpf(2.2, 10.6, f)
		var r: float = lerpf(2.7, 0.55, pow(f, 0.85)) * rng.randf_range(0.9, 1.05)
		var drop: float = lerpf(1.5, 0.5, f)
		var top := Vector3(0, y0 + lerpf(1.6, 1.2, f), 0)
		var pts := 11
		var turn: float = rng.randf() * TAU
		var rim: Array = []
		for i in pts:
			var a: float = turn + TAU * float(i) / pts
			var rr: float = r * (1.0 if i % 2 == 0 else 0.72) * rng.randf_range(0.9, 1.1)
			rim.append(Vector3(cos(a) * rr, y0 - drop * (rr / r) + rng.randf_range(-0.15, 0.15), sin(a) * rr))
		var under := Vector3(0, y0 - drop * 0.25, 0)
		var lit := clampf(0.75 + f * 0.35, 0.7, 1.15)
		for i in pts:
			var a2: Vector3 = rim[i]
			var b2: Vector3 = rim[(i + 1) % pts]
			# the top of the skirt
			var n: Vector3 = (b2 - top).cross(a2 - top).normalized()
			if n.y < 0.0:
				n = -n
			for p in [top, b2, a2]:
				var tip: bool = p != top
				var g: float = lit * (1.0 if tip else 0.8)
				leaf.set_normal((n + Vector3((p as Vector3).x, 0, (p as Vector3).z).normalized() * 0.4).normalized())
				leaf.set_color(Color(g, g, g))
				leaf.add_vertex(p)
			# and under it, darker
			for p in [under, a2, b2]:
				var g2: float = lit * 0.45
				leaf.set_normal(Vector3(0, -1, 0))
				leaf.set_color(Color(g2, g2, g2))
				leaf.add_vertex(p)
	return _lod(bark, leaf, _mat(Color(0.23, 0.17, 0.12)), _mat(Color(0.10, 0.22, 0.14)))

## A broken, weathered rock `size` across (x, up, z), its foot sunk a little.
static func _boulder(sd: int, size: Vector3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rock_body(st, rng, Vector3(0, size.y * 0.32, 0), size * 0.5)
	return _lod(st, null, rock_material(), null)

static var _rock_mat: StandardMaterial3D = null

static func rock_material() -> StandardMaterial3D:
	if _rock_mat == null:
		_rock_mat = _mat(Color(0.42, 0.40, 0.37), 0.97)
	return _rock_mat

## A rock's body into `st`: a ball pushed about and then cut flat in a few
## places -- the planes it broke along -- shaded darker down in its hollows
## and greyed with lichen on top.
static func _rock_body(st: SurfaceTool, rng: RandomNumberGenerator, c: Vector3, r: Vector3,
		blocky := 0.0) -> void:
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	_clump(tmp, Vector3.ZERO, Vector3.ONE, rng, 0.16, 1.0, 1.0, 2)
	var arr: Array = tmp.commit_to_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	# the breaks: a few planes it is cut back to; a crag more of them and
	# deeper, its faces near upright and its top near flat, as rock that has
	# split along its joints stands
	var cuts: Array = []
	for i in (5 if blocky < 0.1 else 9):
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1.0), rng.randf_range(-1, 1)).normalized()
		if blocky > 0.1:
			n = Vector3(n.x, n.y * 0.25, n.z).normalized() if i % 3 != 0 \
				else Vector3(n.x * 0.2, 1.0, n.z * 0.2).normalized()
		cuts.append([n, rng.randf_range(0.55, 0.8) if blocky < 0.1 else rng.randf_range(0.5, 0.72)])
	for i in v.size():
		var p: Vector3 = v[i]
		if blocky > 0.0:
			# toward a block: a ball pushed out to its corners
			var mx: float = maxf(absf(p.x), maxf(absf(p.y), absf(p.z)))
			p = p.lerp(p / maxf(mx, 0.01) * 0.85, blocky)
		for cu in cuts:
			var n2: Vector3 = cu[0]
			var over: float = p.dot(n2) - float(cu[1])
			if over > 0.0:
				p -= n2 * over
		v[i] = p
	# A point's own shade, the same at every face it is a corner of: with one
	# drawn afresh for each corner no two of them matched, so there was nothing
	# to make a coarser shape from, and a rock two kilometres off was drawn with
	# every one of its three hundred and twenty faces.
	var shade := {}
	var i3 := 0
	while i3 + 2 < v.size():
		var a: Vector3 = v[i3]
		var b: Vector3 = v[i3 + 1]
		var cc: Vector3 = v[i3 + 2]
		var nrm: Vector3 = (b - a).cross(cc - a)
		# the engine's front is the face wound so this points in
		var flip: bool = nrm.dot((a + b + cc) / 3.0) > 0.0
		for p in ([a, b, cc] if not flip else [a, cc, b]):
			var q: Vector3 = p
			var w: Vector3 = c + Vector3(q.x * r.x, q.y * r.y, q.z * r.z)
			var hollow: float = clampf(q.length(), 0.6, 1.1)
			var lichen: float = clampf((q.y - 0.3) * 1.5, 0.0, 1.0) * (0.5 + 0.5 * sin(q.x * 9.0 + q.z * 7.0))
			if not shade.has(q):
				shade[q] = rng.randf_range(0.93, 1.05)
			var g: float = (0.62 + 0.45 * (hollow - 0.6)) * float(shade[q])
			if blocky > 0.0:
				# its beds, lighter and darker up the face
				g *= 0.88 + 0.12 * sin(q.y * 13.0 + sin(q.x * 3.0) * 1.5)
			var col := Color(g, g, g).lerp(Color(1.05, 1.08, 0.92), lichen * 0.35)
			st.set_normal(Vector3(q.x / r.x, q.y / r.y, q.z / r.z).normalized())
			st.set_color(col)
			st.add_vertex(w)
		i3 += 3

## A crag's mass: a rock `size` across (x, up, z) standing on its foot, for
## `Crags`. Variant `v` of a few.
static func crag_mesh(v: int) -> ArrayMesh:
	var key := "crag%d" % v
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 7700 + v * 131
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_rock_body(st, rng, Vector3(0, 0.5, 0), Vector3(0.5, 0.5, 0.5), 0.65)
		_cache[key] = _lod(st, null, rock_material(), null)
	return _cache[key]
