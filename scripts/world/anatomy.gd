class_name Anatomy
extends RefCounted
## A human body, made in code: smooth parts shaped like the ones they stand
## for -- a ribcage and shoulder blades, deltoids and biceps, a calf, a face --
## and no assets to load.
##
## Every part is lofted through cross-sections taken down its length, each a
## rounded box (a superellipse) whose front and back are their own depths: so
## a chest stands out in front of the ribs, a calf behind the shin, the seat
## behind the hips. The head is a sphere worked like clay: the jaw narrowed,
## the brow and the cheekbones raised, the eyes set into sockets, a nose
## pulled out, lips, a chin.
##
## A part is drawn in its joint's frame (`Pilot`): the shoulder at the top of
## the upper arm, the knee at the top of the shin, all of them hanging down
## their joint's -Y, the face to -Z. The joints, the animation, the hit tests
## and the ragdoll are the stick figure's, unchanged; only what is hung on
## them is new. Each mesh is made once per shape and shared, with levels of
## detail for it, so a crowd far off is a few hundred triangles a man.

## Around each section; along each part comes from its sections.
const AROUND := 18
static var _cache: Dictionary = {}

## A section: [y, rx, front, back, power, x, z]: `rx` half the width, `front`
## and `back` how far it stands out ahead of and behind the line, `power` how
## square it is (2 round, 4 nearly a box), `x`/`z` where its middle is.
static func _ring(y: float, rx: float, f: float, b: float, p := 2.4, x := 0.0, z := 0.0) -> Array:
	return [y, rx, f, b, p, x, z]

## The part's shape by name, for a man of girth `bulk`, `female` or not, and
## `fit`: how much bigger its clothes are than him.
##
## `fat` and `mus` (0 to 1) are his build: fat goes on round the belly, the
## hips and the tops of the arms and legs; muscle on the chest and shoulders,
## the arms, the thighs and the calves.
static func part(name: String, bulk := 1.0, female := false, fit := 0.0, fat := 0.3, mus := 0.4) -> Mesh:
	fat = snappedf(clampf(fat, 0.0, 1.0), 0.25)
	mus = snappedf(clampf(mus, 0.0, 1.0), 0.25)
	var key: String = _key(name, bulk, female, fit, fat, mus)
	if not _cache.has(key):
		_take_ahead()
		if not _cache.has(key):
			_cache[key] = _make(name, bulk, female, fit, fat, mus)
	return _cache[key]

static func _key(name: String, bulk: float, female: bool, fit: float, fat: float, mus: float) -> String:
	return "%s|%.2f|%s|%.3f|%.2f|%.2f" % [name, snappedf(bulk, 0.04), str(female), fit, fat, mus]

static func _make(name: String, bulk: float, female: bool, fit: float, fat: float, mus: float) -> Mesh:
	var out: Array = []
	for r: Array in _sections(name, female):
		var q: Array = r.duplicate()
		var k: Vector3 = _build_k(name, float(q[0]), fat, mus)
		q[1] = float(q[1]) * bulk * k.x + fit
		q[2] = float(q[2]) * bulk * k.y + fit
		q[3] = float(q[3]) * bulk * k.z + fit
		out.append(q)
	return _lod(_loft(out))

## A soldier's uniform, part by part: how much bigger than him it is.
const UNIFORM := {"pelvis": 0.010, "torso": 0.012, "upper_arm": 0.010, "forearm": 0.010,
	"thigh": 0.012, "shin": 0.014}
const BOOTS := 0.012

## Everything a soldier can be put together from, on its way from a worker.
static var _ahead: Errand = null

## Make all of it ahead. There are a hundred and forty shapes for every build a
## soldier comes in, and each was made with the first man to need it, a good half
## a millisecond a time: somebody new coming back into a fight was up to ten.
static func get_ahead() -> void:
	if _ahead == null:
		_ahead = Errand.send(_make_all, &"shapes")

static func _make_all(out: Array, off: Semaphore) -> void:
	var make := func(name: String, bulk: float, female: bool, fit: float, fat: float, mus: float) -> void:
		if not Errand.given_up(off):
			out.append([_key(name, bulk, female, fit, fat, mus), _make(name, bulk, female, fit, fat, mus)])
		else:
			off.post()
	make.call("shoe", 1.0, false, BOOTS, 0.25, 0.5)
	for female: bool in [false, true]:
		for fat: float in [0.0, 0.25, 0.5, 0.75]:
			for mus: float in ([0.25, 0.5] if female else [0.25, 0.5, 0.75]):
				for name: String in UNIFORM:
					make.call(name, 1.0, female, UNIFORM[name], fat, mus)
				make.call("neck", 0.95 if female else 1.0, false, 0.0, fat, mus)

static func _take_ahead() -> void:
	if _ahead == null or not _ahead.done():
		return
	for e: Array in _ahead.out:
		if not _cache.has(e[0]):
			_cache[e[0]] = e[1]
	_ahead.out.clear()

## How far the surface of part `name` stands out at height `y`, for that
## build: (half its width, its depth in front, its depth behind). For
## putting things on him -- a tie, a belt, a necklace -- where he is.
static func size_at(name: String, y: float, bulk := 1.0, female := false, fat := 0.3, mus := 0.4) -> Vector3:
	fat = snappedf(clampf(fat, 0.0, 1.0), 0.25)
	mus = snappedf(clampf(mus, 0.0, 1.0), 0.25)
	var rings: Array = _sections(name, female)
	var lo: Array = rings[0]
	var hi: Array = rings[rings.size() - 1]
	var up: bool = float(hi[0]) > float(lo[0])
	for i in rings.size() - 1:
		var a0: Array = rings[i]
		var a1: Array = rings[i + 1]
		var y0: float = float(a0[0])
		var y1: float = float(a1[0])
		if (y >= minf(y0, y1)) and (y <= maxf(y0, y1)):
			lo = a0
			hi = a1
			up = true
			break
	var t: float = clampf(inverse_lerp(float(lo[0]), float(hi[0]), y), 0.0, 1.0) if up else 0.0
	var k: Vector3 = _build_k(name, y, fat, mus)
	return Vector3(lerpf(float(lo[1]), float(hi[1]), t) * bulk * k.x,
		lerpf(float(lo[2]), float(hi[2]), t) * bulk * k.y,
		lerpf(float(lo[3]), float(hi[3]), t) * bulk * k.z)

## How much wider, deeper in front and deeper behind a section at `y` of
## part `name` is for a build of `fat` and `mus`.
static func _build_k(name: String, y: float, fat: float, mus: float) -> Vector3:
	var f: float = fat - 0.3
	var m: float = mus - 0.4
	match name:
		"torso":
			var belly: float = 1.0 - smoothstep(0.10, 0.26, y)
			var chest: float = smoothstep(0.18, 0.30, y) * (1.0 - smoothstep(0.42, 0.52, y))
			var top: float = smoothstep(0.38, 0.46, y)
			return Vector3(1.0 + f * 0.30 * belly + m * 0.10 * top + m * 0.05 * chest,
				1.0 + f * 0.55 * belly + m * 0.22 * chest,
				1.0 + f * 0.25 * belly + m * 0.15 * chest)
		"pelvis":
			return Vector3(1.0 + f * 0.22, 1.0 + f * 0.25, 1.0 + f * 0.20 + m * 0.10)
		"upper_arm":
			return Vector3.ONE * (1.0 + m * 0.38 + f * 0.18)
		"forearm":
			return Vector3.ONE * (1.0 + m * 0.26 + f * 0.10)
		"thigh":
			var hi: float = smoothstep(-0.30, 0.0, y)
			return Vector3(1.0 + f * 0.30 * hi + m * 0.15, 1.0 + f * 0.25 * hi + m * 0.22, 1.0 + f * 0.25 * hi + m * 0.10)
		"shin":
			var calf: float = 1.0 - smoothstep(-0.25, -0.35, y)
			return Vector3(1.0 + m * 0.10, 1.0, 1.0 + m * 0.30 * calf + f * 0.12 * calf)
		"neck":
			return Vector3.ONE * (1.0 + m * 0.25 + f * 0.18)
	return Vector3.ONE

static func _sections(name: String, female: bool) -> Array:
	match name:
		"torso":
			# from the waist (the joint) up to the base of the neck
			if female:
				return [_ring(-0.02, 0.140, 0.092, 0.095), _ring(0.06, 0.122, 0.085, 0.090),
					_ring(0.15, 0.135, 0.092, 0.095), _ring(0.24, 0.150, 0.110, 0.100),
					_ring(0.30, 0.158, 0.142, 0.102, 2.2), _ring(0.36, 0.160, 0.130, 0.100, 2.2),
					_ring(0.42, 0.166, 0.095, 0.092), _ring(0.47, 0.150, 0.078, 0.082),
					_ring(0.52, 0.105, 0.060, 0.064), _ring(0.55, 0.062, 0.048, 0.052)]
			return [_ring(-0.02, 0.150, 0.100, 0.100), _ring(0.05, 0.145, 0.098, 0.098),
				_ring(0.14, 0.155, 0.104, 0.100), _ring(0.24, 0.170, 0.116, 0.108),
				_ring(0.32, 0.180, 0.126, 0.114, 2.6), _ring(0.39, 0.188, 0.120, 0.112, 2.8),
				_ring(0.45, 0.205, 0.098, 0.094, 2.8), _ring(0.50, 0.160, 0.076, 0.082),
				_ring(0.54, 0.085, 0.056, 0.060), _ring(0.56, 0.060, 0.048, 0.052)]
		"pelvis":
			# round the hips, the seat behind; down to between the legs
			var w: float = 1.08 if female else 1.0
			return [_ring(-0.135, 0.070 * w, 0.050, 0.060), _ring(-0.11, 0.135 * w, 0.080, 0.100),
				_ring(-0.05, 0.172 * w, 0.092, 0.122), _ring(0.03, 0.172 * w, 0.094, 0.112),
				_ring(0.09, 0.158 * w, 0.098, 0.100), _ring(0.15, 0.148, 0.100, 0.100)]
		"upper_arm":
			# the deltoid rounding over the shoulder, off toward the body at the
			# top so it runs into the chest and not out of it like a ball
			return [_ring(0.035, 0.040, 0.046, 0.046, 2.0, -0.022), _ring(0.005, 0.058, 0.058, 0.058, 2.0, -0.012),
				_ring(-0.04, 0.060, 0.058, 0.058, 2.1, -0.004), _ring(-0.10, 0.054, 0.058, 0.054, 2.1),
				_ring(-0.17, 0.050, 0.056, 0.052, 2.1), _ring(-0.25, 0.044, 0.046, 0.046, 2.1),
				_ring(-0.32, 0.040, 0.040, 0.044, 2.1)]
		"forearm":
			return [_ring(0.025, 0.040, 0.040, 0.044, 2.0), _ring(-0.03, 0.049, 0.047, 0.050, 2.1),
				_ring(-0.10, 0.046, 0.041, 0.043, 2.2), _ring(-0.18, 0.038, 0.031, 0.032, 2.3),
				_ring(-0.25, 0.033, 0.023, 0.025, 2.4), _ring(-0.285, 0.031, 0.021, 0.023, 2.4)]
		"thigh":
			var t: float = 1.06 if female else 1.0
			return [_ring(0.06, 0.080 * t, 0.080, 0.090, 2.0), _ring(-0.02, 0.090 * t, 0.090, 0.094, 2.1),
				_ring(-0.14, 0.081 * t, 0.086, 0.076, 2.1), _ring(-0.27, 0.069, 0.073, 0.064, 2.1),
				_ring(-0.39, 0.056, 0.058, 0.055, 2.1), _ring(-0.47, 0.050, 0.052, 0.050, 2.1)]
		"shin":
			return [_ring(0.035, 0.050, 0.052, 0.050, 2.0), _ring(-0.05, 0.052, 0.048, 0.060, 2.1),
				_ring(-0.13, 0.050, 0.042, 0.067, 2.1), _ring(-0.23, 0.041, 0.036, 0.048, 2.1),
				_ring(-0.35, 0.032, 0.030, 0.034, 2.1), _ring(-0.445, 0.030, 0.030, 0.032, 2.1)]
		"neck":
			return [_ring(0.00, 0.062, 0.054, 0.058, 2.0), _ring(0.06, 0.054, 0.048, 0.054, 2.0),
				_ring(0.11, 0.050, 0.042, 0.052, 2.0, 0.0, 0.010)]
		"shoe":
			# in the ankle's frame: heel behind, toe out in front (-Z)
			return [_ring(0.06, 0.040, 0.045, 0.045, 2.2), _ring(0.0, 0.046, 0.075, 0.050, 2.6),
				_ring(-0.035, 0.050, 0.180, 0.055, 3.2), _ring(-0.055, 0.050, 0.185, 0.056, 3.6)]
	return []

## A surface through `rings`, closed at both ends with a dome.
static func _loft(rings: Array) -> Array:
	var rs: Array = rings.duplicate()
	# rounded ends: two shrinking sections past each end
	var a: Array = rs[0]
	var z: Array = rs[rs.size() - 1]
	var dn: float = signf(float(a[0]) - float(rs[1][0]))
	var up: float = signf(float(z[0]) - float(rs[rs.size() - 2][0]))
	var ra: float = minf(float(a[1]), (float(a[2]) + float(a[3])) * 0.5)
	var rz: float = minf(float(z[1]), (float(z[2]) + float(z[3])) * 0.5)
	for k in [[0.55, 0.72], [0.9, 0.30]]:
		var s: float = k[1]
		var d: float = k[0]
		rs.push_front([float(a[0]) + dn * ra * d * 0.6, float(a[1]) * s, float(a[2]) * s, float(a[3]) * s,
			a[4], a[5], a[6]])
		rs.push_back([float(z[0]) + up * rz * d * 0.6, float(z[1]) * s, float(z[2]) * s, float(z[3]) * s,
			z[4], z[5], z[6]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = rs.size()
	# the poles
	var bot: Array = rs[0]
	var top: Array = rs[n - 1]
	for j in n:
		var r: Array = rs[j]
		var e: float = 2.0 / float(r[4])
		for i in AROUND:
			var th: float = TAU * float(i) / float(AROUND)
			var c: float = cos(th)
			var s2: float = sin(th)
			var x: float = float(r[1]) * signf(c) * pow(absf(c), e)
			var depth: float = float(r[2]) if s2 < 0.0 else float(r[3])
			var zz: float = depth * signf(s2) * pow(absf(s2), e)
			st.set_uv(Vector2(float(i) / float(AROUND), float(j) / float(n - 1)))
			st.add_vertex(Vector3(x + float(r[5]), float(r[0]), zz + float(r[6])))
	st.add_vertex(Vector3(float(bot[5]), float(bot[0]) + signf(float(bot[0]) - float(rs[1][0])) * 0.004, float(bot[6])))
	st.add_vertex(Vector3(float(top[5]), float(top[0]) + signf(float(top[0]) - float(rs[n - 2][0])) * 0.004, float(top[6])))
	var pb: int = n * AROUND
	var pt: int = pb + 1
	# which way round is outward depends on which way the part runs
	var flip: bool = float(top[0]) < float(bot[0])
	for j in n - 1:
		for i in AROUND:
			var i2: int = (i + 1) % AROUND
			var a0: int = j * AROUND + i
			var a1: int = j * AROUND + i2
			var b0: int = (j + 1) * AROUND + i
			var b1: int = (j + 1) * AROUND + i2
			_tri(st, a0, b0, a1, flip)
			_tri(st, a1, b0, b1, flip)
	for i in AROUND:
		var i2: int = (i + 1) % AROUND
		_tri(st, pb, i, i2, flip)
		_tri(st, pt, (n - 1) * AROUND + i2, (n - 1) * AROUND + i, flip)
	st.generate_normals()
	return st.commit_to_arrays()

static func _tri(st: SurfaceTool, a: int, b: int, c: int, flip: bool) -> void:
	if flip:
		st.add_index(a)
		st.add_index(c)
		st.add_index(b)
	else:
		st.add_index(a)
		st.add_index(b)
		st.add_index(c)

## Levels of detail for `arrays`, for far off: a man at two hundred metres is a
## handful of pixels, and is drawn as a handful of triangles.
static func _lod(arrays: Array) -> Mesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(25.0, 60.0, [])
	return MeshKit.keep(im.get_mesh(), [arrays])

# ------------------------------------------------------------------- the head
## The cast of a face, each about 1: "nose" (its size), "jaw" (width),
## "brow" (the ridge over the eyes), "cheek", "lips", "chin", "ears"; and
## "female", and "gape" for a mouth hanging open.
static func face_of(seed_n: int, female := false) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return {"nose": r.randf_range(0.75, 1.35) * (0.85 if female else 1.0),
		"jaw": r.randf_range(0.86, 1.10) * (0.9 if female else 1.0),
		"brow": r.randf_range(0.6, 1.4) * (0.6 if female else 1.0),
		"cheek": r.randf_range(0.6, 1.4), "lips": r.randf_range(0.75, 1.25) * (1.25 if female else 1.0),
		"chin": r.randf_range(0.6, 1.4) * (0.8 if female else 1.0), "ears": r.randf_range(0.85, 1.2),
		"female": female, "gape": false}

static func _face_key(f: Dictionary) -> String:
	return "%.1f|%.1f|%.1f|%.1f|%.1f|%.1f|%s|%s" % [float(f.get("nose", 1.0)), float(f.get("jaw", 1.0)),
		float(f.get("brow", 1.0)), float(f.get("cheek", 1.0)), float(f.get("lips", 1.0)),
		float(f.get("chin", 1.0)), str(f.get("female", false)), str(f.get("gape", false))]

## How many different faces of each sex there are across a street. Each man's
## own is on him nearer than that (`BodySculpt`); from there out a head is five
## pixels high, and one of these stands for his. A face of his own at every
## distance was three meshes nobody else could use every time a man came back
## into a fight, and none of them ever let go of.
const STOCK := 8

static func stock(f: Dictionary) -> Dictionary:
	var female: bool = f.get("female", false)
	var out: Dictionary = face_of(4100 + absi(hash(_face_key(f))) % STOCK, female)
	out["gape"] = f.get("gape", false)
	return out

## A head with face `f` (`face_of`), in the head joint's frame, the face to
## -Z. Coloured per vertex (white where it is only skin) so the same mesh
## takes any skin it is given.
static func head(f: Dictionary) -> Mesh:
	return _shell("skin", "", 1.0, f)

# --------------------------------------------------------- hair and the like
## Hair, a beard or eyebrows: the skull's own surface lifted off it where
## they grow, by how thick they are there, and sunk just under it elsewhere
## so it does not show. Made from the same face, so it fits it.
const HAIRSTYLES := ["bald", "buzz", "short", "side_part", "bob", "long", "ponytail", "bun",
	"mohawk", "afro", "balding", "curly"]
const BEARDS := ["none", "stubble", "moustache", "goatee", "full", "chinstrap", "handlebar"]

static func hair(style: String, f: Dictionary) -> Mesh:
	return _shell("hair", style, 1.0, f)

static func beard(style: String, f: Dictionary) -> Mesh:
	return _shell("beard", style, 1.0, f)

## Eyebrows, `thick` about 1.
static func brows(thick: float, f: Dictionary) -> Mesh:
	return _shell("brows", "", snappedf(thick, 0.25), f)

## Heads and what grows on them, by what they are of: the last so many made.
static var _heads: Dictionary = {}
const HEADS := 160
## What every one of them has the same of: the triangles, all of them and by
## every second, fourth and eighth line of the grid it is made on, and where
## each vertex is on a picture laid round it.
static var _grids: Array = []
static var _uvs := PackedVector2Array()
## The points every fourth line of it goes through, and the triangles between
## those: kept with each shell as "few" ([where they are, which way they face,
## their colours, what beard it is]), for him as he is from far off (`FarMan`).
static var _few := PackedInt32Array()
static var _few_grid := PackedInt32Array()
## The middle of the skull, that the shells are lifted off away from.
const SKULL_AT := Vector3(0.0, 0.110, -0.005)

static func few_grid() -> PackedInt32Array:
	return _few_grid

## One of them, made (`face.rs`), or the one made before.
static func _shell(layer: String, style: String, thick: float, f: Dictionary) -> Mesh:
	var key := "%s|%s|%.2f|%s" % [layer, style, thick, _face_key(f)]
	if _heads.has(key):
		return _heads[key]
	if _grids.is_empty():
		for step in [1, 2, 4, 8]:
			_grids.append(Sim.native.face_grid(step))
		_uvs = Sim.native.face_uvs()
		var at := {}
		for i: int in _grids[2]:
			if not at.has(i):
				at[i] = _few.size()
				_few.append(i)
			_few_grid.append(at[i])
	var got: Array = Sim.native.face_shell(layer, style, thick, PackedFloat64Array([
		f.get("nose", 1.0), f.get("jaw", 1.0), f.get("brow", 1.0), f.get("cheek", 1.0), f.get("lips", 1.0),
		f.get("chin", 1.0), 1.0 if f.get("female", false) else 0.0, 1.0 if f.get("gape", false) else 0.0]))
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = got[0]
	a[Mesh.ARRAY_NORMAL] = got[1]
	a[Mesh.ARRAY_COLOR] = got[2]
	a[Mesh.ARRAY_TEX_UV] = _uvs
	a[Mesh.ARRAY_INDEX] = _grids[0]
	# Further off it is drawn with fewer: each where that is a pixel out, and
	# half as far again, for the lips and the sockets are in the colours.
	var levels := {}
	var least := 0.0001
	for k in 3:
		least = maxf(least * 1.1, float(got[3][k]) * 1.5)
		levels[least] = _grids[k + 1]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], levels)
	var few: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	for w in 3:
		for i in _few:
			few[w].append(got[w][i])
	few.append(style if layer == "beard" else "")
	m.set_meta(&"few", few)
	if _heads.size() >= HEADS:
		_heads.erase(_heads.keys()[0])
	_heads[key] = m
	return m
