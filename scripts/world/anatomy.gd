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
## detail generated for it, so a crowd far off is a few hundred triangles a
## man.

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
	var key := "%s|%.2f|%s|%.3f|%.2f|%.2f" % [name, snappedf(bulk, 0.04), str(female), fit, fat, mus]
	if _cache.has(key):
		return _cache[key]
	var rings: Array = _sections(name, female)
	var out: Array = []
	for r in rings:
		var q: Array = (r as Array).duplicate()
		var k: Vector3 = _build_k(name, float(q[0]), fat, mus)
		q[1] = float(q[1]) * bulk * k.x + fit
		q[2] = float(q[2]) * bulk * k.y + fit
		q[3] = float(q[3]) * bulk * k.z + fit
		out.append(q)
	var m: Mesh = _lod(_loft(out))
	_cache[key] = m
	return m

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
	return im.get_mesh()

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

const HEAD_LAT := 56
const HEAD_LON := 72

## A head with face `f` (`face_of`), in the head joint's frame, the face to
## -Z. Coloured per vertex (white where it is only skin) so the same mesh
## takes any skin it is given.
static func head(f: Dictionary) -> Mesh:
	var key := "head|" + _face_key(f)
	if _cache.has(key):
		return _cache[key]
	var m: Mesh = _sphere_mesh(func(u: Vector3) -> Array: return _skull(u, f), HEAD_LAT, HEAD_LON)
	_cache[key] = m
	return m

## The skull's surface in direction `u` from its middle: [point, colour].
static func _skull(u: Vector3, f: Dictionary) -> Array:
	var female: bool = bool(f.get("female", false))
	var nose: float = float(f.get("nose", 1.0))
	var jaw: float = float(f.get("jaw", 1.0))
	var brow: float = float(f.get("brow", 1.0))
	var cheek: float = float(f.get("cheek", 1.0))
	var lips: float = float(f.get("lips", 1.0))
	var chin: float = float(f.get("chin", 1.0))
	var c := Vector3(0, 0.110, -0.005)
	# a head about fifteen centimetres across, twenty front to back, the eyes
	# halfway between the crown and the chin
	var rad := Vector3(0.077, 0.116, 0.098) * (0.96 if female else 1.0)
	var p := Vector3(u.x * rad.x, u.y * rad.y, u.z * rad.z)
	# the crown lower and rounder than the jaw is long
	if u.y > 0.0:
		p.y *= 0.86
		p.x *= 1.0 + 0.06 * sin(u.y * PI)
	else:
		# a face is longer below the eyes than a ball is: room for a jaw
		# and a chin under the mouth
		p.y *= 1.12
	var y: float = p.y
	var front: float = clampf(-u.z, 0.0, 1.0)
	# the jaw: narrower below the cheekbones, and the back of the head under
	# the skull pulls in to the neck
	var low: float = smoothstep(-0.03, -0.11, y)
	p.x *= lerpf(1.0, 0.86 * jaw, low)
	if u.z > 0.0:
		p.z *= lerpf(1.0, 0.62, smoothstep(-0.04, -0.11, y))
	else:
		p.z *= lerpf(1.0, 0.95, low)
	# the forehead flatter than the back of the skull
	if u.z < 0.0 and y > 0.02:
		p.z *= lerpf(1.0, 0.93, smoothstep(0.02, 0.09, y))
	var col := Color.WHITE
	var bump := 0.0
	bump += 0.010 * brow * _g2(p.x, y, 0.0, 0.016, 0.055, 0.011) * front
	var socket: float = _g2(absf(p.x), y, 0.031, -0.003, 0.016, 0.012)
	bump -= 0.018 * socket * front
	col = col.lerp(Color(0.70, 0.58, 0.56), socket * front * 0.8)
	bump += 0.005 * _g2(absf(p.x), y, 0.040, -0.048, 0.022, 0.022) * front
	bump += 0.007 * cheek * _g2(absf(p.x), y, 0.046, -0.026, 0.018, 0.016) * front
	var ridge: float = _g2(p.x, y, 0.0, -0.016, 0.0085 * (0.8 + nose * 0.2), 0.030)
	var tip: float = smoothstep(0.010, -0.042, y) * (1.0 - smoothstep(-0.042, -0.054, y))
	bump += 0.040 * nose * ridge * tip * pow(front, 3.0)
	var wing: float = _g2(absf(p.x), y, 0.012 + 0.003 * nose, -0.046, 0.008, 0.007)
	bump += 0.010 * nose * wing * front
	col = col.lerp(Color(0.72, 0.60, 0.58), _g2(p.x, y, 0.0, -0.054, 0.012, 0.004) * front)
	col = col.lerp(Color(0.80, 0.68, 0.66), _g2(absf(p.x), y + absf(p.x) * 0.4, 0.026, -0.050, 0.004, 0.014) * front * 0.8)
	var lip: float = _g2(p.x, y, 0.0, -0.067, 0.021, 0.009)
	bump += 0.009 * lips * lip * pow(front, 2.0)
	var line: float = _g2(p.x, y, 0.0, -0.068, 0.021, 0.0022)
	bump -= 0.005 * line * front
	col = col.lerp(Color(0.86, 0.55, 0.53), clampf(lip * 1.3, 0.0, 1.0) * front)
	col = col.lerp(Color(0.45, 0.30, 0.30), line * front * 0.7)
	if bool(f.get("gape", false)):
		var hole: float = _g2(p.x, y, 0.0, -0.071, 0.016, 0.009)
		bump -= 0.012 * hole * front
		col = col.lerp(Color(0.10, 0.03, 0.03), clampf(hole * 1.6, 0.0, 1.0) * front)
	# the chin: a point of bone under the lip, standing forward of it
	bump += 0.018 * chin * _g2(p.x, y, 0.0, -0.108, 0.024, 0.016) * front
	bump -= 0.004 * _g2(p.x, y, 0.0, -0.084, 0.020, 0.006) * front
	# the jaw's angle, under each ear, and the line of it to the chin
	bump += 0.007 * jaw * _g2(absf(p.x), y, 0.056, -0.092, 0.012, 0.018)
	bump += 0.003 * jaw * _g2(absf(p.x) * 0.5 + y, 0.0, -0.095 + 0.028, 0.0, 0.012, 1.0) * (1.0 - front * 0.5)
	col = col.lerp(Color(0.80, 0.70, 0.68), smoothstep(-0.112, -0.130, y) * 0.8)
	p += u * bump
	return [c + p, col]

## A closed surface over the sphere of directions: `at` gives each its
## [point, colour].
static func _sphere_mesh(at: Callable, lat: int, lon: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in lat + 1:
		var phi: float = PI * float(j) / float(lat)
		for i in lon:
			var th: float = TAU * float(i) / float(lon)
			var u := Vector3(sin(phi) * sin(th), cos(phi), -sin(phi) * cos(th))
			var pc: Array = at.call(u)
			st.set_color(pc[1])
			st.set_uv(Vector2(float(i) / float(lon), float(j) / float(lat)))
			st.add_vertex(pc[0])
	for j in lat:
		for i in lon:
			var i2: int = (i + 1) % lon
			_tri(st, j * lon + i, j * lon + i2, (j + 1) * lon + i, true)
			_tri(st, j * lon + i2, (j + 1) * lon + i2, (j + 1) * lon + i, true)
	st.generate_normals()
	return _lod(st.commit_to_arrays())

# --------------------------------------------------------- hair and the like
## Hair, a beard or eyebrows: the skull's own surface lifted off it where
## they grow, by how thick they are there, and sunk just under it elsewhere
## so it does not show. Made from the same face, so it fits it.
const HAIRSTYLES := ["bald", "buzz", "short", "side_part", "bob", "long", "ponytail", "bun",
	"mohawk", "afro", "balding", "curly"]
const BEARDS := ["none", "stubble", "moustache", "goatee", "full", "chinstrap", "handlebar"]

static func hair(style: String, f: Dictionary) -> Mesh:
	return _shell("hair|" + style, f, func(q: Vector3, u: Vector3) -> float: return _hair_t(style, q, u))

static func beard(style: String, f: Dictionary) -> Mesh:
	return _shell("beard|" + style, f, func(q: Vector3, u: Vector3) -> float: return _beard_t(style, q, u))

## Eyebrows, `thick` about 1.
static func brows(thick: float, f: Dictionary) -> Mesh:
	var t: float = snappedf(thick, 0.25)
	return _shell("brows|%.2f" % t, f, func(q: Vector3, u: Vector3) -> float:
		if u.z > -0.3:
			return 0.0
		# an arch over each eye, heavier at the inner end
		var ax: float = absf(q.x)
		var arch: float = 0.020 + 0.006 * sin(clampf((ax - 0.012) / 0.040, 0.0, 1.0) * PI)
		var on: float = _g2(ax, q.y, 0.032, arch, 0.022, 0.0035 * t)
		return 0.0024 * t * on * (1.2 - 0.4 * clampf((ax - 0.012) / 0.04, 0.0, 1.0)))

static func _shell(kind: String, f: Dictionary, thick: Callable) -> Mesh:
	var key := kind + "|" + _face_key(f)
	if _cache.has(key):
		return _cache[key]
	var m: Mesh = _sphere_mesh(func(u: Vector3) -> Array:
		var pc: Array = _skull(u, f)
		var q: Vector3 = (pc[0] as Vector3) - Vector3(0, 0.110, -0.005)
		var t: float = thick.call(q, u)
		# where nothing grows it is sunk well under the skin, so the skull
		# (finer than this) never shows it between its own vertices
		var off: float = lerpf(-0.012, t + 0.0008, smoothstep(0.0, 0.0012, t))
		return [(pc[0] as Vector3) + u * off, Color.WHITE], HEAD_LAT, HEAD_LON)
	_cache[key] = m
	return m

## Where the scalp is: 1 over the crown and back, falling off at the
## hairline over the forehead, above the ears, and at the nape.
static func _scalp(q: Vector3, u: Vector3, nape := -0.055) -> float:
	var front: float = clampf(-u.z, 0.0, 1.0)
	# over the forehead high; down the temples to the top of the ear; down
	# the back to the nape
	var line: float = lerpf(0.020, 0.052, pow(front, 0.8)) if u.z <= 0.0 else lerpf(0.020, nape, clampf(u.z * 1.6, 0.0, 1.0))
	# round the ears
	var ear: float = _g2(absf(q.x), q.y, 0.075, -0.005, 0.02, 0.03)
	# a soft edge, wider than the gap between two vertices, so the line is
	# not a staircase
	return smoothstep(line - 0.014, line + 0.010, q.y) * (1.0 - ear * 0.9)

static func _hair_t(style: String, q: Vector3, u: Vector3) -> float:
	var front: float = clampf(-u.z, 0.0, 1.0)
	match style:
		"bald":
			return 0.0
		"buzz":
			return 0.0018 * _scalp(q, u)
		"short":
			return (0.004 + 0.006 * smoothstep(0.0, 0.09, q.y)) * _scalp(q, u)
		"side_part":
			var lift: float = 0.010 + 0.008 * smoothstep(0.02, 0.10, q.y) + 0.004 * clampf(q.x / 0.07, -1.0, 1.0)
			return lift * _scalp(q, u)
		"curly":
			return (0.012 + 0.004 * sin(u.x * 60.0) * sin(u.y * 55.0) * sin(u.z * 50.0)) * _scalp(q, u)
		"afro":
			return (0.035 + 0.004 * sin(u.x * 40.0) * sin(u.y * 44.0)) * _scalp(q, u, -0.07)
		"mohawk":
			return 0.045 * smoothstep(0.018, 0.010, absf(q.x)) * smoothstep(0.0, 0.03, q.y) + 0.0012 * _scalp(q, u)
		"balding":
			# round the sides and the back only
			return 0.005 * _scalp(q, u) * (1.0 - smoothstep(0.045, 0.075, q.y + front * 0.03))
		"bob", "long", "ponytail", "bun":
			var down: float = {"bob": -0.085, "long": -0.14, "ponytail": -0.06, "bun": -0.06}[style]
			# falls down the back and the sides to `down`, standing off the
			# neck as it goes; the face left clear
			var back: float = 1.0 - front
			# down the back and the sides only: the face stays clear
			var reach: float = smoothstep(down - 0.01, down + 0.02, q.y) * (1.0 - smoothstep(0.12, 0.30, front))
			var sc: float = maxf(_scalp(q, u), reach * smoothstep(0.15, 0.4, back))
			var hang: float = 0.010 + 0.025 * smoothstep(-0.02, down, q.y) * back
			if style == "ponytail" or style == "bun":
				hang = 0.006
			return hang * sc
	return 0.0

static func _beard_t(style: String, q: Vector3, u: Vector3) -> float:
	var front: float = clampf(-u.z, 0.0, 1.0)
	var side: float = clampf(1.0 - absf(u.z) * 0.2, 0.0, 1.0)
	var lip_gap: float = 1.0 - _g2(q.x, q.y, 0.0, -0.068, 0.020, 0.010)
	var jaw_zone: float = smoothstep(-0.035, -0.055, q.y) * smoothstep(-0.135, -0.11, q.y)
	var moust: float = _g2(q.x, q.y, 0.0, -0.058, 0.026, 0.005) * front
	var goat: float = _g2(q.x, q.y, 0.0, -0.092, 0.020, 0.018) * front
	var full: float = jaw_zone * lip_gap * clampf(front * 2.5 + (1.0 - absf(u.z)) * 0.8, 0.0, 1.0) \
		* (1.0 - smoothstep(0.6, 0.9, -u.z) * smoothstep(-0.05, -0.035, q.y))
	var burns: float = smoothstep(0.050, 0.070, absf(q.x)) * smoothstep(0.01, -0.03, q.y) * smoothstep(-0.12, -0.08, q.y) * side
	match style:
		"stubble":
			return 0.0012 * maxf(full, maxf(moust, burns))
		"moustache":
			return 0.006 * moust
		"handlebar":
			return 0.007 * maxf(moust, _g2(absf(q.x), q.y, 0.030, -0.060, 0.010, 0.006) * front)
		"goatee":
			return 0.008 * maxf(goat * lip_gap, moust * 0.8)
		"full":
			return 0.012 * maxf(maxf(full, moust * 0.7), burns)
		"chinstrap":
			return 0.006 * _g2(absf(u.x) * 0.0 + q.y + absf(q.x) * 0.25, 0.0, -0.108, 0.0, 0.012, 1.0) * maxf(burns, jaw_zone)
	return 0.0

## A soft bump: 1 at (x0, y0), falling off over sx across and sy up and down.
static func _g2(x: float, y: float, x0: float, y0: float, sx: float, sy: float) -> float:
	var dx: float = (x - x0) / sx
	var dy: float = (y - y0) / sy
	return exp(-(dx * dx + dy * dy))
