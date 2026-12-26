class_name WaysideMeshes
extends RefCounted
## The shapes of what stands along the roads (`Wayside`): a petrol station's
## roof on its columns, its pumps, the sign by the road with the prices on it,
## and the odds and ends of a forecourt.
##
## Each is made once and shared. The same makers put the whole of a station
## together in one mesh, which is what is seen of it from the road and from the
## air (`stand_far`), and in pieces that can be shot away one at a time, which is
## what stands there once somebody is near (`WaySet`): so the one is where the
## other was, to the centimetre.

## Whose station it is: its name, its colour, the colour of its trim.
const BRANDS := {
	"usa": ["ROADHAWK", Color(0.70, 0.09, 0.07), Color(0.96, 0.95, 0.92)],
	"uk": ["ALBION", Color(0.05, 0.30, 0.16), Color(0.95, 0.80, 0.16)],
	"france": ["HELIOS", Color(0.94, 0.60, 0.05), Color(0.12, 0.22, 0.52)],
	"russia": ["SEVER", Color(0.09, 0.27, 0.58), Color(0.93, 0.94, 0.96)],
	"china": ["HONGYAN", Color(0.74, 0.06, 0.07), Color(0.98, 0.80, 0.20)],
	"iran": ["PARSA", Color(0.03, 0.42, 0.40), Color(0.96, 0.95, 0.90)],
}
const NOBODYS := ["MERIDIAN", Color(0.15, 0.36, 0.62), Color(0.95, 0.95, 0.95)]

static func brand(who: String) -> Array:
	return BRANDS.get(who, NOBODYS)

const WHITE := Color(0.86, 0.87, 0.86)
const GREY := Color(0.50, 0.51, 0.52)
const DARK := Color(0.09, 0.10, 0.11)
const CEMENT := Color(0.63, 0.62, 0.59)
const HAZARD := Color(0.88, 0.68, 0.10)
const LAMP := Color(1.0, 0.96, 0.86)

## The underside of the roof over the pumps, and how thick it is.
const ROOF_LO := 5.1
const ROOF_H := 0.86
## How far everything goes on down into the ground, which is not quite level.
const DEEP := 0.7

# ------------------------------------------------------------ putting together
## A mesh put together in up to three looks, whatever its colours: painted, cast
## in concrete, and lit after dark.
class Shape:
	var _st: Dictionary = {}

	func on(what: String, c: Color) -> SurfaceTool:
		if not _st.has(what):
			_st[what] = MeshKit.begin()
		var st: SurfaceTool = _st[what]
		# (a standard material takes a corner's colour as light, not as paint)
		st.set_color(c.srgb_to_linear() if what == "paint" else c)
		return st

	func box(what: String, c: Color, size: Vector3, at: Vector3) -> void:
		MeshKit.box(on(what, c), size, at)

	func rod(what: String, c: Color, a: Vector3, b: Vector3, r0: float, r1 := -1.0, seg := 8) -> void:
		MeshKit.rod(on(what, c), a, b, r0, r1 if r1 >= 0.0 else r0, seg)

	## A ball `r` across at `at`, or a slice of one from `from` to `to` (-1 its
	## bottom, 1 its top).
	func ball(what: String, c: Color, at: Vector3, r: float, seg := 16, from := -1.0, to := 1.0) -> void:
		var st: SurfaceTool = on(what, c)
		var rows: int = maxi(3, roundi(float(seg) * 0.25 * (asin(to) - asin(from)) / (PI * 0.5)))
		for j in rows:
			var a0: float = lerpf(asin(from), asin(to), float(j) / float(rows))
			var a1: float = lerpf(asin(from), asin(to), float(j + 1) / float(rows))
			for i in seg:
				var t0: float = TAU * float(i) / float(seg)
				var t1: float = TAU * float(i + 1) / float(seg)
				var n := [_on_ball(t0, a0), _on_ball(t1, a0), _on_ball(t1, a1), _on_ball(t0, a1)]
				for k: int in [0, 2, 1, 0, 3, 2]:
					var v: Vector3 = n[k]
					st.set_normal(v)
					st.add_vertex(at + v * r)

	static func _on_ball(t: float, a: float) -> Vector3:
		return Vector3(cos(t) * cos(a), sin(a), sin(t) * cos(a))

	func mesh() -> ArrayMesh:
		var m: ArrayMesh = null
		for what: String in ["paint", "concrete", "lit"]:
			if _st.has(what):
				m = MeshKit.from_arrays((_st[what] as SurfaceTool).commit_to_arrays(), WaysideMeshes.look(what), m)
		return m

## Lit after dark, and by day only a little brighter than paint: a sign, a lamp
## under a roof. By the sky's own say (`Weather`), like the windows of a town.
const LIT := """
shader_type spatial;
global uniform float city_night;
varying vec3 paint;
void vertex() {
	paint = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = paint * 0.75;
	ROUGHNESS = 0.45;
	EMISSION = paint * (0.10 + 2.1 * city_night);
}
"""

static func look(what: String) -> Material:
	match what:
		"concrete":
			return PropSkin.mat(PropSkin.CONCRETE, Color.WHITE, 0.94, 0.0, 1.0, true)
		"lit":
			return MeshKit.once(&"wayside_lit", func() -> Resource:
				var sh := Shader.new()
				sh.code = LIT
				var m := ShaderMaterial.new()
				m.shader = sh
				return m) as Material
	return MeshKit.once(&"wayside_paint", func() -> Resource:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.5
		m.metallic = 0.12
		return m) as Material

# --------------------------------------------------------------- a forecourt's
## The roof over the pumps: `size` across, its middle over `c` (on the ground).
static func roof(s: Shape, c: Vector3, size: Vector2, b: Array) -> void:
	var y: float = c.y + ROOF_LO
	s.box("paint", WHITE, Vector3(size.x, ROOF_H, size.y), Vector3(c.x, y + ROOF_H * 0.5, c.z))
	# the band round its edge, in the firm's colour, and a line of the other
	s.box("lit", b[1], Vector3(size.x + 0.12, 0.44, size.y + 0.12), Vector3(c.x, y + 0.50, c.z))
	s.box("paint", b[2], Vector3(size.x + 0.16, 0.07, size.y + 0.16), Vector3(c.x, y + 0.22, c.z))
	# the lamps in its underside, over where the cars stand
	var nx: int = maxi(2, roundi(size.x / 5.0))
	for i in nx:
		for z: float in [-1.0, 1.0]:
			s.box("lit", LAMP, Vector3(1.3, 0.06, 0.42),
				Vector3(c.x + size.x * ((float(i) + 0.5) / float(nx) - 0.5), y - 0.02, c.z + z * 5.1))

static func column(s: Shape, c: Vector3, b: Array) -> void:
	s.box("paint", WHITE, Vector3(0.40, ROOF_LO + DEEP, 0.40), c + Vector3(0, (ROOF_LO - DEEP) * 0.5, 0))
	s.box("paint", b[1], Vector3(0.46, 0.9, 0.46), c + Vector3(0, 1.0, 0))

## What a column stands on, and what a pump does: a kerb round it, and a post at
## each end of it to keep a bumper off.
static func island(s: Shape, c: Vector3, long: float, posts: bool) -> void:
	s.box("concrete", CEMENT, Vector3(long, 0.16 + DEEP, 1.15), c + Vector3(0, (0.16 - DEEP) * 0.5, 0))
	if not posts:
		return
	for e: float in [-1.0, 1.0]:
		s.rod("paint", HAZARD, c + Vector3(e * (long * 0.5 - 0.2), 0.1, 0), c + Vector3(e * (long * 0.5 - 0.2), 1.0, 0), 0.07, 0.07, 7)

## A pump, its foot at `c`: a face, a nozzle and a hose for a car on either side.
static func pump(s: Shape, c: Vector3, b: Array) -> void:
	s.box("paint", DARK, Vector3(0.92, 0.12, 0.52), c + Vector3(0, 0.06, 0))
	s.box("paint", WHITE, Vector3(0.86, 1.36, 0.46), c + Vector3(0, 0.80, 0))
	s.box("paint", b[1], Vector3(0.88, 0.46, 0.48), c + Vector3(0, 0.42, 0))
	s.box("lit", b[1], Vector3(0.94, 0.32, 0.54), c + Vector3(0, 1.64, 0))
	s.box("paint", b[2], Vector3(0.95, 0.05, 0.55), c + Vector3(0, 1.46, 0))
	for z: float in [-1.0, 1.0]:
		s.box("paint", DARK, Vector3(0.60, 0.30, 0.02), c + Vector3(0, 1.20, z * 0.235))
		s.box("lit", Color(0.62, 0.92, 0.70), Vector3(0.34, 0.08, 0.02), c + Vector3(-0.06, 1.26, z * 0.245))
		for x: float in [-1.0, 1.0]:
			s.box("paint", b[2] if x < 0.0 else DARK, Vector3(0.07, 0.24, 0.12), c + Vector3(x * 0.30, 0.90, z * 0.28))
			s.rod("paint", DARK, c + Vector3(x * 0.36, 1.44, z * 0.25), c + Vector3(x * 0.49, 0.56, z * 0.33), 0.018, 0.018, 5)
			s.rod("paint", DARK, c + Vector3(x * 0.49, 0.56, z * 0.33), c + Vector3(x * 0.32, 0.84, z * 0.32), 0.018, 0.018, 5)

## The sign beside the road, read from either way along it: the firm over the
## prices, on two legs.
static func sign_post(s: Shape, c: Vector3, b: Array, big: bool) -> void:
	var k: float = 1.7 if big else 1.0
	var lo: float = 8.2 if big else 2.3
	var wide: float = 2.7 * k
	for z: float in [-0.36, 0.36]:
		s.box("paint", GREY, Vector3(0.17 * k, lo + 3.9 * k + DEEP, 0.17 * k),
			c + Vector3(0, (lo + 3.9 * k - DEEP) * 0.5, z * wide))
	s.box("lit", b[1], Vector3(0.30 * k, 1.35 * k, wide), c + Vector3(0, lo + 3.30 * k, 0))
	s.box("paint", b[2], Vector3(0.31 * k, 0.09 * k, wide + 0.02), c + Vector3(0, lo + 2.58 * k, 0))
	s.box("paint", DARK, Vector3(0.28 * k, 2.55 * k, wide), c + Vector3(0, lo + 1.27 * k, 0))
	for row in 4:
		var y: float = lo + (0.34 + 0.60 * float(row)) * k
		for x: float in [-1.0, 1.0]:
			s.box("lit", b[2], Vector3(0.02, 0.07 * k, wide * 0.30), c + Vector3(x * 0.142 * k, y, -x * wide * 0.27))
			for d in 3:
				s.box("lit", LAMP, Vector3(0.02, 0.32 * k, 0.17 * k),
					c + Vector3(x * 0.142 * k, y, x * (0.10 + 0.29 * float(d)) * k))

static func litter_bin(s: Shape, c: Vector3, b: Array) -> void:
	s.box("paint", b[1], Vector3(0.52, 0.92 + DEEP, 0.52), c + Vector3(0, (0.92 - DEEP) * 0.5, 0))
	s.box("paint", DARK, Vector3(0.58, 0.16, 0.58), c + Vector3(0, 1.0, 0))

## Air and water, on a post with the hose hung on it.
static func air_stand(s: Shape, c: Vector3, b: Array) -> void:
	s.box("paint", WHITE, Vector3(0.62, 1.35 + DEEP, 0.40), c + Vector3(0, (1.35 - DEEP) * 0.5, 0))
	s.box("lit", b[1], Vector3(0.66, 0.30, 0.44), c + Vector3(0, 1.46, 0))
	for x: float in [-0.18, 0.18]:
		s.rod("paint", DARK, c + Vector3(x, 0.95, -0.21), c + Vector3(x, 0.95, -0.30), 0.15, 0.15, 10)

## Gas bottles behind bars.
static func gas_cage(s: Shape, c: Vector3) -> void:
	s.box("concrete", CEMENT, Vector3(2.3, 0.10 + DEEP, 1.0), c + Vector3(0, (0.10 - DEEP) * 0.5, 0))
	s.box("paint", GREY, Vector3(2.3, 0.06, 1.0), c + Vector3(0, 1.80, 0))
	for x: float in [-1.12, 0.0, 1.12]:
		for z: float in [-0.47, 0.47]:
			s.box("paint", GREY, Vector3(0.06, 1.74, 0.06), c + Vector3(x, 0.93, z))
	for i in 9:
		s.box("paint", GREY, Vector3(0.018, 1.70, 0.018), c + Vector3(-1.0 + 0.25 * float(i), 0.93, -0.48))
	for i in 6:
		for y: float in [0.12, 0.92]:
			var at: Vector3 = c + Vector3(-0.90 + 0.36 * float(i), y, 0.10)
			var paint: Color = Color(0.80, 0.33, 0.08) if (i + int(y > 0.5)) % 3 != 0 else Color(0.16, 0.30, 0.56)
			s.rod("paint", paint, at, at + Vector3(0, 0.56, 0), 0.16, 0.16, 9)
			s.rod("paint", paint, at + Vector3(0, 0.56, 0), at + Vector3(0, 0.68, 0), 0.10, 0.05, 7)

# ----------------------------------------------------------- the base's gate
## Where the guard sits.
static func hut(s: Shape) -> void:
	s.box("concrete", CEMENT, Vector3(3.2, 0.16 + DEEP, 2.8), Vector3(0, (0.16 - DEEP) * 0.5, 0))
	s.box("paint", WHITE, Vector3(2.8, 1.0, 2.4), Vector3(0, 0.62, 0))
	s.box("paint", DARK, Vector3(2.7, 1.1, 2.3), Vector3(0, 1.60, 0))
	for x: float in [-1.34, 1.34]:
		for z: float in [-1.14, 1.14]:
			s.box("paint", WHITE, Vector3(0.14, 1.3, 0.14), Vector3(x, 1.65, z))
	s.box("paint", WHITE, Vector3(2.8, 0.30, 2.4), Vector3(0, 2.28, 0))
	s.box("paint", GREY, Vector3(3.5, 0.16, 3.1), Vector3(0, 2.50, 0))
	s.box("paint", GREY, Vector3(0.85, 1.95, 0.06), Vector3(0.7, 1.13, 1.20))
	s.box("lit", LAMP, Vector3(1.6, 0.05, 0.3), Vector3(0, 2.11, 0))

## An arm across half the way in, up: its post at nought, the road towards z.
static func arm(s: Shape) -> void:
	s.box("concrete", CEMENT, Vector3(0.8, 0.10 + DEEP, 0.8), Vector3(0, (0.10 - DEEP) * 0.5, 0))
	s.box("paint", HAZARD, Vector3(0.46, 1.05, 0.46), Vector3(0, 0.62, 0))
	var up := Vector3(0, sin(deg_to_rad(79.0)), cos(deg_to_rad(79.0)))
	for i in 5:
		s.rod("paint", WHITE if i % 2 == 0 else Color(0.72, 0.09, 0.07), Vector3(0.28, 0.95, 0) + up * 1.12 * float(i),
			Vector3(0.28, 0.95, 0) + up * 1.12 * float(i + 1), 0.055, 0.055, 6)
	s.box("paint", DARK, Vector3(0.30, 0.36, 0.5), Vector3(0.28, 0.86, -0.42))

## A board on two legs, read from its -x side.
static func board(s: Shape) -> void:
	for z: float in [-1.9, 1.9]:
		s.box("paint", GREY, Vector3(0.14, 2.9 + DEEP, 0.14), Vector3(0.05, (2.9 - DEEP) * 0.5, z))
	s.box("paint", Color(0.10, 0.20, 0.36), Vector3(0.10, 1.75, 5.0), Vector3(-0.06, 1.86, 0))
	for y: float in [0.96, 2.76]:
		s.box("paint", WHITE, Vector3(0.12, 0.05, 5.04), Vector3(-0.06, y, 0))

# --------------------------------------------------------------------- shared
static var _made: Dictionary = {}

## What the pumps and the columns of a stop stand on, all of it one mesh in the
## stop's own frame: it is left there when they are not.
static func kerbs(s: Dictionary) -> ArrayMesh:
	var plan := Wayside.layout(s)
	var key := "kerbs|%s|%s" % [s["big"], plan["flip"]]
	if _made.has(key):
		return _made[key]
	var sh := Shape.new()
	for c: Array in plan["canopies"]:
		for p: Vector2 in c[2]:
			island(sh, Vector3(p.x, 0.0, p.y), 0.95, false)
		for p: Vector2 in c[3]:
			island(sh, Vector3(p.x, 0.0, p.y), ISLAND, true)
	var m: ArrayMesh = sh.mesh()
	_made[key] = m
	return m

## One piece, its foot at nought, made the first time it is asked for: `what` it
## is, whose, and what else there is to it.
static func piece(what: String, who := "", size := Vector2.ZERO) -> ArrayMesh:
	var key := "%s|%s|%s" % [what, who if BRANDS.has(who) else "", size]
	if _made.has(key):
		return _made[key]
	var s := Shape.new()
	var b: Array = brand(who)
	match what:
		"roof":
			# (about its own middle, for it to come down by)
			roof(s, Vector3(0, -ROOF_LO - ROOF_H * 0.5, 0), size, b)
		"column":
			column(s, Vector3.ZERO, b)
		"hut":
			hut(s)
		"arm":
			arm(s)
		"board":
			board(s)
		"pump":
			pump(s, Vector3.ZERO, b)
		"sign":
			sign_post(s, Vector3.ZERO, b, false)
		"sign_big":
			sign_post(s, Vector3.ZERO, b, true)
		"bin":
			litter_bin(s, Vector3.ZERO, b)
		"air":
			air_stand(s, Vector3.ZERO, b)
		"gas":
			gas_cage(s, Vector3.ZERO)
	var m: ArrayMesh = s.mesh()
	# (what a bit off it is painted: `StreetCars.debris_material`)
	m.set_meta(&"paint", b[1] if what in ["pump", "bin"] else (DARK if what.begins_with("sign") else
		(HAZARD if what == "arm" else WHITE)))
	_made[key] = m
	return m

## The whole of a stop, in its own frame, as it is seen from a way off.
static func whole(s: Dictionary) -> ArrayMesh:
	var plan := Wayside.layout(s)
	var who: String = String(s["who"])
	var key := "whole|%s|%s|%s" % [who if BRANDS.has(who) else "", s["big"], plan["flip"]]
	if _made.has(key):
		return _made[key]
	var sh := Shape.new()
	var b: Array = brand(who)
	var at := func(p: Vector2) -> Vector3: return Vector3(p.x, 0.0, p.y)
	for c in (plan["canopies"] as Array):
		roof(sh, at.call(c[0]), c[1], b)
		for p: Vector2 in c[2]:
			column(sh, at.call(p), b)
			island(sh, at.call(p), 0.95, false)
		for p: Vector2 in c[3]:
			island(sh, at.call(p), ISLAND, false)
			# (only its bulk: the rest of it is nothing from here)
			sh.box("paint", WHITE, Vector3(0.88, 1.40, 0.48), at.call(p) + Vector3(0, 0.86, 0))
			sh.box("lit", b[1], Vector3(0.94, 0.32, 0.54), at.call(p) + Vector3(0, 1.80, 0))
	sign_post(sh, at.call(plan["sign"]), b, s["big"])
	var m: ArrayMesh = sh.mesh()
	_made[key] = m
	return m

## How long a pump's island is.
const ISLAND := 3.4

## How far off a stop still shows: its roof is a couple of pixels there.
const FAR_TO := 5200.0

## Every stop as it is seen from a way off, one mesh each, put up with the rest
## of the country (`Scenery.build`). The one somebody is standing at is hidden
## while its set stands (`show_far`).
static func stand_far(sc: Scenery) -> void:
	var w: Wayside = sc.wayside
	w.far.clear()
	for s: Dictionary in w.stops:
		var mi := MeshKit.mi(whole(s), "Stop%d" % w.far.size())
		mi.transform = Wayside.stop_xf(s)
		mi.visibility_range_end = FAR_TO
		sc.add_child(mi)
		w.far.append(mi)
